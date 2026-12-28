import WebKit

/// The web view that shows the Services' pages.
final class PlayerWebView: WKWebView {
    /// Hears the page enter and leave full screen. See `FullScreenPage`.
    let fullScreen: FullScreenListener
    /// Offered Esc before the page gets it, and answers whether it took the key from the page.
    var takesEscape: () -> Bool = { false }

    /// Every page gets the CSS that `services` have for the Mini player, for `MiniPlayerPage` to apply.
    init(services: [Service] = []) {
        let configuration = WKWebViewConfiguration()
        // Opening a video is the request to play it.
        configuration.mediaTypesRequiringUserActionForPlayback = []
        // A new window opens in the Default browser, so a page may ask for one only when it is clicked,
        // as in Safari. Left on, an ad could open its site there by itself.
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = false
        // Completes the user agent into Safari's. Without it Google turns the sign-in away as coming
        // from an embedded web view.
        let os = ProcessInfo.processInfo.operatingSystemVersion
        configuration.applicationNameForUserAgent = "Version/\(os.majorVersion).\(os.minorVersion) Safari/605.1.15"
        for script in services.compactMap(MiniPlayerPage.script(addingStylesheetOf:)) {
            configuration.userContentController.addUserScript(script)
        }
        fullScreen = FullScreenPage.install(in: configuration.userContentController)
        super.init(frame: .zero, configuration: configuration)
        allowsBackForwardNavigationGestures = true
        #if DEBUG
        // Lets Safari's Web Inspector attach, for when a Service's markup changes.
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

    // A key pressed with Command comes through here before the menu gets it, and WebKit gives it to
    // the page, which can keep it: Netflix's player keeps M, and would mute on ⇧⌘M.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command), MainMenu.performOwnCommand(for: event) { return true }
        return super.performKeyEquivalent(with: event)
    }

    // A key pressed without Command comes through here before the page gets it, whichever of the
    // page's frames has the keyboard. With Command it goes to the page as a key equivalent, so ⌘.
    // does not leave full screen.
    //
    // Esc is taken even from an input method that is composing text, which a browser lets cancel
    // first: `hasMarkedText()` cannot tell the two apart, as WebKit's always answers no.
    override func keyDown(with event: NSEvent) {
        if event.charactersIgnoringModifiers == Self.escape, takesEscape() { return }
        super.keyDown(with: event)
    }

    /// What the Esc key types.
    private static let escape = "\u{1B}"
}
