import SwiftUI
import UIKit
import XCTest
@testable import XiaoZhangGui

/// V6 Phase 2 第 1 批 · 待办页 / 日历页视觉令牌迁移契约。
///
/// 锁定三件事（源码审计 + 解析色比较，同 V392ScheduleContractTests 模式）：
/// 1. 两页页面级令牌源已收编 V6Tokens：画布走 `v6Canvas()`（V6Tokens 画布），
///    ScheduleView 内不再残留 `V5Tokens.` / `.qaCanvas()` 引用，
///    TodoView 内不再残留 `V5Tokens.` 引用（同文件 RecordEditorSheet 的
///    qaCanvas 不在本批迁移面，不作断言）；
/// 2. 页面风格层转发值不变：`V38TodoStyle.businessGreen` 与
///    `V38ScheduleStyle.accent` 解析色与 `V6Tokens.accent` 逐值一致
///    （品牌绿 Light #146B52 / Dark #2FBF71）；
/// 3. 日历金语言值锁定：goldToday #D4A017 / goldRing #B8860B /
///    goldInk #1A1D21 / calendarActionInk（Light #8A6400 / Dark #D4A017）
///    在 V6Tokens 单源下逐值不变；
/// 4. 两页关键无障碍标识保留（screen.todo / screen.calendar / 待办进度区）。
final class V6Phase2TokenMigrationTests: XCTestCase {

    private func repositoryRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // Tests/
            .appendingPathComponent("..")
            .standardized
    }

    private func source(_ relativePath: String) throws -> String {
        try String(
            contentsOf: repositoryRoot().appendingPathComponent(relativePath),
            encoding: .utf8
        )
    }

    private func uiColor(_ hex: UInt32, alpha: CGFloat = 1) -> UIColor {
        UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }

    private func resolved(_ color: Color, _ style: UIUserInterfaceStyle) -> UIColor {
        UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
    }

    /// Color(hex:) 构造的静态色走分量比较（避色彩空间身份陷阱，
    /// 同 V6TokensContractTests primaryButton 先例）。
    private func assertComponents(_ color: Color, _ hex: UInt32, _ message: String) {
        let c = UIColor(color)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        XCTAssertTrue(c.getRed(&r, green: &g, blue: &b, alpha: &a), message)
        XCTAssertEqual(r, CGFloat((hex >> 16) & 0xFF) / 255, accuracy: 0.001, message)
        XCTAssertEqual(g, CGFloat((hex >> 8) & 0xFF) / 255, accuracy: 0.001, message)
        XCTAssertEqual(b, CGFloat(hex & 0xFF) / 255, accuracy: 0.001, message)
        XCTAssertEqual(a, 1, accuracy: 0.001, message)
    }

    // MARK: - 1. 令牌源收编（源码审计）

    func testPagesUseV6CanvasAndTokens() throws {
        let todo = try source("XiaoZhangGui/Features/Todo/TodoView.swift")
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        let components = try source("XiaoZhangGui/DesignSystem/QuietAtlasComponents.swift")

        XCTAssertTrue(components.contains("func v6Canvas()"), "共享层须提供 v6Canvas 修饰符")
        XCTAssertTrue(components.contains("V6Tokens.canvas"), "v6Canvas 画布须取自 V6Tokens")

        XCTAssertTrue(todo.contains(".v6Canvas()"), "待办页画布须迁移至 v6Canvas")
        XCTAssertTrue(schedule.contains(".v6Canvas()"), "日历页画布须迁移至 v6Canvas")
        XCTAssertFalse(schedule.contains(".qaCanvas()"), "日历页不得再用 QA 画布")
        XCTAssertFalse(schedule.contains("V5Tokens."), "日历页令牌引用须全部收编 V6Tokens")
        XCTAssertFalse(todo.contains("V5Tokens."), "待办页令牌引用须全部收编 V6Tokens")
        XCTAssertTrue(todo.contains("V6Tokens.accent"), "待办页 accent 须取自 V6Tokens")
        XCTAssertTrue(schedule.contains("V6Tokens.goldToday"), "日历金须取自 V6Tokens")
    }

    // MARK: - 2. 风格层转发值不变

    func testStyleLayerForwardsToV6Accent() {
        for style in [UIUserInterfaceStyle.light, .dark] {
            XCTAssertEqual(resolved(V38TodoStyle.businessGreen, style),
                           resolved(V6Tokens.accent, style),
                           "V38TodoStyle.businessGreen 须与 V6Tokens.accent 逐值一致")
            XCTAssertEqual(resolved(V38ScheduleStyle.accent, style),
                           resolved(V6Tokens.accent, style),
                           "V38ScheduleStyle.accent 须与 V6Tokens.accent 逐值一致")
        }
    }

    // MARK: - 3. 日历金语言值锁定

    func testCalendarGoldValuesLockedInV6Tokens() {
        assertComponents(V6Tokens.goldToday, 0xD4A017, "goldToday = 定案金 #D4A017")
        assertComponents(V6Tokens.goldRing, 0xB8860B, "goldRing = #B8860B")
        assertComponents(V6Tokens.goldInk, 0x1A1D21, "goldInk = #1A1D21")
        XCTAssertEqual(resolved(V6Tokens.calendarActionInk, .light), uiColor(0x8A6400),
                       "calendarActionInk Light = 可读金 #8A6400")
        XCTAssertEqual(resolved(V6Tokens.calendarActionInk, .dark), uiColor(0xD4A017),
                       "calendarActionInk Dark = #D4A017")
    }

    // MARK: - 4. 关键标识保留

    func testKeyIdentifiersRetained() throws {
        let todo = try source("XiaoZhangGui/Features/Todo/TodoView.swift")
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        XCTAssertTrue(todo.contains("V371AccessibilityID.screenTodo"), "待办页根标识不得丢失")
        XCTAssertTrue(todo.contains("V38TodoAccessibilityID.progress"), "待办进度区标识不得丢失")
        XCTAssertTrue(schedule.contains("V371AccessibilityID.screenCalendar"), "日历页根标识不得丢失")
        XCTAssertTrue(schedule.contains("v6.schedule.prevWeek"), "周条导航标识不得丢失（V6 批 3 月视图删除后承接日期选择）")
    }
}
