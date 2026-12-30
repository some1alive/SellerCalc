import Foundation

struct IRSRate: Identifiable {
    let start: Date
    let dollarsPerMile: Double
    var id: Date { start }
}

/// IRS standard mileage rates for business use.
/// 2026: 72.5¢ (Jan 1 – Jun 30) and 76¢ from Jul 1 (mid-year increase).
enum MileageRates {
    static let schedule: [IRSRate] = [
        IRSRate(start: day(2024, 1, 1), dollarsPerMile: 0.67),
        IRSRate(start: day(2025, 1, 1), dollarsPerMile: 0.70),
        IRSRate(start: day(2026, 1, 1), dollarsPerMile: 0.725),
        IRSRate(start: day(2026, 7, 1), dollarsPerMile: 0.76),
    ]

    static func irsRate(on date: Date) -> Double {
        let match = schedule.last { $0.start <= date } ?? schedule[0]
        return match.dollarsPerMile
    }

    /// A custom rate set in Settings (0 = use IRS).
    static var customRate: Double {
        UserDefaults.standard.double(forKey: SettingsKey.customMileageRate)
    }

    static func rate(on date: Date) -> Double {
        customRate > 0 ? customRate : irsRate(on: date)
    }

    private static func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        Calendar.current.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }
}
