import SwiftUI

/// V3.8 重建 R3 · 日历视觉 Tokens（生产）。
///
/// 依据 `02_设计与交互升级说明.md` §正确的视觉 DNA，并与 R1 Home 保持统一：
/// - Accent 低饱和经营绿直接复用 `V38HomeStyle.businessGreen`（不另建同名 token）
/// - Canvas / 分组面继续使用 V371 语义色
/// - 日期格：大日期数字、选中环克制清晰、今日实心圆
enum V38ScheduleStyle {
    /// 经营绿（与 Home 同一 Accent；V5 Phase 3 第 3 批合一后经
    /// `V38HomeStyle.businessGreen` 转发品牌绿单源 `V5Tokens.accent`）。
    /// V6 Phase 2 第 1 批：令牌源收编至 `V6Tokens.accent`（逐值一致），
    /// 转发链缩短一层，值不变。
    /// 注意：本属性在 ScheduleView 内已被 V392 契约明令禁用（金语言辖区），
    /// 保留定义仅为兼容既有引用面，页面不得新增消费。
    static var accent: Color { V6Tokens.accent }

    /// 日期格统一行高（原月/周密度共用；V6 批 3 月视图删除后保留定义兼容引用面）。
    static let cellHeight: CGFloat = 48
    /// 日期数字字号（Editorial 大日期数字，替代 V3.7.1 的 rowSubtitle 小字）。
    static let dayNumberFont: Font = .system(size: 17, weight: .medium, design: .default)
    /// 选中/今日的日期数字字号（同号加粗，避免字宽变化引起格内抖动）。
    static let dayNumberFontEmphasized: Font = .system(size: 17, weight: .semibold, design: .default)

    /// 选中环动画：expand 意图无过冲变体（Spec §3：damping 1.0）。
    /// Reduce Motion 时为 nil（直接呈现终态）。
    /// V5 Phase 4 收编：实现转发 `V5Motion.selection` 档（0.35 / 1.0，
    /// RM=nil 与原实现逐值一致），本函数仅保留为兼容既有引用的转发层。
    static func selectionAnimation(reduceMotion: Bool) -> Animation? {
        V5Motion.animation(for: .selection, reduceMotion: reduceMotion)
    }
}
