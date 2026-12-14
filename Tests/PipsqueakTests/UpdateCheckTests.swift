import Foundation
import Testing
@testable import Pipsqueak

/// The check, with GitHub's answer canned: nothing here reaches the network.
struct UpdateCheckTests {
    /// All that the check reads of GitHub's answer is here, among a little of what it does not.
    @Test func newerReleaseIsReportedAsAnUpdateWithItsVersionPageAssetAndDigest() async throws {
        let outcome = await check(running: "0.2.0", answer: """
            {
              "url": "https://api.github.com/repos/baconbit-io/pipsqueak/releases/480668342",
              "html_url": "https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0",
              "tag_name": "v0.3.0",
              "name": "v0.3.0",
              "draft": false,
              "prerelease": false,
              "assets": [
                {
                  "name": "Pipsqueak-0.3.0.zip",
                  "content_type": "application/zip",
                  "size": 1943326,
                  "digest": "sha256:eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d",
                  "browser_download_url": "https://github.com/baconbit-io/pipsqueak/releases/download/v0.3.0/Pipsqueak-0.3.0.zip"
                }
              ],
              "body": "### Features"
            }
            """)

        let page = try #require(URL(string: "https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"))
        let zip = try #require(URL(
            string: "https://github.com/baconbit-io/pipsqueak/releases/download/v0.3.0/Pipsqueak-0.3.0.zip"))
        #expect(outcome == .update(Release(
            version: Version(0, 3, 0),
            page: page,
            asset: Release.Asset(
                address: zip, sha256: "eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d"))))
    }

    @Test(arguments: [
        (running: "0.2.0", latest: "0.2.0"),
        (running: "0.2.0", latest: "0.1.0"),
        (running: "0.2.1", latest: "0.2.0"),
        // The older of the two, though as text it comes after 0.10.0.
        (running: "0.10.0", latest: "0.9.0"),
    ])
    func releaseOfTheRunningVersionOrAnOlderOneIsUpToDate(running: String, latest: String) async {
        let outcome = await check(running: running, answer: gitHubAnswer(release: latest))
        #expect(outcome == .upToDate)
    }

    /// Not an update, whatever the tag was meant to say: nothing shows it to be newer.
    @Test(arguments: ["0.3.0", "v0.3", "v0.3.0-beta.1", "latest", ""])
    func tagThatIsNotAVersionFailsTheCheck(_ tag: String) async {
        let outcome = await check(running: "0.2.0", answer: gitHubAnswer(tag: tag, assets: []))
        #expect(outcome == .failed(.unreadableAnswer))
    }

    /// Announced all the same, for its page: only the install needs the zip.
    @Test(arguments: [
        [],
        ["Pipsqueak-0.3.0.dmg"],
        ["Pipsqueak.zip", "Source code.zip"],
        // The zip of another release, and names that only look like this one's.
        ["Pipsqueak-0.2.0.zip"],
        ["pipsqueak-0.3.0.zip", "Pipsqueak-0.3.0.zip.sha256", "Pipsqueak-v0.3.0.zip"],
    ])
    func releaseWithoutItsZipIsAnUpdateWithNoAsset(_ names: [String]) async throws {
        let assets = names.map { gitHubAsset(named: $0, in: "v0.3.0") }
        let outcome = await check(running: "0.2.0", answer: gitHubAnswer(tag: "v0.3.0", assets: assets))

        let page = try #require(URL(string: "https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"))
        #expect(outcome == .update(Release(version: Version(0, 3, 0), page: page, asset: nil)))
    }

    /// A zip that nothing could be checked against is as good as none.
    @Test(arguments: [
        "null",
        #""""#,
        #""sha256:""#,
        // A SHA-256 is 64 hexadecimal digits: these are 63, 65, and 64 that are not all hexadecimal.
        #""sha256:eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899""#,
        #""sha256:eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d0""#,
        #""sha256:gebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d""#,
        // Another digest, and a SHA-256 that does not say it is one.
        #""sha512:eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d""#,
        #""eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d""#,
    ])
    func releaseWhoseZipHasNoSHA256DigestIsAnUpdateWithNoAsset(_ digest: String) async throws {
        let zip = gitHubAsset(named: "Pipsqueak-0.3.0.zip", in: "v0.3.0", digest: digest)
        let outcome = await check(running: "0.2.0", answer: gitHubAnswer(tag: "v0.3.0", assets: [zip]))

        let page = try #require(URL(string: "https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"))
        #expect(outcome == .update(Release(version: Version(0, 3, 0), page: page, asset: nil)))
    }

    /// A tag and a page are all it takes to announce a release. What its list of assets lacks, be
    /// it the list itself, keeps only the install from it.
    @Test(arguments: [
        "",
        #", "assets": null"#,
        #", "assets": [{"name": "Pipsqueak-0.3.0.zip"}]"#,
        // The zip with no address, and with one that is not an address.
        """
        , "assets": [{
          "name": "Pipsqueak-0.3.0.zip",
          "digest": "sha256:eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d"
        }]
        """,
        """
        , "assets": [{
          "name": "Pipsqueak-0.3.0.zip",
          "digest": "sha256:eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d",
          "browser_download_url": ""
        }]
        """,
        // The zip with no digest at all, where GitHub would at least say `null`.
        """
        , "assets": [{
          "name": "Pipsqueak-0.3.0.zip",
          "browser_download_url": "https://github.com/baconbit-io/pipsqueak/releases/download/v0.3.0/Pipsqueak-0.3.0.zip"
        }]
        """,
        // An asset with no name, which is not the zip.
        """
        , "assets": [{
          "digest": "sha256:eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d",
          "browser_download_url": "https://github.com/baconbit-io/pipsqueak/releases/download/v0.3.0/Pipsqueak-0.3.0.zip"
        }]
        """,
    ])
    func releaseIsAnnouncedOnItsTagAndItsPageWhateverItsAssetsLack(_ assets: String) async throws {
        let answer = """
            {"tag_name": "v0.3.0", "html_url": "https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"\(assets)}
            """
        let outcome = await check(running: "0.2.0", answer: answer)

        let page = try #require(URL(string: "https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"))
        #expect(outcome == .update(Release(version: Version(0, 3, 0), page: page, asset: nil)))
    }

    /// The install compares it with the SHA-256 it computes, so it comes in one case whatever
    /// GitHub's, which is lower case today.
    @Test func digestIsReportedInLowerCase() async {
        let zip = gitHubAsset(
            named: "Pipsqueak-0.3.0.zip", in: "v0.3.0",
            digest: #""sha256:EEBBD4401B6833D8EA8D4CE50ED6D3B5DF478F9EEB165C8B836CEB03A83C899D""#)
        let outcome = await check(running: "0.2.0", answer: gitHubAnswer(tag: "v0.3.0", assets: [zip]))

        guard case .update(let update) = outcome else {
            Issue.record("The check found \(outcome)")
            return
        }
        #expect(update.asset?.sha256 == "eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d")
    }

    /// 404 is what GitHub answers while the repository is private, 403 or 429 an address that has
    /// asked too often. Whatever comes with an error is not read: here, a release that is newer.
    @Test(arguments: [403, 404, 429, 500, 503])
    func errorStatusFailsTheCheck(_ status: Int) async {
        let outcome = await check(running: "0.2.0", status: status, answer: gitHubAnswer(release: "0.3.0"))
        #expect(outcome == .failed(.errorStatus(status)))
    }

    /// The Mac is offline, or its connection dropped while it was asking: the user's to mend, and
    /// a sentence of its own.
    @Test(arguments: [URLError.Code.notConnectedToInternet, .networkConnectionLost])
    func noConnectionFailsTheCheckAsNoConnection(_ code: URLError.Code) async {
        let outcome = await UpdateCheck.run(in: .test(running: "0.2.0") { _ in throw URLError(code) })
        #expect(outcome == .failed(.noConnection))
    }

    /// A connection, and no answer over it: GitHub was not found or not reached, took too long, or
    /// said what is not HTTP. Nothing the user can mend but by trying again later.
    @Test(arguments: [
        URLError.Code.timedOut, .cannotFindHost, .cannotConnectToHost, .secureConnectionFailed, .badServerResponse,
    ])
    func gitHubNotAnsweringFailsTheCheckAsNoAnswer(_ code: URLError.Code) async {
        let outcome = await UpdateCheck.run(in: .test(running: "0.2.0") { _ in throw URLError(code) })
        #expect(outcome == .failed(.noAnswer))
    }

    /// A release is told by its tag and its page: an answer without both says nothing of one.
    @Test(arguments: [
        "",
        "<!doctype html><title>Sign in to the network</title>",
        "{}",
        "[]",
        #"{"message": "Not Found", "status": "404"}"#,
        #"{"tag_name": "v0.3.0"}"#,
        #"{"tag_name": "v0.3.0", "html_url": ""}"#,
        #"{"tag_name": "v0.3.0", "html_url": null}"#,
        #"{"html_url": "https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"}"#,
        #"{"tag_name": 3, "html_url": "https://github.com/baconbit-io/pipsqueak/releases/tag/v0.3.0"}"#,
        // A page is for the browser to open: what is not a web address is not one.
        #"{"tag_name": "v0.3.0", "html_url": "releases/tag/v0.3.0"}"#,
        #"{"tag_name": "v0.3.0", "html_url": "file:///Applications/Calculator.app"}"#,
        #"{"tag_name": "v0.3.0", "html_url": "x-apple.systempreferences:com.apple.preference.security"}"#,
    ])
    func answerThatIsNotAReleaseFailsTheCheck(_ answer: String) async {
        let outcome = await check(running: "0.2.0", answer: answer)
        #expect(outcome == .failed(.unreadableAnswer))
    }

    /// An address is all the check can say to GitHub, and it is this one and no other: there is
    /// no token in it, no name and no question.
    @Test func checkAsksTheLatestReleaseAddressAndCarriesNoCredentials() async {
        let asked = Asked()
        _ = await UpdateCheck.run(in: .test(running: "0.2.0") { address in
            await asked.note(address)
            return (200, Data(gitHubAnswer(release: "0.3.0").utf8))
        })
        #expect(await asked.addresses.map(\.absoluteString) == [
            "https://api.github.com/repos/baconbit-io/pipsqueak/releases/latest",
        ])
    }

    /// A copy run outside its bundle, as by `swift run`, has `unknown` for a version, and one
    /// packaged by hand can be given any. With nothing to hold a release against, the check cannot
    /// call it an update or the copy up to date, and has nothing to ask GitHub for.
    @Test(arguments: ["unknown", "", "0.2", "0.2.0-dev"])
    func copyWhoseOwnVersionCannotBeReadFailsTheCheckAndAsksNothing(_ version: String) async {
        let asked = Asked()
        let outcome = await UpdateCheck.run(in: .test(running: version) { address in
            await asked.note(address)
            return (200, Data(gitHubAnswer(release: "0.3.0").utf8))
        })
        #expect(outcome == .failed(.unknownRunningVersion))
        #expect(await asked.addresses.isEmpty)
    }

    /// What the check finds for a copy of the version given, where GitHub gives this answer.
    private func check(running version: String, status: Int = 200, answer: String) async -> UpdateCheck.Outcome {
        await UpdateCheck.run(in: .test(running: version) { _ in (status, Data(answer.utf8)) })
    }
}

