import Foundation

/// A train you catch only by hurrying.
nonisolated struct FasterOption: Equatable {
    var pace: Pace
    var train: Train
}

nonisolated struct RideTimes: Equatable {
    /// The train you catch at a normal walk. `nil` when the feed doesn't show it yet.
    var train: Train?
    var faster: [FasterOption] = []
    var exit: Date?
}

/// What the rest of the trip looks like at a normal walk, and where hurrying helps.
nonisolated struct Timeline: Equatable {
    /// One for each ride. Empty for rides that are over or too far ahead to know.
    var rides: [RideTimes] = []
    var arrival: Date?

    /// - Parameter trains: the trains each ride can use, by ride ID, soonest first.
    init(commute: Commute, trains: [UUID: [Train]], now: Date) {
        let trip = commute.trip
        let current = commute.stamps.count - 2
        // When the next walk starts. Unknown after a ride whose train is unknown.
        var walkStart: Date? = commute.stamps.first ?? now

        /// When a walk ends if the rest of it is done at `pace`.
        func end(of walk: PaceTimes, from start: Date, at pace: Pace) -> Date {
            let walked = max(0, now.timeIntervalSince(start))
            let left = walk.normal > 0 ? max(0, 1 - walked / Double(walk.normal)) : 0
            return max(now, start) + left * Double(walk[pace])
        }

        for (index, ride) in trip.rides.enumerated() {
            var times = RideTimes()
            if index == current {
                times.exit = commute.stamps[index + 1] + TimeInterval(ride.minutes * 60)
                walkStart = times.exit
            } else if index > current, let start = walkStart {
                let walk = trip.walk(toRide: index)
                func train(at pace: Pace) -> Train? {
                    let onPlatform = end(of: walk, from: start, at: pace)
                    return trains[ride.id]?.first { $0.time >= onPlatform }
                }
                times.train = train(at: .normal)
                times.exit = times.train.map { $0.time + TimeInterval(ride.minutes * 60) }
                walkStart = times.exit
                var best = times.train
                for pace in [Pace.fast, .run] {
                    guard let train = train(at: pace), train.time < best?.time ?? .distantFuture else { continue }
                    times.faster.append(FasterOption(pace: pace, train: train))
                    best = train
                }
            }
            rides.append(times)
        }
        arrival = walkStart.map { end(of: trip.walkFromStation, from: $0, at: .normal) }
    }
}
