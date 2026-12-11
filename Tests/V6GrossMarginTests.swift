import XCTest
@testable import XiaoZhangGui

/// V6 毛利 B 案测试：标签分类、启用日截断、未分类不进成本、样本门槛。
final class V6GrossMarginTests: XCTestCase {
    private let calendar = Calendar.current

    private func day(_ offset: Int) -> Date {
        calendar.date(byAdding: .day, value: offset,
                      to: calendar.startOfDay(for: Date()))!
    }

    private func expense(_ amount: Double, category: String = "进货",
                         tags: [String] = [], offset: Int = 0) -> Expense {
        let e = Expense(amount: amount, category: category, date: day(offset).addingTimeInterval(3600))
        e.tags = tags
        return e
    }

    func testKindDerivationAndApplying() {
        XCTAssertEqual(GrossMarginTagging.kind(tags: ["成本类"]), .cost)
        XCTAssertEqual(GrossMarginTagging.kind(tags: ["经营类", "房租"]), .operating)
        XCTAssertEqual(GrossMarginTagging.kind(tags: ["成本类", "经营类"]), .cost, "双标签按成本类保守")
        XCTAssertNil(GrossMarginTagging.kind(tags: ["可乐"]))
        XCTAssertEqual(GrossMarginTagging.applying(.operating, to: ["可乐", "成本类"]),
                       ["可乐", "经营类"])
        XCTAssertEqual(GrossMarginTagging.applying(nil, to: ["可乐", "成本类"]), ["可乐"])
    }

    func testDefaultKindMapping() {
        XCTAssertEqual(GrossMarginTagging.defaultKind(forCategory: "进货"), .cost)
        XCTAssertEqual(GrossMarginTagging.defaultKind(forCategory: "房租"), .operating)
        XCTAssertEqual(GrossMarginTagging.defaultKind(forCategory: "水电"), .operating)
        XCTAssertNil(GrossMarginTagging.defaultKind(forCategory: "其他"))
    }

    func testSummaryIdentityAndUnclassifiedNotCost() {
        // 启用日后 category=进货但无标签 → 未分类，绝不推断进成本（闸 3）。
        let performances = [Performance(amount: 1000, note: "", date: day(0).addingTimeInterval(3600))]
        let expenses = [
            expense(400, tags: ["成本类"]),
            expense(200, category: "房租", tags: ["经营类"]),
            expense(100, category: "进货", tags: [])
        ]
        let summary = GrossMarginAggregation.summary(
            performances: performances, expenses: expenses,
            range: (day(-30), day(1)), enabledDay: day(-30))
        XCTAssertEqual(summary.grossMargin, 600, accuracy: 0.001)
        XCTAssertEqual(summary.net, 300, accuracy: 0.001)
        XCTAssertEqual(summary.grossMargin - summary.net,
                       summary.operatingExpense + summary.unclassifiedExpense, accuracy: 0.001)
        XCTAssertEqual(summary.unclassifiedExpense, 100, accuracy: 0.001)
        XCTAssertEqual(summary.grossMarginRate ?? 0, 0.6, accuracy: 0.001)
    }

    func testEnabledDayTruncationBothSides() {
        let performances = [
            Performance(amount: 500, note: "", date: day(-5).addingTimeInterval(3600)),
            Performance(amount: 1000, note: "", date: day(0).addingTimeInterval(3600))
        ]
        let expenses = [
            expense(300, tags: ["成本类"], offset: -5),
            expense(400, tags: ["成本类"], offset: 0)
        ]
        let summary = GrossMarginAggregation.summary(
            performances: performances, expenses: expenses,
            range: (day(-30), day(1)), enabledDay: day(-1))
        XCTAssertEqual(summary.revenue, 1000, accuracy: 0.001)
        XCTAssertEqual(summary.costExpense, 400, accuracy: 0.001)
        XCTAssertEqual(summary.sampleDays, 1)
        XCTAssertFalse(summary.isConclusive)
    }

    func testSampleDaysCumulativeAndZeroRevenueRate() {
        let performances = (0..<8).map {
            Performance(amount: 100, note: "", date: day(-$0).addingTimeInterval(3600))
        }
        let summary = GrossMarginAggregation.summary(
            performances: performances, expenses: [],
            range: (day(0), day(1)), enabledDay: day(-30))
        XCTAssertEqual(summary.sampleDays, 8)
        XCTAssertTrue(summary.isConclusive)

        let empty = GrossMarginAggregation.summary(
            performances: [], expenses: [expense(50, tags: ["成本类"])],
            range: (day(-1), day(1)), enabledDay: day(-1))
        XCTAssertNil(empty.grossMarginRate)
        XCTAssertEqual(empty.grossMargin, -50, accuracy: 0.001)
    }
}
