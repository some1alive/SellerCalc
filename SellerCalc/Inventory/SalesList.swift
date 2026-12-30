import SwiftUI
import SwiftData

/// Sales for one year with the year's profit after expenses and mileage.
struct SalesList: View {
    let allSales: [Sale]
    @Binding var year: Int
    let search: String
    let onSelect: (Sale) -> Void

    @Environment(\.modelContext) private var context
    @Query private var expenses: [Expense]
    @Query private var trips: [Trip]
    @AppStorage(SettingsKey.customMileageRate) private var customRate: Double = 0

    private func isInYear(_ date: Date) -> Bool {
        Calendar.current.component(.year, from: date) == year
    }

    private var years: [Int] {
        let dates = allSales.map(\.date) + expenses.map(\.date) + trips.map(\.date)
        let all = Set(dates.map { Calendar.current.component(.year, from: $0) })
        return all.union([year, Calendar.current.component(.year, from: .now)]).sorted(by: >)
    }

    var body: some View {
        let yearSales = allSales.filter { isInYear($0.date) }
        let shown = yearSales.filter { search.isEmpty || $0.itemName.localizedCaseInsensitiveContains(search) }

        yearSection(yearSales)
        Section("Sales") {
            ForEach(shown) { sale in
                Button { onSelect(sale) } label: { SaleRow(sale: sale) }
                    .buttonStyle(.plain)
            }
            .onDelete { offsets in
                for index in offsets { context.delete(shown[index]) }
                try? context.save()
            }
            if shown.isEmpty {
                ContentUnavailableView("No sales in \(String(year))", systemImage: "dollarsign.circle",
                                       description: Text("Open an item in stock and tap Record Sale."))
            }
        }
    }

    private func yearSection(_ sales: [Sale]) -> some View {
        let revenue = sales.reduce(0) { $0 + $1.revenue }
        let profit = sales.reduce(0) { $0 + $1.profit }
        let deductible = expenses.filter { isInYear($0.date) }.reduce(0) { $0 + $1.deductible }
        let mileage = trips.filter { isInYear($0.date) }.reduce(0) { $0 + $1.deduction }
        return Section {
            Picker("Year", selection: $year) {
                ForEach(years, id: \.self) { Text(String($0)).tag($0) }
            }
            AmountRow(title: "Sales", amount: revenue, style: .info)
            HStack {
                Text("Profit from sales")
                Spacer()
                ProfitText(amount: profit)
            }
            AmountRow(title: "Deductible expenses", amount: deductible)
            AmountRow(title: "Mileage deduction", amount: mileage)
            HStack {
                Text("Profit after deductions").bold()
                Spacer()
                ProfitText(amount: profit - deductible - mileage).bold()
            }
        } footer: {
            Text("Item cost, eBay fees and shipping are already taken out of profit from sales. An estimate, not tax advice.")
        }
    }
}
