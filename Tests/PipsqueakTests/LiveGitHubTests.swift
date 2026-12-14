import Foundation
import Testing
@testable import Pipsqueak

/// Checks the real GitHub's answer for the latest release against what the check reads of it,
/// asking as the app asks, with the updater's own session.
/// It needs the network, so it only runs on request:
///
///     PIPSQUEAK_LIVE=1 swift test --filter LiveGitHub
///
/// It cannot pass while the repository is private: GitHub then answers 404 to whoever asks
/// without a token, as the check does.
@Suite(.enabled(if: ProcessInfo.processInfo.environment["PIPSQUEAK_LIVE"] != nil))
struct LiveGitHubTests {
    @Test func latestReleaseHasATagThatIsAVersionAndItsZipWithASHA256Digest() async {
        // No release is as old as 0.0.0, so the latest one is an update whichever it is.
        let outcome = await UpdateCheck.run(in: .real(build: BuildInfo(version: "0.0.0", commit: nil)))

        guard case .update(let latest) = outcome else {
            Issue.record("The check found \(outcome)")
            return
        }
        #expect(
            latest.asset != nil,
            "Release \(latest.version) lacks Pipsqueak-\(latest.version).zip, or a sha256 digest for it")
    }
}
