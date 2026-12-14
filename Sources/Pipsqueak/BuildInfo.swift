import Foundation

/// Which Pipsqueak this is: the version its release gave it, the commit it was built from, and
/// whether it is a release build, as scripts/bundle.sh wrote them into the bundle's Info.plist.
struct BuildInfo: Equatable {
    let version: String
    /// The commit's short hash, followed by `-dirty` where the build had changes the commit lacks.
    /// None for a build made outside a git checkout, as from an archive of the source.
    let commit: String?
    /// True for a build bundled with a version given, as the release pipeline bundles it. False for
    /// a build of your own, which is bundled without one and has no marker in its Info.plist.
    let isRelease: Bool

    static let current = BuildInfo(info: Bundle.main.infoDictionary ?? [:])

    init(version: String, commit: String?, isRelease: Bool = false) {
        self.version = version
        self.commit = commit
        self.isRelease = isRelease
    }

    init(info: [String: Any]) {
        // Only a copy run outside its bundle, as by `swift run`, has no version.
        version = info["CFBundleShortVersionString"] as? String ?? "unknown"
        commit = (info["PipsqueakCommit"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        isRelease = info["PipsqueakRelease"] as? Bool ?? false
    }

    /// As About shows it: `Version 0.2.0 (f562f4d)`.
    var summary: String {
        commit.map { "Version \(version) (\($0))" } ?? "Version \(version)"
    }
}
