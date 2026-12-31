import Foundation

/// Where you are on a route.
nonisolated struct Position: Equatable {
    /// Counts all rides of the trip, from the first one you got on.
    var ride: Int
    /// Since the train left with you. `nil` on the platform before that.
    var seconds: Int?
}

nonisolated extension Commute {
    /// All rides of the trip, the ones that are over first.
    func rides(on route: Route) -> [Run] {
        boarded.dropLast().map(\.ride) + [route.current?.ride].compactMap(\.self) + route.legs.map(\.ride)
    }

    /// The position a location on the route stands for. `nil` when no station is within 200 m.
    func position(latitude: Double, longitude: Double, on route: Route, subway: Subway) -> Position? {
        let rides = rides(on: route)
        var nearest = (meters: 200.0, position: Position?.none)
        for (index, ride) in rides.enumerated() {
            for (stop, station) in ride.stations.enumerated() {
                // Where you change trains, you're at the end of the ride before.
                if index > 0, stop == 0 { continue }
                // Being at the destination doesn't start a trip, or one that's over would start again.
                if left == nil, index == rides.count - 1, stop == ride.stations.count - 1 { continue }
                let meters = subway.station(station).meters(latitude: latitude, longitude: longitude)
                if meters < nearest.meters {
                    nearest = (meters, Position(ride: index, seconds: stop == 0 ? nil : ride.seconds[stop]))
                }
            }
        }
        return nearest.position
    }

    /// Whether a tap must have been forgotten if you're at `position`.
    func isBehind(_ position: Position, now: Date) -> Bool {
        guard left != nil else { return true }
        guard let last = boarded.last else { return position.seconds != nil }
        if position.ride != boarded.count - 1 { return position.ride >= boarded.count }
        // A train that is a little early isn't a forgotten tap.
        return TimeInterval(position.seconds ?? 0) > now.timeIntervalSince(last.time) + 60
    }

    /// Puts you at `position`. Everything before it is done, at the usual times without waiting.
    mutating func move(to position: Position, on route: Route, subway: Subway, now: Date) {
        var done = Array(rides(on: route).prefix(position.ride + 1))
        if position.ride == boarded.count - 1, position.seconds ?? 0 < done[position.ride].seconds.last! {
            // Still on this train, so you can also stay on longer than planned.
            done[position.ride] = boarded[position.ride].ride
        }
        var time = now - TimeInterval(position.seconds ?? 0)
        var boardings: [Boarding] = []
        for (index, ride) in done.enumerated().reversed() {
            boardings.insert(Boarding(ride: ride, time: time), at: 0)
            if index == 0 {
                time -= TimeInterval(from.walk)
            } else {
                let before = done[index - 1]
                time -= TimeInterval(before.seconds.last! + subway.transferSeconds(
                    from: before.stations.last!, to: ride.stations[0], speed: speeds.normal))
            }
        }
        if position.seconds == nil { boardings.removeLast() }
        left = time
        boarded = boardings
    }
}
