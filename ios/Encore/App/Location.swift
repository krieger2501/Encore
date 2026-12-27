import CoreLocation

/// Asks once where the iPhone is. Nothing runs in the background and nothing is recorded.
enum Location {
    static var isDenied: Bool {
        [.denied, .restricted].contains(CLLocationManager().authorizationStatus)
    }

    /// `nil` without permission or without a usable position.
    static func current() async -> CLLocationCoordinate2D? {
        let session = CLServiceSession(authorization: .whenInUse)
        defer { session.invalidate() }
        var deadline = Date.now.addingTimeInterval(15)
        do {
            for try await update in CLLocationUpdate.liveUpdates() {
                if update.authorizationDenied || update.authorizationDeniedGlobally || update.authorizationRestricted {
                    return nil
                }
                if update.authorizationRequestInProgress {
                    // The user is still reading the question.
                    deadline = Date.now.addingTimeInterval(15)
                    continue
                }
                if let location = update.location, (0...100).contains(location.horizontalAccuracy) {
                    return location.coordinate
                }
                if Date.now > deadline { return nil }
            }
        } catch {
            return nil
        }
        return nil
    }
}
