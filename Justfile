app := justfile_directory() / "build/Pipsqueak.app"

# Build the app and open it, in place of any copy that is running
run configuration="release": (build configuration)
    #!/bin/sh
    set -eu
    app={{quote(app)}}
    # `open` never replaces a running copy: it brings it forward, or starts the new build beside it.
    # A copy counts wherever it was opened from: all go by one identifier, and share the sign-in
    # and the window positions that are kept under it.
    identifier=$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")
    # The copies in the list of running apps. AppleScript's `is running` fails where macOS has no
    # app on record for the identifier, as before a first build is ever opened.
    copies() { lsappinfo find "bundleid=$identifier"; }
    # Through AppleScript, not a signal, so that the copy saves its window position, and without
    # waiting for its answer, which a copy that hangs never gives.
    quit() { osascript -e 'ignoring application responses' -e "tell application id \"$identifier\" to quit" -e 'end ignoring'; }
    asked=
    left=$(copies)
    while [ -n "$left" ]; do
        if [ "$left" != "$asked" ]; then
            # One quit reaches one copy, so where others are left, the next is asked in its turn.
            quit
            asked=$left
            deadline=$(($(date +%s) + 5))
        elif [ "$(date +%s)" -ge "$deadline" ]; then
            echo "Pipsqueak is still running, 5 seconds after it was asked to quit. Quit it, then run this again." >&2
            exit 1
        fi
        sleep 0.1
        left=$(copies)
    done
    open "$app"

# Build build/Pipsqueak.app; `just build debug` leaves it open to Safari's Web Inspector
build configuration="release":
    scripts/bundle.sh {{configuration}}
