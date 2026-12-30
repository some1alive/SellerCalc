import Foundation

struct FeeInput: Hashable {
    // Sale
    var soldPrice: Double = 0
    var shippingCharged: Double = 0
    var salesTaxPercent: Double = 0

    // Your costs
    var itemCost: Double = 0
    var shippingCost: Double = 0
    var otherCosts: Double = 0

    // Listing / account
    var category: FeeCategory = CategoryCatalog.defaultCategory
    var storeType: StoreType = .noStore
    var sellerLevel: SellerLevel = .aboveStandard
    /// The 10% Top Rated discount only applies to listings with Top Rated Plus status.
    var topRatedPlusListing: Bool = true
    var adRatePercent: Double = 0
    var international: Bool = false
}

struct FeeBreakdown {
    var itemPrice = 0.0
    var shippingCharged = 0.0
    var salesTax = 0.0
    /// eBay's "total amount of the sale": item + shipping + sales tax.
    var totalSale = 0.0

    var finalValueFee = 0.0
    var perOrderFee = 0.0
    var topRatedDiscount = 0.0
    var belowStandardFee = 0.0
    var internationalFee = 0.0
    var adFee = 0.0

    var costs = 0.0

    var totalFees: Double {
        finalValueFee + perOrderFee - topRatedDiscount + belowStandardFee + internationalFee + adFee
    }

    /// What the buyer paid you, excluding the sales tax eBay passes to the state.
    var revenue: Double { itemPrice + shippingCharged }

    /// What eBay pays out after fees.
    var payout: Double { revenue - totalFees }

    var profit: Double { payout - costs }

    var margin: Double? { revenue > 0 ? profit / revenue : nil }

    var roi: Double? { costs > 0 ? profit / costs : nil }

    var feeShareOfRevenue: Double? { revenue > 0 ? totalFees / revenue : nil }
}

enum FeeCalculator {
    static let topRatedDiscountPercent = 10.0
    static let internationalFeePercent = 1.65

    /// $0.30 for orders of $10 or less, $0.40 above.
    static func perOrderFee(totalSale: Double) -> Double {
        totalSale <= 10 ? 0.30 : 0.40
    }

    static func calculate(_ input: FeeInput) -> FeeBreakdown {
        let price = max(0, input.soldPrice)
        let shipping = max(0, input.shippingCharged)
        let tax = (price + shipping) * max(0, input.salesTaxPercent) / 100
        let total = price + shipping + tax

        var result = FeeBreakdown()
        result.itemPrice = price
        result.shippingCharged = shipping
        result.salesTax = tax
        result.totalSale = total
        result.costs = max(0, input.itemCost) + max(0, input.shippingCost) + max(0, input.otherCosts)

        guard total > 0 else { return result }

        let schedule = input.category.schedule(for: input.storeType)
        result.finalValueFee = schedule.rule.fee(on: total)

        var orderFee = perOrderFee(totalSale: total)
        if let waiveAt = schedule.waivePerOrderFeeAtOrAbove, total >= waiveAt {
            orderFee = 0
        }
        result.perOrderFee = orderFee

        if input.sellerLevel == .topRated && input.topRatedPlusListing {
            result.topRatedDiscount = result.finalValueFee * topRatedDiscountPercent / 100
        }

        result.belowStandardFee = total * input.sellerLevel.surchargePercent / 100
        result.internationalFee = input.international ? total * internationalFeePercent / 100 : 0
        result.adFee = total * min(max(0, input.adRatePercent), 100) / 100

        return result
    }

    /// Fees and profit for one order of several identical units.
    /// `soldPrice` and `itemCost` are per unit; shipping and other costs are for the whole order.
    /// eBay applies its fee tiers per item and charges the per-order fee once.
    static func calculateOrder(_ input: FeeInput, quantity: Int) -> FeeBreakdown {
        guard quantity > 1 else { return calculate(input) }
        let count = Double(quantity)

        var unit = input
        unit.shippingCharged /= count
        unit.shippingCost /= count
        unit.otherCosts /= count
        let one = calculate(unit)

        var order = FeeBreakdown()
        order.itemPrice = one.itemPrice * count
        order.shippingCharged = one.shippingCharged * count
        order.salesTax = one.salesTax * count
        order.totalSale = one.totalSale * count
        order.finalValueFee = one.finalValueFee * count
        order.topRatedDiscount = one.topRatedDiscount * count
        order.belowStandardFee = one.belowStandardFee * count
        order.internationalFee = one.internationalFee * count
        order.adFee = one.adFee * count
        order.costs = one.costs * count
        // Zero on a single unit means the category waives it (or nothing was sold).
        order.perOrderFee = one.perOrderFee == 0 ? 0 : perOrderFee(totalSale: order.totalSale)
        return order
    }

    /// Lowest sold price (shipping and costs unchanged) where profit reaches `targetProfit`.
    /// Returns nil when no price can reach it (e.g. fees at or above 100%).
    static func price(forProfit targetProfit: Double = 0, input: FeeInput) -> Double? {
        func profit(at price: Double) -> Double {
            var copy = input
            copy.soldPrice = price
            return calculate(copy).profit
        }

        if profit(at: 0) >= targetProfit { return 0 }

        var low = 0.0
        var high = max(10, (input.itemCost + input.shippingCost + input.otherCosts + max(0, targetProfit)) * 2)
        var expansions = 0
        while profit(at: high) < targetProfit {
            low = high
            high *= 2
            expansions += 1
            if expansions > 40 { return nil }
        }

        for _ in 0..<60 {
            let mid = (low + high) / 2
            if profit(at: mid) >= targetProfit { high = mid } else { low = mid }
        }
        return (high * 100).rounded(.up) / 100
    }
}
