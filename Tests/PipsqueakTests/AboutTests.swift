import AppKit
import Testing
@testable import Pipsqueak

@MainActor
struct AboutTests {
    @Test func buildIsReadFromWhatBundlingWroteInInfoPlist() {
        let build = BuildInfo(info: ["CFBundleShortVersionString": "0.2.0", "PipsqueakCommit": "f562f4d"])
        #expect(build == BuildInfo(version: "0.2.0", commit: "f562f4d"))
    }

    @Test func aboutShowsTheVersionAndTheCommit() {
        let about = AboutView(build: BuildInfo(version: "0.2.0", commit: "f562f4d"))
        #expect(about.versionLabel.stringValue == "Version 0.2.0 (f562f4d)")
    }

    /// A build made outside a git checkout has no commit to show.
    @Test func buildWithoutACommitShowsTheVersionAlone() {
        let build = BuildInfo(info: ["CFBundleShortVersionString": "0.2.0"])
        #expect(build.commit == nil)
        #expect(build.summary == "Version 0.2.0")
    }

    @Test func buildMarkedAsAReleaseInInfoPlistIsAReleaseBuild() {
        let build = BuildInfo(info: ["CFBundleShortVersionString": "0.2.0", "PipsqueakRelease": true])
        #expect(build.isRelease)
    }

    /// A build of your own is bundled without a version, and so without the marker.
    @Test func buildWithoutTheReleaseMarkerIsNotAReleaseBuild() {
        let build = BuildInfo(info: ["CFBundleShortVersionString": "0.1.0", "PipsqueakCommit": "f562f4d"])
        #expect(!build.isRelease)
    }
}
