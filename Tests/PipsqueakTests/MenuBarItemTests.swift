import AppKit
import Testing
@testable import Pipsqueak

@MainActor
struct MenuBarItemTests {
    /// The icon as it is in the repository, which scripts/bundle.sh copies into the app.
    @Test func iconIsATemplateThatFitsTheMenuBar() throws {
        let support = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Support")
        let bundle = try #require(Bundle(url: support))
        let icon = try #require(MenuBarItem.icon(in: bundle))

        #expect(icon.isTemplate)
        // The menu bar gives an icon 22 points of height at most, and the system's own icons there
        // are about 18 points wide: a wider one looks too large beside them.
        #expect(icon.size.height > 0 && icon.size.height <= 18)
        #expect(icon.size.width > 0 && icon.size.width <= 18)
    }
}
