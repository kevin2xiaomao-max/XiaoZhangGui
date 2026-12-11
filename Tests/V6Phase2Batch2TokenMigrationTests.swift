import SwiftUI
import UIKit
import XCTest
@testable import XiaoZhangGui

/// V6 Phase 2 第 2 批 · 备忘页 / 经营报告页视觉令牌迁移契约。
///
/// 锁定四件事（源码审计 + 解析色比较，同 V6Phase2TokenMigrationTests 模式）：
/// 1. 两页页面级令牌源已收编 V6Tokens：画布走 `v6Canvas()`；
///    PerformanceView / DailyReportSheet / MemoEditorSheet 内不再残留
///    `V5Tokens.` / `.qaCanvas()`；MemoView 内 `V5Tokens.` 仅剩衬线阅读轨
///    `V5Tokens.serifReading`（既定分诊决定，保留不强迁）；
/// 2. 经营页风格层转发值不变：`V38PerformanceStyle.accent` 解析色与
///    `V6Tokens.accent` 逐值一致（品牌绿 Light #146B52 / Dark #2FBF71）；
/// 3. 护照卡与品牌绿分流值锁定：passportNavyTop #1A1F6E /
///    passportNavyBottom #2A1E8C / brandGreen #1FA971 / primaryButton #146B52
///    在 V6Tokens 单源下逐值不变；
/// 4. 两页关键无障碍标识保留（screen.memo / screen.business / 经营 Hero）。
final class V6Phase2Batch2TokenMigrationTests: XCTestCase {

    private func repositoryRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Tests/
            .appendingPathComponent("..")
            .standardized
    }

    private func source(_ relativePath: String) throws -> String {
        try String(
            contentsOf: repositoryRoot().appendingPathComponent(relativePath),
            encoding: .utf8
        )
    }

    private func resolved(_ color: Color, _ style: UIUserInterfaceStyle) -> UIColor {
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
    }

    /// Color(hex:) 构造的静态色走分量比较（避色彩空间身份陷阱，
    /// 同 V6TokensContractTests primaryButton 先例）。
    private func assertComponents(_ color: Color, _ hex: UInt32, _ message: String) {
        let c = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        XCTAssertTrue(c.getRed(&r, green: &g, blue: &b, alpha: &a), message)
        XCTAssertEqual(r, CGFloat((hex >> 16) & 0xFF) / 255, accuracy: 0.001, message)
        XCTAssertEqual(g, CGFloat((hex >> 8) & 0xFF) / 255, accuracy: 0.001, message)
        XCTAssertEqual(b, CGFloat(hex & 0xFF) / 255, accuracy: 0.001, message)
        XCTAssertEqual(a, 1, accuracy: 0.001, message)
    }

    // MARK: - 1. 令牌源收编（源码审计）

    func testPagesUseV6CanvasAndTokens() throws {
        let memo = try source("XiaoZhangGui/Features/Memo/MemoView.swift")
        let memoEditor = try source("XiaoZhangGui/Features/Memo/MemoEditorSheet.swift")
        let perf = try source("XiaoZhangGui/Features/Performance/PerformanceView.swift")
        let daily = try source("XiaoZhangGui/Features/DailyReport/DailyReportSheet.swift")

        XCTAssertTrue(memo.contains(".v6Canvas()"), "备忘页画布须迁移至 v6Canvas")
        XCTAssertTrue(perf.contains(".v6Canvas()"), "经营页画布须迁移至 v6Canvas")
        XCTAssertTrue(daily.contains(".v6Canvas()"), "日报 Sheet 画布须迁移至 v6Canvas")
        for (name, src) in [("备忘页", memo), ("经营页", perf), ("日报", daily)] {
            XCTAssertFalse(src.contains(".qaCanvas()"), "\(name)不得再用 QA 画布")
        }

        XCTAssertFalse(perf.contains("V5Tokens."), "经营页令牌引用须全部收编 V6Tokens")
        XCTAssertFalse(daily.contains("V5Tokens."), "日报令牌引用须全部收编 V6Tokens")
        XCTAssertFalse(memoEditor.contains("V5Tokens."), "备忘编辑 Sheet 令牌引用须全部收编 V6Tokens")
        XCTAssertTrue(memoEditor.contains("V6Tokens.canvas"), "备忘编辑 Sheet 画布须取自 V6Tokens")

        // 备忘正文衬线阅读轨为既定分诊决定：保留 V5Tokens.serifReading，
        // 除此之外不得再有 V5Tokens 引用。
        let memoWithoutSerif = memo.replacingOccurrences(
            of: "V5Tokens.serifReading", with: "")
        XCTAssertFalse(memoWithoutSerif.contains("V5Tokens."),
                       "备忘页除衬线阅读轨外令牌引用须全部收编 V6Tokens")
        XCTAssertTrue(memo.contains("V5Tokens.serifReading(.footnote)"),
                      "备忘正文衬线阅读轨须保留")

        XCTAssertTrue(memo.contains("V6Tokens.accent"), "备忘页 accent 须取自 V6Tokens")
        XCTAssertTrue(perf.contains("V6Tokens.heroBackground"), "经营头卡深墨绿须取自 V6Tokens（视觉整改 P0-1）")
    }

    // MARK: - 2. 风格层转发值不变

    func testPerformanceStyleForwardsToV6Accent() {
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertEqual(resolved(V38PerformanceStyle.accent, style),
                           resolved(V6Tokens.accent, style),
                           "V38PerformanceStyle.accent 须与 V6Tokens.accent 逐值一致")
        }
    }

    // MARK: - 3. 护照卡 / 品牌绿分流值锁定

    func testPassportAndBrandValuesLockedInV6Tokens() {
        assertComponents(V6Tokens.passportNavyTop, 0x1A1F6E, "passportNavyTop = 藏青 #1A1F6E")
        assertComponents(V6Tokens.passportNavyBottom, 0x2A1E8C, "passportNavyBottom = 藏青 #2A1E8C")
        assertComponents(V6Tokens.brandGreen, 0x1FA971, "brandGreen = 图形绿 #1FA971")
        assertComponents(V6Tokens.primaryButton, 0x146B52, "primaryButton = 主按钮绿 #146B52")
    }

    // MARK: - 4. 关键标识保留

    func testKeyIdentifiersRetained() throws {
        let memo = try source("XiaoZhangGui/Features/Memo/MemoView.swift")
        let perf = try source("XiaoZhangGui/Features/Performance/PerformanceView.swift")
        let daily = try source("XiaoZhangGui/Features/DailyReport/DailyReportSheet.swift")
        XCTAssertTrue(memo.contains("V371AccessibilityID.screenMemo"), "备忘页根标识不得丢失")
        XCTAssertTrue(perf.contains("V371AccessibilityID.screenBusiness"), "经营页根标识不得丢失")
        XCTAssertTrue(perf.contains("\"v38.performance.hero\""), "经营 Hero 标识不得丢失")
        XCTAssertTrue(daily.contains("V371AccessibilityID.sheetDailyReport"), "日报 Sheet 标识不得丢失")
    }
}
