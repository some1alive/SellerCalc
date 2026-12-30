import SwiftUI
import SwiftData

struct ItemDetailView: View {
    let item: InventoryItem

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    private var defaults = SellingDefaults()

    @State private var showEditor = false
    @State private var showSale = false
    @State private var newBatch: ItemDraft?
    @State private var editingSale: Sale?
    @State private var confirmDelete = false
    @State private var deleteOnDisappear = false

    init(item: InventoryItem) {
        self.item = item
    }

    var body: some View {
        let sales = item.sales.sorted { $0.date > $1.date }
        List {
            header
            stockSection
            if item.remaining > 0 {
                ItemProfitSection(input: item.input(defaults: defaults.input), quantity: item.remaining)
            }
            if !sales.isEmpty {
                Section {
                    ForEach(sales) { sale in
                        Button { editingSale = sale } label: { SaleRow(sale: sale, showsPhoto: false) }
                            .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        for index in offsets { context.delete(sales[index]) }
                        try? context.save()
                    }
                } header: {
                    HStack {
                        Text("Sales")
                        Spacer()
                        Text("\(sales.reduce(0) { $0 + $1.profit }.currency) profit")
                    }
                }
            }
            if !item.notes.isEmpty {
                Section("Notes") { Text(item.notes) }
            }
            Section {
                Button("Buy More (New Batch)") { newBatch = .newBatch(of: item) }
                Button("Delete Item", role: .destructive) { confirmDelete = true }
            } footer: {
                Text("A new batch keeps its own cost, so profit stays right when you pay a different price.")
            }
        }
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Edit") { showEditor = true }
        }
        .sheet(isPresented: $showEditor) {
            NavigationStack { ItemEditorView(mode: .edit(item)) }
        }
        .sheet(isPresented: $showSale) {
            NavigationStack { SaleEditorView(mode: .new(item), defaults: defaults.input) }
        }
        .sheet(item: $newBatch) { draft in
            NavigationStack { ItemEditorView(mode: .new(draft)) }
        }
        .sheet(item: $editingSale) { sale in
            NavigationStack { SaleEditorView(mode: .edit(sale), defaults: defaults.input) }
        }
        .confirmationDialog("Delete this item?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                // Leave the screen first; the item is deleted once this view is gone.
                deleteOnDisappear = true
                dismiss()
            }
        } message: {
            Text(item.sales.isEmpty ? "This can't be undone." : "Its sales stay in your sales history.")
        }
        .onDisappear {
            if deleteOnDisappear {
                context.delete(item)
                try? context.save()
            }
        }
    }

    private var header: some View {
        Section {
            HStack(spacing: 14) {
                ItemThumbnail(data: item.photoData, size: 88)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name).font(.headline)
                    Text(item.category.displayName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Button { showSale = true } label: {
                Label(item.remaining > 0 ? "Record Sale" : "Sold Out", systemImage: "dollarsign.circle")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .disabled(item.remaining == 0)
        }
    }

    private var stockSection: some View {
        Section("Stock") {
            LabeledContent("In stock", value: "\(item.remaining) of \(item.quantity)")
            LabeledContent("Cost each", value: item.unitCost.currency)
            LabeledContent("Cost of stock on hand", value: item.stockCost.currency)
            LabeledContent("Sale price each", value: item.listPrice.currency)
            LabeledContent("Purchased", value: item.purchaseDate.formatted(date: .abbreviated, time: .omitted))
        }
    }
}
