import AppKit
import Combine
import OSLog
import WebKit

/// Runs the player window: arranges the control bar and the page for the current mode, gives each
/// mode its own window frame, gives a page in full screen the whole window until Esc, reveals the bar
/// under the pointer, and works out from each page which Service is on show, to keep links on it.
final class PlayerWindowController: NSWindowController {
    /// How long the bar stays once the pointer rests, while it floats over the video.
    private static let barLinger: TimeInterval = 2.5
    private static let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "Pipsqueak", category: "player")

    /// The Services whose pages the Player shows.
    private let services: [Service]
    /// The Service on show: the one that the page the Player last loaded belongs to. A page that
    /// belongs to none, such as one a Service signs in through or the page shown when a load fails,
    /// leaves it as it was.
    ///
    /// `$serviceOnShow` tells of it, to begin with and each time it changes. It does so just before
    /// this property changes, so go by the Service it hands over.
    @Published private(set) var serviceOnShow: Service
    /// Opens a link that leaves the Player in the Default browser.
    var openInDefaultBrowser: (URL) -> Void = { NSWorkspace.shared.open($0) }
    let webView: PlayerWebView
    private let bar = ControlBar()
    private let content: PlayerContentView
    private var subscriptions: Set<AnyCancellable> = []
    private(set) var mode = PlayerMode.browser
    /// The Service that the page on show is one of the own pages of, or nil where it belongs to none, as
    /// one that a Service signs in through does.
    private var serviceOfPage: Service?
    /// Whether the page has put an element, such as the video, in full screen. See `FullScreenPage`.
    private(set) var pageIsFullScreen = false {
        didSet {
            // Only where this moves the bar: in the mini player it floats already, and would show for nothing.
            if content.barFloats != barFloats { placeBar() }
        }
    }
    /// The bar floats over the page, and fades when the pointer rests, while the video has the whole window.
    private var barFloats: Bool { mode == .mini || pageIsFullScreen }

    /// Opens on the home page of the first of `services`, of which there is one at least, in Browser
    /// mode, or, given a video that came in a Pipsqueak link before the Player was there, on that
    /// video in the Mini player, without loading the home page first.
    init(services: [Service], arrivingVideo: URL? = nil) {
        self.services = services
        serviceOnShow = services[0]
        webView = PlayerWebView(services: services)
        content = PlayerContentView(bar: bar, page: webView)
        let window = PlayerWindow()
        window.contentView = content
        window.initialFirstResponder = webView
        super.init(window: window)
        // Cascading would nudge the window away from the frame restored for the mode.
        shouldCascadeWindows = false
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.fullScreen.pageChanged = { [weak self] in self?.pageIsFullScreen = $0 }
        webView.takesEscape = { [weak self] in self?.leaveFullScreen() ?? false }
        connectBar()
        content.addTrackingArea(NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect],
            owner: self
        ))
        if arrivingVideo != nil { mode = .mini }
        applyModeToWindow()
        webView.load(URLRequest(url: arrivingVideo ?? serviceOnShow.home))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("PlayerWindowController is created in code")
    }

    private func connectBar() {
        connect(bar.closeButton, to: window, #selector(NSWindow.performClose(_:)))
        connect(bar.modeButton, to: self, #selector(toggleMiniPlayer(_:)))
        connect(bar.backButton, to: webView, #selector(WKWebView.goBack(_:)))
        connect(bar.forwardButton, to: webView, #selector(WKWebView.goForward(_:)))

        webView.publisher(for: \.title)
            .sink { [bar] in bar.title = $0 ?? "" }
            .store(in: &subscriptions)
        webView.publisher(for: \.canGoBack)
            .assign(to: \.isEnabled, on: bar.backButton)
            .store(in: &subscriptions)
        webView.publisher(for: \.canGoForward)
            .assign(to: \.isEnabled, on: bar.forwardButton)
            .store(in: &subscriptions)
    }

    private func connect(_ button: NSButton, to target: AnyObject?, _ action: Selector) {
        button.target = target
        button.action = action
    }

    // MARK: Commands

    @objc func toggleMiniPlayer(_ sender: Any?) {
        rememberFrame()
        mode = mode.toggled
        applyModeToWindow()
        applyModeToPage()
    }

    /// Shows a video that came in a Pipsqueak link, at the address `PipsqueakLink` accepted, in the
    /// Mini player whichever mode the Player was in. It replaces whatever was showing without asking,
    /// since a dialog has no room in a window this small, and loads in the same page history, so
    /// that Back returns to what it replaced.
    ///
    /// It neither activates the app nor hands focus back to the Browser: macOS brings Pipsqueak
    /// forward as it opens the link, and the window is on every Space already, full-screen ones
    /// included, so the Browser stays in its own.
    func show(arrivingVideo address: URL) {
        if mode == .browser { toggleMiniPlayer(nil) }
        webView.load(URLRequest(url: address))
    }

    // MARK: Modes

    private func applyModeToWindow() {
        bar.showToggle(for: mode)
        restoreFrame()
        placeBar()
    }

    private func placeBar() {
        content.barFloats = barFloats
        // Shows where the bar now is; where it floats it fades again once the pointer rests.
        revealBar()
    }

    private func applyModeToPage() {
        // A Service's CSS is written for its own pages, and is not to touch anybody else's.
        let script = MiniPlayerPage.script(applyingStylesheetOf: mode == .mini ? serviceOfPage : nil)
        webView.evaluateJavaScript(script) { _, error in
            if let error {
                Self.log.error("Could not put the page in its mode: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    // MARK: Full screen

    /// Takes the page out of full screen, and answers whether it was in it. This is what Esc does
    /// in a browser, where the page does not get to see the key.
    private func leaveFullScreen() -> Bool {
        guard pageIsFullScreen else { return false }
        webView.evaluateJavaScript(FullScreenPage.leavingScript) { _, error in
            if let error {
                Self.log.error("Could not take the page out of full screen: \(error.localizedDescription, privacy: .public)")
            }
        }
        return true
    }

    // MARK: Window frame

    /// Moves the window to where the current mode last was, or to the mode's default place. AppKit
    /// refits a frame remembered on other screens to the ones present, keeping it within reach.
    private func restoreFrame() {
        guard let window else { return }
        if window.setFrameUsingName(mode.frameAutosaveName) { return }
        guard let screen = window.screen ?? NSScreen.main else { return }
        window.setFrame(mode.defaultFrame(in: screen.visibleFrame), display: true)
    }

    /// Saves the window's frame as the one the current mode comes back to. Called whenever a mode is
    /// left: on switching to the other one and on quitting.
    func rememberFrame() {
        window?.saveFrame(usingName: mode.frameAutosaveName)
    }

    // MARK: Bar reveal

    override func mouseEntered(with event: NSEvent) {
        revealBar()
    }

    override func mouseMoved(with event: NSEvent) {
        revealBar()
    }

    override func mouseExited(with event: NSEvent) {
        concealBar()
    }

    private func revealBar() {
        bar.animator().alphaValue = 1
        NSObject.cancelPreviousPerformRequests(withTarget: self, selector: #selector(pointerDidRest), object: nil)
        perform(#selector(pointerDidRest), with: nil, afterDelay: Self.barLinger)
    }

    @objc private func pointerDidRest() {
        if !bar.isUnderPointer {
            concealBar()
        }
    }

    /// Fades the bar out where it floats over the video. Docked above the page it is part of the layout and stays.
    private func concealBar() {
        guard barFloats else { return }
        bar.animator().alphaValue = 0
    }
}

extension PlayerWindowController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard navigationAction.navigationType == .linkActivated,
              navigationAction.targetFrame?.isMainFrame == true,
              let url = navigationAction.request.url
        else { return .allow }
        // Try again, on the page shown when a load fails, is for a page that was on its way to the
        // Player already, such as a video that arrived, and so it may be of any Service.
        let judges = navigationAction.isFromLoadFailurePage ? services : [serviceOnShow]
        if judges.contains(where: { LinkPolicy.destination(for: url, on: $0) == .player }) { return .allow }
        openInDefaultBrowser(url)
        return .cancel
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        serviceOfPage = webView.url.flatMap { url in services.first { $0.owns(url) } }
        if let serviceOfPage, serviceOfPage.name != serviceOnShow.name { serviceOnShow = serviceOfPage }
        // A new document starts out without a Service's name on its root element, and out of full screen.
        applyModeToPage()
        pageIsFullScreen = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        let error = error as NSError
        // A load replaced by a newer one is not a failure.
        guard error.code != NSURLErrorCancelled else { return }
        let failedURL = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL
        webView.loadHTMLString(LoadFailurePage.html(reason: error.localizedDescription, retry: failedURL), baseURL: nil)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

extension PlayerWindowController: WKUIDelegate {
    /// Links that ask for a new window: there is only this one, so the Service's open here and the rest in the Default browser.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        switch LinkPolicy.destination(for: url, on: serviceOnShow) {
        case .player: webView.load(navigationAction.request)
        case .defaultBrowser: openInDefaultBrowser(url)
        }
        return nil
    }
}

private extension WKNavigationAction {
    /// Whether what is asked for is a link on the page shown when a load fails, or where that link is
    /// redirected to. It is the one page the Player shows that has a link and no address.
    var isFromLoadFailurePage: Bool {
        sourceFrame.isMainFrame && sourceFrame.request.url?.scheme == "about"
    }
}
