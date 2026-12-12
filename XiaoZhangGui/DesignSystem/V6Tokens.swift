import SwiftUI
import UIKit

/// V6 设计 Token 单源（V6 Phase 1 第 1 批地基，2026-12-10 立项修订）。
///
/// 定位：V6 全新视觉体系的**值定义层**。与 V5Tokens（只转发不定义值）不同，
/// 本文件直接持有 V6 的色值/字阶/圆角/间距/动效时长字面值，作为 V6 的单源；
/// 后续 Phase 2 五页重建逐页改引用本层。旧令牌（V5Tokens / V400Tokens /
/// QuietAtlasTokens 等）本批一律不删、不改引用面，与本层并存过渡。
///
/// 值来源纪律（不凭空发明体系，全部有出处）：
/// - 品牌绿 accent：Light #146B52 / Dark #2FBF71，与 `QuietAtlasTokens.accent`、
///   `V400Tokens.greenInk` 逐值一致（V5 Phase 2 修正 1 定案，V6 沿用）；
///   由契约测试 `V6TokensContractTests` 逐值锁定。
/// - 画布：按 V6 计划第五节口径——Light 暖白 #FAF9F6（取代 QA 的 #F6F6F4，
///   向暖白方向微移一档）；Dark #0B0B0D（与 V5 画布深色同值，计划口径
///   「#0B0B0D 量级」）。
/// - 层级面：Light 浅灰取暖灰阶（well #F0EFE9 / hairline #E2E0D8）；
///   V6.1 B1（D-1 全产品深色面中性化，2026-12-12 最终裁决）Dark 层级面
///   由墨绿阶改中性深灰阶（sheet #101012 / surface #17171A /
///   surfaceElevated #1E1E21 / well #232326 / hairline #2E2E33 /
///   mist #161618），亮度档位与原墨绿阶同级、仅去绿相。
/// - 文本 ink 阶、语义色、圆角、间距、阴影/顶光边、字体轨：
///   逐值平移 QuietAtlasTokens / V400Tokens 现值。日历金体系已按 D-9
///   删除（并入中性 + accent）；护照卡色保留定义供存量引用，B3+ 收编。
/// - 动效：弹簧参数表继续用 `V5Motion`（六档定版值，本批不另立弹簧表）；
///   本层只承载时长令牌（quick 0.2 = QA motionQuick、fade 0.18 =
///   V5Motion.fade、reduceMotionFade 0.1 = V5Motion 的 RM 淡变时长，逐值平移）。
///
/// 纪律：
/// - 本文件仅 SwiftUI/UIKit 自包含（与 V5 三件套同例），Widget target 经
///   project.yml 双 target 编译共用同一源文件，不复制第二套。
/// - 本层值的任何变更须过契约测试并注明裁决依据；页面迁移在后续批次进行，
///   本批无任何页面引用本层。
enum V6Tokens {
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

    // MARK: - 画布与表面（V6.1：Light 暖白浅灰 / Dark 深黑中性，D-1）
    /// 暖白画布 #FAF9F6 / 深黑 #0B0B0D。禁用纯白与系统冷灰 #F2F2F7 作画布（沿 QA 纪律）。
    static var canvas: Color { adaptive(light: hex(0xFAF9F6), dark: hex(0x0B0B0D)) }
    /// 顶部雾气色，仅作画布顶部渐变，不填充组件（沿 QA 纪律）。
    static var mist: Color { adaptive(light: hex(0xEDEBE6), dark: hex(0x161618)) }
    /// 内容 Sheet 纯色面（表单 / 列表整页容器用）：白 / 中性 #101012。
    static var sheet: Color { adaptive(light: hex(0xFFFFFF), dark: hex(0x101012)) }
    /// 一般表面：白 / 中性 #17171A。
    static var surface: Color { adaptive(light: hex(0xFFFFFF), dark: hex(0x17171A)) }
    /// 抬升表面：白 / 中性 #1E1E21。
    static var surfaceElevated: Color { adaptive(light: hex(0xFFFFFF), dark: hex(0x1E1E21)) }
    /// 凹陷填充：分段控件轨道、选中药丸、进度轨道、chip。暖灰 #F0EFE9 / 中性 #232326。
    static var well: Color { adaptive(light: hex(0xF0EFE9), dark: hex(0x232326)) }
    static var hairline: Color { adaptive(light: hex(0xE2E0D8), dark: hex(0x2E2E33)) }
    /// 玻璃面板填充：白 72% / 中性深灰 60%，仅瞬态层（D-10），须配合材质模糊使用。
    static var glass: Color {
        adaptive(light: rgba(255, 255, 255, 0.72), dark: rgba(28, 28, 31, 0.60))
    }
    /// 更透的玻璃（仅瞬态层压在深色区上时用，D-10）。
    static var glassClear: Color {
        adaptive(light: rgba(255, 255, 255, 0.50), dark: rgba(28, 28, 31, 0.40))
    }
    /// A 质感纸面（报表 / 确认卡局部）：#FCFBF7 / 中性 #141416。
    static var paperAdaptive: Color {
        adaptive(light: hex(0xFCFBF7), dark: hex(0x141416))
    }

