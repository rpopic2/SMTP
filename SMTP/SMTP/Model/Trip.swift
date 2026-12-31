import Foundation

nonisolated enum Pace: CaseIterable {
    case normal, fast, run
}

/// How long one walk takes at each pace, in seconds.
nonisolated struct PaceTimes: Codable, Equatable {
    var normal: Int
    var fast: Int
    var run: Int

    subscript(pace: Pace) -> Int {
        switch pace {
        case .normal: normal
        case .fast: fast
        case .run: run
        }
    }
}

nonisolated struct Ride: Codable, Equatable, Identifiable {
    var id = UUID()
    /// Station IDs, both on the same line.
    var boarding: String?
    var exit: String?
    var minutes = 10
    /// The walk to the next ride. Unused on the last one.
    var transfer = PaceTimes(normal: 240, fast: 180, run: 120)
}

nonisolated struct Trip: Codable, Equatable {
    /// Minutes after midnight. `nil` when there is no deadline.
    var arriveBy: Int?
    var walkToStation = PaceTimes(normal: 300, fast: 240, run: 180)
    var rides = [Ride()]
    var walkFromStation = PaceTimes(normal: 300, fast: 240, run: 180)

    func walk(toRide index: Int) -> PaceTimes {
        index == 0 ? walkToStation : rides[index - 1].transfer
    }

    /// Door to door at a normal pace, without waiting for trains.
    var secondsWithoutWaits: Int {
        rides.indices.reduce(walkFromStation.normal) {
            $0 + walk(toRide: $1).normal + rides[$1].minutes * 60
        }
    }
}

nonisolated struct Commute: Codable, Equatable {
    var toWork = Trip()
    var toHome = Trip()
    var goingHome = false
    /// When you left, then when you boarded each ride. Empty before you leave.
    var stamps: [Date] = []

    /// The trip in the chosen direction.
    var trip: Trip {
        get { goingHome ? toHome : toWork }
        set { if goingHome { toHome = newValue } else { toWork = newValue } }
    }
}
