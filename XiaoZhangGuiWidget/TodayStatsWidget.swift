import WidgetKit
import SwiftUI

// MARK: - 今日经营小组件
// 主屏：systemSmall / systemMedium
// 锁屏：accessoryInline / accessoryRectangular / accessoryCircular
// 数据源：App Group UserDefaults 中的 BusinessSnapshot（主 App 与 App Intents 写入后 reload）

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: BusinessSnapshot?
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry {
        SnapshotEntry(date: .now, snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(SnapshotEntry(date: .now, snapshot: BusinessSnapshot.load() ?? .sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        // V3.9.1 P1-13 跨午夜修正:旧实现在生成 timeline 时就把当前快照塞进
        // 「午夜条目」,午夜到来时 Widget 仍显示生成时的旧数字,且 policy .atEnd
        // 不再请求新 timeline。改为只给当前条目 + policy .after(次日 0 点),
        // 系统在午夜后重新请求 timeline,此时 load() 读到的才是新一天快照。
        // (WidgetKit 仍可能延迟刷新,故午夜后以主 App 数据变化 reload 为主、timeline 为兜底。)
        let now = SnapshotEntry(date: .now, snapshot: BusinessSnapshot.load())
        if let midnight = Calendar.current.nextDate(
            after: .now,
            matching: DateComponents(hour: 0, minute: 0),
            matchingPolicy: .nextTime
        ) {
            completion(Timeline(entries: [now], policy: .after(midnight)))
        } else {
            completion(Timeline(entries: [now], policy: .atEnd))
        }
    }
}

extension BusinessSnapshot {
    /// 首次添加小组件 / 预览用示例数据（真实数据由主 App 快照覆盖）
    static let sample = BusinessSnapshot(
        todayRevenue: 2680,
        todayGoalPercent: 63,
        todayTodoCount: 2,
        overdueTodoCount: 1,
        nextTodoTitle: "下午去市场进货",
        nextTodoTime: Date.today(hour: 15),
        deliveringCustomerCount: 2,
        urgentExpiryCount: 4,
        nextExpiryName: "鲜牛奶",
        nextExpiryDays: 2,
        focusItems: [
            WidgetFocusItem(
                id: "sample-overdue-1",
                kind: .todoOverdue,
                title: "给王姐回电话确认订单",
                detail: "逾期",
                completable: true
            ),
            WidgetFocusItem(
                id: "sample-delivery-1",
                kind: .delivery,
                title: "3 栋 502 鲜牛奶两箱",
                detail: "今晚配送",
                completable: false
            ),
        ]
    )
}

private extension Date {
    static func today(hour: Int) -> Date {
        Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: Date()) ?? Date()
    }
}

// MARK: - 品牌色（Widget target 定义；V5 Phase 4 起 accent 经 V5 单源转发）

private enum WidgetBrand {
    // V3.9.1 P1-13:旧海洋绿与 V3.9 视觉语言脱节,锁屏点改用固定色;
    // 不强迫用户自选主题色失效(Widget 底仍为系统材质,主题色只用于点缀)。
    // V5 Phase 4：accent 值 #1FA971 与 V400Tokens.brandGreen（图形专用绿）
    // 逐值一致，改走 V5Tokens 单源转发（值零变化）；warning/danger 为
    // iOS 系统语义橙/红等值色，无品牌单源对应，保留字面量（Phase 4 盘点登记）。
    // V6.1：色值走 V6Tokens 单源（中性主体 + accent 一处）。
    static let accent = V6Tokens.accent
    static let warning = V6Tokens.warningInk
    static let danger = V6Tokens.dangerText
}

// MARK: - Widget 定义

struct TodayStatsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayStatsWidget", provider: SnapshotProvider()) { entry in
            TodayStatsEntryView(entry: entry)
                // V3.3 Widget 2.0：系统材质底（浅=米白中性、深=暗材质；
                // Tinted 自动单色化、Clear/StandBy 下保证对比度）；锁屏 accessory 由系统忽略背景。
                .containerBackground(for: .widget) {
                    // V6.1：中性画布（暖白/深黑），锁屏 accessory 由系统忽略。
                    V6Tokens.canvas
                }
        }
        .configurationDisplayName("小掌柜工作台")
        .description("一键问小掌柜、语音记录；今日计数与现在最该做的两件事")
        .supportedFamilies([
            .systemSmall, .systemMedium,
            .accessoryInline, .accessoryCircular, .accessoryRectangular,
        ])
    }
}

