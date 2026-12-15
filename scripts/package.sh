#!/bin/sh
# Makes the file a release offers: Pipsqueak.app for Apple silicon and Intel, carrying the
# version given, in a zip. The release pipeline runs it; run it yourself to try a release's build.
#
#     scripts/package.sh 0.1.0    build/Pipsqueak-0.1.0.zip
set -eu
cd "$(dirname "$0")/.."

version="${1:?usage: scripts/package.sh <version>}"
zip="build/Pipsqueak-$version.zip"
# The zip of an earlier run is not left to pass for this one's, should this one stop on its way.
rm -f "$zip"
# macOS 26 still runs on some Intel Macs, so the release does too.
PIPSQUEAK_VERSION="$version" scripts/bundle.sh release --arch arm64 --arch x86_64
# The marker of a release build, read back from what was bundled. A release that went out without
# it would take itself for a build of your own: it would never check when it opens and never install
# a release, the one that mends it included. Nothing else would show it before then.
if [ "$(plutil -extract PipsqueakRelease raw build/Pipsqueak.app/Contents/Info.plist 2>/dev/null)" != true ]; then
    echo "scripts/package.sh: build/Pipsqueak.app lacks the marker of a release build, PipsqueakRelease," \
        "which scripts/bundle.sh writes into its Info.plist" >&2
    exit 1
fi
# The Extension's version, read back as well. An Extension that kept another version would never
# take the place of the one a browser loads, and the people who have it would be left on it, with
# nothing to show why.
if [ "$(plutil -extract version raw build/Pipsqueak.app/Contents/Resources/Extension/manifest.json 2>/dev/null)" != "$version" ]; then
    echo "scripts/package.sh: the Extension in build/Pipsqueak.app does not carry the version $version," \
        "which scripts/bundle.sh writes into its manifest.json" >&2
    exit 1
fi
# ditto, not zip: it keeps the bundle as Finder's Compress does, extended attributes included.
ditto -c -k --keepParent build/Pipsqueak.app "$zip"
echo "$zip"
