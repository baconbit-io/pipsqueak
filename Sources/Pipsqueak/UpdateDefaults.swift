import Foundation

/// What the updater keeps in defaults: the app's own, or a test's.
extension UserDefaults {
    // Fixed once a version ships with it: under another name, everyone who had switched the check
    // off would find it on again. So it says OnLaunch for good, of what is everywhere else the
    // check on start.
    private static let checkOnStartKey = "CheckForUpdatesOnLaunch"

    /// Whether Pipsqueak checks for a new release when it opens, as the checkbox in Settings says.
    /// On until it is switched off: a copy that has stored nothing checks.
    var checksForUpdatesOnStart: Bool {
        get { object(forKey: Self.checkOnStartKey) == nil || bool(forKey: Self.checkOnStartKey) }
        set { set(newValue, forKey: Self.checkOnStartKey) }
    }

    // Fixed once a version ships with it: under another name, a copy that had checked within the
    // day would check again.
    private static let lastUpdateCheckKey = "LastUpdateCheck"

    /// When the last check on start that got an answer was made. None until one has: a check
    /// that failed does not count, and neither does one asked for by hand.
    var lastUpdateCheck: Date? {
        get { object(forKey: Self.lastUpdateCheckKey) as? Date }
        set { set(newValue, forKey: Self.lastUpdateCheckKey) }
    }
}

// What a debug build reads there besides. A release build has none of it, not even the key's
// name: nothing kept in the defaults of an installed copy can send it to another feed.
#if DEBUG
extension UserDefaults {
    /// The address of a feed of one's own, which a debug build asks in place of GitHub's, so that
    /// an update can be watched before a release is made. Whoever builds Pipsqueak puts it there
    /// by hand, with `defaults write`: Pipsqueak never does. None while nothing that reads as an
    /// address is there.
    var debugBuildUpdateFeed: URL? {
        (object(forKey: "DebugBuildUpdateFeed") as? String).flatMap { URL(string: $0) }
    }
}
#endif
