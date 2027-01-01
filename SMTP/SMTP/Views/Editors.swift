import SwiftUI

/// The part of the trip whose settings are open.
nonisolated enum Editing: Identifiable {
    case from, to, fromWalk, toWalk, deadline, settings

    var id: Self { self }
}

struct EditorSheet: View {
    let editing: Editing
    @Binding var commute: Commute
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                switch editing {
                case .from:
                    StationPicker(choice: $commute.from.place, other: commute.to.place)
                case .to:
                    StationPicker(choice: $commute.to.place, other: commute.from.place)
                case .fromWalk:
                    WalkEditor(seconds: $commute.from.walk)
                case .toWalk:
                    WalkEditor(seconds: $commute.to.walk)
                case .deadline:
                    DeadlineEditor(arriveBy: $commute.to.arriveBy)
                case .settings:
                    SettingsEditor(speeds: $commute.speeds)
                }
            }
            .navigationTitle(title)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var title: LocalizedStringKey {
        switch editing {
        case .from: "Starting station"
        case .to: "Destination station"
        case .fromWalk: "Walk to the station"
        case .toWalk: "Walk from the station"
        case .deadline: "Arrival time"
        case .settings: "Settings"
        }
    }
}

private struct StationPicker: View {
    @Binding var choice: String?
    /// The other end of the trip, which is left out.
    let other: String?
    @State private var search = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List(Subway.shared.places.filter { $0.id != other && (search.isEmpty || $0.name.contains(search)) }) { place in
            Button {
                choice = place.id
                dismiss()
            } label: {
                HStack(spacing: 6) {
                    Text(verbatim: place.name)
                    Spacer()
                    if place.stations.count == 1 {
                        Text(place.stations[0].line.name).font(.footnote).foregroundStyle(.secondary)
                    }
                    ForEach(place.stations) { station in
                        Circle().fill(station.line.color).frame(width: 14, height: 14)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .searchable(text: $search, prompt: "Station name in Korean")
    }
}

private struct WalkEditor: View {
    @Binding var seconds: Int

    var body: some View {
        Form {
            Section {
                Stepper(value: $seconds, in: 0...3600, step: 15) {
                    Text(verbatim: minutesAndSeconds(seconds)).monospacedDigit()
                }
            } footer: {
                Text("Between the door and the platform, at your normal walk.")
            }
        }
    }
}

private struct DeadlineEditor: View {
    @Binding var arriveBy: Int?

    var body: some View {
        Form {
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
}

private struct SettingsEditor: View {
    @Binding var speeds: Speeds
    @AppStorage("apiKey") private var apiKey = ""

    var body: some View {
        Form {
            Section {
                row(.normal, speed: $speeds.normal)
                row(.fast, speed: $speeds.fast)
                row(.run, speed: $speeds.run)
            } footer: {
                Text("Transfers are timed with these.")
            }
            Section {
                SecureField("Subway API key", text: $apiKey)
                LabeledContent("Requests today") {
                    Text(verbatim: "\(SubwayAPI.sentToday) / 1,000").monospacedDigit()
                }
            } footer: {
                Text("Request a live subway key at data.seoul.go.kr. It stays on this device.")
            }
        }
    }

    private func row(_ pace: Pace, speed: Binding<Double>) -> some View {
        Stepper(value: speed, in: 1...20, step: 0.5) {
            LabeledContent {
                Text(verbatim: String(format: "%.1f km/h", speed.wrappedValue)).monospacedDigit()
            } label: {
                Label(pace.name, systemImage: pace.symbol)
            }
        }
    }
}
