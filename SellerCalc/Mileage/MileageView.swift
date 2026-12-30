import SwiftUI
import SwiftData

struct MileageView: View {
    @Environment(\.modelContext) private var context
    @Environment(LocationTracker.self) private var tracker
    @Query(sort: \Trip.date, order: .reverse) private var trips: [Trip]

    // Observed so totals refresh when the rate changes in Settings.
    @AppStorage(SettingsKey.customMileageRate) private var customRate: Double = 0

    @State private var selectedYear = Calendar.current.component(.year, from: .now)
    @State private var showManualEntry = false
    @State private var showLiveTrip = false

    private var years: [Int] {
        let current = Calendar.current.component(.year, from: .now)
        let tripYears = Set(trips.map { Calendar.current.component(.year, from: $0.date) })
        return Array(tripYears.union([current])).sorted(by: >)
    }

    private var yearTrips: [Trip] {
        trips.filter { Calendar.current.component(.year, from: $0.date) == selectedYear }
    }

    private var monthGroups: [MonthGroup] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: yearTrips) { trip in
            calendar.dateInterval(of: .month, for: trip.date)?.start ?? trip.date
        }
        return grouped
            .map { MonthGroup(month: $0.key, trips: $0.value.sorted { $0.date > $1.date }) }
            .sorted { $0.month > $1.month }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    YearSummary(year: selectedYear, trips: yearTrips)
                    trackButton
                }

                ForEach(monthGroups) { group in
                    Section {
                        ForEach(group.trips) { trip in
                            NavigationLink(value: trip) {
                                TripRow(trip: trip)
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                context.delete(group.trips[index])
                            }
                            try? context.save()
                        }
                    } header: {
                        HStack {
                            Text(group.month, format: .dateTime.month(.wide))
                            Spacer()
                            Text(group.totalMiles.milesText)
                        }
                    }
                }

                if yearTrips.isEmpty {
                    Section {
                        ContentUnavailableView("No trips in \(String(selectedYear))",
                                               systemImage: "car",
                                               description: Text("Start a GPS trip or tap + to log miles manually."))
                    }
                }
            }
            .navigationTitle("Mileage")
            .navigationDestination(for: Trip.self) { trip in
                TripDetailView(trip: trip)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Menu {
                        Picker("Year", selection: $selectedYear) {
                            ForEach(years, id: \.self) { year in
                                Text(String(year)).tag(year)
                            }
                        }
                    } label: {
                        Label(String(selectedYear), systemImage: "calendar")
                            .labelStyle(.titleAndIcon)
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    ShareLink(item: CSVDocument(text: MileageCSV.make(yearTrips), fileName: "mileage-\(String(selectedYear)).csv"),
                              preview: SharePreview("Mileage log \(String(selectedYear))")) {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .disabled(yearTrips.isEmpty)

                    Button {
                        showManualEntry = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showManualEntry) {
                NavigationStack {
                    TripEditorView(mode: .manual)
                }
            }
            .fullScreenCover(isPresented: $showLiveTrip) {
                LiveTripView()
            }
        }
    }

    @ViewBuilder
    private var trackButton: some View {
        if tracker.isActive {
            Button {
                showLiveTrip = true
            } label: {
                HStack {
                    Image(systemName: tracker.state == .tracking ? "location.fill" : "pause.circle.fill")
                        .symbolEffect(.pulse, isActive: tracker.state == .tracking)
                    VStack(alignment: .leading) {
                        Text(tracker.state == .tracking ? "Trip in progress" : "Trip paused")
                            .font(.headline)
                        Text(tracker.miles.milesText)
                            .font(.subheadline)
                            .monospacedDigit()
                    }
                    Spacer()
                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
            .tint(tracker.state == .tracking ? .green : .orange)
        } else {
            Button {
                tracker.start()
                showLiveTrip = true
            } label: {
                Label("Start GPS Trip", systemImage: "location.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
        }
    }
}

private struct MonthGroup: Identifiable {
    let month: Date
    let trips: [Trip]
    var id: Date { month }
    var totalMiles: Double { trips.reduce(0) { $0 + $1.miles } }
}

private struct YearSummary: View {
    let year: Int
    let trips: [Trip]

    var body: some View {
        let miles = trips.reduce(0) { $0 + $1.miles }
        let deduction = trips.reduce(0) { $0 + $1.deduction }
        HStack {
            stat("\(String(year)) miles", miles.formatted(.number.precision(.fractionLength(1))))
            Divider()
            stat("Deduction", deduction.formatted(.currency(code: "USD").precision(.fractionLength(0))))
            Divider()
            stat("Trips", "\(trips.count)")
        }
        .padding(.vertical, 6)
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title2.bold())
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct TripRow: View {
    let trip: Trip

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: trip.isTracked ? "location.fill" : "pencil")
                .foregroundStyle(trip.isTracked ? Color.blue : Color.secondary)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 2) {
                Text(trip.title)
                    .lineLimit(1)
                Text("\(trip.date.formatted(date: .abbreviated, time: .omitted)) · \(trip.purpose)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(trip.miles.milesText)
                    .monospacedDigit()
                Text(trip.deduction.currency)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }
}
