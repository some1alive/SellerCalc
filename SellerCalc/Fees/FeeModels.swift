import Foundation

// MARK: - Store subscription

enum StoreType: String, CaseIterable, Identifiable, Codable {
    case noStore = "none", starter, basic, premium, anchor, enterprise

    var id: String { rawValue }

    var title: String {
        switch self {
        case .noStore: return "No Store"
        case .starter: return "Starter"
        case .basic: return "Basic"
        case .premium: return "Premium"
        case .anchor: return "Anchor"
        case .enterprise: return "Enterprise"
        }
    }

    /// Starter Store subscribers pay the same final value fees as sellers without a Store.
    var usesStoreSchedule: Bool { self != .noStore && self != .starter }

    /// Monthly subscription price (monthly renewal, yearly renewal). nil = not offered.
    var subscription: (monthly: Double?, yearly: Double?) {
        switch self {
        case .noStore: return (nil, nil)
        case .starter: return (7.95, 4.95)
        case .basic: return (27.95, 21.95)
        case .premium: return (74.95, 59.95)
        case .anchor: return (349.95, 299.95)
        case .enterprise: return (nil, 2_999.95)
        }
    }
}

// MARK: - Seller performance

enum SellerLevel: String, CaseIterable, Identifiable, Codable {
    case topRated, aboveStandard, belowStandard, belowStandardExtended

    var id: String { rawValue }

    var title: String {
        switch self {
        case .topRated: return "Top Rated"
        case .aboveStandard: return "Above Standard"
        case .belowStandard: return "Below Standard"
        case .belowStandardExtended: return "Below Standard (4+ months)"
        }
    }

    /// Extra final value fee, as a % of the total sale amount.
    var surchargePercent: Double {
        switch self {
        case .topRated, .aboveStandard: return 0
        case .belowStandard: return 6
        case .belowStandardExtended: return 7
        }
    }
}

// MARK: - Fee rules

struct FeeTier: Hashable {
    /// Upper bound of this tier in dollars. nil = no upper limit.
    let upTo: Double?
    /// Percent, e.g. 13.6 for 13.6%.
    let rate: Double
}

enum FeeRule: Hashable {
    /// Each tier's rate applies only to the portion of the sale inside that tier.
    case marginal([FeeTier])
    /// One rate applies to the whole sale, chosen by which tier the total falls in.
    case wholeAmount([FeeTier])
    /// One rate on the whole sale.
    case flat(Double)

    func fee(on amount: Double) -> Double {
        guard amount > 0 else { return 0 }
        switch self {
        case .flat(let rate):
            return amount * rate / 100

        case .marginal(let tiers):
            var fee = 0.0
            var lower = 0.0
            for tier in tiers {
                let cap = tier.upTo ?? .infinity
                let portion = max(0, min(amount, cap) - lower)
                fee += portion * tier.rate / 100
                if amount <= cap { break }
                lower = cap
            }
            return fee

        case .wholeAmount(let tiers):
            guard let last = tiers.last else { return 0 }
            let tier = tiers.first { amount <= ($0.upTo ?? .infinity) + 0.000_001 } ?? last
            return amount * tier.rate / 100
        }
    }

    var summary: String {
        switch self {
        case .flat(let rate):
            return "\(rate.pct) of total"

        case .marginal(let tiers):
            var parts: [String] = []
            for (index, tier) in tiers.enumerated() {
                if let cap = tier.upTo {
                    parts.append(index == 0 ? "\(tier.rate.pct) up to \(cap.dollars)" : "\(tier.rate.pct) to \(cap.dollars)")
                } else {
                    parts.append("\(tier.rate.pct) above")
                }
            }
            return parts.joined(separator: ", ")

        case .wholeAmount(let tiers):
            var parts: [String] = []
            for tier in tiers {
                if let cap = tier.upTo {
                    parts.append("\(tier.rate.pct) if total ≤ \(cap.dollars)")
                } else {
                    parts.append("\(tier.rate.pct) if higher")
                }
            }
            return parts.joined(separator: ", ")
        }
    }
}

struct FeeSchedule: Hashable {
    var rule: FeeRule
    /// Some categories (athletic shoes $150+) don't charge the per-order fee.
    var waivePerOrderFeeAtOrAbove: Double? = nil

    static func tiered(_ rate: Double, upTo cap: Double, then above: Double = 2.35) -> FeeSchedule {
        FeeSchedule(rule: .marginal([FeeTier(upTo: cap, rate: rate), FeeTier(upTo: nil, rate: above)]))
    }

    static func marginal(_ tiers: [(Double?, Double)]) -> FeeSchedule {
        FeeSchedule(rule: .marginal(tiers.map { FeeTier(upTo: $0.0, rate: $0.1) }))
    }

    static func whole(_ tiers: [(Double?, Double)], waivePerOrderAt: Double? = nil) -> FeeSchedule {
        FeeSchedule(rule: .wholeAmount(tiers.map { FeeTier(upTo: $0.0, rate: $0.1) }),
                    waivePerOrderFeeAtOrAbove: waivePerOrderAt)
    }

    static func flat(_ rate: Double) -> FeeSchedule {
        FeeSchedule(rule: .flat(rate))
    }

    var summary: String {
        var text = rule.summary
        if let waive = waivePerOrderFeeAtOrAbove {
            text += " · no per-order fee at \(waive.dollars)+"
        }
        return text
    }
}

// MARK: - Category

struct FeeCategory: Identifiable, Hashable {
    let id: String
    let group: String
    let name: String
    var detail: String? = nil
    /// No Store and Starter Store.
    let standard: FeeSchedule
    /// Basic, Premium, Anchor and Enterprise Store.
    let store: FeeSchedule

    func schedule(for storeType: StoreType) -> FeeSchedule {
        storeType.usesStoreSchedule ? store : standard
    }

    var displayName: String {
        group == name ? name : "\(group) › \(name)"
    }
}
