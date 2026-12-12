import SwiftUI

// MARK: - 首页统计 chips 与按压反馈（V6.1 B3 收敛）
//
// V61-060：V39HeroCard/V39GoalRing/V39TrendCard/V39SourceBar 死玻璃区块
// 已删除（删除前实查零生产引用；趋势由周胶囊柱承接、收入来源在经营页）。
// 本文件仅保留首页在用的 V39StatChip 与 V39PressFeedbackStyle。

// MARK: 统计 chips 行（待办 / 逾期 / 临期 / 配送）

struct V39StatChip: View {
    let icon: String
    let title: String
    let count: Int
    let tint: Color
    let identifier: String
    var hint: String? = nil
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(tint)
                    .frame(height: 18)
                Text("\(count)")
                    // V5 第 2 批分诊：统计计数是数据数字，走系统数字轨（原 Georgia 衬线）。
                    .font(V5Tokens.figureAmount(.title3, weight: .bold))
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
                Text(title)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 76)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(V39PressFeedbackStyle())
        // P1-4:数量为 0 时降低视觉强调(弱化而非隐藏,布局不跳动)。
        .opacity(count == 0 ? 0.55 : 1)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel("\(title)\(count)项")
        .accessibilityHint(hint ?? "")
    }
}

/// 按压反馈（scale 0.96,RM 不缩放）——与 V38 Todo 按钮同一纪律。
/// V5 第 2 批：动画参数收编 V5Motion 单源（press 弹簧 0.32/0.72，Phase 1 参数表定案；
/// 原 V38 .press 为 easeOut 0.18——参数差异为已批设计变更，弹簧手感待 Phase 4 真机定版）。
struct V39PressFeedbackStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(
                V5Motion.animation(for: .press, reduceMotion: reduceMotion),
                value: configuration.isPressed
            )
    }
}

