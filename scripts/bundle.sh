#!/bin/sh
# Builds Pipsqueak and wraps the executable in build/Pipsqueak.app.
# The app has to run from a bundle: Info.plist makes it an agent app and gives it the
# identifier under which WebKit keeps the YouTube sign-in.
#
#     scripts/bundle.sh          the app to use
#     scripts/bundle.sh debug    the same, open to Safari's Web Inspector
#
# Arguments after the configuration go to `swift build`, as `--arch` does for scripts/package.sh.
# With PIPSQUEAK_VERSION set, as scripts/package.sh sets it for a release, the bundle carries that
# version in place of the one in Info.plist, and the key PipsqueakRelease, which marks it as a
# release build. Built in a git checkout, it also carries the commit it is built from. About shows
# the version and the commit.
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
# The icon in the menu bar: see MenuBarItem.swift.
cp Support/MenuBarIcon.svg "$app/Contents/Resources/"
# The Extension, which Pipsqueak puts where a browser loads it from: see BrowserExtension.swift. All
# of the folder but what serves its tests, and what a checkout or Finder may have left in it.
extension="$app/Contents/Resources/Extension"
cp -R extension "$extension"
rm -rf "$extension/package.json" "$extension"/*.test.js "$extension/node_modules"
find "$extension" -name .DS_Store -delete
# The version, the release marker and the commit go in before signing: the signature seals
# Info.plist, and the Extension too.
if [ -n "${PIPSQUEAK_VERSION:-}" ]; then
    plutil -replace CFBundleShortVersionString -string "$PIPSQUEAK_VERSION" "$app/Contents/Info.plist"
    plutil -replace CFBundleVersion -string "$PIPSQUEAK_VERSION" "$app/Contents/Info.plist"
    # What tells a release from a build of your own, which is given no version and so goes without
    # the key: BuildInfo.swift reads it.
    plutil -replace PipsqueakRelease -bool true "$app/Contents/Info.plist"
    # The Extension of a release carries the release's version, so that each release's is newer
    # than the last: Pipsqueak puts it in place of the one a browser loads only when it is newer,
    # and the Extension reloads itself only when its version changed. plutil keeps the file JSON.
    plutil -replace version -string "$PIPSQUEAK_VERSION" "$extension/manifest.json"
fi
# The short hash of the commit, with -dirty after it where a tracked file has changes the commit
# lacks. `--exclude` leaves the tags out, so that the hash is all `--always` has to give. Outside a
# git checkout, as in an archive of the source, there is no commit, and About shows the version
# alone. That holds for an archive unpacked inside some other checkout too, whose commit is not
# Pipsqueak's: `--show-prefix` is empty only at the top of a checkout, which this folder then is not.
if [ -z "$(git rev-parse --show-prefix 2>/dev/null)" ] &&
    commit=$(git describe --always --dirty --exclude '*' 2>/dev/null); then
    plutil -replace PipsqueakCommit -string "$commit" "$app/Contents/Info.plist"
fi
codesign --force --sign - "$app"
echo "$app"
