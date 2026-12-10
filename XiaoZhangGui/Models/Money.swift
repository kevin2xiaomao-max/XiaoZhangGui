import Foundation
import SwiftData

/// 营业额记录（对齐 Android PerformanceEntity：amount/note/date）
/// 3.0：fingerprint 用于扫呗防重复；空字符串表示手工记录。
/// P0-3：新增 incomeSource 字段（默认空字符串），向后兼容旧记录。
/// 旧记录读取时 fallback 到 IncomeSource.from(note:) 派生。
@Model
final class Performance {
    var amount: Double = 0
    var note: String = ""
    var date: Date = Date()
    var fingerprint: String = ""
    var paymentMethod: String = ""
    var orderNo: String = ""
    var importSource: String = ""
    var incomeSource: String = ""

    init(
        amount: Double,
        note: String,
        date: Date,
        fingerprint: String = "",
        paymentMethod: String = "",
        orderNo: String = "",
        importSource: String = "",
        incomeSource: String = ""
    ) {
        self.amount = amount
        self.note = note
        self.date = date
        self.fingerprint = fingerprint
        self.paymentMethod = paymentMethod
        self.orderNo = orderNo
        self.importSource = importSource
        self.incomeSource = incomeSource
    }
}

/// 支出记录（对齐 Android ExpenseEntity：amount/category/note/date/createdAt）
@Model
final class Expense {
    var amount: Double = 0
    var category: String = "其他"
    var note: String = ""
    var date: Date = Date()
    var createdAt: Date = Date()
    /// V6 Phase 5 多标签（逗号分隔，加法字段，旧数据默认空）
    var tagsRaw: String = ""

    init(amount: Double, category: String = "其他", note: String = "", date: Date, createdAt: Date = Date()) {
        self.amount = amount
        self.category = category
        self.note = note
        self.date = date
        self.createdAt = createdAt
    }
}
