import WebKit

/// The page-side half of the mini player. It knows no site's markup: what hides the page around the
/// video is the Service's own CSS, `Service.miniPlayerStylesheet`.
enum MiniPlayerPage {
    private static let rootClass = "pipsqueak-mini"

    /// JavaScript that gives the current page `stylesheet`, which does nothing until the page is put
    /// into the Mini player. A page that comes back as it was left has it already.
    ///
    /// The CSS goes in under the class on the root element, by which its rules also count for more than
    /// the same ones without it, as they may have to against the page's own.
    static let addingStylesheet = """
        if (document.querySelector('style.\(rootClass)')) return;
        const style = document.createElement('style');
        style.className = '\(rootClass)';
        style.textContent = `html.\(rootClass) { ${stylesheet} }`;
        document.documentElement.appendChild(style);
        """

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
