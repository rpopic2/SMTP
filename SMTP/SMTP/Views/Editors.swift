import SwiftUI

/// The part of the trip whose settings are open.
nonisolated enum Editing: Hashable, Identifiable {
    case walkToStation, walkFromStation, deadline, apiKey
    case ride(UUID)
    case transfer(UUID)

    var id: Self { self }
}

struct EditorSheet: View {
    let editing: Editing
    @Binding var commute: Commute
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                switch editing {
                case .walkToStation:
                    PaceEditor(times: $commute.trip.walkToStation)
                case .walkFromStation:
                    PaceEditor(times: $commute.trip.walkFromStation)
                case .transfer(let id):
                    PaceEditor(times: ride(id).transfer)
                case .ride(let id):
                    RideEditor(ride: ride(id))
                    if commute.stamps.isEmpty, commute.trip.rides.count > 1 {
                        Button("Remove this ride", role: .destructive) {
                            dismiss()
                            commute.trip.rides.removeAll { $0.id == id }
                        }
                    }
                case .deadline:
                    DeadlineEditor(arriveBy: $commute.trip.arriveBy)
                case .apiKey:
                    KeyEditor()
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var title: LocalizedStringKey {
        switch editing {
        case .walkToStation, .walkFromStation: "Walk"
        case .transfer: "Transfer"
        case .ride: "Ride"
        case .deadline: "Arrival time"
        case .apiKey: "API key"
        }
    }

    /// Looked up by ID, because the sheet is still on screen while its ride is removed.
    private func ride(_ id: UUID) -> Binding<Ride> {
        Binding(
            get: { commute.trip.rides.first { $0.id == id } ?? Ride() },
            set: { ride in
                if let index = commute.trip.rides.firstIndex(where: { $0.id == id }) { commute.trip.rides[index] = ride }
            }
        )
    }
}

private struct RideEditor: View {
    @Binding var ride: Ride

    private var subway: Subway { .shared }

    var body: some View {
        Section {
            NavigationLink {
                StationPicker(stations: subway.stations, choose: board)
            } label: {
                row("Board at", subway.station(ride.boarding))
            }
            if let boarding = subway.station(ride.boarding) {
                NavigationLink {
                    StationPicker(
                        stations: subway.stations.filter { $0.line == boarding.line && $0 != boarding },
                        choose: getOff
                    )
                } label: {
                    row("Get off at", subway.station(ride.exit))
                }
            }
        }
        Section {
            Stepper("Ride time: \(ride.minutes) min", value: $ride.minutes, in: 1...180)
        } footer: {
            Text("Starts at 2 minutes a station. Change it to what you measure.")
        }
    }

    private func row(_ label: LocalizedStringKey, _ station: Station?) -> some View {
        LabeledContent {
            if let station {
                Text(verbatim: station.shortName)
            } else {
                Text("Choose station")
            }
        } label: {
            Text(label)
        }
    }

    private func board(at station: Station) {
        ride.boarding = station.id
        ride.exit = nil
    }

    private func getOff(at station: Station) {
        ride.exit = station.id
        if let boarding = ride.boarding, let way = subway.path(from: boarding, to: station.id, avoiding: nil) {
            ride.minutes = 2 * (way.count - 1)
        }
    }
}

private struct StationPicker: View {
    let stations: [Station]
    let choose: (Station) -> Void
    @State private var search = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List(stations.filter { search.isEmpty || $0.name.contains(search) }) { station in
            Button {
                choose(station)
                dismiss()
            } label: {
                HStack(spacing: 12) {
                    Circle().fill(station.line.color).frame(width: 14, height: 14)
                    Text(verbatim: station.shortName)
                    Spacer()
                    Text(station.line.name).font(.footnote).foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .searchable(text: $search, prompt: "Station name in Korean")
        .navigationTitle("Choose station")
    }
}

private struct PaceEditor: View {
    @Binding var times: PaceTimes

    var body: some View {
        row(.normal, seconds: $times.normal)
        row(.fast, seconds: $times.fast)
        row(.run, seconds: $times.run)
    }

    private func row(_ pace: Pace, seconds: Binding<Int>) -> some View {
        Stepper(value: seconds, in: 0...3600, step: 15) {
            LabeledContent {
                Text(verbatim: minutesAndSeconds(seconds.wrappedValue)).monospacedDigit()
            } label: {
                Label(pace.name, systemImage: pace.symbol)
            }
        }
    }
}

private struct DeadlineEditor: View {
    @Binding var arriveBy: Int?

    var body: some View {
        Toggle("Arrive by a set time", isOn: Binding(
            get: { arriveBy != nil },
            set: { arriveBy = $0 ? 9 * 60 : nil }
        ))
        if let minutes = arriveBy {
            DatePicker("Arrive by", selection: Binding(
                get: {
                    Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
                },
                set: {
                    let time = Calendar.current.dateComponents([.hour, .minute], from: $0)
                    arriveBy = (time.hour ?? 0) * 60 + (time.minute ?? 0)
                }
            ), displayedComponents: .hourAndMinute)
        }
    }
}

private struct KeyEditor: View {
    @AppStorage("apiKey") private var apiKey = ""

    var body: some View {
        Section {
            SecureField("Subway API key", text: $apiKey)
        } footer: {
            Text("Request a live subway key at data.seoul.go.kr. It stays on this device.")
        }
    }
}
