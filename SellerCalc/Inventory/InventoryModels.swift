import Foundation
import SwiftData
import SwiftUI

/// One batch of identical items bought at the same cost.
/// Stock is never stored: it is the quantity bought minus the quantity on its sales,
/// so editing or deleting a sale always puts the right number back.
@Model
final class InventoryItem {
    var name: String = ""
    var categoryID: String = "other"
    var quantity: Int = 1
    var unitCost: Double = 0
    /// Expected sold price per unit.
    var listPrice: Double = 0
    /// Expected shipping per order.
    var shippingCharged: Double = 0
    var shippingCost: Double = 0
    var purchaseDate: Date = Date()
    var notes: String = ""
    @Attribute(.externalStorage) var photoData: Data?
    /// Sales outlive the item so profit history is kept if the item is deleted.
    @Relationship(deleteRule: .nullify, inverse: \Sale.item) var sales: [Sale] = []

    init(name: String) {
        self.name = name
    }

    var category: FeeCategory { CategoryCatalog.category(id: categoryID) }
    var quantitySold: Int { sales.reduce(0) { $0 + $1.quantity } }
    var remaining: Int { max(0, quantity - quantitySold) }
    var stockCost: Double { Double(remaining) * unitCost }

    /// Fee inputs for selling one unit at the expected price.
    func input(defaults: FeeInput) -> FeeInput {
        var input = defaults
        input.category = category
        input.soldPrice = listPrice
        input.shippingCharged = shippingCharged
        input.itemCost = unitCost
        input.shippingCost = shippingCost
        return input
    }
}

/// One eBay order. Keeps its own copy of the cost, rates and fees used,
/// so later changes to Settings or eBay's rates don't rewrite old sales.
@Model
final class Sale {
    var date: Date = Date()
    var itemName: String = ""
    var categoryID: String = "other"
    var quantity: Int = 1
    var unitPrice: Double = 0
    var unitCost: Double = 0
    // Whole order
    var shippingCharged: Double = 0
    var shippingCost: Double = 0
    var otherCosts: Double = 0
    var salesTaxPercent: Double = 0
    var adRatePercent: Double = 0
    var international: Bool = false
    var storeRaw: String = "none"
    var sellerLevelRaw: String = "aboveStandard"
    var topRatedPlus: Bool = true
    /// Total eBay fees for the order.
    var fees: Double = 0
    var item: InventoryItem?

    init(input: FeeInput, quantity: Int, date: Date, itemName: String) {
        self.itemName = itemName
        apply(input: input, quantity: quantity, date: date)
    }

    var input: FeeInput {
        FeeInput(soldPrice: unitPrice,
                 shippingCharged: shippingCharged,
                 salesTaxPercent: salesTaxPercent,
                 itemCost: unitCost,
                 shippingCost: shippingCost,
                 otherCosts: otherCosts,
                 category: CategoryCatalog.category(id: categoryID),
                 storeType: StoreType(rawValue: storeRaw) ?? .noStore,
                 sellerLevel: SellerLevel(rawValue: sellerLevelRaw) ?? .aboveStandard,
                 topRatedPlusListing: topRatedPlus,
                 adRatePercent: adRatePercent,
                 international: international)
    }

    func apply(input: FeeInput, quantity: Int, date: Date) {
        self.date = date
        self.quantity = quantity
        unitPrice = input.soldPrice
        unitCost = input.itemCost
        shippingCharged = input.shippingCharged
        shippingCost = input.shippingCost
        otherCosts = input.otherCosts
        salesTaxPercent = input.salesTaxPercent
        adRatePercent = input.adRatePercent
        international = input.international
        categoryID = input.category.id
        storeRaw = input.storeType.rawValue
        sellerLevelRaw = input.sellerLevel.rawValue
        topRatedPlus = input.topRatedPlusListing
        fees = FeeCalculator.calculateOrder(input, quantity: quantity).totalFees.cents
    }

    var revenue: Double { unitPrice * Double(quantity) + shippingCharged }
    var itemCosts: Double { unitCost * Double(quantity) }
    var profit: Double { revenue - fees - itemCosts - shippingCost - otherCosts }
}

/// The store, seller level, tax and ad rate from Settings.
/// Views that hold this refresh when any of them change.
struct SellingDefaults: DynamicProperty {
    @AppStorage(SettingsKey.defaultStore) private var store: StoreType = .noStore
    @AppStorage(SettingsKey.defaultSellerLevel) private var level: SellerLevel = .aboveStandard
    @AppStorage(SettingsKey.defaultTopRatedPlus) private var topRatedPlus = true
    @AppStorage(SettingsKey.defaultTaxPercent) private var tax: Double = 0
    @AppStorage(SettingsKey.defaultAdRate) private var adRate: Double = 0
    @AppStorage(SettingsKey.defaultCategory) private var categoryID = CategoryCatalog.defaultCategory.id

    var input: FeeInput {
        FeeInput(salesTaxPercent: tax,
                 category: CategoryCatalog.category(id: categoryID),
                 storeType: store,
                 sellerLevel: level,
                 topRatedPlusListing: topRatedPlus,
                 adRatePercent: adRate)
    }
}

enum InventoryCSV {
    static func items(_ items: [InventoryItem]) -> String {
        var lines = ["Item,Category,Purchased,Quantity Bought,Quantity Sold,In Stock,Cost Each ($),Cost of Stock ($),Expected Price ($),Notes"]
        for item in items {
            lines.append(CSV.row([item.name, item.category.displayName, CSV.day(item.purchaseDate),
                                  String(item.quantity), String(item.quantitySold), String(item.remaining),
                                  CSV.money(item.unitCost), CSV.money(item.stockCost),
                                  CSV.money(item.listPrice), item.notes]))
        }
        return lines.joined(separator: "\n") + "\n"
    }

    static func sales(_ sales: [Sale]) -> String {
        var lines = ["Date,Item,Category,Quantity,Price Each ($),Shipping Charged ($),Revenue ($),eBay Fees ($),Item Cost ($),Shipping Cost ($),Other Costs ($),Profit ($)"]
        for sale in sales.sorted(by: { $0.date < $1.date }) {
            lines.append(CSV.row([CSV.day(sale.date), sale.itemName,
                                  CategoryCatalog.category(id: sale.categoryID).displayName, String(sale.quantity),
                                  CSV.money(sale.unitPrice), CSV.money(sale.shippingCharged), CSV.money(sale.revenue),
                                  CSV.money(sale.fees), CSV.money(sale.itemCosts), CSV.money(sale.shippingCost),
                                  CSV.money(sale.otherCosts), CSV.money(sale.profit)]))
        }
        return lines.joined(separator: "\n") + "\n"
    }
}
