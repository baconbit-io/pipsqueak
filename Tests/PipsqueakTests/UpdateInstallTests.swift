import CryptoKit
import Foundation
import os
import Testing
@testable import Pipsqueak

/// The install, against real bundles: each test makes small app bundles in a temporary folder of
/// its own, signs them ad hoc and zips them with `ditto`, as scripts/package.sh does, and installs
/// one over another. Nothing here launches an app, reaches the network, or touches a bundle
/// outside that folder.
struct UpdateInstallTests {
    // MARK: Where Pipsqueak can install

    @Test func releaseBuildThatCanWriteToItsBundleAndItsFolderCanInstallARelease() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let update = try release("0.3.0")
            #expect(UpdateInstall.obstacle(to: update, in: copy.surroundings()) == nil)
        }
    }

    /// Whoever built Pipsqueak themselves is testing that build: it is never replaced by a release.
    @Test func buildOfYourOwnCannotInstall() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let surroundings = copy.surroundings(isRelease: false)

            try await copy.expectObstacle(.buildOfYourOwn, to: try release("0.3.0"), in: surroundings)
        }
    }

    /// A copy opened from where its zip was unpacked runs from a copy macOS made of it elsewhere,
    /// under a path like this one, which cannot be written to. That is not the reason to give:
    /// moving the app to Applications is what mends it, not a right to write.
    @Test func copyOnATranslocatedPathCannotInstall() async throws {
        let place = "AppTranslocation/2F9C52B4-3A0E-4C6B-9E57-0A1B7C3D9E11/d"
        try await withInstalledCopy(version: "0.2.0", in: place) { copy in
            try await withoutTheRightToWrite(to: copy.bundle.deletingLastPathComponent()) {
                try await copy.expectObstacle(.translocated, to: try release("0.3.0"), in: copy.surroundings())
            }
        }
    }

    /// The swap takes both: the folder, to put one bundle in the place of the other, and the
    /// bundle, to take the old one apart.
    @Test(arguments: [false, true])
    func copyThatCannotWriteToItsFolderOrToItsBundleCannotInstall(lockingTheBundle: Bool) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let locked = lockingTheBundle ? copy.bundle : copy.bundle.deletingLastPathComponent()
            try await withoutTheRightToWrite(to: locked) {
                try await copy.expectObstacle(.notWritable, to: try release("0.3.0"), in: copy.surroundings())
            }
        }
    }

    /// Such a release is announced all the same, for its page.
    @Test func releaseWithoutItsZipOrADigestForItCannotBeInstalled() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let page = try #require(URL(string: "https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"))
            let announced = Release(version: Version(0, 3, 0), page: page, asset: nil)

            try await copy.expectObstacle(.noAsset, to: announced, in: copy.surroundings())
        }
    }

    // MARK: An install that ends well

    @Test func installPutsTheNewVersionInPlaceAndAsksForOneRelaunchOfThatBundle() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let built = try copy.build(version: "0.3.0")
            let published = try copy.publish("0.3.0", zipOf: built)

            let outcome = await copy.install(published)

            #expect(outcome == .installed)
            #expect(try version(of: copy.bundle) == "0.3.0")
            #expect(try contents(of: copy.bundle) == contents(of: built))
            // Whole, as the tool that signed it sees it, and not only as the install does.
            try run("/usr/bin/codesign", "--verify", "--deep", "--strict", copy.bundle.path)
            #expect(await copy.relaunched.bundles.map(\.path) == [copy.bundle.path])
            #expect(await copy.downloads.addresses == [published.release.asset?.address])
        }
    }

    /// The old bundle let only its owner in. Nothing of that passes to the new one, which is as
    /// its release made it, down to who may open it.
    @Test func bundleInPlaceIsTheNewOneInAllOfItWithNothingKeptOfTheOld() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: copy.bundle.path)
            let built = try copy.build(version: "0.3.0")
            let published = try copy.publish("0.3.0", zipOf: built)

            #expect(await copy.install(published) == .installed)

            #expect(try contents(of: copy.bundle)[""]?.permissions == 0o755)
            #expect(try contents(of: copy.bundle) == contents(of: built))
        }
    }

    /// The zip and what was unpacked from it are in a folder the install makes for them, and the
    /// folder goes when the install is done. Every refusal below is held to the same.
    @Test func installThatEndsWellLeavesNothingBehindInItsTemporaryFolder() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))

            #expect(await copy.install(published) == .installed)

            #expect(await copy.downloads.files.count == 1)
            await copy.expectNothingLeftBehind()
        }
    }

    /// More installs at once than the Mac has cores, as these tests run side by side: none waits
    /// for work that only a thread another of them holds could do. Where one did, this test would
    /// not fail. It would never end.
    @Test func installsSideBySideAllEnd() async throws {
        try await withInstalledCopy(version: "0.2.0") { first in
            let published = try first.publish("0.3.0", zipOf: first.build(version: "0.3.0"))
            let copies = try (1...ProcessInfo.processInfo.activeProcessorCount * 4).map { number in
                let bundle = first.folder.appendingPathComponent("Applications-\(number)/Pipsqueak.app")
                try FileManager.default.createDirectory(
                    at: bundle.deletingLastPathComponent(), withIntermediateDirectories: true)
                try FileManager.default.copyItem(at: first.bundle, to: bundle)
                return InstalledCopy(folder: first.folder, bundle: bundle, version: first.version)
            }

            let outcomes = await withTaskGroup(of: UpdateInstall.Outcome.self) { group in
                for copy in copies { group.addTask { await copy.install(published) } }
                return await group.reduce(into: []) { $0.append($1) }
            }

            #expect(outcomes == Array(repeating: .installed, count: copies.count))
        }
    }

    // MARK: Step 1, the download

    /// The Mac is offline, or its connection dropped with the zip half way down: what there is of
    /// it is not kept.
    @Test(arguments: [URLError.Code.notConnectedToInternet, .networkConnectionLost])
    func downloadWithNoConnectionIsRefusedAsNoConnection(_ code: URLError.Code) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            let zip = try Data(contentsOf: published.zip)
            let surroundings = copy.surroundings { file in
                try zip.prefix(zip.count / 2).write(to: file)
                throw URLError(code)
            }

            try await copy.expectRefusal(.noConnection) { await UpdateInstall.run(published.release, in: surroundings) }
        }
    }

    /// A connection, and no answer over it.
    @Test(arguments: [
        URLError.Code.timedOut, .cannotFindHost, .cannotConnectToHost, .secureConnectionFailed, .badServerResponse,
    ])
    func downloadThatGetsNoAnswerIsRefusedAsNoAnswer(_ code: URLError.Code) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let surroundings = copy.surroundings { _ in throw URLError(code) }

            try await copy.expectRefusal(.noAnswer) { try await UpdateInstall.run(release("0.3.0"), in: surroundings) }
        }
    }

    /// The answer came, and there was no keeping it: the disk the app is on is full, or the folder
    /// the install made there could not be written to. That is no download that got no answer,
    /// which would send whoever reads of it to their connection in place of their disk.
    @Test(arguments: [CocoaError.Code.fileWriteOutOfSpace, .fileWriteNoPermission])
    func downloadThatCannotBeSavedIsRefusedAsSuch(_ code: CocoaError.Code) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let surroundings = copy.surroundings { _ in throw CocoaError(code) }

            try await copy.expectRefusal(.cannotSaveDownload) {
                try await UpdateInstall.run(release("0.3.0"), in: surroundings)
            }
        }
    }

    /// Whatever comes with an error is not read: here, the very zip GitHub lists for the release.
    @Test(arguments: [403, 404, 429, 500, 503])
    func downloadAnsweredWithAnErrorStatusIsRefused(_ status: Int) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            let surroundings = copy.surroundings { file in
                try FileManager.default.copyItem(at: published.zip, to: file)
                return status
            }

            try await copy.expectRefusal(.errorStatus(status)) {
                await UpdateInstall.run(published.release, in: surroundings)
            }
        }
    }

    // MARK: Step 2, the digest

    /// The zip is whole and is Pipsqueak, a version newer: all that is wrong is that GitHub lists
    /// another file for the release.
    @Test func downloadThatDoesNotMatchTheDigestGitHubListsIsRefused() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            let listed = Release(
                version: published.release.version, page: published.release.page,
                asset: Release.Asset(
                    address: try #require(published.release.asset?.address),
                    // The SHA-256 of no bytes at all.
                    sha256: "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"))

            try await copy.expectRefusal(.digestMismatch) {
                await copy.install(Published(release: listed, zip: published.zip))
            }
        }
    }

    // MARK: Step 3, the unpacking

    /// GitHub lists it for the release, digest and all, and it is no zip.
    @Test(arguments: ["", "<!doctype html><title>Not Found</title>", "PK\u{3}\u{4}and no more of a zip than that"])
    func downloadThatIsNotAZipIsRefused(_ download: String) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", download: Data(download.utf8))

            try await copy.expectRefusal(.cannotUnpack) { await copy.install(published) }
        }
    }

    // MARK: Step 4, what came out: it is Pipsqueak.app

    /// Pipsqueak in all but the name of its bundle. The second is Pipsqueak.app to a disk that
    /// takes no notice of case, as most Macs' do, and is still not what a release holds.
    @Test(arguments: ["Other.app", "pipsqueak.app", "Pipsqueak"])
    func zipOfABundleByAnotherNameIsRefused(_ name: String) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0", named: name))

            try await copy.expectRefusal(.notPipsqueak) { await copy.install(published) }
        }
    }

    /// A release's zip is of Pipsqueak.app alone. What comes beside it is not looked into: it is
    /// reason enough to take nothing.
    @Test func zipThatHoldsSomethingBesidePipsqueakIsRefused() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let built = try copy.build(version: "0.3.0")
            try Data("Read me".utf8).write(to: built.deletingLastPathComponent().appendingPathComponent("README"))
            let published = try copy.publish("0.3.0", zipOfAllIn: built.deletingLastPathComponent())

            try await copy.expectRefusal(.notPipsqueak) { await copy.install(published) }
        }
    }

    /// The link leads to a Pipsqueak that is whole, and a version newer, so that every check that
    /// reads through the link passes. It is refused for being a link.
    @Test func zipOfALinkNamedAsTheBundleIsRefused() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let elsewhere = try copy.build(version: "0.3.0")
            let folder = copy.folder.appendingPathComponent("Built")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try FileManager.default.createSymbolicLink(
                at: folder.appendingPathComponent("Pipsqueak.app"), withDestinationURL: elsewhere)
            let published = try copy.publish("0.3.0", zipOfAllIn: folder)

            try await copy.expectRefusal(.notPipsqueak) { await copy.install(published) }
        }
    }

    @Test func zipOfAFileNamedAsTheBundleIsRefused() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let folder = copy.folder.appendingPathComponent("Built")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try Data("Not an app".utf8).write(to: folder.appendingPathComponent("Pipsqueak.app"))
            let published = try copy.publish("0.3.0", zipOfAllIn: folder)

            try await copy.expectRefusal(.notPipsqueak) { await copy.install(published) }
        }
    }

    // MARK: Step 4: its identifier is the running app's

    /// Whole, signed, and of the version announced: another app all the same. A bundle that gives
    /// no identifier is not Pipsqueak either, were the copy that is running to give none itself.
    @Test(arguments: [
        (running: "io.baconbit.pipsqueak", download: "io.baconbit.squeaker"),
        (running: "io.baconbit.pipsqueak", download: nil),
        (running: nil, download: nil),
    ])
    func bundleWithAnotherIdentifierIsRefused(running: String?, download: String?) async throws {
        try await withInstalledCopy(version: "0.2.0", identifier: running) { copy in
            let built = try copy.build(version: "0.3.0", identifier: download)
            let published = try copy.publish("0.3.0", zipOf: built)

            try await copy.expectRefusal(.anotherIdentifier) { await copy.install(published) }
        }
    }

    // MARK: Step 4: its version is the one announced, and greater than the running one

    /// Announced as 0.3.0, and the zip GitHub lists for it is of another version: one newer still,
    /// one between the two, or one that cannot be read as a version. Newer than the copy that is
    /// running or not, it is not the release that was announced.
    @Test(arguments: ["0.4.0", "0.2.1", "0.3", "0.3.0-beta.1", "v0.3.0"])
    func bundleOfAnotherVersionThanTheOneAnnouncedIsRefused(_ version: String) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: version))

            try await copy.expectRefusal(.anotherVersion) { await copy.install(published) }
        }
    }

    /// The check never calls such a release an update. The install does not lean on that: by
    /// whatever path it is asked, it only ever moves a copy forward.
    @Test(arguments: [
        (running: "0.2.0", release: "0.2.0"),
        (running: "0.2.0", release: "0.1.0"),
        // The older of the two, though as text it comes after 0.10.0.
        (running: "0.10.0", release: "0.9.0"),
        // A copy whose own version cannot be read has none for a release to be newer than.
        (running: "unknown", release: "0.3.0"),
    ])
    func releaseThatIsNotNewerThanTheCopyThatIsRunningIsRefused(running: String, release: String) async throws {
        try await withInstalledCopy(version: running) { copy in
            let published = try copy.publish(release, zipOf: copy.build(version: release))

            try await copy.expectRefusal(.notNewer) { await copy.install(published) }
        }
    }

    // MARK: Step 4: its code signature is intact

    /// Pipsqueak by its name, its identifier and its version, and no longer what was signed. The
    /// digest is of the zip as it is, changed bundle and all: it is the signature that tells.
    @Test(arguments: Change.allCases)
    func bundleChangedAfterItWasSignedIsRefused(_ change: Change) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let built = try copy.build(version: "0.3.0")
            try change.make(in: built)
            let published = try copy.publish("0.3.0", zipOf: built)

            try await copy.expectRefusal(.brokenSignature) { await copy.install(published) }
        }
    }

    /// Signed as it is, link and all, and so whole by its own seal: but a seal on a link says
    /// nothing of what is at the other end of it.
    @Test func bundleSignedWithALinkThatLeadsOutOfItIsRefused() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let built = try copy.build(version: "0.3.0")
            try FileManager.default.createSymbolicLink(
                atPath: built.appendingPathComponent("Contents/Resources/Hosts").path,
                withDestinationPath: "/etc/hosts")
            try sign(built)
            let published = try copy.publish("0.3.0", zipOf: built)

            try await copy.expectRefusal(.brokenSignature) { await copy.install(published) }
        }
    }

    /// Pipsqueak has no code within it but its own executable. Were it given a helper, a change to
    /// the helper would be a change to Pipsqueak.
    @Test func bundleWhoseCodeWithinItWasChangedAfterSigningIsRefused() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let built = try copy.build(version: "0.3.0")
            let helper = try makeBundle(
                in: built.appendingPathComponent("Contents/Helpers"), named: "Helper.app",
                identifier: "io.baconbit.pipsqueak.helper", version: "0.3.0")
            try sign(built)
            try Data("<svg/>".utf8).write(to: helper.appendingPathComponent("Contents/Resources/MenuBarIcon.svg"))
            let published = try copy.publish("0.3.0", zipOf: built)

            try await copy.expectRefusal(.brokenSignature) { await copy.install(published) }
        }
    }

    // MARK: Step 4: this Mac runs the macOS it needs
    //
    // The Mac of a test runs macOS 26.2, whatever the Mac the tests run on.

    /// Whole, signed, and newer: and for a later macOS than this Mac runs. Installed, it would not
    /// open, and the copy that could have updated to something else would be gone.
    @Test(arguments: ["27.0", "27", "26.3", "26.2.1", "26.10", "100"])
    func releaseThatNeedsALaterMacOSThanThisMacRunsIsRefused(_ needed: String) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0", minimumMacOS: needed))

            try await copy.expectRefusal(.needsLaterMacOS(needed)) { await copy.install(published) }
        }
    }

    /// The macOS this Mac runs is enough, and so is any later than the one that is needed. The
    /// numbers compare as numbers, and one that is left out is a zero.
    @Test(arguments: ["26.2", "26.2.0", "26", "26.0", "26.1.9", "15.7.3", "10.15"])
    func releaseThatNeedsNoLaterMacOSThanThisMacRunsIsInstalled(_ needed: String) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0", minimumMacOS: needed))

            let outcome = await copy.install(published)

            #expect(outcome == .installed)
            #expect(try version(of: copy.bundle) == "0.3.0")
        }
    }

    /// A release that does not say which macOS it needs is not thereby one that opens anywhere:
    /// nothing tells that this Mac opens it. Neither does one that says it in a way of its own.
    @Test(arguments: [
        nil, "", "Tahoe", "26.x", "26.2.0.1", "26..2", "26.", ".26", "-26", "+26", "26,2", " 26.2", "٢٦",
        "99999999999999999999",
    ] as [String?])
    func releaseThatDoesNotSayWhichMacOSItNeedsIsRefused(_ needed: String?) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0", minimumMacOS: needed))

            try await copy.expectRefusal(.noMinimumMacOS) { await copy.install(published) }
        }
    }

    /// Written as a number, where `Info.plist` has text for it: 26.2 so written is the same as
    /// 26.20, and is not read as either.
    @Test func releaseThatGivesTheMacOSItNeedsAsANumberIsRefused() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let built = try copy.build(version: "0.3.0")
            let file = built.appendingPathComponent("Contents/Info.plist")
            var info = try #require(
                try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil) as? [String: Any])
            info["LSMinimumSystemVersion"] = 26.0
            try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: file)
            try sign(built)
            let published = try copy.publish("0.3.0", zipOf: built)

            try await copy.expectRefusal(.noMinimumMacOS) { await copy.install(published) }
        }
    }

    // MARK: Step 5, the swap

    /// The right to write was there when the install was asked for, and is gone by the time the
    /// zip is down. The swap is all or nothing: the old bundle is whole, and still in its place.
    @Test func swapThatCannotBeMadeLeavesTheOldBundleInPlace() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            let folder = copy.bundle.deletingLastPathComponent()
            let surroundings = copy.surroundings { file in
                try FileManager.default.copyItem(at: published.zip, to: file)
                try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
                return 200
            }
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }

            try await copy.expectRefusal(.cannotReplace) { await UpdateInstall.run(published.release, in: surroundings) }
        }
    }

    /// macOS says that a replacement failed where it put the new bundle in place and could not
    /// clear the old one away after, as here, where a folder within the old bundle lets nothing
    /// be removed from it. The release is in place then, whole, and the install goes on to its
    /// relaunch: to say that nothing was installed would leave the old version running over the
    /// new one.
    @Test func swapThatIsMadeWithTheOldBundleNotClearedAwayIsAnInstallAllTheSame() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let built = try copy.build(version: "0.3.0")
            let published = try copy.publish("0.3.0", zipOf: built)
            let resources = copy.bundle.appendingPathComponent("Contents/Resources")
            try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: resources.path)

            let outcome = await copy.install(published)
            // What macOS could not clear away, the install cannot either. It is the test's to
            // remove, from the folder the install made, with the right to that given back.
            for file in await copy.downloads.files {
                try removeWhateverItsPermissions(file.deletingLastPathComponent())
            }

            #expect(outcome == .installed)
            #expect(try version(of: copy.bundle) == "0.3.0")
            #expect(try contents(of: copy.bundle) == contents(of: built))
            #expect(await copy.relaunched.bundles.map(\.path) == [copy.bundle.path])
            // Nothing of the old bundle is beside the new one.
            #expect(try FileManager.default.contentsOfDirectory(
                atPath: copy.bundle.deletingLastPathComponent().path) == ["Pipsqueak.app"])
        }
    }

    // MARK: Step 5, on a disk that cannot swap two names at once
    //
    // A disk in Mac OS Extended format, which a test has no way to have under its temporary folder.
    // There macOS was seen to replace a bundle in three moves: the old one aside, to a name of
    // macOS's own beside it, the new one into its place, and the old one away. The tests below
    // hand the install a replacement that fails as that one was seen to, at each of them.

    /// The old bundle was moved aside and the new one did not come: nothing is at the bundle's
    /// place, and macOS tells where the old one went. The install puts it back, so that this is a
    /// refusal like any other: the bundle is what it was, where it was.
    @Test func swapThatFailsWithTheOldBundleMovedAsideHasItPutBack() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            var surroundings = copy.surroundings(serving: published.zip)
            surroundings.replace = { bundle, _ in
                throw replacementFailed(withTheOldBundleAt: try moveAside(bundle))
            }

            try await copy.expectRefusal(.cannotReplace) { await UpdateInstall.run(published.release, in: surroundings) }
            #expect(try FileManager.default.contentsOfDirectory(
                atPath: copy.bundle.deletingLastPathComponent().path) == ["Pipsqueak.app"])
        }
    }

    /// The same, where the old bundle cannot be put back: the folder it is in can no longer be
    /// written to. It is not where it was, and the install says where it is, which is all that is
    /// left to do for whoever has to move it back by hand.
    @Test func swapThatFailsWithTheOldBundleMovedAsideWhereItCannotBePutBackTellsWhereItIs() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            let folder = copy.bundle.deletingLastPathComponent()
            let aside = folder.appendingPathComponent(nameMacOSMovesABundleAsideTo)
            var surroundings = copy.surroundings(serving: published.zip)
            surroundings.replace = { bundle, _ in
                let aside = try moveAside(bundle)
                try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
                throw replacementFailed(withTheOldBundleAt: aside)
            }
            defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
            let before = try contents(of: copy.bundle)

            let outcome = await UpdateInstall.run(published.release, in: surroundings)

            #expect(outcome == .failed(.movedAside(to: aside)))
            #expect(try contents(of: aside) == before)
            #expect(await copy.relaunched.bundles.isEmpty)
            await copy.expectNothingLeftBehind()
        }
    }

    /// The old bundle is gone from its place and macOS does not tell where to: there is nothing to
    /// put back, and the install does not say that the bundle is still there.
    @Test func swapThatFailsWithTheOldBundleGoneAndNoWordOfWhereSaysThatItIsNotWhereItWas() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            var surroundings = copy.surroundings(serving: published.zip)
            surroundings.replace = { bundle, _ in
                _ = try moveAside(bundle)
                throw replacementFailed(withTheOldBundleAt: nil)
            }

            let outcome = await UpdateInstall.run(published.release, in: surroundings)

            #expect(outcome == .failed(.movedAside(to: nil)))
            #expect(await copy.relaunched.bundles.isEmpty)
            await copy.expectNothingLeftBehind()
        }
    }

    /// A quit comes on the main thread, whatever asks for it: the player's window as it closes,
    /// ⌘Q, or the relaunch. Nothing of this copy's runs after it, so a quit that came between the
    /// moves of such a swap would leave the old bundle aside and nothing in its place. The swap is
    /// made on the main thread: a quit asked for meanwhile comes once the swap is over.
    @Test func quitAskedForDuringTheSwapComesOnceTheSwapIsOver() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let built = try copy.build(version: "0.3.0")
            let published = try copy.publish("0.3.0", zipOf: built)
            let steps = OSAllocatedUnfairLock(initialState: [String]())
            var surroundings = copy.surroundings(serving: published.zip)
            surroundings.replace = { bundle, new in
                let aside = try moveAside(bundle)
                steps.withLock { $0.append("The old bundle is moved aside") }
                // With nothing at the bundle's place.
                DispatchQueue.main.async { steps.withLock { $0.append("The quit comes") } }
                // Long enough for a quit to come, were the main thread free for it.
                Thread.sleep(forTimeInterval: 0.1)
                try FileManager.default.moveItem(at: new, to: bundle)
                try FileManager.default.removeItem(at: aside)
                steps.withLock { $0.append("The new bundle is in place") }
                return bundle
            }

            #expect(await UpdateInstall.run(published.release, in: surroundings) == .installed)
            // Whatever the main thread was asked to do before now, it has done.
            await MainActor.run {}

            #expect(steps.withLock { $0 } == [
                "The old bundle is moved aside", "The new bundle is in place", "The quit comes",
            ])
            #expect(try contents(of: copy.bundle) == contents(of: built))
        }
    }

    /// The new bundle came into place, and the old one could not be cleared away from beside it,
    /// where macOS left it. The release is installed, as on any disk, and what is left of the old
    /// bundle is not left in the folder the app is in.
    @Test func swapThatIsMadeWithTheOldBundleLeftBesideTheNewIsAnInstallWithNothingLeftBeside() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let built = try copy.build(version: "0.3.0")
            let published = try copy.publish("0.3.0", zipOf: built)
            var surroundings = copy.surroundings(serving: published.zip)
            surroundings.replace = { bundle, new in
                let aside = try moveAside(bundle)
                try FileManager.default.moveItem(at: new, to: bundle)
                throw replacementFailed(withTheOldBundleAt: aside)
            }

            let outcome = await UpdateInstall.run(published.release, in: surroundings)

            #expect(outcome == .installed)
            #expect(try contents(of: copy.bundle) == contents(of: built))
            #expect(await copy.relaunched.bundles.map(\.path) == [copy.bundle.path])
            #expect(try FileManager.default.contentsOfDirectory(
                atPath: copy.bundle.deletingLastPathComponent().path) == ["Pipsqueak.app"])
            await copy.expectNothingLeftBehind()
        }
    }

    // MARK: An install that is called off

    /// An install is called off by cancelling the task it runs in, as the update window does when
    /// it is closed. The download ends as it will, by giving the zip all the same or as a request
    /// that was cancelled. Either way the install says that it was called off, and not that it
    /// failed, and nothing is put in the place of the copy that is running.
    @Test(arguments: [DownloadCalledOff.givesTheZip, .endsAsCancelled])
    func installCalledOffDuringItsDownloadSaysSoAndLeavesTheOldBundleInPlace(
        _ ending: DownloadCalledOff
    ) async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            let download = Held()
            let surroundings = copy.surroundings { file in
                await download.hold()
                switch ending {
                case .givesTheZip: try FileManager.default.copyItem(at: published.zip, to: file)
                case .endsAsCancelled: throw URLError(.cancelled)
                }
                return 200
            }
            let before = try snapshot(of: copy.bundle)

            let install = Task { await UpdateInstall.run(published.release, in: surroundings) }
            try await download.isHeld()
            install.cancel()
            await download.release()

            #expect(await install.value == .calledOff)
            #expect(try snapshot(of: copy.bundle) == before, "The installed bundle is not what it was")
            #expect(await copy.relaunched.bundles.isEmpty)
            await copy.expectNothingLeftBehind()
        }
    }

    // MARK: Step 6, the relaunch

    /// The relaunch quits the copy that asks for it, which does not come back from it to clear
    /// anything away: what the install made on its way is gone before the relaunch is asked for.
    @Test func nothingOfTheInstallIsLeftBehindByTheTimeTheRelaunchIsAskedFor() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            var surroundings = copy.surroundings(serving: published.zip)
            surroundings.relaunch = { bundle in
                await copy.relaunched.note(bundle)
                await copy.expectNothingLeftBehind()
            }

            #expect(await UpdateInstall.run(published.release, in: surroundings) == .installed)

            // It was asked for, and so was the download, whose file was looked for.
            #expect(await copy.relaunched.bundles.count == 1)
            #expect(await copy.downloads.files.count == 1)
        }
    }

    /// The one failure that comes after the swap: the new version is in place, and the copy that
    /// is running is the old one until it is quit and opened again by hand.
    @Test func relaunchThatCannotBeSetGoingIsToldApartWithTheNewVersionInPlace() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
            var surroundings = copy.surroundings(serving: published.zip)
            surroundings.relaunch = { _ in throw CocoaError(.fileNoSuchFile) }

            let outcome = await UpdateInstall.run(published.release, in: surroundings)

            #expect(outcome == .failed(.cannotRelaunch))
            #expect(try version(of: copy.bundle) == "0.3.0")
            await copy.expectNothingLeftBehind()
        }
    }
}

