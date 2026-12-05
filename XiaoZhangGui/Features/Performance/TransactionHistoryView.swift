import SwiftUI
import SwiftData

/// 全量交易历史只在独立页面按需展示，经营首页仍保持轻量的最近 12 条。
struct TransactionHistoryView: View {
    @Query private var performances: [Performance]
    @Query private var expenses: [Expense]
    @State private var search = ""

    private var records: [MoneyRecord] {
        let all = MoneyRecord.merged(
            performances: performances,
            expenses: expenses,
            range: (.distantPast, .distantFuture)
        )
        guard !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return all }
        let query = search.lowercased()
        return all.filter { record in
            record.title.lowercased().contains(query) || record.source.lowercased().contains(query)
        }
    }

    var body: some View {
        List {
            if records.isEmpty {
                EmptyState(icon: "tray", title: "暂无交易", message: "导入或记录交易后会显示在这里。")
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else {
                ForEach(records) { record in
                    TransactionHistoryRow(record: record)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        // Quiet Atlas：交易记录画布（Native Minimal）。
        .background(QuietAtlasTokens.canvas)
        .safeAreaPadding(.bottom, 20)
        .accessibilityIdentifier(V371AccessibilityID.screenTransactions)
        .navigationTitle("全部交易")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "搜索交易或来源")
    }
}

private struct TransactionHistoryRow: View {
    let record: MoneyRecord

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: record.kind == .income ? "arrow.down.left" : "arrow.up.right")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(record.kind == .income ? V371.Colors.blue : V371.Colors.red)
                .frame(width: 36, height: 36)
                .background(
                    V371.Colors.tinted(record.kind == .income ? V371.Colors.blue : V371.Colors.red),
                    in: Circle()
                )
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(record.title)
                    .font(V371.Typography.rowTitle)
                    .foregroundStyle(V371.Colors.textPrimary)
                Text("\(record.date, format: .dateTime.year().month().day().hour().minute()) · \(record.source)")
                    .font(V371.Typography.rowSubtitle)
                    .foregroundStyle(V371.Colors.textTertiary)
            }
            Spacer(minLength: 8)
            Text((record.kind == .income ? "+" : "-") + Fmt.money(record.amount))
                // Quiet Atlas：金额一律 ink + 正负号（Native 规则），不用衬线、不用红蓝染金额；
                // 收支方向由正负号与左侧图标表达。
                .font(QuietAtlasTokens.rowValue)
                .foregroundStyle(QuietAtlasTokens.ink)
        }
        .padding(.vertical, 4)
        .frame(minHeight: 60)
        .accessibilityElement(children: .combine)
    }
}
