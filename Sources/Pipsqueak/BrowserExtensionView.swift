import AppKit

/// What the window of Install Browser Extension… shows: once the Extension is in its folder, the
/// steps that load it in the browser, which are the user's to take, and the folder's path to paste
/// in the last of them; or what kept the Extension from being put there.
final class BrowserExtensionView: NSStackView {
    let headline: NSTextField
    /// The folder's path, where the Extension was put there.
    let pathLabel: NSTextField?
    let copyPathButton: NSButton?
    let showInFinderButton: NSButton?
    /// What kept the Extension from being put in its folder, where something did.
    let failureLabel: NSTextField?

    private let folder: URL
    private let pasteboard: NSPasteboard
    private let reveal: @MainActor (URL) -> Void

    /// As wide as the steps read well, and a whole number of points, which a window rounds its size
    /// to.
    private static let width: CGFloat = 440
    private static let inset: CGFloat = 20

    /// `failure` is what `BrowserExtension.install()` threw, or nothing where the Extension is in
    /// `folder`. Copy Path writes to `pasteboard`, and Show in Finder hands the folder to `reveal`:
    /// a test gives both of its own.
    init(
        folder: URL, failure: (any Error)?, pasteboard: NSPasteboard = .general,
        reveal: @escaping @MainActor (URL) -> Void = { NSWorkspace.shared.activateFileViewerSelecting([$0]) }
    ) {
        self.folder = folder
        self.pasteboard = pasteboard
        self.reveal = reveal
        headline = NSTextField(labelWithString: failure == nil
            ? "Add the Extension to your browser"
            : "Pipsqueak could not put the Extension in place")
        headline.font = .systemFont(ofSize: 13, weight: .semibold)
        if let failure {
            failureLabel = Self.wrapping(Self.sentence(for: failure))
            pathLabel = nil
            copyPathButton = nil
            showInFinderButton = nil
        } else {
            failureLabel = nil
            // From the home folder, as Go to Folder takes it too: the whole path is wider than the
            // window.
            let path = NSTextField(labelWithString: (folder.path as NSString).abbreviatingWithTildeInPath)
            path.font = .monospacedSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
            path.textColor = .secondaryLabelColor
            path.isSelectable = true
            path.lineBreakMode = .byTruncatingMiddle
            pathLabel = path
            copyPathButton = NSButton(title: "Copy Path", target: nil, action: nil)
            showInFinderButton = NSButton(title: "Show in Finder", target: nil, action: nil)
        }
        super.init(frame: .zero)

        orientation = .vertical
        alignment = .leading
        spacing = 12
        edgeInsets = NSEdgeInsets(top: Self.inset, left: Self.inset, bottom: Self.inset, right: Self.inset)
        if let failureLabel {
            setViews([headline, failureLabel], in: .top)
        } else if let pathLabel, let copyPathButton, let showInFinderButton {
            copyPathButton.target = self
            copyPathButton.action = #selector(copyPath(_:))
            showInFinderButton.target = self
            showInFinderButton.action = #selector(showInFinder(_:))
            let buttons = NSStackView(views: [showInFinderButton, copyPathButton])
            buttons.spacing = 8
            let steps = Self.steps([
                "Open the browser's extensions page: chrome://extensions, brave://extensions or "
                    + "edge://extensions.",
                "Switch on Developer mode.",
                "Click Load unpacked, press ⌘⇧G, paste the folder's path, press Return, and click Select.",
            ])
            setViews([
                headline,
                Self.wrapping(
                    "The Extension moves the video playing in Chrome, Brave or Edge into Pipsqueak. It is in no "
                        + "browser's store: the browser loads it from this folder, which Pipsqueak updates "
                        + "whenever it updates itself."),
                pathLabel,
                steps,
                buttons,
            ], in: .top)
            pathLabel.widthAnchor.constraint(lessThanOrEqualToConstant: Self.width - 2 * Self.inset).isActive = true
            setCustomSpacing(16, after: steps)
        }
        widthAnchor.constraint(equalToConstant: Self.width).isActive = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("BrowserExtensionView is created in code")
    }

    /// For Go to Folder, in the dialog Load unpacked opens: Finder hides the Library folder, and the
    /// dialog does not open the app's bundle.
    @objc private func copyPath(_ sender: Any?) {
        pasteboard.clearContents()
        pasteboard.setString(folder.path, forType: .string)
    }

    /// For dragging the folder into the dialog Load unpacked opens, in place of its path.
    @objc private func showInFinder(_ sender: Any?) {
        reveal(folder)
    }

    /// The sentence for what kept the Extension from being put in its folder.
    private static func sentence(for failure: any Error) -> String {
        if case BrowserExtension.Failure.notBundled? = failure as? BrowserExtension.Failure {
            return "This copy of Pipsqueak carries no Extension: it runs outside its bundle. Build the bundle "
                + "with scripts/bundle.sh and open that."
        }
        return failure.localizedDescription
    }

    /// Text that wraps at the width of the window.
    private static func wrapping(_ text: String) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.preferredMaxLayoutWidth = width - 2 * inset
        return label
    }

    /// The steps, numbered, each wrapping beside its number.
    private static func steps(_ steps: [String]) -> NSView {
        let numberWidth: CGFloat = 16
        let grid = NSGridView(views: steps.enumerated().map { index, text in
            let label = NSTextField(wrappingLabelWithString: text)
            label.preferredMaxLayoutWidth = width - 2 * inset - numberWidth - 4
            return [NSTextField(labelWithString: "\(index + 1)."), label]
        })
        grid.columnSpacing = 4
        grid.rowSpacing = 6
        grid.column(at: 0).width = numberWidth
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        return grid
    }
}
