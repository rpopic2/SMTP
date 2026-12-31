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

    var line: SubwayLine { SubwayLine(rawValue: String(id.prefix(4)))! }
    var shortName: String { String(name.prefix { $0 != "(" }) }
}

/// The stations of every line, and the order trains visit them.
nonisolated struct Subway {
    /// In line order.
    let stations: [Station]
    private let byID: [String: Station]
    private let neighbours: [String: [String]]

    init(json: Data) throws {
        struct File: Decodable {
            var stations: [String: String]
            /// Runs of stations in travel order, one for each direction.
            var routes: [[String]]
        }
        let file = try JSONDecoder().decode(File.self, from: json)
        stations = file.stations.map { Station(id: $0.key, name: $0.value) }.sorted { $0.id < $1.id }
        byID = Dictionary(uniqueKeysWithValues: stations.map { ($0.id, $0) })
        var neighbours: [String: [String]] = [:]
        for route in file.routes {
            for (from, to) in zip(route, route.dropFirst()) {
                neighbours[from, default: []].append(to)
            }
        }
        self.neighbours = neighbours
    }

    func station(_ id: String?) -> Station? {
        id.flatMap { byID[$0] }
    }

    /// The shortest way along one line, both ends included.
    func path(from start: String, to end: String, avoiding avoided: String?) -> [String]? {
        var paths = [[start]]
        var seen = Set([start, avoided].compactMap { $0 })
        while !paths.isEmpty {
            if let found = paths.first(where: { $0.last == end }) { return found }
            paths = paths.flatMap { path in
                (neighbours[path.last!] ?? []).filter { seen.insert($0).inserted }.map { path + [$0] }
            }
        }
        return nil
    }

    /// Whether a train standing at or coming to `boarding` takes you to `exit`:
    /// it goes the shorter way, and doesn't end or branch off before `exit`.
    func trainReaches(_ exit: String, from boarding: String, next: String, terminus: String) -> Bool {
        guard let way = path(from: boarding, to: exit, avoiding: nil), way.count > 1, way[1] == next else {
            return false
        }
        // Trains named for 성수 (line 2) and 응암 (line 6) go on around the loop.
        if ["1002000211", "1006000610"].contains(terminus) { return true }
        // Some lines run past the stations in the list, such as line 4 to 진접.
        guard let rest = path(from: next, to: terminus, avoiding: boarding) else {
            return byID[terminus] == nil
        }
        return rest.contains(exit)
    }
}
