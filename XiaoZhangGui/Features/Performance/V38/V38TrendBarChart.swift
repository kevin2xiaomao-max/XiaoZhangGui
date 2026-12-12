import Charts
import SwiftUI

/// X 轴标签策略（V3.8.1 纠偏 P0-3，纯逻辑、可单测）。
///
/// 真机问题：月视图 30 个数据点的日期标签全部渲染，在窄屏上严重重叠。
/// 口径：**只抽稀轴标签，绝不动数据点** —— 柱子一天不少，统计口径不变。
/// 点数 ≤ 上限时全部显示（周/日视图 7 个日期完整保留，上限因此取 7）；
/// 超过上限时等距抽稀且必含首尾（月视图 30 点 → 7 个关键日期）。
enum V38AxisLabelPolicy {
    /// 任意周期下 X 轴最多显示的标签数（月视图上限；不得小于周视图点数 7）。
    static let maxAxisLabels = 7

    /// 返回应显示轴标签的数据点下标（升序、去重、必含首尾）。
    static func labeledIndices(pointCount: Int, maxLabels: Int = maxAxisLabels) -> [Int] {
        guard pointCount > 0, maxLabels > 0 else { return [] }
        guard pointCount > maxLabels else { return Array(0..<pointCount) }
        guard maxLabels > 1 else { return [0] }
        let step = Double(pointCount - 1) / Double(maxLabels - 1)
        var indices: [Int] = []
        for i in 0..<maxLabels {
            let index = Int((Double(i) * step).rounded())
            if indices.last != index { indices.append(index) }
        }
        return indices
    }
}

/// V3.8 P1-B2：图表点按选中决策（纯逻辑，可单测）。
///
/// 修复前一次点按后选中态永远无法退回；修复后：
/// - 点按落在绘图区外（留白 / 轴区）→ 取消选中；
/// - 再次点中已选柱 → 取消选中；
/// - 点中其他柱 → 切换选中。
enum V38ChartSelectionTapPolicy {
    /// 点按是否落在绘图区内（区域外点按 = 取消选中）。
    static func isInsidePlot(x: CGFloat, y: CGFloat, plotRect: CGRect) -> Bool {
        x >= plotRect.minX && x <= plotRect.maxX && y >= plotRect.minY && y <= plotRect.maxY
    }

    /// 命中柱后的新选中标签：再次点中已选柱 → nil（取消）；否则切换为该柱。
    static func selectedLabel(afterTapOn tapped: String?, current: String?) -> String? {
        guard let tapped else { return current }
        return tapped == current ? nil : tapped
    }
}

/// V3.8 重建 · 经营页收入趋势柱状图（真实数据，Swift Charts）。
///
/// 动效（Worker C 规格 §4）：数据更新时柱高从旧值插值到新值
/// （contentChange 时序）；Reduce Motion 时直接终态。
/// 坐标轴稳定：Y 轴隐藏，量程取"nice ceiling"（1/2/5×10ⁿ），
/// 小幅数据变化不改变量程，柱高变化不引起坐标轴跳动。
/// 数值全部来自既有模型 `PerformanceTrend` 的 TrendPoint，不做二次计算。
///
/// V3.8.1 纠偏：
/// - P0-3：X 轴标签按 `V38AxisLabelPolicy` 抽稀（只动标签呈现，数据点全保留）。
/// - P1-7：点按选中某日 —— 其余柱淡化、显示参考线，图表上方读数行给出
///   该日日期与真实金额（同一模型数据）。实现用 `chartOverlay` +
///   `SpatialTapGesture` + `ChartProxy.value(atX:)`（均为 Swift Charts /
///   SwiftUI 原生机制）：`chartXSelection` 的内置手势在本项目 CI 的
///   XCUITest 合成事件下五轮实证均不触发（手势日志确认坐标正确、事件
///   已合成，选中值始终不写入），且其与页面 ScrollView 的手势仲裁在
///   合成事件下不可验证；点按方案不与纵向滚动抢手势，真机与测试均可达。
struct V38TrendBarChart: View {
    let points: [TrendPoint]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedLabel: String?

    private var hasValues: Bool {
        points.contains { $0.value > 0 }
    }

    /// Y 轴量程上限：向上取到 1/2/5 × 10ⁿ，保证量程对小幅变化稳定。
    var domainMax: Double {
        let maxValue = points.map(\.value).max() ?? 0
        guard maxValue > 0 else { return 100 }
        let magnitude = pow(10, floor(log10(maxValue)))
        let scaled = maxValue / magnitude
        let nice: Double = scaled <= 1 ? 1 : (scaled <= 2 ? 2 : (scaled <= 5 ? 5 : 10))
        return nice * magnitude
    }

    /// 实际渲染的 X 轴标签（P0-3 抽稀后）；数据点本身不受影响。
    var axisLabelValues: [String] {
        V38AxisLabelPolicy.labeledIndices(pointCount: points.count).map { points[$0].label }
    }

    /// 按标签查找真实数据点（选中读数与单测共用同一查找口径）。
    func point(forLabel label: String?) -> TrendPoint? {
        guard let label else { return nil }
        return points.first { $0.label == label }
    }

    private var selectedPoint: TrendPoint? {
        point(forLabel: selectedLabel)
    }

