import SwiftUI
import SwiftData

struct InventoryView: View {
    private enum Tab: String, CaseIterable {
        case stock = "In Stock", soldOut = "Sold Out", sales = "Sales"
    }

    @Query(sort: \InventoryItem.purchaseDate, order: .reverse) private var items: [InventoryItem]
    @Query(sort: \Sale.date, order: .reverse) private var sales: [Sale]
    private var defaults = SellingDefaults()

    @State private var tab: Tab = .stock
    @State private var search = ""
    @State private var draft: ItemDraft?
    @State private var sellingItem: InventoryItem?
    @State private var editingSale: Sale?
    @State private var selectedYear = Calendar.current.component(.year, from: .now)

    private var shownItems: [InventoryItem] {
        items.filter { item in
            (tab == .stock ? item.remaining > 0 : item.remaining == 0)
                && (search.isEmpty
                    || item.name.localizedCaseInsensitiveContains(search)
                    || item.notes.localizedCaseInsensitiveContains(search))
        }
    }

    private var yearSales: [Sale] {
        sales.filter { Calendar.current.component(.year, from: $0.date) == selectedYear }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("Show", selection: $tab) {
                        ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }

                if tab == .sales {
                    SalesList(allSales: sales, year: $selectedYear, search: search) { editingSale = $0 }
                } else {
                    stockList
                }
            }
            .navigationTitle("Inventory")
            .searchable(text: $search, prompt: "Search items")
            .navigationDestination(for: InventoryItem.self) { ItemDetailView(item: $0) }
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ShareLink(item: export, preview: SharePreview(export.fileName)) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(tab == .sales ? yearSales.isEmpty : items.isEmpty)

                    Button { draft = ItemDraft(input: defaults.input) } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Add Item")
                }
            }
            .sheet(item: $draft) { draft in
                NavigationStack { ItemEditorView(mode: .new(draft)) }
            }
            .sheet(item: $editingSale) { sale in
                NavigationStack { SaleEditorView(mode: .edit(sale), defaults: defaults.input) }
            }
            .sheet(item: $sellingItem) { item in
                NavigationStack { SaleEditorView(mode: .new(item), defaults: defaults.input) }
            }
        }
    }

    private var export: CSVDocument {
        tab == .sales
            ? CSVDocument(text: InventoryCSV.sales(yearSales), fileName: "sales-\(String(selectedYear)).csv")
            : CSVDocument(text: InventoryCSV.items(items), fileName: "inventory.csv")
    }

    @ViewBuilder
    private var stockList: some View {
        let shown = shownItems
        if tab == .stock && !shown.isEmpty && search.isEmpty {
            Section { StockSummary(items: shown, defaults: defaults.input) }
        }
        Section {
            ForEach(shown) { item in
                NavigationLink(value: item) {
                    ItemRow(item: item, defaults: defaults.input)
                }
                .swipeActions(edge: .leading) {
                    if item.remaining > 0 {
                        Button("Sold") { sellingItem = item }.tint(.green)
                    }
                }
            }
            if shown.isEmpty {
                if !search.isEmpty {
                    ContentUnavailableView.search(text: search)
                } else if tab == .stock {
                    ContentUnavailableView("Nothing in stock", systemImage: "shippingbox",
                                           description: Text("Tap + to add an item with its cost, price and photo."))
                } else {
                    ContentUnavailableView("Nothing sold out", systemImage: "checkmark.circle",
                                           description: Text("Items move here when the last one sells."))
                }
            }
        } footer: {
            if tab == .stock && !shown.isEmpty {
                Text("Swipe right on an item to record a sale.")
            }
        }
    }
}

private struct ItemRow: View {
    let item: InventoryItem
    let defaults: FeeInput

    var body: some View {
        HStack(spacing: 12) {
            ItemThumbnail(data: item.photoData)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name).lineLimit(1)
                Text(item.remaining > 0 ? "\(item.remaining) in stock · cost \(item.unitCost.currency)" : "\(item.quantitySold) sold")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if item.remaining == 0 {
                    ProfitText(amount: item.sales.reduce(0) { $0 + $1.profit })
                    Text("profit").font(.caption).foregroundStyle(.secondary)
                } else if item.listPrice > 0 {
                    Text(item.listPrice.currency).monospacedDigit()
                    HStack(spacing: 3) {
                        ProfitText(amount: FeeCalculator.calculate(item.input(defaults: defaults)).profit)
                        Text("each").foregroundStyle(.secondary)
                    }
                    .font(.caption)
                }
            }
        }
    }
}

private struct StockSummary: View {
    let items: [InventoryItem]
    let defaults: FeeInput

    var body: some View {
        let units = items.reduce(0) { $0 + $1.remaining }
        let cost = items.reduce(0) { $0 + $1.stockCost }
        let profit = items.filter { $0.listPrice > 0 }.reduce(0.0) { total, item in
            total + FeeCalculator.calculate(item.input(defaults: defaults)).profit * Double(item.remaining)
        }
        StatRow(stats: [("Units", "\(units)"), ("Cost", cost.wholeDollars), ("Expected profit", profit.wholeDollars)])
    }
}

/// Three headline numbers side by side.
struct StatRow: View {
    let stats: [(title: String, value: String)]

    var body: some View {
        HStack {
            ForEach(Array(stats.enumerated()), id: \.offset) { index, stat in
                if index > 0 { Divider() }
                VStack(spacing: 2) {
                    Text(stat.value)
                        .font(.title2.bold())
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(stat.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 6)
    }
}
