import CryptoKit
import Foundation
import Security

/// The install of a release in place of the copy that is running: whether Pipsqueak can install
/// where it is, and the six steps of an install.
///
/// An update does not pass through Gatekeeper, so what an install checks is all that is checked,
/// and none of it is to be skipped or softened. The digest shows the download to be the file
/// GitHub lists for the release, and the signature, which is ad hoc, shows the bundle to be whole.
/// Neither shows who made the release: that trust is in HTTPS, and in whoever can publish one.
enum UpdateInstall {
    /// What keeps Pipsqueak from installing a release where it is, each a sentence of its own for
    /// whoever is offered the release's page in place of an install.
    enum Obstacle: Equatable, Sendable {
        /// The copy that is running is a build of your own, not a release build: a release is
        /// not put in the place of work that is being tested. What tells the two apart is
        /// `UpdaterSurroundings.build`, which counts one build of your own as a release build: a
        /// debug build, for as long as it is pointed at a feed of its own.
        case buildOfYourOwn
        /// The copy runs from one of the read-only copies macOS makes of an app that is opened
        /// from where it was downloaded or unzipped. Moved to Applications, it can install.
        case translocated
        /// The bundle, or the folder it is in, cannot be written to.
        case notWritable
        /// The release lacks its zip, or the zip a digest: there is nothing to install, or nothing
        /// to check it against.
        case noAsset
    }

    /// Whether Pipsqueak can install a release where it is: what keeps it from it, or nothing.
    /// Where something does, the release's page is what there is to offer.
    static func obstacle(to release: Release, in surroundings: UpdaterSurroundings) -> Obstacle? {
        guard surroundings.build.isRelease else { return .buildOfYourOwn }
        let bundle = surroundings.bundle
        // macOS has no public way to ask. Its copies are all under a folder of this name, in the
        // user's temporary folder. Before the right to write, which such a copy lacks as well: what
        // mends it is moving the app, and that is what there is to say.
        guard !bundle.pathComponents.contains("AppTranslocation") else { return .translocated }
        // Both: the folder, to put one bundle in the place of the other, and the bundle, to take
        // the old one apart.
        guard FileManager.default.isWritableFile(atPath: bundle.path),
              FileManager.default.isWritableFile(atPath: bundle.deletingLastPathComponent().path)
        else { return .notWritable }
        guard release.asset != nil else { return .noAsset }
        return nil
    }

    /// How an install ended.
    enum Outcome: Equatable, Sendable {
        /// The release is in place of the copy that was there, and a relaunch was asked for.
        case installed
        /// The install was called off before the swap, and stopped there: the installed bundle is
        /// byte for byte what it was.
        case calledOff
        /// The install stopped, at the first step that failed.
        case failed(Failure)
    }

    /// What stopped an install, each a sentence of its own for whoever asked for it. All but the
    /// last two leave the installed bundle byte for byte what it was.
    enum Failure: Equatable, Sendable {
        /// Pipsqueak cannot install where it is. Nothing was downloaded.
        case cannotInstallHere(Obstacle)
        /// There was no making a temporary folder on the disk the bundle is on, for the download
        /// and for what is unpacked from it.
        case noTemporaryFolder
        /// The Mac has no connection to download over, or lost it on the way.
        case noConnection
        /// There is a connection, and no answer came over it for the download.
        case noAnswer
        /// The download came, and could not be kept on the disk the bundle is on, as where that
        /// disk is full.
        case cannotSaveDownload
        /// The download was answered with an error, of this status.
        case errorStatus(Int)
        /// The download is not the file GitHub lists for the release: its SHA-256 is another.
        case digestMismatch
        /// The download could not be unpacked: it is not a zip.
        case cannotUnpack
        /// What the download holds is not `Pipsqueak.app`, or not that alone.
        case notPipsqueak
        /// The bundle in the download goes by another identifier than the copy that is running:
        /// it is another app.
        case anotherIdentifier
        /// The bundle in the download is not of the version the release was announced as.
        case anotherVersion
        /// The release is not newer than the copy that is running: an install only moves forward.
        case notNewer
        /// The bundle in the download is not what was signed: it was changed since, or never
        /// signed, or its signature leaves open what a signature is there to close.
        case brokenSignature
        /// The bundle in the download does not say which macOS it needs, or not so that it can be
        /// read: there is no telling that this Mac opens it.
        case noMinimumMacOS
        /// The release needs a later macOS than this Mac runs, the one given, as the release
        /// writes it.
        case needsLaterMacOS(String)
        /// The bundle could not be put in place of the one that is running, which is where it was:
        /// the install looked.
        case cannotReplace
        /// The bundle could not be put in place of the one that is running, and that one is no
        /// longer where it was: it was moved aside for the new one, which did not come, and could
        /// not be put back. It is at the place given, or at none that macOS told of.
        case movedAside(to: URL?)
        /// The new version is in place, and the relaunch could not be set going: the copy that is
        /// running is the old one, until it is quit and opened again.
        case cannotRelaunch

