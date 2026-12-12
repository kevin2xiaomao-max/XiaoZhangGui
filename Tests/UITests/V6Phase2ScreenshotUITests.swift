import XCTest

/// V6 Phase 2 第 1 批截图验收：待办页 / 日历页迁移 V6Tokens 后的真实模拟器渲染，
/// 截图以 XCTAttachment 留在 xcresult（沿 V391ScreenshotUITests 既有机制）。
/// 覆盖：待办（浅/深）、日历周条（浅/深；V6 批 3 月视图已删）。深色走生产主题路径
/// （`v391-force-dark` 启动参数，不写 UserDefaults）。
/// 用例同时断言两页关键元素仍在（页面根标识、待办概览句、日历周条导航）。
final class V6Phase2ScreenshotUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        launch()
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

    private func relaunch(extraArgs: [String] = []) {
        if app.state != .notRunning { app.terminate() }
        launch(extraArgs: extraArgs)
    }

    private func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func waitFor(_ identifier: String, timeout: TimeInterval = 30) {
        XCTAssertTrue(element(identifier).waitForExistence(timeout: timeout),
                      "元素未出现: \(identifier)")
    }

    private func shot(_ name: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func goTab(_ label: String, screen: String) {
        let tab = app.tabBars.buttons[label]
        XCTAssertTrue(tab.waitForExistence(timeout: 30), "Tab 未出现: \(label)")
        tab.tap()
        waitFor(screen)
        Thread.sleep(forTimeInterval: 0.5)
    }

    // MARK: - 浅色

    func testV6TodoCalendarLight() {
        waitFor("screen.home")
        goTab("待办", screen: "screen.todo")
        // 待办页关键元素：概览句仍在（V6.1 B2 顶部重组后，V61-013）。
        waitFor("v61.todo.overview")
        shot("v6-todo-light")
        goTab("日历", screen: "screen.calendar")
        // 日历页关键元素：周条导航仍在（V6 批 3 月视图删除后承接日期选择）。
        waitFor("v6.schedule.nextWeek")
        shot("v6-schedule-light")
    }

    // MARK: - 批 2：备忘 / 经营（浅色）

    private func goMemoFromBusiness() {
        goTab("经营", screen: "screen.business")
        // 经营页关键元素：Hero 头卡仍在（V6 令牌迁移后业务结构不变）。
        waitFor("v38.performance.hero")
        let more = element("v39.performance.moreMenu")
        XCTAssertTrue(more.waitForExistence(timeout: 30), "经营页更多菜单未出现")
        more.tap()
        let memoItem = element("business.memo")
        XCTAssertTrue(memoItem.waitForExistence(timeout: 30), "记录入口未出现")
        memoItem.tap()
        waitFor("screen.memo")
        Thread.sleep(forTimeInterval: 0.5)
    }

    func testV6BusinessMemoLight() {
        waitFor("screen.home")
        goTab("经营", screen: "screen.business")
        waitFor("v38.performance.hero")
        shot("v6-business-light")
        goMemoFromBusiness()
        shot("v6-memo-light")
    }

    // MARK: - 批 2：备忘 / 经营（深色）

    func testV6BusinessMemoDark() {
        relaunch(extraArgs: ["v391-force-dark"])
        waitFor("screen.home")
        goTab("经营", screen: "screen.business")
        waitFor("v38.performance.hero")
        shot("v6-business-dark")
        goMemoFromBusiness()
        shot("v6-memo-dark")
    }

    // MARK: - 深色（生产主题路径覆盖）

    func testV6TodoCalendarDark() {
        relaunch(extraArgs: ["v391-force-dark"])
        waitFor("screen.home")
        goTab("待办", screen: "screen.todo")
        waitFor("v61.todo.overview")
        shot("v6-todo-dark")
        goTab("日历", screen: "screen.calendar")
        waitFor("v6.schedule.nextWeek")
        shot("v6-schedule-dark")
    }
}
