import Foundation
import Testing
@testable import Pipsqueak

/// The shell that opens the new copy once the old one is gone, held to what it is handed. Nothing
/// here starts it: it would wait for the tests to end, and then launch an app.
struct RelaunchTests {
    /// The script has two things to go by, and each has its place after it: the process to wait
    /// for, which is this one, and the bundle to open.
    @Test func shellIsHandedThisProcessToWaitForThenTheBundleToOpen() {
        let bundle = URL(fileURLWithPath: "/Applications/Pipsqueak.app")

        let shell = Relaunch.shell(opening: bundle)

        #expect(shell.executableURL?.path == "/bin/sh")
        #expect(shell.arguments == ["-c", Relaunch.script, "sh", String(getpid()), "/Applications/Pipsqueak.app"])
        #expect(!shell.isRunning)
    }

    /// Whatever is in the bundle's path, it is one word handed to the script, and no part of what
    /// the shell reads as script.
    @Test func bundlePathIsHandedOverWholeAndNeverReadAsScript() throws {
        let path = #"/Volumes/My "Disk"/$(touch here); `id` & 'apps'/Pipsqueak.app"#

        let shell = Relaunch.shell(opening: URL(fileURLWithPath: path))

        let arguments = try #require(shell.arguments)
        #expect(arguments.last == path)
        #expect(arguments.count == 5)
        #expect(!Relaunch.script.contains("Pipsqueak.app"))
    }

    /// What the script does with the two, each kept between quotes. It waits on the process, a
    /// hundred times at most, and opens the bundle as a new instance, which is what opened every
    /// time where plain `open` did not, five times at most.
    @Test func scriptWaitsForTheProcessThenOpensTheBundleAsANewInstance() throws {
        let script = Relaunch.script
        let waits = try #require(script.range(of: #"while kill -0 "$1" 2>/dev/null; do"#))
        let opens = try #require(script.range(of: #"/usr/bin/open -n "$2" && exit 0"#))

        #expect(waits.upperBound < opens.lowerBound)
        #expect(script.contains(#"[ "$tries" -le 100 ] || exit 1"#))
        #expect(script.contains("for try in 1 2 3 4 5; do"))
    }

    /// Read by the shell that is to run it, and not run: `-n` has the shell look for what it
    /// cannot read, and do nothing.
    @Test func scriptIsOneTheShellCanRead() throws {
        try run("/bin/sh", "-n", "-c", Relaunch.script)
    }

    /// The shell outlives the copy that starts it, and nothing of that copy's is left open to it.
    @Test func shellHasNothingOfThisCopysToReadOrWriteTo() {
        let shell = Relaunch.shell(opening: URL(fileURLWithPath: "/Applications/Pipsqueak.app"))

        #expect(shell.standardInput as? FileHandle === FileHandle.nullDevice)
        #expect(shell.standardOutput as? FileHandle === FileHandle.nullDevice)
        #expect(shell.standardError as? FileHandle === FileHandle.nullDevice)
    }
}
