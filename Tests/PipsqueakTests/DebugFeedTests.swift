// A feed of one's own is in debug builds only, and so are the tests of it: `swift test` builds
// for debugging.
#if DEBUG
import Foundation
import Testing
@testable import Pipsqueak

/// A debug build pointed at a feed of its own, by an address in its defaults: defaults of the
/// test's own here. Nothing reaches the network: the feeds that are asked for real are files in a
/// temporary folder.
struct DebugFeedTests {
    // MARK: Which feed is asked

    @Test func checkAsksTheFeedTheDefaultsNameInPlaceOfGitHubs() async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set("https://feed.example/latest.json", forKey: "DebugBuildUpdateFeed")
            let asked = Asked()
            let latest = try release("0.3.0")

            let outcome = await UpdateCheck.run(in: .test(running: "0.2.0", defaults: defaults) { address in
                await asked.note(address)
                return try CannedAnswer.release("0.3.0").give()
            })

            #expect(await asked.addresses.map(\.absoluteString) == ["https://feed.example/latest.json"])
            // What the feed answers is read as GitHub's answer is.
            #expect(outcome == .update(latest))
        }
    }

    // MARK: Counting as a release build

    /// A build of your own never checks by itself. Pointed at a feed, it does, as a release build
    /// does, and it is that feed it asks.
    @MainActor
    @Test func buildOfYourOwnPointedAtAFeedChecksAsItOpensAndAsksThatFeed() async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set("https://feed.example/latest.json", forKey: "DebugBuildUpdateFeed")
            let asked = Asked()
            let updater = Updater(surroundings: .test(
                running: "0.2.0", isRelease: false, defaults: defaults
            ) { address in
                await asked.note(address)
                return try CannedAnswer.release("0.2.0").give()
            })

            await updater.checkOnStart()

            #expect(await asked.addresses.map(\.absoluteString) == ["https://feed.example/latest.json"])
        }
    }

    /// A build of your own installs nothing, and the feed is there to watch an install: while it
    /// is pointed at one, a debug build can install as a release build can.
    @Test func buildOfYourOwnPointedAtAFeedCanInstall() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            try await withDefaultsOfItsOwn { defaults in
                defaults.set("https://feed.example/latest.json", forKey: "DebugBuildUpdateFeed")
                var surroundings = copy.surroundings(isRelease: false)
                surroundings.defaults = defaults
                let latest = try release("0.3.0")

                #expect(UpdateInstall.obstacle(to: latest, in: surroundings) == nil)
            }
        }
    }

    /// While it is pointed there, and no longer: with the address taken out of its defaults, the
    /// same copy is a build of your own again. It asks GitHub when it is asked to check, asks
    /// nothing by itself, and installs nothing.
    @MainActor
    @Test func buildNoLongerPointedAtAFeedAsksGitHubAndIsABuildOfYourOwnAgain() async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set("https://feed.example/latest.json", forKey: "DebugBuildUpdateFeed")
            let asked = Asked()
            let surroundings = UpdaterSurroundings.test(
                running: "0.2.0", isRelease: false, defaults: defaults
            ) { address in
                await asked.note(address)
                return try CannedAnswer.release("0.3.0").give()
            }
            let latest = try release("0.3.0")

            defaults.removeObject(forKey: "DebugBuildUpdateFeed")
            await Updater(surroundings: surroundings).checkOnStart()
            #expect(await asked.addresses.isEmpty)
            #expect(UpdateInstall.obstacle(to: latest, in: surroundings) == .buildOfYourOwn)

            _ = await UpdateCheck.run(in: surroundings)
            #expect(await asked.addresses.map(\.absoluteString) == [
                "https://api.github.com/repos/baconbit-io/pipsqueak/releases/latest",
            ])
        }
    }

    // MARK: A feed served as files

    /// A feed of one's own is two files: what GitHub would answer for the release, and the zip
    /// that answer points at. The fetch and the download are the app's own here, so this is a
    /// whole update but for the relaunch, read from disk as a debug build reads it.
    @Test func wholeUpdateIsReadFromAFeedOfFilesByTheRealFetchAndTheRealDownload() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            try await withDefaultsOfItsOwn { defaults in
                let published = try copy.publish("0.3.0", zipOf: copy.build(version: "0.3.0"))
                let digest = try #require(published.release.asset?.sha256)
                let zipped = try Data(contentsOf: published.zip)
                let feed = copy.folder.appendingPathComponent("latest.json")
                try Data("""
                    {
                      "tag_name": "v0.3.0",
                      "html_url": "https://github.com/baconbit-io/pipsqueak/releases",
                      "assets": [{
                        "name": "Pipsqueak-0.3.0.zip",
                        "digest": "sha256:\(digest)",
                        "browser_download_url": "\(published.zip.absoluteString)"
                      }]
                    }
                    """.utf8).write(to: feed)
                defaults.set(feed.absoluteString, forKey: "DebugBuildUpdateFeed")
                let surroundings = realSurroundings(around: copy, defaults: defaults)

                let found = await UpdateCheck.run(in: surroundings)

                guard case .update(let update) = found else {
                    Issue.record("The check found \(found)")
                    return
                }
                #expect(update.version == Version(0, 3, 0))
                #expect(update.asset?.address.absoluteString == published.zip.absoluteString)
                #expect(update.asset?.sha256 == digest)

                // The copy was bundled as a build of your own: it is the feed that lets it install.
                let installed = await UpdateInstall.run(update, in: surroundings)

                #expect(installed == .installed)
                #expect(try version(of: copy.bundle) == "0.3.0")
                #expect(await copy.relaunched.bundles == [copy.bundle])
                // The feed is as it was, for the next update to be watched from it.
                #expect(try Data(contentsOf: published.zip) == zipped)
            }
        }
    }

    /// A feed whose file is not where the address says is a feed that does not answer, as GitHub
    /// is when it cannot be reached: the check fails, and says so.
    @Test func feedWhoseFileIsNotThereFailsTheCheckAsNoAnswer() async throws {
        try await withInstalledCopy(version: "0.2.0") { copy in
            try await withDefaultsOfItsOwn { defaults in
                let feed = copy.folder.appendingPathComponent("latest.json")
                defaults.set(feed.absoluteString, forKey: "DebugBuildUpdateFeed")

                let found = await UpdateCheck.run(in: realSurroundings(around: copy, defaults: defaults))

                #expect(found == .failed(.noAnswer))
            }
        }
    }

    /// What the app assembles for itself, around a copy in a test's folder: the fetch and the
    /// download are the real ones, held to the addresses of files, so that nothing reaches the
    /// network whatever is asked of them. The defaults are the test's, and the relaunch is only
    /// noted.
    private func realSurroundings(around copy: InstalledCopy, defaults: UserDefaults) -> UpdaterSurroundings {
        let real = UpdaterSurroundings.real(build: BuildInfo(version: copy.version, commit: nil))
        var surroundings = real
        surroundings.defaults = defaults
        surroundings.bundle = copy.bundle
        surroundings.fetch = { address in
            guard address.isFileURL else {
                Issue.record("The network was asked for \(address)")
                throw URLError(.unsupportedURL)
            }
            return try await real.fetch(address)
        }
        surroundings.download = { address, file in
            guard address.isFileURL else {
                Issue.record("The network was asked for \(address)")
                throw URLError(.unsupportedURL)
            }
            return try await real.download(address, file)
        }
        surroundings.relaunch = { [relaunched = copy.relaunched] bundle in await relaunched.note(bundle) }
        return surroundings
    }
}
#endif
