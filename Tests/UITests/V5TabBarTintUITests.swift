import XCTest

/// V5 Phase 3 第 1 批（导航 L1）截图验收：底栏 tint 的裁决 A 案双状态。
/// - 默认态（AccentTheme 仍为出厂默认）：底栏选中态应呈品牌绿
///   （`V5Tokens.accent`，Light #146B52 / Dark #2FBF71）。
/// - 自选覆盖态：经生产设置路径（我的 → 外观 → 主题卡）自选「珊瑚」后，
///   底栏应被自选主题调色板覆盖（A 案：自选优先）。
/// 用例结束前恢复出厂默认主题（霁蓝），不污染同轮其他用例的 App 状态。
/// 深色截图走生产主题路径参数 `v391-force-dark`（与 V391ScreenshotUITests 同机制，
/// 非 XCUIDevice.appearance）。截图以 XCTAttachment 留在 xcresult，不是设计图。
final class V5TabBarTintUITests: XCTestCase {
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

    private func button(labelContaining text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func button(labelBeginningWith text: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    /// 我的 → 外观 → 点主题卡 → 完成 → 返回首页。全程走生产设置路径。
    private func pickAccentTheme(cardLabelPrefix: String) {
        element("home.profile").tap()
        waitFor("screen.profile")
        let appearanceRow = button(labelContaining: "外观")
        XCTAssertTrue(appearanceRow.waitForExistence(timeout: 10), "外观设置行未出现")
        if !appearanceRow.isHittable {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        appearanceRow.tap()
        let card = button(labelBeginningWith: cardLabelPrefix)
        XCTAssertTrue(card.waitForExistence(timeout: 10), "主题卡未出现: \(cardLabelPrefix)")
        if !card.isHittable {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        card.tap()
        Thread.sleep(forTimeInterval: 0.5)
        let done = app.buttons["完成"]
        XCTAssertTrue(done.waitForExistence(timeout: 10), "外观 Sheet 完成按钮未出现")
        done.tap()
        Thread.sleep(forTimeInterval: 0.5)
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 10), "我的页返回按钮未出现")
        back.tap()
        waitFor("screen.home")
        Thread.sleep(forTimeInterval: 0.5)
    }

    func testTabBarTintDefaultAndCustomOverride() {
        launch()
        waitFor("screen.home")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch1-tabbar-default-light")

        // 自选覆盖：珊瑚与品牌绿色相差异显著，截图可直接辨认覆盖生效。
        pickAccentTheme(cardLabelPrefix: "主题 珊瑚")
        shot("v5-batch1-tabbar-custom-light")

        // 恢复出厂默认（霁蓝 = AccentTheme.default），底栏回到品牌绿默认态。
        pickAccentTheme(cardLabelPrefix: "主题 霁蓝")
        shot("v5-batch1-tabbar-restored-light")
    }

    func testTabBarTintDefaultDark() {
        launch(extraArgs: ["v391-force-dark"])
        waitFor("screen.home")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch1-tabbar-default-dark")
    }
}
