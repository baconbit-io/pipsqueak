#!/bin/sh
# Builds Pipsqueak and wraps the executable in build/Pipsqueak.app.
# The app has to run from a bundle: Info.plist makes it an agent app and gives it the
# identifier under which WebKit keeps the YouTube sign-in.
#
#     scripts/bundle.sh          the app to use
#     scripts/bundle.sh debug    the same, open to Safari's Web Inspector
set -eu
cd "$(dirname "$0")/.."

configuration="${1:-release}"
swift build --configuration "$configuration"
app=build/Pipsqueak.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build --configuration "$configuration" --show-bin-path)/Pipsqueak" "$app/Contents/MacOS/"
cp Support/Info.plist "$app/Contents/"
codesign --force --sign - "$app"
echo "$app"
