import SwiftUI

// MARK: - V6 首页重建批 A · 周胶囊柱 + 日期条带
//
// 依据：2026-12-10 22:49 用户批准的首页原型（V6-HOME-PROTOTYPE.html）与
// V6-HOME-REBUILD-PLAN.md 批 A；Daybit 只借周视图形态与选中反白，
// 色值全部取 V6Tokens，不照搬其品牌/马卡龙配色。
// 数据注入式、无业务逻辑：营业额聚合仍由 HomeAggregates 单源产出，
// 本组件只负责呈现与点选回调；与日程页共用同一形态语言。

/// 胶囊柱高度归一化纯函数（可单测）。
enum WeekBarLayout {
    /// 将一组金额归一化为柱高：最大值占满 maxHeight，零值保留 minHeight
    /// 以保持可点选与视觉节奏；全零时全部 minHeight，不除零。
    static func normalizedHeights(values: [Double],
                                  maxHeight: CGFloat = 64,
                                  minHeight: CGFloat = 8) -> [CGFloat] {
        let peak = values.max() ?? 0
        guard peak > 0 else { return values.map { _ in minHeight } }
        return values.map { value in
            let ratio = CGFloat(max(value, 0) / peak)
            return minHeight + (maxHeight - minHeight) * ratio
        }
    }
}

/// 近 7 日营业额胶囊柱：选中日品牌绿、其余凹陷面；点选切换 Hero 日期。
struct WeekCapsuleBars: View {
    let points: [TrendPoint]
    let selectedDate: Date
    var onSelect: (Date) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let heights = WeekBarLayout.normalizedHeights(values: points.map(\.value))
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(Array(points.enumerated()), id: \.element.id) { index, point in
                let isSelected = Calendar.current.isDate(point.date, inSameDayAs: selectedDate)
                Button {
                    onSelect(point.date)
                } label: {
                    VStack(spacing: 6) {
                        Text(Self.compactAmount(point.value))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(isSelected ? V6Tokens.ink : V6Tokens.ink2)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Capsule(style: .continuous)
                            .fill(isSelected ? V6Tokens.accent : V6Tokens.well)
                            .overlay(
                                Capsule(style: .continuous)
                                    .strokeBorder(V6Tokens.hairline, lineWidth: isSelected ? 0 : 1)
                            )
                            .frame(height: heights[index])
                            .frame(maxWidth: .infinity)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(Self.dayLabel(point.date))，营业额 \(Self.fullAmount(point.value)) 元")
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                .accessibilityIdentifier("v6.home.weekbar.\(index)")
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: selectedDate)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("近 7 日营业额")
    }

    static func compactAmount(_ value: Double) -> String {
        if value >= 10_000 {
            return String(format: "%.1f万", value / 10_000)
        }
        return "\(Int(value.rounded()))"
    }

    static func fullAmount(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        return formatter.string(from: NSNumber(value: value.rounded())) ?? "\(Int(value.rounded()))"
    }

    static func dayLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: date)
    }
}

/// 日期条带：星期片 + 日期片，选中反白（Dark）/ 品牌绿底白字（Light）。
struct DateStrip: View {
    let dates: [Date]
    let selectedDate: Date
    var onSelect: (Date) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(dates.enumerated()), id: \.offset) { index, date in
                let isSelected = Calendar.current.isDate(date, inSameDayAs: selectedDate)
                let isToday = Calendar.current.isDateInToday(date)
                Button {
                    onSelect(date)
                } label: {
                    VStack(spacing: 2) {
                        Text(Self.weekdayLabel(date))
                            .font(.caption2.weight(.medium))
                        Text("\(Calendar.current.component(.day, from: date))")
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                    }
                    .foregroundStyle(foreground(isSelected: isSelected))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: V6Tokens.Radius.tile, style: .continuous)
                            .fill(background(isSelected: isSelected))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: V6Tokens.Radius.tile, style: .continuous)
                            .strokeBorder(
                                isToday && !isSelected ? V6Tokens.accent : V6Tokens.hairline,
                                lineWidth: isToday && !isSelected ? 1.5 : 1
                            )
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(WeekCapsuleBars.dayLabel(date))\(isToday ? "，今天" : "")")
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                .accessibilityIdentifier("v6.home.datestrip.\(index)")
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: selectedDate)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("日期选择")
    }

    private func background(isSelected: Bool) -> Color {
        guard isSelected else { return V6Tokens.surface }
        // 选中反白：Dark 白底、Light 品牌绿底（原型裁决）。
        return colorScheme == .dark ? V6Tokens.ink : V6Tokens.accent
    }

    private func foreground(isSelected: Bool) -> Color {
        guard isSelected else { return V6Tokens.ink2 }
        return colorScheme == .dark ? V6Tokens.canvas : .white
    }

    static func weekdayLabel(_ date: Date) -> String {
        let symbols = ["日", "一", "二", "三", "四", "五", "六"]
        let weekday = Calendar.current.component(.weekday, from: date)
        return symbols[max(0, min(6, weekday - 1))]
    }
}
