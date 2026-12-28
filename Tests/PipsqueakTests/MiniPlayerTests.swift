import AppKit
import Testing
import WebKit
@testable import Pipsqueak

/// The Mini player on pages of a Service the tests made up, which need no network: each is loaded
/// from a string, under an address that leads nowhere. `LiveYouTubeTests` checks YouTube's.
@MainActor
struct MiniPlayerTests {
    @Test func theVideoFillsTheWindowInTheMiniPlayerAndIsBackInThePageInBrowserMode() async throws {
        try await withPlayer(of: .madeUp) { controller, page in
            try await page.show("https://video.invalid/watch/1")
            #expect(try await page.holds(.playerIsItsOwnSize))

            controller.toggleMiniPlayer(nil)
            try await eventually("the player fills the window") { try await page.holds(.playerFillsViewport) }
            #expect(try await page.holds(.restOfThePageIsHidden))

            controller.toggleMiniPlayer(nil)
            try await eventually("the player is back in the page") { try await page.holds(.playerIsItsOwnSize) }
            #expect(try await !page.holds(.restOfThePageIsHidden))
        }
    }

    @Test func aPageThatLoadsInTheMiniPlayerIsFilledToo() async throws {
        try await withPlayer(of: .madeUp) { controller, page in
            controller.toggleMiniPlayer(nil)
            for address in ["https://video.invalid/watch/1", "https://www.video.invalid/watch/2"] {
                try await page.show(address)
                try await eventually("the player fills the window") { try await page.holds(.playerFillsViewport) }
            }
        }
    }

    /// A page may forbid the styles that anything adds to it. The Service's CSS has to be there before
    /// the page has its say, as the page starts and not once it has arrived.
    @Test func aPageThatForbidsAddedStylesIsFilledToo() async throws {
        try await withPlayer(of: .madeUp) { controller, page in
            try await page.show("https://video.invalid/watch/1", head: """
                <meta http-equiv="Content-Security-Policy" content="style-src 'self'">
                """)
            controller.toggleMiniPlayer(nil)
            try await eventually("the player fills the window", within: .seconds(5)) {
                try await page.holds(.playerFillsViewport)
            }
        }
    }

    /// The page is the same each time, so that only its address can tell the CSS to stay away.
    @Test(arguments: ["https://shop.invalid/ap/signin", "https://other.invalid/watch/1"])
    func aPageThatIsNotTheServicesOwnShowsAsItIs(address: String) async throws {
        try await withPlayer(of: .madeUp) { controller, page in
            controller.toggleMiniPlayer(nil)
            try await page.show("https://video.invalid/watch/1")
            try await eventually("the player fills the window") { try await page.holds(.playerFillsViewport) }

            try await page.show(address)
            #expect(try await page.holds(.playerIsItsOwnSize))
            controller.toggleMiniPlayer(nil)
            controller.toggleMiniPlayer(nil)
            #expect(try await page.holds(.playerIsItsOwnSize))
            #expect(try await !page.holds(.restOfThePageIsHidden))
        }
    }

    @Test func aServiceWithNoCSSShowsItsPageAsItIs() async throws {
        var service = Service.madeUp
        service.miniPlayerStylesheet = nil
        try await withPlayer(of: service) { controller, page in
            try await page.show("https://video.invalid/watch/1")
            for mode in [PlayerMode.mini, .browser] {
                controller.toggleMiniPlayer(nil)
                #expect(controller.mode == mode)
                #expect(try await page.holds(.playerIsItsOwnSize))
                #expect(try await !page.holds(.restOfThePageIsHidden))
            }
        }
    }

    private func withPlayer(
        of service: Service, _ body: @MainActor (PlayerWindowController, WKWebView) async throws -> Void
    ) async throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }
        let controller = PlayerWindowController(service: service)
        defer { controller.close() }
        try await body(controller, controller.webView)
    }
}

/// Facts about the page, each a JavaScript expression that is true or false.
private enum PageFact: String {
    case playerFillsViewport = """
        (() => {
          const box = player.getBoundingClientRect();
          return box.left === 0 && box.top === 0 && box.width === innerWidth && box.height === innerHeight;
        })()
        """
    case playerIsItsOwnSize = """
        (() => {
          const box = player.getBoundingClientRect();
          return box.left === 40 && box.top === 40 && box.width === 100 && box.height === 50;
        })()
        """
    case restOfThePageIsHidden = """
        getComputedStyle(document.getElementById('comments')).visibility === 'hidden'
        """
}

private extension WKWebView {
    /// Shows the tests' page under `address`, as though it had come from there.
    func show(_ address: String, head: String = "") async throws {
        loadHTMLString("""
            <!doctype html>
            \(head)
            <body style="margin: 40px">
            <div id="player" class="player:main" style="width: 100px; height: 50px"></div>
            <p id="comments">First!</p>
            """, baseURL: URL(string: address))
        try await eventually("the page at \(address) has loaded") {
            try await evaluateJavaScript("""
                location.href === '\(address)' && document.readyState === 'complete'
                """) as? Bool == true
        }
    }

    func holds(_ fact: PageFact) async throws -> Bool {
        let answer = try await evaluateJavaScript(fact.rawValue)
        return try #require(answer as? Bool)
    }
}
