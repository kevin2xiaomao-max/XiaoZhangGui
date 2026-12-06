import SwiftUI
import UIKit

/// Quiet Atlas 设计 Token（V4.0 第二轮视觉重构的唯一 Token 源）。
///
/// 来源（均为 Stringers 风格库真实规格，2026-12-03 实读）：
/// - 骨架：Native（styles/cards/native.md）——画布 / 玻璃面板 / 顶光边 / 大数字规则 / 悬浮导航。
/// - 数据场景：Atlas Visa（styles/cards/atlas-visa.md）——护照卡渐变 / 压缩数字 / 胶囊栏。
/// - 内容页骨架参考：Olive Hashmark（纸面直写 + 分节）；备忘 / AI 阅读感参考 Ivory Tide（衬线句、无气泡）。
///
/// 与来源的裁决差异（按用户视觉原则收窄，逐项注明）：
/// 1. Native 的唯一强调色原为琥珀 #B4791F。V4.0 阶段 4 曾改用系统蓝 #0A84FF；
///    V5 Phase 2 用户修正 1 定案：品牌强调恢复品牌绿，accent 改用 V400Tokens.greenInk
///    现值（Light #146B52 / Dark #2FBF71）；系统蓝只保留系统语义与原生控件着色，
///    不再作产品品牌强调色（信息语义蓝仍走 V400Tokens.infoInk，不经本 Token）。
/// 2. Atlas 的卫星地图天幕不落地；护照卡的天幕语义改为首页 / 报告顶部的藏青数据区。
/// 3. Olive Hashmark 的橄榄黄绿 #B3C249 不采用（近荧光绿）；Editorial 强调改用 Atlas 青 #0E6B6B 系。
/// 4. 日历金不在此重定义：沿用 V400Tokens.goldToday / goldRing / goldInk（既有定案，日历专属）。
/// 5. 品牌绿不废止但退出 Quiet Atlas 语义层：旧页面迁移完成前，V400Tokens 继续供未迁移页面使用。
enum QuietAtlasTokens {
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
    private static func rgba(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat) -> UIColor {
        UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: a)
    }

    // MARK: - 画布与表面（Native §2）
    /// 暖白画布 #F6F6F4 / 深色 #0B0B0D。禁用纯白与系统冷灰 #F2F2F7 作画布。
    static var canvas: Color { adaptive(light: hex(0xF6F6F4), dark: hex(0x0B0B0D)) }
    /// 顶部雾气色，仅作画布顶部渐变，不填充组件。
    static var mist: Color { adaptive(light: hex(0xDCE5EB), dark: hex(0x141A20)) }
    /// 玻璃面板填充：白 72% / 深灰 60%，须配合材质模糊使用（见 QAPanel）。
    static var glass: Color {
        adaptive(light: rgba(255, 255, 255, 0.72), dark: rgba(44, 44, 48, 0.60))
    }
    /// 更透的玻璃（压在藏青数据区上的面板用）。
    static var glassClear: Color {
        adaptive(light: rgba(255, 255, 255, 0.50), dark: rgba(44, 44, 48, 0.40))
    }
    /// 凹陷填充：分段控件轨道、选中药丸、进度轨道、chip。
    static var well: Color { adaptive(light: hex(0xECECE9), dark: hex(0x2A2A2E)) }
    /// Atlas 式内容 Sheet 纯色面（表单 / 列表整页容器用，与玻璃面板二选一，不混用）。
    static var sheet: Color { adaptive(light: hex(0xFFFFFF), dark: hex(0x111114)) }
    static var hairline: Color { adaptive(light: hex(0xDCDCD8), dark: hex(0x303034)) }

    // MARK: - 文本（Native §2）
    static var ink: Color { adaptive(light: hex(0x111113), dark: hex(0xF5F5F7)) }
    static var ink2: Color { adaptive(light: hex(0x6E6E73), dark: hex(0x98989F)) }
    static var ink3: Color { adaptive(light: hex(0xB4B4B9), dark: hex(0x4A4A50)) }

    // MARK: - 唯一强调色（V5 修正 1：品牌绿，色值与 V400Tokens.greenInk 同源）
    /// 每屏预算 2–4 处（Native 的琥珀预算规则平移）：选中态、当前行、图表已行进段、当前点。
    /// 禁正文、禁大数字、禁面板填充。
    static var accent: Color { adaptive(light: hex(0x146B52), dark: hex(0x2FBF71)) }
    /// 强调色浅洗（次级操作底）。
    static var accentWash: Color {
        adaptive(light: hex(0x146B52).withAlphaComponent(0.10),
                 dark: hex(0x2FBF71).withAlphaComponent(0.16))
    }

    // MARK: - 护照卡渐变（Atlas Visa，深浅两模不变色）
    /// 主数据卡：今日营业额 / 经营报告头卡。
    static let passportNavyTop = Color(hex: 0x1A1F6E)
    static let passportNavyBottom = Color(hex: 0x2A1E8C)
    /// 风险专用：临期 / 退货警示。禁止作装饰或普通数据卡。
    static let passportCrimsonTop = Color(hex: 0xB3122E)
    static let passportCrimsonBottom = Color(hex: 0x7E0C22)
    /// 配送专用（Atlas Teal）：客户需求 / 配送状态卡。
    static let passportTealTop = Color(hex: 0x0E6B6B)
    static let passportTealBottom = Color(hex: 0x0A4C57)
    /// 护照卡上的文本层级（白 100 / 72 / 50，源 Atlas §3）。
    static let passportInk = Color.white
    static let passportInk2 = Color.white.opacity(0.72)
    static let passportInk3 = Color.white.opacity(0.50)
    static let passportHairline = Color.white.opacity(0.22)

    // MARK: - 语义（Native §2：优先文字与字重，颜色只作小字 / 小字形）
    static let errorInk = Color(hex: 0xC2452D)
    static let successInk = Color(hex: 0x3F7D58)
    /// 金额与涨跌一律用 ink + 正负号，不染红绿（Native 硬规则）。

    // MARK: - 圆角（Native 面板族 + Atlas 内容族）
    enum Radius {
        static let chip: CGFloat = 12        // Atlas chip
        static let tile: CGFloat = 14        // Atlas tile / Native 小块
        static let card: CGFloat = 16        // Atlas 内容卡
        static let passport: CGFloat = 18    // Atlas 护照卡
        static let sheet: CGFloat = 22       // Atlas Sheet 顶部
        static let panelTile: CGFloat = 24   // Native 瓷砖面板
        static let panel: CGFloat = 26       // Native 列表面板
        static let panelHero: CGFloat = 28   // Native 头图 / 图表面板
        static let full: CGFloat = 999       // 胶囊
    }

    // MARK: - 间距（Native front matter）
    enum Space {
        static let pageHero: CGFloat = 20
        static let pageList: CGFloat = 16
        static let panelGap: CGFloat = 14
        static let panelPad: CGFloat = 18
        static let row: CGFloat = 54
        static let rowTwoLine: CGFloat = 66
        static let sectionGap: CGFloat = 26
    }

    // MARK: - 层级（Native §4：全系统唯一阴影 + 顶光边）
    /// 唯一阴影：0 / 10 / 30，ink 7%。
    static let panelShadowColor = Color(red: 17 / 255, green: 17 / 255, blue: 19 / 255).opacity(0.07)
    static let panelShadowRadius: CGFloat = 30
    static let panelShadowY: CGFloat = 10
    /// 顶光边渐变：浅色白 95% → 25%；深色白 18% → 4%。
    static var rimGradient: LinearGradient {
        LinearGradient(
            colors: [rimTop, rimBottom],
            startPoint: .top, endPoint: .bottom
        )
    }
    private static var rimTop: Color {
        adaptive(light: rgba(255, 255, 255, 0.95), dark: rgba(255, 255, 255, 0.18))
    }
    private static var rimBottom: Color {
        adaptive(light: rgba(255, 255, 255, 0.25), dark: rgba(255, 255, 255, 0.04))
    }

    // MARK: - 字体（Native §3：系统字体唯一；中文 PingFang SC 由系统自动落字）
    /// 大数字：500 中等字重，禁 700+、禁细体。size 按版位取 96 / 64 / 36。
    static func figure(size: CGFloat) -> Font {
        Font.system(size: size, weight: .medium)
    }
    /// 数字的单位 / 货币符：约 40% 尺寸、ink2、同基线（组件 QAFigure 实现）。
    static func figureUnit(size: CGFloat) -> Font {
        Font.system(size: size, weight: .medium)
    }
    static let largeTitle = Font.system(size: 34, weight: .bold)
    static let statement = Font.system(size: 20, weight: .semibold)
    static let rowTitle = Font.system(size: 17, weight: .regular)
    static let rowTitleCurrent = Font.system(size: 17, weight: .semibold)
    static let label = Font.system(size: 15, weight: .semibold)
    static let subline = Font.system(size: 15, weight: .regular)
    static let caption = Font.system(size: 12, weight: .regular)
    /// 行内数值一律等宽数字（Native §3）。
    static let rowValue = Font.system(size: 17, weight: .regular).monospacedDigit()
    /// 护照卡标签：压缩、大写、字距（Atlas §3）；中文标签不用大写、保留压缩与字距。
    static let passportLabel = Font.system(size: 10, weight: .semibold)
    /// 护照卡数字：36pt Condensed Bold（Atlas §3）。
    static func passportFigure() -> Font {
        Font.system(size: 36, weight: .bold).monospacedDigit()
    }
    /// Editorial 分节标题（Olive Hashmark 骨架：17.5pt semibold）。
    static let sectionHead = Font.system(size: 17, weight: .semibold)
    /// 备忘 / AI 的衬线阅读体（Ivory Tide：New York 即系统 serif 设计）。
    static func serifReading(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        Font.system(size: size, weight: weight, design: .serif)
    }

    // MARK: - 动效（轻量、iOS 习惯；Reduce Motion 由调用点按现有 V32Motion.resolve 收敛）
    static let motionQuick = Animation.easeInOut(duration: 0.2)
    static let motionPanel = Animation.spring(response: 0.35, dampingFraction: 0.9)
}
