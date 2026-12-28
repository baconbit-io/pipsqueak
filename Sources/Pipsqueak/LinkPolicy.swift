import Foundation

/// Where a link belongs.
enum LinkDestination: Equatable {
    case player
    /// The Default browser, or the mail app where the link is to a mail address.
    case defaultBrowser
    case nowhere
}

/// Keeps the Player on the Service on show. That Service's own pages and those it signs in through
/// stay in the Player; every other link, such as one in a video description or one to another
/// Service, opens in the Default browser. A link that is neither of the web nor to a mail address goes
/// nowhere: macOS would open whichever app has claimed its scheme, and a page can follow a link that
/// nobody clicked.
enum LinkPolicy {
    static func destination(for url: URL, on service: Service) -> LinkDestination {
        guard url.isOfTheWeb else { return url.scheme?.lowercased() == "mailto" ? .defaultBrowser : .nowhere }
        return service.owns(url) || service.signsIn(at: url) ? .player : .defaultBrowser
    }
}

extension URL {
    /// Whether it is the address of a page, which a browser can show.
    var isOfTheWeb: Bool { ["http", "https"].contains(scheme?.lowercased()) }
}
