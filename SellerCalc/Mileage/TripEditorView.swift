import SwiftUI
import SwiftData

struct TripEditorView: View {
    enum Mode {
        case manual
        case tracked(TrackedTrip)
        case edit(Trip)
    }

    let mode: Mode
    /// Called after saving or discarding instead of dismissing this sheet
    /// (used by the live trip screen to close itself and this sheet together).
    var onFinish: (() -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var date: Date
    @State private var miles: Double
    @State private var useOdometer = false
    @State private var odometerStart: Double = 0
    @State private var odometerEnd: Double = 0
    @State private var roundTrip = false
    @State private var purpose: String
    @State private var startLocation: String
    @State private var endLocation: String
    @State private var notes: String
    @State private var confirmDiscard = false

    init(mode: Mode, onFinish: (() -> Void)? = nil) {
        self.mode = mode
        self.onFinish = onFinish

        var date = Date()
        var miles = 0.0
        var purpose = TripPurpose.presets[0]
        var start = ""
        var end = ""
        var notes = ""

        switch mode {
        case .manual:
            break
        case .tracked(let trip):
            date = trip.start
            miles = (trip.miles * 100).rounded() / 100
        case .edit(let trip):
            date = trip.date
            miles = trip.miles
            purpose = trip.purpose
            start = trip.startLocation
            end = trip.endLocation
            notes = trip.notes
        }

        _date = State(initialValue: date)
        _miles = State(initialValue: miles)
        _purpose = State(initialValue: purpose)
        _startLocation = State(initialValue: start)
        _endLocation = State(initialValue: end)
        _notes = State(initialValue: notes)
    }

    private var isTracked: Bool {
        if case .tracked = mode { return true }
        return false
    }

    private var isManual: Bool {
        if case .manual = mode { return true }
        return false
    }

    private var totalMiles: Double {
        let base = (isManual && useOdometer) ? max(0, odometerEnd - odometerStart) : miles
        return isManual && roundTrip ? base * 2 : base
    }

    private var navigationTitle: String {
        switch mode {
        case .manual: return "Add Trip"
        case .tracked: return "Save Trip"
        case .edit: return "Edit Trip"
        }
    }

    var body: some View {
        Form {
            distanceSection

            Section("Purpose") {
                HStack {
                    TextField("Business purpose", text: $purpose)
                    Menu {
                        ForEach(TripPurpose.presets, id: \.self) { preset in
                            Button(preset) { purpose = preset }
                        }
                    } label: {
                        Image(systemName: "list.bullet.circle")
                            .imageScale(.large)
                    }
                }
            }

            Section("Route") {
                TextField("From", text: $startLocation)
                TextField("To", text: $endLocation)
            }

            Section("Notes") {
                TextField("Stores visited, items picked up…", text: $notes, axis: .vertical)
                    .lineLimit(2...6)
            }

            Section {
                LabeledContent("Rate", value: MileageRates.rate(on: date).rateText + " / mi")
                LabeledContent("Deduction") {
                    Text((totalMiles * MileageRates.rate(on: date)).currency)
                        .bold()
                        .monospacedDigit()
                }
            } footer: {
                Text("Uses the IRS standard business rate for the trip date unless you set a custom rate in Settings.")
            }
        }
        .navigationTitle(navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if isTracked {
                    Button("Discard", role: .destructive) { confirmDiscard = true }
                } else {
                    Button("Cancel") { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .disabled(totalMiles <= 0)
            }
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { dismissKeyboard() }
            }
        }
        .confirmationDialog("Discard this trip?", isPresented: $confirmDiscard, titleVisibility: .visible) {
            Button("Discard Trip", role: .destructive) { close() }
        }
        .task {
            await fillLocationsFromRoute()
        }
    }

    @ViewBuilder
    private var distanceSection: some View {
        Section {
            DatePicker("Date", selection: $date)

            if isManual {
                Toggle("Use odometer readings", isOn: $useOdometer)
                if useOdometer {
                    NumberField(title: "Odometer start", value: $odometerStart)
                    NumberField(title: "Odometer end", value: $odometerEnd)
                } else {
                    NumberField(title: "Miles", value: $miles, suffix: "mi")
                }
                Toggle("Round trip (×2)", isOn: $roundTrip)
                LabeledContent("Total") {
                    Text(totalMiles.milesText).monospacedDigit()
                }
            } else {
                NumberField(title: "Miles", value: $miles, suffix: "mi")
            }
        } header: {
            Text("Distance")
        } footer: {
            if isTracked {
                Text("Recorded by GPS. You can adjust the miles before saving.")
            }
        }
    }

    private func fillLocationsFromRoute() async {
        guard case .tracked(let trip) = mode else { return }
        if startLocation.isEmpty, let first = trip.route.first {
            startLocation = await Geocoder.label(for: first) ?? ""
        }
        if endLocation.isEmpty, let last = trip.route.last {
            endLocation = await Geocoder.label(for: last) ?? ""
        }
    }

    private func save() {
        let finalMiles = (totalMiles * 100).rounded() / 100
        let cleanPurpose = purpose.trimmingCharacters(in: .whitespaces)

        switch mode {
        case .manual:
            context.insert(Trip(date: date,
                                miles: finalMiles,
                                purpose: cleanPurpose,
                                startLocation: startLocation,
                                endLocation: endLocation,
                                notes: notes,
                                isTracked: false))
        case .tracked(let trip):
            context.insert(Trip(date: date,
                                endDate: trip.end,
                                miles: finalMiles,
                                purpose: cleanPurpose,
                                startLocation: startLocation,
                                endLocation: endLocation,
                                notes: notes,
                                isTracked: true,
                                route: trip.route))
        case .edit(let trip):
            trip.date = date
            trip.miles = finalMiles
            trip.purpose = cleanPurpose
            trip.startLocation = startLocation
            trip.endLocation = endLocation
            trip.notes = notes
        }

        try? context.save()
        close()
    }

    private func close() {
        if let onFinish {
            onFinish()
        } else {
            dismiss()
        }
    }
}
