import Foundation

/// What the app could read from a receipt. Every value is a suggestion the user can change.
struct ReceiptScan: Equatable {
    var merchant = ""
    var total: Double?
    var date: Date?
    var category: ExpenseCategory = .other
}

/// A piece of recognized text. Coordinates run 0–1 from the top-left of the page.
struct TextFragment {
    var text: String
    var minX: Double
    var midX: Double
    var midY: Double
    var height: Double
    /// Rise of the text line per unit of width; non-zero when the photo is tilted.
    var slope: Double = 0
}

enum ReceiptParser {
    // MARK: - Rows

    /// Text recognition returns an item's name and its price as separate pieces.
    /// This joins pieces that sit on the same printed line, correcting for a tilted photo.
    static func rows(from fragments: [TextFragment]) -> [String] {
        guard !fragments.isEmpty else { return [] }
        let tilt = tilt(of: fragments)

        let leveled = fragments
            .map { (fragment: $0, y: $0.midY - tilt * $0.midX) }
            .sorted { $0.y < $1.y }

        var rows: [[(fragment: TextFragment, y: Double)]] = []
        for piece in leveled {
            if let row = rows.last {
                let rowY = row.reduce(0) { $0 + $1.y } / Double(row.count)
                let height = min(row[0].fragment.height, piece.fragment.height)
                if abs(piece.y - rowY) < height * 0.6 {
                    rows[rows.count - 1].append(piece)
                    continue
                }
            }
            rows.append([piece])
        }
        return rows.map { row in
            row.sorted { $0.fragment.minX < $1.fragment.minX }.map(\.fragment.text).joined(separator: " ")
        }
    }

    /// Text recognition reports many tilted lines as flat, so slopes alone can't be trusted.
    /// Tries each tilt and scores how well separate pieces line up, how many non-flat slopes agree
    /// (wide pieces count more), and prefers less tilt, because a tilt of one whole row also lines up.
    static func tilt(of fragments: [TextFragment]) -> Double {
        var pairs: [(dx: Double, dy: Double, height: Double)] = []
        for (index, a) in fragments.enumerated() {
            for b in fragments[(index + 1)...] {
                let (left, right) = a.minX < b.minX ? (a, b) : (b, a)
                let height = min(a.height, b.height)
                // Only pieces that sit side by side can share a printed line.
                guard height > 0, 2 * left.midX - left.minX < right.minX else { continue }
                pairs.append((right.midX - left.midX, right.midY - left.midY, height))
            }
        }
        let sloped = fragments.filter { abs($0.slope) > 0.004 }
        let totalWidth = fragments.reduce(0) { $0 + ($1.midX - $1.minX) }
        guard totalWidth > 0 else { return 0 }

        var best = (tilt: 0.0, score: -Double.infinity)
        for step in -120...120 {
            let tilt = Double(step) / 1_000
            let aligned = pairs.reduce(0) { sum, pair in
                let miss = (pair.dy - tilt * pair.dx) / (pair.height * 0.5)
                return sum + max(0, 1 - miss * miss)
            }
            let agreeing = sloped.reduce(0) { sum, piece in
                sum + (piece.midX - piece.minX) * max(0, 1 - abs(piece.slope - tilt) / 0.012)
            }
            let score = aligned / Double(fragments.count) + agreeing / totalWidth - abs(tilt) * 2
            if score > best.score { best = (tilt, score) }
        }
        return best.tilt
    }

    // MARK: - Parse

    static func parse(_ rawLines: [String], today: Date = .now) -> ReceiptScan {
        let lines = rawLines
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let vendor = findVendor(in: lines)
        return ReceiptScan(merchant: vendor?.name ?? firstNameLine(in: lines),
                           total: total(in: lines),
                           date: date(in: lines, today: today),
                           category: category(in: lines))
    }

    // MARK: - Total

    /// Labels for the final amount, strongest first.
    private static let totalLabels: [[String]] = [
        ["grand total", "order total", "total paid", "amount paid", "total charged", "total amount", "invoice total"],
        ["total due", "amount due", "balance due", "total"],
        ["amount", "balance", "payment", "charged"],
    ]
    private static let notTotals = ["subtotal", "sub total", "sub-total", "total savings", "total saved", "you saved",
                                    "total tax", "tax total", "total items", "total number", "total discount",
                                    "items total", "item total", "total before", "total qty", "previous balance",
                                    "points", "rewards", "total gallons"]
    private static let notPurchases = cashLabels + ["saved", "savings", "discount", "coupon", "points"]

    /// Money handed over or given back, never the price.
    private static let cashLabels = ["cash", "change", "tend", "tender", "tendered"]

