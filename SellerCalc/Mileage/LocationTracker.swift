import Foundation
import CoreLocation
import Observation

/// A finished GPS trip waiting to be saved.
struct TrackedTrip: Identifiable {
    let id = UUID()
    let miles: Double
    let start: Date
    let end: Date
    let route: [RoutePoint]
}

/// Records distance with GPS. Keeps running in the background (blue location pill)
/// and saves a snapshot to disk so an in-progress trip survives the app being closed.
@Observable
final class LocationTracker: NSObject, CLLocationManagerDelegate {
    enum State: String, Codable {
        case idle, tracking, paused
    }

    private(set) var state: State = .idle
    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    private(set) var distanceMeters: Double = 0
    private(set) var route: [CLLocationCoordinate2D] = []
    private(set) var startDate: Date?
    private(set) var gpsAccuracy: Double?
    var errorMessage: String?

    var miles: Double { distanceMeters / 1_609.344 }
    var isActive: Bool { state != .idle }
    var isAuthorized: Bool { authorization == .authorizedWhenInUse || authorization == .authorizedAlways }
    var isDenied: Bool { authorization == .denied || authorization == .restricted }

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var lastLocation: CLLocation?
    @ObservationIgnored private var backgroundSession: CLBackgroundActivitySession?
    @ObservationIgnored private var waitingForPermission = false
    @ObservationIgnored private var updatesSinceSave = 0

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.activityType = .automotiveNavigation
        manager.distanceFilter = 10
        manager.pausesLocationUpdatesAutomatically = false
        authorization = manager.authorizationStatus
        restoreSnapshot()
    }

    // MARK: - Controls

    func start() {
        errorMessage = nil
        distanceMeters = 0
        route = []
        lastLocation = nil
        gpsAccuracy = nil
        startDate = Date()
        state = .tracking
        beginUpdates()
        saveSnapshot()
    }

    func pause() {
        guard state == .tracking else { return }
        state = .paused
        lastLocation = nil
        endUpdates()
        saveSnapshot()
    }

    func resume() {
        guard state == .paused else { return }
        errorMessage = nil
        state = .tracking
        beginUpdates()
        saveSnapshot()
    }

    /// Stops tracking and returns the trip so it can be saved.
    func finish() -> TrackedTrip? {
        guard state != .idle, let startDate else {
            reset()
            return nil
        }
        let trip = TrackedTrip(miles: miles,
                               start: startDate,
                               end: Date(),
                               route: route.map { RoutePoint($0) })
        reset()
        return trip
    }

    func discard() {
        reset()
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    // MARK: - Location updates

    private func beginUpdates() {
        switch authorization {
        case .notDetermined:
            waitingForPermission = true
            manager.requestWhenInUseAuthorization()
            return
        case .denied, .restricted:
            errorMessage = "Location access is off. Turn it on in Settings to track trips with GPS, or add trips manually."
            return
        default:
            break
        }

        if Self.supportsBackgroundLocation {
            manager.allowsBackgroundLocationUpdates = true
            manager.showsBackgroundLocationIndicator = true
        }
        if backgroundSession == nil {
            backgroundSession = CLBackgroundActivitySession()
        }
        manager.startUpdatingLocation()
    }

    private func endUpdates() {
        manager.stopUpdatingLocation()
        backgroundSession?.invalidate()
        backgroundSession = nil
        if Self.supportsBackgroundLocation {
            manager.allowsBackgroundLocationUpdates = false
        }
    }

    private func reset() {
        endUpdates()
        state = .idle
        distanceMeters = 0
        route = []
        startDate = nil
        lastLocation = nil
        gpsAccuracy = nil
        waitingForPermission = false
        clearSnapshot()
    }

    private static var supportsBackgroundLocation: Bool {
        let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String]
        return modes?.contains("location") == true
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        if isAuthorized {
            if waitingForPermission {
                waitingForPermission = false
                if state == .tracking { beginUpdates() }
            }
        } else if isDenied {
            waitingForPermission = false
            if state == .tracking {
                errorMessage = "Location access is off. Turn it on in Settings to track trips with GPS, or add trips manually."
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard state == .tracking else { return }

        for location in locations {
            // Skip invalid, imprecise or stale (cached) fixes.
            guard location.horizontalAccuracy >= 0, location.horizontalAccuracy <= 50 else { continue }
            guard location.timestamp.timeIntervalSinceNow > -30 else { continue }

            gpsAccuracy = location.horizontalAccuracy

            if let last = lastLocation {
                let delta = location.distance(from: last)
                let seconds = location.timestamp.timeIntervalSince(last.timestamp)
                guard seconds > 0 else { continue }
                // Ignore GPS jumps faster than ~155 mph.
                if delta / seconds > 70 { continue }
                // Ignore jitter while parked; slow movement still accumulates
                // because lastLocation is only advanced when a move counts.
                if delta < max(5, location.horizontalAccuracy * 0.5) { continue }
                distanceMeters += delta
            }

            lastLocation = location
            route.append(location.coordinate)
        }

        updatesSinceSave += 1
        if updatesSinceSave >= 10 {
            updatesSinceSave = 0
            saveSnapshot()
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        if let clError = error as? CLError, clError.code == .locationUnknown { return }
        errorMessage = error.localizedDescription
    }

    // MARK: - Snapshot (survives app termination)

    private struct Snapshot: Codable {
        var distanceMeters: Double
        var startDate: Date
        var route: [RoutePoint]
    }

    private static var snapshotURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("active-trip.json")
    }

    private func saveSnapshot() {
        guard state != .idle, let startDate else { return }
        let snapshot = Snapshot(distanceMeters: distanceMeters,
                                startDate: startDate,
                                route: route.map { RoutePoint($0) })
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: Self.snapshotURL, options: .atomic)
        }
    }

    private func clearSnapshot() {
        try? FileManager.default.removeItem(at: Self.snapshotURL)
    }

    /// If the app was closed mid-trip, bring the trip back as paused.
    private func restoreSnapshot() {
        guard let data = try? Data(contentsOf: Self.snapshotURL),
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        distanceMeters = snapshot.distanceMeters
        startDate = snapshot.startDate
        route = snapshot.route.map { $0.coordinate }
        state = .paused
    }
}

enum Geocoder {
    /// "123 Main St, Baltimore" for a coordinate, or nil if lookup fails.
    static func label(for point: RoutePoint) async -> String? {
        let geocoder = CLGeocoder()
        let location = CLLocation(latitude: point.lat, longitude: point.lon)
        guard let placemark = try? await geocoder.reverseGeocodeLocation(location).first else { return nil }
        var parts: [String] = []
        if let name = placemark.name { parts.append(name) }
        if let city = placemark.locality, city != placemark.name { parts.append(city) }
        return parts.isEmpty ? nil : parts.joined(separator: ", ")
    }
}