        /// Whether the release is installed all the same: so it is for the one failure that comes
        /// after the swap.
        var leavesTheReleaseInstalled: Bool {
            self == .cannotRelaunch
        }

        /// Whether the installed bundle is byte for byte what it was, where it was: so it is for
        /// all but the last two.
        var leavesTheInstalledCopyAsItWas: Bool {
            if case .movedAside = self { return false }
            return !leavesTheReleaseInstalled
        }
    }

    /// Installs a release, by six steps in their order, stopping at the first that fails:
    ///
    /// 1. the release's zip is downloaded to a temporary file;
    /// 2. its SHA-256 is held to the digest GitHub lists for it;
    /// 3. it is unpacked;
    /// 4. what came out is checked: that it is Pipsqueak and nothing else, of the version
    ///    announced and newer than this one, whole as it was signed, and for a macOS this Mac runs;
    /// 5. it is put in place of the running bundle, on the main thread, where no quit can come in
    ///    the middle of it;
    /// 6. the new copy is opened once this one is gone, and this one quits.
    ///
    /// Until the swap itself, which is the fifth, the installed bundle is not touched.
    ///
    /// `downloaded` is told once the download is down, before anything is made of it: what is
    /// left of the install from there on does not wait on the network.
    ///
    /// An install is called off by cancelling the task it runs in. It then goes no further than
    /// the check that comes before the swap, which is made in one go with the swap. From the swap
    /// on there is nothing to call off: the release is in place, and the relaunch follows.
    static func run(
        _ release: Release, in surroundings: UpdaterSurroundings, downloaded: @Sendable () async -> Void = {}
    ) async -> Outcome {
        let manager = FileManager.default
        // Held to here as well as where an install is offered: by whatever path one is asked for,
        // nothing is installed where something is in the way, and a build of your own is not
        // replaced unless the surroundings count it as a release build.
        if let obstacle = obstacle(to: release, in: surroundings) { return .failed(.cannotInstallHere(obstacle)) }
        // With nothing in the way, the release has its asset.
        guard let asset = release.asset else { return .failed(.cannotInstallHere(.noAsset)) }

        // All that an install makes on its way is in one folder: the temporary folder Foundation
        // provides for replacing the bundle, which is on the bundle's volume, so that the swap is a
        // matter of names with nothing to copy.
        let folder: URL
        do {
            folder = try manager.url(
                for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: surroundings.bundle,
                create: true)
        } catch {
            return .failed(.noTemporaryFolder)
        }
        // Wherever the install stops, nothing of it is left behind.
        defer { try? manager.removeItem(at: folder) }

        let zip = folder.appendingPathComponent("Pipsqueak.zip")
        let status: Int
        do {
            status = try await surroundings.download(asset.address, zip)
        } catch {
            if UpdaterSurroundings.saysNoConnection(error) { return .failed(.noConnection) }
            // The session cuts a download short when its task is cancelled, which is no failure.
            if Task.isCancelled { return .calledOff }
            // An error of the session's is a request that got no answer. Any other is the disk's,
            // which had no room, or no right to write, for what came: a reason to look at the
            // disk, and not at the connection.
            return .failed(error is URLError ? .noAnswer : .cannotSaveDownload)
        }
        guard status == 200 else { return .failed(.errorStatus(status)) }
        await downloaded()

        // Before anything is unpacked: nothing is made of a download until it is known to be the
        // file GitHub lists.
        guard sha256(of: zip) == asset.sha256 else { return .failed(.digestMismatch) }

        // With ditto, which packed it, into a folder of its own: all that is in that folder is then
        // what the zip held.
        let contents = folder.appendingPathComponent("Unpacked", isDirectory: true)
        guard await succeeds("/usr/bin/ditto", ["-x", "-k", zip.path, contents.path]) else {
            return .failed(.cannotUnpack)
        }
        let unpacked = contents.appendingPathComponent("Pipsqueak.app", isDirectory: true)

        // The folder is listed, and not asked for `Pipsqueak.app`: a disk that takes no notice of
        // case would find a `pipsqueak.app` under that name too. And it has to be a folder: a link
        // would have another bundle pass for the one in the zip.
        guard (try? manager.contentsOfDirectory(atPath: contents.path)) == ["Pipsqueak.app"],
              (try? manager.attributesOfItem(atPath: unpacked.path))?[.type] as? FileAttributeType == .typeDirectory
        else { return .failed(.notPipsqueak) }
        // Two bundles that give no identifier are not thereby alike.
        let info = info(of: unpacked)
        guard let identifier = self.info(of: surroundings.bundle)["CFBundleIdentifier"] as? String,
              info["CFBundleIdentifier"] as? String == identifier
        else { return .failed(.anotherIdentifier) }
        // The version is read as the copy that is running reads its own.
        guard Version(BuildInfo(info: info).version) == release.version else { return .failed(.anotherVersion) }
        // The check never calls an older release an update, and the install does not lean on that.
        // The running version has to be a version for anything to be greater than it.
        guard let running = Version(surroundings.build.version), release.version > running
        else { return .failed(.notNewer) }
        guard signatureIsIntact(of: unpacked) else { return .failed(.brokenSignature) }
        // Once the swap is made, the copy that could have updated to something else is gone: were
        // the release for a later macOS, an app this Mac does not open would be all there is. A
        // bundle that does not say which macOS it needs is not thereby one that opens anywhere.
        // This comes after the signature, so that what the window says the release needs is the
        // release's own word.
        guard let needed = info["LSMinimumSystemVersion"] as? String, let numbers = numbers(ofMacOS: needed)
        else { return .failed(.noMinimumMacOS) }
        let macOS = surroundings.macOS
        guard ![macOS.majorVersion, macOS.minorVersion, macOS.patchVersion].lexicographicallyPrecedes(numbers)
        else { return .failed(.needsLaterMacOS(needed)) }

        let inPlace: URL
        switch await swap(unpacked, in: surroundings, settingAsideIn: folder) {
        case .made(let bundle): inPlace = bundle
        case .ended(let outcome): return outcome
        }

        // Where the relaunch is set going, this copy quits and does not come back from it, and
        // nothing after it is run: what the install made on its way goes now.
        try? manager.removeItem(at: folder)
        do {
            try await surroundings.relaunch(inPlace)
        } catch {
            return .failed(.cannotRelaunch)
        }
        return .installed
    }

