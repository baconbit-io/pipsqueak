import AppKit
import Testing
@testable import Pipsqueak

/// Install and Relaunch, from the update window, against real bundles in a temporary folder: a
/// canned answer from GitHub, a download that is a zip the test made, and a relaunch that only
/// notes that it was asked for. Nothing here launches an app, reaches the network, shows a window
/// or touches a bundle outside that folder.
@MainActor
struct InstallAndRelaunchTests {
    // MARK: What the window offers for an update

    @Test func updateThatPipsqueakCanInstallIsOfferedWithInstallAndRelaunchLaterAndReleaseNotes() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let updater = Updater(surroundings: copy.surroundings(announcing: try release("0.3.0")))

            await updater.checkForUpdates()

            let view = try updater.window.updateView()
            #expect(view.said == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
            #expect(view.offered == ["Install and Relaunch", "Later", "Release Notes"])
            // Return installs, and Esc puts the update off.
            #expect(view.buttons.map(\.keyEquivalent) == ["\r", "\u{1b}", ""])
        }
    }

    /// An install that would fail is not offered. The window says what keeps Pipsqueak from
    /// replacing itself, and what it offers in its place is the release's page.
    @Test(arguments: [
        CannotInstallHere(
            "A build of your own", isRelease: false,
            sentence: "This copy is a build of your own, which Pipsqueak never replaces with a release."),
        CannotInstallHere(
            "A copy that runs from where it was unzipped",
            place: "AppTranslocation/2F9C52B4-3A0E-4C6B-9E57-0A1B7C3D9E11/d", lockingItsFolder: true,
            sentence: "Pipsqueak cannot update itself from where it was unzipped: "
                + "move it to Applications and open it from there."),
        CannotInstallHere(
            "A copy in a folder that cannot be written to", lockingItsFolder: true,
            sentence: "Pipsqueak cannot update itself here: your account may not change the app, "
                + "or the folder it is in."),
        CannotInstallHere(
            "A release without its zip", withItsZip: false,
            sentence: "Pipsqueak cannot install this release by itself: "
                + "it has no download that can be checked."),
    ])
    func updateThatPipsqueakCannotInstallHereSaysWhyNotAndOffersTheReleasesPage(_ copy: CannotInstallHere) async throws {
        try await withInstalledCopy(version: "0.2.0", in: copy.place) { installed in
            var latest = try release("0.3.0")
            if !copy.withItsZip {
                latest = Release(version: latest.version, page: latest.page, asset: nil)
            }
            let updater = Updater(surroundings: installed.surroundings(announcing: latest, isRelease: copy.isRelease))
            let folder = installed.bundle.deletingLastPathComponent()
            if copy.lockingItsFolder {
                try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
            }
            // The test's folder is removed in the end, which takes the right to write to all of it.
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }

            await updater.checkForUpdates()

            let view = try updater.window.updateView()
            #expect(view.said == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0.", copy.sentence])
            #expect(view.offered == ["Open Release Page", "Later"])
        }
    }

    /// Why Pipsqueak cannot install takes more than a line to say. It is given the lines it
    /// takes, and the window is the taller for them: nothing is cut short at its edge.
    @Test func windowThatSaysWhyPipsqueakCannotInstallIsAsLargeAsWhatItSays() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            @MainActor func windowAnnouncing(toAReleaseBuild isRelease: Bool) async throws -> (NSSize, UpdateView) {
                let updater = Updater(surroundings: copy.surroundings(
                    announcing: try release("0.3.0"), isRelease: isRelease))
                await updater.checkForUpdates()
                // The window's size is read before its view is asked for one: asking is enough
                // to have the window follow.
                let size = updater.window.contentRect(forFrameRect: updater.window.frame).size
                return (size, try updater.window.updateView())
            }

            let (installable, _) = try await windowAnnouncing(toAReleaseBuild: true)
            let (notInstallable, view) = try await windowAnnouncing(toAReleaseBuild: false)

            try #require(view.said.count == 3)
            #expect(notInstallable == view.fittingSize)
            #expect(view.note.fittingSize.height > view.detail.fittingSize.height)
            #expect(notInstallable.height > installable.height)
        }
    }

    /// The notes are there to be read before the release is installed. The window stays as it is
    /// meanwhile, with all that it offers, for whoever comes back from the browser.
    @Test func releaseNotesOpensTheReleasesPageInTheBrowserAndLeavesTheWindowOpen() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let shown = Shown()
            let updater = Updater(surroundings: copy.surroundings(announcing: try release("0.3.0"), shown: shown))
            let closes = CloseRecorder()
            updater.window.delegate = closes
            await updater.checkForUpdates()

            let view = try updater.window.updateView()
            try view.click("Release Notes")

            #expect(shown.pages.map(\.absoluteString) == ["https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"])
            #expect(closes.count == 0)
            #expect(view.offered == ["Install and Relaunch", "Later", "Release Notes"])
        }
    }

    // MARK: Install and Relaunch

    @Test func installAndRelaunchPutsTheNewVersionInPlaceAndAsksForOneRelaunchOfThatBundle() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let (built, published) = try await besideTheTest {
                let built = try copy.build(version: "0.3.0")
                return (built, try copy.publish("0.3.0", zipOf: built))
            }
            let updater = Updater(surroundings: copy.surroundings(
                announcing: published.release, serving: published.zip))
            await updater.checkForUpdates()

            let view = try updater.window.updateView()
            try view.click("Install and Relaunch")
            await updater.install?.value

            #expect(try version(of: copy.bundle) == "0.3.0")
            #expect(try contents(of: copy.bundle) == contents(of: built))
            #expect(await copy.relaunched.bundles.map(\.path) == [copy.bundle.path])
            #expect(await copy.downloads.addresses == [published.release.asset?.address])
        }
    }

    /// A download takes the time the connection gives it, and what follows it a moment more. The
    /// window says which of the two is under way, and has nothing to offer until it is done.
    @Test func windowSaysThatItIsDownloadingThenThatItIsInstallingAndOffersNothingMeanwhile() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await copy.publishTheNextRelease()
            let download = Held()
            let relaunch = Held()
            let updater = Updater(surroundings: copy.surroundings(
                announcing: published.release, serving: published.zip, holding: download, thenAtTheRelaunch: relaunch))
            await updater.checkForUpdates()
            let view = try updater.window.updateView()

            try view.click("Install and Relaunch")
            let install = updater.install
            try await download.isHeld()

            #expect(view.said == ["Downloading Pipsqueak 0.3.0…"])
            #expect(view.offered.isEmpty)
            #expect(!view.progress.isHidden)

            await download.release()
            try await relaunch.isHeld()

            #expect(view.said == ["Installing Pipsqueak 0.3.0…"])
            #expect(view.offered.isEmpty)
            #expect(!view.progress.isHidden)

            await relaunch.release()
            await install?.value
        }
    }

    // MARK: An install that is refused

    /// Whatever stops an install before the swap, the copy that is running is byte for byte what
    /// it was, and runs on. The window says what stopped it, and the release's page is there for
    /// an update by hand.
    @Test(arguments: RefusedInstall.all)
    func refusedInstallSaysWhatFailedOffersTheReleasesPageAndLeavesTheInstalledCopyAsItWas(
        _ refused: RefusedInstall
    ) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await besideTheTest { try refused.publish(copy) }
            let shown = Shown()
            var surroundings = copy.surroundings(announcing: published.release, serving: published.zip, shown: shown)
            if let download = refused.download {
                surroundings.download = { [downloads = copy.downloads] address, file in
                    await downloads.note(address, into: file)
                    return try await download(copy, published, file)
                }
            }
            let updater = Updater(surroundings: surroundings)
            await updater.checkForUpdates()
            let view = try updater.window.updateView()
            try #require(view.offered.first == "Install and Relaunch")
            let before = try snapshot(of: copy.bundle)
            let folder = copy.bundle.deletingLastPathComponent()
            if refused.losesTheRightToWriteBeforeTheClick {
                try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
            }
            // The test's folder is removed in the end, which takes the right to write to all of it.
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }

            try view.click("Install and Relaunch")
            await updater.install?.value

            #expect(view.said == ["Pipsqueak 0.3.0 was not installed", refused.sentence])
            #expect(view.offered == ["Open Release Page", "OK"])
            // Return leads to the page, and Esc puts the window away, as OK does.
            #expect(view.buttons.map(\.keyEquivalent) == ["\r", "\u{1b}"])
            #expect(view.progress.isHidden)
            #expect(try snapshot(of: copy.bundle) == before, "The installed bundle is not what it was")
            #expect(await copy.relaunched.bundles.isEmpty)
            await copy.expectNothingLeftBehind()

            try view.click("Open Release Page")
            #expect(shown.pages.map(\.absoluteString) == ["https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"])
        }
    }

    /// The one failure that comes after the swap: the new version is in place, and the copy that
    /// is running is the old one until it is quit and opened again. The window says so as it is,
    /// and does not send anyone to the release's page for what they already have.
    @Test func installThatCouldNotRelaunchSaysThatTheNewVersionIsInstalledAndHowToOpenIt() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await copy.publishTheNextRelease()
            var surroundings = copy.surroundings(announcing: published.release, serving: published.zip)
            surroundings.relaunch = { _ in throw CocoaError(.fileNoSuchFile) }
            let updater = Updater(surroundings: surroundings)
            await updater.checkForUpdates()
            let view = try updater.window.updateView()

            try view.click("Install and Relaunch")
            await updater.install?.value

            try #require(try version(of: copy.bundle) == "0.3.0")
            #expect(view.said == [
                "Pipsqueak 0.3.0 is installed",
                "Pipsqueak could not open again by itself: this is still version 0.2.0, "
                    + "until you quit it and open it again.",
            ])
            #expect(view.offered == ["OK"])
            #expect(view.progress.isHidden)
        }
    }

    /// The one failure that leaves the installed copy other than it was: macOS moved it aside for
    /// the new version, which did not come, and it could not be put back. The window does not say
    /// that it is still there. It says where it is, where macOS told, and offers the release's
    /// page as for any update that failed.
    @Test(arguments: [true, false])
    func installThatLeftTheInstalledCopyMovedAsideSaysSoAndWhereItIs(macOSTellsWhere: Bool) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await copy.publishTheNextRelease()
            let folder = copy.bundle.deletingLastPathComponent()
            var surroundings = copy.surroundings(announcing: published.release, serving: published.zip)
            surroundings.replace = { bundle, _ in
                let aside = try moveAside(bundle)
                // From here on nothing can be put back in the folder.
                try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
                throw replacementFailed(withTheOldBundleAt: macOSTellsWhere ? aside : nil)
            }
            // The test's folder is removed in the end, which takes the right to write to all of it.
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
            let updater = Updater(surroundings: surroundings)
            await updater.checkForUpdates()
            let view = try updater.window.updateView()

            try view.click("Install and Relaunch")
            await updater.install?.value

            let sentence = macOSTellsWhere
                ? "The new version could not be put in place, and the version you have was moved on the way: "
                    + "it is now at \(folder.path)/Pipsqueak.app.sb-dac16a08-5TlogD."
                : "The new version could not be put in place, and the version you have is no longer where it was."
            #expect(view.said == ["Pipsqueak 0.3.0 was not installed", sentence])
            #expect(view.offered == ["Open Release Page", "OK"])
            #expect(await copy.relaunched.bundles.isEmpty)
        }
    }

    // MARK: Nothing without being asked

    /// A release that Pipsqueak could install is announced, by the check on start and by a check
    /// by hand, and every answer to it is given but the one: its notes are opened, it is put off,
    /// its window is closed. Nothing is downloaded, and the copy that is running is what it was.
    @Test func nothingIsDownloadedOrInstalledUntilInstallAndRelaunchIsClicked() async throws {
        try await withDefaultsOfItsOwn { defaults in
            try await withInstalledCopy(version: "0.2.0") { copy in
                let published = try await copy.publishTheNextRelease()
                let shown = Shown()
                var surroundings = copy.surroundings(
                    announcing: published.release, serving: published.zip, shown: shown)
                surroundings.defaults = defaults
                let updater = Updater(surroundings: surroundings)
                let view = try updater.window.updateView()
                let before = try snapshot(of: copy.bundle)

                await updater.checkOnStart()
                try #require(shown.windows == [updater.window])
                try #require(view.offered == ["Install and Relaunch", "Later", "Release Notes"])
                try view.click("Release Notes")
                try view.click("Later")
                await updater.checkForUpdates()
                try #require(view.offered == ["Install and Relaunch", "Later", "Release Notes"])
                updater.window.performClose(nil)

                #expect(updater.install == nil)
                #expect(await copy.downloads.addresses.isEmpty)
                #expect(await copy.relaunched.bundles.isEmpty)
                #expect(try snapshot(of: copy.bundle) == before, "The installed bundle is not what it was")
            }
        }
    }

    // MARK: One thing at a time

    /// Whoever chooses Check for Updates… during an install has lost sight of its window, and the
    /// window is what they are given. GitHub is not asked again, and the install goes on as it was.
    @Test func checkForUpdatesChosenDuringAnInstallBringsTheWindowForwardAndStartsNothing() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await copy.publishTheNextRelease()
            let shown = Shown()
            let asked = Asked()
            let download = Held()
            var surroundings = copy.surroundings(
                announcing: published.release, serving: published.zip, shown: shown, holding: download)
            let answer = surroundings.fetch
            surroundings.fetch = { address in
                await asked.note(address)
                return try await answer(address)
            }
            let updater = Updater(surroundings: surroundings)
            await updater.checkForUpdates()
            let view = try updater.window.updateView()
            try view.click("Install and Relaunch")
            let install = updater.install
            try await download.isHeld()

            await updater.checkForUpdates()

            #expect(await asked.addresses.count == 1)
            #expect(shown.windows == [updater.window, updater.window])
            #expect(view.said == ["Downloading Pipsqueak 0.3.0…"])

            await download.release()
            await install?.value

            #expect(try version(of: copy.bundle) == "0.3.0")
            #expect(await copy.downloads.addresses.count == 1)
            #expect(await copy.relaunched.bundles.count == 1)
        }
    }

    /// While an install is under way its window has no button, and closing it is how the install
    /// is called off: nothing is put in the place of the copy that is running. The download ends
    /// as it will, by giving the zip all the same or as a request that was cancelled. Neither has
    /// anything installed, and neither has the window say that something failed.
    @Test(arguments: [DownloadCalledOff.givesTheZip, .endsAsCancelled])
    func closingTheUpdateWindowDuringAnInstallCallsItOffAndLeavesTheInstalledCopyAsItWas(
        _ ending: DownloadCalledOff
    ) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await copy.publishTheNextRelease()
            let download = Held()
            let updater = Updater(surroundings: copy.surroundings(
                announcing: published.release, serving: published.zip, holding: download, thenEndingAs: ending))
            await updater.checkForUpdates()
            let view = try updater.window.updateView()
            let before = try snapshot(of: copy.bundle)
            try view.click("Install and Relaunch")
            let install = try #require(updater.install)
            try await download.isHeld()

            // As its close button does, and ⌘W.
            updater.window.performClose(nil)
            await download.release()
            await install.value

            // What the window said as it closed: nothing was said in it since.
            #expect(view.said == ["Downloading Pipsqueak 0.3.0…"])
            #expect(try snapshot(of: copy.bundle) == before, "The installed bundle is not what it was")
            #expect(await copy.relaunched.bundles.isEmpty)
            await copy.expectNothingLeftBehind()
        }
    }

    /// Closing the window calls an install off up to the swap, and not after it. Closed as the swap
    /// is made, the window still has something to say where the install leaves the copy that is
    /// installed changed: moved aside, or replaced by a new version that is not the one running.
    /// It opens again to say so, as it would have said it open.
    @Test(arguments: [EndPastTheSwap.installedCopyMovedAside, .newVersionNotOpened])
    func installWhoseWindowWasClosedAsItsSwapWasMadeOpensItAgainToSayWhatItLeftChanged(
        _ ending: EndPastTheSwap
    ) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await copy.publishTheNextRelease()
            let folder = copy.bundle.deletingLastPathComponent()
            let shown = Shown()
            let meanwhile = UserMeanwhile()
            var surroundings = copy.surroundings(announcing: published.release, serving: published.zip, shown: shown)
            ending.happen(in: &surroundings, closingTheWindowFrom: meanwhile)
            // The test's folder is removed in the end, which takes the right to write to all of it.
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
            let updater = Updater(surroundings: surroundings)
            meanwhile.updater = updater
            await updater.checkForUpdates()
            let view = try updater.window.updateView()

            try view.click("Install and Relaunch")
            await updater.install?.value

            #expect(view.said == ending.says(of: copy))
            #expect(view.offered == ending.offers)
            #expect(shown.windows == [updater.window, updater.window])
            #expect(updater.install == nil)
            #expect(await copy.relaunched.bundles.count == (ending == .newVersionNotOpened ? 1 : 0))
        }
    }

    /// A swap that failed with nothing moved leaves the copy that is installed as it was, as a
    /// refusal does: whoever closed the window as it was made has called the install off, and is
    /// not called back to be told of it.
    @Test func installWhoseWindowWasClosedAsItsSwapFailedWithNothingMovedSaysNothingMore() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await copy.publishTheNextRelease()
            let shown = Shown()
            let meanwhile = UserMeanwhile()
            var surroundings = copy.surroundings(announcing: published.release, serving: published.zip, shown: shown)
            surroundings.replace = { _, _ in
                meanwhile.closeTheWindow()
                throw replacementFailed(withTheOldBundleAt: nil)
            }
            let updater = Updater(surroundings: surroundings)
            meanwhile.updater = updater
            await updater.checkForUpdates()
            let view = try updater.window.updateView()
            let before = try snapshot(of: copy.bundle)

            try view.click("Install and Relaunch")
            await updater.install?.value

            // What the window said as it closed: nothing was said in it since.
            #expect(view.said == ["Installing Pipsqueak 0.3.0…"])
            #expect(shown.windows == [updater.window])
            #expect(updater.install == nil)
            #expect(try snapshot(of: copy.bundle) == before, "The installed bundle is not what it was")
            #expect(await copy.relaunched.bundles.isEmpty)
        }
    }

    /// Check for Updates… chosen as such an install ends waits for that end, as it does for any
    /// install that was called off. The window then says what the install left changed: GitHub's
    /// answer is not put in its place, and GitHub is not asked.
    @Test func checkForUpdatesChosenAsAnInstallThatLeftTheCopyMovedAsideEndsLeavesTheWindowToIt() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await copy.publishTheNextRelease()
            let folder = copy.bundle.deletingLastPathComponent()
            let shown = Shown()
            let asked = Asked()
            let meanwhile = UserMeanwhile()
            var surroundings = copy.surroundings(announcing: published.release, serving: published.zip, shown: shown)
            let answer = surroundings.fetch
            surroundings.fetch = { address in
                await asked.note(address)
                return try await answer(address)
            }
            EndPastTheSwap.installedCopyMovedAside.happen(in: &surroundings, closingTheWindowFrom: meanwhile) {
                meanwhile.chooseCheckForUpdates()
            }
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
            let updater = Updater(surroundings: surroundings)
            meanwhile.updater = updater
            await updater.checkForUpdates()
            let view = try updater.window.updateView()

            try view.click("Install and Relaunch")
            await updater.install?.value
            await meanwhile.check?.value

            #expect(await asked.addresses.count == 1)
            #expect(view.said == EndPastTheSwap.installedCopyMovedAside.says(of: copy))
            #expect(view.offered == ["Open Release Page", "OK"])
            #expect(shown.windows == [updater.window, updater.window, updater.window])
            #expect(updater.install == nil)
        }
    }

    /// One check or install at a time, whatever the window does. An install that was called off is
    /// not over at once: its download has yet to stop, and what it made on its way to be cleared
    /// away. Check for Updates… chosen meanwhile has its window at once, and its answer once the
    /// install has ended: GitHub is not asked while anything of the install is still under way,
    /// and so no second install can be asked for beside the first.
    @Test(arguments: [DownloadCalledOff.givesTheZip, .endsAsCancelled])
    func checkForUpdatesChosenBeforeAnInstallThatWasCalledOffHasEndedWaitsForItsEnd(
        _ ending: DownloadCalledOff
    ) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try await copy.publishTheNextRelease()
            let shown = Shown()
            let asked = Asked()
            let download = Held()
            var surroundings = copy.surroundings(
                announcing: published.release, serving: published.zip, shown: shown, holding: download,
                thenEndingAs: ending)
            let answer = surroundings.fetch
            surroundings.fetch = { address in
                await asked.note(address)
                // The first time, nothing is installing yet. From then on, whenever GitHub is
                // asked, the install before it is over, down to the folder it made.
                await copy.expectNothingLeftBehind()
                return try await answer(address)
            }
            let updater = Updater(surroundings: surroundings)
            await updater.checkForUpdates()
            let view = try updater.window.updateView()
            let before = try snapshot(of: copy.bundle)
            try view.click("Install and Relaunch")
            let install = try #require(updater.install)
            try await download.isHeld()
            updater.window.performClose(nil)

            let check = Task { await updater.checkForUpdates() }
            // Long enough for a check that did not wait to have asked GitHub: asking is all that
            // it would have had to do.
            try await Task.sleep(for: .milliseconds(100))

            #expect(shown.windows == [updater.window, updater.window])
            #expect(view.said == ["Checking for updates…"])
            #expect(await asked.addresses.count == 1)

            await download.release()
            await check.value
            await install.value

            #expect(await asked.addresses.count == 2)
            #expect(view.said == ["Pipsqueak 0.3.0 is available", "You have version 0.2.0."])
            #expect(view.offered == ["Install and Relaunch", "Later", "Release Notes"])
            #expect(try snapshot(of: copy.bundle) == before, "The installed bundle is not what it was")
            #expect(await copy.relaunched.bundles.isEmpty)
        }
    }
}