/// The addresses a test's surroundings were asked to fetch.
actor Asked {
    private(set) var addresses: [URL] = []

    func note(_ address: URL) {
        addresses.append(address)
    }
}

extension UpdaterSurroundings {
    /// The surroundings a test hands the updater: a copy of the version given, a build of your own
    /// unless it is said to be a release build, `fetch` in place of the network, a clock stopped
    /// at `now`, and `shown` in place of the screen, where a test looks at it. There is no bundle
    /// where it says its own is, and nothing for it to download or to relaunch: a test of the
    /// install gives it those, as `InstalledCopy` does.
    ///
    /// A test of what the updater keeps in defaults hands it its own, from `withDefaultsOfItsOwn`,
    /// which removes them. Any other is handed defaults that hold nothing, and leave nothing
    /// behind for as long as nothing is kept in them.
    static func test(
        running version: String,
        isRelease: Bool = false,
        defaults: UserDefaults? = nil,
        now: Date = Date(timeIntervalSinceReferenceDate: 800_000_000),
        shown: Shown? = nil,
        fetch: @escaping @Sendable (URL) async throws -> (status: Int, body: Data)
    ) -> UpdaterSurroundings {
        UpdaterSurroundings(
            buildAsMarked: BuildInfo(version: version, commit: nil, isRelease: isRelease),
            fetch: fetch,
            defaults: defaults ?? .holdingNothing(),
            now: { now },
            openPage: { shown?.open($0) },
            bringForward: { shown?.bringForward($0) },
            download: { address, _ in
                Issue.record("A download was asked for, of \(address)")
                throw URLError(.unsupportedURL)
            },
            // Nothing can be at this path: /dev/null is not a folder.
            macOS: OperatingSystemVersion(majorVersion: 26, minorVersion: 2, patchVersion: 0),
            bundle: URL(fileURLWithPath: "/dev/null/Pipsqueak.app"),
            replace: UpdaterSurroundings.replaceItem(_:with:),
            relaunch: { bundle in Issue.record("A relaunch was asked for, of \(bundle.path)") })
    }
}

