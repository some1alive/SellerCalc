import SwiftUI
import SwiftData
import PhotosUI

/// Starting values for a new item.
struct ItemDraft: Identifiable {
    let id = UUID()
    var name = ""
    var category: FeeCategory
    var quantity = 1
    var unitCost = 0.0
    var listPrice = 0.0
    var shippingCharged = 0.0
    var shippingCost = 0.0
    var purchaseDate = Date()
    var notes = ""
    var photoData: Data?

    /// From the fee calculator.
    init(input: FeeInput) {
        category = input.category
        unitCost = input.itemCost
        listPrice = input.soldPrice
        shippingCharged = input.shippingCharged
        shippingCost = input.shippingCost
    }

    init(item: InventoryItem) {
        name = item.name
        category = item.category
        quantity = item.quantity
        unitCost = item.unitCost
        listPrice = item.listPrice
        shippingCharged = item.shippingCharged
        shippingCost = item.shippingCost
        purchaseDate = item.purchaseDate
        notes = item.notes
        photoData = item.photoData
    }

    /// The same product bought again: a new batch with its own cost and quantity.
    static func newBatch(of item: InventoryItem) -> ItemDraft {
        var draft = ItemDraft(item: item)
        draft.quantity = 1
        draft.purchaseDate = Date()
        return draft
    }
}

struct ItemEditorView: View {
    enum Mode {
        case new(ItemDraft)
        case edit(InventoryItem)
    }

    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    private var defaults = SellingDefaults()

    @State private var draft: ItemDraft
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var showCamera = false

    init(mode: Mode) {
        self.mode = mode
        switch mode {
        case .new(let draft): _draft = State(initialValue: draft)
        case .edit(let item): _draft = State(initialValue: ItemDraft(item: item))
        }
    }

    private var existing: InventoryItem? {
        if case .edit(let item) = mode { return item }
        return nil
    }

    private var minimumQuantity: Int { max(1, existing?.quantitySold ?? 0) }

    private var canSave: Bool {
        !draft.name.trimmingCharacters(in: .whitespaces).isEmpty && draft.quantity >= minimumQuantity
    }

    private var feeInput: FeeInput {
        var input = defaults.input
        input.category = draft.category
        input.soldPrice = draft.listPrice
        input.shippingCharged = draft.shippingCharged
        input.itemCost = draft.unitCost
        input.shippingCost = draft.shippingCost
        return input
    }

    var body: some View {
        Form {
            itemSection
            numbersSection
            ItemProfitSection(input: feeInput, quantity: draft.quantity)
            Section("Details") {
                DatePicker("Purchased", selection: $draft.purchaseDate, displayedComponents: .date)
                TextField("Notes (where you bought it, condition…)", text: $draft.notes, axis: .vertical)
                    .lineLimit(1...5)
            }
        }
        .navigationTitle(existing == nil ? "Add Item" : "Edit Item")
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
        .onChange(of: pickedPhoto) { _, picked in
            guard let picked else { return }
            Task {
                if let data = try? await picked.loadTransferable(type: Data.self) {
                    draft.photoData = ImageTools.thumbnail(data) ?? draft.photoData
                }
                pickedPhoto = nil
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { draft.photoData = ImageTools.thumbnail($0) ?? draft.photoData }
                .ignoresSafeArea()
        }
    }

    private var itemSection: some View {
        Section {
            HStack(spacing: 14) {
                ItemThumbnail(data: draft.photoData, size: 72)
                VStack(alignment: .leading, spacing: 10) {
                    PhotosPicker(selection: $pickedPhoto, matching: .images) {
                        Label(draft.photoData == nil ? "Choose Photo" : "Change Photo", systemImage: "photo")
                    }
                    if CameraPicker.isAvailable {
                        Button { showCamera = true } label: { Label("Take Photo", systemImage: "camera") }
                    }
                    if draft.photoData != nil {
                        Button(role: .destructive) { draft.photoData = nil } label: {
                            Label("Remove", systemImage: "trash")
                        }
                    }
                }
                .buttonStyle(.borderless)
                .font(.subheadline)
            }
            TextField("Item name", text: $draft.name)
            NavigationLink {
                CategoryPickerView(selection: $draft.category, storeType: feeInput.storeType)
            } label: {
                LabeledContent("Category") {
                    Text(draft.category.displayName)
                        .multilineTextAlignment(.trailing)
                        .lineLimit(2)
                }
            }
        }
    }

    private var numbersSection: some View {
        Section {
            QuantityField(title: "Quantity", value: $draft.quantity, range: minimumQuantity...99_999)
            NumberField(title: "Cost each", value: $draft.unitCost, prefix: "$")
            NumberField(title: "Sale price each", value: $draft.listPrice, prefix: "$")
            NumberField(title: "Shipping cost", value: $draft.shippingCost, prefix: "$")
            NumberField(title: "Shipping buyer pays", value: $draft.shippingCharged, prefix: "$")
        } header: {
            Text("Cost and price")
        } footer: {
            if draft.quantity < minimumQuantity {
                Text("Quantity can't be less than \(minimumQuantity).")
                    .foregroundStyle(.red)
            } else if existing?.quantitySold ?? 0 > 0 {
                Text("Quantity is the total you bought, including \(existing?.quantitySold ?? 0) already sold. Changing the cost also updates the profit on those sales.")
            } else {
                Text("Shipping is per order. Leave “buyer pays” at 0 for free shipping.")
            }
        }
    }

    private func save() {
        let name = draft.name.trimmingCharacters(in: .whitespaces)
        let item = existing ?? InventoryItem(name: name)
        if existing == nil { context.insert(item) }

        item.name = name
        item.categoryID = draft.category.id
        item.quantity = draft.quantity
        item.unitCost = draft.unitCost
        item.listPrice = draft.listPrice
        item.shippingCharged = draft.shippingCharged
        item.shippingCost = draft.shippingCost
        item.purchaseDate = draft.purchaseDate
        item.notes = draft.notes
        item.photoData = draft.photoData
        for sale in item.sales {
            sale.itemName = name
            sale.unitCost = draft.unitCost
        }

        try? context.save()
        dismiss()
    }
}

/// Expected fees and profit at the item's sale price.
struct ItemProfitSection: View {
    let input: FeeInput
    /// Units to total up, each sold in its own order.
    let quantity: Int

    var body: some View {
        let result = FeeCalculator.calculate(input)
        Section {
            if input.soldPrice > 0 {
                AmountRow(title: "eBay fees", amount: result.totalFees)
                HStack {
                    Text("Profit each").bold()
                    Spacer()
                    ProfitText(amount: result.profit).bold()
                }
                if quantity > 1 {
                    HStack {
                        Text("Profit on all \(quantity)")
                        Spacer()
                        ProfitText(amount: result.profit * Double(quantity))
                    }
                }
                if let margin = result.margin {
                    LabeledContent("Margin", value: margin.ratioPercent)
                }
            }
            if let breakEven = FeeCalculator.price(forProfit: 0, input: input) {
                LabeledContent("Break-even price", value: breakEven.currency)
            }
        } header: {
            Text("Expected profit")
        } footer: {
            Text("Uses your Settings: \(input.storeType.title), \(input.sellerLevel.title).")
        }
    }
}

struct ProfitText: View {
    let amount: Double

    var body: some View {
        Text(amount.currency)
            .monospacedDigit()
            .foregroundStyle(amount >= 0 ? Color.green : Color.red)
    }
}
