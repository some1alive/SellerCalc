import Foundation

enum MileageCSV {
    static func make(_ trips: [Trip]) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd"
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"

        var lines = ["Date,Start Time,End Time,Miles,Business Purpose,From,To,Notes,Recorded,Rate ($/mi),Deduction ($)"]
        for trip in trips.sorted(by: { $0.date < $1.date }) {
            let fields: [String] = [
                dateFormatter.string(from: trip.date),
                timeFormatter.string(from: trip.date),
                trip.endDate.map { timeFormatter.string(from: $0) } ?? "",
                String(format: "%.2f", trip.miles),
                trip.purpose,
                trip.startLocation,
                trip.endLocation,
                trip.notes,
                trip.isTracked ? "GPS" : "Manual",
                String(format: "%.3f", trip.rate),
                String(format: "%.2f", trip.deduction),
            ]
            lines.append(CSV.row(fields))
        }

        let totalMiles = trips.reduce(0) { $0 + $1.miles }
        let totalDeduction = trips.reduce(0) { $0 + $1.deduction }
        lines.append(",,,\(String(format: "%.2f", totalMiles)),TOTAL,,,,,,\(String(format: "%.2f", totalDeduction))")
        return lines.joined(separator: "\n") + "\n"
    }
}
