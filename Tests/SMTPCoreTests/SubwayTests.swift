import Foundation
import Testing
@testable import SMTPCore

private let subway = try! Subway(json: Data(contentsOf: URL(filePath: #filePath)
    .appending(path: "../../../SMTP/SMTP/stations.json").standardized))

private func id(_ line: SubwayLine, _ name: String) -> String {
    subway.stations.first { $0.line == line && $0.shortName == name }!.id
}

/// Whether a train at `at` going to `terminus` by way of `next` serves a ride to `exit`.
private func reaches(_ line: SubwayLine, _ exit: String, at: String, next: String, terminus: String) -> Bool {
    subway.trainReaches(id(line, exit), from: id(line, at), next: id(line, next), terminus: id(line, terminus))
}

struct SubwayTests {
    @Test func everyLineIsKnownAndConnected() {
        let firsts = Dictionary(subway.stations.map { ($0.id.prefix(4), $0.id) }) { first, _ in first }
        for station in subway.stations {
            #expect(SubwayLine(rawValue: String(station.id.prefix(4))) != nil)
            #expect(subway.path(from: station.id, to: firsts[station.id.prefix(4)]!, avoiding: nil) != nil)
        }
    }

    @Test func directionAndShortTurns() {
        #expect(reaches(.line3, "양재", at: "교대", next: "남부터미널", terminus: "오금"))
        #expect(!reaches(.line3, "양재", at: "교대", next: "고속터미널", terminus: "대화"))
        #expect(reaches(.line3, "양재", at: "교대", next: "남부터미널", terminus: "양재"))
        #expect(!reaches(.line3, "수서", at: "교대", next: "남부터미널", terminus: "도곡"))
    }

    @Test func branches() {
        #expect(reaches(.line1, "수원", at: "시청", next: "서울", terminus: "신창"))
        #expect(!reaches(.line1, "수원", at: "시청", next: "서울", terminus: "인천"))
        #expect(!reaches(.line5, "마천", at: "천호", next: "강동", terminus: "하남검단산"))
    }

    @Test func loops() {
        #expect(reaches(.line2, "신도림", at: "강남", next: "교대", terminus: "성수"))
        #expect(!reaches(.line2, "신도림", at: "강남", next: "역삼", terminus: "성수"))
        #expect(reaches(.line2, "잠실", at: "왕십리", next: "한양대", terminus: "성수"))
        #expect(!reaches(.line2, "신도림", at: "강남", next: "교대", terminus: "서울대입구"))
        #expect(reaches(.line6, "불광", at: "새절", next: "응암순환", terminus: "응암순환"))
        #expect(reaches(.line6, "합정", at: "역촌", next: "불광", terminus: "신내"))
    }

    @Test func terminusOutsideTheList() {
        #expect(subway.trainReaches(id(.line4, "노원"), from: id(.line4, "창동"), next: id(.line4, "노원"), terminus: "1004000405"))
    }
}

struct ArrivalTests {
    /// The first row is a real answer for 서울 on 1 January 2027, cut to the fields used.
    private func feed(_ changes: [[String: String]]) -> Data {
        let row = ["statnId": "1004000426", "statnTid": "1004000427", "bstatnId": "1004000433", "btrainSttus": "일반",
                   "barvlDt": "450", "recptnDt": "2027-01-01 01:47:35",
                   "arvlMsg2": "7분 30초 후 (동대문역사문화공원)", "arvlCd": "99"]
        return try! JSONEncoder().encode(["realtimeArrivalList": changes.map { row.merging($0) { $1 } }])
    }

    private func trains(_ data: Data) throws -> [Train] {
        var ride = Ride()
        ride.boarding = id(.line4, "서울")
        ride.exit = id(.line4, "사당")
        return Arrival.trains(for: ride, among: try Arrival.decode(data), subway: subway)
    }

    private let received = ISO8601DateFormatter().date(from: "2026-12-31T16:47:35Z")!

    @Test func countsFromWhenTheRowWasMade() throws {
        #expect(try trains(feed([[:]])) == [Train(time: received + 450, isEstimate: false)])
    }

    @Test func estimatesFromStationsWhenThereIsNoTime() throws {
        #expect(try trains(feed([["barvlDt": "0", "arvlMsg2": "[4]번째 전역 (혜화)"]]))
            == [Train(time: received + 480, isEstimate: true)])
    }

    @Test func leavesOutTrainsYouCannotUse() throws {
        #expect(try trains(feed([["arvlCd": "2"], ["btrainSttus": "급행"], ["statnTid": "1004000425"],
                                 ["statnId": "1001000133"], ["bstatnId": "1004000428"]])).isEmpty)
    }

    @Test func answersWithoutTrains() throws {
        #expect(try Arrival.decode(Data(#"{"status":500,"code":"INFO-200","message":"없음"}"#.utf8)).isEmpty)
        #expect(throws: FeedError.self) {
            try Arrival.decode(Data(#"{"status":500,"code":"INFO-100","message":"인증키"}"#.utf8))
        }
    }
}
