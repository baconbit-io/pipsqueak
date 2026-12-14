#!/bin/sh
# Draws the icon the README opens with, docs/app-icon.png: Support/AppIcon.icon as macOS shows it
# in its light appearance, at 128 points and twice as many pixels. No build makes that file: run
# this whenever the icon changes, and commit what it writes.
#
#     scripts/readme-icon.sh    docs/app-icon.png
set -eu
cd "$(dirname "$0")/.."

# Icon Composer's own ictool, inside Xcode. The ictool that xcrun finds is another, and exports
# nothing.
ictool="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
# It answers with an empty pair of braces when it has written the file, and with what went wrong
# when it has not.
"$ictool" Support/AppIcon.icon --export-image --output-file docs/app-icon.png \
    --platform macOS --rendition Default --width 128 --height 128 --scale 2 >/dev/null
