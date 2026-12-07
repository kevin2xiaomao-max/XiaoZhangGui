import XCTest

/// V5 Phase 3 第 3 批（待办/日历）截图验收：补既有截图矩阵唯一缺口——日历深色。
/// 待办深/浅与日历浅色由 V391ScreenshotUITests 的同名附件（v391-todo-light/dark、
/// v391-calendar-month/week-light）在每轮 CI 持续产出，前后对照以同名附件跨轮比对；
/// 本文件只补日历深色（月/周密度）两帧。深色走生产主题路径参数 `v391-force-dark`
/// （与 V391ScreenshotUITests 同机制）。截图以 XCTAttachment 留在 xcresult，不是设计图。
final class V5ScheduleMigrationUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    override func tearDownWithError() throws {
        if let app, app.state != .notRunning { app.terminate() }
    }

    private func launch(extraArgs: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["--ui-testing", "--ui-testing-id", UUID().uuidString] + extraArgs
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testCalendarDark() {
        launch(extraArgs: ["v391-force-dark"])
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "首页未出现")
        let tab = app.tabBars.buttons["日历"]
        XCTAssertTrue(tab.waitForExistence(timeout: 30), "日历 Tab 未出现")
        tab.tap()
        XCTAssertTrue(element("screen.calendar").waitForExistence(timeout: 30), "日历页未出现")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch3-calendar-month-dark")
        if element("v38.schedule.density.week").exists {
            element("v38.schedule.density.week").tap()
            Thread.sleep(forTimeInterval: 0.5)
            shot("v5-batch3-calendar-week-dark")
            element("v38.schedule.density.month").tap()
        }
    }
}