    // MARK: - 文本（逐值平移 QuietAtlasTokens）
    static var ink: Color { adaptive(light: hex(0x111113), dark: hex(0xF5F5F7)) }
    static var ink2: Color { adaptive(light: hex(0x6E6E73), dark: hex(0x98989F)) }
    static var ink3: Color { adaptive(light: hex(0xB4B4B9), dark: hex(0x4A4A50)) }
    static var secondaryInk: Color { adaptive(light: hex(0x3A3F47), dark: hex(0xC7C7CC)) }
    static var tertiaryInk: Color { adaptive(light: hex(0x5F646E), dark: hex(0x8E8E93)) }

    // MARK: - 品牌强调（品牌绿单源，与 V5 定案逐值一致）
    /// V6.1 预算：每屏最多一处主要绿强调、每组件最多一处（选中态/当前点/
    /// 主操作之一）。禁正文、禁大数字、禁面板填充、禁普通标题装饰。
    static var accent: Color { adaptive(light: hex(0x146B52), dark: hex(0x2FBF71)) }
    /// 强调色浅洗（次级操作底）：accent 10%（Light）/ 16%（Dark），平移 QA accentWash。
    static var accentWash: Color {
        adaptive(light: hex(0x146B52).withAlphaComponent(0.10),
                 dark: hex(0x2FBF71).withAlphaComponent(0.16))
    }

    // MARK: - 品牌绿分流（逐值平移 V400Tokens，禁混用纪律随出处）
    /// 绿色文本，与 accent 同值同源（Light #146B52 / Dark #2FBF71）。
    static var greenInk: Color { adaptive(light: hex(0x146B52), dark: hex(0x2FBF71)) }
    /// 图表图形专用 #1FA971。V6.1：退出普通文字与小组件/LA 主体；
    /// 禁大面积、禁正文、禁浅底按钮，存量引用 B3+ 逐页收编至 accent/中性。
    static let brandGreen = Color(hex: 0x1FA971)
    /// 恒深色面（锁屏 LA/灵动岛）上的 accent 固定值 = Dark accent #2FBF71，
    /// 不随系统深浅漂移（浅色 accent #146B52 压黑底对比不足）。
    static let accentOnDark = Color(hex: 0x2FBF71)
    /// 主按钮实心底 #146B52（白字 6.45:1），Light/Dark 同值。
    static let primaryButton = Color(hex: 0x146B52)
    /// 大面积绿唯一合法形态：brandGreen 10%（Light）/ 14%（Dark）底。
    static var greenTint: Color {
        adaptive(light: hex(0x1FA971).withAlphaComponent(0.10),
                 dark: hex(0x1FA971).withAlphaComponent(0.14))
    }

    // MARK: - Hero 面（V6.1 D-4 中性化：经营头卡与 heroBackground 中性，
    // 不破坏 Revenue Hero 结构；底/字成对自适应，禁再压深绿底）
    /// 中性主体面：白 / #17171A（与 surface 同值，语义独立保留）。
    static var heroBackground: Color { adaptive(light: hex(0xFFFFFF), dark: hex(0x17171A)) }
    /// Hero 面上的主文字：ink 同值（#111113 / #F5F5F7）。
    static var heroInk: Color { adaptive(light: hex(0x111113), dark: hex(0xF5F5F7)) }

    // MARK: - 护照卡渐变（逐值平移 QuietAtlasTokens，深浅两模不变色）
    /// 主数据卡：今日营业额 / 经营报告头卡。
    static let passportNavyTop = Color(hex: 0x1A1F6E)
    static let passportNavyBottom = Color(hex: 0x2A1E8C)
    /// 风险专用：临期 / 退货警示。禁止作装饰或普通数据卡。
    static let passportCrimsonTop = Color(hex: 0xB3122E)
    static let passportCrimsonBottom = Color(hex: 0x7E0C22)
    /// 配送专用：客户需求 / 配送状态卡。
    static let passportTealTop = Color(hex: 0x0E6B6B)
    static let passportTealBottom = Color(hex: 0x0A4C57)
    /// 护照卡上的文本层级（白 100 / 72 / 50）。
    static let passportInk = Color.white
    static let passportInk2 = Color.white.opacity(0.72)
    static let passportInk3 = Color.white.opacity(0.50)
    static let passportHairline = Color.white.opacity(0.22)

    // 日历金体系已删除（V6.1 D-9：并入中性 + accent，不留独立金色体系；
    // 今日 = ink 实心、选中 = accent 环、操作 = ink，见 ScheduleView）。

    // MARK: - 语义（逐值平移 QuietAtlasTokens / V400Tokens）
    /// 优先文字与字重，颜色只作小字 / 小字形（沿 QA 纪律）。
    static let errorInk = Color(hex: 0xC2452D)
    static let successInk = Color(hex: 0x3F7D58)
    static var infoInk: Color { adaptive(light: hex(0x0856B3), dark: hex(0x409CFF)) }
    static var warningInk: Color { adaptive(light: hex(0xB25000), dark: hex(0xFFB340)) }
    static var dangerText: Color { adaptive(light: hex(0xD03028), dark: hex(0xFF6B6B)) }
    /// 金额与涨跌一律用 ink + 正负号，不染红绿（沿 QA 硬规则）。