// MARK: A copy to install over

/// A copy of Pipsqueak installed in a temporary folder of a test's own, with what the updater is
/// handed around it: a download that is a zip the test made, and a relaunch that only notes that
/// it was asked for.
struct InstalledCopy: Sendable {
    /// The test's own folder. All that the test makes is in it.
    let folder: URL
    /// Where the copy is: what an install replaces.
    let bundle: URL
    /// The version of the copy, which is the one that is running.
    let version: String
    let downloads = Downloads()
    let relaunched = Relaunches()

    /// Builds Pipsqueak as a release's build would be: in a folder of its own, signed ad hoc.
    func build(
        version: String, identifier: String? = "io.baconbit.pipsqueak", named name: String = "Pipsqueak.app",
        minimumMacOS: String? = "26.0"
    ) throws -> URL {
        try makeBundle(
            in: folder.appendingPathComponent("Built-\(UUID().uuidString)"),
            named: name, identifier: identifier, version: version, minimumMacOS: minimumMacOS)
    }

    /// Publishes a release of the version given, as the pipeline does: the bundle zipped with
    /// `ditto`, and the digest GitHub would list for the zip.
    func publish(_ version: String, zipOf bundle: URL) throws -> Published {
        try publish(version, zippedBy: ["--keepParent", bundle.path])
    }

