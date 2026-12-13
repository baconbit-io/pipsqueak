#!/bin/sh
# Makes the file a release offers: Pipsqueak.app for Apple silicon and Intel, carrying the
# version given, in a zip. The release pipeline runs it; run it yourself to try a release's build.
#
#     scripts/package.sh 0.1.0    build/Pipsqueak-0.1.0.zip
set -eu
cd "$(dirname "$0")/.."

version="${1:?usage: scripts/package.sh <version>}"
# macOS 26 still runs on some Intel Macs, so the release does too.
PIPSQUEAK_VERSION="$version" scripts/bundle.sh release --arch arm64 --arch x86_64
zip="build/Pipsqueak-$version.zip"
rm -f "$zip"
# ditto, not zip: it keeps the bundle as Finder's Compress does, extended attributes included.
ditto -c -k --keepParent build/Pipsqueak.app "$zip"
echo "$zip"