    var body: some View {
        if hasValues {
            VStack(alignment: .leading, spacing: 6) {
                selectionReadout
                chart
            }
            // 读数行与 Chart 均为独立 AX 元素：容器只做分组（含外层
            // `v38.performance.chart` 标识），不遮蔽子元素 identifier
            // （R3 实证：容器 identifier 默认语义会吞子元素）。
            .accessibilityElement(children: .contain)
        } else {
            Text("本期暂无收入数据")
                .font(V371.Typography.rowSubtitle)
                .foregroundStyle(V6Tokens.tertiaryInk)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 120, alignment: .center)
                .accessibilityLabel("本期暂无收入数据")
        }
    }

    /// 选中读数行：固定高度，选中前后不引起布局跳动。
    /// 未选中时给出操作提示；选中时显示该日日期 + 真实金额（模型原值）。
    private var selectionReadout: some View {
        let text = selectedPoint.map { "\($0.label) · \(Fmt.money($0.value))" }
            ?? "点按柱形，查看单日金额"
        return Text(text)
            .font(V38PerformanceStyle.readoutLabel)
            .foregroundStyle(selectedPoint == nil ? V6Tokens.tertiaryInk : V6Tokens.ink)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: 18)
            .accessibilityIdentifier("v38.performance.chartSelection")
            .accessibilityLabel(selectedPoint == nil ? text : "已选日期 \(text)")
    }

    private var chart: some View {
        Chart {
            ForEach(points) { point in
                BarMark(
                    x: .value("日期", point.label),
                    y: .value("营业额", point.value)
                )
                .foregroundStyle(barColor(for: point))
                .cornerRadius(3)
            }

            if let selected = selectedPoint {
                RuleMark(x: .value("日期", selected.label))
                    .foregroundStyle(V6Tokens.tertiaryInk)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
            }
        }
        .chartOverlay { proxy in
            // P1-7 点按选中 + P1-B2 取消选中：透明层只接管点按（不抢纵向滚动手势），
            // 用 ChartProxy 把点按位置换算为最近的日期分类（原生口径）。
            // 点在绘图区外或再次点中已选柱 → 取消选中（决策逻辑在纯函数策略内）。
            GeometryReader { geo in
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .gesture(
                        SpatialTapGesture()
                            .onEnded { value in
                                guard let plotAnchor = proxy.plotFrame else { return }
                                let plotRect = geo[plotAnchor]
                                let location = value.location
                                guard V38ChartSelectionTapPolicy.isInsidePlot(
                                    x: location.x, y: location.y, plotRect: plotRect
                                ) else {
                                    selectedLabel = nil
                                    return
                                }
                                let x = location.x - plotRect.origin.x
                                if let label: String = proxy.value(atX: x) {
                                    selectedLabel = V38ChartSelectionTapPolicy.selectedLabel(
                                        afterTapOn: label, current: selectedLabel
                                    )
                                }
                            }
                    )
            }
        }
        .chartYScale(domain: 0...domainMax)
        .chartYAxis(.hidden)
        .chartXAxis {
            // P0-3：只给抽稀后的关键日期渲染标签文字，其余数据点照常渲染柱形。
            // 注：分类（String）轴下 `AxisMarks(values:)` 不过滤标签
            // （run 39900877406 月图截图实证 30 个标签仍全量重叠），
            // 必须在 mark 内容层按策略放行——未命中的 mark 不产出标签。
            AxisMarks { value in
                if let label = value.as(String.self), axisLabelValues.contains(label) {
                    AxisValueLabel()
                        .font(.caption2)
                        // V6.1 B3：轴标签中性 ink2（.secondary 在图表 tint 下呈绿，截图实证）。
                        .foregroundStyle(V6Tokens.ink2)
                }
            }
        }
        .chartLegend(.hidden)
        .frame(height: 120)
        // 数据变化时柱高插值过渡；Reduce Motion 下 animation 为 nil（直接终态）。
        .animation(
            V5Motion.animation(for: .settle, reduceMotion: reduceMotion),
            value: points.map(\.value)
        )
        // 周期切换后旧选中日期多半已不在新数据内，清空避免读数悬空。
        .onChange(of: points.map(\.label)) { _, _ in
            selectedLabel = nil
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("收入趋势图")
        .accessibilityValue(accessibilitySummary)
        // V3.8 P1-B2：VoiceOver 可按点遍历每个周期值（原来整图合并成一句话，
        // 视障用户无法查询某一天/某一周的具体金额）。
        .accessibilityChildren {
            ForEach(points) { point in
                Text("\(point.label)，收入 \(Fmt.money(point.value))")
            }
        }
    }

    /// V6.1 B3 绿预算：仅选中柱（未选中时为最后一柱）accent，其余中性
    /// tertiaryInk，避免整图大面积绿；选中反馈仍可辨认。
    private func barColor(for point: TrendPoint) -> Color {
        let emphasizedLabel = selectedPoint?.label ?? points.last?.label
        return point.label == emphasizedLabel ? V6Tokens.accent : V6Tokens.tertiaryInk
    }

    private var accessibilitySummary: String {
        let total = points.reduce(0) { $0 + $1.value }
        var summary = "共 \(points.count) 天，合计 \(Fmt.money(total))"
        if let selected = selectedPoint {
            summary += "，已选 \(selected.label)，\(Fmt.money(selected.value))"
        }
        return summary
    }
}
