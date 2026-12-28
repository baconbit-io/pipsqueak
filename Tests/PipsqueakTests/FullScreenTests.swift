import AppKit
import Testing
import WebKit
@testable import Pipsqueak

/// Full screen within the window, on a page of the tests' own that needs no network.
/// `LiveYouTubeTests` checks it with YouTube's player.
@MainActor
struct FullScreenTests {
    @Test func elementInFullScreenHasTheWholeWindow() async throws {
        try await withStagePage { controller, page in
            try await page.run("stage.requestFullscreen()")
            try await eventually("the stage fills the window") {
                try await page.holds(.stageFillsViewport) && controller.pageHasWholeWindow
            }
            #expect(try await page.holds(.stageIsInFullScreen))

            try await page.run("document.exitFullscreen()")
            try await eventually("the stage is back in the page, below the bar") {
                try await page.holds(.stageIsItsOwnSize) && controller.pageIsBelowBar
            }
            #expect(try await page.holds(.nothingIsInFullScreen))
            #expect(try await page.holds(.pageHeardItEnterAndLeave))
        }
    }

    /// Esc leaves full screen, and as in a browser the page does not get to see the key, whether the
    /// page itself has the keyboard or a frame in it.
    @Test(arguments: ["window.focus()", "framed.contentWindow.focus()"])
    func escapeLeavesFullScreenWithoutThePageSeeingTheKey(givingTheKeyboard: String) async throws {
        try await withStagePage { controller, page in
            try await page.run("""
                var framed = document.body.appendChild(document.createElement('iframe'));
                framed.contentWindow.addEventListener('keydown', event => keys.push(event.key));
                \(givingTheKeyboard)
                """)
            try await page.run("stage.requestFullscreen()")
            try await eventually("the page is in full screen") { controller.pageIsFullScreen }

            try controller.pressEscape()
            try await eventually("the page has left full screen", within: .seconds(5)) { !controller.pageIsFullScreen }
            #expect(try await page.holds(.nothingIsInFullScreen))
            #expect(try await page.holds(.pageSawNoKey))
        }
    }

    /// Out of full screen Esc is the page's, like any other key.
    @Test func escapeOutOfFullScreenGoesToThePage() async throws {
        try await withStagePage { controller, page in
            try controller.pressEscape()
            try await eventually("the page gets the key", within: .seconds(5)) { try await page.holds(.pageSawEscape) }
        }
    }

    @Test func inFullScreenThePageSeesAScreenTheSizeOfTheWindow() async throws {
        try await withStagePage { controller, page in
            // With no display attached the screen has no size to tell from the window's.
            try #require(try await !page.holds(.screenIsSizeOfViewport))
            try #require(try await !page.holds(.screenForWindowsIsSizeOfViewport))

            try await page.run("stage.requestFullscreen()")
            try await eventually("the page has the whole window") {
                try await page.holds(.stageFillsViewport) && controller.pageHasWholeWindow
            }
            #expect(try await page.holds(.screenIsSizeOfViewport))
            #expect(try await page.holds(.screenForWindowsIsSizeOfViewport))

            try await page.run("document.exitFullscreen()")
            try await eventually("the page has left full screen") { !controller.pageIsFullScreen }
            #expect(try await !page.holds(.screenIsSizeOfViewport))
            #expect(try await !page.holds(.screenForWindowsIsSizeOfViewport))
        }
    }

    @Test func newDocumentStartsOutOfFullScreen() async throws {
        try await withStagePage { controller, page in
            try await page.run("stage.requestFullscreen()")
            try await eventually("the page has the whole window") { controller.pageHasWholeWindow }

            page.loadHTMLString(stagePage, baseURL: nil)
            try await eventually("the new page is below the bar") {
                try await page.holds(.nothingIsInFullScreen) && controller.pageIsBelowBar
            }
            #expect(!controller.pageIsFullScreen)
        }
    }