    /// Publishes a release whose zip is not of one bundle: it holds each thing in the folder given.
    func publish(_ version: String, zipOfAllIn folder: URL) throws -> Published {
        try publish(version, zippedBy: [folder.path])
    }

    /// Publishes a release whose download is these bytes, whatever they are, with their digest.
    func publish(_ version: String, download bytes: Data) throws -> Published {
        let folder = folder.appendingPathComponent("Published-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let zip = folder.appendingPathComponent("Pipsqueak-\(version).zip")
        try bytes.write(to: zip)
        let listed = try release(version)
        let asset = Release.Asset(
            address: try #require(listed.asset?.address),
            sha256: SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined())
        return Published(release: Release(version: listed.version, page: listed.page, asset: asset), zip: zip)
    }

    private func publish(_ version: String, zippedBy source: [String]) throws -> Published {
        let zip = folder.appendingPathComponent("Zipped-\(UUID().uuidString).zip")
        try run("/usr/bin/ditto", ["-c", "-k"] + source + [zip.path])
        return try publish(version, download: Data(contentsOf: zip))
    }

    /// Installs a release over the copy, with its zip for the download.
    func install(_ published: Published) async -> UpdateInstall.Outcome {
        await UpdateInstall.run(published.release, in: surroundings(serving: published.zip))
    }

    /// Runs an install that is to be refused, and holds it to what every refusal owes: the failure
    /// it is told apart by, the installed bundle byte for byte what it was, no relaunch, and nothing
    /// left behind.
    func expectRefusal(
        _ failure: UpdateInstall.Failure, sourceLocation: SourceLocation = #_sourceLocation,
        of install: () async throws -> UpdateInstall.Outcome
    ) async throws {
        let before = try snapshot(of: bundle)
        let outcome = try await install()
        #expect(outcome == .failed(failure), sourceLocation: sourceLocation)
        #expect(
            try snapshot(of: bundle) == before, "The installed bundle is not what it was",
            sourceLocation: sourceLocation)
        #expect(await relaunched.bundles.isEmpty, sourceLocation: sourceLocation)
        await expectNothingLeftBehind(sourceLocation: sourceLocation)
    }

