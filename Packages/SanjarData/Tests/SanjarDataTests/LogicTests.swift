import Foundation
import XCTest
@testable import SanjarData

final class LogicTests: XCTestCase {
    func testAmounts() {
        XCTAssertEqual(Amount.parse("1 250,5"), 125_050)
        XCTAssertEqual(Amount.parse("0.07"), 7)
        XCTAssertNil(Amount.parse("-1"))
        XCTAssertNil(Amount.parse("1.234"))
        XCTAssertNil(Amount.parse("abc"))
        XCTAssertEqual(Amount.text(125_050), "1250.50")
        XCTAssertEqual(Amount.text(-500), "-5")
    }

    func testTotalsKeepCurrenciesApartAndSkipClosedDebts() {
        func money(_ kind: MoneyKind, _ amount: Int, _ currency: Currency = .TJS, settled: Bool = false) -> Money {
            var m = Money(); m.kind = kind; m.amount = amount; m.currency = currency; m.settled = settled; return m
        }
        let totals = Logic.totals([money(.income, 1000), money(.expense, 300), money(.income, 50, .USD),
                                   money(.debtToMe, 200), money(.debtByMe, 90, settled: true)])
        XCTAssertEqual(totals[.TJS]?.profit, 700)
        XCTAssertEqual(totals[.TJS]?.owedToMe, 200)
        XCTAssertEqual(totals[.TJS]?.iOwe, 0)
        XCTAssertEqual(totals[.USD]?.income, 50)
    }

    func testDayPlanOrder() {
        let now = Date()
        func task(_ title: String, _ priority: Priority, days: Double?) -> TaskItem {
            var t = TaskItem(); t.title = title; t.priority = priority
            t.deadline = days.map { now.addingTimeInterval($0 * 86_400) }
            return t
        }
        let plan = Logic.dayPlan([task("low", .low, days: 0), task("urgent", .urgent, days: -3),
                                  task("later", .high, days: 5), task("none", .high, days: nil)], now: now)
        XCTAssertEqual(plan.map(\.title), ["urgent", "low"])
    }

    func testConflictsAndSearch() {
        var a = Event(), b = Event(), c = Event()
        a.start = Date(timeIntervalSince1970: 0); a.end = a.start.addingTimeInterval(7200)
        b.start = a.start.addingTimeInterval(3600); b.end = b.start.addingTimeInterval(600)
        c.start = a.end; c.end = c.start.addingTimeInterval(600)
        XCTAssertEqual(Logic.conflicts([c, b, a]), [a.id, b.id])
        XCTAssertTrue(Logic.matches("реклама COCA", ["Идея: Реклама для Coca-Cola"]))
        XCTAssertFalse(Logic.matches("пепси", ["Реклама для Coca-Cola"]))
    }

    func testCSVRoundTripSkipsDuplicates() {
        var m = Money(); m.kind = .income; m.amount = 99_90; m.note = "=HYPERLINK(1), \"x\"\nline"
        let text = CSV.export([m])
        XCTAssertTrue(text.contains("'=HYPERLINK"))
        let fresh = CSV.parse(text, existing: [])
        XCTAssertEqual(fresh.added.first?.amount, 99_90)
        XCTAssertEqual(CSV.parse(text, existing: [m]).duplicates, 1)
        XCTAssertEqual(CSV.parse("date,kind,amount\n2026-01-02,expense,5\nbad,expense,1\n", existing: []).invalid, 1)
    }
}
