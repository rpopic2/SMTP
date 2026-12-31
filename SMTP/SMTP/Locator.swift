import CoreLocation

enum Locator {
    /// Kept, because the question for permission closes when its manager is gone.
    private static let manager = CLLocationManager()

    /// Where the phone is, for as long as someone reads it. Asks for permission the first time.
    static func updates() -> CLLocationUpdate.Updates {
        manager.requestWhenInUseAuthorization()
        return CLLocationUpdate.liveUpdates()
    }
}