    static func total(in lines: [String]) -> Double? {
        let lower = lines.map { $0.lowercased() }
        if let sum = printedSum(in: lower) { return sum }
        for labels in totalLabels {
            var found: [Double] = []
            for (index, line) in lower.enumerated() {
                guard labels.contains(where: { contains($0, in: line) }),
                      !cashLabels.contains(where: { contains($0, in: line) }),
                      !notTotals.contains(where: { line.contains($0) }) else { continue }
                if let amount = amounts(in: line).last ?? wholeDollars(in: line) {
                    found.append(amount)
                } else if index + 1 < lower.count, isOnlyAmount(lower[index + 1]) {
                    // The price was read as its own line under the label.
                    found.append(contentsOf: amounts(in: lower[index + 1]).suffix(1))
                }
            }
            if let best = found.filter({ $0 > 0 }).max() { return best }
        }
        let candidates = lower
            .filter { line in !notPurchases.contains { contains($0, in: line) } }
            .flatMap { amounts(in: $0) }
        return candidates.filter { $0 > 0 }.max()
    }

    /// Subtotal + tax (+ tip), when that exact amount is also printed on the receipt.
    private static func printedSum(in lower: [String]) -> Double? {
        func amount(_ labels: [String]) -> Double? {
            lower.first { line in labels.contains { contains($0, in: line) } && !amounts(in: line).isEmpty }
                .flatMap { amounts(in: $0).last }
        }
        let subtotals = ["subtotal", "sub total", "sub-total"]
        guard let subtotal = amount(subtotals),
              let tax = amount(["tax", "sales tax"]) else { return nil }
        let printed = lower
            .filter { line in !(cashLabels + subtotals).contains { contains($0, in: line) } }
            .flatMap { amounts(in: $0) }
        return [amount(["tip", "gratuity"]) ?? 0, 0]
            .map { subtotal + tax + $0 }
            .filter { $0 > subtotal + 0.005 } // with no tax, the sum is just the item's own price
            .compactMap { sum in printed.first { abs($0 - sum) < 0.005 } }
            .first
    }

    /// Amounts with cents, such as 1,234.56 or "12. 99" (a common misread).
    static func amounts(in line: String) -> [Double] {
        matches(#"(?<![\d.,])(\d{1,3}(?:,\d{3})+|\d{1,6})\. ?(\d{2})(?![\d%]|\.\d| ?%)"#, in: line).compactMap {
            Double($0[1].replacingOccurrences(of: ",", with: "") + "." + $0[2])
        }
    }