/// How a download ends once the install it is for has been called off.
enum DownloadCalledOff: Sendable {
    /// It was all but down, and gives the zip.
    case givesTheZip
    /// It is cut short, as the session cuts a request whose task is cancelled.
    case endsAsCancelled
}

/// How an install ends whose window was closed as its swap was made, where it leaves the copy that
/// is installed changed.
enum EndPastTheSwap: Sendable {
    /// macOS moved the installed copy aside for the new version, which did not come, and it could
    /// not be put back.
    case installedCopyMovedAside
    /// The new version is in place, and the relaunch could not be set going.
    case newVersionNotOpened

    /// Has the swap end so in `surroundings`, the window closed from `meanwhile` as it is made,
    /// and `alsoMeanwhile` done after that. In the app the window is closed once the swap is made,
    /// before the install has ended: no window closes in the middle of a swap.
    @MainActor func happen(
        in surroundings: inout UpdaterSurroundings, closingTheWindowFrom meanwhile: UserMeanwhile,
        alsoMeanwhile: @escaping @MainActor @Sendable () -> Void = {}
    ) {
        switch self {
        case .installedCopyMovedAside:
            surroundings.replace = { bundle, _ in
                meanwhile.closeTheWindow()
                alsoMeanwhile()
                let aside = try moveAside(bundle)
                // From here on nothing can be put back in the folder.
                try FileManager.default.setAttributes(
                    [.posixPermissions: 0o555], ofItemAtPath: bundle.deletingLastPathComponent().path)
                throw replacementFailed(withTheOldBundleAt: aside)
            }
        case .newVersionNotOpened:
            surroundings.replace = { bundle, new in
                meanwhile.closeTheWindow()
                alsoMeanwhile()
                return try UpdaterSurroundings.replaceItem(bundle, with: new)
            }
            let note = surroundings.relaunch
            surroundings.relaunch = { bundle in
                try await note(bundle)
                throw CocoaError(.fileNoSuchFile)
            }
        }
    }

