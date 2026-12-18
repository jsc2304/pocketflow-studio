#!/bin/bash
# Stage public source and prepared SwiftPM dependencies before entering the sandbox.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
prepared=${1:-"$repo/.build"}
for item in artifacts checkouts repositories workspace-state.json; do
    if [[ ! -e "$prepared/$item" ]]; then
        echo "Missing prepared SwiftPM dependencies ($item). Run make prepare-test-cache with the same TEST_BUILD_DIR." >&2
        exit 2
    fi
done
prepared=$(cd "$prepared" && pwd -P)
staging=$(/usr/bin/mktemp -d /private/tmp/pocketflow-suite.XXXXXX)
trap '/bin/rm -rf "$staging"' EXIT
fixture="$staging/work"
printf 'synthetic host marker' > "$staging/host-only"
/bin/mkdir -p "$fixture"/{home,tmp,source,build}
for item in Sources Tests Resources scripts Makefile VERSION Package.swift Package.resolved; do
    /bin/cp -R "$repo/$item" "$fixture/source/"
done
for item in artifacts checkouts repositories workspace-state.json; do
    /bin/cp -cR "$prepared/$item" "$fixture/build/"
done

# Both Swift commands and all test helpers inherit the outer sandbox. SwiftPM's
# inner manifest sandbox is disabled because macOS forbids nesting sandbox-exec.
profile='(version 1)
(allow default)
(deny network* appleevent-send iokit-open mach-lookup)
(allow mach-lookup (global-name "com.apple.system.logger") (global-name "com.apple.logd"))
(deny file-read* file-write* (subpath "/Users") (subpath "/Volumes") (subpath "/private/tmp")
      (subpath "/private/var/folders") (subpath "/Library/Keychains"))
(deny file-write*)
(allow file-read-metadata)
(allow file-read* file-write* (subpath (param "FIXTURE")))
(allow file-write-data (literal "/dev/null") (literal "/dev/tty"))
(deny process-exec (literal "/usr/bin/security") (literal "/bin/launchctl")
    (literal "/usr/bin/open") (literal "/usr/bin/osascript") (literal "/usr/bin/shortcuts"))'
cd "$fixture/source"
/usr/bin/env -i HOME="$fixture/home" CFFIXED_USER_HOME="$fixture/home" TMPDIR="$fixture/tmp/" \
    PATH=/usr/bin:/bin:/usr/sbin:/sbin LANG=en_US.UTF-8 SHELL=/bin/sh \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_TERMINAL_PROMPT=0 PYTHONDONTWRITEBYTECODE=1 \
    /usr/bin/sandbox-exec -D "FIXTURE=$fixture" -p "$profile" /bin/bash -se -- "$fixture/build" <<'RUN'
set -eu -o pipefail
build=$1
# Relocate the absolute paths that SwiftPM records inside a prepared cache.
python3 - "$build" <<'PY'
import json
from pathlib import Path
import sys

build = Path(sys.argv[1])
# This same-user synthetic file is outside the subtree granted to the runner.
try:
    (build.parent.parent / "host-only").read_bytes()
except PermissionError:
    pass
else:
    sys.exit("Isolation check failed before building")
print("Process-tree sandbox refused the synthetic host file before build.", flush=True)
state = build / "workspace-state.json"
data = json.loads(state.read_text())
for artifact in data["object"]["artifacts"]:
    tail = artifact["path"].split("/artifacts/", 1)[1]
    location = (build / "artifacts" / tail).resolve(strict=True)
    location.relative_to(build / "artifacts")
    artifact["path"] = str(location)
state.write_text(json.dumps(data))
for alternates in (build / "checkouts").glob("*/.git/objects/info/alternates"):
    paths = []
    for path in alternates.read_text().splitlines():
        target = (build / "repositories" / Path(path).parent.name / "objects").resolve(strict=True)
        target.relative_to(build / "repositories")
        paths.append(str(target))
    alternates.unlink()  # Git stores this cache file read-only.
    alternates.write_text("\n".join(paths) + "\n")
PY
# SwiftBuild linking requires access outside this sandbox on the verified toolchain.
flags=(--scratch-path "$build" --build-system native --disable-sandbox --disable-netrc --disable-keychain --disable-automatic-resolution)
swift build --build-tests "${flags[@]}"
swift test --skip-build --no-parallel "${flags[@]}"
python3 scripts/mcp-smoke.py "$(swift build "${flags[@]}" --show-bin-path)/BetterWispr"
python3 scripts/localization.py check
python3 Tests/localization_tools_check.py
python3 Tests/evaluate_check.py
python3 Tests/release_check.py
python3 Tests/publication_check.py
RUN
