import AppKit
import Foundation
import Testing
@testable import Pipsqueak

@MainActor
struct BrowserExtensionTests {
    @Test func installPutsTheExtensionThisCopyCarriesWhereTheBrowserLoadsItFrom() throws {
        try withExtensions(carried: "0.5.0") { browserExtension in
            #expect(!browserExtension.isInstalled)

            try browserExtension.install()

            #expect(browserExtension.isInstalled)
            #expect(BrowserExtension.version(of: browserExtension.installed) == Version(0, 5, 0))
            #expect(try contents(of: browserExtension.installed) == ["background.js", "icons", "manifest.json"])
        }
    }

    /// Chosen again, it puts the Extension in place afresh, whatever is there: a newer one, from a
    /// release, in place of a build of your own's, and what was left in the folder goes.
    @Test func installReplacesWhateverCopyIsThereOfAnyVersion() throws {
        try withExtensions(carried: "0.1.0", installed: "0.9.0") { browserExtension in
            try Data().write(to: browserExtension.installed.appendingPathComponent("left-behind.js"))

            try browserExtension.install()

            #expect(BrowserExtension.version(of: browserExtension.installed) == Version(0, 1, 0))
            #expect(try contents(of: browserExtension.installed) == ["background.js", "icons", "manifest.json"])
        }
    }

    @Test func aCopyThatCarriesNoExtensionInstallsNothing() throws {
        try withExtensions(carried: nil) { browserExtension in
            #expect(throws: BrowserExtension.Failure.notBundled) { try browserExtension.install() }
            #expect(!browserExtension.isInstalled)
        }
    }

    @Test func anExtensionThatWasNeverInstalledIsNotInstalledByAnUpdate() throws {
        try withExtensions(carried: "0.5.0") { browserExtension throws in
            #expect(try browserExtension.updateIfInstalled() == false)
            #expect(!browserExtension.isInstalled)
        }
    }

    @Test(arguments: [
        ("0.4.0", true),
        ("0.4.9", true),
        // The same version, carried again: nothing to reload.
        ("0.5.0", false),
        // Never an older one: a build of your own does not undo a release's Extension.
        ("0.5.1", false),
        ("1.0.0", false),
    ])
    func anUpdateReplacesAnInstalledExtensionOnlyWithANewerOne(installed: String, isReplaced: Bool) throws {
        try withExtensions(carried: "0.5.0", installed: installed) { browserExtension throws in
            #expect(try browserExtension.updateIfInstalled() == isReplaced)
            let expected: Version? = isReplaced ? Version(0, 5, 0) : Version(installed)
            #expect(BrowserExtension.version(of: browserExtension.installed) == expected)
        }
    }

    /// A copy with no version to read is no whole Extension, and the one carried mends it.
    @Test(arguments: [nil, "{ not json", #"{"name": "Pipsqueak"}"#, #"{"version": "0.5"}"#])
    func anUpdateReplacesAnInstalledExtensionWhoseVersionCannotBeRead(manifest: String?) throws {
        try withExtensions(carried: "0.5.0", installed: "0.4.0") { browserExtension in
            let file = browserExtension.installed.appendingPathComponent("manifest.json")
            if let manifest {
                try Data(manifest.utf8).write(to: file)
            } else {
                try FileManager.default.removeItem(at: file)
            }

            #expect(try browserExtension.updateIfInstalled())
            #expect(BrowserExtension.version(of: browserExtension.installed) == Version(0, 5, 0))
        }
    }

    @Test func anUpdateLeavesTheInstalledExtensionAloneWhereThisCopyCarriesNone() throws {
        try withExtensions(carried: nil, installed: "0.4.0") { browserExtension throws in
            #expect(try browserExtension.updateIfInstalled() == false)
            #expect(BrowserExtension.version(of: browserExtension.installed) == Version(0, 4, 0))
        }
    }

    /// The manifest in the repository, which a build of your own carries as it is: its version has
    /// to be one the app reads, or a build of your own would replace any copy it found.
    @Test func theExtensionInTheRepositoryHasAVersionTheAppReads() throws {
        let repository = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        #expect(BrowserExtension.version(of: repository.appendingPathComponent("extension")) != nil)
    }
}

@MainActor
struct BrowserExtensionViewTests {
    private let folder = URL(fileURLWithPath: NSHomeDirectory())
        .appendingPathComponent("Library/Application Support/Pipsqueak/Extension")

    @Test func onceInstalledTheWindowShowsTheFolderAndTheStepsThatLoadIt() throws {
        let view = BrowserExtensionView(folder: folder, failure: nil)
        #expect(view.headline.stringValue == "Add the Extension to your browser")
        // From the home folder, which fits the window, and which Go to Folder takes as well.
        #expect(try #require(view.pathLabel).stringValue == "~/Library/Application Support/Pipsqueak/Extension")
        #expect(view.failureLabel == nil)
        #expect(view.fittingSize.width == 440)
    }

    @Test func copyPathPutsTheFolderOnThePasteboardForGoToFolder() throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("PipsqueakTests-\(UUID().uuidString)"))
        defer { pasteboard.releaseGlobally() }
        let view = BrowserExtensionView(folder: folder, failure: nil, pasteboard: pasteboard, reveal: { _ in })

        try #require(view.copyPathButton).performClick(nil)

        #expect(pasteboard.string(forType: .string) == folder.path)
    }

