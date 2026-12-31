import Foundation

/// A walk to a platform, then a ride.
nonisolated struct Leg: Equatable {
    /// Seconds at a normal walk.
    var walk: Int
    var ride: Run
}

/// A way to finish the trip from where you are.
nonisolated struct Route: Equatable {
    /// The ride you're on or just left, up to where to get off.
    var current: Commute.Boarding?
    var legs: [Leg]

    /// Every ride still to come starts here.
    var boardings: [String] { legs.map { $0.ride.stations[0] } }
}

nonisolated extension Subway {
    /// How long to expect to wait for a train nobody can see yet.
    static let usualWait = 240

    /// The quickest ways to finish the trip by the usual times, the best one first. The live
    /// trains decide between them, so there are only a few and none is far behind.
    func routes(for commute: Commute, now: Date) -> [Route] {
        guard let best = quickest(for: commute, now: now, avoiding: nil) else { return [] }
        var found = [best]
        // The best way around each platform it uses.
        for platform in best.route.boardings {
            if let other = quickest(for: commute, now: now, avoiding: platform),
               !found.contains(where: { $0.route == other.route }), other.seconds < best.seconds + 900 {
                found.append(other)
            }
        }
        return found.sorted { $0.seconds < $1.seconds }.prefix(3).map(\.route)
    }

    private typealias Found = (seconds: Int, route: Route)

    /// Looks at all trips with one ride, then two, and so on, keeping the quickest way to each station.
    private func quickest(for commute: Commute, now: Date, avoiding platform: String?) -> Found? {
        guard let from = place(commute.from.place), let to = place(commute.to.place) else { return nil }
        var best: Found?
        /// The quickest way onto each platform, with the walk that ends there.
        var platforms: [String: (seconds: Int, walk: Int, route: Route)] = [:]
        /// The quickest way off a train at each station.
        var exits: [String: Int] = [:]

        func getOff(at station: String, after seconds: Int, route: @autoclosure () -> Route) {
            guard seconds < exits[station] ?? .max else { return }
            exits[station] = seconds
            let route = route()
            let place = place(station)!
            if place == to {
                if seconds < best?.seconds ?? .max { best = (seconds, route) }
                return
            }
            for other in place.stations where other.id != platform {
                let walk = Int(Double(transferSeconds(from: station, to: other.id)) * Subway.officialSpeed / commute.speeds.normal)
                if seconds + walk < platforms[other.id]?.seconds ?? .max {
                    platforms[other.id] = (seconds + walk, walk, route)
                }
            }
        }

        if let boarding = commute.boarded.last {
            // On a train, or walking from it. Any station still ahead will do.
            let ridden = Int(now.timeIntervalSince(boarding.time))
            let last = boarding.ride.stations.count - 1
            for index in 1...last where index == last || boarding.ride.seconds[index] > ridden {
                let current = Commute.Boarding(ride: boarding.ride.part(0...index), time: boarding.time)
                getOff(at: boarding.ride.stations[index], after: boarding.ride.seconds[index] - ridden,
                       route: Route(current: current, legs: []))
            }
        } else {
            for station in from.stations where station.id != platform {
                platforms[station.id] = (0, commute.from.walk, Route(current: nil, legs: []))
            }
        }

        while !platforms.isEmpty {
            let starts = platforms
            platforms = [:]
            for line in routes {
                /// The platform this train was best boarded at.
                var on: (index: Int, seconds: Int)?
                for (index, station) in line.stations.enumerated() {
                    if let on {
                        let start = starts[line.stations[on.index]]!
                        getOff(at: station, after: on.seconds + line.seconds[index] - line.seconds[on.index],
                               route: Route(current: start.route.current, legs: start.route.legs
                                   + [Leg(walk: start.walk, ride: line.part(on.index...index))]))
                    }
                    if let start = starts[station] {
                        let seconds = start.seconds + Subway.usualWait
                        if on.map({ seconds < $0.seconds + line.seconds[index] - line.seconds[$0.index] }) ?? true {
                            on = (index, seconds)
                        }
                    }
                }
            }
        }
        return best
    }
}
