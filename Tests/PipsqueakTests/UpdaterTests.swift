import AppKit
import Testing
@testable import Pipsqueak

/// Check for Updates…, with GitHub's answer canned and the update window never on screen: nothing
/// here reaches the network, opens a browser or shows a window.
@MainActor
struct UpdaterTests {
    /// A build of your own is told of a release as a release build is. Neither of the copies here
    /// can install it, and each is led to its page: what the window says of that, and what it
    /// offers a copy that can install, is in `InstallAndRelaunchTests`.
    @Test(arguments: [true, false])
    func newerReleaseIsAnnouncedWithItsVersionAndTheOneRunningAndItsPageIsOffered(isRelease: Bool) async throws {
        var surroundings = UpdaterSurroundings.test(running: "0.2.0") { _ in
            (200, Data(gitHubAnswer(release: "0.3.0").utf8))
        }
        surroundings.build = BuildInfo(version: "0.2.0", commit: nil, isRelease: isRelease)
        let updater = Updater(surroundings: surroundings)

        await updater.checkForUpdates()

        let view = try updater.window.updateView()
        #expect(view.said.prefix(2) == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
        #expect(view.offered == ["Open Release Page", "Later"])
    }

    /// The release GitHub calls the latest is the one that is running, or one before it, as it is
    /// for a debug build pointed at a feed of its own. What the window says holds of both: the
    /// version given is the one that is running, which is not always a release.
    @Test(arguments: ["0.2.0", "0.1.0"])
    func copyWithNothingNewerToHaveIsToldItIsUpToDateWithItsVersion(latest: String) async throws {
        let updater = Updater(surroundings: .test(running: "0.2.0") { _ in
            (200, Data(gitHubAnswer(release: latest).utf8))
        })

        await updater.checkForUpdates()

        let view = try updater.window.updateView()
        #expect(view.said == ["Pipsqueak is up to date", "You have version 0.2.0, and no newer version is available."])
        #expect(view.offered == ["OK"])
    }

    /// A check that could not tell is never taken for one that found nothing: the window says
    /// what kept it from telling.
    @Test(arguments: [
        (CannedAnswer.noConnection, "This Mac is not connected to the internet."),
        (.noAnswer, "GitHub did not answer."),
        (.notFound, "GitHub answered with an error (404)."),
        (.notARelease, "GitHub's answer could not be read as a release."),
    ])
    func checkThatFailsSaysWhatFailedInASentence(_ gitHub: CannedAnswer, sentence: String) async throws {
        let updater = Updater(surroundings: .test(running: "0.2.0") { _ in try gitHub.give() })

        await updater.checkForUpdates()

        let view = try updater.window.updateView()
        #expect(view.said == ["Pipsqueak could not check for updates", sentence])
        #expect(view.offered == ["OK"])
    }

