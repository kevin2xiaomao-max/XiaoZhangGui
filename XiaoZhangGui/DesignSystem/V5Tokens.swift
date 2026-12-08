import SwiftUI
import UIKit

/// V5 设计 Token 单源转发层（Phase 3 第 0 批地基，2026-12-07 用户批准）。
///
/// 本文件**只做语义名 → 现有定义的逐属性转发，不引入任何新字面色值**。
/// 现值唯一出处仍是 `QuietAtlasTokens`（QA 中性轨）与 `V400Tokens`（Fusion 轨）；
/// 本层存在的意义是让后续批次的页面迁移「换引用不换值」：页面改引用本层语义名，
/// 值由本层单点决定，任一批次回滚即恢复上一批视觉。
///
/// 单源映射表（左 = 本层语义名，右 = 现值出处；值以出处文件为准，本表不复写数值，
/// 仅注明已核对的关键锚点）：
/// - 画布/表面：`canvas` / `mist` / `sheet` / `well` / `hairline` / `glass` / `glassClear`
///   → `QuietAtlasTokens` 同名属性。锚点核对：`canvas` 现值 Light #F6F6F4 / Dark #0B0B0D，
///   与用户 Phase 3 裁决「画布基底 = QA 中性」逐值一致（2026-12-07 实查）。
/// - 文本：`ink` / `ink2` / `ink3` → `QuietAtlasTokens` 同名属性。
/// - 品牌强调：`accent` / `accentWash` → `QuietAtlasTokens` 同名属性
///   （现值 = 品牌绿 Light #146B52 / Dark #2FBF71，Phase 2 修正 1 定案）。
/// - 品牌绿分流：`greenInk`（绿字）/ `brandGreen`（图形专用）/ `primaryButton`（主按钮实心底）/
///   `greenTint`（大面积绿唯一合法形态）→ `V400Tokens` 同名属性，禁混用纪律随出处注释。
/// - 深墨绿 Hero：`heroBackground` / `heroInk` → `V400Tokens` 同名属性。
/// - 护照卡：`passport*` → `QuietAtlasTokens` 同名属性（藏青数据区 / 绯红风险 / 青配送）。
/// - 日历金（仅日历可用）：`goldToday` / `goldRing` / `goldInk` / `calendarActionInk`
///   → `V400Tokens` 同名属性；非日历页面禁止引用本组。
/// - 信息/警示/危险语义：`infoInk` / `warningInk` → `V400Tokens`；`dangerText` → `V400Tokens`；
///   `errorInk` / `successInk` → `QuietAtlasTokens`。
/// - 历史表面（未迁移页面仍在用，迁移批次逐页收敛，本层仅转发登记）：
///   `legacyPageBackground` → `V400Tokens.pageBackground`（Fusion 画布，**新代码禁用**，
///   V5 画布单源是 `canvas`）；`paper` / `paperAdaptive` / `surface` / `fill` /
///   `surfaceElevated` / `secondaryInk` / `tertiaryInk` / `userBubble` → `V400Tokens` 同名属性。
/// - 圆角/间距：`Radius` / `Space` → `QuietAtlasTokens` 同名嵌套类型（typealias 转发）。
/// - 阴影/顶光边：`panelShadow*` / `rimGradient` → `QuietAtlasTokens` 同名属性。
/// - 字体：`figure` / `figureUnit` / `serifReading` 及静态字阶 → `QuietAtlasTokens`；
///   `serifAmount` → `V400Tokens.serifAmount`（金额衬线轨，本层只转发、不改变值）；
///   `figureAmount` 为系统数字轨（本层新定义，见其注释）：金额/数据主数字一律走此轨，
///   衬线只留标题与阅读场景。首页调用点已于 Phase 3 第 2 批完成分诊迁移，
///   其余页面随各自批次逐点分诊。
///
/// 纪律：
/// - 新增页面与已迁移页面只许引用本层语义名，禁止再直引 `QuietAtlasTokens` / `V400Tokens` 色值。
/// - 本层任何属性的「改值」都不在本层做：先改出处、过契约测试，再由本层自然跟随；
///   若将来要让本层与出处分叉，必须单独提交并注明裁决依据。
enum V5Tokens {

