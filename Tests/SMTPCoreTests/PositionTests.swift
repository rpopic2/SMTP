import Foundation
import Testing
@testable import SMTPCore

/// 사당 → 강남 → 판교, planned at `at(0)`.
struct PositionTests {
    private let route: Route
    private var commute = Commute()
    private var first: Run { route.legs[0].ride }
    private var second: Run { route.legs[1].ride }

    init() {
        commute.from.place = place("사당").id
        commute.to.place = place("판교").id
        route = subway.routes(for: commute, now: at(0))[0]
    }

    private func position(at line: SubwayLine, _ name: String, _ commute: Commute) -> Position? {
        let station = subway.station(id(line, name))
        return commute.position(latitude: station.latitude + 0.001, longitude: station.longitude, on: route, subway: subway)
    }

    /// Moves like a location does.
    private func caughtUp(at line: SubwayLine, _ name: String, now: Int) throws -> Commute {
        var commute = commute
        let found = position(at: line, name, commute)
        let position = try #require(found)
        #expect(commute.isBehind(position, now: at(now)))
        commute.move(to: position, on: route, subway: subway, now: at(now))
        #expect(!commute.isBehind(position, now: at(now)))
        return commute
    }

    @Test func atTheFirstStationYouHaveLeft() throws {
        let commute = try caughtUp(at: .line2, "사당", now: 1000)
        #expect(commute.left == at(700))
        #expect(commute.boarded.isEmpty)
    }

    @Test func onTheFirstTrain() throws {
        let commute = try caughtUp(at: .line2, "서초", now: 1000)
        #expect(commute.boarded == [.init(ride: first, time: at(1000 - first.seconds[2]))])
        #expect(commute.left == commute.boarded[0].time - 300)
    }

    @Test func atATransferYouGotOff() throws {
        let commute = try caughtUp(at: .line2, "강남", now: 1000)
        #expect(commute.boarded == [.init(ride: first, time: at(1000 - first.seconds.last!))])
        #expect(subway.routes(for: commute, now: at(1000))[0].legs.map(\.ride) == [second])
    }

    @Test func pastATransfer() throws {
        let commute = try caughtUp(at: .sinbundang, "양재", now: 2000)
        #expect(commute.boarded.map(\.ride) == [first, second])
        #expect(commute.boarded[1].time == at(2000 - second.seconds[1]))
        let walk = subway.transferSeconds(from: first.stations.last!, to: second.stations[0], speed: 4.5)
        #expect(commute.boarded[0].time == commute.boarded[1].time - TimeInterval(walk + first.seconds.last!))
    }

    @Test func aLateLocationChangesNothing() throws {
        let commute = try caughtUp(at: .line2, "교대", now: 1000)
        for name in ["사당", "방배", "서초"] {
            let found = position(at: .line2, name, commute)
            let position = try #require(found)
            #expect(!commute.isBehind(position, now: at(1000)))
        }
    }

    @Test func theDestinationEndsATripButDoesNotStartOne() throws {
        #expect(position(at: .sinbundang, "판교", commute) == nil)
        var commute = commute
        commute.left = at(0)
        let found = position(at: .sinbundang, "판교", commute)
        let position = try #require(found)
        commute.move(to: position, on: route, subway: subway, now: at(3000))
        #expect(subway.routes(for: commute, now: at(3000))[0].legs.isEmpty)
    }

    @Test func awayFromTheRouteIsNowhere() {
        #expect(position(at: .line2, "잠실", commute) == nil)
    }

    @Test func movingBackToAPlatform() throws {
        var commute = try caughtUp(at: .sinbundang, "양재", now: 2000)
        // The route as it is found on the second train.
        let onTrain = subway.routes(for: commute, now: at(2000))[0]
        commute.move(to: Position(ride: 1, seconds: nil), on: onTrain, subway: subway, now: at(2000))
        #expect(commute.boarded.map(\.ride) == [first])
        let walk = subway.transferSeconds(from: first.stations.last!, to: second.stations[0], speed: 4.5)
        #expect(commute.boarded[0].time == at(2000 - walk - first.seconds.last!))
        commute.move(to: Position(ride: 0, seconds: nil), on: subway.routes(for: commute, now: at(2000))[0],
                     subway: subway, now: at(2000))
        #expect(commute.boarded.isEmpty)
        #expect(commute.left == at(1700))
    }

    @Test func movingOnATrainKeepsTheStationsBeyondThePlannedExit() {
        var commute = commute
        commute.left = at(0)
        commute.boarded = [.init(ride: first, time: at(0))]
        let shorter = Route(current: .init(ride: first.part(0...3), time: at(0)), legs: [])
        commute.move(to: Position(ride: 0, seconds: 60), on: shorter, subway: subway, now: at(1000))
        #expect(commute.boarded == [.init(ride: first, time: at(940))])
    }
}
