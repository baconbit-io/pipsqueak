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

    @Test func choosingAServiceTakesTheMiniPlayerToBrowserModeAndEachModeKeepsItsFrame() throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }

        let controller = PlayerWindowController(service: .madeUp)
        let window = try #require(controller.window)
        let screen = try #require(window.screen ?? NSScreen.main).visibleFrame
        let browserFrame = NSRect(x: screen.minX + 40, y: screen.minY + 60, width: 700, height: 500)
        window.setFrame(browserFrame, display: false)
        controller.toggleMiniPlayer(nil)
        let miniFrame = NSRect(x: screen.minX + 10, y: screen.minY + 30, width: 320, height: 180)
        window.setFrame(miniFrame, display: false)

        MenuBarItem.menu(for: controller).choose("Made up")
        #expect(controller.mode == .browser)
        #expect(window.frame == browserFrame)

        // Chosen in Browser mode, it leaves the window where it is.
        MenuBarItem.menu(for: controller).choose("Made up")
        #expect(controller.mode == .browser)
        #expect(window.frame == browserFrame)

        controller.toggleMiniPlayer(nil)
        #expect(window.frame == miniFrame)
    }

    /// The menu is used from other apps too, and what a home page is for starts with typing.
    @Test func choosingAServiceBringsPipsqueakForwardWithTheKeyboardInThePage() throws {
        let controller = PlayerWindowController(service: .madeUp)
        let window = try #require(controller.window)
        var broughtForward: [NSWindow] = []
        controller.bringForward = { broughtForward.append($0) }
        try #require(window.makeFirstResponder(nil))

        MenuBarItem.menu(for: controller).choose("Made up")
        #expect(broughtForward == [window])
        #expect(window.firstResponder === controller.webView)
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
    /// The Player of every test. Its window never comes forward, which would take the keyboard from
    /// whoever is at the Mac, and it keeps nothing unless it is given defaults to keep it in.
    convenience init(services: [Service], keepingIn defaults: UserDefaults? = nil, arrivingVideo: URL? = nil) {
        self.init(services: services, defaults: defaults, arrivingVideo: arrivingVideo)
        bringForward = { _ in }
    }

    /// One with one Service, for the tests that need no other.
    convenience init(service: Service, arrivingVideo: URL? = nil) {
        self.init(services: [service], arrivingVideo: arrivingVideo)
    }
}

extension NSMenu {
    /// Chooses the item with `title`, as a click on it does once the menu is open. An item that is hidden
    /// cannot be clicked: the list on the control bar has one, with the name of the Service on show.
    @MainActor func choose(_ title: String) {
        _ = NSApplication.shared
        update()
        performActionForItem(at: items.firstIndex { $0.title == title && !$0.isHidden } ?? -1)
    }
}

/// Window frames are saved in the test runner's own defaults; start and leave without any.
@MainActor
func forgetSavedFrames() {
    for mode in PlayerMode.allCases {
        NSWindow.removeFrame(usingName: mode.frameAutosaveName)
    }
}
