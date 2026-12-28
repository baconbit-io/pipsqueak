import AppKit

/// The window's content: the page, with the control bar docked above it or floating over its top edge.
final class PlayerContentView: NSView {
    private let bar: ControlBar
    private let pageBelowBar: NSLayoutConstraint

    init(bar: ControlBar, page: NSView) {
        self.bar = bar
        pageBelowBar = page.topAnchor.constraint(equalTo: bar.bottomAnchor)
        super.init(frame: .zero)

        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
        layer?.cornerRadius = 10
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true

        // The bar goes in last so that it floats over the page when the page is not pushed below it.
        for subview in [page, bar] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            addSubview(subview)
        }
        // Holds the page to the top edge whenever `pageBelowBar` is switched off.
        let pageAtTop = page.topAnchor.constraint(equalTo: topAnchor)
        pageAtTop.priority = .defaultHigh
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: topAnchor),
            bar.leadingAnchor.constraint(equalTo: leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: ControlBar.height),
            pageAtTop,
            page.leadingAnchor.constraint(equalTo: leadingAnchor),
            page.trailingAnchor.constraint(equalTo: trailingAnchor),
            page.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("PlayerContentView is created in code")
    }

    /// Whether the bar floats over the page, which then has the whole window, or is docked above it.
    /// It names the Service on show only where it is docked: over a video, as little shows as can.
    var barFloats: Bool {
        get { !pageBelowBar.isActive }
        set {
            pageBelowBar.isActive = !newValue
            bar.serviceButton.isHidden = newValue
        }
    }
}
