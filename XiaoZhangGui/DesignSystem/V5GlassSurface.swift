import SwiftUI

/// V5 全 App 统一玻璃表面（Phase 3 第 0 批地基，2026-12-07 用户批准）。
///
/// 由 `V38HomeGlassSurface` 的三档策略上提而来（Phase 1 方案 §2.3）：
/// 页面侧只传「档位 + 圆角（+ 可选语义 tint / 实色填充）」，不传实现细节。
///
/// 档位语义与渲染（Reduce Transparency 在全档位、全版本最高优先）：
/// - `transient`（瞬态控件：AI 胶囊、浮动按钮、工具条）：与原 `V38HomeGlassSurface`
///   **逐值等同**——RT → `secondarySystemBackground` 实色 + `secondary` 0.16 描边；
///   iOS 26+ → `glassEffect(.regular)`；iOS 18–25 → `ultraThinMaterial` + 0.12 描边。
///   原组件现转调本档，全部既有调用点行为不变。
/// - `prominent`（Dialog、确认卡等需要聚焦的浮动面）：RT → 同上实色 + 0.16 描边；
///   iOS 26+ → `glassEffect(.regular)`，可选语义 tint（仅确认/危险两类，调用点自律）；
///   iOS 18–25 → `thinMaterial` + 0.12 描边（描边值复用本组件家族既有发丝值）。
///   本批无生产调用点，随后续批次按 L2 批准范围接入。
/// - `none`（业务内容卡默认）：不用玻璃——实色填充（默认 `V400Tokens.surface`，
///   即 V371 Primitives 的 group 表面）+ 0.12 发丝描边；RT 对本档无影响（本就是实色）。
///
/// 可读性硬规则（沿 §2.3）：玻璃只承载短内容（按钮、标签、数值徽标、弹窗）；
/// 正文与长列表行永不直接坐在玻璃上。形状为生产唯一在用的圆角矩形（continuous），
/// 圆角经 `radius` 配置；玻璃层不得覆盖列表行滑动操作区（接入批次各自复验）。
struct V5GlassSurface<Content: View>: View {

    enum Tier {
        case transient
        case prominent
        case none
    }

    let radius: CGFloat
    let tier: Tier
    /// 仅 `prominent` × iOS 26 生效的语义 tint（确认/危险）；其余档位忽略。
    let tint: Color?
    /// 仅 `none` 档生效的实色填充。
    let fill: Color
    let content: Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(radius: CGFloat = 26,
         tier: Tier = .transient,
         tint: Color? = nil,
         fill: Color = V400Tokens.surface,
         @ViewBuilder content: () -> Content) {
        self.radius = radius
        self.tier = tier
        self.tint = tint
        self.fill = fill
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        switch tier {
        case .none:
            content
                .background(fill, in: shape)
                .overlay(shape.strokeBorder(Color.secondary.opacity(0.12), lineWidth: 1))
        case .transient, .prominent:
            if reduceTransparency {
                content
                    .background(Color(uiColor: .secondarySystemBackground), in: shape)
                    .overlay(shape.strokeBorder(Color.secondary.opacity(0.16), lineWidth: 1))
            } else if #available(iOS 26.0, *) {
                if tier == .prominent, let tint {
                    content.glassEffect(.regular.tint(tint), in: shape)
                } else {
                    content.glassEffect(.regular, in: shape)
                }
            } else if tier == .prominent {
                content
                    .background(.thinMaterial, in: shape)
                    .overlay(shape.strokeBorder(Color.secondary.opacity(0.12), lineWidth: 1))
            } else {
                content
                    .background(.ultraThinMaterial, in: shape)
                    .overlay(shape.strokeBorder(Color.secondary.opacity(0.12), lineWidth: 1))
            }
        }
    }
}
