import SwiftUI
import SwiftData

@main
struct SellerCalcApp: App {
    @State private var tracker = LocationTracker()
    @State private var calculator = CalculatorModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(tracker)
                .environment(calculator)
        }
        .modelContainer(for: [Trip.self, InventoryItem.self, Sale.self, Expense.self])
    }
}

struct ContentView: View {
    @Environment(LocationTracker.self) private var tracker

    var body: some View {
        TabView {
            CalculatorView()
                .tabItem { Label("Fees", systemImage: "dollarsign.circle") }

            InventoryView()
                .tabItem { Label("Inventory", systemImage: "shippingbox") }

            ExpensesView()
                .tabItem { Label("Expenses", systemImage: "receipt") }

            MileageView()
                .tabItem { Label("Mileage", systemImage: "car") }
                .badge(tracker.isActive ? Text("●") : nil)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}
