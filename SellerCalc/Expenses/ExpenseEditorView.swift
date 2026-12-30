import SwiftUI
import SwiftData

struct ExpenseEditorView: View {
    enum Mode {
        case new(ExpenseDraft)
        case edit(Expense)
    }

    let mode: Mode

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var draft: ExpenseDraft
    /// True once the user types their own deductible amount.
    @State private var customDeductible: Bool
    @State private var source: ReceiptSource?
    @State private var isReading = false
    @State private var showReceipt = false
    @State private var confirmDelete = false

    init(mode: Mode) {
        self.mode = mode
        let draft: ExpenseDraft
        switch mode {
        case .new(let value): draft = value
        case .edit(let expense): draft = ExpenseDraft(expense: expense)
        }
        _draft = State(initialValue: draft)
        _customDeductible = State(initialValue: draft.deductible != draft.category.suggestedDeduction(for: draft.amount))
    }

    private var existing: Expense? {
        if case .edit(let expense) = mode { return expense }
        return nil
    }

    private var suggested: Double { draft.category.suggestedDeduction(for: draft.amount) }

    private var amount: Binding<Double> {
        Binding(get: { draft.amount }, set: {
            draft.amount = $0
            if !customDeductible { draft.deductible = suggested }
        })
    }

    private var deductible: Binding<Double> {
        Binding(get: { draft.deductible }, set: {
            draft.deductible = $0
            customDeductible = $0 != suggested
        })
    }

    private var category: Binding<ExpenseCategory> {
        Binding(get: { draft.category }, set: {
            draft.category = $0
            useSuggestion()
        })
    }

    var body: some View {
        Form {
            receiptSection
            Section {
                TextField("Store or payee", text: $draft.merchant)
                NumberField(title: "Amount", value: amount, prefix: "$")
                DatePicker("Date", selection: $draft.date, displayedComponents: .date)
            } footer: {
                if draft.wasScanned && draft.amount == 0 {
                    Text("Couldn't find the total on this receipt. Please type it in.")
                        .foregroundStyle(.orange)
                } else if draft.wasScanned {
                    Text("Filled in from your receipt. Check it before saving.")
                }
            }

            Section {
                Picker("Category", selection: category) {
                    ForEach(ExpenseCategory.allCases) { category in
                        Label(category.title, systemImage: category.symbol).tag(category)
                    }
                }
                .pickerStyle(.navigationLink)
                NumberField(title: "Amount to deduct", value: deductible, prefix: "$")
                if customDeductible {
                    Button("Use suggested \(suggested.currency)") { useSuggestion() }
                }
            } header: {
                Text("Tax deduction")
            } footer: {
                VStack(alignment: .leading, spacing: 6) {
                    if draft.deductible > draft.amount {
                        Text("The deduction can't be more than the amount.").foregroundStyle(.red)
                    }
                    if let note = draft.category.note { Text(note) }
                    Text("If part of the receipt was personal, lower the amount to deduct.")
                }
            }

            Section("Notes") {
                TextField("What it was for", text: $draft.notes, axis: .vertical)
                    .lineLimit(1...5)
            }

            if existing != nil {
                Section {
                    Button("Delete Expense", role: .destructive) { confirmDelete = true }
                }
            }
        }
        .navigationTitle(existing == nil ? "Add Expense" : "Edit Expense")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(draft.amount <= 0 || draft.deductible > draft.amount || isReading)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { dismissKeyboard() }
            }
        }
        .receiptPicker(source: $source, allowsMultiple: false) { files in
            if let file = files.first { attach(file) }
        }
        .sheet(isPresented: $showReceipt) {
            if let receipt = draft.receipt { ReceiptViewer(receipt: receipt) }
        }
        .confirmationDialog("Delete this expense?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) { deleteExpense() }
        }
    }

    private var receiptSection: some View {
        Section("Receipt") {
            if draft.receipt != nil {
                Button { showReceipt = true } label: { Label("View Receipt", systemImage: "doc.text.magnifyingglass") }
            }
            if isReading {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Reading receipt…").foregroundStyle(.secondary)
                }
            } else {
                Menu {
                    ReceiptSourceButtons(source: $source)
                    if draft.receipt != nil {
                        Button(role: .destructive) { draft.receipt = nil } label: {
                            Label("Remove Receipt", systemImage: "trash")
                        }
                    }
                } label: {
                    Label(draft.receipt == nil ? "Add Receipt" : "Replace Receipt", systemImage: "plus.viewfinder")
                }
            }
        }
    }

    private func useSuggestion() {
        draft.deductible = suggested
        customDeductible = false
    }

    /// Attaches a receipt. Its details fill the form only when no amount has been entered yet.
    private func attach(_ file: ReceiptFile) {
        draft.receipt = file
        guard draft.amount == 0 else { return }
        isReading = true
        Task {
            let scan = await ReceiptReader.read(file)
            isReading = false
            guard draft.amount == 0 else { return }
            let old = draft
            draft = ExpenseDraft(scan: scan, receipt: file)
            draft.notes = old.notes
            if !old.merchant.isEmpty { draft.merchant = old.merchant }
            customDeductible = false
        }
    }

    private func save() {
        if let existing {
            existing.apply(draft)
            existing.needsReview = false
        } else {
            context.insert(Expense(draft: draft))
        }
        try? context.save()
        dismiss()
    }

    private func deleteExpense() {
        guard let existing else { return }
        context.delete(existing)
        try? context.save()
        dismiss()
    }
}
