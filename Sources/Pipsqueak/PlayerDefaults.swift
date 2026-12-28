import Foundation

/// What the Player keeps in defaults: the app's own, or a test's.
extension UserDefaults {
    // Fixed once a version ships with it, as each Service's `storedName` is: under another name,
    // everyone who was watching Netflix would find YouTube the next time they open Pipsqueak.
    private static let lastServiceKey = "LastService"

    /// The one of `services` that was on show last. None where nothing is stored, and where what is
    /// stored names none of them, as it does once a Service has left the list.
    func lastService(of services: [Service]) -> Service? {
        let storedName = string(forKey: Self.lastServiceKey)
        return services.first { $0.storedName == storedName }
    }

    func keep(lastService service: Service) {
        set(service.storedName, forKey: Self.lastServiceKey)
    }
}