    /// "$45" with no cents.
    private static func wholeDollars(in line: String) -> Double? {
        matches(#"\$ ?(\d{1,3}(?:,\d{3})+|\d{1,6})(?![\d.,])"#, in: line).last
            .flatMap { Double($0[1].replacingOccurrences(of: ",", with: "")) }
    }

    private static func isOnlyAmount(_ line: String) -> Bool {
        !amounts(in: line).isEmpty && !line.contains(where: \.isLetter)
    }

    // MARK: - Date

    static func date(in lines: [String], today: Date = .now) -> Date? {
        for line in lines {
            for m in matches(#"(?<!\d)(20\d{2})[-/](\d{1,2})[-/](\d{1,2})(?!\d)"#, in: line) {
                if let date = makeDate(m[1], m[2], m[3], today: today) { return date }
            }
            for m in matches(#"(?<![\d/-])(\d{1,2})([/-])(\d{1,2})\2(20\d{2}|\d{2})(?![\d/-])"#, in: line) {
                if let date = makeDate(m[4], m[1], m[3], today: today) { return date }
            }
            let month = #"(jan|feb|mar|apr|may|jun|jul|aug|sep|oct|nov|dec)[a-z]*\.?"#
            for m in matches(#"\b"# + month + #" ?(\d{1,2})(?:st|nd|rd|th)?,? ?'?(20\d{2}|\d{2})(?![\d:])"#, in: line) {
                if let date = makeDate(m[3], monthNumber(m[1]), m[2], today: today) { return date }
            }
            for m in matches(#"(?<!\d)(\d{1,2})[ -]?"# + month + #"[ -]?,? ?(20\d{2}|\d{2})(?![\d:])"#, in: line) {
                if let date = makeDate(m[3], monthNumber(m[2]), m[1], today: today) { return date }
            }
        }
        return nil
    }

    private static func monthNumber(_ name: String) -> String {
        let names = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"]
        return String((names.firstIndex(of: name.lowercased()) ?? -1) + 1)
    }

    /// Rejects impossible dates, future dates and anything over seven years old.
    private static func makeDate(_ year: String, _ month: String, _ day: String, today: Date) -> Date? {
        guard var year = Int(year), let month = Int(month), let day = Int(day) else { return nil }
        if year < 100 { year += 2000 }
        let calendar = Calendar(identifier: .gregorian)
        // Noon keeps the day the same if the time zone changes later.
        let parts = DateComponents(year: year, month: month, day: day, hour: 12)
        guard (1...12).contains(month), (1...31).contains(day),
              let date = calendar.date(from: parts),
              calendar.component(.day, from: date) == day,
              date < today.addingTimeInterval(86_400),
              date > today.addingTimeInterval(-7 * 366 * 86_400) else { return nil }
        return date
    }

    // MARK: - Merchant and category

    private struct Vendor {
        let name: String
        let patterns: [String]
        var category: ExpenseCategory?
    }

    private static func vendor(_ name: String, _ category: ExpenseCategory?, _ patterns: String...) -> Vendor {
        Vendor(name: name, patterns: patterns.isEmpty ? [name.lowercased()] : patterns, category: category)
    }

    /// Stores that sell a bit of everything have no category; the items decide.
    private static let vendors: [Vendor] = [
        vendor("USPS", .postage, "usps", "united states postal", "u.s. postal", "us postal"),
        vendor("UPS", .postage, "ups store", "united parcel", "ups"),
        vendor("FedEx", .postage), vendor("Pirate Ship", .postage), vendor("DHL", .postage),
        vendor("Uline", .shippingSupplies),
        vendor("Staples", .officeSupplies), vendor("Office Depot", .officeSupplies), vendor("OfficeMax", .officeSupplies),
        vendor("Shell", .gas), vendor("Exxon", .gas, "exxon", "exxonmobil"), vendor("Mobil", .gas),
        vendor("Chevron", .gas), vendor("BP", .gas), vendor("Sunoco", .gas), vendor("Speedway", .gas),
        vendor("Marathon", .gas), vendor("Valero", .gas), vendor("Circle K", .gas), vendor("Citgo", .gas),
        vendor("Goodwill", .inventory), vendor("Salvation Army", .inventory), vendor("Savers", .inventory),
        vendor("Value Village", .inventory), vendor("Habitat ReStore", .inventory, "restore", "habitat for humanity"),
        vendor("Ross", .inventory, "ross dress", "ross stores"), vendor("TJ Maxx", .inventory, "tj maxx", "t.j. maxx", "tjmaxx"),
        vendor("Marshalls", .inventory), vendor("Burlington", .inventory),
        vendor("McDonald's", .meals, "mcdonald's", "mcdonalds"), vendor("Starbucks", .meals), vendor("Chipotle", .meals),
        vendor("Dunkin'", .meals, "dunkin"), vendor("Subway", .meals), vendor("Panera", .meals),
        vendor("DoorDash", .meals), vendor("Chick-fil-A", .meals, "chick-fil-a"),
        vendor("Adobe", .software), vendor("Canva", .software), vendor("QuickBooks", .software, "quickbooks", "intuit"),
        vendor("Vendoo", .software), vendor("List Perfectly", .software), vendor("Crosslist", .software),
        vendor("Shopify", .software), vendor("eBay", .software, "ebay store", "store subscription"),
        vendor("Verizon", .phoneInternet), vendor("AT&T", .phoneInternet), vendor("T-Mobile", .phoneInternet),
        vendor("Xfinity", .phoneInternet, "xfinity", "comcast"), vendor("Spectrum", .phoneInternet),
        vendor("Public Storage", .storage), vendor("Extra Space Storage", .storage, "extra space"),
        vendor("CubeSmart", .storage), vendor("U-Haul", .storage, "u-haul", "uhaul"),
        vendor("H&R Block", .professional), vendor("TurboTax", .professional), vendor("LegalZoom", .professional),
        vendor("Vistaprint", .advertising), vendor("E-ZPass", .parking, "e-zpass", "ezpass"),
        vendor("ParkMobile", .parking),
        vendor("Marriott", .travel), vendor("Hilton", .travel), vendor("Airbnb", .travel),
        vendor("Walmart", nil, "walmart", "wal-mart"), vendor("Amazon", nil, "amazon", "amazon.com"),
        vendor("Target", nil), vendor("Costco", nil), vendor("Sam's Club", nil, "sam's club", "sams club"),
        vendor("Home Depot", nil), vendor("Lowe's", nil, "lowe's", "lowes"), vendor("Best Buy", nil),
        vendor("Dollar Tree", nil), vendor("Dollar General", nil), vendor("Five Below", nil), vendor("Michaels", nil),
    ]

    private static let keywords: [(ExpenseCategory, [String])] = [
        (.shippingSupplies, ["bubble", "mailer", "mailers", "poly bag", "poly bags", "packing", "packaging", "corrugated",
                             "shipping box", "shipping boxes", "moving box", "tape", "shipping label", "shipping labels",
                             "thermal labels", "tissue paper", "kraft paper"]),
        (.postage, ["postage", "priority mail", "first-class", "ground advantage", "media mail", "tracking"]),
        (.officeSupplies, ["ink", "toner", "copy paper", "pens", "marker", "markers", "folder", "notebook", "stapler"]),
        (.equipment, ["label printer", "printer", "scale", "scanner", "camera", "tripod", "monitor", "laptop", "shelf",
                      "shelving", "light box", "lightbox", "steamer", "mannequin"]),
        (.software, ["subscription", "monthly plan", "annual plan", "renewal", "software"]),
        (.phoneInternet, ["wireless", "internet service", "data plan", "broadband"]),
        (.storage, ["storage unit", "self storage", "unit rent"]),
        (.advertising, ["advertising", "ad campaign", "business cards", "flyers"]),
        (.professional, ["tax preparation", "bookkeeping", "attorney", "legal services", "cpa"]),
        (.insurance, ["insurance premium", "liability insurance", "policy number"]),
        (.repairs, ["repair", "repairs"]),
        (.parking, ["parking", "garage", "toll", "tolls"]),
        (.travel, ["hotel", "lodging", "airline", "airlines", "boarding", "room rate"]),
        (.meals, ["server", "gratuity", "tip", "dine in", "restaurant", "burger", "coffee", "sandwich", "pizza"]),
        (.gas, ["gallons", "unleaded", "fuel", "price/gal", "pump"]),
        (.inventory, ["thrift", "estate sale", "consignment", "flea market", "auction", "hammer price"]),
    ]

    /// Header lines, where the store's own name is printed.
    private static let headerCount = 6

    private static func findVendor(in lines: [String]) -> Vendor? {
        for line in lines.prefix(headerCount) {
            let lower = line.lowercased()
            if let match = vendors.first(where: { $0.patterns.contains { contains($0, in: lower) } }) { return match }
        }
        return nil
    }

    static func category(in lines: [String]) -> ExpenseCategory {
        let text = lines.joined(separator: "\n").lowercased()
        var scores: [ExpenseCategory: Int] = [:]
        if let category = findVendor(in: lines)?.category { scores[category, default: 0] += 5 }
        for (category, words) in keywords {
            let hits = words.filter { contains($0, in: text) }.count
            if hits > 0 { scores[category, default: 0] += hits * 2 }
        }
        // allCases order breaks ties, so the result is always the same.
        var best: (category: ExpenseCategory, score: Int) = (.other, 0)
        for category in ExpenseCategory.allCases {
            if let score = scores[category], score > best.score { best = (category, score) }
        }
        return best.category
    }

    /// The first line that looks like a business name.
    private static func firstNameLine(in lines: [String]) -> String {
        let generic = ["receipt", "invoice", "welcome", "thank you", "order", "customer copy", "merchant copy", "date", "total"]
        for line in lines.prefix(headerCount) {
            let lower = line.lowercased()
            let letters = line.filter(\.isLetter).count
            guard letters >= 3, letters * 2 >= line.count,
                  !generic.contains(where: { contains($0, in: lower) }) else { continue }
            let name = line == line.uppercased() ? line.capitalized : line
            return String(name.prefix(60))
        }
        return ""
    }

    // MARK: - Matching

    /// Whole-word search, so "ups" doesn't match "cups". Both strings must be lowercased.
    static func contains(_ word: String, in text: String) -> Bool {
        var start = text.startIndex
        while let range = text.range(of: word, range: start..<text.endIndex) {
            let before = range.lowerBound == text.startIndex ? nil : text[text.index(before: range.lowerBound)]
            let after = range.upperBound == text.endIndex ? nil : text[range.upperBound]
            if !(before.map(isWordPart) ?? false) && !(after.map(isWordPart) ?? false) { return true }
            start = range.upperBound
        }
        return false
    }

    private static func isWordPart(_ character: Character) -> Bool {
        character.isLetter || character.isNumber
    }

    /// Every match as [whole, group 1, group 2, …].
    private static func matches(_ pattern: String, in text: String) -> [[String]] {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return [] }
        let string = text as NSString
        return regex.matches(in: text, range: NSRange(location: 0, length: string.length)).map { match in
            (0..<match.numberOfRanges).map {
                let range = match.range(at: $0)
                return range.location == NSNotFound ? "" : string.substring(with: range)
            }
        }
    }
}
