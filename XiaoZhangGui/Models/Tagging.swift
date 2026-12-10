import Foundation
import SwiftUI

// MARK: - V6 Phase 5：多标签（加法字段 tagsRaw，逗号分隔存储）
//
// Todo / Memo / Expense 各新增 tagsRaw: String = ""（SwiftData 轻量迁移，
// 旧数据默认空）。备份导出/恢复以可选 "tags" 字段兼容（旧备份无此字段
// 时恢复为空标签）。标签颜色由名称哈希映射到固定语义色板，稳定不漂移。

enum Tagging {
    static func parse(_ raw: String) -> [String] {
        var seen = Set<String>()
        return raw
            .replacingOccurrences(of: "，", with: ",")
            .replacingOccurrences(of: "、", with: ",")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && seen.insert($0).inserted }
    }

    static func serialize(_ tags: [String]) -> String {
        parse(tags.joined(separator: ",")).joined(separator: ",")
    }

    /// 用户输入（逗号/空格/顿号分隔）→ 规范标签数组。
    static func parseInput(_ input: String) -> [String] {
        let normalized = input
            .replacingOccurrences(of: "，", with: ",")
            .replacingOccurrences(of: "、", with: ",")
            .replacingOccurrences(of: " ", with: ",")
        return parse(normalized)
    }

    static func color(for tag: String) -> Color {
        let palette: [Color] = [
            V6Tokens.greenInk,
            V6Tokens.dangerText,
            Color(hex: 0xB7791F),
            Color(hex: 0x5B6ABF),
            Color(hex: 0x8E5EA2),
            Color(hex: 0x2A7F8F)
        ]
        var hash = 0
        for scalar in tag.unicodeScalars {
            hash = (hash &* 31 &+ Int(scalar.value)) & 0x7fffffff
        }
        return palette[hash % palette.count]
    }
}

extension Todo {
    var tags: [String] {
        get { Tagging.parse(tagsRaw) }
        set { tagsRaw = Tagging.serialize(newValue) }
    }
}

extension Memo {
    var tags: [String] {
        get { Tagging.parse(tagsRaw) }
        set { tagsRaw = Tagging.serialize(newValue) }
    }
}

extension Expense {
    var tags: [String] {
        get { Tagging.parse(tagsRaw) }
        set { tagsRaw = Tagging.serialize(newValue) }
    }
}