// MARK: - 各尺寸视图

struct TodayStatsEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SnapshotEntry

    var body: some View {
        switch family {
        case .systemSmall:
            // V3.3 Widget 2.0：Small = 问小掌柜 + 语音记录（不再是营业额仪表盘）
            SmallWorkbenchView(snapshot: entry.snapshot)
        case .systemMedium:
            // Medium = 今日计数 + 下一件事 + 快捷工作台（D-2 不显营业额）
            MediumWorkbenchView(snapshot: entry.snapshot)
        case .accessoryInline:
            InlineView(snapshot: entry.snapshot)
        case .accessoryCircular:
            CircularView(snapshot: entry.snapshot)
        default:
            RectangularView(snapshot: entry.snapshot)
        }
    }
}

/// accessoryInline：单行文字
private struct InlineView: View {
    let snapshot: BusinessSnapshot?

    var body: some View {
        if let s = snapshot {
            // 隐私红线：锁屏不显示营业额，只显示计数。
            Text(verbatim: "待办 \(s.todayTodoCount) · 配送 \(s.deliveringCustomerCount) · 临期 \(s.urgentExpiryCount)")
        } else {
            Text("你的小掌柜")
        }
    }
}

/// accessoryCircular：待办计数（隐私红线：锁屏不显示营业额）
private struct CircularView: View {
    let snapshot: BusinessSnapshot?

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Text("待办")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(verbatim: "\(snapshot?.todayTodoCount ?? 0)")
                    .font(.system(.callout, design: .rounded).weight(.bold))
                    .minimumScaleFactor(0.6)
                    .widgetAccentable()
            }
        }
    }
}

/// accessoryRectangular：锁屏信息块
private struct RectangularView: View {
    let snapshot: BusinessSnapshot?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                // 唯一绿：accent 圆点一处（着色模式经 widgetAccentable 保留层次）。
                Circle().fill(WidgetBrand.accent).frame(width: 5, height: 5)
                    .widgetAccentable()
                Text("你的小掌柜")
                    .font(.caption.weight(.semibold))
            }
            // 隐私红线：锁屏不显示营业额与待办标题（可能含客户地址）。
            Text(verbatim: "待办 \(snapshot?.todayTodoCount ?? 0) · 配送 \(snapshot?.deliveringCustomerCount ?? 0) · 临期 \(snapshot?.urgentExpiryCount ?? 0)")
                .font(.caption.weight(.semibold))
                .lineLimit(1)
            Text(verbatim: nextLine)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }

    private var nextLine: String {
        guard let s = snapshot else { return "打开 App 同步数据" }
        if let time = s.nextTodoTime {
            return "下一件事 \(time.formatted(date: .omitted, time: .shortened))"
        }
        if let days = s.nextExpiryDays {
            return "最近临期还剩 \(days) 天"
        }
        return "临期 \(s.urgentExpiryCount) 件"
    }
}

// MARK: - 数字格式化

private func formatAmount(_ value: Double) -> String {
    if value.truncatingRemainder(dividingBy: 1) == 0 {
        return grouped(value)
    }
    return String(format: "%.2f", value)
}

private func shortAmount(_ value: Double) -> String {
    if value >= 10000 {
        return String(format: "%.1f万", value / 10000)
    }
    return grouped(value)
}

private func grouped(_ value: Double) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.maximumFractionDigits = 0
    formatter.groupingSeparator = ","
    return formatter.string(from: NSNumber(value: value)) ?? String(Int(value))
}