    // MARK: - 圆角（逐值平移 QuietAtlasTokens.Radius）
    enum Radius {
        static let chip: CGFloat = 12        // chip
        static let tile: CGFloat = 14        // 小块
        static let card: CGFloat = 16        // 内容卡
        static let passport: CGFloat = 18    // 护照卡
        static let sheet: CGFloat = 22       // Sheet 顶部
        static let panelTile: CGFloat = 24   // 瓷砖面板
        static let panel: CGFloat = 26       // 列表面板
        static let panelHero: CGFloat = 28   // 头图 / 图表面板
        static let full: CGFloat = 999       // 胶囊
    }

    // MARK: - 间距（逐值平移 QuietAtlasTokens.Space）
    enum Space {
        static let pageHero: CGFloat = 20
        static let pageList: CGFloat = 16
        static let panelGap: CGFloat = 14
        static let panelPad: CGFloat = 18
        static let row: CGFloat = 54
        static let rowTwoLine: CGFloat = 66
        static let sectionGap: CGFloat = 26
    }

    // MARK: - 层级（逐值平移 QuietAtlasTokens：全系统唯一阴影 + 顶光边）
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

    // MARK: - 动效时长（弹簧参数表仍走 V5Motion，本层只承载时长）
    enum Duration {
        /// 通用短动效 0.2s（平移 QuietAtlasTokens.motionQuick 的 easeInOut 时长）。
        static let quick: Double = 0.2
        /// 短淡变 0.18s（平移 V5Motion.fade 的 easeOut 时长）。
        static let fade: Double = 0.18
        /// Reduce Motion 下 press / micro 的淡变时长 0.1s（平移 V5Motion RM 口径）。
        static let reduceMotionFade: Double = 0.1
    }
    /// 通用短动效（平移 QuietAtlasTokens.motionQuick，逐值一致）。
    static let motionQuick = Animation.easeInOut(duration: Duration.quick)
    /// 面板弹簧（平移 QuietAtlasTokens.motionPanel，逐值一致；
    /// 语义化弹簧档位一律走 V5Motion，本令牌仅作地基平移保留）。
    static let motionPanel = Animation.spring(response: 0.35, dampingFraction: 0.9)

    // MARK: - 字体（逐值平移 QuietAtlasTokens；系统字体唯一，中文由系统自动落字）
    /// 大数字：500 中等字重，禁 700+、禁细体。size 按版位取 96 / 64 / 36。
    static func figure(size: CGFloat) -> Font {
        Font.system(size: size, weight: .medium)
    }
    /// 数字的单位 / 货币符：约 40% 尺寸、ink2、同基线。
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
    /// 行内数值一律等宽数字。
    static let rowValue = Font.system(size: 17, weight: .regular).monospacedDigit()
    /// 护照卡标签：压缩字距口径（中文标签不用大写）。
    static let passportLabel = Font.system(size: 10, weight: .semibold)
    /// 护照卡数字：36pt Bold 等宽数字。
    static func passportFigure() -> Font {
        Font.system(size: 36, weight: .bold).monospacedDigit()
    }
    /// 分节标题（17pt semibold）。
    static let sectionHead = Font.system(size: 17, weight: .semibold)
    /// 备忘 / AI 的衬线阅读体（系统 serif 设计，中文字形回退宋体类衬线）。
    static func serifReading(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        Font.system(size: size, weight: weight, design: .serif)
    }
    /// 衬线阅读轨（文本样式版，保留 Dynamic Type 缩放；仅阅读正文用，
    /// 金额/数据一律走 figureAmount 系统数字轨——沿 V5 分诊裁决）。
    static func serifReading(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        Font.system(style, design: .serif, weight: weight)
    }

    /// 金额与数据主数字的系统数字轨（平移 V5Tokens.figureAmount 样式版）：
    /// 文本样式驱动字号，系统字体 + 等宽数字。
    static func figureAmount(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        Font.system(style, weight: weight).monospacedDigit()
    }

    /// 金额系统数字轨（显式字号版，平移 V5Tokens.figureAmount(size:) 实现）：
    /// 经 UIFontMetrics 缩放，与样式版同轨，仅构造方式不同。
    static func figureAmount(size: CGFloat, relativeTo style: Font.TextStyle = .largeTitle, weight: Font.Weight = .regular) -> Font {
        let uiStyle: UIFont.TextStyle = switch style {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .body: .body
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
        let uiWeight: UIFont.Weight = switch weight {
        case .ultraLight: .ultraLight
        case .thin: .thin
        case .light: .light
        case .regular: .regular
        case .medium: .medium
        case .semibold: .semibold
        case .bold: .bold
        case .heavy: .heavy
        case .black: .black
        default: .regular
        }
        let base = UIFont.systemFont(ofSize: size, weight: uiWeight)
        return Font(UIFontMetrics(forTextStyle: uiStyle).scaledFont(for: base)).monospacedDigit()
    }
}
