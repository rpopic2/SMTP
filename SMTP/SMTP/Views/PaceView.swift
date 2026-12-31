import SwiftUI

struct PaceView: View {
    @Binding var trip: Trip

    var body: some View {
        Form {
            Section("Walk to the first station") {
                PaceRows(times: $trip.walkToStation)
            }

            ForEach($trip.rides) { $ride in
                if ride.id != trip.rides.last?.id {
                    Section {
                        PaceRows(times: $ride.transfer)
                    } header: {
                        if ride.exit.isEmpty {
                            Text("Transfer")
                        } else {
                            Text("Transfer at \(ride.exit)")
                        }
                    }
                }
            }

            Section("Walk from the last station") {
                PaceRows(times: $trip.walkFromStation)
            }
        }
        .navigationTitle("Walking pace")
    }
}

private struct PaceRows: View {
    @Binding var times: PaceTimes

    var body: some View {
        row("Normal", seconds: $times.normal)
        row("Fast", seconds: $times.fast)
        row("Run", seconds: $times.run)
    }

    private func row(_ label: LocalizedStringKey, seconds: Binding<Int>) -> some View {
        Stepper(value: seconds, in: 0...3600, step: 15) {
            LabeledContent {
                Text(Duration.seconds(seconds.wrappedValue), format: .time(pattern: .minuteSecond))
                    .monospacedDigit()
            } label: {
                Text(label)
            }
        }
    }
}
