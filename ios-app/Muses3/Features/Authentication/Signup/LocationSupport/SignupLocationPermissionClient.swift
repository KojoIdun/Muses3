import Foundation // Needed for continuations and async coordination.
import CoreLocation // Needed for iPhone location permission prompt and coarse geocoding.

/// Normalized coarse location payload used by the signup location step.
struct SignupResolvedLocation: Sendable {
    let countryCode: String?
    let regionCode: String?
    let city: String?
}

/// Result of requesting location permission and attempting a single coarse lookup.
enum SignupLocationPermissionResult: Sendable {
    case denied // User denied permission for this app.
    case servicesDisabled // Device-level location services are disabled.
    case authorized(location: SignupResolvedLocation?) // Permission granted; coarse location may still be unavailable.
}

/// Boundary protocol so presenter code stays decoupled from CoreLocation concrete details.
protocol SignupLocationPermissionProviding: Sendable {
    func requestPermissionAndResolveLocation() async -> SignupLocationPermissionResult
}

/// Live CoreLocation-backed implementation for signup location step.
final class SignupLocationPermissionClient: NSObject, SignupLocationPermissionProviding { // NSObject is required for CLLocationManagerDelegate interop.

    private let geocoder = CLGeocoder() // Shared geocoder instance for reverse lookup from one captured coordinate.

    @MainActor
    func requestPermissionAndResolveLocation() async -> SignupLocationPermissionResult {
        let bridge = LocationAuthorizationBridge()
        let authorizationStatus = await bridge.requestWhenInUseAuthorization()

        if authorizationStatus == .restricted {
            return .servicesDisabled
        }

        guard authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways else {
            return .denied
        }

        let locationBridge = LocationUpdateBridge()
        let location = await locationBridge.requestSingleLocation()

        guard let location else {
            return .authorized(location: nil)
        }

        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            let placemark = placemarks.first
            let resolved = SignupResolvedLocation(
                countryCode: placemark?.isoCountryCode,
                regionCode: placemark?.administrativeArea,
                city: placemark?.locality
            )
            return .authorized(location: resolved)
        } catch {
            return .authorized(location: nil)
        }
    }
}

@MainActor
private final class LocationAuthorizationBridge: NSObject, CLLocationManagerDelegate {

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLAuthorizationStatus, Never>?

    override init() {
        super.init()
        manager.delegate = self
    }

    func requestWhenInUseAuthorization() async -> CLAuthorizationStatus {
        let current = manager.authorizationStatus
        if current == .authorizedWhenInUse || current == .authorizedAlways || current == .denied || current == .restricted {
            return current
        }

        return await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.requestWhenInUseAuthorization()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard let continuation else { return }
        let status = manager.authorizationStatus
        guard status != .notDetermined else { return }
        self.continuation = nil
        continuation.resume(returning: status)
    }
}

@MainActor
private final class LocationUpdateBridge: NSObject, CLLocationManagerDelegate {

    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation?, Never>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers // Coarse accuracy is enough for signup location slice.
    }

    func requestSingleLocation() async -> CLLocation? {
        await withCheckedContinuation { continuation in
            self.continuation = continuation
            manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(returning: locations.first)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard let continuation else { return }
        self.continuation = nil
        continuation.resume(returning: nil)
    }
}
