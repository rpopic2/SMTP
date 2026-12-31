import SwiftUI

struct ContentView: View {
    @Environment(CommuteStore.self) private var store
    @State private var goingHome = false

    var body: some View {
        @Bindable var store = store
        let trip = goingHome ? $store.commute.toHome : $store.commute.toWork

        NavigationStack {
            List {
                Picker("Direction", selection: $goingHome) {
                    Text("To work").tag(false)
                    Text("To home").tag(true)
                }
                .pickerStyle(.segmented)

                Section("Trip") {
                    ForEach(trip.wrappedValue.rides) { ride in
                        LabeledContent {
                            if ride.boarding.isEmpty || ride.exit.isEmpty {
                                Text("Not set up")
                            } else {
                                Text(verbatim: "\(ride.boarding) → \(ride.exit)")
                            }
                        } label: {
                            Text(ride.line.name)
                        }
                    }
                }

                Section {
                    NavigationLink("Trip setup") {
                        TripSetupView(trip: trip)
                    }
                    NavigationLink("Walking pace") {
                        PaceView(trip: trip)
                    }
                }
            }
            .navigationTitle("SMTP")
        }
    }
}

#Preview {
    ContentView()
        .environment(CommuteStore(defaults: UserDefaults(suiteName: "preview")!))
}
