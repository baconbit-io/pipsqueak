import AppKit
import Testing
@testable import Pipsqueak

@MainActor
struct SettingsTests {
    /// A copy that has just been installed has stored nothing, and it checks.
    @Test func checkForUpdatesIsOnUntilItIsSwitchedOff() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let settings = SettingsView(defaults: defaults)
            #expect(settings.checkForUpdatesOnStart.title == "Check for updates when Pipsqueak opens")
            #expect(settings.checkForUpdatesOnStart.state == .on)
        }
    }

    @Test(arguments: [true, false])
    func checkboxShowsWhatTheDefaultsHold(stored: Bool) async throws {
        try await withDefaultsOfItsOwn { defaults in
            defaults.set(stored, forKey: "CheckForUpdatesOnLaunch")
            let settings = SettingsView(defaults: defaults)
            #expect(settings.checkForUpdatesOnStart.state == (stored ? .on : .off))
        }
    }

    @Test func clickingTheCheckboxStoresWhatItThenShows() async throws {
        try await withDefaultsOfItsOwn { defaults in
            let settings = SettingsView(defaults: defaults)

            settings.checkForUpdatesOnStart.performClick(nil)
            #expect(settings.checkForUpdatesOnStart.state == .off)
            #expect(defaults.object(forKey: "CheckForUpdatesOnLaunch") as? Bool == false)

            settings.checkForUpdatesOnStart.performClick(nil)
            #expect(settings.checkForUpdatesOnStart.state == .on)
            #expect(defaults.object(forKey: "CheckForUpdatesOnLaunch") as? Bool == true)
        }
    }
}

/// Hands `body` defaults that are this one test's, which no app and no other test reads, and
/// removes them once it is done. They are there until `body` has run to its end, on the actor the
/// test runs on, whatever it waits on meanwhile, as on the updater's check.
///
/// They are kept in a temporary folder of their own, which a suite named by a path makes possible:
/// it is kept in a file at that path. A suite that goes by a plain name is kept in
/// ~/Library/Preferences, and removing what it holds leaves an empty file there, one more for every
/// test on every run.
func withDefaultsOfItsOwn<Result>(
    isolation: isolated (any Actor)? = #isolation,
    _ body: (UserDefaults) async throws -> Result
) async throws -> Result {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("PipsqueakTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    let defaults = try #require(UserDefaults(suiteName: folder.appendingPathComponent("defaults").path))
    return try await body(defaults)
}