    /// As in a browser, a page that is left leaves full screen. WebKit may keep the page as it is then,
    /// for Back to return to, whichever site it was left for.
    @Test(arguments: ["videos.localhost", "shows.localhost"])
    func backReturnsToAPageOutOfFullScreenThatEscapeStillTakesOutOfIt(leftFor host: String) async throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }
        let sites = try await LocalSites()
        defer { sites.close() }
        let controller = PlayerWindowController(services: [.videos, .shows])
        defer { controller.close() }
        let page = controller.webView
        try await sites.show("videos.localhost", "/watch/1", in: page)
        let enter = "document.getElementById('videos').requestFullscreen()"
        try await page.run(enter)
        try await eventually("the page is in full screen") { controller.pageIsFullScreen }

        try await sites.show(host, "/", in: page)
        page.goBack()
        let left = try sites.address("videos.localhost", "/watch/1")
        try await eventually("the page is back") { try await page.shows(left) }
        #expect(try await page.holds(.nothingIsInFullScreen))
        #expect(!controller.pageIsFullScreen)

        try await page.run(enter)
        try await eventually("the page is in full screen again", within: .seconds(5)) { controller.pageIsFullScreen }
        try controller.pressEscape()
        try await eventually("the page has left full screen", within: .seconds(5)) { !controller.pageIsFullScreen }
        #expect(try await page.holds(.nothingIsInFullScreen))
    }

    /// As in a browser, taking the element in full screen out of the document leaves full screen,
    /// and so does moving it into another document.
    @Test(arguments: ["stage.remove()", "document.implementation.createHTMLDocument().body.append(stage)"])
    func removingTheElementInFullScreenLeavesFullScreen(removal: String) async throws {
        try await withStagePage { controller, page in
            try await page.run("stage.requestFullscreen()")
            try await eventually("the page has the whole window") { controller.pageHasWholeWindow }

            try await page.run(removal)
            try await eventually("the page is below the bar") { controller.pageIsBelowBar }
            #expect(try await page.holds(.nothingIsInFullScreen))
            #expect(try await page.holds(.pageHeardItEnterAndLeave))
        }
    }

    /// As in a browser, an element that is not in the page's document is refused full screen: the
    /// page is told, and nothing changes.
    @Test(arguments: ["document.createElement('div')", "document.implementation.createHTMLDocument().body"])
    func elementOutsideTheDocumentIsRefusedFullScreen(outsider: String) async throws {
        try await withStagePage { controller, page in
            try await page.run("""
                var told = [];
                document.onfullscreenerror = event => told.push(event.type);
                \(outsider).requestFullscreen().catch(error => told.push(error.name))
                """)
            try await eventually("the page is told of the refusal") { try await page.holds(.pageWasToldOfRefusal) }
            #expect(try await page.holds(.nothingIsInFullScreen))
            #expect(try await page.holds(.pageHeardNoChange))
            #expect(controller.pageIsBelowBar)
        }
    }

    /// A call that leaves the element behind fails, as a browser's does, and breaks nothing: full
    /// screen still works after it, and Esc still leaves it.
    @Test func requestOnNoElementFailsAndBreaksNothing() async throws {
        try await withStagePage { controller, page in
            try await page.run("""
                var failure = null;
                var request = stage.requestFullscreen;
                request().catch(error => failure = error.name)
                """)
            try await eventually("the call fails") { try await page.holds(.callFailedWithTypeError) }
            #expect(try await page.holds(.nothingIsInFullScreen))
            #expect(controller.pageIsBelowBar)

            try await page.run("stage.requestFullscreen()")
            try await eventually("the stage fills the window") {
                try await page.holds(.stageFillsViewport) && controller.pageHasWholeWindow
            }
            try controller.pressEscape()
            try await eventually("the page is below the bar") { controller.pageIsBelowBar }
        }
    }

    /// As in a browser, a frame in full screen gives its page the whole window, with no border or
    /// padding of its own around it.
    @Test func frameInFullScreenGivesItsPageTheWholeWindow() async throws {
        try await withStagePage { controller, page in
            try await page.run("""
                var framed = document.createElement('iframe');
                framed.style.padding = '5px';
                document.body.append(framed)
                """)
            try #require(try await !page.holds(.framedPageHasTheViewport))

            try await page.run("framed.requestFullscreen()")
            try await eventually("the page is in full screen") { controller.pageIsFullScreen }
            try await eventually("the frame's page has the whole window", within: .seconds(5)) {
                try await page.holds(.framedPageHasTheViewport)
            }
        }
    }

    @Test func pageDoesNotScrollBehindTheElementInFullScreen() async throws {
        try await withStagePage { controller, page in
            try #require(try await page.holds(.pageScrolls))

            try await page.run("stage.requestFullscreen()")
            try await eventually("the page is in full screen") { controller.pageIsFullScreen }
            #expect(try await !page.holds(.pageScrolls))

            try await page.run("document.exitFullscreen()")
            try await eventually("the page has left full screen") { !controller.pageIsFullScreen }
            #expect(try await page.holds(.pageScrolls))
        }
    }

    /// As in a browser, what shows through an element in full screen is black, not the page behind
    /// it, and an element with a colour of its own keeps it.
    @Test func elementInFullScreenHasBlackBehindItAndNotThePage() async throws {
        try await withStagePage { _, page in
            try #require(try await page.colourAtCentre().isNear(pageBlue))

            try await page.run("stage.requestFullscreen()")
            try await eventually("black shows through the stage") { try await page.colourAtCentre().isNear(black) }

            try await page.run("painted.requestFullscreen()")
            try await eventually("the painted element shows its own green") {
                try await page.colourAtCentre().isNear(paintedGreen)
            }

            try await page.run("document.exitFullscreen()")
            try await eventually("the page shows again") { try await page.colourAtCentre().isNear(pageBlue) }
        }
    }

    /// The `onfullscreenchange` property is a listener of its own: clearing it takes away none that
    /// the page added, not even the same function.
    @Test func clearingTheListenerPropertyLeavesThePagesOtherListeners() async throws {
        try await withStagePage { controller, page in
            try await page.run("""
                var heard = 0;
                var listener = () => heard++;
                stage.addEventListener('fullscreenchange', listener);
                stage.onfullscreenchange = listener;
                stage.onfullscreenchange = null
                """)

            try await page.run("stage.requestFullscreen()")
            try await eventually("the page is in full screen") { controller.pageIsFullScreen }
            #expect(try await page.holds(.listenerHeardOnce))
        }
    }

    /// The mini player and full screen each give the page the whole window, and neither takes it from the other.
    @Test func pageKeepsTheWholeWindowUntilBothMiniPlayerAndFullScreenAreLeft() async throws {
        try await withStagePage { controller, page in
            try await page.run("stage.requestFullscreen()")
            try await eventually("the page has the whole window") { controller.pageHasWholeWindow }

            controller.toggleMiniPlayer(nil)
            try await page.run("document.exitFullscreen()")
            try await eventually("the page has left full screen") { !controller.pageIsFullScreen }
            #expect(controller.pageHasWholeWindow)

            try await page.run("stage.requestFullscreen()")
            try await eventually("the page is in full screen again") { controller.pageIsFullScreen }
            controller.toggleMiniPlayer(nil)
            #expect(controller.pageHasWholeWindow)

            try await page.run("document.exitFullscreen()")
            try await eventually("the page is below the bar") { controller.pageIsBelowBar }
        }
    }

    /// In the mini player the bar floats already. Full screen moves nothing, so the bar has no reason to show.
    @Test func fullScreenInTheMiniPlayerLeavesTheBarFaded() async throws {
        try await withStagePage { controller, page in
            let bar = try controller.controlBar
            controller.toggleMiniPlayer(nil)
            controller.mouseExited(with: try pointerLeaving(controller))
            try #require(bar.alphaValue == 0)

            try await page.run("stage.requestFullscreen()")
            try await eventually("the page is in full screen") { controller.pageIsFullScreen }
            #expect(bar.alphaValue == 0)

            try await page.run("document.exitFullscreen()")
            try await eventually("the page has left full screen") { !controller.pageIsFullScreen }
            #expect(bar.alphaValue == 0)
        }
    }

    /// The bar names the Service on show only where it is docked above the page, so that over a video no
    /// more shows than its other buttons and its title.
    @Test func theServicesNameIsOnTheBarOnlyWhileTheBarIsDocked() async throws {
        try await withStagePage { controller, page in
            let service = try controller.controlBar.serviceButton
            #expect(!service.isHidden)

            try await page.run("stage.requestFullscreen()")
            try await eventually("the page is in full screen in Browser mode") { controller.pageIsFullScreen }
            #expect(service.isHidden)
            try await page.run("document.exitFullscreen()")
            try await eventually("the page has left full screen") { !controller.pageIsFullScreen }
            #expect(!service.isHidden)

            controller.toggleMiniPlayer(nil)
            #expect(service.isHidden)
            try await page.run("stage.requestFullscreen()")
            try await eventually("the page is in full screen in the mini player") { controller.pageIsFullScreen }
            #expect(service.isHidden)

            // Each of the two keeps the bar over the video by itself.
            controller.toggleMiniPlayer(nil)
            #expect(service.isHidden)
            controller.toggleMiniPlayer(nil)
            try await page.run("document.exitFullscreen()")
            try await eventually("the page has left full screen in the mini player") { !controller.pageIsFullScreen }
            #expect(service.isHidden)

            controller.toggleMiniPlayer(nil)
            #expect(!service.isHidden)
        }
    }

    /// The page's side is whole on its own: in a web view that no window listens to, a page still
    /// enters full screen and hears that it did.
    @Test func pageEntersFullScreenWithNoWindowListening() async throws {
        let page = PlayerWebView()
        page.loadHTMLString(stagePage, baseURL: nil)
        try await eventually("the page has loaded") { try await page.holds(.hasLoaded) }

        try await page.run("stage.requestFullscreen()")
        try await eventually("the page hears that it entered full screen") { try await page.holds(.pageHeardItEnter) }
        #expect(try await page.holds(.stageIsInFullScreen))
    }

    private func pointerLeaving(_ controller: PlayerWindowController) throws -> NSEvent {
        let window = try #require(controller.window)
        return try #require(NSEvent.enterExitEvent(
            with: .mouseExited, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, trackingNumber: 0, userData: nil
        ))
    }

    /// Opens the player on a page with an element to put in full screen, runs `body`, and cleans up.
    private func withStagePage(
        _ body: @MainActor (PlayerWindowController, WKWebView) async throws -> Void
    ) async throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }
        let controller = PlayerWindowController(service: .madeUp)
        defer { controller.close() }
        let page = controller.webView
        page.loadHTMLString(stagePage, baseURL: nil)
        try await eventually("the page has loaded") { try await page.holds(.hasLoaded) }
        // The tests go by a window that has been laid out and displayed once: the page is below
        // the bar, and the bar has the layer without which fading it is animated, and not done at
        // once. A window that is never shown gets there when the main run loop comes to rest,
        // which it does not while other tests keep the main actor busy. So it is done here.
        controller.window?.displayIfNeeded()
        try await body(controller, page)
    }
}

