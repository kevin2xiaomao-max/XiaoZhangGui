import Foundation

// MARK: - V6 Phase 3：月度预算节奏 + 经营净额聚合框架
//
// 预算：月度经营支出预算（AppSettings.monthlyExpenseBudget，0 = 未设置），
// 只读现有 Expense 数据，不动 Schema / Repository / 任何经营公式。
// 净额：沿用既有口径 net = revenue - expense（PerformanceStats / MonthlyReport
// 已有定义）；本文件只做按日聚合与分组对比框架。
// 注意：毛利口径未裁决（单品进价/售价 vs 收入−支出），此处不出现「毛利」
// 命名与计算，待用户裁决后再接入毛利报表。

/// 月度预算节奏评估（纯函数，可测）。
struct BudgetPace: Equatable {
    /// 本月已支出
    let spent: Double
    /// 月度预算（<=0 表示未设置）
    let budget: Double
    /// 本月已过天数占比 0...1
    let monthProgress: Double

    var isSet: Bool { budget > 0 }
    /// 预算使用占比（未设置时为 0）
    var usageRatio: Double { isSet ? spent / budget : 0 }
    /// 是否已超支
    var isOver: Bool { isSet && spent > budget }
    /// 超支金额（未超支为 0）
    var overAmount: Double { isOver ? spent - budget : 0 }
    /// 剩余预算（超支为负）
    var remaining: Double { budget - spent }
    /// 节奏差：使用占比 − 时间占比，正数表示花得比时间快。
    var paceDelta: Double { usageRatio - monthProgress }
    /// 是否需要提醒：已超支，或使用占比领先时间占比超过 15 个百分点。
    var needsWarning: Bool { isSet && (isOver || paceDelta > 0.15) }

    static func evaluate(
        expenses: [Expense],
        budget: Double,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> BudgetPace {
        let start = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
        let spent = expenses
            .filter { $0.date >= start && $0.date <= now }
            .reduce(0) { $0 + $1.amount }
        let daysInMonth = calendar.range(of: .day, in: .month, for: now)?.count ?? 30
        let day = calendar.component(.day, from: now)
        let progress = min(max(Double(day) / Double(daysInMonth), 0), 1)
        return BudgetPace(spent: spent, budget: budget, monthProgress: progress)
    }
}

/// 按日经营净额（收入 − 支出，既有口径）。
struct DailyNet: Equatable {
    let day: Date
    let revenue: Double
    let expense: Double
    var net: Double { revenue - expense }
}

enum BusinessAggregation {
    /// 近 N 天按日聚合（含无记录日，净额为 0），按日期升序。
    static func dailyNet(
        performances: [Performance],
        expenses: [Expense],
        days: Int,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [DailyNet] {
        let today = calendar.startOfDay(for: now)
        return (0..<days).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: today) ?? today
            let next = calendar.date(byAdding: .day, value: 1, to: day) ?? day
            let rev = performances.filter { $0.date >= day && $0.date < next }.reduce(0) { $0 + $1.amount }
            let exp = expenses.filter { $0.date >= day && $0.date < next }.reduce(0) { $0 + $1.amount }
            return DailyNet(day: day, revenue: rev, expense: exp)
        }
    }

    /// 分组对比结果；样本不足时返回 nil（UI 显示「数据不足」，不硬下结论）。
    struct Comparison: Equatable {
        let groupALabel: String
        let groupAAverageNet: Double
        let groupACount: Int
        let groupBLabel: String
        let groupBAverageNet: Double
        let groupBCount: Int
        /// A 组日均净额 − B 组日均净额
        var delta: Double { groupAAverageNet - groupBAverageNet }
    }

    /// 周末 vs 工作日日均净额对比。只统计有收入记录的日子；
    /// 任一组样本 < minSamples 时返回 nil。
    static func weekendComparison(
        daily: [DailyNet],
        minSamples: Int = 8,
        calendar: Calendar = .current
    ) -> Comparison? {
        let active = daily.filter { $0.revenue > 0 }
        let weekend = active.filter { calendar.isDateInWeekend($0.day) }
        let weekday = active.filter { !calendar.isDateInWeekend($0.day) }
        guard weekend.count >= minSamples, weekday.count >= minSamples else { return nil }
        let avg: ([DailyNet]) -> Double = { $0.reduce(0) { $0 + $1.net } / Double($0.count) }
        return Comparison(
            groupALabel: "周末",
            groupAAverageNet: avg(weekend),
            groupACount: weekend.count,
            groupBLabel: "工作日",
            groupBAverageNet: avg(weekday),
            groupBCount: weekday.count
        )
    }
}