    /// What the window says once the install has ended.
    func says(of copy: InstalledCopy) -> [String] {
        switch self {
        case .installedCopyMovedAside:
            [
                "Pipsqueak 0.3.0 was not installed",
                "The new version could not be put in place, and the version you have was moved on the way: "
                    + "it is now at \(copy.bundle.deletingLastPathComponent().path)/\(nameMacOSMovesABundleAsideTo).",
            ]
        case .newVersionNotOpened:
            [
                "Pipsqueak 0.3.0 is installed",
                "Pipsqueak could not open again by itself: this is still version 0.2.0, "
                    + "until you quit it and open it again.",
            ]
        }
    }

    /// What the window offers then.
    var offers: [String] {
        switch self {
        case .installedCopyMovedAside: ["Open Release Page", "OK"]
        case .newVersionNotOpened: ["OK"]
        }
    }
}

/// What the user does while a step of an install is under way, from within that step: the
/// surroundings the step is in are made before the updater, which is handed it once it is made.
@MainActor
final class UserMeanwhile {
    var updater: Updater?
    /// Check for Updates…, where it was chosen.
    private(set) var check: Task<Void, Never>?

    /// As its close button does, and ⌘W.
    func closeTheWindow() {
        updater?.window.performClose(nil)
    }

    func chooseCheckForUpdates() {
        check = Task { @MainActor [updater] in await updater?.checkForUpdates() }
    }
}

