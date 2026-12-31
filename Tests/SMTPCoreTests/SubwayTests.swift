import Foundation
import Testing
@testable import SMTPCore

let subway = try! Subway(json: Data(contentsOf: URL(filePath: #filePath)
    .appending(path: "../../../SMTP/SMTP/stations.json").standardized))

func id(_ line: SubwayLine, _ name: String) -> String {
    subway.places.flatMap(\.stations).first { $0.line == line && $0.shortName == name }!.id
}

/// The quickest way between two stations by the usual times, as "강남>판교" for each ride.
private func ways(from: String, to: String, boarded: Commute.Boarding?) -> [[String]] {
    var commute = Commute()
    commute.from.place = place(from).id
    commute.to.place = place(to).id
    commute.boarded = boarded.map { [$0] } ?? []
    return subway.routes(for: commute, now: at(0)).map { route in
        ((route.current.map { [$0.ride] } ?? []) + route.legs.map(\.ride)).map {
            subway.station($0.stations[0]).shortName + ">" + subway.station($0.stations.last!).shortName
        }
    }
}

func at(_ seconds: Int) -> Date { Date(timeIntervalSinceReferenceDate: TimeInterval(seconds)) }
func place(_ name: String) -> Place { subway.places.first { $0.name == name }! }

/// The shortest run of one train between two stations.
private func ride(_ line: SubwayLine, _ from: String, _ to: String) -> Run {
    let (from, to) = (id(line, from), id(line, to))
    return subway.routes.flatMap { route in
        route.stations.indices.filter { route.stations[$0] == from }.compactMap { start in
            route.stations[start...].firstIndex(of: to).map { route.part(start...$0) }
        }
    }.min { $0.seconds.last! < $1.seconds.last! }!
}

/// Whether a train at `at` going to `terminus` by way of `next` serves a ride to `exit`.
private func reaches(_ line: SubwayLine, _ exit: String, at: String, next: String, terminus: String) -> Bool {
    subway.train(next: id(line, next), terminus: id(line, terminus), serves: ride(line, at, exit))
}

struct SubwayTests {
    @Test func everyLineIsKnownAndTimesGoUp() {
        #expect(subway.places.flatMap(\.stations).allSatisfy { SubwayLine(rawValue: String($0.id.prefix(4))) != nil })
        for route in subway.routes {
            #expect(route.stations.count == route.seconds.count)
            #expect(zip(route.seconds, route.seconds.dropFirst()).allSatisfy { $1 - $0 >= 60 && $1 - $0 <= 1200 })
        }
    }

    @Test func stationsLieAlongTheirLines() {
        for route in subway.routes {
            for (from, to) in zip(route.stations, route.stations.dropFirst()) {
                let end = subway.station(to)
                let meters = subway.station(from).meters(latitude: end.latitude, longitude: end.longitude)
                #expect((300...11_500).contains(meters), "\(from) \(to) \(meters)")
            }
        }
    }

    @Test func sameNameInAnotherTownIsAnotherPlace() {
        #expect(subway.places.filter { $0.name == "양평" }.count == 2)
        #expect(place("서울").stations.count == 5)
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
        #expect(subway.train(next: id(.line4, "노원"), terminus: "1004000405", serves: ride(.line4, "창동", "노원")))
    }
}

struct RouterTests {
    @Test func takesOneTrainWhenOneGoesThere() {
        #expect(ways(from: "역삼", to: "신도림", boarded: nil).first == ["역삼>신도림"])
        #expect(ways(from: "시청", to: "수원", boarded: nil).first == ["시청>수원"])
    }

    @Test func findsTheTransfer() {
        #expect(ways(from: "사당", to: "판교", boarded: nil).first == ["사당>강남", "강남>판교"])
    }

    @Test func changesTrainsWhereALineBranches() {
        #expect(ways(from: "길동", to: "둔촌동", boarded: nil).first == ["길동>강동", "강동>둔촌동"])
    }

    @Test func offersOtherWays() {
        let ways = ways(from: "서울대입구", to: "고속터미널", boarded: nil)
        #expect(ways.count > 1)
        #expect(Set(ways).count == ways.count)
    }

    @Test func onATrainOnlyStationsAheadCount() {
        let onLine2 = ride(.line2, "사당", "강남")
        #expect(ways(from: "사당", to: "판교", boarded: .init(ride: onLine2, time: at(0))).first == ["사당>강남", "강남>판교"])
        // Past 교대, so changing there is over.
        let late = ways(from: "사당", to: "양재", boarded: .init(ride: onLine2, time: at(-onLine2.seconds[3] - 1)))
        #expect(late.first == ["사당>강남", "강남>양재"])
        #expect(late.allSatisfy { $0[0] == "사당>강남" })
    }

    @Test func everyPlaceCanBeReached() {
        for place in subway.places where place.name != "시청" {
            #expect(!ways(from: "시청", to: place.name, boarded: nil).isEmpty, "\(place.name)")
        }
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

    private func trains(_ data: Data) throws -> [Moment] {
        Arrival.trains(for: ride(.line4, "서울", "사당"), among: try Arrival.decode(data), subway: subway)
    }

    private let received = ISO8601DateFormatter().date(from: "2026-12-31T16:47:35Z")!

    @Test func countsFromWhenTheRowWasMade() throws {
        #expect(try trains(feed([[:]])) == [Moment(time: received + 450, isEstimate: false)])
    }

    @Test func estimatesFromStationsWhenThereIsNoTime() throws {
        #expect(try trains(feed([["barvlDt": "0", "arvlMsg2": "[4]번째 전역 (혜화)"]]))
            == [Moment(time: received + 480, isEstimate: true)])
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
