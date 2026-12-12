import SwiftUI

/// V3.8 重建 · Home 视觉 Tokens（生产）。
///
/// 依据 `02_设计与交互升级说明.md` §正确的视觉 DNA：
/// - Canvas Light 暖白 / Dark 墨绿黑（复用 V371.Colors.canvas）
/// - Accent 低饱和经营绿；Hero 深墨绿卡片（Light/Dark 通用）
/// - Page 16pt，Section 24pt，Group radius 20pt，行高 ≥60pt，触点 ≥44pt
/// - Hero 数字 SF Rounded 等宽，54pt；不引入第三方字体
enum V38HomeStyle {
    /// Hero 面中性（V6.1 D-4，与 V6Tokens.heroBackground 同值）。
    static var heroBackground: Color { V6Tokens.heroBackground }
    /// Hero 面上的次级文字（ink2）。
    static var heroSecondary: Color { V6Tokens.ink2 }
    /// 经营绿（Accent）。
    /// V5 Phase 3 第 3 批合一（2026-12-07 已批）：原固定色 #388C6B
    /// （red 0.22 / green 0.55 / blue 0.42，不随深浅变化）退场，与待办侧统一
    /// 转发品牌绿单源 `V5Tokens.accent`（Light #146B52 / Dark #2FBF71，自适应）。
    /// 影响面实查：本定义在本批前的唯一消费方是 `V38ScheduleStyle.accent`，
    /// 而其在 ScheduleView 内已被 V392 契约明令禁用（零渲染消费）；首页视图
    /// 无任何直接调用点。故合一不改变现行任何渲染，第 3 批截图对照为证。
    static var businessGreen: Color { V5Tokens.accent }

    /// Section 标题（"今天的经营" / "问小掌柜" / "今日事项"）。
    /// V3.8 PR-D C3：20pt == .title3 默认字号，语义样式获得动态字体缩放。
    static let sectionTitle: Font = .title3.weight(.bold)
    /// Hero 金额：54pt SF Rounded 等宽（展示型大数字，基准值）。
    /// V3.8 PR-D C3：调用点（HomeView）用 @ScaledMetric 随动放大，见 scaledHeroAmount(size:)。
    static let heroAmount: Font = .system(size: 54, weight: .semibold, design: .rounded).monospacedDigit()
    /// 日期大数字（展示型基准值，调用点随动见 scaledDateNumber(size:)）。
    static let dateNumber: Font = .system(size: 64, weight: .bold, design: .default)

    /// V3.8 PR-D C3：随动 Hero 金额——Token 层无法用 @ScaledMetric，
    /// 展示型大数字由调用点传入 @ScaledMetric 缩放后的字号。
    static func scaledHeroAmount(size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .rounded).monospacedDigit()
    }

    /// V3.8 PR-D C3：随动日期大数字。
    static func scaledDateNumber(size: CGFloat) -> Font {
        .system(size: size, weight: .bold, design: .default)
    }
}

/// V3.8 Home Section 标题行（标题 + 可选尾部标签）。
struct V38HomeSectionHeader: View {
    let title: String
    var trailing: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            // V6.1 B1：分节绿竖条删除（同 SectionHeader 口径，绿不作标题装饰）。
            Text(title)
                .font(QuietAtlasTokens.sectionHead)
                .foregroundStyle(.primary)
            Spacer()
            if let trailing {
                Text(trailing)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
    }
}
