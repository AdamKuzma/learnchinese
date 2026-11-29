import Foundation

/// Device Activity schedules only store hour and minute, and they must last
/// at least 15 minutes. End the window on the next full minute after unlock
/// so `intervalDidEnd` fires after energy hits zero, not a few seconds before.
enum UnlockReblockSchedule {
    static let minimumInterval: TimeInterval = 15 * 60

    static func reblockAt(unlockUntil: Date, calendar: Calendar = .current) -> Date {
        guard let minute = calendar.dateInterval(of: .minute, for: unlockUntil) else {
            return unlockUntil.addingTimeInterval(60)
        }
        return unlockUntil > minute.start ? minute.end : minute.start
    }

    static func monitoringWindow(
        unlockUntil: Date,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> (start: DateComponents, end: DateComponents) {
        let end = reblockAt(unlockUntil: unlockUntil, calendar: calendar)
        var start = now.addingTimeInterval(-60)
        if end.timeIntervalSince(start) < minimumInterval {
            start = end.addingTimeInterval(-minimumInterval)
        }
        return (
            calendar.dateComponents([.hour, .minute], from: start),
            calendar.dateComponents([.hour, .minute], from: end)
        )
    }
}
