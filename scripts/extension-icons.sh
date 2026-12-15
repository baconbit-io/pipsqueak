#!/bin/sh
# Draws the Extension's icons, extension/icons/<size>.png: Support/AppIcon.icon as macOS shows it in
# its light appearance, at the four sizes Chrome asks an extension for, in pixels. The toolbar shows
# 16 and 32, the extensions page 48, and the prompt to install 128. No build makes these files: run
# this whenever the icon changes, and commit what it writes.
#
#     scripts/extension-icons.sh    extension/icons/16.png, 32.png, 48.png and 128.png
set -eu
cd "$(dirname "$0")/.."

# Icon Composer's own ictool, inside Xcode. The ictool that xcrun finds is another, and exports
# nothing.
ictool="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
mkdir -p extension/icons
for size in 16 32 48 128; do
    # It answers with an empty pair of braces, each on a line of its own, when it has written the
    # file, and with what went wrong when it has not. Anything but the braces stops the script, so
    # that an icon left as it was is not taken for one drawn again. Chrome counts in pixels, so
    # each is drawn at a scale of 1.
    if ! answer="$("$ictool" Support/AppIcon.icon --export-image --output-file "extension/icons/$size.png" \
        --platform macOS --rendition Default --width "$size" --height "$size" --scale 1 2>&1)" ||
        [ "$(printf '%s' "$answer" | tr -d '[:space:]')" != '{}' ]; then
        printf 'ictool did not draw extension/icons/%s.png:\n%s\n' "$size" "$answer" >&2
        exit 1
    fi
done
