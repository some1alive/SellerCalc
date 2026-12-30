import Foundation
import Observation

enum SettingsKey {
    static let defaultStore = "defaultStore"
    static let defaultSellerLevel = "defaultSellerLevel"
    static let defaultTopRatedPlus = "defaultTopRatedPlus"
    static let defaultTaxPercent = "defaultTaxPercent"
    static let defaultCategory = "defaultCategory"
    static let defaultAdRate = "defaultAdRate"
    static let customMileageRate = "customMileageRate"
}

@Observable
final class CalculatorModel {
    var input = FeeInput()
    var targetProfit: Double = 0

    init() {
        input = Self.defaultInput()
    }

    var result: FeeBreakdown { FeeCalculator.calculate(input) }

    var breakEvenPrice: Double? { FeeCalculator.price(forProfit: 0, input: input) }

    var targetPrice: Double? {
        targetProfit > 0 ? FeeCalculator.price(forProfit: targetProfit, input: input) : nil
    }

    func reset() {
        input = Self.defaultInput()
        targetProfit = 0
    }

    static func defaultInput() -> FeeInput {
        let defaults = UserDefaults.standard
        var input = FeeInput()
        if let raw = defaults.string(forKey: SettingsKey.defaultStore), let store = StoreType(rawValue: raw) {
            input.storeType = store
        }
        if let raw = defaults.string(forKey: SettingsKey.defaultSellerLevel), let level = SellerLevel(rawValue: raw) {
            input.sellerLevel = level
        }
        input.topRatedPlusListing = (defaults.object(forKey: SettingsKey.defaultTopRatedPlus) as? Bool) ?? true
        input.salesTaxPercent = defaults.double(forKey: SettingsKey.defaultTaxPercent)
        input.adRatePercent = defaults.double(forKey: SettingsKey.defaultAdRate)
        if let id = defaults.string(forKey: SettingsKey.defaultCategory) {
            input.category = CategoryCatalog.category(id: id)
        }
        return input
    }
}