extension UserDefaults {
    /// Defaults that hold nothing, and are no app's and no other test's. They are a suite named by
    /// a path, as those of `withDefaultsOfItsOwn` are, in a folder that is not there: nothing is
    /// on disk until something is kept in them.
    static func holdingNothing() -> UserDefaults {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("PipsqueakTests-\(UUID().uuidString)")
        // Only the name of the app's own domain, or of the one every app shares, makes no suite.
        return UserDefaults(suiteName: folder.appendingPathComponent("defaults").path)!
    }
}

/// GitHub's answer for a release as the pipeline publishes one: tagged `v` and its version, with the
/// app's zip for its one asset, and the digest GitHub computes for it.
func gitHubAnswer(release version: String) -> String {
    gitHubAnswer(tag: "v\(version)", assets: [gitHubAsset(named: "Pipsqueak-\(version).zip", in: "v\(version)")])
}

/// GitHub's answer for a release, cut down to the fields the check reads and a few it does not.
func gitHubAnswer(tag: String, assets: [String]) -> String {
    """
    {
      "url": "https://api.github.com/repos/baconbit-io/pipsqueak/releases/480668342",
      "html_url": "https://github.com/baconbit-io/pipsqueak/releases/tag/\(tag)",
      "id": 480668342,
      "tag_name": "\(tag)",
      "name": "\(tag)",
      "draft": false,
      "prerelease": false,
      "assets": [\(assets.joined(separator: ", "))],
      "body": "### Features\\n\\n* an icon in the menu bar"
    }
    """
}

/// One of a release's assets, as GitHub lists it. `digest` goes in as JSON: a string in its quotes,
/// or `null`, which is what an asset uploaded before GitHub computed digests has.
func gitHubAsset(
    named name: String, in tag: String,
    digest: String = #""sha256:eebbd4401b6833d8ea8d4ce50ed6d3b5df478f9eeb165c8b836ceb03a83c899d""#
) -> String {
    """
    {
      "name": "\(name)",
      "content_type": "application/zip",
      "state": "uploaded",
      "size": 1943326,
      "digest": \(digest),
      "browser_download_url": "https://github.com/baconbit-io/pipsqueak/releases/download/\(tag)/\(name)"
    }
    """
}
