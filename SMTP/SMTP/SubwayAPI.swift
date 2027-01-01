import Foundation

extension Subway {
    static let shared = try! Subway(json: Data(contentsOf: Bundle.main.url(forResource: "stations", withExtension: "json")!))
}

/// Seoul's live subway arrivals. The server has no HTTPS, so Info.plist allows HTTP for it.
enum SubwayAPI {
    static func arrivals(at station: String, key: String) async throws -> [Arrival] {
        let path = [key, "json", "realtimeStationArrival", "0", "100", station]
            .map { $0.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "" }
            .joined(separator: "/")
        var request = URLRequest(url: URL(string: "http://swopenapi.seoul.go.kr/api/subway/" + path)!)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let sent = sentToday + 1
        UserDefaults.standard.set(today, forKey: "requestDay")
        UserDefaults.standard.set(sent, forKey: "requestCount")
        let (data, _) = try await URLSession.shared.data(for: request)
        return try Arrival.decode(data)
    }

    /// Requests this device sent today. Seoul allows 1,000 a day for each key.
    static var sentToday: Int {
        UserDefaults.standard.integer(forKey: "requestDay") == today ? UserDefaults.standard.integer(forKey: "requestCount") : 0
    }

    /// The day in Seoul, counted from 1970.
    private static var today: Int {
        Int(Date.now.timeIntervalSince1970 + 9 * 60 * 60) / (24 * 60 * 60)
    }
}
