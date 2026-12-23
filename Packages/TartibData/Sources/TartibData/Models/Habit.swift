import Foundation
import GRDB

/// Something done every day. The days it was done are kept as "yyyy-MM-dd".
public struct Habit: Item {
    public static let databaseTableName = "habit"
    public var id = UUID().uuidString, createdAt = Date(), updatedAt = Date()
    public var deletedAt: Date?
    public var title = "", goal = ""
    public var days: [String] = []
    /// Only the time of day matters.
    public var remindAt: Date?
    public init() {}

    public static func key(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
    }

    public func isDone(on date: Date, calendar: Calendar = .current) -> Bool {
        days.contains(Habit.key(date, calendar: calendar))
    }

    public mutating func toggle(on date: Date, calendar: Calendar = .current) {
        let key = Habit.key(date, calendar: calendar)
        if days.contains(key) { days.removeAll { $0 == key } } else { days.append(key) }
    }

    /// Days in a row up to today. A day not finished yet does not break the streak.
    public func streak(now: Date, calendar: Calendar = .current) -> Int {
        var day = calendar.startOfDay(for: now)
        if !isDone(on: day, calendar: calendar) { day = calendar.date(byAdding: .day, value: -1, to: day)! }
        var count = 0
        while isDone(on: day, calendar: calendar) {
            count += 1
            day = calendar.date(byAdding: .day, value: -1, to: day)!
        }
        return count
    }
}