    /// Holds an install to leaving nothing where it had its download put: neither the file, nor
    /// the folder it made for the file and for what it unpacked from it.
    func expectNothingLeftBehind(sourceLocation: SourceLocation = #_sourceLocation) async {
        for file in await downloads.files {
            #expect(
                !FileManager.default.fileExists(atPath: file.path), "The download is still there",
                sourceLocation: sourceLocation)
            #expect(
                !FileManager.default.fileExists(atPath: file.deletingLastPathComponent().path),
                "The folder the install made is still there", sourceLocation: sourceLocation)
        }
    }

    /// Holds a copy that cannot install to all of it: the reason it is told apart by, and an
    /// install that is asked for all the same refused for that reason, before anything is
    /// downloaded.
    func expectObstacle(
        _ obstacle: UpdateInstall.Obstacle, to release: Release, in surroundings: UpdaterSurroundings,
        sourceLocation: SourceLocation = #_sourceLocation
    ) async throws {
        #expect(UpdateInstall.obstacle(to: release, in: surroundings) == obstacle, sourceLocation: sourceLocation)
        try await expectRefusal(.cannotInstallHere(obstacle), sourceLocation: sourceLocation) {
            await UpdateInstall.run(release, in: surroundings)
        }
        #expect(await downloads.addresses.isEmpty, sourceLocation: sourceLocation)
    }

    /// What the updater is handed: a build of the copy's version, a release build unless it is
    /// said to be a build of your own, at the copy's place, and a network that has `zip` at every
    /// address, or nothing at any.
    func surroundings(serving zip: URL? = nil, isRelease: Bool = true) -> UpdaterSurroundings {
        surroundings(isRelease: isRelease) { file in
            guard let zip else { throw URLError(.fileDoesNotExist) }
            try FileManager.default.copyItem(at: zip, to: file)
            return 200
        }
    }

    /// The same, with a network that answers a download as `download` does: handed the file to
    /// put it in, it gives the status of its answer, or throws as a request that got none.
    func surroundings(
        isRelease: Bool = true, download: @escaping @Sendable (URL) async throws -> Int
    ) -> UpdaterSurroundings {
        var surroundings = UpdaterSurroundings.test(running: version, isRelease: isRelease) { address in
            Issue.record("The install fetched \(address)")
            throw URLError(.unsupportedURL)
        }
        surroundings.bundle = bundle
        surroundings.download = { [downloads] address, file in
            await downloads.note(address, into: file)
            return try await download(file)
        }
        surroundings.relaunch = { [relaunched] bundle in await relaunched.note(bundle) }
        return surroundings
    }
}

