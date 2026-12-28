import WebKit

/// The page-side half of the mini player. It knows no Service's markup: what hides the page around
/// the video is the Service's own CSS, `Service.miniPlayerStylesheet`.
enum MiniPlayerPage {
    /// The attribute of the root element that says which Service's CSS applies, by the Service's `id`. It
    /// holds one, so no two Services' CSS ever apply at once.
    private static let marker = "pipsqueak-mini-player"

    /// Adds the CSS of `service`, where it has any, to every page as it starts loading, where it does
    /// nothing until `marker` names the Service.
    ///
    /// It goes in before the page has run anything, and not once the page turns out to be the
    /// Service's: by then a page may have forbidden the styles that anything adds to it.
    @MainActor static func script(addingStylesheetOf service: Service) -> WKUserScript? {
        guard let stylesheet = service.miniPlayerStylesheet else { return nil }
        let source = """
            (() => {
              const style = document.createElement('style');
              style.textContent = \(literal("html[\(marker)=\(literal(service.id))] { \(stylesheet) }"));
              document.documentElement.appendChild(style);
            })();
            """
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }

    /// JavaScript that has the CSS of `service`, and no other's, apply to the current page, or none at
    /// all.
    ///
    /// The player lays out its video from JavaScript and only measures itself again on a resize event,
    /// so one is sent after the stylesheet has changed the player's size.
    static func script(applyingStylesheetOf service: Service?) -> String {
        let mark = if let service {
            "setAttribute('\(marker)', \(literal(service.id)))"
        } else {
            "removeAttribute('\(marker)')"
        }
        return """
            document.documentElement.\(mark);
            window.dispatchEvent(new Event('resize'));
            """
    }

    /// `text` as JavaScript writes a string, so that it arrives as it was written, whatever it holds.
    /// CSS writes one in the same way.
    private static func literal(_ text: String) -> String {
        guard let json = try? JSONEncoder().encode(text) else { preconditionFailure("A string is always JSON") }
        return String(decoding: json, as: UTF8.self)
    }
}