    // MARK: - 画布与表面（QuietAtlasTokens）
    static var canvas: Color { QuietAtlasTokens.canvas }
    static var mist: Color { QuietAtlasTokens.mist }
    static var sheet: Color { QuietAtlasTokens.sheet }
    static var well: Color { QuietAtlasTokens.well }
    static var hairline: Color { QuietAtlasTokens.hairline }
    static var glass: Color { QuietAtlasTokens.glass }
    static var glassClear: Color { QuietAtlasTokens.glassClear }

    // MARK: - 文本（QuietAtlasTokens）
    static var ink: Color { QuietAtlasTokens.ink }
    static var ink2: Color { QuietAtlasTokens.ink2 }
    static var ink3: Color { QuietAtlasTokens.ink3 }

    // MARK: - 品牌强调（QuietAtlasTokens，现值 = 品牌绿）
    static var accent: Color { QuietAtlasTokens.accent }
    static var accentWash: Color { QuietAtlasTokens.accentWash }

    // MARK: - 品牌绿分流（V400Tokens，禁混用）
    static var greenInk: Color { V400Tokens.greenInk }
    static var brandGreen: Color { V400Tokens.brandGreen }
    static var primaryButton: Color { V400Tokens.primaryButton }
    static var greenTint: Color { V400Tokens.greenTint }

    // MARK: - 深墨绿 Hero（V400Tokens）
    static var heroBackground: Color { V400Tokens.heroBackground }
    static var heroInk: Color { V400Tokens.heroInk }

    // MARK: - 护照卡（QuietAtlasTokens）
    static var passportNavyTop: Color { QuietAtlasTokens.passportNavyTop }
    static var passportNavyBottom: Color { QuietAtlasTokens.passportNavyBottom }
    static var passportCrimsonTop: Color { QuietAtlasTokens.passportCrimsonTop }
    static var passportCrimsonBottom: Color { QuietAtlasTokens.passportCrimsonBottom }
    static var passportTealTop: Color { QuietAtlasTokens.passportTealTop }
    static var passportTealBottom: Color { QuietAtlasTokens.passportTealBottom }
    static var passportInk: Color { QuietAtlasTokens.passportInk }
    static var passportInk2: Color { QuietAtlasTokens.passportInk2 }
    static var passportInk3: Color { QuietAtlasTokens.passportInk3 }
    static var passportHairline: Color { QuietAtlasTokens.passportHairline }

    // MARK: - 日历金（V400Tokens，仅日历可用）
    static var goldToday: Color { V400Tokens.goldToday }
    static var goldRing: Color { V400Tokens.goldRing }
    static var goldInk: Color { V400Tokens.goldInk }
    static var calendarActionInk: Color { V400Tokens.calendarActionInk }

    // MARK: - 信息 / 警示 / 危险语义
    static var infoInk: Color { V400Tokens.infoInk }
    static var warningInk: Color { V400Tokens.warningInk }
    static var dangerText: Color { V400Tokens.dangerText }
    static var errorInk: Color { QuietAtlasTokens.errorInk }
    static var successInk: Color { QuietAtlasTokens.successInk }

    // MARK: - 历史表面（仅转发登记，新代码禁用 legacyPageBackground）
    static var legacyPageBackground: Color { V400Tokens.pageBackground }
    static var paper: Color { V400Tokens.paper }
    static var paperAdaptive: Color { V400Tokens.paperAdaptive }
    static var surface: Color { V400Tokens.surface }
    static var fill: Color { V400Tokens.fill }
    static var surfaceElevated: Color { V400Tokens.surfaceElevated }
    static var secondaryInk: Color { V400Tokens.secondaryInk }
    static var tertiaryInk: Color { V400Tokens.tertiaryInk }
    static var userBubble: Color { V400Tokens.userBubble }

