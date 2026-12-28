import AppKit
import Testing
import WebKit
@testable import Pipsqueak

/// Checks the mini player against the real YouTube, whose markup its stylesheet depends on, and
/// full screen against YouTube's player, which `FullScreenPage` has to satisfy.
/// It needs the network, so it only runs on request:
///
///     PIPSQUEAK_LIVE=1 swift test --filter LiveYouTube
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["PIPSQUEAK_LIVE"] != nil), .serialized)
struct LiveYouTubeTests {
    @Test func miniPlayerShowsNothingButTheVideo() async throws {
        try await withPlayingVideo { controller, page in
            controller.toggleMiniPlayer(nil)
            try await eventually("the player fills the window") { try await page.holds(.playerFillsViewport) }
            try await eventually("the video is laid out to the window") { try await page.holds(.videoFillsViewport) }
            #expect(try await page.holds(.onlyPlayerIsVisible))

            controller.toggleMiniPlayer(nil)
            try await eventually("the player is back in the page") { try await !page.holds(.playerFillsViewport) }
            #expect(try await page.holds(.pageIsVisible))
        }
    }

    @Test func miniPlayerSurvivesLoadingANewDocument() async throws {
        try await withPlayingVideo { controller, page in
            controller.toggleMiniPlayer(nil)
            page.reload()
            try await eventually("the reloaded player fills the window") { try await page.holds(.playerFillsViewport) }
            #expect(try await page.holds(.onlyPlayerIsVisible))
        }
    }

    /// YouTube moves between its pages without loading a new document, so the watch page and its
    /// player stay in the document, hidden, while another page shows.
    @Test func leavingTheWatchPageBringsThePageBackAndReturningFillsTheWindowAgain() async throws {
        try await withPlayingVideo { controller, page in
            controller.toggleMiniPlayer(nil)
            try await eventually("the player fills the window") { try await page.holds(.playerFillsViewport) }

            try await eventually("the watch page links to the channel") { try await page.holds(.hasChannelLink) }
            _ = try await page.evaluateJavaScript("""
                window.pipsqueakSameDocument = true;
                document.querySelector('ytd-watch-flexy a[href^="/@"]').click();
                true
                """)
            try await eventually("YouTube shows the channel page") { try await page.holds(.isOffTheWatchPage) }
            #expect(try await page.holds(.isSameDocument))
            #expect(try await page.holds(.pageIsVisible))

            _ = try await page.evaluateJavaScript("history.back(); true")
            try await eventually("the player fills the window again") { try await page.holds(.playerFillsViewport) }
            try await eventually("the video is laid out to the window") { try await page.holds(.videoFillsViewport) }
            #expect(try await page.holds(.onlyPlayerIsVisible))
        }
    }

    /// YouTube's full-screen button works through the Fullscreen API, which `FullScreenPage` stands in for.
    @Test func fullScreenButtonGivesTheVideoTheWholeWindow() async throws {
        try await withPlayingVideo { controller, page in
            let window = try #require(controller.window)
            let clickFullScreenButton = "document.querySelector('#movie_player .ytp-fullscreen-button').click(); true"

            _ = try await page.evaluateJavaScript(clickFullScreenButton)
            try await eventually("the player fills the window") {
                try await page.holds(.playerFillsViewport) && page.frame.size == window.frame.size
            }
            try await eventually("the video is laid out to the window") { try await page.holds(.videoFillsViewport) }
            #expect(try await page.holds(.playerIsInFullScreen))

            _ = try await page.evaluateJavaScript(clickFullScreenButton)
            try await eventually("the player is back in the page, below the bar") {
                try await !page.holds(.playerFillsViewport) && page.frame.height == window.frame.height - ControlBar.height
            }
            #expect(try await !page.holds(.playerIsInFullScreen))
            #expect(try await page.holds(.pageIsVisible))

            // Esc takes it back out, as the button does.
            _ = try await page.evaluateJavaScript(clickFullScreenButton)
            try await eventually("the player fills the window again") {
                try await page.holds(.playerFillsViewport) && page.frame.size == window.frame.size
            }
            try controller.pressEscape()
            try await eventually("the player is back in the page, below the bar") {
                try await !page.holds(.playerFillsViewport) && page.frame.height == window.frame.height - ControlBar.height
            }
            #expect(try await !page.holds(.playerIsInFullScreen))
        }
    }

