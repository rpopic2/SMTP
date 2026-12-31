import SwiftUI

struct ContentView: View {
    @Environment(CommuteStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("apiKey") private var apiKey = ""
    @State private var trains: [UUID: [Train]] = [:]
    @State private var problem: String?
    @State private var editing: Editing?

    var body: some View {
        @Bindable var store = store
        ScrollView {
            VStack(spacing: 24) {
                header
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    let timeline = Timeline(commute: store.commute, trains: trains, now: context.date)
                    VStack(spacing: 24) {
                        NextStepCard(commute: $store.commute, timeline: timeline, now: context.date)
                        if apiKey.isEmpty {
                            Button("Add your API key to see live trains") { editing = .apiKey }
                        } else if let problem {
                            Text(verbatim: problem).font(.footnote).foregroundStyle(.red)
                        }
                        JourneyLine(commute: store.commute, timeline: timeline) { editing = $0 }
                    }
                }
                if store.commute.stamps.isEmpty {
                    Button("Add transfer", systemImage: "plus") {
                        store.commute.trip.rides.append(Ride())
                    }
                }
            }
            .padding(20)
        }
        .sheet(item: $editing) { editing in
            EditorSheet(editing: editing, commute: $store.commute)
        }
        .task(id: request) { await keepUpdating(request) }
    }

    private var header: some View {
        @Bindable var store = store
        return HStack(spacing: 16) {
            if store.commute.stamps.isEmpty {
                Picker("Direction", selection: $store.commute.goingHome) {
                    Text("To work").tag(false)
                    Text("To home").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            } else {
                Button("Undo", systemImage: "arrow.uturn.backward") { store.commute.stamps.removeLast() }
                Spacer()
            }
            Button("API key", systemImage: "key") { editing = .apiKey }
                .labelStyle(.iconOnly)
        }
    }

    /// What to ask the feed for. A change starts over at once, so it holds no walking or ride times.
    private nonisolated struct Request: Equatable {
        var isActive: Bool
        var apiKey: String
        /// Boarding and exit of the rides still to catch.
        var stops: [[String?]]
    }

    private var ridesToCatch: ArraySlice<Ride> {
        store.commute.trip.rides.dropFirst(max(0, store.commute.stamps.count - 1))
    }

    private var request: Request {
        Request(isActive: scenePhase == .active, apiKey: apiKey, stops: ridesToCatch.map { [$0.boarding, $0.exit] })
    }

    /// Asks every 30 seconds while the app is on screen.
    private func keepUpdating(_ request: Request) async {
        guard request.isActive else { return }
        // A trip that was never ended.
        if let last = store.commute.stamps.last, last.timeIntervalSinceNow < -3 * 60 * 60 {
            store.commute.stamps = []
        }
        // One question answers for all lines at a transfer station.
        let names = Set(ridesToCatch.filter { $0.exit != nil }.compactMap { Subway.shared.station($0.boarding)?.name })
        guard !request.apiKey.isEmpty, !names.isEmpty else { return }
        while !Task.isCancelled {
            do {
                var arrivals: [Arrival] = []
                for name in names {
                    arrivals += try await SubwayAPI.arrivals(at: name, key: request.apiKey)
                }
                for ride in ridesToCatch {
                    trains[ride.id] = Arrival.trains(for: ride, among: arrivals, subway: .shared)
                }
                problem = nil
            } catch {
                if Task.isCancelled { return }
                problem = error.localizedDescription
            }
            try? await Task.sleep(for: .seconds(30))
        }
    }
}

#Preview {
    ContentView()
        .environment(CommuteStore(defaults: UserDefaults(suiteName: "preview")!))
}
