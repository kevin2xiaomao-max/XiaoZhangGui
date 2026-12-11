import SwiftUI

/// V6 Phase 4：周期记账规则管理（新增/启停/删除）。
/// 规则存 UserDefaults，生成走 RecurringEngine 幂等逻辑。
struct RecurringRuleEditorSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var rules: [RecurringRule]

    @State private var kind: RecurringRule.Kind = .expense
    @State private var title = ""
    @State private var amountText = ""
    @State private var dayOfMonth = 1

    var body: some View {
        NavigationStack {
            Form {
                Section("新增规则") {
                    Picker("类型", selection: $kind) {
                        Text("支出").tag(RecurringRule.Kind.expense)
                        Text("收入").tag(RecurringRule.Kind.income)
                    }
                    TextField(kind == .expense ? "分类（如房租）" : "备注（如固定收入）", text: $title)
                    TextField("金额（元）", text: $amountText)
                        .keyboardType(.decimalPad)
                    Stepper("每月 \(dayOfMonth) 日生成", value: $dayOfMonth, in: 1...28)
                    Button("添加规则") { addRule() }
                        .disabled((Double(amountText) ?? 0) <= 0)
                }
                if !rules.isEmpty {
                    Section("已有规则") {
                        ForEach($rules) { $rule in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rule.title.isEmpty ? (rule.kind == .income ? "周期收入" : "周期支出") : rule.title)
                                    Text("每月 \(rule.dayOfMonth) 日 · \(Fmt.money(rule.amount))")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Toggle("", isOn: $rule.enabled)
                                    .labelsHidden()
                                    .onChange(of: rule.enabled) { _, _ in persist() }
                            }
                        }
                        .onDelete { offsets in
                            rules.remove(atOffsets: offsets)
                            persist()
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(V6Tokens.canvas)
            .tint(V6Tokens.accent)
            .navigationTitle("周期记账")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }

    private func addRule() {
        guard let amount = Double(amountText), amount > 0 else { return }
        rules.append(RecurringRule(
            kind: kind,
            amount: amount,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            dayOfMonth: dayOfMonth
        ))
        persist()
        title = ""
        amountText = ""
    }

    private func persist() {
        RecurringStore.saveRules(rules)
    }
}
