import Foundation
import Testing
@testable import SMTPCore

/// Seconds after the start of the test's clock. All times here are made up.
private func at(_ seconds: Int) -> Date { Date(timeIntervalSinceReferenceDate: TimeInterval(seconds)) }
private func live(_ seconds: Int) -> Moment { Moment(time: at(seconds), isEstimate: false) }
private func guess(_ seconds: Int) -> Moment { Moment(time: at(seconds), isEstimate: true) }

struct TimelineTests {
    private let first = Run(stations: ["a", "b"], seconds: [0, 600])
    private let second = Run(stations: ["c", "d"], seconds: [0, 600])

    /// Two rides of 10 minutes. Walks take 300 s and the transfer 240 s. Fast is 1.5 times, running 2 times normal.
    private func timeline(left: Int?, boarded: Int?, first: [Int], second: [Int], now: Int) -> Timeline {
        var commute = Commute()
        commute.speeds = Speeds(normal: 4, fast: 6, run: 8)
        commute.left = left.map(at)
        let current = boarded.map { Commute.Boarding(ride: self.first, time: at($0)) }
        let legs = [Leg(walk: 300, ride: self.first), Leg(walk: 240, ride: self.second)]
        return Timeline(route: Route(current: current, legs: current == nil ? legs : [legs[1]]), commute: commute,
                        trains: [self.first: first.map(live), self.second: second.map(live)], now: at(now))
    }

    @Test func walkingPlanWithRunHint() {
        let line = timeline(left: nil, boarded: nil, first: [300], second: [1030, 1500], now: 0)
        #expect(line.legs[0] == LegTimes(train: live(300), faster: [], boarding: live(300), exit: live(900)))
        #expect(line.legs[1].train == live(1500))
        #expect(line.legs[1].faster == [FasterOption(pace: .run, train: live(1030))])
        #expect(line.arrival == live(1500 + 600 + 300))
    }

    @Test func eachFasterOptionCatchesAnEarlierTrain() {
        let line = timeline(left: nil, boarded: nil, first: [150, 200, 300], second: [], now: 0)
        #expect(line.legs[0].faster == [FasterOption(pace: .fast, train: live(200)), FasterOption(pace: .run, train: live(150))])
    }

    @Test func onlyTheRestOfAWalkCanBeHurried() {
        // 150 of 300 s walked at 150, so running takes 75 more.
        #expect(timeline(left: 0, boarded: nil, first: [224, 400], second: [], now: 150).legs[0].faster.isEmpty)
        #expect(timeline(left: 0, boarded: nil, first: [225, 400], second: [], now: 150).legs[0].faster.map(\.pace) == [.run])
    }

    @Test func waitingOnThePlatform() {
        #expect(timeline(left: 0, boarded: nil, first: [390, 410], second: [], now: 400).legs[0].train == live(410))
    }

    @Test func guessesAfterTheLastTrainInTheFeed() {
        let line = timeline(left: nil, boarded: nil, first: [300], second: [500], now: 0)
        #expect(line.legs[1] == LegTimes(train: nil, faster: [], boarding: guess(1380), exit: guess(1980)))
        #expect(line.arrival == guess(2280))
    }

    @Test func onATrain() {
        let line = timeline(left: 0, boarded: 400, first: [], second: [1200, 1300], now: 700)
        #expect(line.getOff == live(1000))
        #expect(line.legs[0].train == live(1300))
        #expect(line.legs[0].faster == [FasterOption(pace: .fast, train: live(1200))])
    }

    @Test func savedCommuteComesBack() {
        let defaults = UserDefaults(suiteName: "SMTPCoreTests")!
        defer { defaults.removePersistentDomain(forName: "SMTPCoreTests") }
        let store = CommuteStore(defaults: defaults)
        store.commute.to.place = "1002000222"
        store.commute.left = at(0)
        store.commute.boarded = [.init(ride: first, time: at(1))]
        #expect(CommuteStore(defaults: defaults).commute == store.commute)
    }
}
