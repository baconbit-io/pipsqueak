import AppKit
import Testing
@testable import Pipsqueak

@MainActor
struct PlayerWindowControllerTests {
    @Test func eachModeComesBackToTheFrameItWasLeftIn() throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }

        let controller = PlayerWindowController(service: .madeUp)
        let window = try #require(controller.window)
        let screen = try #require(window.screen ?? NSScreen.main).visibleFrame
        #expect(controller.mode == .browser)
        #expect(window.frame == PlayerMode.browser.defaultFrame(in: screen))

        let browserFrame = NSRect(x: screen.minX + 40, y: screen.minY + 60, width: 700, height: 500)
        window.setFrame(browserFrame, display: false)
        controller.toggleMiniPlayer(nil)
        #expect(controller.mode == .mini)
        #expect(window.frame == PlayerMode.mini.defaultFrame(in: screen))

        let miniFrame = NSRect(x: screen.minX + 10, y: screen.minY + 30, width: 320, height: 180)
        window.setFrame(miniFrame, display: false)
        controller.toggleMiniPlayer(nil)
        #expect(window.frame == browserFrame)

        controller.toggleMiniPlayer(nil)
        #expect(window.frame == miniFrame)
    }

    @Test func anArrivingVideoTakesBrowserModeToTheMiniPlayerAndBrowserModeKeepsItsFrame() throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }

        let controller = PlayerWindowController(service: .madeUp)
        let window = try #require(controller.window)
        let screen = try #require(window.screen ?? NSScreen.main).visibleFrame
        let miniFrame = NSRect(x: screen.minX + 10, y: screen.minY + 30, width: 320, height: 180)
        controller.toggleMiniPlayer(nil)
        window.setFrame(miniFrame, display: false)
        controller.toggleMiniPlayer(nil)
        let browserFrame = NSRect(x: screen.minX + 40, y: screen.minY + 60, width: 700, height: 500)
        window.setFrame(browserFrame, display: false)

        controller.show(arrivingVideo: .blankPage)
        #expect(controller.mode == .mini)
        #expect(window.frame == miniFrame)

        controller.toggleMiniPlayer(nil)
        #expect(window.frame == browserFrame)
    }

    @Test func anArrivingVideoLeavesTheMiniPlayerWhereItIs() throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }

        let controller = PlayerWindowController(service: .madeUp)
        let window = try #require(controller.window)
        let screen = try #require(window.screen ?? NSScreen.main).visibleFrame
        controller.toggleMiniPlayer(nil)
        let miniFrame = NSRect(x: screen.minX + 10, y: screen.minY + 30, width: 320, height: 180)
        window.setFrame(miniFrame, display: false)

        controller.show(arrivingVideo: .blankPage)
        #expect(controller.mode == .mini)
        #expect(window.frame == miniFrame)
    }

    /// A Pipsqueak link that starts Pipsqueak can come before the Player is there to show it.
    @Test func aPlayerStartedOnAnArrivingVideoStartsInTheMiniPlayer() throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }

        let controller = PlayerWindowController(service: .madeUp, arrivingVideo: .blankPage)
        let window = try #require(controller.window)
        let screen = try #require(window.screen ?? NSScreen.main).visibleFrame
        #expect(controller.mode == .mini)
        #expect(window.frame == PlayerMode.mini.defaultFrame(in: screen))

        controller.toggleMiniPlayer(nil)
        #expect(window.frame == PlayerMode.browser.defaultFrame(in: screen))
    }

    @Test func aPlayerOpensOnTheHomePageOfItsServiceUnlessAVideoArrivedFirst() throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }
        var service = Service.madeUp
        service.home = try #require(URL(string: "about:blank#home"))
        let video = try #require(URL(string: "about:blank#video"))

        #expect(PlayerWindowController(service: service).webView.url == service.home)
        #expect(PlayerWindowController(service: service, arrivingVideo: video).webView.url == video)
    }

    @Test func modeButtonSaysWhatPressingItDoes() {
        let bar = ControlBar()
        bar.showToggle(for: .browser)
        #expect(bar.modeButton.toolTip == "Mini Player")
        bar.showToggle(for: .mini)
        #expect(bar.modeButton.toolTip == "Back to Browsing")
    }
}

extension URL {
    static let blankPage = URL(string: "about:blank")!
}

extension PlayerWindowController {
    /// A Player with one Service, for the tests that need no other.
    convenience init(service: Service, arrivingVideo: URL? = nil) {
        self.init(services: [service], arrivingVideo: arrivingVideo)
    }
}

/// Window frames are saved in the test runner's own defaults; start and leave without any.
@MainActor
func forgetSavedFrames() {
    for mode in PlayerMode.allCases {
        NSWindow.removeFrame(usingName: mode.frameAutosaveName)
    }
}