/// A small element, the stage, on a blue page that notes each change of full screen and each key it
/// gets. The stage has no colour of its own. A second element, the painted one, is green.
private let stagePage = """
    <!doctype html>
    <style>p { background-color: rgb(0, 128, 0); }</style>
    <body style="margin: 40px; background: rgb(0, 0, 200)">
    <div id="stage" style="width: 100px; height: 50px"></div>
    <p id="painted"></p>
    <script>
      var stage = document.getElementById('stage');
      var painted = document.getElementById('painted');
      var changes = [];
      var keys = [];
      document.onfullscreenchange = () => changes.push(document.fullscreenElement?.id ?? 'none');
      addEventListener('keydown', event => keys.push(event.key));
    </script>
    """

/// Facts about the stage page, each a JavaScript expression that is true or false.
private enum StageFact: String {
    case hasLoaded = """
        typeof stage === 'object'
        """
    case stageIsInFullScreen = """
        document.fullscreenElement === stage
        """
    case nothingIsInFullScreen = """
        document.fullscreenElement === null
        """
    case stageFillsViewport = """
        (() => {
          const box = stage.getBoundingClientRect();
          return box.left === 0 && box.top === 0 && box.width === innerWidth && box.height === innerHeight;
        })()
        """
    case stageIsItsOwnSize = """
        (() => {
          const box = stage.getBoundingClientRect();
          return box.left === 40 && box.top === 40 && box.width === 100 && box.height === 50;
        })()
        """
    case pageHeardItEnter = """
        changes.join() === 'stage'
        """
    case pageHeardItEnterAndLeave = """
        changes.join() === 'stage,none'
        """
    case pageHeardNoChange = """
        changes.length === 0
        """
    case pageWasToldOfRefusal = """
        told.join() === 'fullscreenerror,TypeError'
        """
    case callFailedWithTypeError = """
        failure === 'TypeError'
        """
    case framedPageHasTheViewport = """
        framed.contentWindow.innerWidth === innerWidth && framed.contentWindow.innerHeight === innerHeight
        """
    case pageSawNoKey = """
        keys.length === 0
        """
    case pageSawEscape = """
        keys.join() === 'Escape'
        """
    case pageScrolls = """
        getComputedStyle(document.documentElement).overflowY !== 'hidden'
        """
    case listenerHeardOnce = """
        heard === 1
        """
    case screenIsSizeOfViewport = """
        screen.width === innerWidth && screen.height === innerHeight
        """
    case screenForWindowsIsSizeOfViewport = """
        screen.availWidth === innerWidth && screen.availHeight === innerHeight
        """
}

