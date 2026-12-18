#!/bin/bash
# Resolve the tracked public pins; compilation and tests belong to the offline runner.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
cache=${1:-"$repo/.build"}
/bin/mkdir -p "$cache"
cache=$(cd "$cache" && pwd -P)
# Only grant networked resolution access to a dedicated SwiftPM destination.
if [[ -n "$(/bin/ls -A "$cache")" ]] && ! /usr/bin/grep -Fq 'Swift Package Manager' "$cache/CACHEDIR.TAG" 2>/dev/null; then
    echo "Choose an empty directory or an existing SwiftPM cache for TEST_BUILD_DIR." >&2
    exit 2
fi
fixture=$(/usr/bin/mktemp -d /private/tmp/pocketflow-resolve.XXXXXX)
trap '/bin/rm -rf "$fixture"' EXIT
/bin/mkdir -p "$fixture"/{home,tmp,package}
/bin/cp "$repo"/{Package.swift,Package.resolved} "$fixture/package/"
cd "$fixture/package"

# Restrict package resolution to its fixture, the package cache and CFNetwork download scratch files.
profile='(version 1)
(allow default)
(deny file-read* file-write* (subpath "/Users") (subpath "/Volumes") (subpath "/private/tmp")
      (subpath "/private/var/folders") (subpath "/Library/Keychains"))
(deny file-write*)
(allow file-read-metadata)
(allow file-read* file-write* (subpath (param "FIXTURE")) (subpath (param "CACHE")))
; CFNetwork creates a random temporary download before renaming it to the cache.
; Keep file contents outside the fixture and the cache unreadable.
(allow file-write* (require-all (subpath (param "SYSTEM_TEMP"))
       (regex #"/CFNetworkDownload_[A-Za-z0-9]+[.]tmp$")))
(allow file-write-data (literal "/dev/null"))
(deny appleevent-send iokit-open)
(deny mach-lookup (global-name "com.apple.bsd.dirhelper") (global-name-regex #"^com\.apple\.([Ss]ecurity|secd|[Kk]eychain|[Ll]ocal[Aa]uthentication|[Cc]ore[Aa]uthentication|authd|tccd|[Aa]pple[Ee]vent|lsd|[Ll]aunch[Ss]ervices|coreservices\.launchservices|[Ww]indow[Ss]erver|pasteboard)"))
(deny process-exec (literal "/usr/bin/security") (literal "/usr/bin/open")
      (literal "/usr/bin/osascript") (literal "/bin/launchctl"))'
/usr/bin/env -i HOME="$fixture/home" CFFIXED_USER_HOME="$fixture/home" TMPDIR="$fixture/tmp/" \
    SWIFTPM_MODULECACHE_OVERRIDE="$fixture/modules" CLANG_MODULE_CACHE_PATH="$fixture/modules" \
    PATH=/usr/bin:/bin:/usr/sbin:/sbin LANG=en_US.UTF-8 GIT_CONFIG_NOSYSTEM=1 \
    GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=credential.helper \
    GIT_CONFIG_VALUE_0= GIT_TERMINAL_PROMPT=0 \
    /usr/bin/sandbox-exec -D "FIXTURE=$fixture" -D "CACHE=$cache" \
    -D "SYSTEM_TEMP=$(cd "$(/usr/bin/getconf DARWIN_USER_TEMP_DIR)" && pwd -P)" -p "$profile" \
    /usr/bin/xcrun --no-cache swift package --scratch-path "$cache" --disable-dependency-cache --disable-sandbox \
        --force-resolved-versions --disable-keychain --disable-netrc resolve
