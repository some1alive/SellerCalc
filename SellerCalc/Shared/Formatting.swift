import Foundation

extension Double {
    /// $1,234.56
    var currency: String {
        formatted(.currency(code: "USD"))
    }

    /// $7,500 or $149.99 — drops cents on whole amounts.
    var dollars: String {
        formatted(.currency(code: "USD").precision(.fractionLength(rounded() == self ? 0 : 2)))
    }

    /// 13.6%
    var pct: String {
        formatted(.number.precision(.fractionLength(0...3))) + "%"
    }

    /// 12.3%  (for ratios such as 0.123)
    var ratioPercent: String {
        formatted(.percent.precision(.fractionLength(1)))
    }

    /// 12.3 mi
    var milesText: String {
        formatted(.number.precision(.fractionLength(1))) + " mi"
    }

    /// $0.725 — mileage rates
    var rateText: String {
        formatted(.currency(code: "USD").precision(.fractionLength(2...3)))
    }
}

extension Double {
    /// $1,235
    var wholeDollars: String {
        formatted(.currency(code: "USD").precision(.fractionLength(0)))
    }

    /// Rounded to whole cents.
    var cents: Double { (self * 100).rounded() / 100 }
}
