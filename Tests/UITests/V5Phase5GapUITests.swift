import XCTest

/// V5 Phase 5 截图全集缺口补拍（只增用例）：§4.2 的 17 个验收面中，
/// 「交易记录」与「付款码」此前无命名截图附件（冒烟测试只做导航断言）。
/// 导航路径均复用既有实证：经营页记录列表「查看全部」→ screen.transactions；
/// 首页头像 → 我的页 → profile.paymentCodes → screen.paymentCodes（冒烟同路）。
/// 深色沿用 V391 的 v391-force-dark 启动参数路径，不写 UserDefaults。
final class V5Phase5GapUITests: XCTestCase {
    private var app: XCUIApplication!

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
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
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

    private func openTransactions() {
        goTab("经营", screen: "screen.business")
        // 经营页为长页（Hero/趋势/来源/明细），「查看全部」在记录列表末尾，
        // 约需 5–6 次上滑；以任意后代元素 label 匹配（NavigationLink 元素类型不限 buttons）。
        let all = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '查看全部'")).firstMatch
        for _ in 0..<8 {
            if all.exists && all.isHittable { break }
            app.swipeUp()
            Thread.sleep(forTimeInterval: 0.4)
        }
        XCTAssertTrue(all.waitForExistence(timeout: 10), "交易记录「查看全部」入口未出现")
        if !all.isHittable { app.swipeUp(); Thread.sleep(forTimeInterval: 0.4) }
        all.tap()
        waitFor("screen.transactions")
        Thread.sleep(forTimeInterval: 0.5)
    }

    private func openPaymentCodes() {
        element("home.profile").tap()
        waitFor("screen.profile")
        app.swipeUp()
        let row = element("profile.paymentCodes")
        XCTAssertTrue(row.waitForExistence(timeout: 10), "收款码行未出现")
        row.tap()
        if !element("screen.paymentCodes").waitForExistence(timeout: 8) {
            let back = app.navigationBars.buttons.firstMatch
            if back.exists { back.tap() }
            waitFor("screen.profile")
            element("profile.paymentCodes").tap()
            XCTAssertTrue(element("screen.paymentCodes").waitForExistence(timeout: 8),
                          "收款码页重试后仍未出现")
        }
        Thread.sleep(forTimeInterval: 0.5)
    }

    private func backToHome() {
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 10), "返回按钮未出现")
        back.tap()
        goTab("首页", screen: "screen.home")
    }

    func testGapSurfacesLight() {
        launch()
        waitFor("screen.home")
        openTransactions()
        shot("v5-phase5-transactions-light")
        backToHome()
        openPaymentCodes()
        shot("v5-phase5-payment-light")
    }

    func testGapSurfacesDark() {
        launch(extraArgs: ["v391-force-dark"])
        waitFor("screen.home")
        openTransactions()
        shot("v5-phase5-transactions-dark")
        backToHome()
        openPaymentCodes()
        shot("v5-phase5-payment-dark")
    }
}