    @Test func showInFinderShowsTheFolder() throws {
        var revealed: [URL] = []
        let view = BrowserExtensionView(folder: folder, failure: nil, reveal: { revealed.append($0) })

        try #require(view.showInFinderButton).performClick(nil)

        #expect(revealed == [folder])
    }

    @Test func aCopyThatCarriesNoExtensionSaysSoAndOffersNothing() throws {
        let view = BrowserExtensionView(folder: folder, failure: BrowserExtension.Failure.notBundled)
        #expect(view.headline.stringValue == "Pipsqueak could not put the Extension in place")
        #expect(try #require(view.failureLabel).stringValue.hasPrefix("This copy of Pipsqueak carries no Extension"))
        #expect(view.pathLabel == nil && view.copyPathButton == nil && view.showInFinderButton == nil)
    }

    @Test func aFolderThatCouldNotBeWrittenSaysWhatTheDiskSaid() throws {
        let failure = CocoaError(.fileWriteNoPermission)
        let view = BrowserExtensionView(folder: folder, failure: failure)
        #expect(try #require(view.failureLabel).stringValue == failure.localizedDescription)
    }
}

/// Hands `body` the Extension as this one test has it: one carried, of the version given, or none,
/// and one installed, of the version given, or none yet, each in a folder of the test's own that is
/// removed once it is done.
@MainActor private func withExtensions(
    carried: String?, installed: String? = nil, _ body: (BrowserExtension) throws -> Void
) throws {
    let folder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        .appendingPathComponent("PipsqueakTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let bundled = try carried.map { try makeExtension(version: $0, in: folder.appendingPathComponent("Bundle")) }
    let place = folder.appendingPathComponent("Application Support/Pipsqueak/Extension", isDirectory: true)
    if let installed {
        let old = try makeExtension(version: installed, in: folder.appendingPathComponent("Old"))
        try FileManager.default.createDirectory(
            at: place.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: old, to: place)
    }
    try body(BrowserExtension(bundled: bundled, installed: place))
}

/// An Extension of the version given, as a folder holds it: a manifest, a script and its icons.
private func makeExtension(version: String, in parent: URL) throws -> URL {
    let folder = parent.appendingPathComponent("Extension", isDirectory: true)
    try FileManager.default.createDirectory(
        at: folder.appendingPathComponent("icons"), withIntermediateDirectories: true)
    try Data(#"{"manifest_version": 3, "name": "Pipsqueak", "version": "\#(version)"}"#.utf8)
        .write(to: folder.appendingPathComponent("manifest.json"))
    try Data("// \(version)".utf8).write(to: folder.appendingPathComponent("background.js"))
    try Data().write(to: folder.appendingPathComponent("icons/16.png"))
    return folder
}

private func contents(of folder: URL) throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
}
