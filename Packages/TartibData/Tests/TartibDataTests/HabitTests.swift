import Foundation
import GRDB
import XCTest
@testable import TartibData

final class HabitTests: XCTestCase {
    private var directory: URL!
    private let key = Data(repeating: 6, count: 32)
    private var url: URL { directory.appendingPathComponent(EncryptedDatabase.fileName) }

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }
    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    func testUpgradeKeepsProjectsAndAddsHabits() throws {
        let old = try EncryptedDatabase.open(at: url, key: key)
        try Schema.migrator.migrate(old, upTo: "v2")
        try old.write { db in
            try db.execute(sql: "INSERT INTO project (id, createdAt, updatedAt, name, details, notes, budget, currency, status, priority) VALUES ('p', '2026-01-01 00:00:00.000', '2026-01-01 00:00:00.000', 'Old', '', '', 0, 'TJS', 'active', 'medium')")
        }
        try old.close()

        let store = try Store(url: url, key: key)
        XCTAssertEqual(try store.load().projects.map(\.name), ["Old"])
        var habit = Habit()
        habit.title = "Read"
        habit.toggle(on: Date())
        try store.save(habit)
        XCTAssertEqual(try store.load().habits?.first?.days, habit.days)
    }

    func testStreakSurvivesAnUnfinishedToday() {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        func ago(_ n: Int) -> Date { Calendar.current.date(byAdding: .day, value: -n, to: now)! }
        var habit = Habit()
        habit.toggle(on: ago(1))
        habit.toggle(on: ago(2))
        habit.toggle(on: ago(4))
        XCTAssertEqual(habit.streak(now: now), 2)
        habit.toggle(on: now)
        XCTAssertEqual(habit.streak(now: now), 3)
        habit.toggle(on: now)
        XCTAssertFalse(habit.isDone(on: now))
    }
}
