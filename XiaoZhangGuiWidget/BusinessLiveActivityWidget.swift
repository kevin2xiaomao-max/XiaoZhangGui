import WidgetKit
import SwiftUI
import ActivityKit

// MARK: - Live Activity：今日经营实况
// 锁屏卡片 + 灵动岛（compact / minimal / expanded）
//
// V6.1 B1（V61-001…004，D-1/D-3）：
// - 整卡中性深卡 #0B0B0D（删深墨绿铺底与品牌砖渐变），层次靠白阶面
//   （白 4% 焦点/指标面 + 白 9% hairline）与白/白 55% 两阶文字；
// - 绿预算：锁屏卡唯一绿 = 空态对勾实心 accent（D-3），其余图标/标签/
//   胶囊全中性；灵动岛 compact/minimal accent 图标一处，expanded 全中性
//   （临期 warningInk 为语义色），keyline 中性白；
// - 字体改语义档（caption2…title3）随 Dynamic Type，数字等宽；
// - 隐私红线不变：不显示营业额/利润/待办标题/客户地址，只显计数与时间。

struct BusinessLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BusinessActivityAttributes.self) { context in
            // 锁屏卡片
            LockScreenLiveActivityView(state: context.state)
                .activityBackgroundTint(BusinessLiveStyle.deepBackground)
                .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    IslandMetric(
                        icon: "checkmark.circle.fill",
                        label: "待办",
                        value: "\(BusinessLiveStyle.todoCount(context.state)) 件",
                        alignment: .leading
                    )
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Image(systemName: "storefront.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(width: 26, height: 26)
                            .background(.white.opacity(0.08),
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        Text("今日经营")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.white.opacity(0.55))
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    VStack(alignment: .trailing, spacing: 3) {
                        IslandMetric(
                            icon: "person.2.fill",
                            label: "配送中",
                            value: "\(context.state.deliveringCustomerCount) 单",
                            alignment: .trailing
                        )
                        if context.state.urgentExpiryCount > 0 {
                            Label {
                                Text("临期 \(context.state.urgentExpiryCount)")
                                    .font(.caption.weight(.semibold))
                            } icon: {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.caption2)
                            }
                            .foregroundStyle(BusinessLiveStyle.amber)
                        }
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 5) {
                        if context.state.nextTodoTitle != nil {
                            HStack(spacing: 6) {
                                Image(systemName: "clock.badge.checkmark")
                                    .font(.footnote.weight(.semibold))
                                    .foregroundStyle(.white.opacity(0.75))
                                // 隐私红线：锁屏/灵动岛不显示待办标题（可能含客户地址）。
                                Text(verbatim: "下一件待办\(BusinessLiveStyle.timeSuffix(context.state.nextTodoTime))")
                                    .font(.subheadline.weight(.semibold))
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        } else {
                            Text("今天暂无待办")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                }
            } compactLeading: {
                // compact 唯一绿：accent 图标一处。
                Image(systemName: "storefront.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BusinessLiveStyle.accent)
            } compactTrailing: {
                CompactTrailing(state: context.state)
            } minimal: {
                Image(systemName: "storefront.fill")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(BusinessLiveStyle.accent)
            }
            // D-3：keyline 中性，不用绿描边。
            .keylineTint(.white.opacity(0.35))
        }
    }
}

// MARK: - 紧凑态尾部（按 临期 > 配送 > 待办 优先级显示单一指标）

private struct CompactTrailing: View {
    let state: BusinessActivityAttributes.ContentState

    var body: some View {
        if state.urgentExpiryCount > 0 {
            HStack(spacing: 2) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.caption2.weight(.semibold))
                Text(verbatim: "\(state.urgentExpiryCount)")
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(BusinessLiveStyle.amber)
        } else if state.deliveringCustomerCount > 0 {
            HStack(spacing: 2) {
                Image(systemName: "person.2.fill")
                    .font(.caption2.weight(.semibold))
                Text(verbatim: "\(state.deliveringCustomerCount)")
            }
            .font(.footnote.weight(.semibold))
            .foregroundStyle(.white.opacity(0.75))
        } else {
            Text(verbatim: "\(BusinessLiveStyle.todoCount(state))")
                .font(.footnote.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.6))
        }
    }
}

// MARK: - 灵动岛展开指标块（图标中性白 75%，数字白）

private struct IslandMetric: View {
    let icon: String
    let label: String
    let value: String
    let alignment: HorizontalAlignment

