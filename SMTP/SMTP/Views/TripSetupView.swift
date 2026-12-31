import SwiftUI

struct TripSetupView: View {
    @Binding var trip: Trip

    var body: some View {
        Form {
            Section {
                Toggle("Arrive by a set time", isOn: hasDeadline)
                if trip.arriveBy != nil {
                    DatePicker("Arrive by", selection: arrivalDate, displayedComponents: .hourAndMinute)
                }
            }

            ForEach($trip.rides) { $ride in
                Section {
                    Picker("Line", selection: $ride.line) {
                        ForEach(SubwayLine.allCases) { line in
                            Text(line.name).tag(line)
                        }
                    }
                    TextField("Boarding station", text: $ride.boarding)
                    TextField("Direction (next station or terminus)", text: $ride.toward)
                    TextField("Exit station", text: $ride.exit)
                    Stepper("Ride time: \(ride.minutes) min", value: $ride.minutes, in: 1...180)
                    if trip.rides.count > 1 {
                        Button("Remove this ride", role: .destructive) {
                            trip.rides.removeAll { $0.id == ride.id }
                        }
                    }
                } header: {
                    Text("Ride \(number(of: ride))")
                }
            }

            Button("Add transfer") {
                // A transfer starts where the previous ride ended.
                trip.rides.append(Ride(boarding: trip.rides.last?.exit ?? ""))
            }
        }
        .navigationTitle("Trip setup")
    }

    private func number(of ride: Ride) -> Int {
        (trip.rides.firstIndex { $0.id == ride.id } ?? 0) + 1
    }

    private var hasDeadline: Binding<Bool> {
        Binding(
            get: { trip.arriveBy != nil },
            set: { trip.arriveBy = $0 ? 9 * 60 : nil }
        )
    }

    private var arrivalDate: Binding<Date> {
        Binding(
            get: {
                let minutes = trip.arriveBy ?? 0
                return Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
            },
            set: {
                let time = Calendar.current.dateComponents([.hour, .minute], from: $0)
                trip.arriveBy = (time.hour ?? 0) * 60 + (time.minute ?? 0)
            }
        )
    }
}

#Preview {
    @Previewable @State var trip = Trip(arriveBy: 9 * 60)
    NavigationStack {
        TripSetupView(trip: $trip)
    }
}
