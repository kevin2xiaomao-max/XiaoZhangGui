import UIKit
import XCTest

/// 日历（日程）生产级 UI 测试。
///
/// V6 Phase 2 第 3 批（2026-12-10 用户裁决删月历月视图）：原月/周密度
/// 锚点测试随月网格一并移除；本文件改验周条承接的日期选择行为：
/// - 点按本周内其他日期可正常移动选中（原有选择路由不变）
/// - 上一周/下一周导航按 7 天移动选中日期，往返不漂移
/// - Light/Dark 截图为真实渲染（像素亮度断言 + keepAlways 附件）
final class V38ScheduleRebuildUITests: XCTestCase {
    private var app: XCUIApplication!

    override func tearDownWithError() throws {
        if let app, app.state != .notRunning {
            app.terminate()
        }
    }

    private func launch(extraArguments: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-id", UUID().uuidString] + extraArguments
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        openCalendarTab()
    }

    private func openCalendarTab() {
        app.tabBars.buttons["日历"].tap()
        XCTAssertTrue(
            element(V371AccessibilityIDCompat.screenCalendar).waitForExistence(timeout: 10),
            "日历页未出现"
        )
    }

    // MARK: - Helpers

    /// 与 R1 一致：用 `.any` 匹配 identifier，避免容器类型差异。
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

    private func dayCell(_ date: Date) -> XCUIElement {
        element("v6.schedule.day.\(isoString(date))")
    }

    /// 周条位于页面顶部（masthead 下方），等其导航入口出现即可。
    private func waitForWeekStrip() {
        XCTAssertTrue(
            element("v6.schedule.nextWeek").waitForExistence(timeout: 10),
            "周条未出现"
        )
    }

    /// 周一起始的本周 7 天（与生产 ScheduleWeek 同口径，测试侧独立复算）。
    private func currentWeekDates() -> [Date] {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        let today = cal.startOfDay(for: Date())
        let offset = (cal.component(.weekday, from: today) - 2 + 7) % 7
        let monday = cal.date(byAdding: .day, value: -offset, to: today)!
        return (0..<7).map { cal.date(byAdding: .day, value: $0, to: monday)! }
    }

    /// masthead 大日期文本（如「10月22日」）：`selectedDate` 的生产 UI 直接信号，
    /// 作为选中日期未漂移的行为级共证（不单独依赖 isSelected trait 反射）。
    private func mastheadShows(_ date: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 1
        let text = "\(cal.component(.month, from: date))月\(cal.component(.day, from: date))日"
        return app.staticTexts[text].exists
    }

    // MARK: - 选择路由不变：点按本周内其他日期移动选中

    func testWeekStripSelectingAnotherDayMovesSelection() {
        launch()
        waitForWeekStrip()

        let cal = Calendar(identifier: .gregorian)
        let today = Date()
        // 目标：本周内非今日的一天（周条同屏可见）。
        let target = currentWeekDates().first { !cal.isDate($0, inSameDayAs: today) }!
        let targetCell = dayCell(target)
        XCTAssertTrue(targetCell.waitForExistence(timeout: 10), "目标日期格未找到")
        targetCell.tap()
        Thread.sleep(forTimeInterval: 0.6)
        // 行为共证先于 trait 断言：masthead 大日期应已切换为目标日期
        // （selectedDate 的生产 UI 直接信号）。
        XCTAssertTrue(mastheadShows(target), "点按后 masthead 未切换到目标日期")
        XCTAssertTrue(targetCell.isSelected, "点按后选中未移动到目标日期")
        XCTAssertFalse(dayCell(today).isSelected, "原今日格仍显示为选中")
    }

    // MARK: - 周导航：±7 天移动选中，往返不漂移

    func testWeekNavigationMovesSelectedDateBySevenDays() {
        launch()
        waitForWeekStrip()
        let todayButton = app.buttons["回到今天"]
        XCTAssertTrue(todayButton.waitForExistence(timeout: 10))
        todayButton.tap()
        Thread.sleep(forTimeInterval: 0.5)

        let cal = Calendar(identifier: .gregorian)
        let today = Date()
        let nextWeekDay = cal.date(byAdding: .day, value: 7, to: today)!

        element("v6.schedule.nextWeek").tap()
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertTrue(mastheadShows(nextWeekDay), "下一周后 masthead 未移动到 +7 天")
        XCTAssertTrue(dayCell(nextWeekDay).isSelected, "下一周后选中格未落在 +7 天")

        element("v6.schedule.prevWeek").tap()
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertTrue(mastheadShows(today), "上一周往返后 masthead 未回到今天")
        XCTAssertTrue(dayCell(today).isSelected, "上一周往返后选中格未回到今天")
    }

