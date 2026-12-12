import AppIntents
import SwiftUI
import UIKit
import WidgetKit

// MARK: - Widget 2.0「快捷工作台」视图（systemSmall / systemMedium）
//
// Small：问小掌柜 + 语音记录（两个 AppIntent 深链按钮，Small 也能各自响应）
// Medium：今日计数 + 下一件事时间 + 最重要 2 条事项（待办可勾选）+ 快捷入口
//
// V6.1 B1（V61-005…009，D-2）：
// - Medium 默认隐藏营业额（隐私口径与锁屏统一），左列改今日待办计数 +
//   下一件事时间 + 配送/临期计数；snapshot 字段不变、不新增读取；
// - 绿预算：Small 按 DESIGN §1 仅品牌行 accent 圆点 + 「问小掌柜」
//   accent 图标两处小标记（去 sparkles 重复），无其他绿；
//   Medium 全中性（逾期 warningInk 语义色除外）；
// - 勾选命中区 20 → 32pt；逾期色走 V6Tokens.warningInk；分隔中性；
// - 背景中性 canvas（TodayStatsWidget containerBackground），文字
//   .primary/.secondary 语义色适配 Light/Dark/Tinted/Clear。

private let workbenchAccent = V6Tokens.accent

// MARK: - Small

struct SmallWorkbenchView: View {
    let snapshot: BusinessSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 5) {
                Circle()
                    .fill(workbenchAccent)
                    .frame(width: 5, height: 5)
                    .widgetAccentable()
                Text("你的小掌柜")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }

            Spacer(minLength: 8)

            WorkbenchActionButton(
                icon: "sparkles",
                title: "问小掌柜",
                url: XZGWidgetLink.ai,
                emphasized: true
            )

            Spacer(minLength: 8)

            WorkbenchActionButton(
                icon: "mic.fill",
                title: "语音记录",
                url: XZGWidgetLink.voice,
                emphasized: false
            )

            Spacer(minLength: 8)

            Text(verbatim: statusText)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var statusText: String {
        guard let s = snapshot else { return "轻点同步今日经营" }
        return WidgetDashboard.statusLine(
            overdueTodos: s.overdueTodoCount,
            todayTodos: s.todayTodoCount,
            deliveries: s.deliveringCustomerCount,
            urgentExpiry: s.urgentExpiryCount
        ) ?? "今天都安排好了"
    }
}

/// Small 两行大按钮（OpenURLIntent 在 iOS18 下由系统执行深链，Small 支持多按钮）
private struct WorkbenchActionButton: View {
    let icon: String
    let title: String
    let url: URL
    let emphasized: Bool

    var body: some View {
        Button(intent: OpenURLIntent(url)) {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.footnote.weight(.semibold))
                    .frame(width: 26, height: 26)
                    .background(
                        Color.secondary.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .foregroundStyle(emphasized ? workbenchAccent : .primary)
                    .widgetAccentable(emphasized)
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Medium

struct MediumWorkbenchView: View {
    let snapshot: BusinessSnapshot?

    private var items: [WidgetFocusItem] {
        snapshot?.focusItems ?? []
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            todayColumn
                .frame(maxWidth: .infinity, alignment: .leading)

            Rectangle()
                .fill(Color.secondary.opacity(0.25))
                .frame(width: 0.5)
                .frame(maxHeight: .infinity)

            VStack(alignment: .leading, spacing: 0) {
                if items.isEmpty {
                    Spacer(minLength: 0)
                    Text(snapshot == nil ? "打开 App 同步数据" : "现在没有要紧事")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                } else {
                    ForEach(items) { item in
                        FocusRow(item: item)
                        if item.id != items.last?.id {
                            Spacer(minLength: 7)
                        }
                    }
                    Spacer(minLength: 0)
                }

                Spacer(minLength: 6)

                HStack(spacing: 6) {
                    Spacer(minLength: 0)
                    WorkbenchPill(icon: "sparkles", title: "问小掌柜", url: XZGWidgetLink.ai)
                    WorkbenchPill(icon: "mic.fill", title: "语音记录", url: XZGWidgetLink.voice)
                }
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    /// D-2：今日计数 + 下一件事时间（不显示营业额，隐私口径与锁屏统一）。
    private var todayColumn: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("今日待办")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(verbatim: "\(snapshot?.todayTodoCount ?? 0)")
                    .font(.system(.largeTitle, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("件")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Text(verbatim: nextLine)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(verbatim: countsLine)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private var nextLine: String {
        guard let s = snapshot else { return "打开 App 同步数据" }
        if let time = s.nextTodoTime {
            return "下一件事 \(time.formatted(date: .omitted, time: .shortened))"
        }
        return s.todayTodoCount > 0 ? "下一件事待安排" : "今天都安排好了"
    }

    private var countsLine: String {
        guard let s = snapshot else { return " " }
        var parts: [String] = []
        if s.overdueTodoCount > 0 { parts.append("逾期 \(s.overdueTodoCount)") }
        parts.append("配送 \(s.deliveringCustomerCount)")
        parts.append("临期 \(s.urgentExpiryCount)")
        return parts.joined(separator: " · ")
    }
}

/// 一条焦点事项：待办圆圈是 AppIntent 按钮（命中区 ≥32pt）；配送/临期仅展示
private struct FocusRow: View {
    let item: WidgetFocusItem

    var body: some View {
        HStack(alignment: .center, spacing: 7) {
            leadingGlyph
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.title)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                if let detail = item.detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var leadingGlyph: some View {
        if item.completable {
            Button(intent: CompleteTodoIntent(todoID: item.id)) {
                Image(systemName: item.kind == .todoOverdue ? "exclamationmark.circle" : "circle")
                    .font(.title3.weight(.regular))
                    .foregroundStyle(item.kind == .todoOverdue ? V6Tokens.warningInk : .secondary)
                    .frame(width: 32, height: 32)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("完成待办：\(item.title)")
        } else {
            Image(systemName: item.kind.sfSymbol)
                .font(.footnote.weight(.regular))
                .foregroundStyle(.secondary)
                .frame(width: 32, height: 32)
        }
    }
}

/// Medium 右下快捷胶囊（中性）
private struct WorkbenchPill: View {
    let icon: String
    let title: String
    let url: URL

    var body: some View {
        Button(intent: OpenURLIntent(url)) {
            HStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.caption2.weight(.semibold))
                Text(title)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous).fill(Color.secondary.opacity(0.14))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}
