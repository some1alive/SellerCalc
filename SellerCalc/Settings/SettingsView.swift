import SwiftUI

struct SettingsView: View {
    @Environment(CalculatorModel.self) private var calculator

    @AppStorage(SettingsKey.defaultStore) private var defaultStore: StoreType = .noStore
    @AppStorage(SettingsKey.defaultSellerLevel) private var defaultSellerLevel: SellerLevel = .aboveStandard
    @AppStorage(SettingsKey.defaultTopRatedPlus) private var defaultTopRatedPlus = true
    @AppStorage(SettingsKey.defaultTaxPercent) private var defaultTaxPercent: Double = 0
    @AppStorage(SettingsKey.defaultAdRate) private var defaultAdRate: Double = 0
    @AppStorage(SettingsKey.defaultCategory) private var defaultCategoryID = CategoryCatalog.defaultCategory.id
    @AppStorage(SettingsKey.customMileageRate) private var customMileageRate: Double = 0

    @State private var appliedDefaults = false

    private var defaultCategory: Binding<FeeCategory> {
        Binding(
            get: { CategoryCatalog.category(id: defaultCategoryID) },
            set: { defaultCategoryID = $0.id }
        )
    }

    private var usesCustomRate: Binding<Bool> {
        Binding(
            get: { customMileageRate > 0 },
            set: { isOn in
                customMileageRate = isOn ? MileageRates.irsRate(on: .now) : 0
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                calculatorDefaults
                mileageSection
                storeCostsSection
                aboutSection
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { dismissKeyboard() }
                }
            }
        }
    }

    private var calculatorDefaults: some View {
        Section {
            Picker("Store", selection: $defaultStore) {
                ForEach(StoreType.allCases) { store in
                    Text(store.title).tag(store)
                }
            }
            Picker("Seller level", selection: $defaultSellerLevel) {
                ForEach(SellerLevel.allCases) { level in
                    Text(level.title).tag(level)
                }
            }
            if defaultSellerLevel == .topRated {
                Toggle("Top Rated Plus listings", isOn: $defaultTopRatedPlus)
            }
            NavigationLink {
                CategoryPickerView(selection: defaultCategory, storeType: defaultStore)
            } label: {
                LabeledContent("Category") {
                    Text(CategoryCatalog.category(id: defaultCategoryID).displayName)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(2)
                }
            }
            NumberField(title: "Buyer sales tax", value: $defaultTaxPercent, suffix: "%")
            NumberField(title: "Promoted ad rate", value: $defaultAdRate, suffix: "%")

            Button(appliedDefaults ? "Applied ✓" : "Apply to Calculator Now") {
                calculator.reset()
                appliedDefaults = true
            }
        } header: {
            Text("Selling defaults")
        } footer: {
            Text("Used for inventory and sales, and whenever you tap Clear in the calculator. Average US combined sales tax is roughly 7–9%; it doesn't reduce your profit but eBay charges its fee on it.")
        }
        .onChange(of: defaultStore) { _, _ in appliedDefaults = false }
        .onChange(of: defaultSellerLevel) { _, _ in appliedDefaults = false }
        .onChange(of: defaultTaxPercent) { _, _ in appliedDefaults = false }
        .onChange(of: defaultCategoryID) { _, _ in appliedDefaults = false }
        .onChange(of: defaultAdRate) { _, _ in appliedDefaults = false }
    }

    private var mileageSection: some View {
        Section {
            Toggle("Use a custom rate", isOn: usesCustomRate)
            if customMileageRate > 0 {
                NumberField(title: "Custom rate", value: $customMileageRate, prefix: "$", suffix: "/mi")
            }
            ForEach(Array(MileageRates.schedule.reversed())) { rate in
                LabeledContent("IRS from \(rate.start.formatted(date: .abbreviated, time: .omitted))",
                               value: rate.dollarsPerMile.rateText + " / mi")
            }
        } header: {
            Text("Mileage rate")
        } footer: {
            Text("By default each trip uses the IRS standard business rate in effect on its date. For 2026 that's 72.5¢ through June 30 and 76¢ from July 1. Keep a log of date, miles and business purpose for every trip.")
        }
    }

    private var storeCostsSection: some View {
        Section {
            ForEach(StoreType.allCases.filter { $0 != .noStore }) { store in
                StorePriceRow(store: store)
            }
        } header: {
            Text("eBay Store subscriptions")
        } footer: {
            Text("Starter pays the same final value fees as no Store. Basic and up get the lower Store rates shown in the category list.")
        }
    }

    private var aboutSection: some View {
        Section {
            Link("eBay selling fees (no Store)",
                 destination: URL(string: "https://www.ebay.com/help/selling/fees-credits-invoices/selling-fees?id=4822")!)
            Link("eBay Store selling fees",
                 destination: URL(string: "https://www.ebay.com/help/selling/fees-credits-invoices/store-selling-fees?id=4809")!)
            Link("IRS standard mileage rates",
                 destination: URL(string: "https://www.irs.gov/tax-professionals/standard-mileage-rates")!)
        } header: {
            Text("About")
        } footer: {
            Text("Fee data verified \(CategoryCatalog.lastVerified). Estimates only — not tax or financial advice.")
        }
    }
}

private struct StorePriceRow: View {
    let store: StoreType

    var body: some View {
        let price = store.subscription
        LabeledContent(store.title) {
            VStack(alignment: .trailing) {
                if let monthly = price.monthly {
                    Text("\(monthly.currency)/mo monthly")
                }
                if let yearly = price.yearly {
                    Text("\(yearly.currency)/mo yearly").foregroundStyle(.secondary)
                }
            }
            .font(.caption)
        }
    }
}
