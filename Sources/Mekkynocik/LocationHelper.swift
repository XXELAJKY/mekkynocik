import CoreLocation

/// One-shot position of the Mac. Nothing is stored and nothing leaves the Mac except the
/// coordinates sent to the weather service.
@MainActor
final class LocationHelper: NSObject, CLLocationManagerDelegate {
    struct Place { var latitude: Double; var longitude: Double; var name: String }

    private let manager = CLLocationManager()
    private var done: ((Place?) -> Void)?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func locate(_ completion: @escaping (Place?) -> Void) {
        done?(nil)
        done = completion
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .denied, .restricted: finish(nil)
        default: manager.requestLocation()
        }
    }

    private func finish(_ place: Place?) {
        let callback = done
        done = nil
        callback?(place)
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            guard self.done != nil else { return }
            switch status {
            case .denied, .restricted: self.finish(nil)
            case .notDetermined: break
            default: self.manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let lat = location.coordinate.latitude, lon = location.coordinate.longitude
        CLGeocoder().reverseGeocodeLocation(location) { marks, _ in
            let name = marks?.first?.locality ?? "Moja poloha"
            Task { @MainActor in self.finish(Place(latitude: lat, longitude: lon, name: name)) }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in self.finish(nil) }
    }
}
