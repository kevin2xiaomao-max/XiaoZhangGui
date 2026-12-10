import XCTest

/// 日历页 AX3 下日期选择可达。
///
/// V6 Phase 2 第 3 批（2026-12-10 用户裁决删月历月视图）：原密度 chips
/// AX3 回归随月视图一并移除；无障碍字号下日期选择改由纵向周列表承接，
/// 本测试验 AX3 下周列表行可达、可点选且选中态正确。
/// 字号注入沿用字体截图任务验证过的 -UIPreferredContentSizeCategoryName 方式。
final class V39ScheduleAX3UITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = [
            "--ui-testing", "--ui-testing-id", UUID().uuidString,
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL",
        ]
        app.launch()
        app.tabBars.buttons["日历"].tap()
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func isoString(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }

    func testAX3WeekListReachableAndSelectable() {
        // 本周内非今日的一天（周一起始，与生产口径一致）。
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let today = cal.startOfDay(for: Date())
        let offset = (cal.component(.weekday, from: today) - 2 + 7) % 7
        let monday = cal.date(byAdding: .day, value: -offset, to: today)!
        let target = (0..<7)
            .map { cal.date(byAdding: .day, value: $0, to: monday)! }
            .first { !cal.isDate($0, inSameDayAs: today) }!
        let row = element("v6.schedule.day.\(isoString(target))")

        let scroll = app.scrollViews.firstMatch
        var tries = 0
        while !row.isHittable && tries < 10 {
            scroll.swipeUp()
            Thread.sleep(forTimeInterval: 0.3)
            tries += 1
        }
        XCTAssertTrue(row.isHittable, "AX3 下周列表日期行未能滚动到可见")
        row.tap()
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertTrue(row.isSelected, "AX3 下点选后该行必须为选中态")
    }
}
