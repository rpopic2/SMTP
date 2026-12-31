import Foundation

nonisolated enum Pace: Int, CaseIterable, Comparable {
    case normal, fast, run

    static func < (a: Pace, b: Pace) -> Bool { a.rawValue < b.rawValue }
}

nonisolated extension PaceTimes {
    func seconds(at pace: Pace) -> TimeInterval {
        switch pace {
        case .normal: TimeInterval(normal)
        case .fast: TimeInterval(fast)
        case .run: TimeInterval(run)
        }
    }
}

/// One ride of a plan: how to get to its platform and which train to take.
nonisolated struct Boarding: Equatable {
    /// Pace of the walk that leads to this platform.
    var pace: Pace
    var departure: Date
    /// Time to spare on the platform before the train leaves, in seconds.
    var spare: TimeInterval
}

nonisolated struct Plan: Equatable {
    /// One entry for each ride of the trip.
    var boardings: [Boarding]
    /// Pace of the walk after the last ride.
    var finalPace: Pace
    var arrival: Date

    fileprivate var paces: [Pace] { boardings.map(\.pace) + [finalPace] }
}

nonisolated struct Planner {
    var trip: Trip
    /// A train counts as caught only if you reach the platform this long before it leaves.
    var buffer: TimeInterval = 30

    /// The plan from `start` that arrives first. Among plans that arrive at the same
    /// time, it runs on the fewest walks, then walks fast on the fewest.
    ///
    /// - Parameters:
    ///   - departures: departure times at the boarding station of each ride.
    ///   - maxPace: pass `.fast` to get the best plan without running.
    /// - Returns: `nil` when a ride has no train that can still be caught.
    func bestPlan(from start: Date, departures: [[Date]], maxPace: Pace = .run) -> Plan? {
        guard departures.count == trip.rides.count else { return nil }
        let allowed = Pace.allCases.filter { $0 <= maxPace }
        var choices: [[Pace]] = [[]]
        // One walk before each ride, and one after the last.
        for _ in 0...trip.rides.count {
            choices = choices.flatMap { chosen in allowed.map { chosen + [$0] } }
        }
        return choices
            .compactMap { plan(from: start, departures: departures, paces: $0) }
            .min { isBetter($0, than: $1) }
    }

    /// The latest time to set off and still arrive by `deadline`, at one pace throughout.
    func latestStart(arrivingBy deadline: Date, departures: [[Date]], pace: Pace = .normal) -> Date? {
        guard departures.count == trip.rides.count else { return nil }
        // Work backwards: `time` is when you must be at the end of the current walk.
        var time = deadline
        var walk = trip.walkFromStation
        for index in trip.rides.indices.reversed() {
            let ride = trip.rides[index]
            let latest = time - walk.seconds(at: pace) - TimeInterval(ride.minutes * 60)
            guard let departure = departures[index].filter({ $0 <= latest }).max() else { return nil }
            time = departure - buffer
            walk = index > 0 ? trip.rides[index - 1].transfer : trip.walkToStation
        }
        return time - walk.seconds(at: pace)
    }

    /// Door-to-door time with no waiting for trains, for use without departure times.
    func durationWithoutWaits(pace: Pace = .normal) -> TimeInterval {
        let walks = [trip.walkToStation] + trip.rides.dropLast().map(\.transfer) + [trip.walkFromStation]
        return walks.reduce(0) { $0 + $1.seconds(at: pace) }
            + trip.rides.reduce(0) { $0 + TimeInterval($1.minutes * 60) }
    }

    private func plan(from start: Date, departures: [[Date]], paces: [Pace]) -> Plan? {
        var time = start
        var walk = trip.walkToStation
        var boardings: [Boarding] = []
        for (index, ride) in trip.rides.enumerated() {
            let onPlatform = time + walk.seconds(at: paces[index])
            guard let departure = departures[index].filter({ $0 >= onPlatform + buffer }).min() else { return nil }
            boardings.append(Boarding(pace: paces[index], departure: departure,
                                      spare: departure.timeIntervalSince(onPlatform)))
            time = departure + TimeInterval(ride.minutes * 60)
            walk = index < trip.rides.count - 1 ? ride.transfer : trip.walkFromStation
        }
        let finalPace = paces[trip.rides.count]
        return Plan(boardings: boardings, finalPace: finalPace, arrival: time + walk.seconds(at: finalPace))
    }

    private func isBetter(_ a: Plan, than b: Plan) -> Bool {
        func effort(_ plan: Plan) -> (Int, Int) {
            (plan.paces.filter { $0 == .run }.count, plan.paces.filter { $0 == .fast }.count)
        }
        if a.arrival != b.arrival { return a.arrival < b.arrival }
        return effort(a) < effort(b)
    }
}
