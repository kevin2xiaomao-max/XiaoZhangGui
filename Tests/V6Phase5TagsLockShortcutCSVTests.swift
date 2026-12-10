import XCTest
@testable import XiaoZhangGui

/// V6 Phase 5：多标签 / Face ID 锁判定 / 主屏快捷路由 / CSV 导出。
final class V6Phase5TagsLockShortcutCSVTests: XCTestCase {

    func testTaggingParseAndSerialize() {
        XCTAssertEqual(Tagging.parse("配送, 重要，配送、"), ["配送", "重要"])
        XCTAssertEqual(Tagging.parseInput("配送 重要,紧急"), ["配送", "重要", "紧急"])
        XCTAssertEqual(Tagging.serialize(["a", "b", "a"]), "a,b")
        XCTAssertEqual(Tagging.parse(""), [])
    }

    func testModelTagsRoundTrip() {
        let todo = Todo(title: "送货")
        XCTAssertEqual(todo.tags, [])
        todo.tags = ["配送", "重要"]
        XCTAssertEqual(todo.tagsRaw, "配送,重要")
        XCTAssertEqual(todo.tags, ["配送", "重要"])
        let expense = Expense(amount: 10, category: "进货", note: "", date: Date())
        expense.tags = ["月结"]
        XCTAssertEqual(expense.tags, ["月结"])
    }

    func testTagColorStable() {
        XCTAssertEqual(Tagging.color(for: "配送"), Tagging.color(for: "配送"))
    }

    func testAppLockShouldLock() {
        XCTAssertTrue(AppLockManager.shouldLock(enabled: true, isUITestMode: false))
        XCTAssertFalse(AppLockManager.shouldLock(enabled: false, isUITestMode: false))
        XCTAssertFalse(AppLockManager.shouldLock(enabled: true, isUITestMode: true))
    }

    func testShortcutRoutes() {
        XCTAssertEqual(AppShortcutDelegate.routeURL(forType: "com.xiaozhanggui.quickrecord")?.absoluteString, "xzg://quickrecord")
        XCTAssertEqual(AppShortcutDelegate.routeURL(forType: "com.xiaozhanggui.voice")?.absoluteString, "xzg://voice")
        XCTAssertEqual(AppShortcutDelegate.routeURL(forType: "com.xiaozhanggui.ai")?.absoluteString, "xzg://ai")
        XCTAssertNil(AppShortcutDelegate.routeURL(forType: "unknown"))
        XCTAssertEqual(AppShortcutDelegate.items.count, 3)
    }

    func testCSVExportEscapingAndContent() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let date = cal.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 9, minute: 30))!
        let perf = Performance(amount: 1234.5, note: "大客户, \"批发\"", date: date, paymentMethod: "微信")
        let exp = Expense(amount: 200, category: "进货", note: "牛奶", date: date)
        exp.tags = ["月结"]
        let csv = BusinessCSVExporter.csv(performances: [perf], expenses: [exp])
        XCTAssertTrue(csv.hasPrefix("\u{FEFF}日期,类型,金额"))
        XCTAssertTrue(csv.contains("收入,1234.50"))
        XCTAssertTrue(csv.contains("\"大客户, \"\"批发\"\"\""))
        XCTAssertTrue(csv.contains("支出,200.00,进货,月结,牛奶"))
    }
}