/// A release as GitHub lists it, and the zip its download gives.
struct Published: Sendable {
    let release: Release
    let zip: URL
}

/// What a test's surroundings were asked to download, and the file each was to be put in.
actor Downloads {
    private(set) var addresses: [URL] = []
    private(set) var files: [URL] = []

    func note(_ address: URL, into file: URL) {
        addresses.append(address)
        files.append(file)
    }
}

/// The bundles a test's surroundings were asked to open again.
actor Relaunches {
    private(set) var bundles: [URL] = []

    func note(_ bundle: URL) {
        bundles.append(bundle)
    }
}

/// Runs `work` beside the test, and not on the actor the test runs on. Building a bundle and
/// zipping one run tools and wait for them: on the main actor, where the tests of the update
/// window run, each would keep every other of those tests waiting meanwhile.
func besideTheTest<Result: Sendable>(_ work: @Sendable () throws -> Result) async rethrows -> Result {
    try work()
}

/// Hands `body` a copy of Pipsqueak of the version given, installed in a temporary folder that is
/// this one test's, and removes the folder once it is done. `body` runs on the actor the test runs
/// on, as a test of the update window has to.
func withInstalledCopy<Result>(
    version: String, identifier: String? = "io.baconbit.pipsqueak", in place: String = "Applications",
    isolation: isolated (any Actor)? = #isolation,
    _ body: (InstalledCopy) async throws -> Result
) async throws -> Result {
    // The folder as the file system names it, and not by the link /var is: the install says where
    // the new bundle is by the first of the two.
    let folder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent("PipsqueakTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let bundle = try await besideTheTest {
        try makeBundle(in: folder.appendingPathComponent(place), identifier: identifier, version: version)
    }
    return try await body(InstalledCopy(folder: folder, bundle: bundle, version: version))
}

