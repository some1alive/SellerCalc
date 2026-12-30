import SwiftUI
import MapKit
import UIKit

struct LiveTripView: View {
    @Environment(LocationTracker.self) private var tracker
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @State private var position: MapCameraPosition = .userLocation(followsHeading: false, fallback: .automatic)
    @State private var pendingTrip: TrackedTrip?
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Map(position: $position) {
                    UserAnnotation()
                    if tracker.route.count > 1 {
                        MapPolyline(coordinates: tracker.route)
                            .stroke(.blue, lineWidth: 5)
                    }
                }
                .mapControls {
                    MapUserLocationButton()
                    MapCompass()
                }

                controls
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Hide") { dismiss() }
                }
            }
            .confirmationDialog("Discard this trip?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Discard Trip", role: .destructive) {
                    tracker.discard()
                    dismiss()
                }
            } message: {
                Text("The miles recorded so far will not be saved.")
            }
            .sheet(item: $pendingTrip) { trip in
                NavigationStack {
                    TripEditorView(mode: .tracked(trip)) {
                        dismiss()
                    }
                }
                .interactiveDismissDisabled()
            }
        }
    }

    private var title: String {
        switch tracker.state {
        case .tracking: return "Tracking Trip"
        case .paused: return "Trip Paused"
        case .idle: return "GPS Trip"
        }
    }

    private var controls: some View {
        VStack(spacing: 16) {
            if let message = tracker.errorMessage {
                VStack(spacing: 8) {
                    Label(message, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.orange)
                    if tracker.isDenied, let url = URL(string: UIApplication.openSettingsURLString) {
                        Button("Open Settings") { openURL(url) }
                            .font(.footnote.bold())
                    }
                }
            }

            HStack {
                stat("Distance", tracker.miles.formatted(.number.precision(.fractionLength(2))) + " mi")
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    stat("Elapsed", elapsed(at: context.date))
                }
                stat("Deduction", (tracker.miles * MileageRates.rate(on: .now)).currency)
            }

            if tracker.state == .idle {
                Button {
                    tracker.start()
                } label: {
                    Label("Start Trip", systemImage: "location.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            } else {
                HStack(spacing: 12) {
                    if tracker.state == .tracking {
                        Button {
                            tracker.pause()
                        } label: {
                            Label("Pause", systemImage: "pause.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    } else {
                        Button {
                            tracker.resume()
                        } label: {
                            Label("Resume", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }

                    Button {
                        if let trip = tracker.finish() {
                            pendingTrip = trip
                        } else {
                            dismiss()
                        }
                    } label: {
                        Label("Finish", systemImage: "flag.checkered")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                }
                .controlSize(.large)

                Button("Discard Trip", role: .destructive) {
                    confirmDiscard = true
                }
                .font(.footnote)
            }

            if let accuracy = tracker.gpsAccuracy, tracker.state == .tracking {
                Text("GPS accuracy ±\(Int(accuracy)) m · keeps recording when the app is in the background")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
        .background(.regularMaterial)
    }

    private func elapsed(at now: Date) -> String {
        guard let start = tracker.startDate else { return "0:00:00" }
        let seconds = max(0, now.timeIntervalSince(start))
        return Duration.seconds(seconds).formatted(.time(pattern: .hourMinuteSecond))
    }

    private func stat(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.title3.bold())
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
