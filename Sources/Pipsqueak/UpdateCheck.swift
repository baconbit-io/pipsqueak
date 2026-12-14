import Foundation

/// The check for a newer release: asks GitHub which release is the latest, and compares it with
/// the copy that is running.
enum UpdateCheck {
    /// GitHub's API for the latest release of Pipsqueak. Drafts and prereleases are never it.
    static let feed = URL(string: "https://api.github.com/repos/baconbit-io/pipsqueak/releases/latest")!

    /// The feed a check asks, where it runs: GitHub's. A debug build that is pointed at a feed of
    /// its own asks that one, for as long as it is pointed there.
    private static func feed(in surroundings: UpdaterSurroundings) -> URL {
        #if DEBUG
        if let own = surroundings.defaults.debugBuildUpdateFeed { return own }
        #endif
        return feed
    }

    /// What a check found.
    enum Outcome: Equatable, Sendable {
        /// The latest release is newer than the copy that is running.
        case update(Release)
        /// The copy that is running is the latest release, or is ahead of it.
        case upToDate
        /// The check could not tell. Never to be taken for up to date.
        case failed(Failure)
    }

    /// Why a check could not tell, each a sentence of its own for whoever asked.
    enum Failure: Equatable, Sendable {
        /// The copy that is running has no version that can be read as one, as when it is run
        /// outside its bundle, so there is nothing to hold a release against. GitHub was not asked.
        case unknownRunningVersion
        /// The Mac has no connection to ask over.
        case noConnection
        /// There is a connection, and no answer came over it: GitHub was not found or not reached,
        /// or took too long.
        case noAnswer
        /// GitHub answered with an error, of this status: 404 while the repository is private, 403
        /// or 429 to an address that has asked too often.
        case errorStatus(Int)
        /// GitHub's answer is not a release Pipsqueak can read: it lacks a tag that is a version, or
        /// a page at a web address.
        case unreadableAnswer
    }

    /// Asks the feed, once, and says what it found. Whatever goes wrong is an outcome too: there
    /// is nothing to catch.
    static func run(in surroundings: UpdaterSurroundings) async -> Outcome {
        // A release is an update only when its version is greater than the running one, which takes
        // two versions to say.
        guard let running = Version(surroundings.build.version) else { return .failed(.unknownRunningVersion) }
        let answer: (status: Int, body: Data)
        do {
            answer = try await surroundings.fetch(feed(in: surroundings))
        } catch {
            return .failed(UpdaterSurroundings.saysNoConnection(error) ? .noConnection : .noAnswer)
        }
        guard answer.status == 200 else { return .failed(.errorStatus(answer.status)) }
        guard let latest = Release(gitHubAnswer: answer.body) else { return .failed(.unreadableAnswer) }
        return latest.version > running ? .update(latest) : .upToDate
    }
}