/// Runs `body` with the right to write to a folder taken away, as it is from someone who may not
/// change Applications, and gives it back after: the test's folder is removed in the end.
func withoutTheRightToWrite<Result>(to folder: URL, _ body: () async throws -> Result) async throws -> Result {
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
    return try await body()
}

/// A name such as macOS gives a bundle that it moves aside to put another in its place, on a disk
/// that cannot swap two names at once: the bundle's own, and an ending of macOS's making.
let nameMacOSMovesABundleAsideTo = "Pipsqueak.app.sb-dac16a08-5TlogD"

/// Moves a bundle aside as macOS was seen to on such a disk, beside where it was, and says where.
func moveAside(_ bundle: URL) throws -> URL {
    let aside = bundle.deletingLastPathComponent().appendingPathComponent(nameMacOSMovesABundleAsideTo)
    try FileManager.default.moveItem(at: bundle, to: aside)
    return aside
}

/// The error of a replacement that failed, as Foundation throws it: it tells where the old bundle
/// is by now, under a key that Foundation's documentation names and its headers do not declare.
func replacementFailed(withTheOldBundleAt place: URL?) -> any Error {
    CocoaError(.fileWriteNoPermission, userInfo: place.map { ["NSFileOriginalItemLocationKey": $0] } ?? [:])
}