    var body: some View {
        VStack(alignment: alignment, spacing: 3) {
            Label {
                Text(label)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.55))
            } icon: {
                Image(systemName: icon)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.75))
            }
            Text(verbatim: value)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }
}

// MARK: - 锁屏卡片（中性深卡）

private struct LockScreenLiveActivityView: View {
    let state: BusinessActivityAttributes.ContentState

    private var todoCount: Int { BusinessLiveStyle.todoCount(state) }

    var body: some View {
        ZStack {
            BusinessLiveStyle.deepBackground
                .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 10) {
                headerRow
                nextFocusCard
                metricStrip
            }
            .padding(14)
        }
    }

    // MARK: 头部：中性砖 + 标题 + 更新时间（无绿，唯一绿留给空态对勾）

    private var headerRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "storefront.fill")
                .font(.callout.weight(.semibold))
                .foregroundStyle(.white.opacity(0.75))
                .frame(width: 34, height: 34)
                .background(.white.opacity(0.08),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("今日经营")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Text(state.updatedAt, style: .time)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 焦点卡：下一件 / 空状态（空态对勾为全卡唯一绿，D-3）

    @ViewBuilder
    private var nextFocusCard: some View {
        HStack(spacing: 10) {
            Group {
                if state.nextTodoTitle != nil {
                    Image(systemName: "clock.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.75))
                } else {
                    Image(systemName: "checkmark")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: 32, height: 32)
            .background(
                state.nextTodoTitle != nil
                    ? AnyShapeStyle(.white.opacity(0.08))
                    : AnyShapeStyle(BusinessLiveStyle.accent),
                in: Circle()
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(state.nextTodoTitle != nil ? "下一件" : "今日事项已清空")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.55))
                // 隐私红线：锁屏不显示待办标题与营业额相关文案。
                Text(state.nextTodoTitle != nil ? "打开 App 查看详情" : "辛苦啦，今天都安排好了")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 8)

            if let time = state.nextTodoTime {
                Text(time, style: .time)
                    .font(.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.75))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.white.opacity(0.10), in: Capsule())
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.09), lineWidth: 1)
        )
    }

    // MARK: 底部指标条：待办 / 配送 / 临期

    private var metricStrip: some View {
        HStack(spacing: 0) {
            MetricCell(
                icon: "checkmark.circle.fill",
                value: todoCount,
                label: "待办",
                tint: .white
            )
            stripDivider
            MetricCell(
                icon: "person.2.fill",
                value: state.deliveringCustomerCount,
                label: "配送",
                tint: .white
            )
            stripDivider
            MetricCell(
                icon: "exclamationmark.triangle.fill",
                value: state.urgentExpiryCount,
                label: "临期",
                tint: state.urgentExpiryCount > 0 ? BusinessLiveStyle.amber : .white.opacity(0.4)
            )
        }
        .padding(.vertical, 9)
        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(.white.opacity(0.09), lineWidth: 1)
        )
    }

    private var stripDivider: some View {
        Rectangle()
            .fill(.white.opacity(0.09))
            .frame(width: 0.5, height: 22)
    }
}

private struct MetricCell: View {
    let icon: String
    let value: Int
    let label: String
    let tint: Color

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(tint)
            Text(verbatim: "\(value)")
                .font(.system(.callout, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(.white)
            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.white.opacity(0.55))
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label) \(value)")
    }
}

// MARK: - 样式与辅助

enum BusinessLiveStyle {
    /// 恒深色面 accent（Dark accent #2FBF71 单源，V6Tokens.accentOnDark）。
    /// 锁屏卡内仅空态对勾一处；灵动岛 compact/minimal 图标一处。
    static let accent = V6Tokens.accentOnDark
    /// 临期语义色（warningInk，深色值 #FFB340）。
    static let amber = V6Tokens.warningInk
    /// 中性深卡底 #0B0B0D（与 Dark canvas 同值，恒定不随系统深浅漂移；
    /// 锁屏卡在浅壁纸上亦为深卡保可读性）。
    static let deepBackground = Color(red: 0x0B / 255, green: 0x0B / 255, blue: 0x0D / 255)

    /// todoCount 为可选字段，缺省时按有无下一件待办兜底为 1/0
    static func todoCount(_ state: BusinessActivityAttributes.ContentState) -> Int {
        state.todoCount ?? (state.nextTodoTitle != nil ? 1 : 0)
    }

    static func timeSuffix(_ date: Date?) -> String {
        guard let date else { return "" }
        return " · " + date.formatted(date: .omitted, time: .shortened)
    }
}
