import XCTest

/// V5 Phase 3 第 2 批（首页/晨报）截图验收：晨报详情 Sheet 迁移后形态。
/// 首页本体深/浅截图由 V391ScreenshotUITests 的同名附件（v391-home-light/dark）
/// 在每轮 CI 持续产出，本批前后对照以第 1 批 run 与本批 run 的同名附件为准；
/// 本文件只补晨报 Sheet 这一既有截图矩阵未覆盖的表面（卡片点开 → 详情 Sheet）。
/// 深色走生产主题路径参数 `v391-force-dark`（与 V391ScreenshotUITests 同机制）。
/// 截图以 XCTAttachment 留在 xcresult，不是设计图。
final class V5HomeMigrationUITests: XCTestCase {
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

    private func openBriefSheetAndShot(_ name: String) {
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "首页未出现")
        let card = element("v39.morningBrief.card")
        XCTAssertTrue(card.waitForExistence(timeout: 15), "晨报卡未出现")
        if !card.isHittable {
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        card.tap()
        XCTAssertTrue(app.navigationBars["掌柜晨报"].waitForExistence(timeout: 15), "晨报 Sheet 未打开")
        Thread.sleep(forTimeInterval: 0.5)
        shot(name)
    }

    func testMorningBriefSheetLight() {
        launch()
        openBriefSheetAndShot("v5-batch2-brief-sheet-light")
    }

    func testMorningBriefSheetDark() {
        launch(extraArgs: ["v391-force-dark"])
        openBriefSheetAndShot("v5-batch2-brief-sheet-dark")
    }
}
