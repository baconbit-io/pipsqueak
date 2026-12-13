#!/bin/sh
# Builds Pipsqueak and wraps the executable in build/Pipsqueak.app.
# The app has to run from a bundle: Info.plist makes it an agent app and gives it the
# identifier under which WebKit keeps the YouTube sign-in.
#
#     scripts/bundle.sh          the app to use
#     scripts/bundle.sh debug    the same, open to Safari's Web Inspector
#
# Arguments after the configuration go to `swift build`, as `--arch` does for scripts/package.sh.
# With PIPSQUEAK_VERSION set, the bundle carries that version in place of the one in Info.plist.
set -eu
cd "$(dirname "$0")/.."

configuration="${1:-release}"
[ $# -eq 0 ] || shift
swift build --configuration "$configuration" "$@"
app=build/Pipsqueak.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build --configuration "$configuration" "$@" --show-bin-path)/Pipsqueak" "$app/Contents/MacOS/"
cp Support/Info.plist "$app/Contents/"
# The icon Finder, Spotlight and the Apps launcher show. actool reports on stdout, errors included,
# and makes nothing, without a word, when no icon goes by the name given: hence the log, shown on
# failure, and the check for the catalog. Its paths are absolute because actool hands them to a
# helper, ibtoold, that outlives it and reads a relative path from wherever it was first started.
mkdir -p "$app/Contents/Resources"
root=$(pwd)
if ! xcrun actool "$root/Support/AppIcon.icon" --compile "$root/$app/Contents/Resources" \
        --platform macosx --app-icon AppIcon \
        --minimum-deployment-target "$(plutil -extract LSMinimumSystemVersion raw Support/Info.plist)" \
        --output-partial-info-plist "$root/build/AppIcon.plist" \
        --errors --warnings --output-format human-readable-text >build/actool.log ||
    [ ! -f "$app/Contents/Resources/Assets.car" ]; then
    cat build/actool.log >&2
    exit 1
fi
if [ -n "${PIPSQUEAK_VERSION:-}" ]; then
    # Before signing: the signature seals Info.plist.
    plutil -replace CFBundleShortVersionString -string "$PIPSQUEAK_VERSION" "$app/Contents/Info.plist"
    plutil -replace CFBundleVersion -string "$PIPSQUEAK_VERSION" "$app/Contents/Info.plist"
fi
codesign --force --sign - "$app"
echo "$app"
