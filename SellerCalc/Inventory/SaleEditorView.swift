import SwiftUI
import SwiftData

struct SaleEditorView: View {
    enum Mode {
        case new(InventoryItem)
        case edit(Sale)
    }

    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var input: FeeInput
    @State private var quantity: Int
    @State private var date: Date
    @State private var confirmDelete = false

    private let itemName: String
    private let photoData: Data?
    /// Most units this sale can hold. nil when the item was deleted.
    private let available: Int?

    init(mode: Mode, defaults: FeeInput) {
        self.mode = mode
        switch mode {
        case .new(let item):
            _input = State(initialValue: item.input(defaults: defaults))
            _quantity = State(initialValue: 1)
            _date = State(initialValue: Date())
            itemName = item.name
            photoData = item.photoData
            available = item.remaining
        case .edit(let sale):
            _input = State(initialValue: sale.input)
            _quantity = State(initialValue: sale.quantity)
            _date = State(initialValue: sale.date)
            itemName = sale.itemName
            photoData = sale.item?.photoData
            available = sale.item.map { $0.remaining + sale.quantity }
        }
    }

    private var isEditing: Bool {
        if case .edit = mode { return true }
        return false
    }

    private var tooMany: Bool { quantity > available ?? .max }
    private var canSave: Bool { quantity >= 1 && !tooMany && input.soldPrice > 0 }

    var body: some View {
        let result = FeeCalculator.calculateOrder(input, quantity: quantity)
        Form {
            Section {
                HStack(spacing: 12) {
                    ItemThumbnail(data: photoData)
                    Text(itemName).font(.headline)
                }
                QuantityField(title: "Quantity sold", value: $quantity, range: 1...max(1, available ?? 99_999))
                NumberField(title: "Sold price each", value: $input.soldPrice, prefix: "$")
                DatePicker("Date sold", selection: $date, displayedComponents: .date)
            } footer: {
                if let available {
                    Text(tooMany ? "Only \(available) in stock." : "\(available - max(0, quantity)) left after this sale.")
                        .foregroundStyle(tooMany ? Color.red : Color.secondary)
                }
            }

            Section {
                NumberField(title: "Shipping cost", value: $input.shippingCost, prefix: "$")
                NumberField(title: "Shipping buyer paid", value: $input.shippingCharged, prefix: "$")
                NumberField(title: "Supplies & other", value: $input.otherCosts, prefix: "$")
            } header: {
                Text("Whole order")
            } footer: {
                Text("If units sold in separate orders, record each order as its own sale. Don't add supplies here if you log them under Expenses.")
            }

            feeOptions

            Section("Result") {
                AmountRow(title: "Buyer paid (excl. tax)", amount: result.revenue, style: .info)
                AmountRow(title: "eBay fees", amount: result.totalFees)
                AmountRow(title: "Item cost", amount: input.itemCost * Double(max(0, quantity)))
                AmountRow(title: "Shipping & other", amount: input.shippingCost + input.otherCosts)
                HStack {
                    Text("Profit").bold()
                    Spacer()
                    ProfitText(amount: result.profit).bold()
                }
                if let margin = result.margin {
                    LabeledContent("Margin", value: margin.ratioPercent)
                }
            }

            if isEditing {
                Section {
                    Button("Delete Sale", role: .destructive) { confirmDelete = true }
                } footer: {
                    if available != nil { Text("Deleting puts the units back in stock.") }
                }
            }
        }
        .navigationTitle(isEditing ? "Edit Sale" : "Record Sale")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }.disabled(!canSave)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { dismissKeyboard() }
            }
        }
        .confirmationDialog("Delete this sale?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { deleteSale() }
        }
    }

    private var feeOptions: some View {
        Section {
            NavigationLink {
                CategoryPickerView(selection: $input.category, storeType: input.storeType)
            } label: {
                LabeledContent("Category") {
                    Text(input.category.displayName)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(2)
                }
            }
            NumberField(title: "Buyer sales tax", value: $input.salesTaxPercent, suffix: "%")
            NumberField(title: "Promoted ad rate", value: $input.adRatePercent, suffix: "%")
            Toggle("International buyer", isOn: $input.international)
        } header: {
            Text("eBay fees")
        } footer: {
            Text(isEditing
                 ? "Uses the store and seller level from when you recorded this sale: \(input.storeType.title), \(input.sellerLevel.title)."
                 : "Uses your Settings: \(input.storeType.title), \(input.sellerLevel.title).")
        }
    }

    private func save() {
        switch mode {
        case .new(let item):
            let sale = Sale(input: input, quantity: quantity, date: date, itemName: item.name)
            context.insert(sale)
            sale.item = item
        case .edit(let sale):
            if sale.input == input && sale.quantity == quantity {
                sale.date = date // keep the fees as first recorded
            } else {
                sale.apply(input: input, quantity: quantity, date: date)
            }
        }
        try? context.save()
        dismiss()
    }

    private func deleteSale() {
        guard case .edit(let sale) = mode else { return }
        context.delete(sale)
        try? context.save()
        dismiss()
    }
}

struct SaleRow: View {
    let sale: Sale
    var showsPhoto = true

    var body: some View {
        HStack(spacing: 12) {
            if showsPhoto { ItemThumbnail(data: sale.item?.photoData, size: 44) }
            VStack(alignment: .leading, spacing: 2) {
                Text(showsPhoto ? sale.itemName : sale.date.formatted(date: .abbreviated, time: .omitted))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                ProfitText(amount: sale.profit)
                Text("\(sale.revenue.currency) sale")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .contentShape(Rectangle())
    }

    private var subtitle: String {
        let units = "\(sale.quantity) × \(sale.unitPrice.currency)"
        return showsPhoto ? "\(sale.date.formatted(date: .abbreviated, time: .omitted)) · \(units)" : units
    }
}
