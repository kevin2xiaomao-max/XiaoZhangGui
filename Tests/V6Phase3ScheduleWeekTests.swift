import XCTest
@testable import XiaoZhangGui

/// V6 Phase 2 第 3 批（2026-12-10 用户裁决删月历月视图）：
/// - `ScheduleWeek.weekDates` 周条日期派生纯函数（周一起始口径）；
/// - 源码审计：月网格/密度切换/ghost 沉降已删，周条与日程行为面保留。
final class V6Phase3ScheduleWeekTests: XCTestCase {

    private var mondayCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2 // 周一起始，与日程页口径一致
        return cal
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d))!
    }

    func testWeekDatesMondayStartContainsSelectedDay() {
        let cal = mondayCalendar
        // 2026-12-10 是周四，所在周为 12-07（周一）~ 12-13（周日）。
        let dates = ScheduleWeek.weekDates(containing: date(2026, 12, 10, calendar: cal), calendar: cal)
        XCTAssertEqual(dates.count, 7)
        XCTAssertEqual(cal.component(.day, from: dates.first!), 7)
        XCTAssertEqual(cal.component(.weekday, from: dates.first!), 2, "周条首格必须是周一")
        XCTAssertEqual(cal.component(.day, from: dates.last!), 13)
        XCTAssertTrue(dates.contains { cal.isDate($0, inSameDayAs: date(2026, 12, 10, calendar: cal)) })
    }

    func testWeekDatesSundayBelongsToPreviousMondayWeek() {
        let cal = mondayCalendar
        // 2026-12-13 是周日：周一起始口径下仍属 12-07 那一周（末格）。
        let dates = ScheduleWeek.weekDates(containing: date(2026, 12, 13, calendar: cal), calendar: cal)
        XCTAssertEqual(cal.component(.day, from: dates.first!), 7)
        XCTAssertEqual(cal.component(.day, from: dates.last!), 13)
        // 次日周一开启新一周。
        let next = ScheduleWeek.weekDates(containing: date(2026, 12, 14, calendar: cal), calendar: cal)
        XCTAssertEqual(cal.component(.day, from: next.first!), 14)
    }

    func testWeekDatesCrossMonthBoundary() {
        let cal = mondayCalendar
        // 2026-12-31 是周四：周条跨年到 2027-01-03（周日），不截断。
        let dates = ScheduleWeek.weekDates(containing: date(2026, 12, 31, calendar: cal), calendar: cal)
        XCTAssertEqual(dates.count, 7)
        XCTAssertEqual(cal.component(.month, from: dates.first!), 12)
        XCTAssertEqual(cal.component(.day, from: dates.first!), 28)
        XCTAssertEqual(cal.component(.year, from: dates.last!), 2027)
        XCTAssertEqual(cal.component(.day, from: dates.last!), 3)
    }

    func testMonthViewRemovedWeekStripRetained() throws {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let schedule = try String(
            contentsOf: root.appendingPathComponent("XiaoZhangGui/Features/Schedule/ScheduleView.swift"),
            encoding: .utf8
        )
        // 月视图专属面必须已删（用户裁决，非弱化断言）。
        for gone in ["monthGrid", "monthSection", "densityChips", "accessibleMonthList", "settleWeekGhosts"] {
            XCTAssertFalse(schedule.contains(gone), "月视图残留：\(gone)")
        }
        // 周条承接面与日程行为面必须保留。
        for kept in ["weekSection", "accessibleWeekList", "v6.schedule.day.",
                     "V38TodoToggleFlow.begin", "TodoEditorSheet(todo: nil, initialDate: selectedDate)"] {
            XCTAssertTrue(schedule.contains(kept), "日程保留面缺失：\(kept)")
        }
        // 月网格布局文件必须已删除。
        XCTAssertFalse(
            FileManager.default.fileExists(
                atPath: root.appendingPathComponent("XiaoZhangGui/Features/Schedule/V38/V38ScheduleLayout.swift").path
            ),
            "V38ScheduleLayout.swift 必须已删除"
        )
    }
}
