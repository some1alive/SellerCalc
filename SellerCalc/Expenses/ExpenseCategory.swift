import Foundation

/// Expense buckets for a reseller, matched to the lines of IRS Schedule C.
enum ExpenseCategory: String, CaseIterable, Identifiable {
    case shippingSupplies, postage, officeSupplies, equipment, software, phoneInternet
    case storage, advertising, professional, insurance, repairs, parking, travel, meals
    case gas, inventory, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .shippingSupplies: return "Shipping supplies"
        case .postage: return "Postage & shipping"
        case .officeSupplies: return "Office supplies"
        case .equipment: return "Equipment"
        case .software: return "Software & subscriptions"
        case .phoneInternet: return "Phone & internet"
        case .storage: return "Storage & rent"
        case .advertising: return "Advertising"
        case .professional: return "Legal & tax prep"
        case .insurance: return "Insurance"
        case .repairs: return "Repairs"
        case .parking: return "Parking & tolls"
        case .travel: return "Travel"
        case .meals: return "Business meals"
        case .gas: return "Gas & car costs"
        case .inventory: return "Items to resell"
        case .other: return "Other"
        }
    }

    var symbol: String {
        switch self {
        case .shippingSupplies: return "shippingbox"
        case .postage: return "envelope"
        case .officeSupplies: return "paperclip"
        case .equipment: return "printer"
        case .software: return "app.badge"
        case .phoneInternet: return "wifi"
        case .storage: return "building.2"
        case .advertising: return "megaphone"
        case .professional: return "doc.text"
        case .insurance: return "shield"
        case .repairs: return "wrench.and.screwdriver"
        case .parking: return "parkingsign"
        case .travel: return "airplane"
        case .meals: return "fork.knife"
        case .gas: return "fuelpump"
        case .inventory: return "tag"
        case .other: return "ellipsis.circle"
        }
    }

    /// Suggested share of the amount to deduct, in percent.
    var deductiblePercent: Double {
        switch self {
        case .meals: return 50
        case .gas, .inventory: return 0
        default: return 100
        }
    }

    /// Schedule C (Form 1040) line, for the export.
    var scheduleCLine: String {
        switch self {
        case .advertising: return "8"
        case .parking: return "9"
        case .equipment: return "13"
        case .insurance: return "15"
        case .professional: return "17"
        case .officeSupplies, .postage: return "18"
        case .storage: return "20b"
        case .repairs: return "21"
        case .shippingSupplies: return "22"
        case .travel: return "24a"
        case .meals: return "24b"
        case .phoneInternet: return "25"
        case .software, .other: return "27b"
        case .gas: return "Covered by mileage rate"
        case .inventory: return "Cost of goods sold"
        }
    }

    /// Why the suggested amount is what it is, when it isn't obvious.
    var note: String? {
        switch self {
        case .meals: return "Business meals are generally 50% deductible."
        case .gas: return "The standard mileage rate already covers gas, repairs and insurance for your car, so this isn't deducted again."
        case .inventory: return "Add these under Inventory. Their cost comes off your profit when each item sells, so it isn't deducted here too."
        case .postage: return "Skip labels you already entered as the shipping cost on a sale, or they'll be counted twice."
        case .shippingSupplies: return "Skip supplies you already entered on a sale, or they'll be counted twice."
        case .phoneInternet: return "Only the share you use for business is deductible. Lower the amount if you also use it personally."
        case .equipment: return "Bigger purchases that last more than a year may have to be depreciated. Check with your tax preparer."
        default: return nil
        }
    }

    func suggestedDeduction(for amount: Double) -> Double {
        (amount * deductiblePercent / 100).cents
    }
}
