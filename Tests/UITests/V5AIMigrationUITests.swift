import XCTest

/// V5 Phase 3 第 7 批（AI 小掌柜呈现层）截图验收。
/// 本文件只做截图取证，不改任何生产代码：
/// ① AI 对话空态帧——QA 画布 + 输入条表面（改前 = ultraThinMaterial 自绘背景；
///    改后 = V5GlassSurface.transient 三档，iOS 26 模拟器为 glassEffect 档）。
/// ② 确认卡帧——发送「今天美团680」经本地解析生成待确认卡（不点确认，
///    只截待确认态）：纸面/确认按钮品牌绿/发送蓝为定案专属值，改前改后应
///    仅金额行字体轨（Georgia → 系统数字）与输入条表面两处已批差异，
///    其余应为噪音级。
/// 打开路径与发送路径均复用 V393SmartOperationsUITests 已实证的生产入口
/// （首页 AI 入口 → ai.input → ai.send）。深色走 `v391-force-dark`。
final class V5AIMigrationUITests: XCTestCase {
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

    private func openAI() {
        if element("ai.input").exists { return }
        if !element("screen.home").exists {
            let homeTab = app.tabBars.buttons["首页"]
            if homeTab.waitForExistence(timeout: 5) { homeTab.tap() }
        }
        if element("v38.home.ai.openSheet").exists {
            element("v38.home.ai.openSheet").tap()
            return
        }
        let entry = element("home.ai")
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "home.ai 入口未找到")
        entry.tap()
        XCTAssertTrue(element("sheet.ai").waitForExistence(timeout: 10))
    }

    // MARK: - AI 对话空态（画布 + 输入条表面）

    func testAIChatLight() { captureChat(appearance: "light") }
    func testAIChatDark() { captureChat(appearance: "dark") }

    private func captureChat(appearance: String) {
        launch(extraArgs: appearance == "dark" ? ["v391-force-dark"] : [])
        openAI()
        XCTAssertTrue(element("ai.input").waitForExistence(timeout: 20), "ai.input 未出现")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch7-ai-chat-\(appearance)")
    }

    // MARK: - 确认卡待确认态（纸面 + 金额行字体轨）

    func testAIConfirmCardLight() { captureCard(appearance: "light") }
    func testAIConfirmCardDark() { captureCard(appearance: "dark") }

    private func captureCard(appearance: String) {
        launch(extraArgs: appearance == "dark" ? ["v391-force-dark"] : [])
        openAI()
        let input = element("ai.input")
        XCTAssertTrue(input.waitForExistence(timeout: 20), "ai.input 未找到")
        input.tap()
        input.typeText("今天美团680")
        let sendButton = app.buttons["ai.send"]
        XCTAssertTrue(sendButton.waitForExistence(timeout: 5), "ai.send 未找到")
        XCTAssertTrue(sendButton.isHittable, "ai.send 不可点击")
        sendButton.tap()
        let card = element("ai.action-card")
        XCTAssertTrue(card.waitForExistence(timeout: 30), "确认卡未出现")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch7-ai-card-\(appearance)")
    }
}
