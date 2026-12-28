import Foundation
import Network
import Testing
import WebKit
@testable import Pipsqueak

extension Service {
    /// Two Services whose pages `LocalSites` answers for.
    static let videos = Service(
        name: "Videos", storedName: "videos", home: .blankPage, domains: ["videos.localhost"],
        signInPages: [SignInPage(host: "accounts.localhost", path: "/videos")],
        miniPlayerStylesheet: filling("#videos")
    )
    static let shows = Service(
        name: "Shows", storedName: "shows", home: .blankPage, domains: ["shows.localhost"],
        signInPages: [SignInPage(host: "accounts.localhost", path: "/shows")],
        miniPlayerStylesheet: filling("#shows")
    )

    /// CSS that has the player `selector` finds fill the window.
    private static func filling(_ selector: String) -> String {
        """
        body { visibility: hidden !important; }
        \(selector) {
          visibility: visible !important;
          position: fixed !important;
          inset: 0 !important;
          width: 100vw !important;
          height: 100vh !important;
        }
        """
    }
}

/// Sites that answer on this Mac alone, for the tests that need a page to load as a site's does: to
/// go back to one, or to have a video arrive. A name that ends in `.localhost` leads to the Mac that
/// asks for it and nowhere else, so a site is any host with such a name.
///
/// Every page is the same, with a player of each Service, so that only its address can tell whose
/// it is. An address whose path starts with `/moved` leads to the one without it, on the same host.
/// WebKit keeps no answer, so that a page it asks for again fails to load once there is none.
@MainActor
final class LocalSites {
    private static let page = """
        <!doctype html>
        <body style="margin: 40px">
        <div id="videos" class="player" style="width: 100px; height: 50px"></div>
        <div id="shows" class="player" style="width: 100px; height: 50px"></div>
        <p>First!</p>
        """

    /// Whether a request gets an answer. A page that gets none fails to load.
    var answer = true
    /// Where every address leads to from now on, or nil while each is a page of its own.
    var movedTo: URL?
    /// The path of each request that came, in the order they came.
    private(set) var requestedPaths: [String] = []
    private let listener: NWListener

    init() async throws {
        let parameters = NWParameters.tcp
        // On the Mac's own address alone: nobody else can reach it, and the firewall has nothing to ask.
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        listener = try NWListener(using: parameters)
        listener.newConnectionHandler = { [weak self] connection in
            MainActor.assumeIsolated { self?.receive(connection) }
        }
        listener.start(queue: .main)
        try await eventually("the sites are up") { (listener.port?.rawValue ?? 0) != 0 }
    }

    /// The address of `path` on `host`.
    func address(_ host: String, _ path: String) throws -> URL {
        guard let port = listener.port, let url = URL(string: "http://\(host):\(port.rawValue)\(path)") else {
            throw URLError(.badURL)
        }
        return url
    }

    /// `services`, with the home page of each at `/home` on the first of its domains.
    func withHomePages(_ services: [Service]) throws -> [Service] {
        try services.map { service in
            var service = service
            service.home = try address(service.domains[0], "/home")
            return service
        }
    }

    /// Loads `path` on `host` in `page`, and waits until it is there.
    func show(_ host: String, _ path: String, in page: WKWebView) async throws {
        let address = try address(host, path)
        page.load(URLRequest(url: address))
        try await eventually("the page at \(address) has loaded") { try await page.shows(address) }
    }

    func close() {
        listener.cancel()
    }

    private func receive(_ connection: NWConnection) {
        connection.start(queue: .main)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] request, _, _, _ in
            MainActor.assumeIsolated {
                guard let self, let request else { return connection.cancel() }
                // A request starts with a line such as "GET /watch/1 HTTP/1.1".
                let path = String(decoding: request, as: UTF8.self).split(separator: " ").dropFirst().first ?? ""
                self.requestedPaths.append(String(path))
                guard self.answer else { return connection.cancel() }
                let target = self.movedTo?.absoluteString
                    ?? (path.hasPrefix("/moved/") ? String(path.dropFirst("/moved".count)) : nil)
                let status = target.map { "302 Found\r\nLocation: \($0)" } ?? "200 OK\r\nContent-Type: text/html"
                let answer = """
                    HTTP/1.1 \(status)\r
                    Content-Length: \(Self.page.utf8.count)\r
                    Connection: close\r
                    Cache-Control: no-store\r
                    \r
                    \(Self.page)
                    """
                connection.send(content: Data(answer.utf8), completion: .contentProcessed { _ in connection.cancel() })
            }
        }
    }
}

/// What the tests ask of a page of `LocalSites`, and do to it.
extension WKWebView {
    /// Whether the page at `address` is there, and complete. The page is asked and not the web view,
    /// which gives a new address as soon as it is asked for.
    func shows(_ address: URL) async throws -> Bool {
        try await evaluateJavaScript("""
            location.href === '\(address)' && document.readyState === 'complete'
            """) as? Bool == true
    }

    /// Clicks a link to `address` in the page.
    func follow(_ address: URL, target: String = "_self") async throws {
        _ = try await evaluateJavaScript("""
            Object.assign(document.createElement('a'), { href: '\(address)', target: '\(target)' }).click(); true
            """)
    }

    /// The Services whose player fills the window, of the players the page has of each.
    func playersFillingTheWindow() async throws -> [String] {
        try #require(try await evaluateJavaScript("""
            [...document.querySelectorAll('.player')].filter(player => {
              const box = player.getBoundingClientRect();
              return box.left === 0 && box.top === 0 && box.width === innerWidth && box.height === innerHeight;
            }).map(player => player.id)
            """) as? [String])
    }
}
