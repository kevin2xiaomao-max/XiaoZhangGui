import Foundation

// MARK: - V6 毛利分析（B 案，2026-12-11 用户裁决）
//
// 口径：毛利 = 收入 − 成本类支出；经营净额 = 收入 − 全部支出。
// 分类用保留标签「成本类/经营类」存入 Expense.tagsRaw（零 Schema 变更）。
// 红线（见 V6-GROSS-MARGIN-IMPACT.md §2.8 四道闸）：
// 1. 无迁移代码，不遍历存量支出打标签；
// 2. 聚合按启用日截断，启用日前收入/支出不纳入；
// 3. 聚合只认保留标签，绝不按 category 推断补判；
// 4. 备份恢复不打默认标签。
// 样本（启用后有收入天数）不足 8 天不下结论；注明按期间进货成本估算。
// 不开发库存/采购/ERP。

enum ExpenseCostKind: String, CaseIterable, Equatable {
    case cost = "成本类"
    case operating = "经营类"
}

enum GrossMarginTagging {
    static let reservedTags: Set<String> = [ExpenseCostKind.cost.rawValue,
                                            ExpenseCostKind.operating.rawValue]

    /// 由标签派生分类：双标签歧义按成本类（保守，毛利不虚高）；无标签为 nil（未分类）。
    static func kind(of expense: Expense) -> ExpenseCostKind? {
        kind(tags: expense.tags)
    }

    static func kind(tags: [String]) -> ExpenseCostKind? {
        let set = Set(tags)
        if set.contains(ExpenseCostKind.cost.rawValue) { return .cost }
        if set.contains(ExpenseCostKind.operating.rawValue) { return .operating }
        return nil
    }

    /// 写入分类：移除旧保留标签后追加新分类，自由标签保序保留。
    static func applying(_ kind: ExpenseCostKind?, to tags: [String]) -> [String] {
        var result = tags.filter { !reservedTags.contains($0) }
        if let kind { result.append(kind.rawValue) }
        return result
    }

    /// 写入时默认分类（仅写入侧使用，聚合永不推断）。
    /// 进货/采购/补货 → 成本类；房租/水电/人工/工资 → 经营类；未知 → nil。
    static func defaultKind(forCategory category: String) -> ExpenseCostKind? {
        let text = category.trimmingCharacters(in: .whitespacesAndNewlines)
        if ["进货", "采购", "补货", "买入"].contains(where: { text.contains($0) }) {
            return .cost
        }
        if ["房租", "水电", "人工", "工资", "物业", "宽带", "话费"].contains(where: { text.contains($0) }) {
            return .operating
        }
        return nil
    }
}

struct GrossMarginSummary: Equatable {
    let rangeStart: Date
    let rangeEnd: Date
    let revenue: Double
    let costExpense: Double
    let operatingExpense: Double
    let unclassifiedExpense: Double
    let sampleDays: Int

    var totalExpense: Double { costExpense + operatingExpense + unclassifiedExpense }
    var grossMargin: Double { revenue - costExpense }
    var net: Double { revenue - totalExpense }
    var grossMarginRate: Double? { revenue > 0 ? grossMargin / revenue : nil }
    var isConclusive: Bool { sampleDays >= 8 }
    var hasCostRecorded: Bool { costExpense > 0 }
}

enum GrossMarginAggregation {
    /// 区间毛利汇总。实际起点 = max(区间起点, 启用日)；
    /// sampleDays 为启用日后累计有收入天数（不随自然月清零）。
    static func summary(
        performances: [Performance],
        expenses: [Expense],
        range: (start: Date, end: Date),
        enabledDay: Date,
        calendar: Calendar = .current
    ) -> GrossMarginSummary {
        let start = max(range.start, enabledDay)
        var revenue = 0.0
        var revenueDays = Set<Date>()
        for performance in performances where performance.date >= enabledDay {
            revenueDays.insert(calendar.startOfDay(for: performance.date))
            if performance.date >= start && performance.date <= range.end {
                revenue += performance.amount
            }
        }
        var cost = 0.0
        var operating = 0.0
        var unclassified = 0.0
        for expense in expenses where expense.date >= start && expense.date <= range.end {
            switch GrossMarginTagging.kind(of: expense) {
            case .cost: cost += expense.amount
            case .operating: operating += expense.amount
            case nil: unclassified += expense.amount
            }
        }
        return GrossMarginSummary(
            rangeStart: start,
            rangeEnd: range.end,
            revenue: revenue,
            costExpense: cost,
            operatingExpense: operating,
            unclassifiedExpense: unclassified,
            sampleDays: revenueDays.count
        )
    }
}
