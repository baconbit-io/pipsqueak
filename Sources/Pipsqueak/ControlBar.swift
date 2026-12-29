import AppKit

/// The strip of window controls. Everything on it that is not a button drags the window.
final class ControlBar: NSVisualEffectView {
    static let height: CGFloat = 28

    let closeButton = ControlBar.makeButton()
    let backButton = ControlBar.makeButton()
    let forwardButton = ControlBar.makeButton()
    let homeButton = ControlBar.makeButton()
    /// Has the name of the Service on show, and lists the Services to choose from.
    let serviceButton = ControlBar.makeServiceButton()
    let modeButton = ControlBar.makeButton()
    private let titleLabel = NSTextField(labelWithString: "")

    var title: String {
        get { titleLabel.stringValue }
        set { titleLabel.stringValue = newValue }
    }

    /// The name of the Service on show.
    var serviceName: String {
        get { serviceButton.title }
        set { serviceButton.setTitle(newValue) }
    }

    /// Whether the bar names the Service on show, with the list to choose another from.
    var namesService: Bool {
        get { !serviceButton.isHidden }
        set { serviceButton.isHidden = !newValue }
    }

    /// Whether the pointer is over the bar right now.
    var isUnderPointer: Bool {
        guard let window else { return false }
        return bounds.contains(convert(window.mouseLocationOutsideOfEventStream, from: nil))
    }

    init() {
        super.init(frame: .zero)
        material = .hudWindow
        blendingMode = .withinWindow
        state = .active
        appearance = NSAppearance(named: .vibrantDark)

        closeButton.show(symbol: "xmark", label: "Close")
        backButton.show(symbol: "chevron.backward", label: "Back")
        forwardButton.show(symbol: "chevron.forward", label: "Forward")
        homeButton.show(symbol: "house", label: "Home")

        titleLabel.font = .systemFont(ofSize: 11, weight: .medium)
        titleLabel.textColor = .secondaryLabelColor
        titleLabel.alignment = .center
        titleLabel.lineBreakMode = .byTruncatingTail
        // The title takes whatever width the buttons leave and gives it up first when the window narrows.
        titleLabel.setContentHuggingPriority(.init(1), for: .horizontal)
        titleLabel.setContentCompressionResistancePriority(.init(1), for: .horizontal)

        let stack = NSStackView(views: [
            closeButton, backButton, forwardButton, homeButton, serviceButton, titleLabel, modeButton,
        ])
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 10, bottom: 0, right: 10)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("ControlBar is created in code")
    }

    /// Shows on the mode button what pressing it will do from `mode`.
    func showToggle(for mode: PlayerMode) {
        switch mode {
        case .browser: modeButton.show(symbol: "pip.enter", label: "Mini Player")
        case .mini: modeButton.show(symbol: "pip.exit", label: "Back to Browsing")
        }
    }

    // MARK: Dragging

    // The bar moves the window itself. AppKit would do it only while the bar is docked, in the place of
    // the window's hidden title bar: it starts no drag over a view that refuses one, and where the bar
    // floats, the page beneath it is such a view. The bar refuses too, so that both places work alike.
    override var mouseDownCanMoveWindow: Bool { false }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    // The bar is used while another app is active; its first click must act, not merely focus the window.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // While faded out the bar must not swallow clicks meant for the video beneath it.
        guard alphaValue > 0, let hit = super.hitTest(point) else { return nil }
        return hit is NSButton ? hit : self
    }

    /// Puts `items`, one for each Service, in the list under the button that names the one on show.
    func listServices(_ items: [NSMenuItem]) {
        for item in items {
            serviceButton.menu?.addItem(item)
        }
    }

    private static func makeButton() -> NSButton {
        let button = NSButton()
        button.isBordered = false
        button.refusesFirstResponder = true
        button.setContentHuggingPriority(.required, for: .horizontal)
        return button
    }

    private static func makeServiceButton() -> NSPopUpButton {
        // One that pulls down shows the title it is given, and not the item chosen last, which may be
        // of a page that is yet to load, or that never does. AppKit takes that title from the first
        // item, and leaves the item out of the list.
        let button = NSPopUpButton(frame: .zero, pullsDown: true)
        button.addItem(withTitle: "")
        button.isBordered = false
        button.refusesFirstResponder = true
        button.font = .systemFont(ofSize: 11, weight: .medium)
        button.toolTip = "Choose a Service"
        return button
    }
}

private extension NSButton {
    func show(symbol: String, label: String) {
        guard let symbolImage = NSImage(systemSymbolName: symbol, accessibilityDescription: label) else {
            preconditionFailure("No SF Symbol named \(symbol)")
        }
        image = symbolImage
        toolTip = label
    }
}
