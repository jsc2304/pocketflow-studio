#!/bin/bash
# Run the Swift suite with synthetic credentials and a disposable macOS home.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$repo"
scratch=${1:-"$repo/.build"}
swift=$(xcrun --find swift)
"$swift" build --build-tests --disable-netrc --disable-keychain --disable-automatic-resolution --scratch-path "$scratch"
scratch=$(cd "$scratch" && pwd -P)
fixture=$(mktemp -d /private/tmp/pocketflow-suite.XXXXXX)
trap 'rm -rf "$fixture"' EXIT
mkdir -p "$fixture/home" "$fixture/tmp"

# Apply restrictions to the runner and every subprocess. LaunchServices, Apple
# Events and launchctl must not start a helper outside the test process tree.
profile='(version 1)
(allow default)
(deny network*)
(deny file-read* file-write* (require-all (subpath (param "REAL_HOME"))
    (require-not (subpath (param "SOURCE"))) (require-not (subpath (param "BUILD")))))
(allow file-read-metadata)
(deny file-write* (require-all (subpath (param "SOURCE")) (require-not (subpath (param "BUILD")))))
(deny file-read* file-write* (subpath (param "USER_KEYS")) (subpath "/Library/Keychains"))
(deny process-exec (literal "/usr/bin/security") (literal "/bin/launchctl")
    (literal "/usr/bin/open") (literal "/usr/bin/osascript") (literal "/usr/bin/shortcuts")
    (regex #"^/(opt|usr/local|Applications)/.*/(claude|codex|ollama|yt-dlp)$"))
(deny mach-lookup (global-name-regex #"^com\.apple\.([Ss]ecurity|secd|[Kk]eychain|[Ll]ocal[Aa]uthentication|[Cc]ore[Aa]uthentication|authd|tccd|trustd|[Aa]pple[Ee]vent|lsd|[Ll]aunch[Ss]ervices|coreservices\.launchservices|eventkit|calaccess|addressbook|screensharing)"))'
# The enclosing sandbox also covers SwiftPM and its manifest subprocesses.
cd "$fixture"
/usr/bin/env -i HOME="$fixture/home" CFFIXED_USER_HOME="$fixture/home" TMPDIR="$fixture/tmp/" \
    PATH=/usr/bin:/bin:/usr/sbin:/sbin LANG=en_US.UTF-8 SHELL=/bin/sh \
    /usr/bin/sandbox-exec -D "REAL_HOME=$HOME" -D "USER_KEYS=$HOME/Library/Keychains" \
    -D "SOURCE=$repo" -D "BUILD=$scratch" -p "$profile" \
    "$swift" test --package-path "$repo" --disable-sandbox --disable-netrc --disable-keychain --disable-automatic-resolution --skip-build --no-parallel --scratch-path "$scratch"
