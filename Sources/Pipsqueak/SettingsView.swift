import AppKit

/// What the Settings window shows: the settings, kept in the defaults the view is given.
final class SettingsView: NSView {
    let checkForUpdatesOnStart: NSButton
    private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        checkForUpdatesOnStart = NSButton(
            checkboxWithTitle: "Check for updates when Pipsqueak opens", target: nil, action: nil
        )
        super.init(frame: .zero)

        checkForUpdatesOnStart.state = defaults.checksForUpdatesOnStart ? .on : .off
        checkForUpdatesOnStart.target = self
        checkForUpdatesOnStart.action = #selector(storeCheckForUpdatesOnStart(_:))
        checkForUpdatesOnStart.translatesAutoresizingMaskIntoConstraints = false
        addSubview(checkForUpdatesOnStart)
        NSLayoutConstraint.activate([
            // Wider than its one line needs, so that the window has the proportions of a window, and
            // a whole number of points wide, which the checkbox alone is not: a window rounds its
            // size to whole points, and would no longer be as large as what it shows.
            widthAnchor.constraint(greaterThanOrEqualToConstant: 360),
            checkForUpdatesOnStart.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            checkForUpdatesOnStart.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -20),
            checkForUpdatesOnStart.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            checkForUpdatesOnStart.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -20),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("SettingsView is created in code")
    }

    @objc private func storeCheckForUpdatesOnStart(_ sender: NSButton) {
        defaults.checksForUpdatesOnStart = sender.state == .on
    }
}
