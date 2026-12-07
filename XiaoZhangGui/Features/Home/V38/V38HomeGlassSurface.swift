import SwiftUI

/// V3.8 重建 · Home 生产级玻璃表面。
///
/// 三档渲染（与 PoC `V38MotionLabSurface` 同语义，生产路径无 QA 覆盖）：
/// - Reduce Transparency 开启 → 不透明背景，保证内容可读
/// - iOS 26+ → `glassEffect(.regular)`
/// - iOS 18–25 → `.ultraThinMaterial` 回退
///
/// 仅用于 AI 入口、快捷操作等瞬态控件，不用于业务内容区与 Revenue Hero。
///
/// Phase 3 第 0 批（2026-12-07）：实现已上提为全 App 统一的 `V5GlassSurface`
/// （`DesignSystem/V5GlassSurface.swift`），本组件转调其 `transient` 档——
/// 三档分支与全部参数（RT 实色 + 0.16 描边 / 材质 + 0.12 描边）逐值等同，
/// 本组件的公开接口与全部既有调用点行为不变；新接入点应直接使用 `V5GlassSurface`。
struct V38HomeGlassSurface<Content: View>: View {
    let radius: CGFloat
    let content: Content

    init(radius: CGFloat = 26, @ViewBuilder content: () -> Content) {
        self.radius = radius
        self.content = content()
    }

    var body: some View {
        V5GlassSurface(radius: radius, tier: .transient) {
            content
        }
    }
}
