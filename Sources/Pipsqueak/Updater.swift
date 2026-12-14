import AppKit

/// The updater as the app sees it: it checks for a newer release as Pipsqueak opens and when it
/// is asked to, says what it found in a window of its own, the update window, and installs the
/// release from there, once Install and Relaunch is clicked and never before.
@MainActor
final class Updater {
    private let surroundings: UpdaterSurroundings
    private lazy var view = UpdateView(build: surroundings.build) { [weak self] in self?.take($0) }
    /// The update window, one more of those that open beside the player. Its title names the app,
    /// as that of Settings does: it opens over whichever app is in front.
    private(set) lazy var window: AuxiliaryWindow = {
        let window = AuxiliaryWindow(title: "Pipsqueak Update", content: view)
        // However it closes: by its close button, by ⌘W, or by one of the buttons that answer
        // it. Nothing takes this away again: the updater is there for as long as the app is.
        NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: window, queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.windowWillClose() }
        }
        return window
    }()
    /// What is under way, where something is: a check, or an install. One thing at a time: while
    /// it is under way, asking for another starts nothing.
    private var underWay: Work?

    private enum Work: Equatable {
        /// The check made as Pipsqueak opened, with nobody waiting for it: it tells of an update,
        /// and of nothing else.
        case checkOnStart
        /// A check that someone asked for, and is waiting for: what it finds goes in the window,
        /// whatever it is.
        case awaitedCheck
        /// An install, asked for in the window.
        case install(Task<Void, Never>)
        /// An install whose window was closed, which calls it off. It is under way all the same
        /// until it has ended: its download has yet to stop, what it made on its way is still
        /// there, and one that was past its last look at being called off goes on to its relaunch.
        case installCalledOff(Task<Void, Never>)
    }

    /// The install that is under way, where one is, for whoever is to wait for its end.
    var install: Task<Void, Never>? {
        switch underWay {
        case .install(let install), .installCalledOff(let install): install
        case nil, .checkOnStart, .awaitedCheck: nil
        }
    }

    /// How long Pipsqueak leaves GitHub, and its user, alone after a check on start that got an
    /// answer: a day.
    private static let timeBetweenChecksOnStart: TimeInterval = 24 * 60 * 60

    init(surroundings: UpdaterSurroundings) {
        self.surroundings = surroundings
    }

    /// Check for Updates…, chosen by hand: asks GitHub whatever the setting says of checking when
    /// Pipsqueak opens, and however lately it did, and always answers, in the window. Asked again
    /// while a check or an install is under way, it brings the window forward and asks nothing.
    /// Asked while an install that was called off has yet to end, it waits for that end, with the
    /// window saying that it is checking, and asks then, unless the install left the copy that is
    /// installed changed: the window says that instead. Returns once the window has the answer, or
    /// at once where what is under way is not its own.
    func checkForUpdates() async {
        let alreadyUnderWay = underWay
        switch alreadyUnderWay {
        case nil, .checkOnStart, .installCalledOff:
            // From here on someone is waiting for an answer. Where the check on start is under
            // way, it is the one that answers: it has nothing on screen so far, and left to itself
            // it would say nothing of an answer that is not an update.
            underWay = .awaitedCheck
            show(.checking)
        case .awaitedCheck, .install:
            // The window already says what is under way.
            break
        }
        surroundings.bringForward(window)
        switch alreadyUnderWay {
        case nil:
            break
        case .installCalledOff(let install):
            // One thing at a time: GitHub is asked once the install has ended, and not before.
            await install.value
            // Nor at all where the install, ending, left the copy that is installed changed: the
            // window says that, in place of an answer, and this check is no longer under way.
            guard underWay == .awaitedCheck else { return }
        case .checkOnStart, .awaitedCheck, .install:
            return
        }
        let outcome = await UpdateCheck.run(in: surroundings)
        underWay = nil
        answer(outcome)
    }

    /// The check on start, which Pipsqueak makes by itself as it opens: with the setting on, in a
    /// release build, and once a day at most. It shows nothing unless it finds an update, which it
    /// announces in the window that Check for Updates… opens. Returns once the check has ended, or
    /// at once where none is to be made.
    func checkOnStart() async {
        let now = surroundings.now()
        guard underWay == nil, checksOnStart(at: now) else { return }
        underWay = .checkOnStart
        let outcome = await UpdateCheck.run(in: surroundings)
        // Check for Updates… may have been chosen in the meantime.
        let isAwaited = underWay == .awaitedCheck
        underWay = nil
        switch outcome {
        case .update, .upToDate: surroundings.defaults.lastUpdateCheck = now
        // A check that could not tell is not the day's check: the next start tries again.
        case .failed: break
        }
        if isAwaited {
            answer(outcome)
        } else if case .update(let release) = outcome {
            announce(release)
            surroundings.bringForward(window)
        }
    }

    /// Whether Pipsqueak is to check by itself, opening at `now`. Not with the setting off; not in
    /// a build of your own, which is the work its builder is testing and not to be interrupted
    /// with a release, unless the surroundings count it as a release build, as they do a debug
    /// build pointed at a feed of its own; and not within a day of the last such check that got
    /// an answer.
    private func checksOnStart(at now: Date) -> Bool {
        guard surroundings.defaults.checksForUpdatesOnStart, surroundings.build.isRelease else { return false }
        guard let last = surroundings.defaults.lastUpdateCheck else { return true }
        // A check dated after now was made while the clock was ahead. Taken at its word it would
        // keep Pipsqueak from checking until the clock caught up with it, so it counts as none.
        return !(0..<Self.timeBetweenChecksOnStart).contains(now.timeIntervalSince(last))
    }

    /// Says what a check found, to whoever is waiting for it.
    private func answer(_ outcome: UpdateCheck.Outcome) {
        // The answer goes in the window where the window is, and does not bring it forward again:
        // that would take the keyboard from whatever the user went on with while GitHub answered.
        switch outcome {
        case .update(let release): announce(release)
        case .upToDate: show(.upToDate)
        case .failed(let failure): show(.checkFailed(failure))
        }
    }

    /// Tells of a release newer than the copy that is running, and offers to install it where
    /// Pipsqueak can. Where it cannot, the release's page is what the window offers.
    private func announce(_ release: Release) {
        show(.available(release, cannotInstall: UpdateInstall.obstacle(to: release, in: surroundings)))
    }

    /// Has the window show `state`, at the size of it: the states are not all of a height.
    private func show(_ state: UpdateView.State) {
        view.show(state)
        window.sizeToContent()
    }

    /// Install and Relaunch, clicked in the window: the one way an install is ever started. The
    /// window says how it is getting on, and what stopped it where something does.
    private func installAndRelaunch(_ release: Release) {
        guard underWay == nil else { return }
        show(.downloading(release))
        underWay = .install(Task {
            let outcome = await UpdateInstall.run(release, in: surroundings) { @MainActor in
                if !Task.isCancelled { self.show(.installing(release)) }
            }
            let calledOff = Task.isCancelled
            // An install that was called off has nothing to say where it leaves the copy that is
            // installed as it was: its window was closed for that. Where it does not, as it can
            // once it was past the swap, the window has to say so all the same.
            guard case .failed(let failure) = outcome, !calledOff || !failure.leavesTheInstalledCopyAsItWas else {
                // Called off, only now is the updater free of it, unless Check for Updates… was
                // chosen meanwhile: that check is what is under way then, and was waiting for this.
                // Otherwise the release is in place and its relaunch was asked for, which quits
                // this copy: the window says that it is installing until it goes.
                if case .installCalledOff = underWay { underWay = nil }
                return
            }
            // Over a check that was waiting for this: the copy that is installed comes first.
            underWay = nil
            show(.installFailed(failure, release))
            // The window was closed, and this is not to be found out later.
            if calledOff { surroundings.bringForward(window) }
        })
    }

    /// The window is closing. While an install is under way it has no button, and closing it is
    /// how the install is called off: it stops before the swap, with the copy that is running as
    /// it was. An install that is past the swap goes on to its relaunch, and where it then leaves
    /// the copy that is installed changed, the window opens again to say so. Either way it is still
    /// under way until it has ended, and nothing else is started beside it.
    private func windowWillClose() {
        guard case .install(let install) = underWay else { return }
        install.cancel()
        underWay = .installCalledOff(install)
    }

    /// A button of the window was clicked.
    private func take(_ offer: UpdateView.Offer) {
        switch offer {
        case .installAndRelaunch(let release):
            installAndRelaunch(release)
            // The window stays, and says how the install is getting on.
            return
        case .releaseNotes(let page):
            surroundings.openPage(page)
            // The notes are read before the release is installed, or put off: the window is still
            // to be answered, and stays for whoever comes back from the browser.
            return
        case .openReleasePage(let page):
            surroundings.openPage(page)
        case .later, .ok:
            break
        }
        // The window has had its answer.
        window.close()
    }
}