/// An install that is refused: what makes it so, and the sentence the window has for it.
struct RefusedInstall: Sendable, CustomTestStringConvertible {
    let testDescription: String
    let sentence: String
    /// Publishes release 0.3.0 for the copy given: as the pipeline does, unless the refusal is of
    /// what the release holds.
    var publish: @Sendable (InstalledCopy) throws -> Published = { copy in
        try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
    }
    /// How the download answers, where it does not simply give the zip that was published: handed
    /// the file to put it in, it gives the status of its answer, or throws as a request that got
    /// none.
    var download: (@Sendable (InstalledCopy, Published, URL) async throws -> Int)?
    /// The folder the copy is in can be written to when the release is announced, and no longer
    /// when Install and Relaunch is clicked.
    var losesTheRightToWriteBeforeTheClick = false

    static let all: [RefusedInstall] = [
        RefusedInstall(
            testDescription: "No connection", sentence: "This Mac is not connected to the internet.",
            download: { _, _, _ in throw URLError(.notConnectedToInternet) }),
        RefusedInstall(
            testDescription: "No answer to the download", sentence: "The download got no answer.",
            download: { _, _, _ in throw URLError(.timedOut) }),
        RefusedInstall(
            testDescription: "A download that cannot be saved",
            sentence: "The download could not be saved to the disk Pipsqueak is on.",
            download: { _, _, _ in throw CocoaError(.fileWriteOutOfSpace) }),
        RefusedInstall(
            testDescription: "An error status", sentence: "The download was answered with an error (404).",
            download: { _, published, file in
                try FileManager.default.copyItem(at: published.zip, to: file)
                return 404
            }),
        RefusedInstall(
            testDescription: "A download that does not match its digest",
            sentence: "The download is not the file GitHub lists for this release.",
            publish: { copy in
                let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
                let listed = Release(
                    version: published.release.version, page: published.release.page,
                    asset: Release.Asset(
                        address: try #require(published.release.asset?.address),
                        // The SHA-256 of no bytes at all.
                        sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"))
                return Published(release: listed, zip: published.zip)
            }),
        RefusedInstall(
            testDescription: "A download that is not a zip", sentence: "The download could not be unpacked.",
            publish: { copy in try copy.publish("0.3.0", download: Data("<!doctype html>".utf8)) }),
        RefusedInstall(
            testDescription: "A zip of something else", sentence: "The download holds something other than Pipsqueak.",
            publish: { copy in try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0", named: "Other.app")) }),
        RefusedInstall(
            testDescription: "An app of another identifier", sentence: "The app in the download is not Pipsqueak.",
            publish: { copy in
                try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0", identifier: "io.baconbit.squeaker"))
            }),
        RefusedInstall(
            testDescription: "An app of another version", sentence: "The app in the download is not version 0.3.0.",
            publish: { copy in try copy.publish("0.3.0", zipOf: copy.build(version: "0.4.0")) }),
        RefusedInstall(
            testDescription: "An app changed after it was signed",
            sentence: "The app in the download is not what was signed.",
            publish: { copy in
                let built = try copy.build(version: "0.3.0")
                try Change.resourceChanged.make(in: built)
                return try copy.publish("0.3.0", zipOf: built)
            }),
        RefusedInstall(
            testDescription: "An app that does not say which macOS it needs",
            sentence: "The app in the download does not say which macOS it needs.",
            publish: { copy in try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0", minimumMacOS: nil)) }),
        RefusedInstall(
            testDescription: "An app for a later macOS than this Mac runs",
            sentence: "Version 0.3.0 needs macOS 27.0 or later, and this Mac has an earlier one.",
            publish: { copy in try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0", minimumMacOS: "27.0")) }),
        RefusedInstall(
            testDescription: "A swap that cannot be made",
            sentence: "The new version could not be put in place of the one you have.",
            // The right to write was there when the install was asked for, and is gone by the time
            // the zip is down.
            download: { copy, published, file in
                try FileManager.default.copyItem(at: published.zip, to: file)
                try FileManager.default.setAttributes(
                    [.posixPermissions: 0o555], ofItemAtPath: copy.bundle.deletingLastPathComponent().path)
                return 200
            }),
        RefusedInstall(
            testDescription: "A folder that can no longer be written to",
            sentence: "Pipsqueak cannot update itself here: your account may not change the app, "
                + "or the folder it is in.",
            losesTheRightToWriteBeforeTheClick: true),
    ]
}

extension UpdateView {
    /// Clicks the button of the window that goes by this title.
    func click(_ title: String, sourceLocation: SourceLocation = #_sourceLocation) throws {
        try #require(buttons.first { $0.title == title }, sourceLocation: sourceLocation).performClick(nil)
    }
}

/// A copy that cannot install the release it is told of: where it is and what it is, and the
/// sentence the window has for it.
struct CannotInstallHere: Sendable, CustomTestStringConvertible {
    let testDescription: String
    var place = "Applications"
    var isRelease = true
    var lockingItsFolder = false
    var withItsZip = true
    let sentence: String

    init(
        _ description: String, place: String = "Applications", isRelease: Bool = true,
        lockingItsFolder: Bool = false, withItsZip: Bool = true, sentence: String
    ) {
        testDescription = description
        self.place = place
        self.isRelease = isRelease
        self.lockingItsFolder = lockingItsFolder
        self.withItsZip = withItsZip
        self.sentence = sentence
    }
}

extension InstalledCopy {
    /// Publishes release 0.3.0 as the pipeline does, built beside the test.
    func publishTheNextRelease() async throws -> Published {
        try await besideTheTest { try publish("0.3.0", zipOf: build(version: "0.3.0")) }
    }

    /// What the updater is handed where the release given is the latest: GitHub lists it with its
    /// zip and the digest of the zip, and the download of the zip is `zip`, or fails where there is
    /// none. What it is asked to show goes to `shown`.
    ///
    /// The download is kept waiting at `download`, before any of it has come, and the relaunch at
    /// `relaunch`, once it has been asked for, where a test has the install stop there. Let go, the
    /// download gives the zip, unless it is to end as `ending` says, for an install that was
    /// called off meanwhile.
    @MainActor func surroundings(
        announcing release: Release, serving zip: URL? = nil, isRelease: Bool = true, shown: Shown? = nil,
        holding download: Held? = nil, thenEndingAs ending: DownloadCalledOff = .givesTheZip,
        thenAtTheRelaunch relaunch: Held? = nil
    ) -> UpdaterSurroundings {
        var surroundings = surroundings(isRelease: isRelease) { file in
            await download?.hold()
            guard ending == .givesTheZip else { throw URLError(.cancelled) }
            guard let zip else { throw URLError(.fileDoesNotExist) }
            try FileManager.default.copyItem(at: zip, to: file)
            return 200
        }
        let answer = gitHubAnswer(listing: release)
        surroundings.fetch = { _ in (200, Data(answer.utf8)) }
        surroundings.openPage = { shown?.open($0) }
        surroundings.bringForward = { shown?.bringForward($0) }
        let note = surroundings.relaunch
        surroundings.relaunch = { bundle in
            try await note(bundle)
            await relaunch?.hold()
        }
        return surroundings
    }
}

/// GitHub's answer for a release that is the latest, with the zip it has, if it has one, under the
/// digest the release gives for it.
func gitHubAnswer(listing release: Release) -> String {
    let tag = "v\(release.version)"
    let assets = release.asset.map { asset in
        [gitHubAsset(named: "Pipsqueak-\(release.version).zip", in: tag, digest: #""sha256:\#(asset.sha256)""#)]
    }
    return gitHubAnswer(tag: tag, assets: assets ?? [])
}
