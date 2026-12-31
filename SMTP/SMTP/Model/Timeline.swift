import Foundation

/// A train you catch only by hurrying.
nonisolated struct FasterOption: Equatable {
    var pace: Pace
    var train: Moment
}

nonisolated struct LegTimes: Equatable {
    /// The train you catch at a normal walk. `nil` when the feed doesn't show it yet.
    var train: Moment?
    var faster: [FasterOption]
    var boarding: Moment
    var exit: Moment
}

/// How a route goes at a normal walk, and where hurrying helps.
nonisolated struct Timeline: Equatable {
    /// When to get off the current ride.
    var getOff: Moment?
    var legs: [LegTimes] = []
    var arrival: Moment

    /// - Parameter trains: the trains that serve each ride, soonest first.
    init(route: Route, commute: Commute, trains: [Run: [Moment]], now: Date) {
        /// When a walk ends if the rest of it is done at `pace`.
        func end(of walk: Int, from start: Moment, at pace: Pace) -> Moment {
            let walked = max(0, now.timeIntervalSince(start.time))
            let left = max(0, Double(walk) - walked) * commute.speeds.normal / commute.speeds[pace]
            return Moment(time: max(now, start.time) + left, isEstimate: start.isEstimate)
        }

        getOff = route.current.map { Moment(time: $0.time, isEstimate: false) + $0.ride.seconds.last! }
        var walkStart = getOff ?? Moment(time: commute.left ?? now, isEstimate: false)
        for leg in route.legs {
            func train(at pace: Pace) -> Moment? {
                let onPlatform = end(of: leg.walk, from: walkStart, at: pace)
                return trains[leg.ride]?.first { $0.time >= onPlatform.time }
            }
            let walking = train(at: .normal)
            var faster: [FasterOption] = []
            for pace in [Pace.fast, .run] {
                let best = faster.last?.train ?? walking
                if let train = train(at: pace), train.time < best?.time ?? .distantFuture {
                    faster.append(FasterOption(pace: pace, train: train))
                }
            }
            var boarding = walking ?? end(of: leg.walk, from: walkStart, at: .normal) + Subway.usualWait
            boarding.isEstimate = walking?.isEstimate ?? true
            let exit = boarding + leg.ride.seconds.last!
            legs.append(LegTimes(train: walking, faster: faster, boarding: boarding, exit: exit))
            walkStart = exit
        }
        arrival = end(of: commute.to.walk, from: walkStart, at: .normal)
    }
}