    /// GitHub has a release, and the copy that asks has no version of its own to hold it against:
    /// that is no answer either, and the window says which of the two is at a loss.
    @Test func checkByACopyWithNoVersionOfItsOwnSaysThatItHasNoneToCompareWith() async throws {
        let updater = Updater(surroundings: .test(running: "unknown") { _ in try CannedAnswer.release("0.3.0").give() })

        await updater.checkForUpdates()

        let view = try updater.window.updateView()
        #expect(view.said == [
            "Pipsqueak could not check for updates", "This copy of Pipsqueak has no version to compare a release with.",
        ])
        #expect(view.offered == ["OK"])
    }

    /// The command is chosen from whichever app is in front, and its window is not to open behind
    /// that app. It comes forward when the command is chosen and not again for the answer, which
    /// would take the keyboard from whatever the user went on with in the meantime.
    @Test func checkingByHandBringsTheUpdateWindowForwardOnce() async {
        let shown = Shown()
        let updater = Updater(surroundings: .test(running: "0.2.0", shown: shown) { _ in
            (200, Data(gitHubAnswer(release: "0.3.0").utf8))
        })

        await updater.checkForUpdates()

        #expect(shown.windows == [updater.window])
        // Over another app's windows, the title is what says whose window this is.
        #expect(updater.window.title == "Pipsqueak Update")
    }

    /// A slow answer is not to look like a command that did nothing: the window is there from
    /// the start, and what it first says is that it is checking.
    @Test func windowSaysThatItIsCheckingUntilGitHubAnswers() async throws {
        let shown = Shown()
        let gitHub = Held()
        let updater = Updater(surroundings: .test(running: "0.2.0", shown: shown) { _ in
            await gitHub.hold()
            return (200, Data(gitHubAnswer(release: "0.3.0").utf8))
        })

        let check = Task { await updater.checkForUpdates() }
        try await gitHub.isHeld()

        let view = try updater.window.updateView()
        #expect(shown.said == [["Checking for updates…"]])
        #expect(view.said == ["Checking for updates…"])
        #expect(view.offered.isEmpty)
        #expect(!view.progress.isHidden)

        await gitHub.release()
        await check.value

        #expect(view.said.prefix(2) == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
        #expect(view.progress.isHidden)
    }

    /// Whoever chooses the command a second time has lost sight of the window, or of the check:
    /// the window is what they are given, and GitHub is asked once.
    @Test func askingAgainWhileACheckIsUnderWayBringsItsWindowForwardAndStartsNoSecondCheck() async throws {
        let asked = Asked()
        let shown = Shown()
        let gitHub = Held()
        let updater = Updater(surroundings: .test(running: "0.2.0", shown: shown) { address in
            await asked.note(address)
            await gitHub.hold()
            return (200, Data(gitHubAnswer(release: "0.3.0").utf8))
        })
        let check = Task { await updater.checkForUpdates() }
        try await gitHub.isHeld()

        await updater.checkForUpdates()

        let view = try updater.window.updateView()
        #expect(await asked.addresses.count == 1)
        #expect(shown.windows == [updater.window, updater.window])
        #expect(view.said == ["Checking for updates…"])

        await gitHub.release()
        await check.value

        #expect(await asked.addresses.count == 1)
        #expect(view.said.prefix(2) == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
    }

    /// The page has the release's notes, and its download for an update by hand. Once it is
    /// open the window has nothing left to say, and would float over the browser.
    @Test func openReleasePageOpensTheReleasesPageInTheBrowserAndClosesTheWindow() async throws {
        let shown = Shown()
        let updater = Updater(surroundings: .test(running: "0.2.0", shown: shown) { _ in
            (200, Data(gitHubAnswer(release: "0.3.0").utf8))
        })
        let closes = CloseRecorder()
        updater.window.delegate = closes
        await updater.checkForUpdates()

        let view = try updater.window.updateView()
        try #require(view.buttons.first { $0.title == "Open Release Page" }).performClick(nil)

        #expect(shown.pages.map(\.absoluteString) == ["https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"])
        #expect(closes.count == 1)
    }

    @Test(arguments: [(latest: "0.3.0", button: "Later"), (latest: "0.2.0", button: "OK")])
    func laterAndOKCloseTheWindowAndOpenNothing(latest: String, button: String) async throws {
        let shown = Shown()
        let updater = Updater(surroundings: .test(running: "0.2.0", shown: shown) { _ in
            (200, Data(gitHubAnswer(release: latest).utf8))
        })
        let closes = CloseRecorder()
        updater.window.delegate = closes
        await updater.checkForUpdates()

        let view = try updater.window.updateView()
        try #require(view.buttons.first { $0.title == button }).performClick(nil)

        #expect(closes.count == 1)
        #expect(shown.pages.isEmpty)
    }

    /// The window has the keyboard when it opens. Return takes what it offers first, and Esc
    /// puts an update off.
    @Test(arguments: [(latest: "0.3.0", keys: ["\r", "\u{1b}"]), (latest: "0.2.0", keys: ["\r"])])
    func returnPressesWhatTheWindowOffersFirstAndEscapeLater(latest: String, keys: [String]) async throws {
        let updater = Updater(surroundings: .test(running: "0.2.0") { _ in
            (200, Data(gitHubAnswer(release: latest).utf8))
        })

        await updater.checkForUpdates()

        let view = try updater.window.updateView()
        #expect(view.buttons.map(\.keyEquivalent) == keys)
    }

    /// The one window shows one state after another, and they are not all of a height: while it
    /// is checking it has no button to make room for.
    @Test func updateWindowIsAsLargeAsWhatItShowsInEachState() async throws {
        let asked = Asked()
        let gitHub = Held()
        let updater = Updater(surroundings: .test(running: "0.2.0") { address in
            await asked.note(address)
            await gitHub.hold()
            switch await asked.addresses.count {
            case 1: return (200, Data(gitHubAnswer(release: "0.3.0").utf8))
            case 2: return (200, Data(gitHubAnswer(release: "0.2.0").utf8))
            default: throw URLError(.notConnectedToInternet)
            }
        })
        let window = updater.window
        let view = try window.updateView()
        /// The size of the window while it says this, which is to be the size of what it shows.
        func size(saying headline: String) throws -> NSSize {
            try #require(view.said.first == headline)
            let size = window.contentRect(forFrameRect: window.frame).size
            #expect(size == view.fittingSize, "\(headline)")
            return size
        }

        let check = Task { await updater.checkForUpdates() }
        try await gitHub.isHeld()
        let checking = try size(saying: "Checking for updates…")
        await gitHub.release()
        await check.value
        let available = try size(saying: "Pipsqueak 0.3.0 is available")
        await updater.checkForUpdates()
        _ = try size(saying: "Pipsqueak is up to date")
        await updater.checkForUpdates()
        _ = try size(saying: "Pipsqueak could not check for updates")

        // A window that kept one size could not be as large as each of these.
        #expect(checking.height < available.height)
    }

    /// A sentence too long for one line is not cut short at the edge of the window: it goes on
    /// to a second line, and the window is the taller for it.
    @Test func sentenceTooLongForOneLineIsGivenTheLinesItTakes() async throws {
        func heightOfTheWindow(saying sentence: String, running version: String) async throws -> CGFloat {
            let updater = Updater(surroundings: .test(running: version) { _ in throw URLError(.timedOut) })
            await updater.checkForUpdates()
            let view = try updater.window.updateView()
            try #require(view.said == ["Pipsqueak could not check for updates", sentence])
            #expect(updater.window.contentRect(forFrameRect: updater.window.frame).size == view.fittingSize)
            return updater.window.frame.height
        }

        let short = try await heightOfTheWindow(saying: "GitHub did not answer.", running: "0.2.0")
        let long = try await heightOfTheWindow(
            saying: "This copy of Pipsqueak has no version to compare a release with.", running: "unknown")
        #expect(long > short)
    }

    /// Once a check has answered, the command is a new question.
    @Test func askingAgainOnceACheckHasAnsweredChecksAgain() async throws {
        let asked = Asked()
        let updater = Updater(surroundings: .test(running: "0.2.0") { address in
            await asked.note(address)
            // Nothing newer the first time, and a release out by the second.
            return (200, Data(gitHubAnswer(release: await asked.addresses.count == 1 ? "0.2.0" : "0.3.0").utf8))
        })

        await updater.checkForUpdates()
        await updater.checkForUpdates()

        let view = try updater.window.updateView()
        #expect(await asked.addresses.count == 2)
        #expect(view.said.prefix(2) == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
    }

    /// The checkbox in Settings is of the check Pipsqueak makes by itself as it opens. Whoever
    /// has switched that off can still ask, and is answered.
    @Test func checkByHandIgnoresTheSettingThatSwitchesTheCheckOnStartOff() async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set(false, forKey: "CheckForUpdatesOnLaunch")
            let updater = Updater(surroundings: .test(running: "0.2.0", isRelease: true, defaults: defaults) { _ in
                (200, Data(gitHubAnswer(release: "0.3.0").utf8))
            })

            await updater.checkForUpdates()

            let view = try updater.window.updateView()
            #expect(view.said.prefix(2) == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
        }
    }

    /// Once a day is how often Pipsqueak asks by itself. Whoever asks a minute after it did is
    /// answered with what GitHub says now.
    @Test func checkByHandIgnoresTheOnceADayRuleOfTheCheckOnStart() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
            defaults.set(now.addingTimeInterval(-60), forKey: "LastUpdateCheck")
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: now
            ) { _ in
                (200, Data(gitHubAnswer(release: "0.3.0").utf8))
            })

            await updater.checkForUpdates()

            let view = try updater.window.updateView()
            #expect(view.said.prefix(2) == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
        }
    }

    /// The date kept is that of the last check on start. A check by hand is not one: were it to
    /// count, choosing Later in its window would put off the next day's check on start too.
    @Test(arguments: [nil, -3 * 24 * 60 * 60] as [TimeInterval?])
    func checkByHandDoesNotMoveTheDateOfTheLastCheckOnStart(lastCheck: TimeInterval?) async throws {
        try await withDefaultsOfItsOwn { defaults in
            let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
            let stored = lastCheck.map { now.addingTimeInterval($0) }
            defaults.set(stored, forKey: "LastUpdateCheck")
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: true, defaults: defaults, now: now
            ) { _ in
                (200, Data(gitHubAnswer(release: "0.3.0").utf8))
            })

            await updater.checkForUpdates()

            let view = try updater.window.updateView()
            try #require(view.said.prefix(2) == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
            #expect(defaults.object(forKey: "LastUpdateCheck") as? Date == stored)
        }
    }
}

