import XCTest
import UIKit

/// V5 Phase 2 · GlassLab 隔离实验页（`--glass-lab`）的截图与交互门禁。
///
/// 每个实验一个独立 test 方法（独立提交、独立 CI 定位），附件命名
/// `v5-phase2-<实验>-<light|dark>[-rt|-rm]`（keepAlways）。深/浅两轮用
/// 实验页自带外观分段控件切换（GlassLab 会话以实验页替代 RootView，
/// 生产导航不存在，无从走生产主题路径；分段控件最终驱动同一个
/// `\.colorScheme` 环境信号），且每轮带全图平均亮度断言防「假深色」
/// （run 39794952408 教训）。
///
/// RT/RM 在本套件中以实验页「模拟开关」走代码路径并截图（附件带
/// -rt/-rm 后缀），是代码路径模拟，不是系统级设置实测；系统级
/// Reduce Transparency / Reduce Motion 实测属真机/人工验收。
final class GlassLabUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        if let app, app.state != .notRunning {
            app.terminate()
        }
    }

    // MARK: - 提交 0：色板对照 + 字体中文渲染对照

    func testPhase2PaletteAndFont() {
        launchGlassLab()
        XCTAssertTrue(
            element("v5.glasslab.root").waitForExistence(timeout: 15),
            "GlassLab 实验页未打开（--glass-lab 入口未生效）"
        )

        // 浅色轮
        var shot = captureZone("v5.phase2.palette", name: "v5-phase2-palette-light")
        XCTAssertGreaterThan(meanLuminance(of: shot), 0.55, "浅色截图亮度异常：\(meanLuminance(of: shot))")
        captureZone("v5.phase2.font", name: "v5-phase2-font-light")

        // 深色轮
        scrollToTop()
        tapSchemeButton("深色")
        Thread.sleep(forTimeInterval: 0.8)
        shot = captureZone("v5.phase2.palette", name: "v5-phase2-palette-dark")
        XCTAssertLessThan(meanLuminance(of: shot), 0.45, "深色截图未真生效：\(meanLuminance(of: shot))")
        captureZone("v5.phase2.font", name: "v5-phase2-font-dark")
    }

    // MARK: - L1：系统 TabView 与 iOS 18 降级对照

    func testPhase2L1Tabs() {
        launchGlassLab()
        XCTAssertTrue(
            element("v5.glasslab.root").waitForExistence(timeout: 15),
            "GlassLab 实验页未打开（--glass-lab 入口未生效）"
        )

        // —— 浅色轮 ——
        // 系统路径 + App 画布背景（舞台默认态）。
        var shot = captureZone("v5.phase2.l1.degrade", name: "v5-phase2-l1-light")
        XCTAssertGreaterThan(meanLuminance(of: shot), 0.55, "浅色截图亮度异常：\(meanLuminance(of: shot))")

        // Tab 切换真实性：点系统 Tab 栏「日历」，内容标题应随之切换。
        let calendarTab = app.tabBars.buttons["日历"]
        XCTAssertTrue(calendarTab.waitForExistence(timeout: 10), "系统 Tab 栏「日历」未找到")
        calendarTab.tap()
        Thread.sleep(forTimeInterval: 0.6)
        XCTAssertTrue(
            app.staticTexts["12 月 · 今日 6 日"].waitForExistence(timeout: 5),
            "切换到日历 Tab 后内容未切换"
        )
        app.tabBars.buttons["总览"].tap()
        Thread.sleep(forTimeInterval: 0.5)

        // 壁纸样张背景（玻璃底栏与主题/壁纸兼容对照）。
        tapSegmented("v5.phase2.l1.bgPicker", label: "壁纸样张")
        captureZone("v5.phase2.l1.degrade", name: "v5-phase2-l1-wallpaper-light")
        tapSegmented("v5.phase2.l1.bgPicker", label: "App 画布")

        // 强制降级（iOS 18–25 代码路径复刻）。
        setSwitch("v5.phase2.l1.degrade", to: true)
        captureZone("v5.phase2.l1.degrade", name: "v5-phase2-l1deg-light")
        setSwitch("v5.phase2.l1.degrade", to: false)

        // —— 深色轮 ——
        scrollToTop()
        tapSchemeButton("深色")
        Thread.sleep(forTimeInterval: 0.8)
        shot = captureZone("v5.phase2.l1.degrade", name: "v5-phase2-l1-dark")
        XCTAssertLessThan(meanLuminance(of: shot), 0.45, "深色截图未真生效：\(meanLuminance(of: shot))")
        tapSegmented("v5.phase2.l1.bgPicker", label: "壁纸样张")
        captureZone("v5.phase2.l1.degrade", name: "v5-phase2-l1-wallpaper-dark")
        tapSegmented("v5.phase2.l1.bgPicker", label: "App 画布")
        setSwitch("v5.phase2.l1.degrade", to: true)
        captureZone("v5.phase2.l1.degrade", name: "v5-phase2-l1deg-dark")
    }

    // MARK: - L2：Glass Button 三档材质

    func testPhase2L2Buttons() {
        launchGlassLab()
        XCTAssertTrue(
            element("v5.glasslab.root").waitForExistence(timeout: 15),
            "GlassLab 实验页未打开（--glass-lab 入口未生效）"
        )

        // —— 浅色轮 ——
        var shot = captureZone("v5.phase2.l2.btnGlass", name: "v5-phase2-l2-light")
        XCTAssertGreaterThan(meanLuminance(of: shot), 0.55, "浅色截图亮度异常：\(meanLuminance(of: shot))")

        // 真实按压 → 真实异步任务：点 B 档，状态须到达「已完成」。
        let materialButton = element("v5.phase2.l2.btnMaterial")
        XCTAssertTrue(materialButton.waitForExistence(timeout: 10), "B 材质档按钮未找到")
        materialButton.tap()
        let status = element("v5.phase2.l2.status")
        XCTAssertTrue(
            waitUntil(timeout: 15) { status.label.contains("已完成") },
            "L2 异步任务未在 15s 内到达已完成（当前：\(status.label)）"
        )

        // 模拟 RT（代码路径）：A/B 两档应退实色。
        scrollToTop()
        setSwitch("v5.glasslab.simRT", to: true)
        captureZone("v5.phase2.l2.btnGlass", name: "v5-phase2-l2-rt-light")
        scrollToTop()
        setSwitch("v5.glasslab.simRT", to: false)

        // 模拟 RM（代码路径）：形变关闭，仅作路径记录截图。
        setSwitch("v5.glasslab.simRM", to: true)
        captureZone("v5.phase2.l2.btnGlass", name: "v5-phase2-l2-rm-light")
        scrollToTop()
        setSwitch("v5.glasslab.simRM", to: false)

        // —— 深色轮 ——
        tapSchemeButton("深色")
        Thread.sleep(forTimeInterval: 0.8)
        shot = captureZone("v5.phase2.l2.btnGlass", name: "v5-phase2-l2-dark")
        XCTAssertLessThan(meanLuminance(of: shot), 0.45, "深色截图未真生效：\(meanLuminance(of: shot))")
        scrollToTop()
        setSwitch("v5.glasslab.simRT", to: true)
        captureZone("v5.phase2.l2.btnGlass", name: "v5-phase2-l2-rt-dark")
    }

    // MARK: - 启动与元素

    func launchGlassLab() {
        app.launchArguments = ["--ui-testing", "--ui-testing-id", UUID().uuidString, "--glass-lab"]
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "App 未进入前台")
    }

    /// 与 R1/R3 一致：用 `.any` 匹配 identifier，避免容器类型差异。
    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    // MARK: - 截图

    /// 滚动到目标元素、等一帧稳定后整屏截图并以 keepAlways 附件保存。
    @discardableResult
    func captureZone(_ identifier: String, name: String) -> XCUIScreenshot {
        scrollToElement(identifier)
        Thread.sleep(forTimeInterval: 0.5)
        let shot = app.screenshot()
        attach(shot, name: name)
        return shot
    }

    func attach(_ screenshot: XCUIScreenshot, name: String) {
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func attachText(_ text: String, name: String) {
        let attachment = XCTAttachment(string: text)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - 滚动

    /// 把目标元素滚到基本完整可见（上下各留边），最多上滑 6 次。
    func scrollToElement(_ identifier: String) {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: 10), "元素未找到：\(identifier)")
        let scroll = app.scrollViews.firstMatch
        let window = app.windows.firstMatch.frame
        var tries = 0
        while tries < 6 {
            let frame = target.frame
            let visibleEnough = frame.minY > window.minY + 40 && frame.maxY < window.maxY - 20
            if target.isHittable && visibleEnough { return }
            scroll.swipeUp()
            Thread.sleep(forTimeInterval: 0.35)
            tries += 1
        }
    }

    func scrollToTop() {
        let scroll = app.scrollViews.firstMatch
        for _ in 0..<4 {
            scroll.swipeDown()
            Thread.sleep(forTimeInterval: 0.3)
        }
    }

    // MARK: - 交互

    /// 外观分段控件：优先 segmentedControls 查询，回退普通 buttons。
    func tapSchemeButton(_ label: String) {
        let segmented = app.segmentedControls.buttons[label]
        if segmented.exists {
            segmented.tap()
            return
        }
        let button = app.buttons[label]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "外观选项未找到：\(label)")
        button.tap()
    }

    /// 按 identifier 定位分段控件并点其中指定文案的段。
    func tapSegmented(_ identifier: String, label: String) {
        let picker = element(identifier)
        XCTAssertTrue(picker.waitForExistence(timeout: 10), "分段控件未找到：\(identifier)")
        let segment = picker.buttons[label]
        XCTAssertTrue(segment.waitForExistence(timeout: 5), "分段「\(label)」未找到（\(identifier)）")
        segment.tap()
        Thread.sleep(forTimeInterval: 0.5)
    }

    /// 实验页开关（switch）：按 identifier 定位后点按其可点区域。
    func setSwitch(_ identifier: String, to on: Bool) {
        let sw = element(identifier)
        XCTAssertTrue(sw.waitForExistence(timeout: 10), "开关未找到：\(identifier)")
        // XCUI switch 的 value 为 "1"/"0"（字符串）。
        let isOn = (sw.value as? String) == "1"
        if isOn != on {
            sw.tap()
            Thread.sleep(forTimeInterval: 0.4)
        }
    }

    func waitUntil(timeout: TimeInterval, _ condition: () -> Bool) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            Thread.sleep(forTimeInterval: 0.25)
        }
        return condition()
    }

    // MARK: - 亮度（与 V38ScheduleRebuildUITests 同实现）

    /// 截图整体平均亮度（0–1）：缩绘到 16×16 位图后按 Rec.709 加权。
    func meanLuminance(of screenshot: XCUIScreenshot) -> Double {
        guard let cgImage = screenshot.image.cgImage else { return -1 }
        return GlassLabPixelStats.meanLuminance(of: cgImage) ?? -1
    }
}

/// 截图像素统计（与实验页 V5GlassLabTextureStats 同口径：Rec.709 加权）。
/// 供亮度断言与 L3 对比度近似测量共用。
enum GlassLabPixelStats {
    /// 把 CGImage 缩绘到 width×height 的 RGBA 像素数组（行优先，每像素 4 字节）。
    static func pixels(of image: CGImage, width: Int, height: Int) -> [UInt8]? {
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        guard let context = CGContext(
            data: &buffer,
            width: width, height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .medium
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return buffer
    }

    static func luminance(r: UInt8, g: UInt8, b: UInt8) -> Double {
        0.2126 * Double(r) / 255.0 + 0.7152 * Double(g) / 255.0 + 0.0722 * Double(b) / 255.0
    }

    static func meanLuminance(of image: CGImage) -> Double? {
        guard let px = pixels(of: image, width: 16, height: 16) else { return nil }
        var sum = 0.0
        for i in stride(from: 0, to: px.count, by: 4) {
            sum += luminance(r: px[i], g: px[i + 1], b: px[i + 2])
        }
        return sum / Double(16 * 16)
    }
}
