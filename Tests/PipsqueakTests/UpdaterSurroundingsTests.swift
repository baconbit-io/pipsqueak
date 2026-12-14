import Foundation
import Testing
@testable import Pipsqueak

/// The session of the real surroundings, which can be looked at without the network: how it is
/// set up to ask GitHub. `LiveGitHubTests` asks with it, and in `DebugFeedTests` the real fetch
/// and the real download read a feed of files with it.
struct UpdaterSurroundingsTests {
    private let configuration = URLSessionConfiguration.updater(build: BuildInfo(version: "0.2.0", commit: nil))

    @Test func sessionHoldsNoCookieNoCredentialsAndNoAnswer() {
        #expect(configuration.httpCookieStorage == nil)
        #expect(configuration.urlCredentialStorage == nil)
        #expect(configuration.urlCache == nil)
    }

    /// Left to itself, a session's user agent ends in the versions of CFNetwork and Darwin, which
    /// is to say of macOS, and it sends the languages its user reads. Neither is GitHub's to learn.
    @Test func sessionTellsTheAppsNameAndVersionAndNothingOfTheMacOrItsUser() {
        #expect(configuration.httpAdditionalHeaders as? [String: String] == [
            "User-Agent": "Pipsqueak/0.2.0",
            "Accept-Language": "en",
        ])
    }
}
