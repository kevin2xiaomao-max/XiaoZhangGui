import XCTest

/// V6 Phase 1 批 2：品牌启动体验 UI 验收。
///
/// 启动约定：UI 测试模式下首启介绍默认抑制（保全存量 UI 测试直达首页），
/// 仅 `--v6-onboarding` 参数强制展示（DEBUG 门，Release 不存在此路径）。
/// 覆盖立项书第四节：首启展示（5/10 条中的展示侧）、支持跳过、
/// 完成状态持久化（重启不再展示）、设置中重新查看入口。
/// Reduce Motion 降级为决策级单测覆盖（V6LaunchExperienceTests），
/// 系统级开关切换在本 UI 层不驱动。
final class V6LaunchExperienceUITests: XCTestCase {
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

    /// 首启展示品牌页 → 点「跳过」回到首页 → 重启（仍带强制参数）
    /// 不再展示：完成标记已持久化且优先于强制参数。
    /// 带 `--v6-onboarding-reset` 使本条用例自带全新状态（完成标记
    /// 跨测试方法持久，不依赖执行顺序）；重启段不复位，验的正是持久化。
    func testFirstLaunchSkipThenNotShownAgain() {
        launch(extraArgs: ["--v6-onboarding", "--v6-onboarding-reset"])
        XCTAssertTrue(element("v6.launch.brand").waitForExistence(timeout: 30), "首启品牌页未出现")
        XCTAssertTrue(element("v6.launch.skip").exists, "跳过按钮缺失")
        element("v6.launch.skip").tap()
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "跳过后未回到首页")

        app.terminate()
        // 重启段必须摘掉 reset 参数：否则复位会清掉刚落的完成标记，
        // 验不到持久化（强制参数仍保留，验「完成优先于强制」）。
        app.launchArguments = app.launchArguments.filter { $0 != "--v6-onboarding-reset" }
        app.launch()
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "重启后未直达首页")
        XCTAssertFalse(element("v6.launch.skip").exists, "已完成首启介绍，重启后仍展示")
        XCTAssertFalse(element("v6.launch.brand").exists, "已完成首启介绍，重启后仍展示品牌页")
    }

    /// 逐页走完四项能力介绍 → 最后一页「开始使用」回到首页。
    /// 同样带 reset 参数自带全新状态（否则先行用例落下的完成标记
    /// 会让本条的品牌页不再出现——run 48471308688 实证）。
    func testWalkThroughAllPagesAndStart() {
        launch(extraArgs: ["--v6-onboarding", "--v6-onboarding-reset"])
        XCTAssertTrue(element("v6.launch.brand").waitForExistence(timeout: 30), "首启品牌页未出现")
        for pageID in ["v6.launch.page.todo", "v6.launch.page.calendar",
                       "v6.launch.page.business", "v6.launch.page.ai"] {
            element("v6.launch.next").tap()
            XCTAssertTrue(element(pageID).waitForExistence(timeout: 10), "能力页 \(pageID) 未出现")
        }
        element("v6.launch.start").tap()
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "开始使用后未回到首页")
    }

    private func shot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// 日常开屏（V6.1 D-7）：`--v61-splash` 强制展示并停留（DEBUG 采集
    /// 钩子，生产 ≤0.9s 由单测锁定）→ 深/浅截图 → 点按跳过直达首页。
    func testDailySplashSkipAndScreenshots() {
        launch(extraArgs: ["--v61-splash"])
        XCTAssertTrue(element("v61.launch.splash").waitForExistence(timeout: 30),
                      "日常开屏未出现")
        shot("v61-splash-light")
        element("v61.launch.splash").tap()
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30),
                      "点按跳过后未直达首页")

        app.terminate()
        launch(extraArgs: ["--v61-splash", "v391-force-dark"])
        XCTAssertTrue(element("v61.launch.splash").waitForExistence(timeout: 30),
                      "深色日常开屏未出现")
        shot("v61-splash-dark")
        element("v61.launch.splash").tap()
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30),
                      "深色点按跳过后未直达首页")
    }

    /// 设置重看：无强制参数启动（介绍被抑制）→ 我的 → 「产品介绍」行
    /// → 介绍以 sheet 出现 → 跳过关闭后回到我的页。
    func testSettingsReplayEntry() {
        launch()
        XCTAssertTrue(element("screen.home").waitForExistence(timeout: 30), "首页未出现")
        XCTAssertFalse(element("v6.launch.brand").exists, "未强制时不应自动展示介绍")
        element("home.profile").tap()
        XCTAssertTrue(element("screen.profile").waitForExistence(timeout: 30), "我的页未出现")

        let row = element("v6.profile.replayIntro")
        var attempts = 0
        while !row.isHittable && attempts < 8 {
            app.swipeUp()
            attempts += 1
        }
        XCTAssertTrue(row.isHittable, "产品介绍行不可达")
        row.tap()
        XCTAssertTrue(element("v6.launch.brand").waitForExistence(timeout: 15), "设置重看未打开介绍")
        element("v6.launch.skip").tap()
        XCTAssertTrue(element("screen.profile").waitForExistence(timeout: 15), "重看关闭后未回到我的页")
    }
}
