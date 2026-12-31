import Foundation
import Testing
@testable import SMTPCore

/// Seconds after the start of the test's clock. All times here are made up.
private func at(_ seconds: Int) -> Date { Date(timeIntervalSinceReferenceDate: TimeInterval(seconds)) }
private func train(_ seconds: Int) -> Train { Train(time: at(seconds), isEstimate: false) }

struct TimelineTests {
    /// Two rides of 10 minutes. Walks take 300 / 240 / 180 s, the transfer 240 / 180 / 120 s.
    private func timeline(stamps: [Int], first: [Int], second: [Int], now: Int) -> Timeline {
        var commute = Commute()
        commute.toWork.rides = [Ride(), Ride()]
        commute.stamps = stamps.map(at)
        let ids = commute.toWork.rides.map(\.id)
        return Timeline(commute: commute, trains: [ids[0]: first.map(train), ids[1]: second.map(train)], now: at(now))
    }

    @Test func walkingPlanWithRunHint() {
        let line = timeline(stamps: [], first: [300], second: [1030, 1500], now: 0)
        #expect(line.rides[0] == RideTimes(train: train(300), exit: at(900)))
        #expect(line.rides[1].train == train(1500))
        #expect(line.rides[1].faster == [FasterOption(pace: .run, train: train(1030))])
        #expect(line.arrival == at(1500 + 600 + 300))
    }

    @Test func eachFasterOptionCatchesAnEarlierTrain() {
        let line = timeline(stamps: [], first: [180, 240, 300], second: [], now: 0)
        #expect(line.rides[0].faster == [FasterOption(pace: .fast, train: train(240)), FasterOption(pace: .run, train: train(180))])
    }

    @Test func onlyTheRestOfAWalkCanBeHurried() {
        // 150 of 300 s walked at 150, so running takes 90 more.
        #expect(timeline(stamps: [0], first: [239, 400], second: [], now: 150).rides[0].faster.isEmpty)
        #expect(timeline(stamps: [0], first: [240, 400], second: [], now: 150).rides[0].faster.map(\.pace) == [.run])
    }

    @Test func waitingOnThePlatform() {
        #expect(timeline(stamps: [0], first: [390, 410], second: [], now: 400).rides[0].train == train(410))
    }

    @Test func unknownAfterTheLastTrainInTheFeed() {
        let line = timeline(stamps: [], first: [300], second: [500], now: 0)
        #expect(line.rides[1] == RideTimes())
        #expect(line.arrival == nil)
    }

    @Test func onTheRidesAndAfter() {
        let riding = timeline(stamps: [0, 400], first: [], second: [1200, 1300], now: 700)
        #expect(riding.rides[0] == RideTimes(exit: at(1000)))
        #expect(riding.rides[1].train == train(1300))
        #expect(riding.rides[1].faster == [FasterOption(pace: .fast, train: train(1200))])
        #expect(timeline(stamps: [0, 400, 1300], first: [], second: [], now: 2000).arrival == at(1900 + 300))
    }

    @Test func savedCommuteComesBack() {
        let defaults = UserDefaults(suiteName: "SMTPCoreTests")!
        defer { defaults.removePersistentDomain(forName: "SMTPCoreTests") }
        let store = CommuteStore(defaults: defaults)
        store.commute.goingHome = true
        store.commute.trip.rides[0].boarding = "1002000222"
        store.commute.stamps = [at(0)]
        #expect(CommuteStore(defaults: defaults).commute == store.commute)
        #expect(store.commute.toHome.rides[0].boarding == "1002000222")
    }
}
