import SwiftUI
import SwiftData
import MapKit

struct TripDetailView: View {
    let trip: Trip

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var showEditor = false
    @State private var confirmDelete = false
    @State private var deleteOnDisappear = false

    var body: some View {
        let route = trip.route
        List {
            if route.count > 1 {
                Section {
                    RouteMap(points: route)
                        .frame(height: 260)
                        .listRowInsets(EdgeInsets())
                }
            }

            Section {
                LabeledContent("Date", value: trip.date.formatted(date: .long, time: .shortened))
                if let end = trip.endDate {
                    LabeledContent("Duration") {
                        Text(Duration.seconds(end.timeIntervalSince(trip.date))
                            .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated)))
                    }
                }
                LabeledContent("Miles", value: trip.miles.formatted(.number.precision(.fractionLength(0...2))))
                LabeledContent("Rate", value: trip.rate.rateText + " / mi")
                LabeledContent("Deduction") {
                    Text(trip.deduction.currency).bold()
                }
                LabeledContent("Recorded", value: trip.isTracked ? "GPS" : "Manual")
            }

            Section("Purpose") {
                Text(trip.purpose.isEmpty ? "—" : trip.purpose)
            }

            if !trip.startLocation.isEmpty || !trip.endLocation.isEmpty {
                Section("Route") {
                    LabeledContent("From", value: trip.startLocation.isEmpty ? "—" : trip.startLocation)
                    LabeledContent("To", value: trip.endLocation.isEmpty ? "—" : trip.endLocation)
                }
            }

            if !trip.notes.isEmpty {
                Section("Notes") {
                    Text(trip.notes)
                }
            }

            Section {
                Button("Delete Trip", role: .destructive) { confirmDelete = true }
            }
        }
        .navigationTitle(trip.date.formatted(date: .abbreviated, time: .omitted))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Edit") { showEditor = true }
        }
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                TripEditorView(mode: .edit(trip))
            }
        }
        .confirmationDialog("Delete this trip?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                // Leave the screen first; the trip is deleted once this view is gone.
                deleteOnDisappear = true
                dismiss()
            }
        }
        .onDisappear {
            if deleteOnDisappear {
                context.delete(trip)
                try? context.save()
            }
        }
    }
}

struct RouteMap: View {
    let points: [RoutePoint]

    var body: some View {
        let coordinates = points.map { $0.coordinate }
        Map(initialPosition: .automatic) {
            MapPolyline(coordinates: coordinates)
                .stroke(.blue, lineWidth: 4)
            if let first = coordinates.first {
                Marker("Start", systemImage: "flag", coordinate: first)
                    .tint(.green)
            }
            if let last = coordinates.last {
                Marker("End", systemImage: "flag.checkered", coordinate: last)
                    .tint(.red)
            }
        }
    }
}
