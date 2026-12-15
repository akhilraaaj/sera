import Foundation

struct Goal: Identifiable, Codable, Equatable, Sendable {
    var id = UUID()
    var title: String
    var startDate: Date
    var endDate: Date
}

enum VisualizationStyle: String, CaseIterable, Identifiable, Sendable {
    /// One dot per day. The default.
    case days
    case ring, linear, gauge

    var id: String { rawValue }
    var displayName: String { rawValue.capitalized }
}

/// Everything a view needs to draw one timeline at one moment.
struct ProgressSnapshot: Equatable, Sendable {
    /// `"year"` or a goal's UUID string.
    var id: String
    var title: String
    var progress: Double
    /// Days in the timeline, counting both the first and the last.
    var totalDays: Int
    /// Whole days before today.
    var daysElapsed: Int
    /// Days after today, up to and including the last.
    var daysLeft: Int
    /// Days until the timeline begins; 0 once it has started.
    var daysUntilStart: Int

    var isYear: Bool { id == TimeEngine.yearID }
    var isOver: Bool { daysElapsed >= totalDays }

    /// Rounded down, so it never reads 100% early.
    var percent: String { "\(Int(progress * 100))%" }

    var remainingText: String {
        if daysUntilStart > 0 { return "starts in \(daysUntilStart)d" }
        if isOver { return "complete" }
        return daysLeft == 0 ? "last day" : "\(daysLeft)d left"
    }

    /// Spelled out, for the app's list and VoiceOver.
    var spokenRemaining: String {
        func days(_ count: Int) -> String { count == 1 ? "1 day" : "\(count) days" }
        if daysUntilStart > 0 { return "starts in \(days(daysUntilStart))" }
        return isOver || daysLeft == 0 ? remainingText : "\(days(daysLeft)) left"
    }
}

struct TimeEngine: Sendable {
    static let yearID = "year"
    var calendar: Calendar = .current

    func yearSnapshot(at date: Date) -> ProgressSnapshot {
        let year = calendar.component(.year, from: date)
        let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1))!
        let end = calendar.date(from: DateComponents(year: year + 1, month: 1, day: 1))!
        let lastDay = calendar.date(from: DateComponents(year: year, month: 12, day: 31))!
        return snapshot(id: Self.yearID, title: String(year), start: start, end: end, lastDay: lastDay, at: date)
    }

    /// The deadline itself is the goal's last dot.
    func goalSnapshot(for goal: Goal, at date: Date) -> ProgressSnapshot {
        snapshot(id: goal.id.uuidString, title: goal.title, start: goal.startDate,
                 end: goal.endDate, lastDay: goal.endDate, at: date)
    }

    /// Falls back to the year when `id` is unknown, e.g. a deleted goal.
    func snapshot(id: String?, goals: [Goal], at date: Date) -> ProgressSnapshot {
        if let goal = goals.first(where: { $0.id.uuidString == id }) {
            return goalSnapshot(for: goal, at: date)
        }
        return yearSnapshot(at: date)
    }

    private func snapshot(
        id: String, title: String, start: Date, end: Date, lastDay: Date, at date: Date
    ) -> ProgressSnapshot {
        let length = end.timeIntervalSince(start)
        let totalDays = wholeDays(from: start, to: lastDay) + 1
        return ProgressSnapshot(
            id: id,
            title: title,
            progress: length > 0 ? min(1, max(0, date.timeIntervalSince(start) / length)) : 0,
            totalDays: totalDays,
            daysElapsed: min(totalDays, wholeDays(from: start, to: date)),
            daysLeft: wholeDays(from: max(date, start), to: lastDay),
            daysUntilStart: wholeDays(from: date, to: start)
        )
    }

    private func wholeDays(from start: Date, to end: Date) -> Int {
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: start), to: calendar.startOfDay(for: end)
        ).day ?? 0
        return max(0, days)
    }
}
