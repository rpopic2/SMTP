import CoreLocation
import SwiftUI

struct ContentView: View {
    @Environment(CommuteStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("apiKey") private var apiKey = ""
    /// The best way found last.
    @State private var route: Route?
    @State private var trains: [Run: [Moment]] = [:]
    @State private var problem: String?
    @State private var editing: Editing?
    /// Off once you correct your place yourself, until the app is opened again.
    @State private var followsLocation = true

    var body: some View {
        @Bindable var store = store
        ScrollView {
            VStack(spacing: 24) {
                HStack {
                    if store.commute.left == nil {
                        Button("Reverse", systemImage: "arrow.up.arrow.down") { store.commute.reverse() }
                    } else {
                        Button("Undo", systemImage: "arrow.uturn.backward", action: undo)
                    }
                    Spacer()
                    Button("Settings", systemImage: "gearshape") { editing = .settings }
                        .labelStyle(.iconOnly)
                }
                if apiKey.isEmpty {
                    Button("Add your API key to see live trains") { editing = .settings }
                } else if let problem {
                    Text(verbatim: problem).font(.footnote).foregroundStyle(.red)
                }
                if let route {
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        let timeline = Timeline(route: route, commute: store.commute, trains: trains, now: context.date)
                        VStack(spacing: 24) {
                            NextStepCard(hasLeft: store.commute.left != nil, route: route, timeline: timeline,
                                         now: context.date, advance: advance)
                            JourneyLine(commute: store.commute, route: route, timeline: timeline,
                                        now: context.date, move: move) { editing = $0 }
                        }
                    }
                } else {
                    EmptyLine(commute: store.commute) { editing = $0 }
                }
            }
            .padding(20)
        }
        .refreshable {
            // In its own task, because redrawing the screen can cancel the one from the pull.
            await Task { await update() }.value
        }
        .sheet(item: $editing) { editing in
            EditorSheet(editing: editing, commute: $store.commute)
        }
        .task(id: request) { await keepUpdating() }
        .task(id: canFollowLocation) { await followLocation() }
        .onChange(of: scenePhase) {
            if scenePhase == .background { followsLocation = true }
        }
    }

    private func advance() {
        if store.commute.left == nil {
            store.commute.left = .now
        } else if let leg = route?.legs.first {
            store.commute.boarded.append(Commute.Boarding(ride: leg.ride, time: .now))
        } else {
            store.commute.boarded = []
            store.commute.left = nil
            followsLocation = false
        }
    }

    private func undo() {
        followsLocation = false
        if store.commute.boarded.popLast() == nil {
            store.commute.left = nil
        }
    }

    private func move(to position: Position) {
        guard let route else { return }
        followsLocation = false
        store.commute.move(to: position, on: route, subway: .shared, now: .now)
    }

    private var canFollowLocation: Bool {
        scenePhase == .active && followsLocation && route != nil
    }

    /// Makes up for forgotten taps. It only moves you forward, because underground a location can be late.
    private func followLocation() async {
        guard canFollowLocation else { return }
        do {
            for try await update in Locator.updates() {
                guard let route, let location = update.location, location.timestamp.timeIntervalSinceNow > -60,
                      (0...200).contains(location.horizontalAccuracy),
                      let position = store.commute.position(
                          latitude: location.coordinate.latitude, longitude: location.coordinate.longitude,
                          on: route, subway: .shared),
                      store.commute.isBehind(position, now: .now) else { continue }
                store.commute.move(to: position, on: route, subway: .shared, now: .now)
            }
        } catch {
            // Without a location, the buttons still work.
        }
    }

    /// What decides the route, apart from time and the live trains. A change starts over at once.
    private nonisolated struct Request: Equatable {
        var isActive: Bool
        var apiKey: String
        var places: [String?]
        var left: Date?
        var boarded: [Date]
    }

    private var request: Request {
        let commute = store.commute
        return Request(isActive: scenePhase == .active, apiKey: apiKey, places: [commute.from.place, commute.to.place],
                       left: commute.left, boarded: commute.boarded.map(\.time))
    }

    /// Looks for the best way again every 30 seconds while the app is on screen.
    private func keepUpdating() async {
        guard scenePhase == .active else { return }
        // A trip that was never ended.
        if let last = store.commute.boarded.last?.time ?? store.commute.left, last.timeIntervalSinceNow < -3 * 60 * 60 {
            store.commute.boarded = []
            store.commute.left = nil
        }
        while !Task.isCancelled {
            await update()
            try? await Task.sleep(for: .seconds(30))
        }
    }

    /// Finds the best way with the trains known now, then asks for the live ones and looks again.
    private func update() async {
        let routes = findRoutes()
        choose(from: routes)
        guard !apiKey.isEmpty else { return }
        do {
            // One question answers for all lines at a station.
            var arrivals: [Arrival] = []
            for name in Set(routes.flatMap(\.boardings).map { Subway.shared.station($0).name }) {
                arrivals += try await SubwayAPI.arrivals(at: name, key: apiKey)
            }
            trains = [:]
            for leg in routes.flatMap(\.legs) {
                trains[leg.ride] = Arrival.trains(for: leg.ride, among: arrivals, subway: .shared)
            }
            problem = nil
        } catch {
            if Task.isCancelled { return }
            problem = error.localizedDescription
        }
        // Again, because you may have tapped something meanwhile.
        choose(from: findRoutes())
    }

    private func findRoutes() -> [Route] {
        // Once it's time to get off, you did, even if the ride was planned to go further.
        if let current = route?.current, let last = store.commute.boarded.last, current.time == last.time,
           current.time + TimeInterval(current.ride.seconds.last!) <= .now {
            store.commute.boarded[store.commute.boarded.count - 1] = current
        }
        return Subway.shared.routes(for: store.commute, now: .now)
    }

    /// Takes the route that arrives first with the trains known now.
    private func choose(from routes: [Route]) {
        let now = Date.now
        route = routes.min {
            Timeline(route: $0, commute: store.commute, trains: trains, now: now).arrival.time
                < Timeline(route: $1, commute: store.commute, trains: trains, now: now).arrival.time
        }
    }
}

#Preview {
    ContentView()
        .environment(CommuteStore(defaults: UserDefaults(suiteName: "preview")!))
}
