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
        let (data, _) = try await URLSession.shared.data(for: request)
        return try Arrival.decode(data)
    }
}
