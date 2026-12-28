import WebKit

/// The page-side half of full screen: a stand-in for the Fullscreen API, by which a page puts one of
/// its elements, such as a video player, in full screen.
///
/// WebKit's own full screen takes the element out of the window and gives it the whole display, so it
/// stays switched off. This one keeps to the window: the element fills the page, and the page tells
/// the window, which gives the page all of its room. It follows the standard as far as YouTube's
/// player uses it, and knows nothing of YouTube's markup.
///
/// Esc is not the page's to hear in full screen. The window takes the key, and has the page leave.
enum FullScreenPage {
    /// The message a page posts when it enters (`true`) or leaves (`false`) full screen.
    private static let messageName = "fullScreen"

    /// The attribute that marks the element in full screen.
    private static let marker = "pipsqueak-full-screen"

    /// What a browser does for a page with an element in full screen: the element fills the viewport,
    /// with black behind it and none of the rest of the page, which does not scroll either. When the
    /// root element is the one in full screen, none of it applies.
    ///
    /// A browser lifts the element into a layer above the page. A page cannot, so the rest of the page
    /// is hidden instead, as the mini player hides it: covering it would leave it showing through the
    /// element wherever the element is transparent, as YouTube's player is beside a narrow video.
    private static let stylesheet = """
        [\(marker)]:not(:root) {
          position: fixed !important;
          inset: 0 !important;
          margin: 0 !important;
          box-sizing: border-box !important;
          min-width: 0 !important;
          max-width: none !important;
          min-height: 0 !important;
          max-height: none !important;
          width: 100% !important;
          height: 100% !important;
          transform: none !important;
          z-index: 2147483647 !important;
          visibility: visible !important;
          object-fit: contain;
        }
        iframe[\(marker)] {
          border: none !important;
          padding: 0 !important;
        }
        :root:has([\(marker)]) {
          overflow: hidden !important;
          background: #000 !important;
        }
        :root:has([\(marker)]) > :not([\(marker)]) {
          visibility: hidden !important;
        }
        """

    /// JavaScript that takes the current page out of full screen, as the page does it itself.
    static let leavingScript = "void document.exitFullscreen()"

    /// Gives every page of `pages` the API, and returns the listener that hears them enter and leave
    /// full screen. The two go in together: a page's script fails halfway with nobody to post to.
    @MainActor static func install(in pages: WKUserContentController) -> FullScreenListener {
        let listener = FullScreenListener()
        pages.addUserScript(script)
        pages.add(listener, name: messageName)
        return listener
    }

    /// Gives a page the API as it starts loading.
    @MainActor private static var script: WKUserScript {
        let source = """
            (() => {
              let shown = null;

              const style = document.createElement('style');
              style.textContent = `\(stylesheet)`;
              document.documentElement.appendChild(style);

              // Only an element in this document can be in full screen.
              const isHere = element => element.isConnected && element.ownerDocument === document;
              // The page hears of full screen at the element, or at the document where the element is
              // not in it.
              const tell = (type, element) => {
                const target = isHere(element) ? element : document;
                target.dispatchEvent(new Event(type, { bubbles: true, composed: true }));
              };

              // A browser leaves full screen when the element is taken out of the document.
              const removal = new MutationObserver(() => {
                if (shown && !isHere(shown)) show(null);
              });

              const show = (element, tellsTheWindow = true) => {
                if (element === shown) return;
                const changed = element ?? shown;
                shown?.removeAttribute('\(marker)');
                shown = element;
                shown?.setAttribute('\(marker)', '');
                removal.disconnect();
                if (shown) removal.observe(document, { childList: true, subtree: true });
                if (tellsTheWindow) webkit.messageHandlers.\(messageName).postMessage(shown !== null);
                tell('fullscreenchange', changed);
              };
              // A browser leaves full screen when the page is left. WebKit may keep the page as it is then,
              // for Back to return to. The window knows without being told, as another page takes this
              // one's place, and where that is another site's, the message could come after it.
              addEventListener('pagehide', () => show(null, false));

              // A browser refuses an element that is not in the document: the page hears a
              // `fullscreenerror`, and the promise it was given fails.
              const enter = element => {
                if (isHere(element)) return show(element);
                tell('fullscreenerror', element);
                throw new TypeError('Only an element in the document can be in full screen.');
              };
              // A browser enters and leaves full screen after the call that asked for it has returned.
              const later = change => Promise.resolve().then(change);

              const getter = get => ({ configurable: true, enumerable: true, get });
              const method = value => ({ configurable: true, enumerable: true, writable: true, value });
              // The property form of a listener, as in `document.onfullscreenchange = listener`.
              // YouTube's player looks for the property to tell which name the event goes by.
              // Each target's property is one registration of its own, which calls whatever the property
              // holds, so that setting it never touches what the page adds with addEventListener.
              const listenerProperty = type => {
                const listeners = new WeakMap();
                return {
                  ...getter(function () { return listeners.get(this) ?? null; }),
                  set(listener) {
                    if (!listeners.has(this)) {
                      this.addEventListener(type, event => listeners.get(this)?.call(this, event));
                    }
                    listeners.set(this, typeof listener === 'function' ? listener : null);
                  },
                };
              };

              Object.defineProperties(Document.prototype, {
                fullscreenEnabled: getter(() => true),
                fullscreenElement: getter(() => shown),
                exitFullscreen: method(() => later(() => show(null))),
                onfullscreenchange: listenerProperty('fullscreenchange'),
                onfullscreenerror: listenerProperty('fullscreenerror'),
              });
              Object.defineProperties(Element.prototype, {
                requestFullscreen: method(function () {
                  // Called on its own, as a function, it gets the window in place of an element.
                  if (!(this instanceof Element)) {
                    return Promise.reject(new TypeError('requestFullscreen can only be called on an element.'));
                  }
                  return later(() => enter(this));
                }),
                onfullscreenchange: listenerProperty('fullscreenchange'),
                onfullscreenerror: listenerProperty('fullscreenerror'),
              });

              // To a page in full screen, the screen is the size of what it shows, and so is the part
              // of the screen that windows may use. YouTube's player holds a browser to that: where
              // the browser reports the size of its window, and the window is much smaller than the
              // screen, the player takes its full-screen button away.
              const sides = { width: 'innerWidth', height: 'innerHeight', availWidth: 'innerWidth', availHeight: 'innerHeight' };
              for (const [side, inner] of Object.entries(sides)) {
                const real = Object.getOwnPropertyDescriptor(Screen.prototype, side).get;
                Object.defineProperty(Screen.prototype, side, getter(function () {
                  return shown ? window[inner] : real.call(this);
                }));
              }
            })();
            """
        return WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true)
    }
}

/// Hears pages enter and leave full screen. The web view keeps its listener alive, so this holds a
/// closure and not the window controller, which owns the web view.
final class FullScreenListener: NSObject, WKScriptMessageHandler {
    /// Called with whether the page is now in full screen.
    var pageChanged: (Bool) -> Void = { _ in }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let isFullScreen = message.body as? Bool else { return }
        pageChanged(isFullScreen)
    }
}
