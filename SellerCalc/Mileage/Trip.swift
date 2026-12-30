import Foundation
import SwiftData
import CoreLocation

struct RoutePoint: Codable, Hashable {
    var lat: Double
    var lon: Double

    init(lat: Double, lon: Double) {
        self.lat = lat
        self.lon = lon
    }

    init(_ coordinate: CLLocationCoordinate2D) {
        self.lat = coordinate.latitude
        self.lon = coordinate.longitude
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }
}

@Model
final class Trip {
    var date: Date = Date()
    var endDate: Date?
    var miles: Double = 0
    var purpose: String = ""
    var startLocation: String = ""
    var endLocation: String = ""
    var notes: String = ""
    var isTracked: Bool = false
    @Attribute(.externalStorage) var routeData: Data?

    init(date: Date = .now,
         endDate: Date? = nil,
         miles: Double,
         purpose: String,
         startLocation: String = "",
         endLocation: String = "",
         notes: String = "",
         isTracked: Bool = false,
         route: [RoutePoint] = []) {
        self.date = date
        self.endDate = endDate
        self.miles = miles
        self.purpose = purpose
        self.startLocation = startLocation
        self.endLocation = endLocation
        self.notes = notes
        self.isTracked = isTracked
        self.routeData = route.isEmpty ? nil : try? JSONEncoder().encode(route)
    }

    var route: [RoutePoint] {
        guard let routeData else { return [] }
        return (try? JSONDecoder().decode([RoutePoint].self, from: routeData)) ?? []
    }

    var rate: Double { MileageRates.rate(on: date) }

    var deduction: Double { miles * rate }

    var title: String {
        if !startLocation.isEmpty || !endLocation.isEmpty {
            let from = startLocation.isEmpty ? "?" : startLocation
            let to = endLocation.isEmpty ? "?" : endLocation
            return "\(from) → \(to)"
        }
        return purpose.isEmpty ? "Trip" : purpose
    }
}

enum TripPurpose {
    static let presets = [
        "Sourcing inventory",
        "Post office / shipping drop-off",
        "Buying supplies",
        "Local pickup or delivery",
        "Bank / business errand",
        "Other business",
    ]
}