/// Something that takes its time, as GitHub over its answer or an install over one of its steps:
/// the first to come to it is kept there until the test lets it go on. Whoever comes after that is
/// not kept, so that a check too many shows, and does not hang the test.
///
/// A test that waits for it to be reached does not wait for ever. Where nothing ever comes to it,
/// the wait ends at its limit by failing the test, and the run goes on.
actor Held {
    private let limit: Duration
    private var held: CheckedContinuation<Void, Never>?
    private var wasReached = false
    private var waitingForIt: [CheckedContinuation<Void, any Error>] = []

    init(limit: Duration = .seconds(10)) {
        self.limit = limit
    }

    /// For what is to take its time, before it does what it is there to do.
    func hold() async {
        guard !wasReached else { return }
        wasReached = true
        waitingForIt.forEach { $0.resume() }
        waitingForIt = []
        await withCheckedContinuation { held = $0 }
    }

    /// Returns once it is reached, and is keeping whoever came to it waiting.
    func isHeld() async throws {
        guard !wasReached else { return }
        let limit = Task {
            try await Task.sleep(for: limit)
            waitingForIt.forEach { $0.resume(throwing: NeverReached()) }
            waitingForIt = []
        }
        defer { limit.cancel() }
        try await withCheckedThrowingContinuation { waitingForIt.append($0) }
    }

    func release() {
        held?.resume()
        held = nil
    }

    struct NeverReached: Error {}
}

