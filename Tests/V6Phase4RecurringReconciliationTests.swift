import XCTest
import SwiftData
@testable import XiaoZhangGui

/// V6 Phase 4：周期记账幂等生成 + 三渠道对账归类/汇总/勾选。
final class V6Phase4RecurringReconciliationTests: XCTestCase {

    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: 12))!
    }

    private func freshDefaults() -> UserDefaults {
        let suite = "v6-phase4-tests-\(UUID().uuidString)"
        return UserDefaults(suiteName: suite)!
    }

    func testDueRulesRespectsDayAndEnabledAndGenerated() {
        let due = RecurringRule(kind: .expense, amount: 3000, title: "房租", dayOfMonth: 1)
        let notYet = RecurringRule(kind: .expense, amount: 500, title: "水电", dayOfMonth: 20)
        let disabled = RecurringRule(kind: .income, amount: 1000, title: "固定", dayOfMonth: 1, enabled: false)
        let result = RecurringEngine.dueRules(
            rules: [due, notYet, disabled], generated: [],
            now: date(2026, 12, 10), calendar: cal
        )
        XCTAssertEqual(result.map(\.id), [due.id])

        let generated: Set<String> = [RecurringEngine.generationKey(rule: due, monthKey: "2026-12")]
        XCTAssertTrue(RecurringEngine.dueRules(
            rules: [due], generated: generated, now: date(2026, 12, 10), calendar: cal
        ).isEmpty)
    }

    @MainActor
    func testGenerateDueIsIdempotent() throws {
        let defaults = freshDefaults()
        let rule = RecurringRule(kind: .expense, amount: 3000, title: "房租", dayOfMonth: 1)
        RecurringStore.saveRules([rule], defaults: defaults)
        let container = try ModelContainer(
            for: Performance.self, Expense.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        let context = ModelContext(container)
        let first = RecurringEngine.generateDue(
            context: context, defaults: defaults, now: date(2026, 12, 10), calendar: cal
        )
        let second = RecurringEngine.generateDue(
            context: context, defaults: defaults, now: date(2026, 12, 11), calendar: cal
        )
        XCTAssertEqual(first, 1)
        XCTAssertEqual(second, 0)
        let expenses = try context.fetch(FetchDescriptor<Expense>())
        XCTAssertEqual(expenses.count, 1)
        XCTAssertEqual(expenses.first?.category, "房租")
        XCTAssertEqual(expenses.first?.amount ?? 0, 3000, accuracy: 0.001)
    }

    func testChannelClassification() {
        XCTAssertEqual(PaymentChannel.classify(Performance(amount: 1, note: "", date: date(2026, 12, 1), paymentMethod: "微信")), .wechat)
        XCTAssertEqual(PaymentChannel.classify(Performance(amount: 1, note: "支付宝到账", date: date(2026, 12, 1))), .alipay)
        XCTAssertEqual(PaymentChannel.classify(Performance(amount: 1, note: "现金", date: date(2026, 12, 1))), .cash)
        XCTAssertEqual(PaymentChannel.classify(Performance(amount: 1, note: "", date: date(2026, 12, 1), paymentMethod: "扫呗")), .saobei)
        XCTAssertEqual(PaymentChannel.classify(Performance(amount: 1, note: "门店", date: date(2026, 12, 1))), .other)
    }

    func testMonthlySummaryAndCheckedToggle() {
        let perfs = [
            Performance(amount: 1000, note: "", date: date(2026, 12, 3), paymentMethod: "微信"),
            Performance(amount: 500, note: "", date: date(2026, 12, 4), paymentMethod: "微信"),
            Performance(amount: 800, note: "现金", date: date(2026, 12, 5)),
            Performance(amount: 9999, note: "", date: date(2026, 11, 5), paymentMethod: "微信")
        ]
        let summary = Reconciliation.monthlySummary(performances: perfs, now: date(2026, 12, 10), calendar: cal)
        let wechat = summary.first { $0.channel == .wechat }
        XCTAssertEqual(wechat?.total ?? 0, 1500, accuracy: 0.001)
        XCTAssertEqual(wechat?.count, 2)
        XCTAssertEqual(summary.first { $0.channel == .cash }?.total ?? 0, 800, accuracy: 0.001)

        let defaults = freshDefaults()
        XCTAssertFalse(Reconciliation.isChecked(channel: .wechat, now: date(2026, 12, 10), defaults: defaults))
        Reconciliation.toggleChecked(channel: .wechat, now: date(2026, 12, 10), defaults: defaults)
        XCTAssertTrue(Reconciliation.isChecked(channel: .wechat, now: date(2026, 12, 10), defaults: defaults))
        Reconciliation.toggleChecked(channel: .wechat, now: date(2026, 12, 10), defaults: defaults)
        XCTAssertFalse(Reconciliation.isChecked(channel: .wechat, now: date(2026, 12, 10), defaults: defaults))
    }
}
