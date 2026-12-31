import Foundation

nonisolated enum Pace: CaseIterable {
    case normal, fast, run
}

/// How fast you move at each pace, in km/h.
nonisolated struct Speeds: Codable, Equatable {
    var normal = 4.5
    var fast = 6.0
    var run = 9.0

    subscript(pace: Pace) -> Double {
        switch pace {
        case .normal: normal
        case .fast: fast
        case .run: run
        }
    }
}

/// One end of the trip. What belongs to it stays with it when the trip is reversed.
nonisolated struct End: Codable, Equatable {
    /// The ID of a place.
    var place: String?
    /// Seconds between the station and the door at a normal walk.
    var walk = 300
    /// When you have to be there, in minutes after midnight. `nil` when there is no deadline.
    var arriveBy: Int?
}

nonisolated struct Commute: Codable, Equatable {
    nonisolated struct Boarding: Codable, Equatable {
        var ride: Run
        var time: Date
    }

    var from = End()
    var to = End()
    var speeds = Speeds()
    /// When you left. `nil` before that.
    var left: Date?
    /// The rides you got on, the current one last.
    var boarded: [Boarding] = []

    mutating func reverse() {
        swap(&from, &to)
    }
}
