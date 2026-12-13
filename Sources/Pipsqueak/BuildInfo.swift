import Foundation

/// Which Pipsqueak this is: the version its release gave it and the commit it was built from, as
/// scripts/bundle.sh wrote them into the bundle's Info.plist.
struct BuildInfo: Equatable {
    let version: String
    /// The commit's short hash, followed by `-dirty` where the build had changes the commit lacks.
    /// None for a build made outside a git checkout, as from an archive of the source.
    let commit: String?

    static let current = BuildInfo(info: Bundle.main.infoDictionary ?? [:])

    init(version: String, commit: String?) {
        self.version = version
        self.commit = commit
    }

    init(info: [String: Any]) {
        // Only a copy run outside its bundle, as by `swift run`, has no version.
        version = info["CFBundleShortVersionString"] as? String ?? "unknown"
        commit = (info["PipsqueakCommit"] as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// As About shows it: `Version 0.2.0 (f562f4d)`.
    var summary: String {
        commit.map { "Version \(version) (\($0))" } ?? "Version \(version)"
    }
}