/// Removes a folder with all that is in it, giving back first the right to remove from each folder
/// within it. Nothing happens where it is not there.
func removeWhateverItsPermissions(_ folder: URL) throws {
    guard FileManager.default.fileExists(atPath: folder.path) else { return }
    for path in [""] + (try FileManager.default.subpathsOfDirectory(atPath: folder.path)) {
        let item = path.isEmpty ? folder : folder.appendingPathComponent(path)
        guard try FileManager.default.attributesOfItem(atPath: item.path)[.type] as? FileAttributeType == .typeDirectory
        else { continue }
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: item.path)
    }
    try FileManager.default.removeItem(at: folder)
}

/// A release as the check reports one that has its zip and a digest for it.
func release(_ version: String) throws -> Release {
    Release(
        version: try #require(Version(version)),
        page: try #require(URL(string: "https://github.com/baconbit-io/pipsqueak/releases/tag/v\(version)")),
        asset: Release.Asset(
            address: try #require(URL(
                string: "https://github.com/baconbit-io/pipsqueak/releases/download/v\(version)/Pipsqueak-\(version).zip")),
            sha256: "eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d"))
}

// MARK: Bundles

/// Makes a small app bundle in the folder given, laid out as scripts/bundle.sh lays out
/// Pipsqueak's, and signs it ad hoc as that script does. Like Pipsqueak, it says that it needs
/// macOS 26.0, unless it is to say otherwise, or nothing.
func makeBundle(
    in folder: URL, named name: String = "Pipsqueak.app", identifier: String? = "io.baconbit.pipsqueak",
    version: String, minimumMacOS: String? = "26.0"
) throws -> URL {
    let bundle = folder.appendingPathComponent(name)
    let contents = bundle.appendingPathComponent("Contents")
    for part in ["MacOS", "Resources"] {
        try FileManager.default.createDirectory(
            at: contents.appendingPathComponent(part), withIntermediateDirectories: true)
    }
    // Any Mach-O executable will do for one that is never run, and every Mac has this one. Like
    // Pipsqueak's, it is built for more than one kind of processor.
    try FileManager.default.copyItem(
        at: URL(fileURLWithPath: "/usr/bin/true"), to: contents.appendingPathComponent("MacOS/Pipsqueak"))
    try Data(#"<svg xmlns="http://www.w3.org/2000/svg"/>"#.utf8)
        .write(to: contents.appendingPathComponent("Resources/MenuBarIcon.svg"))
    var info: [String: Any] = [
        "CFBundleExecutable": "Pipsqueak",
        "CFBundleName": "Pipsqueak",
        "CFBundlePackageType": "APPL",
        "CFBundleShortVersionString": version,
        "CFBundleVersion": version,
        "PipsqueakRelease": true,
    ]
    info["CFBundleIdentifier"] = identifier
    info["LSMinimumSystemVersion"] = minimumMacOS
    try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0)
        .write(to: contents.appendingPathComponent("Info.plist"))
    try sign(bundle)
    return bundle
}

/// Signs a bundle ad hoc, as scripts/bundle.sh signs Pipsqueak, in place of any signature it has.
func sign(_ bundle: URL) throws {
    try run("/usr/bin/codesign", "--force", "--sign", "-", bundle.path)
}

/// What can be done to a bundle once it is signed. Its signature gives each of them away.
enum Change: String, CaseIterable, Sendable {
    /// One byte, in the part of the executable that is for one kind of processor: the first in
    /// the file, and the last. Whichever Mac the tests run on, one of the two is not its own kind.
    case executableChangedInItsFirstSlice
    case executableChangedInItsLastSlice
    /// One byte more at the end of the executable, after all that any processor is given to run.
    case executableGrown
    case infoPlistChanged
    case resourceChanged
    case resourceAdded
    case resourceRemoved
    case fileAddedBesideTheExecutable
    case fileAddedAtTheTopOfTheBundle
    /// Nothing of the file's own bytes: what the Finder keeps beside them, which a zip carries too.
    case finderInformationGivenToAResource
    case signatureRemoved

