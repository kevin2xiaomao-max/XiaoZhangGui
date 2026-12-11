import XCTest
@testable import XiaoZhangGui

/// V3.9 PR-E：首页高级质感重构的契约测试。
///
/// 用户定稿方向（2026-10-24）：太素/信息少/配色不喜欢/首页空 → 高级质感风。
/// 红线：既有无障碍标识符契约（v38.home.* / home.*）与「AI 唯一入口」不变，
/// 玻璃三档降级复用 V38HomeGlassSurface，动态字体语义样式继承 PR-D。
final class V39HomeContractTests: XCTestCase {

    // MARK: - 纯函数

    func testClampedProgress() {
        XCTAssertEqual(V39Style.clampedProgress(numerator: 64000, denominator: 100000), 0.64, accuracy: 0.0001)
        XCTAssertEqual(V39Style.clampedProgress(numerator: 150000, denominator: 100000), 1, "超目标夹到 100%")
        XCTAssertEqual(V39Style.clampedProgress(numerator: -5, denominator: 100), 0, "负数夹到 0")
        XCTAssertEqual(V39Style.clampedProgress(numerator: 50, denominator: 0), 0, "零目标 = 无进度,不除零")
    }

    // MARK: - 首页结构契约（源码回归钉）

    func testHomeUsesV39SectionsAndKeepsContracts() throws {
        let home = try source("XiaoZhangGui/Features/Home/HomeView.swift")
        // V6 首页重建（2026-12-10 用户批准原型、2026-12-11 裁决启动）：
        // Revenue Hero 第一焦点 + 周胶囊柱/日期条带承接原趋势卡，
        // 收入来源移至经营页；断言强度与原 V3.9 结构契约等同，不降级。
        XCTAssertTrue(home.contains("revenueHero(agg)"), "首页必须有 Revenue Hero 第一焦点")
        XCTAssertTrue(home.contains("WeekCapsuleBars("), "首页必须有周胶囊柱")
        XCTAssertTrue(home.contains("DateStrip("), "首页必须有日期条带")
        XCTAssertTrue(home.contains("V39StatChip("), "首页必须有统计 chips 行(信息密度)")
        XCTAssertTrue(home.contains("recordCTA"), "首页必须有记一笔主 CTA")
        XCTAssertTrue(home.contains("briefSection(agg)"), "掌柜晨报必须保留")
        XCTAssertFalse(home.contains("V39TrendCard("), "趋势卡已由周胶囊柱承接，不得复活")
        XCTAssertFalse(home.contains("V39SourceBar("), "收入来源已移经营页，首页不得复活")
        // Quiet Atlas（2026-12-03 用户批准改版）：首页画布迁移至 QA 画布
        //（Native 暖白/深黑 + 顶部雾气），替代 V3.9 渐变画布。
        XCTAssertTrue(home.contains(".qaCanvas()"), "首页画布必须使用 Quiet Atlas 画布(改版定稿)")
        // 既有契约不回退；快捷行已按用户 10-23 硬决定删除、V3.9 对齐 RC edb991d 承接删除，
        // 快捷记录入口改由 RootView 呈现 QuickRecordSheet，不依赖首页快捷行。
        XCTAssertFalse(home.contains("V38HomeQuickMenu"), "首页快捷行已删除，不得复活（对齐 RC edb991d）")
        XCTAssertTrue(home.contains("V38HomeAICapsule("), "AI 唯一入口保留")
        XCTAssertTrue(home.contains("V371ScrollEndMarker(identifier: V371AccessibilityID.scrollEndHome)"), "滚动终点标识保留")
    }

    func testV39SectionsKeepPinnedIdentifiersAndGlassDegradation() throws {
        let home = try source("XiaoZhangGui/Features/Home/HomeView.swift")
        // V6 Hero 标识符契约:V38HomeRebuildUITests 依赖，沿用 v38.home.hero。
        XCTAssertTrue(home.contains("\"v38.home.hero\""), "Hero 必须保留 v38.home.hero 标识符")
        XCTAssertTrue(home.contains("v6.home.recordCTA"), "记一笔 CTA 标识缺失")
        XCTAssertTrue(home.contains("heroAmountSize"), "Hero 大数字必须由 @ScaledMetric 随动")
        XCTAssertTrue(home.contains("v39.home.chips.todo"), "chips 待办标识缺失")
        XCTAssertTrue(home.contains("v39.home.chips.overdue"), "chips 逾期标识缺失")
        // 周胶囊柱/日期条带标识符契约（逐项标识，容器不设标识防遮蔽子元素）。
        let weekBars = try source("XiaoZhangGui/Features/Home/V6/WeekCapsuleBars.swift")
        XCTAssertTrue(weekBars.contains("v6.home.weekbar."), "周胶囊柱标识缺失")
        XCTAssertTrue(weekBars.contains("v6.home.datestrip."), "日期条带标识缺失")
        XCTAssertTrue(weekBars.contains("V6Tokens"), "周视图色值必须取 V6Tokens 单源")
    }

    func testV39StyleTokensExist() throws {
        // V3.9 PR-F:颜色单源在 DesignSystem 层 V39Palette,Home 侧 V39Style 转发。
        let style = try source("XiaoZhangGui/Features/Home/V39/V39Style.swift")
        XCTAssertTrue(style.contains("V39Palette.gold"), "V39Style 必须转发 V39Palette 单源色")
        let palette = try source("XiaoZhangGui/DesignSystem/V39/V39Palette.swift")
        for token in ["static let gold", "heroGradient", "canvasGradientDark", "canvasGradientLight"] {
            XCTAssertTrue(palette.contains(token), "V39Palette 令牌缺失:\(token)")
        }
    }

    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }
}