    // MARK: - 圆角 / 间距（QuietAtlasTokens 嵌套类型转发）
    typealias Radius = QuietAtlasTokens.Radius
    typealias Space = QuietAtlasTokens.Space

    // MARK: - 层级：唯一阴影 + 顶光边（QuietAtlasTokens）
    static var panelShadowColor: Color { QuietAtlasTokens.panelShadowColor }
    static var panelShadowRadius: CGFloat { QuietAtlasTokens.panelShadowRadius }
    static var panelShadowY: CGFloat { QuietAtlasTokens.panelShadowY }
    static var rimGradient: LinearGradient { QuietAtlasTokens.rimGradient }

    // MARK: - 字体（QuietAtlasTokens；金额衬线轨转发 V400Tokens，系统数字轨见 figureAmount）
    static func figure(size: CGFloat) -> Font { QuietAtlasTokens.figure(size: size) }
    static func figureUnit(size: CGFloat) -> Font { QuietAtlasTokens.figureUnit(size: size) }
    static var largeTitle: Font { QuietAtlasTokens.largeTitle }
    static var statement: Font { QuietAtlasTokens.statement }
    static var rowTitle: Font { QuietAtlasTokens.rowTitle }
    static var rowTitleCurrent: Font { QuietAtlasTokens.rowTitleCurrent }
    static var label: Font { QuietAtlasTokens.label }
    static var subline: Font { QuietAtlasTokens.subline }
    static var caption: Font { QuietAtlasTokens.caption }
    static var rowValue: Font { QuietAtlasTokens.rowValue }
    static var passportLabel: Font { QuietAtlasTokens.passportLabel }
    static func passportFigure() -> Font { QuietAtlasTokens.passportFigure() }
    static var sectionHead: Font { QuietAtlasTokens.sectionHead }
    static func serifReading(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        QuietAtlasTokens.serifReading(size: size, weight: weight)
    }
    /// 衬线阅读轨（文本样式版，Phase 3 第 5 批备忘正文裁决落位）：与 QA
    /// `serifReading(size:)` 同一字体族（系统衬线设计 New York，中文字形回退
    /// 宋体类衬线，与 Georgia 的无中文字形回退问题不同），改由文本样式驱动
    /// 字号以保留 Dynamic Type 缩放（`figureAmount(_:)` 样式版同例）。
    /// 仅用于阅读正文（备忘正文，裁决见 V5-FINAL-PROGRESS 第 5 批记录）；
    /// 金额/数据一律走 `figureAmount` 系统数字轨。
    static func serifReading(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        Font.system(style, weight: weight, design: .serif)
    }
    static func serifAmount(size: CGFloat, relativeTo: Font.TextStyle = .largeTitle) -> Font {
        V400Tokens.serifAmount(size: size, relativeTo: relativeTo)
    }

    /// 金额与数据主数字的系统数字轨（Phase 3 第 2 批分诊落位，用户裁决「金额走系统数字字体」）：
    /// 文本样式驱动字号——默认字号与被替代的 `serifAmount(size:relativeTo:)` 调用点逐点对齐
    /// （.title3 = 20pt、.headline = 17pt），且同为样式相对缩放，Dynamic Type 行为一致；
    /// 系统字体 + 等宽数字。衬线轨（`serifAmount` / `serifReading`）只留标题与阅读场景。
    static func figureAmount(_ style: Font.TextStyle, weight: Font.Weight = .regular) -> Font {
        Font.system(style, weight: weight).monospacedDigit()
    }

    /// 金额系统数字轨（显式字号版，Phase 3 第 4 批）：与 `serifAmount(size:relativeTo:)`
    /// 逐点对齐——同字号、同 relativeTo 动态缩放语义（经 UIFontMetrics 缩放系统字体实现，
    /// 与 Georgia 轨的 Font.custom(size:relativeTo:) 在缩放行为上等价），仅字体轨不同。
    /// 供原以 size+relativeTo 构造的金额点分诊迁移（日报 38 / 月报 44 / 记账编辑 22·34 等）；
    /// 字号恰为某文本样式默认值的点用 `figureAmount(_:weight:)` 样式版。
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
