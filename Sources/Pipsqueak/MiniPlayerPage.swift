import WebKit

/// The page-side half of the mini player. It knows no Service's markup: what hides the page around
/// the video is the Service's own CSS, `Service.miniPlayerStylesheet`.
enum MiniPlayerPage {
    private static let rootClass = "pipsqueak-mini"

    /// Adds `stylesheet` to every page as it starts loading, where it does nothing until `rootClass` is
    /// put on the root element.
    ///
    /// It goes in before the page has run anything, and not once the page turns out to be the
    /// Service's: by then a page may have forbidden the styles that anything adds to it.
    @MainActor static func script(adding stylesheet: String) -> WKUserScript {
        let source = """
            (() => {
              const style = document.createElement('style');
              style.textContent = \(literal("html.\(rootClass) { \(stylesheet) }"));
              document.documentElement.appendChild(style);
            })();
            """
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }

    /// JavaScript that has the stylesheet apply to the current page, or no longer apply.
    ///
    /// The player lays out its video from JavaScript and only measures itself again on a resize event,
    /// so one is sent after the stylesheet has changed the player's size.
    static func script(applyingStylesheet applies: Bool) -> String {
        """
        document.documentElement.classList.toggle('\(rootClass)', \(applies));
        window.dispatchEvent(new Event('resize'));
        """
    }

    /// `text` as JavaScript writes a string, so that it arrives as it was written, whatever it holds.
    private static func literal(_ text: String) -> String {
        guard let json = try? JSONEncoder().encode(text) else { preconditionFailure("A string is always JSON") }
        return String(decoding: json, as: UTF8.self)
    }
}
