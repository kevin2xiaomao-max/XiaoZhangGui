import XCTest
@testable import XiaoZhangGui

/// V6.1 B2 · 待办重设计派生层单测（V61-013…022，D-5/D-6）。
///
/// 只验派生查询/概览句/改期目标等纯逻辑：按日选日（含未来日期）、无日期任务
/// 语义不变、逾期天数、快速添加默认今天、概览句计数口径与 TodoCounts 一致。
/// 不触 Schema / Repository；既有 TodoFilter/TodoCounts 口径由原测试继续把守。
final class V61TodoB2Tests: XCTestCase {

    private let cal = Calendar.current

    private func day(_ offset: Int, hour: Int = 9, from now: Date) -> Date {
        let base = cal.date(byAdding: .day, value: offset, to: now.startOfDay)!
        return cal.date(bySettingHour: hour, minute: 0, second: 0, of: base)!
    }

    // MARK: - D-5：备忘 Tab 已移除

    func testTodoTabHasNoRecordsCase() {
        XCTAssertEqual(TodoTab.allCases.map(\.rawValue), ["今天", "明天", "逾期", "已完成"],
                       "D-5：待办页不再有备忘 Tab（备忘录走独立入口，业务不动）")
    }

    // MARK: - D-6：周条带选日支持未来日期，无日期语义不变

    func testPendingOnFutureDayOnlyThatDay() {
        let now = Date()
        let todos = [
            Todo(title: "今天", dueDate: day(0, from: now)),
            Todo(title: "三天后", dueDate: day(3, from: now)),
            Todo(title: "三天后晚", dueDate: day(3, hour: 20, from: now)),
            Todo(title: "无日期"),
            Todo(title: "已完成未来", dueDate: day(3, from: now), isCompleted: true),
        ]
        let future = TodoDayQuery.pending(on: day(3, from: now), in: todos, now: now)
        XCTAssertEqual(future.map(\.title), ["三天后", "三天后晚"],
                       "未来日期只显该日未完成，不含无日期/已完成")
    }

    func testPendingOnTodayIncludesUndated() {
        let now = Date()
        let todos = [
            Todo(title: "今天", dueDate: day(0, from: now)),
            Todo(title: "无日期"),
            Todo(title: "明天", dueDate: day(1, from: now)),
            Todo(title: "逾期", dueDate: day(-1, from: now)),
        ]
        let today = TodoDayQuery.pending(on: now, in: todos, now: now)
        XCTAssertEqual(Set(today.map(\.title)), ["今天", "无日期"],
                       "无日期任务仍归今天（语义不变），逾期单独置顶组不混入时段组")
        XCTAssertEqual(today.count,
                       TodoFilter.todos(for: .today, in: todos, now: now).count,
                       "今天视图计数与既有 TodoFilter.today 口径一致")
    }

    func testCompletedOnDayForFoldedGroup() {
        let now = Date()
        let todos = [
            Todo(title: "今天截止已完成", dueDate: day(0, from: now),
                 isCompleted: true, completedAt: day(0, hour: 10, from: now)),
            Todo(title: "无日期今天完成", isCompleted: true,
                 completedAt: day(0, hour: 11, from: now)),
            Todo(title: "昨天完成", dueDate: day(-1, from: now),
                 isCompleted: true, completedAt: day(-1, hour: 10, from: now)),
            Todo(title: "未完成", dueDate: day(0, from: now)),
        ]
        let done = TodoDayQuery.completed(on: now, in: todos, now: now)
        XCTAssertEqual(Set(done.map(\.title)), ["今天截止已完成", "无日期今天完成"],
                       "今天折叠组含今天截止与今天完成的事项，可撤销")
        let yesterday = TodoDayQuery.completed(on: day(-1, from: now), in: todos, now: now)
        XCTAssertEqual(yesterday.map(\.title), ["昨天完成"])
    }

    // MARK: - 逾期天数（V61-015）

    func testOverdueDays() {
        let now = Date()
        XCTAssertEqual(TodoDayQuery.overdueDays(
            for: Todo(title: "昨天", dueDate: day(-1, hour: 23, from: now)), now: now), 1)
        XCTAssertEqual(TodoDayQuery.overdueDays(
            for: Todo(title: "三天前", dueDate: day(-3, from: now)), now: now), 3)
        XCTAssertEqual(TodoDayQuery.overdueDays(
            for: Todo(title: "今天", dueDate: day(0, hour: 0, from: now)), now: now), 0,
            "今天截止不算逾期")
        XCTAssertEqual(TodoDayQuery.overdueDays(
            for: Todo(title: "无日期"), now: now), 0)
        XCTAssertEqual(TodoDayQuery.overdueDays(
            for: Todo(title: "已完成逾期", dueDate: day(-2, from: now),
                      isCompleted: true), now: now), 0,
            "已完成不计逾期")
    }

