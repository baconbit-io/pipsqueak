import Foundation

/// Where a link belongs: in the Player, or in the Default browser.
enum LinkDestination: Equatable {
    case player
    case defaultBrowser
}

/// Keeps the Player on the Service on show. That Service's own pages and those it signs in through
/// stay in the Player; every other link, such as one in a video description or one to another
/// Service, opens in the Default browser.
enum LinkPolicy {
    static func destination(for url: URL, on service: Service) -> LinkDestination {
        guard let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) else { return .defaultBrowser }
        return service.owns(url) || service.signsIn(at: url) ? .player : .defaultBrowser
    }
}
