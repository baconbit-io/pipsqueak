import AppKit

/// What the About window shows: the app's icon and name, and which build of it this is.
final class AboutView: NSStackView {
    let versionLabel: NSTextField

    init(build: BuildInfo) {
        versionLabel = NSTextField(labelWithString: build.summary)
        super.init(frame: .zero)

        let icon = NSImageView(image: NSApplication.shared.applicationIconImage)
        icon.imageScaling = .scaleProportionallyUpOrDown
        let name = NSTextField(labelWithString: "Pipsqueak")
        name.font = .systemFont(ofSize: 15, weight: .semibold)
        versionLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        versionLabel.textColor = .secondaryLabelColor
        // To copy into a bug report.
        versionLabel.isSelectable = true

        orientation = .vertical
        alignment = .centerX
        spacing = 4
        edgeInsets = NSEdgeInsets(top: 4, left: 32, bottom: 28, right: 32)
        setViews([icon, name, versionLabel], in: .center)
        setCustomSpacing(12, after: icon)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 72),
            icon.heightAnchor.constraint(equalToConstant: 72),
            // Wider than its few words need, so that the window has the proportions of a window.
            widthAnchor.constraint(greaterThanOrEqualToConstant: 260),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("AboutView is created in code")
    }
}
