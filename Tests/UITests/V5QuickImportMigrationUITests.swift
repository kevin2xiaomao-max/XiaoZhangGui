import XCTest

/// V5 Phase 3 第 6 批（快速记一笔 + 扫呗导入）截图验收。
/// 两 Sheet 此前无截图附件，本文件新建：
/// ① 快速记一笔：经生产深链契约 `xzg://quickrecord` 打开（RootView 呈现），
///    截空态与输入后的识别结果帧（金额行系统数字轨核查）；
///    UI 测试模式下语音不自动启动（生产既有 UITestMode 门控），画面为静态输入态。
/// ② 扫呗导入：经经营页「记一笔」菜单的生产入口打开，截文件选择初始帧。
/// 深色走生产主题路径参数 `v391-force-dark`（与 V391ScreenshotUITests 同机制）。
final class V5QuickImportMigrationUITests: XCTestCase {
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

    // MARK: - 快速记一笔（输入 + 识别结果）

    func testQuickRecordLight() { captureQuickRecord(appearance: "light") }
    func testQuickRecordDark() { captureQuickRecord(appearance: "dark") }

    private func captureQuickRecord(appearance: String) {
        launch(extraArgs: appearance == "dark" ? ["v391-force-dark"] : [])
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "首页未出现")
        app.open(URL(string: "xzg://quickrecord")!)
        XCTAssertTrue(element("sheet.quickRecord").waitForExistence(timeout: 30), "快速记一笔 Sheet 未打开")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch6-quickrecord-empty-\(appearance)")
        // 输入一句带金额的话，识别结果区出现金额行（系统数字轨核查帧）。
        // 定位口径与第 5 批已实证的备忘编辑器用例一致：SwiftUI 输入框经
        // 下标（identifier）按占位文本匹配；label 谓词在本 Sheet 不命中
        // （run 47981243111 实证）。
        let byTextView = app.textViews["例如：今天美团680"]
        let input = byTextView.waitForExistence(timeout: 10)
            ? byTextView
            : app.textFields["例如：今天美团680"]
        XCTAssertTrue(input.waitForExistence(timeout: 20), "输入框未出现")
        input.tap()
        input.typeText("今天美团680")
        XCTAssertTrue(app.staticTexts["金额"].waitForExistence(timeout: 10), "识别结果金额行未出现")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch6-quickrecord-filled-\(appearance)")
    }

    // MARK: - 扫呗导入（初始帧）

    func testSaobeiImportLight() { captureSaobeiImport(appearance: "light") }
    func testSaobeiImportDark() { captureSaobeiImport(appearance: "dark") }

    private func captureSaobeiImport(appearance: String) {
        launch(extraArgs: appearance == "dark" ? ["v391-force-dark"] : [])
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "首页未出现")
        let tab = app.tabBars.buttons["经营"]
        XCTAssertTrue(tab.waitForExistence(timeout: 30), "经营 Tab 未出现")
        tab.tap()
        XCTAssertTrue(element("screen.business").waitForExistence(timeout: 30), "经营页未出现")
        let menu = element("business.menu")
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "记一笔菜单未出现")
        menu.tap()
        let importItem = element("business.import")
        XCTAssertTrue(importItem.waitForExistence(timeout: 10), "扫呗导入菜单项未出现")
        importItem.tap()
        XCTAssertTrue(app.staticTexts["选择扫呗导出文件"].waitForExistence(timeout: 30), "扫呗导入 Sheet 未打开")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch6-saobei-\(appearance)")
    }
}
