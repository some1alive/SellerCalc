import Foundation
import SwiftData

@Model
final class Expense {
    var date: Date = Date()
    var merchant: String = ""
    var amount: Double = 0
    var deductible: Double = 0
    var categoryRaw: String = "other"
    var notes: String = ""
    @Attribute(.externalStorage) var receiptData: Data?
    var receiptIsPDF: Bool = false
    /// Filled in automatically from a batch and not yet checked by the user.
    var needsReview: Bool = false

    init(draft: ExpenseDraft, needsReview: Bool = false) {
        apply(draft)
        self.needsReview = needsReview
    }

    var category: ExpenseCategory { ExpenseCategory(rawValue: categoryRaw) ?? .other }

    var title: String { merchant.isEmpty ? category.title : merchant }

    var receipt: ReceiptFile? {
        receiptData.map { ReceiptFile(data: $0, isPDF: receiptIsPDF) }
    }

    func apply(_ draft: ExpenseDraft) {
        date = draft.date
        merchant = draft.merchant.trimmingCharacters(in: .whitespaces)
        amount = draft.amount
        deductible = min(draft.deductible, draft.amount)
        categoryRaw = draft.category.rawValue
        notes = draft.notes
        receiptData = draft.receipt?.data
        receiptIsPDF = draft.receipt?.isPDF ?? false
    }
}

struct ExpenseDraft: Identifiable {
    let id = UUID()
    var date = Date()
    var merchant = ""
    var amount = 0.0
    var deductible = 0.0
    var category: ExpenseCategory = .shippingSupplies
    var notes = ""
    var receipt: ReceiptFile?
    var wasScanned = false

    init() {}

    init(scan: ReceiptScan, receipt: ReceiptFile) {
        self.receipt = receipt
        wasScanned = true
        date = scan.date ?? Date()
        merchant = scan.merchant
        amount = scan.total ?? 0
        category = scan.category
        deductible = category.suggestedDeduction(for: amount)
    }

    init(expense: Expense) {
        date = expense.date
        merchant = expense.merchant
        amount = expense.amount
        deductible = expense.deductible
        category = expense.category
        notes = expense.notes
        receipt = expense.receipt
    }
}

enum ExpenseCSV {
    static func make(_ expenses: [Expense]) -> String {
        var lines = ["Date,Store,Category,Schedule C Line,Amount ($),Deductible ($),Receipt,Notes"]
        for expense in expenses.sorted(by: { $0.date < $1.date }) {
            lines.append(CSV.row([CSV.day(expense.date), expense.merchant, expense.category.title,
                                  expense.category.scheduleCLine, CSV.money(expense.amount),
                                  CSV.money(expense.deductible), expense.receiptData == nil ? "No" : "Yes",
                                  expense.notes]))
        }
        lines.append(CSV.row(["", "TOTAL", "", "", CSV.money(expenses.reduce(0) { $0 + $1.amount }),
                              CSV.money(expenses.reduce(0) { $0 + $1.deductible }), "", ""]))
        return lines.joined(separator: "\n") + "\n"
    }
}
