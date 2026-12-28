import Foundation

/// YouTube. Everything the app knows of its markup is in the stylesheet here: `ytd-app` is the whole
/// page, `ytd-watch-flexy` the watch page and `#movie_player` the video player. If YouTube renames any
/// of them the mini player stops filling the window, and this is the file to fix.
extension Service {
    static let youTube = Service(
        name: "YouTube",
        storedName: "youtube",
        home: URL(string: "https://www.youtube.com/")!,
        domains: ["youtube.com", "youtu.be"],
        // YouTube wraps the outbound links of descriptions and comments in its /redirect page.
        pathsLeadingAway: ["/redirect"],
        signInPages: [SignInPage(host: "accounts.google.com")],
        miniPlayerStylesheet: youTubeMiniPlayerStylesheet,
        video: youTubeVideo
    )

    /// On a watch page, hides the whole page except the player and pins the player to the viewport.
    ///
    /// The page is hidden rather than covered because YouTube gives the player's container its own
    /// stacking context, so no z-index on the player can lift it above the rest of the page.
    private static let youTubeMiniPlayerStylesheet = """
        ytd-app:has(ytd-watch-flexy:not([hidden]) #movie_player) {
          visibility: hidden !important;
        }
        ytd-watch-flexy:not([hidden]) #movie_player {
          visibility: visible !important;
          position: fixed !important;
          inset: 0 !important;
          width: 100vw !important;
          height: 100vh !important;
          background: #000 !important;
        }
        /* Dialogs YouTube raises over the page, such as "Continue watching?", must stay reachable. */
        ytd-popup-container {
          visibility: visible !important;
        }
        &:has(ytd-watch-flexy:not([hidden]) #movie_player) body {
          overflow: hidden !important;
        }
        """

    /// A watch page, a live page or a Short on youtube.com or its `www.` and `m.` hosts, or a youtu.be
    /// link. A Short comes out as the watch page for the same video, the one page where the Mini
    /// player fills the window; any other video comes out as it went in.
    private static func youTubeVideo(at address: URL) -> URL? {
        guard let scheme = address.scheme?.lowercased(), ["http", "https"].contains(scheme),
              // YouTube's addresses name no user and no port.
              address.user == nil, address.port == nil,
              let host = address.normalizedHost,
              var components = URLComponents(url: address, resolvingAgainstBaseURL: false)
        else { return nil }
        let path = address.path(percentEncoded: true)

        if host == "youtu.be" {
            return isVideoID(path.dropFirst()) ? address : nil
        }
        guard ["youtube.com", "www.youtube.com", "m.youtube.com"].contains(host) else { return nil }
        if path == "/watch" {
            let id = components.queryItems?.first { $0.name == "v" }?.value
            return id.map(isVideoID) == true ? address : nil
        }
        let segments = path.split(separator: "/", omittingEmptySubsequences: false)
        guard segments.count == 3, segments[0].isEmpty, isVideoID(segments[2]) else { return nil }
        switch segments[1] {
        case "live":
            return address
        case "shorts":
            components.path = "/watch"
            components.percentEncodedQueryItems = [URLQueryItem(name: "v", value: String(segments[2]))]
                + (components.percentEncodedQueryItems ?? [])
            return components.url
        default:
            return nil
        }
    }

    /// Held to the characters YouTube's video IDs are made of, so that an ID such as `..` cannot
    /// take the address to another page once the web view resolves its path.
    private static func isVideoID(_ id: some StringProtocol) -> Bool {
        !id.isEmpty && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
    }
}
