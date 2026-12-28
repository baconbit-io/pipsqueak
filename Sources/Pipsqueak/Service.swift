import Foundation

/// A video site the Player can show: everything the app knows about it, in one value that the rest
/// of the app reads. Each Service is defined in a file of its own, as `YouTube.swift` defines YouTube.
struct Service: Sendable, Identifiable {
    /// The name the user knows it by.
    var name: String
    /// The name it goes by in the app's defaults, which hold the Service last on show. It is fixed once
    /// a version ships with it, whatever becomes of `name`: under another, everyone whose last Service
    /// this was would find Pipsqueak open on YouTube.
    var storedName: String
    /// What the app tells Services apart by.
    var id: String { storedName }
    /// The page the Player opens on, and goes to when the Service is chosen.
    var home: URL
    /// The domains whose pages are the Service's own, on their subdomains as well.
    var domains: [String]
    /// The paths on those domains that lead away from the Service, such as a page that only forwards
    /// to another site.
    var pathsLeadingAway: Set<String> = []
    /// The pages on other sites that signing in goes through. Where a clicked link is redirected, the
    /// link policy is asked about each redirect as though it were the link, so one that is missing here
    /// opens in the Default browser halfway through signing in.
    var signInPages: [SignInPage] = []
    /// CSS that has the video fill the window, with nothing else of the page showing. It applies in the
    /// Mini player alone, and on the Service's own pages alone. Without it the Mini player shows the
    /// page as it is, which is all it takes where the Service's player fills its page by itself.
    ///
    /// The rules are nested in one for the root element, so a rule for `html` itself is written `&`.
    var miniPlayerStylesheet: String?
    /// The address the Player shows for a video a Pipsqueak link asks for, or nil where the address in
    /// the link is not one of the Service's videos. Without it the Service takes no Pipsqueak links.
    var video: @Sendable (URL) -> URL? = { _ in nil }

    /// Every Service, in the order they are to be shown. Pipsqueak opens on the first until it has
    /// another to come back to.
    static let all: [Service] = [.youTube, .netflix]

    /// Pages on another site that belong to a Service's sign-in.
    struct SignInPage: Sendable {
        /// The site's host, exactly. Where it differs by country, each country's is listed: a pattern
        /// would also let in hosts that are not the site's.
        var host: String
        /// The path the pages are under, for a site that has other uses. All of the site by default.
        var path = "/"

        fileprivate func covers(_ url: URL) -> Bool {
            // By whole segments: /ap covers /ap/signin, and not /apparel.
            let segments = path.split(separator: "/")
            return url.normalizedHost == host && url.path().split(separator: "/").starts(with: segments)
        }
    }

    /// Whether `url` is one of the Service's own pages.
    func owns(_ url: URL) -> Bool {
        guard let host = url.normalizedHost, !pathsLeadingAway.contains(url.path()) else { return false }
        return domains.contains { host == $0 || host.hasSuffix(".\($0)") }
    }

    /// Whether `url` is a page on another site that signing in to the Service goes through.
    func signsIn(at url: URL) -> Bool {
        signInPages.contains { $0.covers(url) }
    }
}

extension URL {
    /// The host as it is compared with another, whatever case the address is written in.
    var normalizedHost: String? { host(percentEncoded: false)?.lowercased() }
}
