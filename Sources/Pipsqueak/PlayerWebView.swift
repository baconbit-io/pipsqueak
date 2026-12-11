import WebKit

/// The web view that shows YouTube.
final class PlayerWebView: WKWebView {
    init() {
        let configuration = WKWebViewConfiguration()
        // Opening a video is the request to play it.
        configuration.mediaTypesRequiringUserActionForPlayback = []
        // Completes the user agent into Safari's. Without it Google turns the sign-in away as coming
        // from an embedded web view.
        let os = ProcessInfo.processInfo.operatingSystemVersion
        configuration.applicationNameForUserAgent = "Version/\(os.majorVersion).\(os.minorVersion) Safari/605.1.15"
        configuration.userContentController.addUserScript(MiniPlayerPage.stylesheetScript)
        super.init(frame: .zero, configuration: configuration)
        allowsBackForwardNavigationGestures = true
        #if DEBUG
        // Lets Safari's Web Inspector attach, for when YouTube's markup changes.
        isInspectable = true
        #endif
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("PlayerWebView is created in code")
    }

    // The player is usually clicked while another app is active; that click should reach the page
    // (pause, pick a video) instead of only focusing the window.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
