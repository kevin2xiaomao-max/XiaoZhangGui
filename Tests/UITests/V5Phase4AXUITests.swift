import XCTest

/// V5 Phase 4 · 材质三档与动效的无障碍代码路径模拟验证（规划 §3.3 口径）。
/// 本文件只做截图取证，不改任何生产代码：
/// - Reduce Transparency 帧：经启动参数 `v5-sim-reduce-transparency` 把 SwiftUI
///   环境值在根视图注入为 true（`V5AXSimulationOptions`，DEBUG + UI 测试模式
///   限定），使首页玻璃面（V38HomeGlassSurface → V5GlassSurface.transient）与
///   AI 输入条（V5GlassSurface.transient）走 RT 实色档，截图核对实色呈现与
///   版式不漂移。
/// - Reduce Motion 帧：经 `v5-sim-reduce-motion` 同理注入，截首页/AI 的静态
///   终态帧，核对 RM 代码路径下版式完整。
/// 口径声明：以上均为「代码路径模拟，非系统级开启」；系统级开启的真实观感
/// 属真机验收清单，不在此口径内宣称。真机呈现 NOT RUN。
final class V5Phase4AXUITests: XCTestCase {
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

    private func waitHome() {
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "首页未出现")
        Thread.sleep(forTimeInterval: 0.5)
    }

    private func openAI() {
        if element("ai.input").exists { return }
        if element("v38.home.ai.openSheet").exists {
            element("v38.home.ai.openSheet").tap()
            return
        }
        let entry = element("home.ai")
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "home.ai 入口未找到")
        entry.tap()
        XCTAssertTrue(element("sheet.ai").waitForExistence(timeout: 10))
    }

    // MARK: - Reduce Transparency（代码路径模拟）

    func testHomeReduceTransparencyLight() {
        launch(extraArgs: ["v5-sim-reduce-transparency"])
        waitHome()
        shot("v5-phase4-home-rt-light")
    }

    func testHomeReduceTransparencyDark() {
        launch(extraArgs: ["v5-sim-reduce-transparency", "v391-force-dark"])
        waitHome()
        shot("v5-phase4-home-rt-dark")
    }

    func testAIChatReduceTransparencyLight() {
        launch(extraArgs: ["v5-sim-reduce-transparency"])
        waitHome()
        openAI()
        XCTAssertTrue(element("ai.input").waitForExistence(timeout: 20), "ai.input 未出现")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-phase4-ai-rt-light")
    }

    // MARK: - Reduce Motion（代码路径模拟）

    func testHomeReduceMotionLight() {
        launch(extraArgs: ["v5-sim-reduce-motion"])
        waitHome()
        shot("v5-phase4-home-rm-light")
    }

    func testAIChatReduceMotionLight() {
        launch(extraArgs: ["v5-sim-reduce-motion"])
        waitHome()
        openAI()
        XCTAssertTrue(element("ai.input").waitForExistence(timeout: 20), "ai.input 未出现")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-phase4-ai-rm-light")
    }
}
