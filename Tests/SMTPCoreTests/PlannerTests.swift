import Foundation
import Testing
@testable import SMTPCore

/// Seconds after the start of the test's clock. All timetables here are made up.
private func at(_ seconds: Int) -> Date { Date(timeIntervalSinceReferenceDate: TimeInterval(seconds)) }

/// Two rides of 10 minutes; each walk takes 300 / 240 / 180 s, the transfer 240 / 180 / 120 s.
private let trip = Trip(rides: [Ride(), Ride()])

struct PlannerTests {
    private let planner = Planner(trip: trip, buffer: 0)

    @Test func walksNormallyWhenNothingIsGainedByHurrying() throws {
        let plan = try #require(planner.bestPlan(from: at(0), departures: [[at(400)], [at(1500)]]))
        #expect(plan.boardings.map(\.pace) == [.normal, .normal])
        #expect(plan.finalPace == .run) // The last walk always gains time.
        #expect(plan.boardings.map(\.spare) == [100, 260])
        #expect(plan.arrival == at(1500 + 600 + 180))
    }

    @Test func runsForATransferThatOtherwiseIsMissed() throws {
        // Off the first train at 900; the next line leaves at 1030, then not until 1500.
        let departures = [[at(300)], [at(1030), at(1500)]]
        let running = try #require(planner.bestPlan(from: at(0), departures: departures))
        #expect(running.boardings[1].pace == .run)
        #expect(running.boardings[1].departure == at(1030))

        let walking = try #require(planner.bestPlan(from: at(0), departures: departures, maxPace: .fast))
        #expect(walking.boardings[1].departure == at(1500))
        #expect(walking.arrival.timeIntervalSince(running.arrival) == 1500 - 1030 + 60)
    }

    @Test func doesNotRunForAnEarlierTrainThatLeadsToTheSameConnection() throws {
        // Running catches the 200 train, but both first trains meet the 1800 one.
        let plan = try #require(planner.bestPlan(from: at(0), departures: [[at(200), at(500)], [at(1800)]]))
        #expect(plan.boardings.map(\.pace) == [.normal, .normal])
    }

    @Test func bufferRulesOutATrainReachedJustInTime() throws {
        let departures = [[at(300), at(900)], [at(3000)]]
        #expect(planner.bestPlan(from: at(0), departures: departures)?.boardings[0].departure == at(300))
        let careful = Planner(trip: trip, buffer: 200)
        #expect(careful.bestPlan(from: at(0), departures: departures)?.boardings[0].departure == at(900))
    }

    @Test func noPlanAfterTheLastTrain() {
        #expect(planner.bestPlan(from: at(1000), departures: [[at(300)], [at(1500)]]) == nil)
        #expect(planner.bestPlan(from: at(0), departures: [[at(400)]]) == nil)
    }

    @Test func latestStartWorksBackFromTheDeadline() {
        let departures = [[at(1000), at(2000), at(3000)], [at(2000), at(3000), at(4000)]]
        // Last train must leave by 4000 - 300 - 600 = 3100, so 3000; the first by 3000 - 240 - 600 = 2160.
        #expect(planner.latestStart(arrivingBy: at(4000), departures: departures) == at(2000 - 300))
        #expect(planner.latestStart(arrivingBy: at(1000), departures: departures) == nil)
    }

    @Test func durationWithoutWaitsAddsWalksAndRides() {
        #expect(planner.durationWithoutWaits() == 300 + 600 + 240 + 600 + 300)
        #expect(planner.durationWithoutWaits(pace: .run) == 180 + 600 + 120 + 600 + 180)
    }
}
