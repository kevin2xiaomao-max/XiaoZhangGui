import SwiftUI

/// V3.8 重建 · 分类 Chip 选择器（经营页：图表周期 / 收入分类共用）。
///
/// 动效（Worker C 规格 §4）：选中态背景以 `matchedGeometryEffect` 在 chip 间
/// 滑动；V5 Phase 3 第 4 批收编至 `V5Motion.present`（expand 语义的 V5 对应档）；
/// Reduce Motion 时返回 nil，直接终态。
///
/// 无障碍注意（Worker B 实证）：identifier 只挂在每个 chip 按钮本身，
/// 绝不挂在容器上，避免 iOS 27 无障碍树遮蔽子按钮。
struct V38ChipSelector<Option: Hashable & Identifiable>: View where Option.ID == String {
    let options: [Option]
    @Binding var selection: Option
    let title: (Option) -> String
    let identifier: (Option) -> String

    @Namespace private var chipNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // V3.8.1 纠偏 P0-4：窄屏 / 大字号下 chip 文案单行完整显示——
        // 文本禁止换行与截断（lineLimit(1) + 水平 fixedSize），
        // 整行放不下时横向滚动，而不是挤压变形或折行错乱。
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(options, id: \.id) { option in
                    let isSelected = option == selection
                    Button {
                        withAnimation(reduceMotion ? nil : V5Motion.animation(for: .present, reduceMotion: false)) {
                            selection = option
                        }
                    } label: {
                        Text(title(option))
                            .font(V38PerformanceStyle.chipLabel)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .foregroundStyle(V6Tokens.ink)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background {
                                if isSelected {
                                    Capsule()
                                        // V6.1 B3（V61-041/067）：选中 accent 浅洗+accent 描边为唯一绿，命中区 44pt。
                                        .fill(V6Tokens.accentWash)
                                        .overlay(Capsule().strokeBorder(V6Tokens.accent, lineWidth: 1))
                                        .matchedGeometryEffect(id: "v38.chip.selection", in: chipNamespace)
                                } else {
                                    Capsule()
                                        .fill(V6Tokens.well)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier(identifier(option))
                    .accessibilityLabel(title(option))
                    .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : [.isButton])
                }
            }
        }
    }
}
