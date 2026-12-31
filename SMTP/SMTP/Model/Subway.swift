import Foundation

/// Raw values are the line IDs of the Seoul live data.
nonisolated enum SubwayLine: String {
    case line1 = "1001", line2 = "1002", line3 = "1003", line4 = "1004", line5 = "1005"
    case line6 = "1006", line7 = "1007", line8 = "1008", line9 = "1009"
    case gtxA = "1032", gyeonguiJungang = "1063", airport = "1065", gyeongchun = "1067"
    case suinBundang = "1075", sinbundang = "1077", gyeonggang = "1081"
    case uiSinseol = "1092", seohae = "1093", sillim = "1094"
}

/// A station on one line. A transfer station is one of these for each of its lines.
nonisolated struct Station: Identifiable, Equatable {
    /// The ID used by the live data. Starts with the line's ID.
    let id: String
    /// The exact name the live data is asked for, such as "총신대입구(이수)".
    let name: String
    let latitude: Double
    let longitude: Double

    var line: SubwayLine { SubwayLine(rawValue: String(id.prefix(4)))! }
    var shortName: String { String(name.prefix { $0 != "(" }) }

    /// Exact enough within the metro network.
    func meters(latitude: Double, longitude: Double) -> Double {
        let north = (latitude - self.latitude) * 111_000
        let east = (longitude - self.longitude) * 111_000 * cos(latitude * .pi / 180)
        return (north * north + east * east).squareRoot()
    }
}

/// Where a trip starts or ends: a station with all its lines.
nonisolated struct Place: Identifiable, Equatable {
    /// One for each line, in line order. Never empty.
    var stations: [Station]

    var id: String { stations[0].id }
    var name: String { stations[0].shortName }
}

/// Stations a train visits one after another, with the seconds from the first one.
nonisolated struct Run: Codable, Hashable {
    var stations: [String]
    var seconds: [Int]

    func part(_ range: ClosedRange<Int>) -> Run {
        Run(stations: Array(stations[range]), seconds: seconds[range].map { $0 - seconds[range.lowerBound] })
    }
}

/// The metro network.
nonisolated struct Subway {
    /// The pace the official transfer times are measured at.
    private static let officialSpeed = 4.3

    let places: [Place]
    /// The way each service goes, once for each direction. The loop of line 2 is listed twice around.
    let routes: [Run]
    private let stations: [String: Station]
    /// By the ID of any of its stations.
    private let placeOf: [String: Place]
    private let transfers: [Set<String>: Int]
    private let neighbours: [String: Set<String>]

    init(json: Data) throws {
        struct Details: Decodable {
            var name: String
            var latitude: Double
            var longitude: Double
        }
        struct Transfer: Decodable {
            var stations: [String]
            var seconds: Int
        }
        struct File: Decodable {
            var stations: [String: Details]
            var routes: [Run]
            var transfers: [Transfer]
        }
        let file = try JSONDecoder().decode(File.self, from: json)
        routes = file.routes
        stations = Dictionary(uniqueKeysWithValues: file.stations.map { id, details in
            (id, Station(id: id, name: details.name, latitude: details.latitude, longitude: details.longitude))
        })
        transfers = Dictionary(uniqueKeysWithValues: file.transfers.map { (Set($0.stations), $0.seconds) })

        // Every pair of lines at a place has its transfer, so the lowest ID is the same for all of them.
        var firstOf = Dictionary(uniqueKeysWithValues: file.stations.keys.map { ($0, $0) })
        for transfer in file.transfers {
            for id in transfer.stations {
                firstOf[id] = min(firstOf[id]!, transfer.stations.min()!)
            }
        }
        places = Dictionary(grouping: stations.values) { firstOf[$0.id]! }.values
            .map { Place(stations: $0.sorted { $0.id < $1.id }) }
            .sorted { ($0.name, $0.id) < ($1.name, $1.id) }
        placeOf = Dictionary(uniqueKeysWithValues: places.flatMap { place in place.stations.map { ($0.id, place) } })

        var neighbours: [String: Set<String>] = [:]
        for route in file.routes {
            for (from, to) in zip(route.stations, route.stations.dropFirst()) {
                neighbours[from, default: []].insert(to)
            }
        }
        self.neighbours = neighbours
    }

    func station(_ id: String) -> Station {
        stations[id]!
    }

    /// The place with this station. Its own ID is that of its first station.
    func place(_ station: String?) -> Place? {
        station.flatMap { placeOf[$0] }
    }

    /// The seconds a transfer takes at `speed` in km/h.
    func transferSeconds(from: String, to: String, speed: Double) -> Int {
        // Another train of the same line, such as for a branch.
        let official = from == to ? 60 : transfers[[from, to]]!
        return Int(Double(official) * Subway.officialSpeed / speed)
    }

    /// Whether a train at or coming to the first station of `ride` takes you to the last one:
    /// it goes the same way, and doesn't end or branch off before.
    func train(next: String, terminus: String, serves ride: Run) -> Bool {
        guard ride.stations[1] == next else { return false }
        // Trains named for 성수 (line 2) and 응암 (line 6) go on around the loop.
        if ["1002000211", "1006000610"].contains(terminus) { return true }
        // Some lines run past the stations in the list, such as line 4 to 진접.
        guard let rest = path(from: next, to: terminus, avoiding: ride.stations[0]) else {
            return stations[terminus] == nil
        }
        return rest.contains(ride.stations.last!)
    }

    /// The way along one line with the fewest stations, both ends included.
    private func path(from start: String, to end: String, avoiding avoided: String) -> [String]? {
        var paths = [[start]]
        var seen: Set = [start, avoided]
        while !paths.isEmpty {
            if let found = paths.first(where: { $0.last == end }) { return found }
            paths = paths.flatMap { path in
                (neighbours[path.last!] ?? []).filter { seen.insert($0).inserted }.map { path + [$0] }
            }
        }
        return nil
    }
}
