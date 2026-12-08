import XCTest

/// V5 Phase 3 第 5 批（配送/临期/商品/备忘）截图验收：补既有截图矩阵的两处缺口。
/// 四组页面的常规深/浅帧由 XiaoZhangGuiUISmokeTests 的同名附件
/// （v400-customer/expiry/goods/memo-light/dark）在每轮 CI 持续产出，
/// 前后对照以同名附件跨轮比对；本文件只补：
/// ① 配送「配送中」状态行（青色辖区核查）——种子数据只有待处理行，
///    故经生产推进动作（行内推进按钮 → Repository 唯一状态链）真实流转到配送中再截；
/// ② 备忘正文长文帧（衬线裁决的阅读呈现核查）——种子数据无备忘，
///    故经生产编辑器真实新建一条长正文备忘后回列表截。
/// 深色走生产主题路径参数 `v391-force-dark`（与 V391ScreenshotUITests 同机制）。
final class V5DeliveryMemoMigrationUITests: XCTestCase {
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

    private func tapElement(_ identifier: String) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: 30), "元素未出现: \(identifier)")
        if !target.isHittable {
            for _ in 0..<6 where !target.isHittable { app.swipeUp() }
        }
        XCTAssertTrue(target.isHittable, "元素不可点: \(identifier)")
        target.tap()
    }

    private func goBusinessTab() {
        let tab = app.tabBars.buttons["经营"]
        XCTAssertTrue(tab.waitForExistence(timeout: 30), "经营 Tab 未出现")
        tab.tap()
        XCTAssertTrue(element("screen.business").waitForExistence(timeout: 30), "经营页未出现")
    }

    // MARK: - 配送中状态行（青色辖区）

    func testCustomerDeliveringLight() { captureCustomerDelivering(appearance: "light") }
    func testCustomerDeliveringDark() { captureCustomerDelivering(appearance: "dark") }

    private func captureCustomerDelivering(appearance: String) {
        launch(extraArgs: appearance == "dark" ? ["v391-force-dark"] : [])
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "首页未出现")
        tapElement("home.customer")
        XCTAssertTrue(element("screen.customer").waitForExistence(timeout: 30), "配送页未出现")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch5-customer-pending-\(appearance)")
        // 经生产推进按钮把种子行（待处理）真实流转到配送中。
        let advance = element("customer.advance")
        XCTAssertTrue(advance.waitForExistence(timeout: 10), "推进按钮未出现")
        advance.coordinate(withNormalizedOffset: CGVector(dx: 0.905, dy: 0.5)).tap()
        XCTAssertTrue(app.staticTexts["配送中"].waitForExistence(timeout: 10), "配送中分组未出现")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch5-customer-delivering-\(appearance)")
    }

    // MARK: - 备忘正文长文帧（衬线阅读轨）

    func testMemoLongBodyLight() { captureMemoLongBody(appearance: "light") }
    func testMemoLongBodyDark() { captureMemoLongBody(appearance: "dark") }

    private func captureMemoLongBody(appearance: String) {
        launch(extraArgs: appearance == "dark" ? ["v391-force-dark"] : [])
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "首页未出现")
        goBusinessTab()
        let menu = element("v39.performance.moreMenu")
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "更多菜单未出现")
        menu.tap()
        tapElement("business.memo")
        XCTAssertTrue(element("screen.memo").waitForExistence(timeout: 30), "备忘页未出现")
        // 经生产编辑器新建一条长正文备忘（正文为散文，含金额但非金额领衔）。
        let newButton = app.buttons["新建记录"]
        XCTAssertTrue(newButton.waitForExistence(timeout: 10), "新建记录按钮未出现")
        newButton.tap()
        let titleField = app.textFields["记录标题"]
        XCTAssertTrue(titleField.waitForExistence(timeout: 10), "标题输入框未出现")
        titleField.tap()
        titleField.typeText("供应商调价记录")
        let contentField = app.textViews["记点什么…"].exists
            ? app.textViews["记点什么…"]
            : app.textFields["记点什么…"]
        XCTAssertTrue(contentField.waitForExistence(timeout: 10), "内容输入框未出现")
        contentField.tap()
        contentField.typeText("饮料供应商下周二开始调价，记得提前问一次最新价格。上次结账一共三百八十元，客人说下次配送可以顺便带两包纸巾，冰块也要多备一些，旺季周末用量明显变大，别等到临时缺货再打电话催。")
        let save = app.navigationBars.buttons["保存"]
        XCTAssertTrue(save.waitForExistence(timeout: 10), "保存按钮未出现")
        save.tap()
        XCTAssertTrue(app.staticTexts["供应商调价记录"].waitForExistence(timeout: 15), "新备忘未回到列表")
        Thread.sleep(forTimeInterval: 0.5)
        shot("v5-batch5-memo-longbody-\(appearance)")
    }
}
