import XCTest
@testable import OpenUsage

final class UsageForecastTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    private func session(_ used: Double, hoursLeft: Double = 3) -> WidgetData {
        WidgetData(title: "Session", kind: .percent, used: used, limit: 100,
                   resetsAt: now.addingTimeInterval(hoursLeft * 3600), periodDurationMs: MetricPeriod.sessionMs)
    }

    func testAverageCountsDownFromReadingUntilStale() {
        let data = session(50)
        XCTAssertEqual(data.forecastText(at: now, now: now.addingTimeInterval(60)), "Estimated to run out in 1h 59m")
        XCTAssertNil(data.forecastText(at: now, now: now.addingTimeInterval(RefreshSetting.stalenessThreshold)))
        XCTAssertEqual(session(30).forecastText(at: now, now: now), "On track until reset")
    }

    func testRecentPaceOverridesAverageAfterFifteenMinutes() {
        var readings = SessionReadings()
        readings.record(session(5), at: now.addingTimeInterval(-2800))
        readings.record(session(10), at: now.addingTimeInterval(-900))
        XCTAssertNil(readings.rate)
        readings.record(session(30), at: now)
        XCTAssertEqual(session(30).forecastText(at: now, now: now, recentRate: readings.rate),
                       "Estimated to run out in 53m")
        XCTAssertEqual(session(80).forecastText(at: now, now: now, recentRate: 0), "On track until reset")
    }

    func testResetAndDecreasingUsageDiscardHistory() {
        var readings = SessionReadings()
        readings.record(session(30), at: now.addingTimeInterval(-1800))
        readings.record(session(40, hoursLeft: 4), at: now.addingTimeInterval(-900))
        XCTAssertNil(readings.rate)
        readings.record(session(35, hoursLeft: 4), at: now)
        XCTAssertNil(readings.rate)
    }

    func testHidesUnreliableOrFinishedPredictions() {
        for data in [session(0), session(100), session(50, hoursLeft: 0), session(10, hoursLeft: 4.99)] {
            XCTAssertNil(data.forecastText(at: now, now: now))
        }
        XCTAssertNil(session(99).forecastText(at: now, now: now.addingTimeInterval(120)))
    }
}
