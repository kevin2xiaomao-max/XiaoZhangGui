import XCTest
@testable import XiaoZhangGui

/// V6 Phase 3：月度预算节奏 + 经营净额聚合/对比框架。
/// 口径：net = revenue - expense（既有定义）；毛利口径未裁决，不在此测试。
final class V6Phase3BudgetMarginTests: XCTestCase {

    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    func testBudgetUnset() {
        let pace = BudgetPace.evaluate(expenses: [], budget: 0, now: date(2026, 12, 10), calendar: cal)
        XCTAssertFalse(pace.isSet)
        XCTAssertFalse(pace.needsWarning)
        XCTAssertEqual(pace.usageRatio, 0)
    }

    func testBudgetOverSpent() {
        let expenses = [
            Expense(amount: 6000, category: "进货", note: "", date: date(2026, 12, 3)),
            Expense(amount: 5000, category: "房租", note: "", date: date(2026, 12, 5)),
            Expense(amount: 9999, category: "上月", note: "", date: date(2026, 11, 20))
        ]
        let pace = BudgetPace.evaluate(expenses: expenses, budget: 10000, now: date(2026, 12, 10), calendar: cal)
        XCTAssertEqual(pace.spent, 11000, accuracy: 0.001)
        XCTAssertTrue(pace.isOver)
        XCTAssertEqual(pace.overAmount, 1000, accuracy: 0.001)
        XCTAssertTrue(pace.needsWarning)
    }

    func testBudgetPaceWarningBeforeOver() {
        // 12 月 10 日（时间过约 32%），已花 60% 预算 → 节奏提醒但未超支。
        let expenses = [Expense(amount: 6000, category: "进货", note: "", date: date(2026, 12, 2))]
        let pace = BudgetPace.evaluate(expenses: expenses, budget: 10000, now: date(2026, 12, 10), calendar: cal)
        XCTAssertFalse(pace.isOver)
        XCTAssertTrue(pace.needsWarning)
        XCTAssertEqual(pace.remaining, 4000, accuracy: 0.001)
    }

    func testBudgetHealthyNoWarning() {
        let expenses = [Expense(amount: 2000, category: "进货", note: "", date: date(2026, 12, 2))]
        let pace = BudgetPace.evaluate(expenses: expenses, budget: 10000, now: date(2026, 12, 10), calendar: cal)
        XCTAssertFalse(pace.needsWarning)
    }

    func testDailyNetAggregation() {
        let perfs = [
            Performance(amount: 1000, note: "", date: date(2026, 12, 10, 9)),
            Performance(amount: 500, note: "", date: date(2026, 12, 10, 20)),
            Performance(amount: 800, note: "", date: date(2026, 12, 9))
        ]
        let exps = [Expense(amount: 300, category: "其他", note: "", date: date(2026, 12, 10))]
        let daily = BusinessAggregation.dailyNet(
            performances: perfs, expenses: exps, days: 3, now: date(2026, 12, 10), calendar: cal
        )
        XCTAssertEqual(daily.count, 3)
        XCTAssertEqual(daily[0].net, 0, accuracy: 0.001)
        XCTAssertEqual(daily[1].net, 800, accuracy: 0.001)
        XCTAssertEqual(daily[2].revenue, 1500, accuracy: 0.001)
        XCTAssertEqual(daily[2].net, 1200, accuracy: 0.001)
    }

    func testWeekendComparisonInsufficientSamples() {
        let daily = BusinessAggregation.dailyNet(
            performances: [Performance(amount: 1000, note: "", date: date(2026, 12, 10))],
            expenses: [], days: 60, now: date(2026, 12, 10), calendar: cal
        )
        XCTAssertNil(BusinessAggregation.weekendComparison(daily: daily, calendar: cal))
    }

    func testWeekendComparisonWithEnoughSamples() {
        // 构造 60 天：周末日收入 2000，工作日 1000，支出均为 0。
        var perfs: [Performance] = []
        let now = date(2026, 12, 10)
        for offset in 0..<60 {
            let day = cal.date(byAdding: .day, value: -offset, to: cal.startOfDay(for: now))!
            let amount = cal.isDateInWeekend(day) ? 2000.0 : 1000.0
            perfs.append(Performance(amount: amount, note: "", date: day.addingTimeInterval(3600 * 10)))
        }
        let daily = BusinessAggregation.dailyNet(
            performances: perfs, expenses: [], days: 60, now: now, calendar: cal
        )
        let cmp = BusinessAggregation.weekendComparison(daily: daily, calendar: cal)
        XCTAssertNotNil(cmp)
        XCTAssertEqual(cmp?.groupAAverageNet ?? 0, 2000, accuracy: 0.001)
        XCTAssertEqual(cmp?.groupBAverageNet ?? 0, 1000, accuracy: 0.001)
        XCTAssertEqual(cmp?.delta ?? 0, 1000, accuracy: 0.001)
        XCTAssertGreaterThanOrEqual(cmp?.groupACount ?? 0, 8)
    }
}
