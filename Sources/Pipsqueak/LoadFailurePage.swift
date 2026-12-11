import Foundation

/// The page shown in place of one that could not be loaded, for example while offline.
enum LoadFailurePage {
    static func html(reason: String, retry: URL?) -> String {
        let retryLink = retry.map { "<p><a href=\"\(escape($0.absoluteString))\">Try again</a></p>" } ?? ""
        return """
            <!doctype html>
            <meta charset="utf-8">
            <meta name="color-scheme" content="dark">
            <title>Can’t load page</title>
            <style>
              body { font: 13px -apple-system; margin: 0; height: 100vh; display: grid; place-content: center; text-align: center; }
              a { color: inherit; }
            </style>
            <p>\(escape(reason))</p>
            \(retryLink)
            """
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
