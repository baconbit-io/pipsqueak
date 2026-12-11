import WebKit

/// The page-side half of the mini player. Everything Pipsqueak knows about YouTube's markup is here:
/// `ytd-app` is the whole page, `ytd-watch-flexy` the watch page and `#movie_player` the video player.
/// If YouTube renames any of them the mini player stops filling the window, and this is the file to fix.
enum MiniPlayerPage {
    private static let rootClass = "pipsqueak-mini"

    /// Does nothing until `rootClass` is put on the root element. Then, on a watch page, it hides the
    /// whole page except the player and pins the player to the viewport.
    ///
    /// The page is hidden rather than covered because YouTube gives the player's container its own
    /// stacking context, so no z-index on the player can lift it above the rest of the page.
    private static let stylesheet = """
        html.\(rootClass) ytd-app:has(ytd-watch-flexy:not([hidden]) #movie_player) {
          visibility: hidden !important;
        }
        html.\(rootClass) ytd-watch-flexy:not([hidden]) #movie_player {
          visibility: visible !important;
          position: fixed !important;
          inset: 0 !important;
          width: 100vw !important;
          height: 100vh !important;
          background: #000 !important;
        }
        /* Dialogs YouTube raises over the page, such as "Continue watching?", must stay reachable. */
        html.\(rootClass) ytd-popup-container {
          visibility: visible !important;
        }
        html.\(rootClass):has(ytd-watch-flexy:not([hidden]) #movie_player) body {
          overflow: hidden !important;
        }
        """

    /// Adds the stylesheet to every page as it starts loading.
    @MainActor static var stylesheetScript: WKUserScript {
        let source = """
            (() => {
              const style = document.createElement('style');
              style.textContent = `\(stylesheet)`;
              document.documentElement.appendChild(style);
            })();
            """
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }

    /// JavaScript that puts the current page into `mode`.
    ///
    /// The player lays out its video from JavaScript and only measures itself again on a resize event,
    /// so one is sent after the stylesheet has changed the player's size.
    static func script(showing mode: PlayerMode) -> String {
        """
        document.documentElement.classList.toggle('\(rootClass)', \(mode == .mini));
        window.dispatchEvent(new Event('resize'));
        """
    }
}