/// A colour as a stylesheet writes it: red, green and blue, each out of 255.
private struct Colour {
    var red, green, blue: Int

    /// Whether this is `other`, give or take what drawing it and reading it back costs.
    func isNear(_ other: Colour) -> Bool {
        abs(red - other.red) <= 3 && abs(green - other.green) <= 3 && abs(blue - other.blue) <= 3
    }
}

private let black = Colour(red: 0, green: 0, blue: 0)
private let pageBlue = Colour(red: 0, green: 0, blue: 200)
private let paintedGreen = Colour(red: 0, green: 128, blue: 0)

private extension WKWebView {
    /// The colour that the page shows at the middle of the view, as the snapshot holds it: converting
    /// between colour spaces would move it away from what the stylesheet says.
    func colourAtCentre() async throws -> Colour {
        let image = try await takeSnapshot(configuration: nil)
        let bitmap = try #require(image.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:)))
        let colour = try #require(bitmap.colorAt(x: bitmap.pixelsWide / 2, y: bitmap.pixelsHigh / 2))
        let parts = [colour.redComponent, colour.greenComponent, colour.blueComponent].map { Int(($0 * 255).rounded()) }
        return Colour(red: parts[0], green: parts[1], blue: parts[2])
    }

    func holds(_ fact: StageFact) async throws -> Bool {
        let answer = try await evaluateJavaScript(fact.rawValue)
        return try #require(answer as? Bool)
    }

    /// Runs a statement in the page, without waiting for what it sets off.
    func run(_ statement: String) async throws {
        _ = try await evaluateJavaScript("\(statement); true")
    }
}

extension PlayerWindowController {
    /// Presses Esc with the keyboard in the page.
    func pressEscape() throws {
        try type("\u{1B}", keyCode: 53)
    }

    /// Presses a key on its own with the keyboard in the page, from where the window passes a key
    /// press on. `characters` is what the key types.
    func type(_ characters: String, keyCode: UInt16) throws {
        let window = try #require(window)
        // A window gives the page the keyboard when it shows, which in a test it never does.
        try #require(window.makeFirstResponder(webView))
        window.sendEvent(try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: false, keyCode: keyCode
        )))
    }
}

private extension PlayerWindowController {
    /// The page is laid out over the whole window, with the bar floating over it.
    var pageHasWholeWindow: Bool {
        webView.frame.size == window?.frame.size
    }

    /// The page is laid out in what the bar, docked at the top of the window, leaves of it.
    var pageIsBelowBar: Bool {
        guard let window else { return false }
        return webView.frame.size == NSSize(width: window.frame.width, height: window.frame.height - ControlBar.height)
    }
}