    /// How the swap ended.
    private enum Swap {
        /// The new bundle is in place, here, and the relaunch is to come.
        case made(inPlace: URL)
        /// The install ends here, as this says.
        case ended(Outcome)
    }

    /// The last look at whether the install was called off, then the fifth step, the swap of the
    /// bundle in `surroundings` for `unpacked`, both on the main actor and in one go. A quit comes
    /// on the main thread, and so does the update window's close, which calls an install off: in
    /// one go, neither can come between the look and the swap, or between the moves of a swap on a
    /// disk that cannot swap two names at once. That disk would be left with the old bundle aside
    /// and nothing in its place. What is left of the old bundle beside the new one goes to `folder`,
    /// with what the install made on its way.
    @MainActor private static func swap(
        _ unpacked: URL, in surroundings: UpdaterSurroundings, settingAsideIn folder: URL
    ) -> Swap {
        // The last place to stop for an install that was called off.
        guard !Task.isCancelled else { return .ended(.calledOff) }

        // Which bundle is which is noted before the swap: after one that failed, their places no
        // longer tell.
        let bundle = surroundings.bundle
        let (old, new) = (file(at: bundle), file(at: unpacked))
        do {
            return .made(inPlace: try surroundings.replace(bundle, unpacked))
        } catch {
            // A replacement that failed is not always one that replaced nothing: what is so is on
            // the disk, and that is where to look. On macOS 27.2 it was seen to fail in three ways.
            // Foundation tells where the old bundle is by now, under a key that its documentation
            // names and its headers do not declare. It is taken at its word only where the old
            // bundle is what is there.
            let aside = ((error as NSError).userInfo["NSFileOriginalItemLocationKey"] as? URL)
                .flatMap { place in old != nil && file(at: place) == old ? place : nil }
            switch file(at: bundle) {
            case let there? where there == old:
                // With nothing moved, as where the folder can no longer be written to.
                return .ended(.failed(.cannotReplace))
            case let there? where there == new:
                // With the new bundle in place, and the old one not cleared away, as where
                // something within it cannot be removed: it is installed, and the relaunch is
                // still to come. What is left of the old one, which can be in the folder the app
                // is in, goes with what the install made on its way.
                if let aside {
                    try? FileManager.default.moveItem(at: aside, to: folder.appendingPathComponent("Replaced"))
                }
                return .made(inPlace: bundle)
            default:
                // With the old bundle moved aside and the new one not come, on a disk that
                // cannot swap two names at once: the old one is put back.
                guard let aside, (try? FileManager.default.moveItem(at: aside, to: bundle)) != nil
                else { return .ended(.failed(.movedAside(to: aside))) }
                return .ended(.failed(.cannotReplace))
            }
        }
    }

