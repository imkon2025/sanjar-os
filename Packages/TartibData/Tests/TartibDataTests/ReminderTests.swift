import Foundation
import XCTest
@testable import TartibData

final class ReminderTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func days(_ n: Double) -> Date { now.addingTimeInterval(n * 86_400) }

    func testBackupIsDueAfterAWeek() {
        XCTAssertFalse(Logic.backupDue(last: nil, firstRecord: nil, now: now))
        XCTAssertFalse(Logic.backupDue(last: nil, firstRecord: days(-6), now: now))
        XCTAssertTrue(Logic.backupDue(last: nil, firstRecord: days(-7), now: now))
        XCTAssertFalse(Logic.backupDue(last: days(-1), firstRecord: days(-100), now: now))
        XCTAssertTrue(Logic.backupDue(last: days(-8), firstRecord: days(-100), now: now))
    }

    func testDaySummaryCountsOverdueInsideTasks() {
        var late = TaskItem(), today = TaskItem(), done = TaskItem()
        late.deadline = days(-3)
        today.plannedDay = now
        done.plannedDay = now
        done.status = .completed
        var event = Event()
        event.start = now
        let summary = Logic.summary(tasks: [late, today, done], events: [event], on: now)
        XCTAssertEqual(summary, Logic.DaySummary(tasks: 2, overdue: 1, events: 1, firstEvent: now))
        XCTAssertTrue(Logic.summary(tasks: [], events: [], on: now).isEmpty)
    }
}
