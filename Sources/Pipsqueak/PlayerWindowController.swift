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
    /// Brings the window forward, with the keyboard, once a Service is chosen.
    var bringForward: (NSWindow) -> Void = { $0.bringForward() }
    let webView: PlayerWebView
    private let bar = ControlBar()
    private let content: PlayerContentView
    private var subscriptions: Set<AnyCancellable> = []
    private(set) var mode = PlayerMode.browser
    /// The Service that the page on show is one of the own pages of, or nil where it belongs to none, as
    /// one that a Service signs in through does.
    private var serviceOfPage: Service?
    /// The load of the page shown when another fails to load, and whether that page is the one on show.
    private var failurePageLoad: WKNavigation?
    private var showsLoadFailure = false
    /// The places in the page history that have that page. Its address is the one that failed, so nothing
    /// else tells it from the page meant to be there, where Back or Forward returns to it as it was left.
    private(set) var failedPlaces: Set<WKBackForwardListItem> = []
    /// Whether the page on its way has a place in the history already, as with Back, Forward and Reload.
    private var loadHasPlace = false
    /// Whether a site has sent the page that is about to show, as none does for one that WebKit kept.
    private var pageWasSent = false
    /// Whether the page has put an element, such as the video, in full screen. See `FullScreenPage`.
    private(set) var pageIsFullScreen = false {
        didSet {
            // Only where this moves the bar: in the mini player it floats already, and would show for nothing.
            if content.barFloats != barFloats { placeBar() }
        }
    }
    /// The bar floats over the page, and fades when the pointer rests, while the video has the whole window.
    private var barFloats: Bool { mode == .mini || pageIsFullScreen }

    /// Opens on the home page of the Service last on show, in Browser mode, or, given a video that came
    /// in a Pipsqueak link before the Player was there, on that video in the Mini player, without
    /// loading a home page first.
    ///
    /// `defaults` is where it reads which Service that was, and keeps which one is from then on, however
    /// it came to be. With none there, it opens on the first of `services`, of which there is one at
    /// least. Given no defaults, it does so each time and keeps nothing.
    init(services: [Service], defaults: UserDefaults?, arrivingVideo: URL? = nil) {
        self.services = services
        serviceOnShow = defaults?.lastService(of: services) ?? services[0]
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
        if let defaults {
            $serviceOnShow.sink { defaults.keep(lastService: $0) }.store(in: &subscriptions)
        }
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
        connect(bar.homeButton, to: self, #selector(goHome(_:)))
        bar.listServices(serviceItems())

        webView.publisher(for: \.title)
            .sink { [bar] in bar.title = $0 ?? "" }
            .store(in: &subscriptions)
        webView.publisher(for: \.canGoBack)
            .assign(to: \.isEnabled, on: bar.backButton)
            .store(in: &subscriptions)
        webView.publisher(for: \.canGoForward)
            .assign(to: \.isEnabled, on: bar.forwardButton)
            .store(in: &subscriptions)
        $serviceOnShow
            .sink { [bar] in bar.serviceName = $0.name }
            .store(in: &subscriptions)
    }

    private func connect(_ button: NSButton, to target: AnyObject?, _ action: Selector) {
        button.target = target
        button.action = action
    }

    // A key that nobody took ends up here, and AppKit would beep at it. The page has had it by then, and
    // may have acted on it without saying so, as Netflix's player does when Space pauses it.
    override func keyDown(with event: NSEvent) {}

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

    // MARK: Choosing a Service

    /// Goes to the home page of `service`, one of the Player's own, in Browser mode whichever mode the
    /// Player was in, since a home page is for finding a video. It replaces whatever was showing without
    /// asking, as a video that arrives does, and in the same page history, so that Back returns to it.
    ///
    /// It brings Pipsqueak forward, even from another app, with the keyboard in the page, to search or to
    /// sign in at once.
    func choose(_ service: Service) {
        if mode == .mini { toggleMiniPlayer(nil) }
        webView.load(URLRequest(url: service.home))
        guard let window else { return }
        window.makeFirstResponder(webView)
        bringForward(window)
    }

    /// Goes to the home page of the Service on show, just as choosing that Service does. From a video that
    /// started Pipsqueak, it is the way on to another: there is nothing yet for Back to go to.
    @objc func goHome(_ sender: Any?) {
        choose(serviceOnShow)
    }

    /// An item for each Service, in the order of the list, for a menu to choose one from. The one on show
    /// has a tick. Each use needs items of its own, as an item goes in one menu only.
    ///
    /// They send their command to the Player itself: a menu that is used from another app finds nobody
    /// to answer but the app and its delegate.
    func serviceItems() -> [NSMenuItem] {
        services.map { service in
            let item = NSMenuItem(title: service.name, action: #selector(chooseService(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = service
            return item
        }
    }

    @objc private func chooseService(_ item: NSMenuItem) {
        guard let service = item.representedObject as? Service else { return }
        choose(service)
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

extension PlayerWindowController: NSMenuItemValidation {
    /// Asked of each command the Player answers as its menu opens, which is when a tick is needed.
    func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if let service = menuItem.representedObject as? Service {
            menuItem.state = service.id == serviceOnShow.id ? .on : .off
        }
        return true
    }
}

extension PlayerWindowController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard navigationAction.targetFrame?.isMainFrame == true else { return .allow }
        pageWasSent = false
        loadHasPlace = [.backForward, .reload].contains(navigationAction.navigationType)
        guard navigationAction.navigationType == .linkActivated, let url = navigationAction.request.url
        else { return .allow }
        return loadsInPlayer(url) ? .allow : .cancel
    }

    /// Whether a link that was followed is to load in the Player. One that is not has been seen to.
    private func loadsInPlayer(_ link: URL) -> Bool {
        // The page shown when a load fails has one link, Try again, for a page that was on its way to
        // the Player already, whosever it is. Followed as a link, it could take a place of its own in
        // the history, and the pages after this one would be lost.
        if showsLoadFailure, link.isOfTheWeb {
            webView.reload()
            return false
        }
        switch LinkPolicy.destination(for: link, on: serviceOnShow) {
        case .player: return true
        case .defaultBrowser: openInDefaultBrowser(link)
        case .nowhere: break
        }
        return false
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse) async -> WKNavigationResponsePolicy {
        if navigationResponse.isForMainFrame { pageWasSent = true }
        // What WebKit does where nobody is asked.
        return navigationResponse.canShowMIMEType ? .allow : .cancel
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        let place = webView.backForwardList.currentItem
        if let place, let failurePageLoad, navigation === failurePageLoad {
            failedPlaces.insert(place)
        } else if let place, pageWasSent {
            failedPlaces.remove(place)
        }
        let history = webView.backForwardList
        failedPlaces.formIntersection(history.backList + history.forwardList + [place].compactMap { $0 })
        showsLoadFailure = place.map(failedPlaces.contains) ?? false
        serviceOfPage = showsLoadFailure ? nil : webView.url.flatMap { url in services.first { $0.owns(url) } }
        if let serviceOfPage, serviceOfPage.id != serviceOnShow.id { serviceOnShow = serviceOfPage }
        // A new document starts out without a Service's mark on its root element, and out of full screen.
        applyModeToPage()
        pageIsFullScreen = false
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        let error = error as NSError
        // A load replaced by a newer one is not a failure.
        guard error.code != NSURLErrorCancelled else { return }
        let failedURL = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL
        let page = LoadFailurePage.html(reason: error.localizedDescription, retry: failedURL)
        guard let failedURL else {
            webView.loadHTMLString(page, baseURL: nil)
            return
        }
        // Back, Forward and Reload have a place in the history, and are at it by now. Any other load has
        // none until its page is there, unless it asks for the page on show again, and Back would go
        // past the page that was showing: a simulated request gives it one.
        failurePageLoad = loadHasPlace || webView.backForwardList.currentItem?.url == failedURL
            ? webView.loadHTMLString(page, baseURL: failedURL)
            : webView.loadSimulatedRequest(URLRequest(url: failedURL), responseHTML: page)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

extension PlayerWindowController: WKUIDelegate {
    /// Links that ask for a new window: there is only this one, so those of the Service on show open here
    /// and the rest in the Default browser.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if let url = navigationAction.request.url, loadsInPlayer(url) { webView.load(navigationAction.request) }
        return nil
    }
}