    /// What a bundle on disk says of itself in its Info.plist, read anew: `Bundle` remembers what
    /// it once read at a path, and an install changes what is there. Nothing, where it cannot be
    /// read.
    private static func info(of bundle: URL) -> [String: Any] {
        guard let data = try? Data(contentsOf: bundle.appendingPathComponent("Contents/Info.plist")),
              let info = try? PropertyListSerialization.propertyList(from: data, format: nil)
        else { return [:] }
        return info as? [String: Any] ?? [:]
    }

    /// The three numbers of a version of macOS, written as `LSMinimumSystemVersion` is: one to
    /// three numbers in digits, with a dot between two, and those left out are zero. None for
    /// anything else.
    private static func numbers(ofMacOS version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...3).contains(parts.count) else { return nil }
        // Digits alone: `Int` would read a sign as well, and the digits of other scripts are not
        // what macOS reads either. A number too great for an `Int` is none.
        let numbers = parts.compactMap { part in part.allSatisfy { ("0"..."9").contains($0) } ? Int(part) : nil }
        guard numbers.count == parts.count else { return nil }
        return numbers + Array(repeating: 0, count: 3 - numbers.count)
    }

    /// Whether a bundle is what was signed, the whole of it, as `codesign --verify --deep --strict`
    /// tells: every slice of its executable, each of its resources, and any code within it. The
    /// signature is ad hoc, so this shows that nothing was changed since, and not who signed. It
    /// is all that stands in for Gatekeeper, which an update does not pass through, and no part of
    /// it is to be left out.
    private static func signatureIsIntact(of bundle: URL) -> Bool {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(bundle as CFURL, [], &code) == errSecSuccess, let code else { return false }
        let whole = SecCSFlags(rawValue:
            // Left out, only the slice for this Mac's processor is looked at.
            kSecCSCheckAllArchitectures
                | kSecCSCheckNestedCode
                // What a signature does not seal and the bundle holds all the same: bytes after
                // the end of the executable, a file beside `Contents`.
                | kSecCSStrictValidate
                | kSecCSRestrictSymlinks
                | kSecCSRestrictSidebandData
                // The same check, on this thread alone. Left to itself it hands the resources to
                // other threads and waits for them, and the threads Swift runs its tasks on are
                // not to wait like that: when all of them do at once, as in the tests, which
                // install many bundles side by side, the work they wait for is never started.
                | kSecCSSingleThreaded)
        // Without the network: an ad hoc signature names no certificate to ask anyone about, and
        // the requests of an update, for the latest release and for its zip, are the only ones
        // Pipsqueak makes of its own.
        return SecStaticCodeCheckValidity(code, whole.union(.noNetworkAccess), nil) == errSecSuccess
    }

    /// Which file is at a place, by the number the file system knows it by: what tells one bundle
    /// from another whatever their names, and wherever they are moved on the one disk. None where
    /// nothing is there.
    private static func file(at place: URL) -> Int? {
        (try? FileManager.default.attributesOfItem(atPath: place.path))?[.systemFileNumber] as? Int
    }

    /// The SHA-256 of a file, as `Release.Asset` writes one: 64 hexadecimal digits, in lower case.
    /// None for a file that cannot be read, which matches no digest.
    private static func sha256(of file: URL) -> String? {
        guard let bytes = try? Data(contentsOf: file, options: .mappedIfSafe) else { return nil }
        return SHA256.hash(data: bytes).map { String(format: "%02x", $0) }.joined()
    }

    /// Runs one of the tools every Mac has, and says whether it ended well.
    private static func succeeds(_ tool: String, _ arguments: [String]) async -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        // What the tool has to say is for no one, and Pipsqueak's own output is not its to write to.
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        return await withCheckedContinuation { continuation in
            process.terminationHandler = { process in
                continuation.resume(returning: process.terminationReason == .exit && process.terminationStatus == 0)
            }
            do {
                try process.run()
            } catch {
                // It never started, so it will never end: the handler is not called.
                process.terminationHandler = nil
                continuation.resume(returning: false)
            }
        }
    }
}
