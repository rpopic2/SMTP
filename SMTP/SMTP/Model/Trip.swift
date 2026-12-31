import Foundation

/// How long one walk takes at each pace, in seconds.
nonisolated struct PaceTimes: Codable, Equatable {
    var normal: Int
    var fast: Int
    var run: Int

    static let walk = PaceTimes(normal: 300, fast: 240, run: 180)
    static let transfer = PaceTimes(normal: 240, fast: 180, run: 120)
}

nonisolated enum SubwayLine: String, Codable, CaseIterable, Identifiable {
    case line1, line2, line3, line4, line5, line6, line7, line8, line9
    case gyeonguiJungang, airport, gyeongchun, suinBundang, sinbundang
    case gyeonggang, seohae, uiSinseol, sillim, gtxA
    case gimpoGold, everLine, uijeongbu

    var id: Self { self }
}

nonisolated struct Ride: Codable, Equatable, Identifiable {
    var id = UUID()
    var line = SubwayLine.line2
    var boarding = ""
    /// Next station or terminus, to tell the two directions apart.
    var toward = ""
    var exit = ""
    var minutes = 10
    /// Transfer from this ride to the next one. Unused on the last ride.
    var transfer = PaceTimes.transfer
}

nonisolated struct Trip: Codable, Equatable {
    /// Minutes after midnight. `nil` when there is no deadline.
    var arriveBy: Int?
    var walkToStation = PaceTimes.walk
    var rides = [Ride()]
    var walkFromStation = PaceTimes.walk
}

nonisolated struct Commute: Codable, Equatable {
    var toWork = Trip(arriveBy: 9 * 60)
    var toHome = Trip()
}
