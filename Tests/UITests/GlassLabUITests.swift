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

    // MARK: - L3：折射对照 + 可读性测量

    func testPhase2L3Refract() {
        launchGlassLab()
        XCTAssertTrue(
            element("v5.glasslab.root").waitForExistence(timeout: 15),
            "GlassLab 实验页未打开（--glass-lab 入口未生效）"
        )

        var reportLines: [String] = [
            "L3 文字区对比度近似（方法：三列对照舞台截图中，按舞台布局常数",
            "定位每列卡片的文字带（卡片纵向 52–118pt 区），取该区像素相对",
            "亮度的 P90/P10 分位，按 (P90+0.05)/(P10+0.05) 计算近似对比比。",
            "局限：P90 是「亮背景代理」、P10 是「深文字代理」，背景纹理本身",
            "的明暗起伏会污染两端分位；该数只用于三列横向比较，不是 WCAG",
            "对比度，不得单独作为可读性结论。原始截图见同轮附件。）",
            "",
        ]

        for round in ["浅色", "深色"] {
            if round == "深色" {
                tapSchemeButton("深色")
                Thread.sleep(forTimeInterval: 0.8)
            }
            let suffix = round == "浅色" ? "light" : "dark"

            // 截图与测量必须让三列舞台完整入画（根因见 captureStageFullyVisible）。
            let compareShot = captureStageFullyVisible("v5.phase2.l3.stage", name: "v5-phase2-l3-\(suffix)")
            if round == "浅色" {
                XCTAssertGreaterThan(meanLuminance(of: compareShot), 0.55, "浅色截图亮度异常")
            } else {
                XCTAssertLessThan(meanLuminance(of: compareShot), 0.45, "深色截图未真生效")
            }
            // 对照舞台须在截图前定位其 frame（截图滚动后 frame 已变，按元素当前 frame 近似——
            // 截图瞬间舞台正位于可视区，滚动状态一致）。
            let stage = element("v5.phase2.l3.stage")
            XCTAssertTrue(stage.waitForExistence(timeout: 10), "L3 对照舞台未找到")
            if let ratios = columnContrasts(of: compareShot, stageFrame: stage.frame) {
                reportLines.append(
                    "\(round)：Metal 折射 \(String(format: "%.2f", ratios[0])) / 系统材质 \(String(format: "%.2f", ratios[1])) / 纯色实底 \(String(format: "%.2f", ratios[2]))"
                )
            } else {
                reportLines.append("\(round)：对比度计算失败（像素不可读），只留截图")
            }

            captureStageFullyVisible("v5.glasslab.stageRefract", name: "v5-phase2-l3full-\(suffix)")
            captureStageFullyVisible("v5.glasslab.stageDroplet", name: "v5-phase2-l3drop-\(suffix)")
        }

        let report = XCTAttachment(string: reportLines.joined(separator: "\n"))
        report.name = "v5-phase2-l3-contrast"
        report.lifetime = .keepAlways
        add(report)
    }

    /// 三列文字区对比度近似：布局常数须与 V5GlassLabCompareStage 保持一致
    /// （margin 16 / gap 10 / cardY 64 / 卡高 170；文字带取卡片 52–118pt）。
    /// 像素缓冲按 CG 位图上下文的行序（首行 = 图像底部）做纵向翻转换算。
    func columnContrasts(of shot: XCUIScreenshot, stageFrame: CGRect) -> [Double]? {
        guard let cg = shot.image.cgImage else { return nil }
        let width = cg.width
        let height = cg.height
        guard let px = GlassLabPixelStats.pixels(of: cg, width: width, height: height) else { return nil }
        let window = app.windows.firstMatch.frame.size
        guard window.width > 0, window.height > 0 else { return nil }
        let sx = Double(width) / Double(window.width)
        let sy = Double(height) / Double(window.height)

        let margin = 16.0, gap = 10.0, cardY = 64.0
        let colW = (Double(stageFrame.width) - margin * 2 - gap * 2) / 3
        var results: [Double] = []
        for i in 0..<3 {
            let x0 = (Double(stageFrame.minX) + margin + Double(i) * (colW + gap)) * sx
            let x1 = x0 + colW * sx
            // 文字带（自图像顶部量）：舞台顶 + cardY + 52 … + 118
            let topY0 = (Double(stageFrame.minY) + cardY + 52) * sy
            let topY1 = (Double(stageFrame.minY) + cardY + 118) * sy
            // 缓冲行序自底向上：行 = height - 顶距
            let rowTop = max(0, height - Int(topY1))
            let rowBottom = min(height, height - Int(topY0))
            let colLeft = max(0, Int(x0))
            let colRight = min(width, Int(x1))
            guard rowBottom > rowTop, colRight > colLeft else { return nil }
            var lums: [Double] = []
            lums.reserveCapacity((rowBottom - rowTop) * (colRight - colLeft) / 4)
            for row in rowTop..<rowBottom {
                var col = colLeft
                while col < colRight {
                    let idx = (row * width + col) * 4
                    lums.append(GlassLabPixelStats.luminance(r: px[idx], g: px[idx + 1], b: px[idx + 2]))
                    col += 2 // 隔列采样，量级足够且省时
                }
            }
            guard lums.count > 100 else { return nil }
            lums.sort()
            let p10 = lums[Int(Double(lums.count) * 0.10)]
            let p90 = lums[Int(Double(lums.count) * 0.90)]
            results.append((p90 + 0.05) / (p10 + 0.05))
        }
        return results
    }

    // MARK: - L4：原生 / 自定义 Dialog 对照

    func testPhase2L4Dialogs() {
        launchGlassLab()
        XCTAssertTrue(
            element("v5.glasslab.root").waitForExistence(timeout: 15),
            "GlassLab 实验页未打开（--glass-lab 入口未生效）"
        )

        // —— 浅色：区全景 ——
        let shot = captureZone("v5.phase2.l4", name: "v5-phase2-l4-light")
        XCTAssertGreaterThan(meanLuminance(of: shot), 0.55, "浅色截图亮度异常")

        // —— 原生两段确认走通 ——
        let nativeButton = element("v5.phase2.l4.btnNative")
        scrollToElement("v5.phase2.l4.btnNative")
        nativeButton.tap()
        let nativeDelete = app.buttons["删除"]
        XCTAssertTrue(nativeDelete.waitForExistence(timeout: 8), "原生第一段 Dialog 未出现")
        fullScreenShot(name: "v5-phase2-l4-native-light")
        nativeDelete.tap()
        let nativeConfirm = app.buttons["确认删除"]
        XCTAssertTrue(nativeConfirm.waitForExistence(timeout: 8), "原生第二段确认未出现（二次确认链断裂）")
        nativeConfirm.tap()
        let nativeStatus = element("v5.phase2.l4.nativeStatus")
        XCTAssertTrue(
            waitUntil(timeout: 8) { nativeStatus.label.contains("已删除") },
            "原生流程未到达已删除（当前：\(nativeStatus.label)）"
        )
        tapReset()

        // —— 自定义：走到第二步（危险确认态）再截图 ——
        openCustomToStep2()
        fullScreenShot(name: "v5-phase2-l4-custom-light")
        confirmCustomAndAssertDeleted()

        // —— 模拟 RM（代码路径）：淡入淡出路径下同样走通 ——
        scrollToTop()
        setSwitch("v5.glasslab.simRM", to: true)
        openCustomToStep2()
        fullScreenShot(name: "v5-phase2-l4-custom-rm-light")
        confirmCustomAndAssertDeleted()
        scrollToTop()
        setSwitch("v5.glasslab.simRM", to: false)

        // —— 模拟 RT（代码路径）：玻璃退实色 ——
        setSwitch("v5.glasslab.simRT", to: true)
        openCustomToStep2()
        fullScreenShot(name: "v5-phase2-l4-rt-light")
        confirmCustomAndAssertDeleted()
        scrollToTop()
        setSwitch("v5.glasslab.simRT", to: false)

        // —— 深色：自定义第二步 ——
        // 根因（R4 日志实证 + 代码复核）：L4 元素无条件渲染缺失——reset
        // 在 V5GlassLabDialogSection 中恒在树上。失败是时序问题：会话内
        // 切深色触发整树重建（三处背景纹理重渲染 + shader 层 + 玻璃面
        // 全量失效），固定 0.8s 后立即对页面最深处元素发全树 AX 查询，
        // 快照耗时由 ~1s 恶化为 9.4s → 31s → 超时（Failed to get
        // matching snapshots）。本段改以深色为初始外观重启会话
        // （--glass-lab-scheme dark，入口既有能力）：树自首帧即深色
        // 且已稳定，查询行为与浅色段同条件。会话内切换外观的覆盖由
        // 色板 / L1 / L2 / L3 各用例的深色轮承担，本段断言一条不少。
        app.terminate()
        launchGlassLab(scheme: "dark")
        XCTAssertTrue(
            element("v5.glasslab.root").waitForExistence(timeout: 15),
            "GlassLab 实验页未以深色初始外观打开"
        )
        openCustomToStep2()
        let darkShot = fullScreenShot(name: "v5-phase2-l4-dark")
        XCTAssertLessThan(meanLuminance(of: darkShot), 0.45, "深色截图未真生效")
        confirmCustomAndAssertDeleted()
    }

    private func tapReset() {
        let reset = element("v5.phase2.l4.reset")
        scrollToElement("v5.phase2.l4.reset")
        reset.tap()
        Thread.sleep(forTimeInterval: 0.4)
    }

    private func openCustomToStep2() {
        tapReset()
        let customButton = element("v5.phase2.l4.btnCustom")
        scrollToElement("v5.phase2.l4.btnCustom")
        customButton.tap()
        let next = element("v5.phase2.l4.customNext")
        XCTAssertTrue(next.waitForExistence(timeout: 8), "自定义弹窗未打开")
        Thread.sleep(forTimeInterval: 0.6)
        next.tap()
        let confirm = element("v5.phase2.l4.customConfirm")
        XCTAssertTrue(confirm.waitForExistence(timeout: 8), "自定义弹窗未进入第二步（二次确认缺失）")
        Thread.sleep(forTimeInterval: 0.6)
    }

    private func confirmCustomAndAssertDeleted() {
        element("v5.phase2.l4.customConfirm").tap()
        let status = element("v5.phase2.l4.customStatus")
        XCTAssertTrue(
            waitUntil(timeout: 8) { status.label.contains("已删除") },
            "自定义流程未到达已删除（当前：\(status.label)）"
        )
        tapReset()
    }

    @discardableResult
    private func fullScreenShot(name: String) -> XCUIScreenshot {
        let shot = app.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        return shot
    }

    // MARK: - 启动与元素

    func launchGlassLab(scheme: String? = nil) {
        app.launchArguments = ["--ui-testing", "--ui-testing-id", UUID().uuidString, "--glass-lab"]
        if let scheme {
            app.launchArguments += ["--glass-lab-scheme", scheme]
        }
        app.launch()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "App 未进入前台")
    }

    /// 与 R1/R3 一致：用 `.any` 匹配 identifier，避免容器类型差异。
    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    // MARK: - 截图

    /// 把目标舞台滚动到完整入画（上下留边）后整屏截图并以 keepAlways 附件保存。
    ///
    /// 与 captureZone/scrollToElement 的差别（R4 根因）：L3 三个舞台位于
    /// 长页深处且舞台类视图 isHittable 不可靠——captureZone 滚的是舞台
    /// 下方脚注元素、scrollToElement 又有 6 次滑动上限，R4 截图中三列
    /// 舞台只有上沿入画、卡片主体与文字带落在画面之外；columnContrasts
    /// 按 stage.frame 换算的文字带采样行随之越出图像范围，触发守卫
    /// 返回 nil（「像素不可读」——像素读取本身与 meanLuminance 共用
    /// 同一函数、已实证可用）。本 helper 只按 frame 几何判据滚动
    /// （舞台完整入画为止，上限 16 次），截图与随后的 frame 测量在
    /// 同一滚动状态下完成，采样区与实际渲染对齐。
    @discardableResult
    func captureStageFullyVisible(_ identifier: String, name: String) -> XCUIScreenshot {
        let target = element(identifier)
        XCTAssertTrue(target.waitForExistence(timeout: 10), "舞台未找到：\(identifier)")
        let scroll = app.scrollViews.firstMatch
        let window = app.windows.firstMatch.frame
        var tries = 0
        while tries < 16 {
            let frame = target.frame
            if frame.minY > window.minY + 40 && frame.maxY < window.maxY - 20 { break }
            scroll.swipeUp()
            Thread.sleep(forTimeInterval: 0.35)
            tries += 1
        }
        Thread.sleep(forTimeInterval: 0.5)
        let shot = app.screenshot()
        attach(shot, name: name)
        return shot
    }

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
