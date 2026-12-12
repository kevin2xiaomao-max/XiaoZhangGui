import SwiftUI
import UIKit

/// V4.0 Fusion 设计 Token。
/// 来源：design/v40-fusion/01-design-system.md §1/§9 + 04-swiftui-spec.md §2。
/// 落入仓库时：放 DesignSystem/ 下独立文件，逐页替换调用点，并跑全量 CI 验证；
/// 不得全局查找替换 businessGreen / heroGold（见 TOKEN-MAP）。
enum V400Tokens {
    private static func adaptive(light: UIColor, dark: UIColor) -> Color {
        Color(UIColor { trait in
            trait.userInterfaceStyle == .dark ? dark : light
        })
    }
    private static func hex(_ v: UInt32) -> UIColor {
        UIColor(red: CGFloat((v >> 16) & 0xFF) / 255,
                green: CGFloat((v >> 8) & 0xFF) / 255,
                blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }

    // 日历金体系已删除（V6.1 D-9 并入中性 + accent）。

    // MARK: - 品牌绿（分流使用，禁混用）
    /// 图表 / 选中 / 图形专用 #1FA971。禁大面积、禁正文、禁浅底按钮。
    static let brandGreen = Color(hex: 0x1FA971)
    /// 绿色文本：Light #146B52 / Dark #2FBF71。
    static var greenInk: Color {
        adaptive(light: hex(0x146B52), dark: hex(0x2FBF71))
    }
    /// 主按钮实心底 #146B52（白字 6.45:1），Light/Dark 同值。
    static let primaryButton = Color(hex: 0x146B52)
    /// 大面积绿唯一合法形态：brandGreen 10%（Light）/ 14%（Dark）底 + 绿描边。
    static var greenTint: Color {
        adaptive(light: hex(0x1FA971).withAlphaComponent(0.10), dark: hex(0x1FA971).withAlphaComponent(0.14))
    }

    /// Hero 面 V6.1 D-4 中性化（与 V6Tokens.heroBackground/heroInk 同值）：
    /// 白 / #17171A 底 + ink 字，禁深绿铺底。
    static var heroBackground: Color { adaptive(light: hex(0xFFFFFF), dark: hex(0x17171A)) }
    static var heroInk: Color { adaptive(light: hex(0x111113), dark: hex(0xF5F5F7)) }
    static var infoInk: Color { adaptive(light: hex(0x0856B3), dark: hex(0x409CFF)) }
    static var warningInk: Color { adaptive(light: hex(0xB25000), dark: hex(0xFFB340)) }
    // MARK: - 页面与纸面
    /// V6.1 统一画布：Light #FAF9F6 / Dark #0B0B0D（原绿调底退场）。
    static var pageBackground: Color {
        adaptive(light: hex(0xFAF9F6), dark: hex(0x0B0B0D))
    }
    /// A 质感表面（报表 / 确认卡局部）#FCFBF7。
    static let paper = Color(hex: 0xFCFBF7)
    /// 收据纸面来自设计提交 cde375c 的 fusion-kit.jsx 双主题表。
    /// Dark 中性 #141416（V6.1 D-1 去墨绿）。
    static var paperAdaptive: Color {
        adaptive(light: hex(0xFCFBF7), dark: hex(0x141416))
    }
    static var surface: Color {
        adaptive(light: hex(0xFFFFFF), dark: hex(0x17171A))
    }
    static var secondaryInk: Color { adaptive(light: hex(0x3A3F47), dark: hex(0xC7C7CC)) }
    static var tertiaryInk: Color { adaptive(light: hex(0x5F646E), dark: hex(0x8E8E93)) }
    static var fill: Color { adaptive(light: hex(0xF0EFE9), dark: hex(0x232326)) }
    static var surfaceElevated: Color {
        adaptive(light: hex(0xFFFFFF), dark: hex(0x1E1E21))
    }

    // MARK: - 气泡与语义
    /// 用户聊天气泡 #0A6ED1（白字达标；原 #0A84FF 仅 4.0，不用）。
    static let userBubble = Color(hex: 0x0A6ED1)
    /// 危险文本 #D03028（白底 4.94）。
    static var dangerText: Color { adaptive(light: hex(0xD03028), dark: hex(0xFF6B6B)) }

    // MARK: - 金额衬线（仅金额 / 日报数值 / 确认卡金额 / 进度头数字）
    /// Georgia / Songti SC + tabular-nums；relativeTo 保证动态字体缩放。
    static func serifAmount(size: CGFloat, relativeTo: Font.TextStyle = .largeTitle) -> Font {
        Font.custom("Georgia", size: size, relativeTo: relativeTo)
            .monospacedDigit()
    }
}
