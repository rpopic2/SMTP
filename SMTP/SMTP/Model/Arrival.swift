import Foundation

/// A train that can be caught.
nonisolated struct Train: Equatable {
    var time: Date
    /// Worked out from the number of stations away, because the feed gave no time.
    var isEstimate: Bool
}

/// One row of the live arrival feed.
nonisolated struct Arrival: Decodable {
    var statnId: String
    /// The next station after this one.
    var statnTid: String
    /// The terminus.
    var bstatnId: String
    var btrainSttus: String
    /// Seconds until arrival, counted from `recptnDt`.
    var barvlDt: String
    /// When the row was made. It can be minutes old.
    var recptnDt: Date
    var arvlMsg2: String
    /// 0 entering, 1 arrived, 2 left, 3 to 5 at the station before, 99 further away.
    var arvlCd: String

    private var train: Train? {
        switch arvlCd {
        case "2":
            return nil
        case "0", "1":
            return Train(time: recptnDt, isEstimate: false)
        default:
            if let seconds = Int(barvlDt), seconds > 0 {
                return Train(time: recptnDt + TimeInterval(seconds), isEstimate: false)
            }
            // Korail sections give only "[4]번째 전역", four stations away. Two minutes each.
            let stops = arvlMsg2.split { "[]".contains($0) }.compactMap { Int($0) }.first ?? 1
            return Train(time: recptnDt + TimeInterval(stops * 120), isEstimate: true)
        }
    }

    static func decode(_ data: Data) throws -> [Arrival] {
        struct Response: Decodable {
            var realtimeArrivalList: [Arrival]?
            var code: String?
            var message: String?
        }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(identifier: "Asia/Seoul")
        format.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .formatted(format)
        let response = try decoder.decode(Response.self, from: data)
        if let list = response.realtimeArrivalList { return list }
        // No trains at the moment.
        if response.code == "INFO-200" { return [] }
        throw FeedError(errorDescription: response.message)
    }

    /// The trains among `arrivals` that `ride` can use, soonest first. Express trains are
    /// left out, because the feed doesn't say where they stop.
    static func trains(for ride: Ride, among arrivals: [Arrival], subway: Subway) -> [Train] {
        guard let boarding = ride.boarding, let exit = ride.exit else { return [] }
        return arrivals
            .filter {
                $0.statnId == boarding && $0.btrainSttus == "일반"
                    && subway.trainReaches(exit, from: boarding, next: $0.statnTid, terminus: $0.bstatnId)
            }
            .compactMap(\.train)
            .sorted { $0.time < $1.time }
    }
}

/// The feed's own explanation, such as an API key that isn't valid.
nonisolated struct FeedError: LocalizedError {
    var errorDescription: String?
}
