import AppKit

/// The last step of an install: the new copy is opened once this one is gone, and this one quits.
///
/// This copy cannot open the new one itself. While it runs, opening the bundle would bring it
/// forward, or put a second player beside the first. So the opening is left to a small shell,
/// which this copy starts and does not wait for, and which outlives it: macOS leaves what an app
/// has started running when the app quits.
///
/// A test holds the shell to what it is handed, and none runs it, which would launch an app. It
/// is for a debug build pointed at a feed of its own to show it at work, by hand.
enum Relaunch {
    /// What the shell runs. `$1` is the process to wait for, and `$2` the bundle to open.
    ///
    /// It waits for the process to be gone, asking ten times a second: `kill -0` sends nothing,
    /// and fails once there is no such process. A quit takes a fraction of a second. Should the
    /// process still be there after ten, the shell gives up, where it would otherwise wait for
    /// ever or open a second player: the new version is in place all the same, and is the one that
    /// opens whenever Pipsqueak next is.
    ///
    /// Then it opens the bundle, with `open -n`, which asks for a new instance of the app. Plain
    /// `open`, right after the old process was gone, failed on its first try 4 times in 10 in the
    /// spike of issue #11, on macOS 27.2.1: LaunchServices still had the old copy on record, and
    /// nothing was launched. With `-n` it opened 10 times out of 10. It is tried again a few times
    /// all the same, a fraction of a second apart, should it fail.
    static let script = """
        tries=0
        while kill -0 "$1" 2>/dev/null; do
            tries=$((tries + 1))
            [ "$tries" -le 100 ] || exit 1
            /bin/sleep 0.1
        done
        for try in 1 2 3 4 5; do
            /usr/bin/open -n "$2" && exit 0
            /bin/sleep 0.2
        done
        exit 1
        """

    /// The shell, ready to be started: it opens `bundle` once this copy is gone.
    static func shell(opening bundle: URL) -> Process {
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        // After the script comes the name the shell goes by, then what the script has as `$1` and
        // `$2`. The bundle's path is handed over, and never read as script, whatever is in it.
        shell.arguments = ["-c", script, "sh", String(ProcessInfo.processInfo.processIdentifier), bundle.path]
        // Nothing of this copy's is the shell's to read, to write to, or to keep open.
        shell.standardInput = FileHandle.nullDevice
        shell.standardOutput = FileHandle.nullDevice
        shell.standardError = FileHandle.nullDevice
        return shell
    }

    /// Starts the shell, and quits this copy in the ordinary way, so that the player's window
    /// position is saved as on any quit. It does not come back from that. It throws where the
    /// shell could not be started, and nothing then quits.
    @MainActor static func quitAndOpen(_ bundle: URL) throws {
        try shell(opening: bundle).run()
        NSApp.terminate(nil)
    }
}