    /// What a Move depends on of YouTube: a watch page starts its video at the `t=` in its address,
    /// and plays it without a click.
    @Test func anArrivingVideoPlaysInTheMiniPlayerFromTheSecondItsAddressGives() async throws {
        try await withPlayingVideo { controller, page in
            // Big Buck Bunny, from Blender, which runs for over ten minutes.
            let link = try #require(URL(string:
                "pipsqueak://open?url=https%3A%2F%2Fwww.youtube.com%2Fwatch%3Fv%3Daqz-KE-bpKQ%26t%3D90s"
            ))
            controller.show(arrivingVideo: try #require(PipsqueakLink.video(for: link)))
            #expect(controller.mode == .mini)

            // Time enough for an ad that YouTube may play first.
            try await eventually("the video plays from about 1:30", within: .seconds(60)) {
                try await page.holds(.videoIsPlayingFromAboutOneAndAHalfMinutes)
            }
            try await eventually("the player fills the window") { try await page.holds(.playerFillsViewport) }
            // Back returns to the video it replaced.
            #expect(page.backForwardList.backItem?.url.absoluteString.contains("jNQXAC9IVRw") == true)
        }
    }

    /// Opens the player on a video that is playing (silently), runs `body`, and cleans up.
    private func withPlayingVideo(
        _ body: @MainActor (PlayerWindowController, WKWebView) async throws -> Void
    ) async throws {
        forgetSavedFrames()
        defer { forgetSavedFrames() }
        let controller = PlayerWindowController(service: .youTube.openingOnABlankPage)
        defer { controller.close() }
        let page = controller.webView
        page.configuration.userContentController.addUserScript(.silencingAllMedia)

        // "Me at the zoo", the first video on YouTube.
        page.load(URLRequest(url: URL(string: "https://www.youtube.com/watch?v=jNQXAC9IVRw")!))
        try await eventually("the watch page has its player") { try await page.holds(.playerIsReady) }
        _ = try await page.evaluateJavaScript("document.querySelector('#movie_player').playVideo(); true")
        try await eventually("the video plays") { try await page.holds(.videoIsPlaying) }
        try await body(controller, page)
    }
}

/// Facts about the YouTube page, each a JavaScript expression that is true or false.
private enum PageFact: String {
    case playerIsReady = """
        typeof document.querySelector('ytd-watch-flexy #movie_player')?.playVideo === 'function'
        """
    case videoIsPlaying = """
        document.querySelector('#movie_player video')?.currentTime > 0
        """
    /// Started at 1:30, and not further on: from the start, it would take longer than a test waits.
    case videoIsPlayingFromAboutOneAndAHalfMinutes = """
        (() => {
          const player = document.querySelector('#movie_player');
          const video = player?.querySelector('video');
          return !!video && !player.classList.contains('ad-showing') && !video.paused
            && video.currentTime >= 89 && video.currentTime < 100;
        })()
        """
    case playerFillsViewport = """
        (() => {
          const box = document.querySelector('#movie_player')?.getBoundingClientRect();
          return !!box && box.left === 0 && box.top === 0 && box.width === innerWidth && box.height === innerHeight;
        })()
        """
    case videoFillsViewport = """
        (() => {
          const box = document.querySelector('#movie_player video')?.getBoundingClientRect();
          return !!box && box.left === 0 && box.top === 0 && box.width === innerWidth && box.height === innerHeight;
        })()
        """
    /// What YouTube's player itself takes its state to be.
    case playerIsInFullScreen = """
        document.querySelector('#movie_player').isFullscreen()
        """
    /// Whatever is at the edges and the centre of the window belongs to the player.
    case onlyPlayerIsVisible = """
        [[0.5, 0.05], [0.5, 0.5], [0.5, 0.95], [0.05, 0.5], [0.95, 0.5]].every(([x, y]) =>
          !!document.elementFromPoint(innerWidth * x, innerHeight * y)?.closest('#movie_player'))
        """
    case pageIsVisible = """
        getComputedStyle(document.querySelector('ytd-app')).visibility === 'visible'
          && getComputedStyle(document.body).overflowY !== 'hidden'
        """
    case hasChannelLink = """
        !!document.querySelector('ytd-watch-flexy a[href^="/@"]')
        """
    case isOffTheWatchPage = """
        !location.pathname.startsWith('/watch') && !document.querySelector('ytd-watch-flexy:not([hidden])')
        """
    /// Set by a test before it navigates; a newly loaded document would not have it.
    case isSameDocument = """
        window.pipsqueakSameDocument === true
        """
}

private extension WKWebView {
    func holds(_ fact: PageFact) async throws -> Bool {
        let answer = try await evaluateJavaScript(fact.rawValue)
        return try #require(answer as? Bool)
    }
}

private extension WKUserScript {
    /// Keeps the test run silent: every media element is muted before it can play.
    static var silencingAllMedia: WKUserScript {
        let source = """
            (() => {
              const mute = media => { media.muted = true; };
              const play = HTMLMediaElement.prototype.play;
              HTMLMediaElement.prototype.play = function () { mute(this); return play.apply(this, arguments); };
              for (const type of ['loadstart', 'playing', 'volumechange']) {
                document.addEventListener(type, event => {
                  if (event.target instanceof HTMLMediaElement && !event.target.muted) mute(event.target);
                }, true);
              }
            })();
            """
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: false)
    }
}

struct TimedOut: Error, CustomStringConvertible {
    let description: String
}

/// Waits until `condition` holds; a page builds itself a piece at a time, YouTube's most of all.
@MainActor
func eventually(
    _ outcome: String, within timeout: Duration = .seconds(30), _ condition: () async throws -> Bool
) async throws {
    let deadline = ContinuousClock.now.advanced(by: timeout)
    var lastError: (any Error)?
    while ContinuousClock.now < deadline {
        do {
            if try await condition() { return }
            lastError = nil
        } catch {
            // The page can be between documents; ask again.
            lastError = error
        }
        try await Task.sleep(for: .milliseconds(200))
    }
    throw TimedOut(description: "Gave up waiting until \(outcome)" + (lastError.map { ": \($0)" } ?? ""))
}
