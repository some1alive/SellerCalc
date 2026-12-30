import SwiftUI

struct CalculatorView: View {
    @Environment(CalculatorModel.self) private var model

    var body: some View {
        NavigationStack {
            CalculatorForm(model: model)
                .navigationTitle("eBay Fees")
                .scrollDismissesKeyboard(.interactively)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Clear") { model.reset() }
                    }
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { dismissKeyboard() }
                    }
                }
                .safeAreaInset(edge: .bottom) {
                    SummaryBar(result: model.result)
                }
        }
    }
}

private struct CalculatorForm: View {
    @Bindable var model: CalculatorModel
    @State private var draft: ItemDraft?

    var body: some View {
        Form {
            saleSection
            listingSection
            costsSection
            FeesSection(model: model, result: model.result)
            ProfitSection(result: model.result)
            pricingSection
            Section {
                Button {
                    draft = ItemDraft(input: model.input)
                } label: {
                    Label("Save to Inventory", systemImage: "shippingbox")
                }
                .disabled(model.input.soldPrice <= 0 && model.input.itemCost <= 0)
            } footer: {
                Text("Estimates based on eBay.com fees as of \(CategoryCatalog.lastVerified). eBay may change fees at any time.")
            }
        }
        .sheet(item: $draft) { draft in
            NavigationStack { ItemEditorView(mode: .new(draft)) }
        }
    }

    private var saleSection: some View {
        Section("Sale") {
            NumberField(title: "Sold price", value: $model.input.soldPrice, prefix: "$")
            NumberField(title: "Shipping charged", value: $model.input.shippingCharged, prefix: "$")
            NumberField(title: "Buyer sales tax", value: $model.input.salesTaxPercent, suffix: "%")
        }
    }

    private var listingSection: some View {
        let schedule = model.input.category.schedule(for: model.input.storeType)
        return Section {
            NavigationLink {
                CategoryPickerView(selection: $model.input.category, storeType: model.input.storeType)
            } label: {
                LabeledContent("Category") {
                    Text(model.input.category.displayName)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(2)
                }
            }

            Picker("Store", selection: $model.input.storeType) {
                ForEach(StoreType.allCases) { store in
                    Text(store.title).tag(store)
                }
            }

            Picker("Seller level", selection: $model.input.sellerLevel) {
                ForEach(SellerLevel.allCases) { level in
                    Text(level.title).tag(level)
                }
            }

            if model.input.sellerLevel == .topRated {
                Toggle("Top Rated Plus listing", isOn: $model.input.topRatedPlusListing)
            }

            NumberField(title: "Promoted ad rate", value: $model.input.adRatePercent, suffix: "%")

            Toggle("International buyer", isOn: $model.input.international)
        } header: {
            Text("Listing")
        } footer: {
            Text("Final value fee: \(schedule.summary), plus $0.30 per order ($0.40 over $10), on the total sale including shipping and tax. International fee is waived when you use eBay International Shipping.")
        }
    }

    private var costsSection: some View {
        Section("Your costs") {
            NumberField(title: "Item cost", value: $model.input.itemCost, prefix: "$")
            NumberField(title: "Shipping label", value: $model.input.shippingCost, prefix: "$")
            NumberField(title: "Supplies & other", value: $model.input.otherCosts, prefix: "$")
        }
    }

    private var pricingSection: some View {
        Section {
            LabeledContent("Break-even sold price") {
                Text(model.breakEvenPrice.map { $0.currency } ?? "—").monospacedDigit()
            }
            NumberField(title: "Target profit", value: $model.targetProfit, prefix: "$")
            if model.targetProfit > 0 {
                LabeledContent("Sell for at least") {
                    Text(model.targetPrice.map { $0.currency } ?? "Not reachable").monospacedDigit()
                }
            }
        } header: {
            Text("Pricing")
        } footer: {
            Text("Keeps your shipping charge and costs the same and solves for the sold price.")
        }
    }
}

private struct FeesSection: View {
    let model: CalculatorModel
    let result: FeeBreakdown

    var body: some View {
        Section {
            AmountRow(title: "Total sale (incl. tax)", amount: result.totalSale, style: .info)
            AmountRow(title: "Final value fee", amount: result.finalValueFee)
            AmountRow(title: "Per-order fee", amount: result.perOrderFee)
            if result.topRatedDiscount > 0 {
                AmountRow(title: "Top Rated discount (10%)", amount: result.topRatedDiscount, style: .credit)
            }
            if result.belowStandardFee > 0 {
                AmountRow(title: "Below Standard (+\(model.input.sellerLevel.surchargePercent.pct))",
                          amount: result.belowStandardFee)
            }
            if result.internationalFee > 0 {
                AmountRow(title: "International (1.65%)", amount: result.internationalFee)
            }
            if result.adFee > 0 {
                AmountRow(title: "Promoted Listings (\(model.input.adRatePercent.pct))", amount: result.adFee)
            }
            totalRow
        } header: {
            Text("eBay fees")
        } footer: {
            if model.input.sellerLevel == .topRated {
                Text("The Top Rated discount needs Top Rated Plus listings (same or 1-day handling and 30-day free returns) and may be credited on your monthly invoice.")
            }
        }
    }

    private var totalRow: some View {
        HStack {
            Text("Total eBay fees").bold()
            Spacer()
            if let share = result.feeShareOfRevenue {
                Text(share.ratioPercent)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text(result.totalFees.currency).bold().monospacedDigit()
        }
    }
}

private struct ProfitSection: View {
    let result: FeeBreakdown

    var body: some View {
        Section("Profit") {
            AmountRow(title: "Buyer paid (excl. tax)", amount: result.revenue, style: .info)
            AmountRow(title: "Payout after fees", amount: result.payout, style: .info)
            AmountRow(title: "Your costs", amount: result.costs)
            HStack {
                Text("Profit").bold()
                Spacer()
                Text(result.profit.currency)
                    .bold()
                    .monospacedDigit()
                    .foregroundStyle(result.profit >= 0 ? Color.green : Color.red)
            }
            if let margin = result.margin {
                LabeledContent("Margin", value: margin.ratioPercent)
            }
            if let roi = result.roi {
                LabeledContent("Return on cost", value: roi.ratioPercent)
            }
        }
    }
}

struct AmountRow: View {
    enum Style { case fee, credit, info }

    let title: String
    let amount: Double
    var style: Style = .fee

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            Text(style == .credit ? "−" + amount.currency : amount.currency)
                .monospacedDigit()
                .foregroundStyle(color)
        }
    }

    private var color: Color {
        switch style {
        case .fee: return .primary
        case .credit: return .green
        case .info: return .secondary
        }
    }
}

private struct SummaryBar: View {
    let result: FeeBreakdown

    var body: some View {
        HStack(spacing: 0) {
            stat("Profit", result.profit.currency, color: result.profit >= 0 ? .green : .red)
            Divider().frame(height: 32)
            stat("eBay fees", result.totalFees.currency, color: .primary)
            Divider().frame(height: 32)
            stat("Margin", result.margin?.ratioPercent ?? "—", color: .primary)
        }
        .padding(.vertical, 10)
        .background(.bar)
    }

    private func stat(_ title: String, _ value: String, color: Color) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity)
    }
}