    // MARK: - 全部范围分组

    func testAllGroupsOrderAndMembership() {
        let now = Date()
        let todos = [
            Todo(title: "无日期"),
            Todo(title: "更晚", dueDate: day(5, from: now)),
            Todo(title: "明天", dueDate: day(1, from: now)),
            Todo(title: "今天", dueDate: day(0, from: now)),
            Todo(title: "逾期", dueDate: day(-2, from: now)),
            Todo(title: "已完成", dueDate: day(0, from: now), isCompleted: true),
        ]
        let groups = TodoDayQuery.allGroups(in: todos, now: now)
        XCTAssertEqual(groups.map(\.label), ["逾期", "今天", "明天", "更晚", "待安排"])
        XCTAssertEqual(groups.flatMap(\.items).map(\.title),
                       ["逾期", "今天", "明天", "更晚", "无日期"])
    }

    // MARK: - D-6：快速添加默认今天 / 改期保留时分

    func testQuickAddDefaultsToTodayNine() {
        let now = Date()
        let due = TodoDayQuery.quickAddDueDate(now: now)
        XCTAssertTrue(due.isSameDay(as: now), "快速添加默认今天（D-6）")
        XCTAssertEqual(cal.component(.hour, from: due), 9)
        XCTAssertEqual(cal.component(.minute, from: due), 0)
    }

    func testRescheduleKeepsTimeOfDay() {
        let now = Date()
        let todo = Todo(title: "配送", dueDate: day(-1, hour: 15, from: now))
        let tomorrow = TodoDayQuery.rescheduledDate(for: todo, offsetDays: 1, now: now)
        XCTAssertTrue(tomorrow.isSameDay(as: day(1, from: now)))
        XCTAssertEqual(cal.component(.hour, from: tomorrow), 15, "改期保留原时分")
        let undated = Todo(title: "无日期")
        let nextWeek = TodoDayQuery.rescheduledDate(for: undated, offsetDays: 7, now: now)
        XCTAssertTrue(nextWeek.isSameDay(as: day(7, from: now)))
        XCTAssertEqual(cal.component(.hour, from: nextWeek), 9, "无日期改期默认 09:00")
    }

    // MARK: - 概览句（V61-013，计数口径与 TodoCounts 一致）

    func testOverviewTodayWithOverdue() {
        let now = Date()
        let todos = [
            Todo(title: "今天1", dueDate: day(0, from: now)),
            Todo(title: "今天2", dueDate: day(0, hour: 14, from: now)),
            Todo(title: "无日期"),
            Todo(title: "逾期", dueDate: day(-1, from: now)),
            Todo(title: "完成", isCompleted: true),
        ]
        let counts = TodoCounts.build(todos: todos, now: now)
        let overview = TodoOverview.build(
            scope: .day(now), counts: counts,
            dayPendingCount: TodoDayQuery.pendingCount(on: now, in: todos, now: now),
            now: now)
        XCTAssertEqual(overview.mainText, "今天 3 件")
        XCTAssertEqual(overview.overdueText, "逾期 1 件")
        XCTAssertTrue(overview.fullText.hasSuffix("· 今天 3 件，逾期 1 件"))
    }

    func testOverviewFutureDayAndScopes() {
        let now = Date()
        let todos = [
            Todo(title: "三天后", dueDate: day(3, from: now)),
            Todo(title: "逾期", dueDate: day(-1, from: now)),
        ]
        let counts = TodoCounts.build(todos: todos, now: now)
        let future = TodoOverview.build(
            scope: .day(day(3, from: now)), counts: counts,
            dayPendingCount: 1, now: now)
        XCTAssertEqual(future.mainText, "1 件待办")
        XCTAssertNil(future.overdueText, "非今天视图不重复播报逾期")
        let all = TodoOverview.build(scope: .all, counts: counts,
                                     dayPendingCount: 0, now: now)
        XCTAssertEqual(all.mainText, "全部未完成 2 件")
        XCTAssertEqual(all.overdueText, "逾期 1 件")
        let overdue = TodoOverview.build(scope: .overdue, counts: counts,
                                         dayPendingCount: 0, now: now)
        XCTAssertEqual(overdue.mainText, "逾期 1 件")
        XCTAssertNil(overdue.overdueText)
    }

    func testOverviewEmptyToday() {
        let now = Date()
        let counts = TodoCounts.build(todos: [], now: now)
        let overview = TodoOverview.build(scope: .day(now), counts: counts,
                                          dayPendingCount: 0, now: now)
        XCTAssertEqual(overview.mainText, "今天暂无待办")
        XCTAssertNil(overview.overdueText, "零逾期不播报（旧三联零值染绿问题不回归）")
    }
}