    func make(in bundle: URL) throws {
        let contents = bundle.appendingPathComponent("Contents")
        let executable = contents.appendingPathComponent("MacOS/Pipsqueak")
        let resource = contents.appendingPathComponent("Resources/MenuBarIcon.svg")
        switch self {
        case .executableChangedInItsFirstSlice, .executableChangedInItsLastSlice:
            var bytes = try Data(contentsOf: executable)
            let slices = slices(ofUniversalExecutable: bytes)
            try #require(slices.count > 1, "The executable is built for one kind of processor only")
            let slice = try #require(self == .executableChangedInItsFirstSlice ? slices.first : slices.last)
            bytes[slice.lowerBound + slice.count / 2] ^= 0xFF
            try bytes.write(to: executable)
        case .executableGrown:
            let end = try FileHandle(forWritingTo: executable)
            try end.seekToEnd()
            try end.write(contentsOf: Data([0]))
            try end.close()
        case .infoPlistChanged:
            // Neither the identifier nor the version, which have checks of their own.
            let file = contents.appendingPathComponent("Info.plist")
            var info = try #require(
                try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil) as? [String: Any])
            info["LSUIElement"] = false
            try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: file)
        case .resourceChanged:
            try Data("<svg/>".utf8).write(to: resource)
        case .resourceAdded:
            try Data("One more".utf8).write(to: contents.appendingPathComponent("Resources/Extra.txt"))
        case .resourceRemoved:
            try FileManager.default.removeItem(at: resource)
        case .fileAddedBesideTheExecutable:
            try Data("#!/bin/sh\n".utf8).write(to: contents.appendingPathComponent("MacOS/Helper"))
        case .fileAddedAtTheTopOfTheBundle:
            try Data("One more".utf8).write(to: bundle.appendingPathComponent("Extra.txt"))
        case .finderInformationGivenToAResource:
            // 32 bytes, of which one says that the file has an icon of its own.
            var information = [UInt8](repeating: 0, count: 32)
            information[8] = 0x04
            try #require(setxattr(resource.path, "com.apple.FinderInfo", information, information.count, 0, 0) == 0)
        case .signatureRemoved:
            try run("/usr/bin/codesign", "--remove-signature", bundle.path)
        }
    }
}

/// Where in a universal executable the part for each kind of processor is.
func slices(ofUniversalExecutable bytes: Data) -> [Range<Int>] {
    // The file starts with a table, in big-endian words: a mark that it is universal, the number
    // of slices, then five words for each, of which the third and fourth are where it starts and
    // how long it is.
    func word(at offset: Int) -> Int {
        bytes[offset..<offset + 4].reduce(0) { $0 << 8 | Int($1) }
    }
    guard bytes.count >= 8, word(at: 0) == 0xCAFE_BABE else { return [] }
    return (0..<word(at: 4)).map { slice in
        let entry = 8 + 20 * slice
        return word(at: entry + 8)..<word(at: entry + 8) + word(at: entry + 12)
    }
}

/// The version a bundle on disk says it is.
func version(of bundle: URL) throws -> String? {
    let info = try PropertyListSerialization.propertyList(
        from: Data(contentsOf: bundle.appendingPathComponent("Contents/Info.plist")), format: nil)
    return (info as? [String: Any])?["CFBundleShortVersionString"] as? String
}

/// What a bundle holds: for the bundle and each item in it, by its path within the bundle, what
/// kind of item it is, who may do what with it, and its bytes, or where it leads if it is a link.
/// A bundle unpacked from a zip holds what the bundle that was zipped does.
func contents(of bundle: URL) throws -> [String: Item.Content] {
    try snapshot(of: bundle).mapValues(\.content)
}

/// A bundle as it is on disk: what it holds, and for each item which file it is and when it was
/// last written. A bundle that nothing has touched is the same in all of it. One that was put
/// back as it was, byte for byte, is not.
func snapshot(of bundle: URL) throws -> [String: Item] {
    let paths = [""] + (try FileManager.default.subpathsOfDirectory(atPath: bundle.path))
    return try Dictionary(uniqueKeysWithValues: paths.map { path in
        let item = path.isEmpty ? bundle : bundle.appendingPathComponent(path)
        // Of the item itself, where it is a link, and not of what the link leads to.
        let attributes = try FileManager.default.attributesOfItem(atPath: item.path)
        let kind = try #require(attributes[.type] as? FileAttributeType)
        let content = Item.Content(
            kind: kind,
            permissions: try #require(attributes[.posixPermissions] as? Int),
            bytes: kind == .typeRegular ? try Data(contentsOf: item) : nil,
            destination: kind == .typeSymbolicLink
                ? try FileManager.default.destinationOfSymbolicLink(atPath: item.path) : nil)
        return (path, Item(
            content: content,
            file: try #require(attributes[.systemFileNumber] as? Int),
            written: try #require(attributes[.modificationDate] as? Date)))
    })
}

struct Item: Equatable {
    let content: Content
    /// The number the file system knows the file by.
    let file: Int
    let written: Date

    struct Content: Equatable {
        let kind: FileAttributeType
        let permissions: Int
        let bytes: Data?
        let destination: String?
    }
}

// MARK: Tools

/// Runs one of the tools every Mac has, and throws what it said where it failed.
func run(_ tool: String, _ arguments: String...) throws {
    try run(tool, arguments)
}

func run(_ tool: String, _ arguments: [String]) throws {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: tool)
    process.arguments = arguments
    let said = Pipe()
    process.standardOutput = said
    process.standardError = said
    try process.run()
    let output = String(decoding: said.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    process.waitUntilExit()
    guard process.terminationReason == .exit, process.terminationStatus == 0 else {
        throw ToolFailure(tool: tool, status: process.terminationStatus, output: output)
    }
}

struct ToolFailure: Error {
    let tool: String
    let status: Int32
    let output: String
}
