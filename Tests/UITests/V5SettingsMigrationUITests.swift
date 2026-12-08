import XCTest

/// V5 Phase 3 第 8 批（设置/收尾）截图验收。
/// 本文件只做截图取证，不改任何生产代码：
/// ① 我的页深色帧——V391 截图集只有 profile 浅色帧（v391-profile-light，
///    深/浅对照的浅色侧由该帧在各轮产物中承担），本文件补深色侧。
/// ② 外观设置 Sheet 深/浅帧——此前无截图覆盖；本批动效收编
///    （主题选中 V5Motion.toggle）所在页，取静态终态帧核对版式未漂移。
/// 导航路径复用 V391ScreenshotUITests 已实证入口（home.profile →
/// screen.profile → 「外观」行 → Sheet）。深色走 `v391-force-dark`。
final class V5SettingsMigrationUITests: XCTestCase {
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

    private func openProfile() {
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "首页未出现")
        element("home.profile").tap()
        XCTAssertTrue(element("screen.profile").waitForExistence(timeout: 30), "我的页未出现")
        Thread.sleep(forTimeInterval: 0.5)
    }

    // MARK: - 我的页深色

    func testProfileDark() {
        launch(extraArgs: ["v391-force-dark"])
        openProfile()
        shot("v5-batch8-profile-dark")
    }

    // MARK: - 外观设置 Sheet

    func testAppearanceLight() { captureAppearance(appearance: "light") }
    func testAppearanceDark() { captureAppearance(appearance: "dark") }

    private func captureAppearance(appearance: String) {
        launch(extraArgs: appearance == "dark" ? ["v391-force-dark"] : [])
        openProfile()
        let row = app.staticTexts["外观"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "外观行未出现")
        row.tap()
        XCTAssertTrue(app.staticTexts["选择主题"].waitForExistence(timeout: 15), "外观设置 Sheet 未打开")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch8-appearance-\(appearance)")
    }
}
