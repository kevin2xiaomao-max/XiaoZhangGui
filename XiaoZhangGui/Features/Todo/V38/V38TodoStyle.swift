import SwiftUI

/// V3.8 重建 R2 · Todo 视觉 Tokens（生产）。
///
/// 依据 `02_设计与交互升级说明.md` §正确的视觉 DNA，并与 R1 Home 对齐：
/// - Canvas Light 暖白 / Dark 墨绿黑（复用 `V371.Colors.canvas`）
/// - Accent 低饱和经营绿（与 `V400Tokens.greenInk` 同一色值，单一来源）
/// - Page 16pt，Section 24pt，Group radius 20pt，行高 ≥60pt，触点 ≥44pt
/// - 统计数字 SF Rounded 等宽；不引入第三方字体
enum V38TodoStyle {
    /// Quiet Atlas：待办强调统一为唯一品牌绿（进度 / 筛选 / 完成标记同一来源）。
    /// V5 Phase 3 第 3 批：单源收编为 `V5Tokens.accent`（转发 Quiet Atlas accent，
    /// 值不变）；名称保留 businessGreen 以兼容既有调用点，勿按名误读。
    /// V6 Phase 2 第 1 批：令牌源再收编至 `V6Tokens.accent`（与品牌绿定案逐值
    /// 一致，Light #146B52 / Dark #2FBF71），值不变。
    static var businessGreen: Color { V6Tokens.accent }
    /// Hero 深墨绿（与 Home 同一来源，Todo 仅用于进度强调，不铺满屏）。
    static var heroBackground: Color { V38HomeStyle.heroBackground }

    // V6.1 B2：统计三联大数字/进度条已删除（V61-013），statNumber/statLabel 退役。

    /// V38 分组圆角（02 文档：20pt）。
    static let groupRadius: CGFloat = 20
    /// 待办行最小高度（02 文档：行高 ≥60pt；V6.1 B2 由 68 收紧至 60 提密度，V61-018）。
    static let rowMinHeight: CGFloat = 60
    /// 复选框命中区（≥44pt）。
    static let toggleHitSize: CGFloat = 44
    /// 行内文字起始偏移（命中区 44 + 间距 12），分割线与之对齐。
    static let dividerLeading: CGFloat = 56
}

/// V3.8 Todo 无障碍标识（V371 既有标识保持不变，此处只补 R2 新增元素）。
enum V38TodoAccessibilityID {
    // V6.1 B2：顶部进度区已改为概览句，标识迁移为 v61.todo.overview（V61-013）。
    /// 失败行内「重试」按钮（与 alert 的 reliability.retry 区分，避免 firstMatch 混淆）。
    static let inlineRetry = "v38.todo.retry"
    /// 失败行内「放弃」按钮。
    static let inlineDismiss = "v38.todo.dismissFailure"
}

/// 失败抖动（规格 §2：6pt ×2）。
///
/// `animatableData` 在整数位时 sin 归零（静止位），trigger 每 +1 播放一次完整抖动；
/// Reduce Motion 时 travel=0（静态呈现，改由红色圆点 + 行内文案传达失败）。
struct V38ShakeEffect: GeometryEffect {
    var travel: CGFloat = 6
    var shakesPerUnit: CGFloat = 2
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(
            CGAffineTransform(
                translationX: travel * sin(animatableData * .pi * shakesPerUnit * 2),
                y: 0
            )
        )
    }
}
