import Foundation

/// The Extension as the app keeps it: the one inside the bundle, which scripts/bundle.sh puts there,
/// and the copy a browser loads, in a folder of the app's own, which Install Browser Extension…
/// makes and every newer version of Pipsqueak brings up to date as it opens.
///
/// A browser loads an unpacked extension from a folder it is pointed at once, by hand, and reads it
/// again each time it starts. The bundle is no such folder: it moves with the app, runs from a
/// read-only copy when opened from where it was unzipped, and is replaced by every update. So the
/// browser is pointed at a copy, at a path that stays the same whatever becomes of the app.
///
/// The copy is put in place in one rename, the new folder for the old: a browser that reads it
/// meanwhile, as the Extension does when it looks for a newer self (background.js), finds one
/// version or the other, whole. Both ways of putting it there are on the main actor, as the
/// updater's swap of the bundle is: one swap at a time, and no quit in the middle of one, which on
/// a disk that cannot swap two names at once would leave the browser no folder to load.
struct BrowserExtension: Sendable {
    /// The Extension this copy of Pipsqueak carries. None for a copy run outside its bundle, as by
    /// `swift run`.
    let bundled: URL?
    /// The folder a browser loads the Extension from. Its path is stored in every browser that
    /// loads it, so it is not free to change: a new one is a new Load unpacked for everyone.
    let installed: URL

    /// The real ones: the Extension in the app's bundle, and the folder in Application Support.
    static func real() -> BrowserExtension {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return BrowserExtension(
            bundled: Bundle.main.url(forResource: "Extension", withExtension: nil),
            installed: support.appendingPathComponent("Pipsqueak/Extension", isDirectory: true))
    }

    /// What keeps the Extension from being put in place.
    enum Failure: Error, Equatable {
        /// This copy of Pipsqueak carries no Extension.
        case notBundled
    }

    /// Whether the Extension is installed: whether its folder is there. Whether a browser loads it
    /// is the browser's to know. A copy no browser loads is kept up to date all the same, which
    /// costs nothing.
    var isInstalled: Bool {
        FileManager.default.fileExists(atPath: installed.path)
    }

    /// Install Browser Extension…: puts the Extension this copy carries in its folder, in place of
    /// whatever is there, of any version. Throws where it carries none, or where the folder could
    /// not be written, and the folder is then as it was.
    @MainActor func install() throws {
        guard let bundled else { throw Failure.notBundled }
        try put(bundled)
    }

    /// As Pipsqueak opens: where the Extension is installed and this copy carries a newer one, as it
    /// does once an update is in place, the newer one takes its place. Never an older one, so that a
    /// build of your own, which carries the version in the repository, does not undo a release's.
    /// A copy whose version cannot be read is replaced: it is no whole Extension. Says whether it
    /// replaced the copy, and throws where that failed, which leaves the copy as it was.
    @discardableResult
    @MainActor func updateIfInstalled() throws -> Bool {
        guard isInstalled, let bundled, let carried = Self.version(of: bundled) else { return false }
        if let current = Self.version(of: installed), current >= carried { return false }
        try put(bundled)
        return true
    }

    /// The version an Extension's manifest gives, as a release writes one. None where there is no
    /// manifest, or none that says so.
    static func version(of folder: URL) -> Version? {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent("manifest.json")),
              let manifest = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let version = manifest["version"] as? String
        else { return nil }
        return Version(version)
    }

    /// Copies `extension` beside the installed folder, then puts the copy in the folder's place.
    private func put(_ extension: URL) throws {
        let manager = FileManager.default
        let parent = installed.deletingLastPathComponent()
        try manager.createDirectory(at: parent, withIntermediateDirectories: true)
        // On the folder's own volume, so that putting the copy in place is a rename, with nothing
        // to copy in the middle of it.
        let staging = try manager.url(
            for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: parent, create: true)
        defer { try? manager.removeItem(at: staging) }
        let copy = staging.appendingPathComponent(installed.lastPathComponent, isDirectory: true)
        try manager.copyItem(at: `extension`, to: copy)
        if isInstalled {
            // As the updater replaces the bundle: of the old folder's metadata nothing is kept.
            _ = try manager.replaceItemAt(installed, withItemAt: copy, options: .usingNewMetadataOnly)
        } else {
            try manager.moveItem(at: copy, to: installed)
        }
    }
}
