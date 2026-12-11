import Foundation

// MARK: - V6 Phase 5：经营数据 CSV 导出
//
// 收入与支出合并导出为标准 CSV（UTF-8 BOM，Excel 直接打开不乱码），
// 字段转义按 RFC 4180。只读现有模型，不改任何经营公式。

enum BusinessCSVExporter {
    static func csv(performances: [Performance], expenses: [Expense]) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm"

        var rows: [(date: Date, line: String)] = []
        for p in performances {
            rows.append((p.date, [
                formatter.string(from: p.date),
                "收入",
                String(format: "%.2f", p.amount),
                escape(p.incomeSource.isEmpty ? IncomeSource.from(performance: p).rawValue : p.incomeSource),
                escape(p.paymentMethod),
                escape(p.note),
                ""
            ].joined(separator: ",")))
        }
        for e in expenses {
            rows.append((e.date, [
                formatter.string(from: e.date),
                "支出",
                String(format: "%.2f", e.amount),
                escape(e.category),
                escape(e.tags.joined(separator: " ")),
                escape(e.note),
                GrossMarginTagging.kind(of: e)?.rawValue ?? "未分类"
            ].joined(separator: ",")))
        }
        rows.sort { $0.date > $1.date }
        let header = "日期,类型,金额,分类/来源,支付方式/标签,备注,支出性质"
        return "\u{FEFF}" + ([header] + rows.map(\.line)).joined(separator: "\n") + "\n"
    }

    static func escape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    /// 写入临时文件供 ShareLink 分享，返回文件 URL。
    static func exportFile(performances: [Performance], expenses: [Expense]) -> URL? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        let name = "xiaozhanggui-\(formatter.string(from: Date())).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try csv(performances: performances, expenses: expenses)
                .write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch {
            return nil
        }
    }
}
