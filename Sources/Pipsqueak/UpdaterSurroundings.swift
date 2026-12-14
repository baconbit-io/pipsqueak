import AppKit

/// What the updater is handed of the world around it, as one value. The real ones are assembled
/// in `real(build:)`; a test hands it a canned answer in place of GitHub's, defaults of its own
/// and a clock that stands still, notes what it is asked to show in place of showing it, and
/// gives it a bundle in a temporary folder in place of the app's, with a relaunch that only notes
/// that it was asked for.
struct UpdaterSurroundings: Sendable {
    /// The copy that is running, as its bundle marks it. What the updater goes by is `build`.
    var buildAsMarked: BuildInfo
    /// Fetches an address: the status and the body of the answer, or the error of a request that
    /// got none, as `URLSession` throws it.
    var fetch: @Sendable (URL) async throws -> (status: Int, body: Data)
    /// The defaults the updater keeps its keys in, which `UpdateDefaults.swift` names.
    // `nonisolated(unsafe)`, because the declaration of `UserDefaults` does not tell Swift what
    // its documentation says: that it is safe to use from any thread.
    nonisolated(unsafe) var defaults: UserDefaults
    /// What time it is, whenever it is asked.
    var now: @Sendable () -> Date
    /// Opens a page in the user's browser: a release's page, which `Release` only takes at a web
    /// address.
    var openPage: @MainActor @Sendable (URL) -> Void
    /// Brings a window of the updater's in front of the user, whichever app they are in. It is
    /// among the surroundings because a test is not to put a window on anyone's screen.
    var bringForward: @MainActor @Sendable (AuxiliaryWindow) -> Void
    /// Downloads what is at an address into the file given, which is not there yet: the status of
    /// the answer, or the error of a request that got none, as `fetch` throws it, or that of a
    /// file that could not be put where it was to go, as `FileManager` throws it. Whatever the
    /// status, what came is in the file, and the file is for whoever named it to remove.
    var download: @Sendable (_ address: URL, _ file: URL) async throws -> Int
    /// The macOS this Mac runs, which a release has to open on to be installed here.
    var macOS: OperatingSystemVersion
    /// Where the bundle of the copy that is running is: what an install replaces.
    var bundle: URL
    /// Puts the bundle at `new` in the place of the one at `bundle`, in one replacement, and says
    /// where it then is. Throws where that failed, which is not to say that nothing was moved:
    /// what the error tells of it, and what `UpdateInstall` makes of that, is Foundation's
    /// `replaceItemAt`, as `replaceItem(_:with:)` below calls it. On the main actor, where no quit
    /// can come in the middle of it: nothing it does is to wait on the main thread.
    var replace: @MainActor @Sendable (_ bundle: URL, _ new: URL) throws -> URL
    /// Opens the bundle given as soon as this copy is gone, and quits this copy. Throws where
    /// that could not be set going, and the copy then runs on.
    var relaunch: @Sendable (URL) async throws -> Void
}

extension UpdaterSurroundings {
    /// The copy that is running, as the updater is to take it: as its bundle marks it, for every
    /// build but one. A debug build that is pointed at a feed of its own counts as a release
    /// build for as long as it is pointed there, so that it checks as it opens and can install,
    /// which is what such a feed is there to watch.
    var build: BuildInfo {
        get {
            #if DEBUG
            if defaults.debugBuildUpdateFeed != nil {
                return BuildInfo(version: buildAsMarked.version, commit: buildAsMarked.commit, isRelease: true)
            }
            #endif
            return buildAsMarked
        }
        set { buildAsMarked = newValue }
    }
}

extension UpdaterSurroundings {
    /// Whether the error of a request that got no answer, as `fetch` and `download` throw it,
    /// says that the Mac has no connection, or lost it on the way. Any other is a connection that
    /// no answer came over. The check and the install tell the two apart alike, by this.
    static func saysNoConnection(_ error: any Error) -> Bool {
        switch (error as? URLError)?.code {
        case .notConnectedToInternet, .networkConnectionLost: true
        default: false
        }
    }

    /// The status an answer to the real fetch or the real download came with. Only an answer
    /// over HTTP has one to be read by: any other is no answer at all, but for what a debug build
    /// reads from a file.
    private static func status(of response: URLResponse) throws -> Int {
        if let response = response as? HTTPURLResponse { return response.statusCode }
        #if DEBUG
        // A feed of one's own is files on this Mac, the answer and the zip it points at: files
        // need no server, and App Transport Security would let no plain `http` through to one.
        // A file that was read comes with no status, and counts as answered with 200. One that
        // is not there is a request that got no answer, which the session throws by itself.
        if response.url?.isFileURL == true { return 200 }
        #endif
        throw URLError(.badServerResponse)
    }
}

extension UpdaterSurroundings {
    /// The real replacement, Foundation's. Of the old bundle's metadata nothing is kept: the new
    /// one is in all of it as its release made it. A test of the install goes by this one too, on
    /// bundles of its own.
    static func replaceItem(_ bundle: URL, with new: URL) throws -> URL {
        try FileManager.default.replaceItemAt(bundle, withItemAt: new, options: .usingNewMetadataOnly) ?? bundle
    }
}

extension UpdaterSurroundings {
    /// The real ones, for the build given.
    static func real(build: BuildInfo) -> UpdaterSurroundings {
        let session = URLSession(configuration: .updater(build: build))
        return UpdaterSurroundings(
            buildAsMarked: build,
            fetch: { address in
                let (body, response) = try await session.data(from: address)
                return (try status(of: response), body)
            },
            defaults: .standard,
            now: { Date() },
            openPage: { NSWorkspace.shared.open($0) },
            bringForward: { $0.present() },
            download: { address, file in
                let (landed, response) = try await session.download(from: address)
                // The session puts a download where it chooses, and leaves it there for good. It
                // is gone from there once it is moved, and removed where it is not.
                defer { try? FileManager.default.removeItem(at: landed) }
                let answered = try status(of: response)
                try FileManager.default.moveItem(at: landed, to: file)
                return answered
            },
            macOS: ProcessInfo.processInfo.operatingSystemVersion,
            bundle: Bundle.main.bundleURL,
            replace: replaceItem(_:with:),
            relaunch: { bundle in try await Relaunch.quitAndOpen(bundle) })
    }
}

extension URLSessionConfiguration {
    /// How the updater's session is set up, apart from the web view's and from every other
    /// session: what the player knows of its user never goes out with an update's requests. All
    /// that goes out besides an address is the app's name and its version.
    static func updater(build: BuildInfo) -> URLSessionConfiguration {
        // Ephemeral, so that nothing is written to disk. It would still keep cookies, credentials
        // and answers in memory, and send them back, for as long as the app runs.
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.httpAdditionalHeaders = [
            // Without one of its own, a session ends its user agent in the versions of CFNetwork and
            // Darwin, which give away the version of macOS.
            "User-Agent": "Pipsqueak/\(build.version)",
            // Left unset, it carries the languages the user reads, in their order of preference.
            "Accept-Language": "en",
        ]
        return configuration
    }
}