    // MARK: - Light/Dark 真实截图（像素亮度断言 + 附件）

    func testScheduleLightDarkScreenshots() {
        // Light（默认外观：跟随系统，CI 模拟器为浅色）
        launch()
        waitForWeekStrip()
        let lightShot = app.screenshot()
        attach(lightShot, name: "v6-schedule-week-light")
        let lightLuminance = meanLuminance(of: lightShot)
        XCTAssertGreaterThan(lightLuminance, 0.7, "Light 截图亮度异常（疑似非浅色渲染）：\(lightLuminance)")

        // Dark：走 App 生产路径切外观（我的 → 显示模式 → 深色模式，
        // 即 AppSettings.themeMode，切换立即生效）。启动参数
        // `-AppleInterfaceStyle` / XCUIDevice.appearance 在本 harness 下
        // 不传导到本 App 渲染——run 39794952408 实测其 Dark 截图亮度
        // 0.9446 ≈ Light（假 Dark），与 R2 run 39815551862 实测一致。
        setDisplayMode("深色模式")
        openCalendarTab()
        waitForWeekStrip()
        let darkShot = app.screenshot()
        attach(darkShot, name: "v6-schedule-week-dark")
        let darkLuminance = meanLuminance(of: darkShot)
        XCTAssertLessThan(darkLuminance, 0.45, "Dark 截图未真生效（疑似未渲染深色）：\(darkLuminance)")

        // themeMode 持久化在 UserDefaults：恢复「跟随系统」，不污染后续测试。
        setDisplayMode("跟随系统")
    }

    /// 经生产 UI 设置显示模式：首页头像 → 我的 → 显示模式 sheet → 选项
    /// （选后自动关闭）→ 返回首页根部。与 R2 已验证实现同构。
    private func setDisplayMode(_ optionLabel: String) {
        let homeTab = app.tabBars.buttons["首页"]
        if homeTab.exists { homeTab.tap() }
        if element("screen.profile").exists {
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists { back.tap() }
        }
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 5), "未回到首页")
        element("home.profile").tap()
        XCTAssertTrue(element("screen.profile").waitForExistence(timeout: 5), "我的页未出现")
        tapLabeled("显示模式")
        tapLabeled(optionLabel)
        // 选项点击后 sheet 自动 dismiss：等选项元素消失，再返回首页根部。
        XCTAssertTrue(
            waitUntil(timeout: 5) { !self.labeledElement(optionLabel).exists },
            "显示模式 sheet 未关闭"
        )
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.exists { back.tap() }
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 5), "未返回首页")
    }

    /// WorkRow 的按钮 label 会拼上 trailing 值（如「显示模式 跟随系统」），用 BEGINSWITH 匹配。
    private func labeledElement(_ label: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", label)).firstMatch
    }

    /// 按 label 前缀点按按钮（WorkRow 等无 identifier 的行）。
    private func tapLabeled(_ label: String) {
        let target = labeledElement(label)
        XCTAssertTrue(target.waitForExistence(timeout: 5), "未找到元素：\(label)")
        target.tap()
    }

    private func waitUntil(timeout: TimeInterval = 8, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return condition()
    }

    private func attach(_ screenshot: XCUIScreenshot, name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// 截图整体平均亮度（0–1）：把截图缩绘到 16×16 位图后按 Rec.709 加权。
    /// 与 R2 已验证实现相同（全图均值，避免采样点落在控件/文字上失真）。
    private func meanLuminance(of screenshot: XCUIScreenshot) -> Double {
        guard let cgImage = screenshot.image.cgImage else { return -1 }
        let side = 16
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let context = CGContext(
            data: &pixels,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return -1 }
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
        var sum = 0.0
        for index in stride(from: 0, to: pixels.count, by: 4) {
            sum += 0.2126 * Double(pixels[index])
                + 0.7152 * Double(pixels[index + 1])
                + 0.0722 * Double(pixels[index + 2])
        }
        return sum / Double(side * side) / 255.0
    }
}

/// 测试内对生产 identifier 的引用（避免在测试 target 里重复硬编码主串）。
private enum V371AccessibilityIDCompat {
    static let screenCalendar = "screen.calendar"
}
