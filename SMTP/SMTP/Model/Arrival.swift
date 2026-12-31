import Foundation

/// When something happens, such as a train coming.
nonisolated struct Moment: Equatable {
    var time: Date
    /// Rests on a usual time, not on a live one.
    var isEstimate: Bool

    static func + (moment: Moment, seconds: Int) -> Moment {
        Moment(time: moment.time + TimeInterval(seconds), isEstimate: moment.isEstimate)
    }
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

    private var train: Moment? {
        switch arvlCd {
        case "2":
            return nil
        case "0", "1":
            return Moment(time: recptnDt, isEstimate: false)
        default:
            if let seconds = Int(barvlDt), seconds > 0 {
                return Moment(time: recptnDt + TimeInterval(seconds), isEstimate: false)
            }
            // Korail sections give only "[4]번째 전역", four stations away. Two minutes each.
            let stops = arvlMsg2.split { "[]".contains($0) }.compactMap { Int($0) }.first ?? 1
            return Moment(time: recptnDt + TimeInterval(stops * 120), isEstimate: true)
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

    /// The trains among `arrivals` that serve `ride`, soonest first. Express trains are
    /// left out, because the feed doesn't say where they stop.
    static func trains(for ride: Run, among arrivals: [Arrival], subway: Subway) -> [Moment] {
        arrivals
            .filter {
                $0.statnId == ride.stations[0] && $0.btrainSttus == "일반"
                    && subway.train(next: $0.statnTid, terminus: $0.bstatnId, serves: ride)
            }
            .compactMap(\.train)
            .sorted { $0.time < $1.time }
    }
}

/// The feed's own explanation, such as an API key that isn't valid.
nonisolated struct FeedError: LocalizedError {
    var errorDescription: String?
}
