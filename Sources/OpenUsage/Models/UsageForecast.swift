import Foundation

/// One account's readings for one session limit. Keep only the current window in memory.
struct SessionReadings {
    private var reset: Date?
    private var limit: Double?
    private var samples: [(date: Date, used: Double)] = []

    mutating func record(_ data: WidgetData, at date: Date) {
        guard data.hasData, data.periodDurationMs == MetricPeriod.sessionMs,
              let end = data.resetsAt, end > date, let cap = data.limit, cap > 0 else {
            self = SessionReadings()
            return
        }
        if reset != end || limit != cap || samples.last.map({ $0.used > data.used || $0.date >= date }) == true {
            samples.removeAll()
        }
        reset = end
        limit = cap
        samples.removeAll { date.timeIntervalSince($0.date) > 30 * 60 }
        samples.append((date, data.used))
    }

    var rate: Double? {
        guard let first = samples.first, let last = samples.last else { return nil }
        let elapsed = last.date.timeIntervalSince(first.date)
        guard elapsed >= 15 * 60 else { return nil }
        return (last.used - first.used) / elapsed
    }
}

extension WidgetData {
    func forecastText(at reading: Date, now: Date, recentRate: Double? = nil) -> String? {
        guard now.timeIntervalSince(reading) < RefreshSetting.stalenessThreshold,
              !isSpent, let limit, let resetsAt, resetsAt > now,
              let average = runway(now: reading) else { return nil }

        let duration: TimeInterval
        if periodDurationMs == MetricPeriod.sessionMs, let recentRate {
            duration = recentRate > 0 ? (limit - used) / recentRate : .infinity
        } else {
            duration = average
        }
        guard duration < resetsAt.timeIntervalSince(reading) else { return "On track until reset" }
        let end = reading.addingTimeInterval(duration)
        guard let remaining = Formatters.duration(from: now, to: end) else { return nil }
        return "Estimated to run out in \(remaining)"
    }
}
