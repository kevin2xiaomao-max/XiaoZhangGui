import XCTest
@testable import XiaoZhangGui

/// V3.9 PR-F：设计语言统一(全 App)契约测试。
///
/// 统一手段:升级共享组件单点生效——v371Canvas(默认底色→V39 渐变,主题系统保留)、
/// SectionHeader、经营页 Hero（V6.1 B1 后：分节去绿条、头卡中性面）。
final class V39UnifyContractTests: XCTestCase {

    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    // MARK: - 画布升级 + 主题系统兼容(红线)

    func testCanvasUpgradesDefaultOnlyAndKeepsThemes() throws {
        let design = try source("XiaoZhangGui/DesignSystem/V371/V371DesignSystem.swift")
        // 默认底色升级为 V39 渐变。
        XCTAssertTrue(design.contains("V400Tokens.pageBackground"), "默认画布采用 Fusion 双主题纯色")
        XCTAssertFalse(design.contains("V39Palette.canvasGradient"), "默认画布不保留旧渐变")
        // 红线:壁纸与自选主题分支原样保留。
        XCTAssertTrue(design.contains("themeStore.wallpaper.isEnabled"), "壁纸能力必须保留(V3.7.1 稳定能力)")
        XCTAssertTrue(design.contains("themeStore.backgroundTheme == BackgroundTheme.default"),
                      "仅默认背景升级;自选主题(纯净白/鼠尾草/雾霾蓝/中性灰/柔紫)必须原样生效")
        XCTAssertTrue(design.contains("themeStore.backgroundPalette.pageBG"), "非默认主题走原 palette 路径")
    }

    func testV39CanvasAliasSameSource() throws {
        let style = try source("XiaoZhangGui/Features/Home/V39/V39Style.swift")
        XCTAssertTrue(
            style.contains("func v39Canvas() -> some View { v371Canvas() }"),
            "首页 v39Canvas 必须与升级后的 v371Canvas 同源(全 App 行为一致)"
        )
    }

    // MARK: - SectionHeader 中性（V6.1 V61-061：绿条删除，55 处单点生效）

    func testSectionHeaderHasNoGreenTick() throws {
        let primitives = try source("XiaoZhangGui/DesignSystem/V371/V371Primitives.swift")
        let headerStart2 = try XCTUnwrap(primitives.range(of: "struct SectionHeader")?.lowerBound)
        let headerEnd2 = try XCTUnwrap(primitives.range(of: "// MARK: - WorkRow")?.lowerBound)
        let headerBody = primitives[headerStart2..<headerEnd2]
        XCTAssertFalse(headerBody.contains("brandGreen"), "SectionHeader 不得有绿竖条（绿不作标题装饰）")
        XCTAssertFalse(headerBody.contains("Capsule()"), "SectionHeader 装饰竖条已删除")
        // combine 断言只钉 SectionHeader 本体：同文件内 Hero 卡 / WorkRow 按钮行的
        // combine 是有意的（按钮行合并为单一可点元素），全文件扫描会误伤。
        let headerStart = try XCTUnwrap(primitives.range(of: "struct SectionHeader")?.lowerBound)
        let headerEnd = try XCTUnwrap(primitives.range(of: "// MARK: - WorkRow")?.lowerBound)
        let header = primitives[headerStart..<headerEnd]
        XCTAssertFalse(header.contains("children: .combine)"), "SectionHeader 不得 combine(会吞 trailing 元素标识符)")
    }

    func testHomeSectionHeaderHasNoGreenTick() throws {
        let homeStyle = try source("XiaoZhangGui/Features/Home/V38/V38HomeStyle.swift")
        XCTAssertFalse(homeStyle.contains(".fill(QuietAtlasTokens.accent)"),
                       "首页分节头绿竖条已删除（同 SectionHeader 口径）")
    }

    // MARK: - 经营页 Hero 同语言

    func testPerformanceHeroUsesV39CardAndKeepsIdentifier() throws {
        let perf = try source("XiaoZhangGui/Features/Performance/PerformanceView.swift")
        // Quiet Atlas（2026-12-03 用户批准改版）：经营头卡改用 Atlas 藏青护照卡
        //（藏青渐变 + 护照圆角），替代 V4 纸面表面与发丝线描边。
        // 已批规约变更（V5 Phase 3 第 4 批，2026-12-07）：经营页 Token 引用单源收编
        // 至 V5Tokens（转发 QA/V400 同值），以下断言字面量随之重钉，强度不变。
        // V6 Phase 2 批 2（2026-12-10）：再收编至 V6Tokens（逐值一致），字面量随之重钉。
        XCTAssertTrue(perf.contains("V6Tokens.heroBackground"), "经营页头卡使用中性面（V6.1 D-4）")
        XCTAssertFalse(perf.contains("passportNavy"), "经营页不得残留藏青渐变")
        XCTAssertTrue(perf.contains("V6Tokens.Radius.passport"), "经营页头卡使用护照圆角（V6Tokens 单源）")
        XCTAssertFalse(perf.contains("V39Palette.heroGradient"), "V4 不保留旧全色渐变")
        XCTAssertFalse(perf.contains("V39Palette.heroStroke"), "经营页不可使用日历金")
        XCTAssertTrue(perf.contains("\"v38.performance.hero\""), "Hero 无障碍标识符契约不变")
        XCTAssertFalse(perf.contains("greenInk"), "经营页绿字已收编（V6.1 B3）")
        XCTAssertFalse(perf.contains("brandGreen"), "经营页渠道色不与品牌绿混同（V61-041）")
        XCTAssertTrue(perf.contains("V6Tokens.dangerText"))
    }

    // MARK: - 纯函数回归(随单源迁移保持)

    func testClampedProgressStillSame() {
        XCTAssertEqual(V39Style.clampedProgress(numerator: 1, denominator: 2), 0.5, accuracy: 0.0001)
        XCTAssertEqual(V39Style.clampedProgress(numerator: 3, denominator: 2), 1)
        XCTAssertEqual(V39Style.clampedProgress(numerator: 1, denominator: 0), 0)
    }
}
