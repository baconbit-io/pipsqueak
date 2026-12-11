import Foundation

/// Where a link belongs: in the player, or in the user's own browser.
enum LinkDestination: Equatable {
    case player
    case browser
}

/// Keeps the player on YouTube. YouTube itself and Google's sign-in pages stay in the player;
/// every other link, such as one in a video description, opens in the user's browser.
enum LinkPolicy {
    static func destination(for url: URL) -> LinkDestination {
        guard let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme),
              let host = url.host(percentEncoded: false)?.lowercased()
        else { return .browser }

        if host == "accounts.google.com" {
            return .player
        }
        let isYouTube = ["youtube.com", "youtu.be"].contains { host == $0 || host.hasSuffix(".\($0)") }
        // YouTube wraps the outbound links of descriptions and comments in its /redirect page.
        return isYouTube && url.path() != "/redirect" ? .player : .browser
    }
}
