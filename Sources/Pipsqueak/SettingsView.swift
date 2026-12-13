import AppKit

/// What the Settings window shows. Pipsqueak has no settings yet: the first one goes here, in
/// place of the note.
final class SettingsView: NSView {
    init() {
        super.init(frame: .zero)
        let note = NSTextField(labelWithString: "Pipsqueak has nothing to set yet.")
        note.textColor = .secondaryLabelColor
        note.translatesAutoresizingMaskIntoConstraints = false
        addSubview(note)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 360),
            heightAnchor.constraint(equalToConstant: 120),
            note.centerXAnchor.constraint(equalTo: centerXAnchor),
            note.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("SettingsView is created in code")
    }
}