extension NSWindow {
    /// The view of an update window: what says and offers all that a test reads of it.
    @MainActor func updateView(sourceLocation: SourceLocation = #_sourceLocation) throws -> UpdateView {
        try #require(contentView as? UpdateView, sourceLocation: sourceLocation)
    }
}

/// The tests' own `Held`, which the tests above and those of the install wait on.
struct HeldTests {
    /// A test whose code never comes to what is held would wait on it for ever, and the run with
    /// it, with nothing to say which test it was. The wait has a limit, and fails the test there.
    @Test func waitForWhatIsNeverReachedEndsAtItsLimitByFailing() async {
        let never = Held(limit: .milliseconds(20))

        await #expect(throws: Held.NeverReached.self) { try await never.isHeld() }
    }

    @Test func waitForWhatIsReachedEndsOnceItIs() async throws {
        let step = Held(limit: .seconds(10))
        let reaching = Task { await step.hold() }

        try await step.isHeld()

        await step.release()
        await reaching.value
    }
}

/// What a test's surroundings were asked to show, none of which they do: the windows to bring
/// forward, with what each said as it came, and the pages to open in the browser.
@MainActor
final class Shown {
    private(set) var windows: [NSWindow] = []
    private(set) var said: [[String]] = []
    private(set) var pages: [URL] = []

    func open(_ page: URL) {
        pages.append(page)
    }

    func bringForward(_ window: NSWindow) {
        windows.append(window)
        said.append((window.contentView as? UpdateView)?.said ?? [])
    }
}

extension UpdateView {
    /// What the window says, a line at a time.
    var said: [String] {
        [headline, detail, note].filter { !$0.isHidden }.map(\.stringValue)
    }

    /// What the window offers, a button at a time, the one that Return presses first.
    var offered: [String] {
        buttons.map(\.title)
    }
}
