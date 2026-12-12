import SwiftUI
import UIKit
import XCTest
@testable import XiaoZhangGui

/// V6 Phase 1 批 1 · V6Tokens 令牌契约测试。
///
/// 锁定 V6 视觉地基的关键值（依据 V6-PLAN.md 第五节与立项修订口径）：
/// - 画布：Light 暖白 #FAF9F6 / Dark 深黑 #0B0B0D；
/// - accent 与品牌绿单源逐值一致（Light #146B52 / Dark #2FBF71，
///   与 QuietAtlasTokens.accent、V400Tokens.greenInk 三方对齐）；
/// - Dark 层级面为中性深灰阶（V6.1 D-1 去墨绿）、Light 为暖白浅灰阶；
/// - 圆角 / 间距 / 动效时长与 V5 现行规范逐值平移（与 QuietAtlasTokens /
///   V5Motion 对齐）。
///
/// 比较口径沿 V38TodoRebuildTests 先例：比较 `resolvedColor(with:)` 解析色，
/// 而非动态 provider 身份。
final class V6TokensContractTests: XCTestCase {

    private func uiColor(_ hex: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    private func resolved(_ color: Color, _ style: UIUserInterfaceStyle) -> UIColor {
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
    }

    // MARK: - 画布（计划口径：Light 暖白 / Dark 深黑）

    func testCanvasMatchesV6PlanSpec() {
        XCTAssertEqual(resolved(V6Tokens.canvas, .light), uiColor(0xFAF9F6),
                       "V6 Light 画布 = 暖白 #FAF9F6")
        XCTAssertEqual(resolved(V6Tokens.canvas, .dark), uiColor(0x0B0B0D),
                       "V6 Dark 画布 = 深黑 #0B0B0D")
    }

    // MARK: - accent 与品牌绿一致（三方单源对齐）

    func testAccentMatchesBrandGreenSingleSource() {
        XCTAssertEqual(resolved(V6Tokens.accent, .light), uiColor(0x146B52),
                       "V6 accent Light = 品牌绿 #146B52")
        XCTAssertEqual(resolved(V6Tokens.accent, .dark), uiColor(0x2FBF71),
                       "V6 accent Dark = 品牌绿 #2FBF71")
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertEqual(resolved(V6Tokens.accent, style),
                           resolved(QuietAtlasTokens.accent, style),
                           "V6 accent 与 QuietAtlasTokens.accent 逐值一致（品牌绿单源）")
            XCTAssertEqual(resolved(V6Tokens.accent, style),
                           resolved(V400Tokens.greenInk, style),
                           "V6 accent 与 V400Tokens.greenInk 逐值一致（品牌绿单源）")
            XCTAssertEqual(resolved(V6Tokens.greenInk, style),
                           resolved(V6Tokens.accent, style),
                           "V6 greenInk 与 accent 同值同源")
        }
        // primaryButton 经 Color(hex:) 构造（extended sRGB），与字面 UIColor 的
        // 对象相等比较存在已知的色彩空间身份陷阱（CI 实测：分量打印完全相同仍判不等，
        // run 48374954166）。故改以「与 V400Tokens.primaryButton 同构造路径逐值相等」
        // +「分量逐值锁定 #146B52」双重断言，值锁定强度不变。
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertEqual(resolved(V6Tokens.primaryButton, style),
                           resolved(V400Tokens.primaryButton, style),
                           "主按钮实心底与 V400Tokens.primaryButton 逐值一致（双主题同值）")
            let c = resolved(V6Tokens.primaryButton, style)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            XCTAssertTrue(c.getRed(&r, green: &g, blue: &b, alpha: &a))
            XCTAssertEqual(r, 0x14 / 255, accuracy: 0.001, "primaryButton R = 0x14")
            XCTAssertEqual(g, 0x6B / 255, accuracy: 0.001, "primaryButton G = 0x6B")
            XCTAssertEqual(b, 0x52 / 255, accuracy: 0.001, "primaryButton B = 0x52")
            XCTAssertEqual(a, 1, accuracy: 0.001)
        }
    }

    // MARK: - 层级面（Light 暖白浅灰 / Dark 中性深灰，D-1）

    func testSurfaceRampMatchesV6Spec() {
        // Light：浅灰层级（暖灰阶）
        XCTAssertEqual(resolved(V6Tokens.sheet, .light), uiColor(0xFFFFFF))
        XCTAssertEqual(resolved(V6Tokens.well, .light), uiColor(0xF0EFE9),
                       "Light well = 暖灰 #F0EFE9")
        XCTAssertEqual(resolved(V6Tokens.hairline, .light), uiColor(0xE2E0D8),
                       "Light hairline = 暖灰 #E2E0D8")
        XCTAssertEqual(resolved(V6Tokens.mist, .light), uiColor(0xEDEBE6))
        // Dark：中性深灰层级（D-1，亮度档位同原墨绿阶、仅去绿相）
        XCTAssertEqual(resolved(V6Tokens.sheet, .dark), uiColor(0x101012),
                       "Dark sheet = 中性 #101012")
        XCTAssertEqual(resolved(V6Tokens.surface, .dark), uiColor(0x17171A),
                       "Dark surface = 中性 #17171A")
        XCTAssertEqual(resolved(V6Tokens.surfaceElevated, .dark), uiColor(0x1E1E21),
                       "Dark surfaceElevated = 中性 #1E1E21")
        XCTAssertEqual(resolved(V6Tokens.well, .dark), uiColor(0x232326),
                       "Dark well = 中性 #232326")
        XCTAssertEqual(resolved(V6Tokens.hairline, .dark), uiColor(0x2E2E33),
                       "Dark hairline = 中性 #2E2E33")
        XCTAssertEqual(resolved(V6Tokens.mist, .dark), uiColor(0x161618),
                       "Dark mist = 中性雾 #161618")
    }

    /// Dark 层级面必须是中性灰阶（D-1）：三通道差 ≤3 步（3.5/255 容浮点边界），无绿相。
    func testDarkSurfacesAreNeutralNotInkGreen() {
        let darkSurfaces: [(String, Color)] = [
            ("sheet", V6Tokens.sheet),
            ("surface", V6Tokens.surface),
            ("surfaceElevated", V6Tokens.surfaceElevated),
            ("well", V6Tokens.well),
        ]
        for (name, color) in darkSurfaces {
            let resolvedColor = resolved(color, .dark)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            XCTAssertTrue(resolvedColor.getRed(&r, green: &g, blue: &b, alpha: &a),
                          "\(name) 应可解析为 RGB")
            XCTAssertLessThanOrEqual(abs(g - r), 3.5 / 255, "Dark \(name) 中性（G≈R）")
            XCTAssertLessThanOrEqual(abs(g - b), 3.5 / 255, "Dark \(name) 中性（G≈B）")
        }
    }

    // MARK: - Hero / 语义（平移现值锁定）

    func testHeroAndSemanticParityWithV5Sources() {
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertEqual(resolved(V6Tokens.heroBackground, style),
                           resolved(V400Tokens.heroBackground, style),
                           "中性 Hero 面与 V400Tokens 逐值一致（D-4）")
            XCTAssertEqual(resolved(V6Tokens.heroInk, style),
                           resolved(V6Tokens.ink, style),
                           "heroInk = ink（中性面成对文字）")
            XCTAssertEqual(resolved(V6Tokens.infoInk, style),
                           resolved(V400Tokens.infoInk, style))
            XCTAssertEqual(resolved(V6Tokens.warningInk, style),
                           resolved(V400Tokens.warningInk, style))
            XCTAssertEqual(resolved(V6Tokens.dangerText, style),
                           resolved(V400Tokens.dangerText, style))
        }
        XCTAssertEqual(resolved(V6Tokens.heroBackground, .light), uiColor(0xFFFFFF),
                       "Hero 面 Light = 白")
        XCTAssertEqual(resolved(V6Tokens.heroBackground, .dark), uiColor(0x17171A),
                       "Hero 面 Dark = 中性 #17171A")
        XCTAssertEqual(resolved(V6Tokens.errorInk, .light),
                       resolved(QuietAtlasTokens.errorInk, .light))
        XCTAssertEqual(resolved(V6Tokens.successInk, .dark),
                       resolved(QuietAtlasTokens.successInk, .dark))
    }

    // MARK: - 圆角 / 间距 / 动效时长（与 V5 现行规范逐值平移）

    func testRadiusSpaceAndDurationParity() {
        XCTAssertEqual(V6Tokens.Radius.chip, QuietAtlasTokens.Radius.chip)
        XCTAssertEqual(V6Tokens.Radius.card, QuietAtlasTokens.Radius.card)
        XCTAssertEqual(V6Tokens.Radius.panel, QuietAtlasTokens.Radius.panel)
        XCTAssertEqual(V6Tokens.Radius.panelHero, QuietAtlasTokens.Radius.panelHero)
        XCTAssertEqual(V6Tokens.Space.pageHero, QuietAtlasTokens.Space.pageHero)
        XCTAssertEqual(V6Tokens.Space.pageList, QuietAtlasTokens.Space.pageList)
        XCTAssertEqual(V6Tokens.Space.panelPad, QuietAtlasTokens.Space.panelPad)
        XCTAssertEqual(V6Tokens.Space.sectionGap, QuietAtlasTokens.Space.sectionGap)
        XCTAssertEqual(V6Tokens.Duration.quick, 0.2, "quick 时长平移 QA motionQuick")
        XCTAssertEqual(V6Tokens.Duration.fade, 0.18, "fade 时长平移 V5Motion.fade")
        XCTAssertEqual(V6Tokens.Duration.reduceMotionFade, 0.1, "RM 淡变时长平移 V5Motion RM 口径")
        // 弹簧定版值不另立：press 0.32 / 0.72 仍以 V5Motion 为单源。
        XCTAssertEqual(V5Motion.spec(for: .press).response, 0.32)
        XCTAssertEqual(V5Motion.spec(for: .press).dampingFraction, 0.72)
    }
}
