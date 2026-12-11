import Foundation
import SwiftData

// MARK: - V6 Phase 4：周期记账 + 三渠道收款对账
//
// 存储策略：规则与对账勾选状态存 UserDefaults（Codable JSON），不新增
// @Model、不动 SwiftData Schema；生成记录走既有 Performance/Expense 模型。
// 幂等：每条规则每月只生成一次，生成键 ruleID+yyyy-MM 持久化记录，
// 重复打开 App / 重复调用不会重复记账。

struct RecurringRule: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case income, expense }
    var id: String = UUID().uuidString
    var kind: Kind
    var amount: Double
    /// 支出分类或收入备注
    var title: String
    /// 每月几号生成（1...28，避免月末溢出）
    var dayOfMonth: Int
    var enabled: Bool = true
}

enum RecurringStore {
    private static let rulesKey = "v6_recurring_rules"
    private static let generatedKey = "v6_recurring_generated"

    static func loadRules(defaults: UserDefaults = .standard) -> [RecurringRule] {
        guard let data = defaults.data(forKey: rulesKey),
              let rules = try? JSONDecoder().decode([RecurringRule].self, from: data) else { return [] }
        return rules
    }

    static func saveRules(_ rules: [RecurringRule], defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(rules) {
            defaults.set(data, forKey: rulesKey)
        }
    }

    static func generatedKeys(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: generatedKey) ?? [])
    }

    static func markGenerated(_ keys: Set<String>, defaults: UserDefaults = .standard) {
        defaults.set(Array(keys), forKey: generatedKey)
    }
}

enum RecurringEngine {
    static func monthKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month], from: date)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }

    static func generationKey(rule: RecurringRule, monthKey: String) -> String {
        "\(rule.id)|\(monthKey)"
    }

    /// 本月已到期且未生成的规则（纯函数，可测）。
    static func dueRules(
        rules: [RecurringRule],
        generated: Set<String>,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [RecurringRule] {
        let key = monthKey(now, calendar: calendar)
        let today = calendar.component(.day, from: now)
        return rules.filter { rule in
            rule.enabled
                && rule.amount > 0
                && today >= min(max(rule.dayOfMonth, 1), 28)
                && !generated.contains(generationKey(rule: rule, monthKey: key))
        }
    }

    /// 生成到期记录并落盘生成键。返回实际生成条数。
    @discardableResult
    static func generateDue(
        context: ModelContext,
        defaults: UserDefaults = .standard,
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> Int {
        let rules = RecurringStore.loadRules(defaults: defaults)
        var generated = RecurringStore.generatedKeys(defaults: defaults)
        let due = dueRules(rules: rules, generated: generated, now: now, calendar: calendar)
        guard !due.isEmpty else { return 0 }
        let key = monthKey(now, calendar: calendar)
        for rule in due {
            switch rule.kind {
            case .income:
                context.insert(Performance(
                    amount: rule.amount,
                    note: rule.title,
                    date: now,
                    fingerprint: "recurring-\(rule.id)-\(key)",
                    importSource: "周期记账"
                ))
            case .expense:
                let category = rule.title.isEmpty ? "其他" : rule.title
                let expense = Expense(
                    amount: rule.amount,
                    category: category,
                    note: "周期记账",
                    date: now
                )
                // V6 毛利 B 案：周期支出按标题映射分类标签，未知保持未分类。
                expense.tags = GrossMarginTagging.applying(
                    GrossMarginTagging.defaultKind(forCategory: category), to: [])
                context.insert(expense)
            }
            generated.insert(generationKey(rule: rule, monthKey: key))
        }
        do {
            try context.save()
        } catch {
            return 0
        }
        RecurringStore.markGenerated(generated, defaults: defaults)
        return due.count
    }
}

// MARK: - 三渠道收款对账

enum PaymentChannel: String, CaseIterable, Identifiable {
    case cash = "现金"
    case wechat = "微信"
    case alipay = "支付宝"
    case saobei = "扫呗"
    case meituan = "美团"
    case other = "其他/未标注"

    var id: String { rawValue }

    /// 从 paymentMethod / note 关键词归类（不改原始数据）。
    static func classify(_ performance: Performance) -> PaymentChannel {
        let text = (performance.paymentMethod + " " + performance.note).lowercased()
        if text.contains("微信") || text.contains("wechat") { return .wechat }
        if text.contains("支付宝") || text.contains("alipay") { return .alipay }
        if text.contains("现金") || text.contains("cash") { return .cash }
        if text.contains("扫呗") { return .saobei }
        if text.contains("美团") { return .meituan }
        return .other
    }
}

struct ChannelReconciliation: Equatable, Identifiable {
    let channel: PaymentChannel
    let total: Double
    let count: Int
    var id: String { channel.id }
}

enum Reconciliation {
    /// 本月按渠道汇总（纯函数，可测）。
    static func monthlySummary(
        performances: [Performance],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [ChannelReconciliation] {
        let start = calendar.date(from: calendar.dateComponents([.year, .month], from: now)) ?? now
        let month = performances.filter { $0.date >= start && $0.date <= now }
        return PaymentChannel.allCases.compactMap { channel in
            let items = month.filter { PaymentChannel.classify($0) == channel }
            guard !items.isEmpty else { return nil }
            return ChannelReconciliation(
                channel: channel,
                total: items.reduce(0) { $0 + $1.amount },
                count: items.count
            )
        }
    }

    // 对账勾选状态：按月+渠道存 UserDefaults。
    private static let checkedKey = "v6_reconciliation_checked"

    static func checkedSet(defaults: UserDefaults = .standard) -> Set<String> {
        Set(defaults.stringArray(forKey: checkedKey) ?? [])
    }

    static func toggleChecked(
        channel: PaymentChannel,
        now: Date = Date(),
        defaults: UserDefaults = .standard
    ) {
        let key = "\(RecurringEngine.monthKey(now))|\(channel.rawValue)"
        var set = checkedSet(defaults: defaults)
        if set.contains(key) { set.remove(key) } else { set.insert(key) }
        defaults.set(Array(set), forKey: checkedKey)
    }

    static func isChecked(
        channel: PaymentChannel,
        now: Date = Date(),
        defaults: UserDefaults = .standard
    ) -> Bool {
        checkedSet(defaults: defaults).contains("\(RecurringEngine.monthKey(now))|\(channel.rawValue)")
    }
}
