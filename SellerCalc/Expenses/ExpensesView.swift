import SwiftUI
import SwiftData

struct ExpensesView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]

    @State private var selectedYear = Calendar.current.component(.year, from: .now)
    @State private var source: ReceiptSource?
    @State private var draft: ExpenseDraft?
    @State private var editing: Expense?
    /// (receipts read, receipts chosen) while a batch is being read.
    @State private var progress: (done: Int, total: Int)?
    @State private var importMessage: String?

    private var years: [Int] {
        let current = Calendar.current.component(.year, from: .now)
        let used = Set(expenses.map { Calendar.current.component(.year, from: $0.date) })
        return used.union([current, selectedYear]).sorted(by: >)
    }

    var body: some View {
        let yearExpenses = expenses.filter { Calendar.current.component(.year, from: $0.date) == selectedYear }
        // Receipts to check are shown whatever their year, since the date itself may have been misread.
        let toReview = expenses.filter(\.needsReview)
        NavigationStack {
            List {
                Section {
                    StatRow(stats: [
                        ("Spent", yearExpenses.reduce(0) { $0 + $1.amount }.wholeDollars),
                        ("To deduct", yearExpenses.reduce(0) { $0 + $1.deductible }.wholeDollars),
                        ("Expenses", "\(yearExpenses.count)"),
                    ])
                    addButton
                }

                if !toReview.isEmpty {
                    Section {
                        rows(toReview)
                    } header: {
                        Text("Check these")
                    } footer: {
                        Text("Filled in from your receipts. Tap each one to confirm it.")
                    }
                }

                if yearExpenses.isEmpty {
                    ContentUnavailableView("No expenses in \(String(selectedYear))", systemImage: "receipt",
                                           description: Text("Add a receipt and the app fills in the store, amount and category."))
                } else {
                    categorySection(yearExpenses)
                    Section("All expenses") { rows(yearExpenses.filter { !$0.needsReview }) }
                }
            }
            .navigationTitle("Expenses")
            .navigationDestination(for: ExpenseCategory.self) { category in
                CategoryExpensesView(category: category, year: selectedYear) { editing = $0 }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Year", selection: $selectedYear) {
                            ForEach(years, id: \.self) { Text(String($0)).tag($0) }
                        }
                    } label: {
                        Label(String(selectedYear), systemImage: "calendar").labelStyle(.titleAndIcon)
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ShareLink(item: CSVDocument(text: ExpenseCSV.make(yearExpenses),
                                                fileName: "expenses-\(String(selectedYear)).csv"),
                              preview: SharePreview("Expenses \(String(selectedYear))")) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(yearExpenses.isEmpty)

                    Button { draft = ExpenseDraft() } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Add Expense by Hand")
                }
            }
            .receiptPicker(source: $source, allowsMultiple: true, onReceipts: importReceipts)
            .sheet(item: $draft) { draft in
                NavigationStack { ExpenseEditorView(mode: .new(draft)) }
            }
            .sheet(item: $editing) { expense in
                NavigationStack { ExpenseEditorView(mode: .edit(expense)) }
            }
            .alert("Receipts", isPresented: Binding(get: { importMessage != nil },
                                                    set: { if !$0 { importMessage = nil } })) {
                Button("OK") {}
            } message: {
                Text(importMessage ?? "")
            }
        }
    }

    @ViewBuilder
    private var addButton: some View {
        if let progress {
            HStack(spacing: 10) {
                ProgressView()
                Text(progress.total == 1 ? "Reading receipt…" : "Reading receipt \(progress.done + 1) of \(progress.total)…")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        } else {
            Menu {
                ReceiptSourceButtons(source: $source)
            } label: {
                Label("Add Receipts", systemImage: "doc.viewfinder")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private func categorySection(_ list: [Expense]) -> some View {
        let groups = Dictionary(grouping: list, by: \.category)
        let used = ExpenseCategory.allCases.filter { groups[$0] != nil }
        return Section("By category") {
            ForEach(used) { category in
                let members = groups[category] ?? []
                NavigationLink(value: category) {
                    HStack {
                        Label(category.title, systemImage: category.symbol)
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(members.reduce(0) { $0 + $1.amount }.currency).monospacedDigit()
                            Text("\(members.reduce(0) { $0 + $1.deductible }.currency) to deduct")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                    }
                }
            }
        }
    }

    private func rows(_ list: [Expense]) -> some View {
        ExpenseRows(expenses: list) { editing = $0 }
    }

    /// One receipt opens for checking before it's saved. Several are saved and listed under "Check these".
    private func importReceipts(_ files: [ReceiptFile]) {
        guard progress == nil else { return }
        guard !files.isEmpty else {
            importMessage = "Couldn't open that file. Try a photo or a PDF."
            return
        }
        progress = (0, files.count)
        Task {
            for (index, file) in files.enumerated() {
                progress = (index, files.count)
                let scan = await ReceiptReader.read(file)
                let result = ExpenseDraft(scan: scan, receipt: file)
                if files.count == 1 {
                    draft = result
                } else {
                    context.insert(Expense(draft: result, needsReview: true))
                    try? context.save()
                }
            }
            progress = nil
        }
    }
}

private struct ExpenseRows: View {
    let expenses: [Expense]
    let onSelect: (Expense) -> Void
    @Environment(\.modelContext) private var context

    var body: some View {
        ForEach(expenses) { expense in
            Button { onSelect(expense) } label: { ExpenseRow(expense: expense) }
                .buttonStyle(.plain)
        }
        .onDelete { offsets in
            for index in offsets { context.delete(expenses[index]) }
            try? context.save()
        }
    }
}

private struct CategoryExpensesView: View {
    let category: ExpenseCategory
    let year: Int
    let onSelect: (Expense) -> Void

    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]

    var body: some View {
        let shown = expenses.filter {
            $0.category == category && Calendar.current.component(.year, from: $0.date) == year
        }
        List {
            Section {
                ExpenseRows(expenses: shown, onSelect: onSelect)
            } footer: {
                if let note = category.note { Text(note) }
            }
        }
        .navigationTitle(category.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct ExpenseRow: View {
    let expense: Expense

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: expense.category.symbol)
                .foregroundStyle(expense.needsReview ? Color.orange : Color.accentColor)
                .frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(expense.title).lineLimit(1)
                    if expense.receiptData != nil {
                        Image(systemName: "paperclip")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("Has receipt")
                    }
                }
                Text("\(expense.date.formatted(date: .abbreviated, time: .omitted)) · \(expense.category.title)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                if expense.amount > 0 {
                    Text(expense.amount.currency).monospacedDigit()
                } else {
                    Text("No total").foregroundStyle(.orange)
                }
                Text("\(expense.deductible.currency) to deduct")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
        .contentShape(Rectangle())
    }
}
