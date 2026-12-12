import XCTest

/// V3.9.2 PR-K · 日历页 V39 化契约(源码审计,同 HomeQuickEntryAuditTests 模式:
/// 纯 SwiftUI 视图不做渲染比对,xcodebuild test 在同一工作区,#filePath 定位源文件)。
///
/// 锁定三件事:
/// 1. 日历中性 + accent（V6.1 D-9，2026-12-12 最终裁决）：金体系删除，
///    今日 = ink 实心圆 + canvas 数字、选中 = accent 环（周条唯一绿）、
///    操作色 = ink；断言随裁决重钉，强度不变（逐项正/反向断言）；
/// 2. 旧风格 accent 退场:ScheduleView 内不得再出现 V38ScheduleStyle.accent;
/// 3. 业务链零改动:两段式勾选/标识符全部保持;
///    已批规约变更（V6 Phase 2 第 3 批，2026-12-10 用户裁决）:月历月视图
///    删除——锚点布局/ghost 沉降随月网格一并移除，日期选择改由周条承接，
///    本文件对应断言随功能删除同步调整（非弱化：新增月视图已删的反向断言）。
final class V392ScheduleContractTests: XCTestCase {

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

    func testNeutralAccentLanguageApplied() throws {
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        XCTAssertTrue(schedule.contains("Circle().fill(V6Tokens.ink)"), "今日圆须为 ink 中性实心（D-9）")
        XCTAssertTrue(schedule.contains("isToday ? V6Tokens.canvas"), "今日数字须 canvas 成对反白")
        XCTAssertTrue(schedule.contains(".strokeBorder(V6Tokens.accent, lineWidth: 1.5)"),
                      "选中环须为 accent（周条唯一绿）")
        XCTAssertFalse(schedule.contains("goldToday"), "金体系已删除（D-9）")
        XCTAssertFalse(schedule.contains("calendarActionInk"), "金操作色已删除（D-9）")
        // 操作色:今天按钮 + 新增待办 = ink 中性(至少两处)。
        let inkActions = schedule.components(separatedBy: ".foregroundStyle(V6Tokens.ink)").count - 1
        XCTAssertGreaterThanOrEqual(inkActions, 2, "「今天」与「+」操作色须为 ink 中性")
    }

    func testLegacyAccentFullyRetired() throws {
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        XCTAssertFalse(
            schedule.contains("V38ScheduleStyle.accent"),
            "V3.8 旧 accent 已被 V6Tokens 中性 + accent 替代,不得混用"
        )
    }

    func testBusinessChainUntouched() throws {
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        // V6 批 3（用户裁决）:月历月视图已删——月网格/密度切换/ghost 沉降
        // 不得残留;日期选择由周条承接（周导航标识在位）。
        XCTAssertFalse(schedule.contains("monthGrid"), "月网格必须已删除")
        XCTAssertFalse(schedule.contains("densityChips"), "密度切换必须已删除")
        XCTAssertFalse(schedule.contains("V38ScheduleLayout"), "月网格布局层必须已删除")
        XCTAssertTrue(schedule.contains("v6.schedule.prevWeek"), "周条上一周入口必须在位")
        XCTAssertTrue(schedule.contains("v6.schedule.nextWeek"), "周条下一周入口必须在位")
        // 两段式勾选持久化(G5:持久化前不宣告成功)必须原样保留。
        XCTAssertTrue(schedule.contains("V38TodoToggleFlow.begin"))
        XCTAssertTrue(schedule.contains("V38TodoToggleFlow.resolve"))
        // 无障碍/UI 测试标识符:周条日期格标识 + 既有入口标识不得丢失。
        XCTAssertTrue(schedule.contains("v6.schedule.day."))
        XCTAssertTrue(schedule.contains("V371AccessibilityID.todoAdd"))
        XCTAssertTrue(schedule.contains("V371AccessibilityID.scrollEndCalendar"))
        // 状态色语义:收入 ink 点/待办 accent 点仍在（状态语义色保留）。
        XCTAssertTrue(schedule.contains("ScheduleEventDot(color: V6Tokens.ink)"))
        XCTAssertTrue(schedule.contains("ScheduleEventDot(color: V6Tokens.accent)"))
        XCTAssertTrue(schedule.contains("ScheduleEventDot(color: V6Tokens.warningInk)"), "临期点 warningInk 语义色（V61-034）")
    }

    func testTodayMarkerUsesFixedPairForContrast() throws {
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        // 今日 ink 圆数字必须 canvas 成对反白（深浅均高对比），不得固定白字。
        XCTAssertFalse(
            schedule.contains("isToday ? Color.white"),
            "固定白字在浅色 ink 圆外不可读，今日数字必须 canvas 成对"
        )
        XCTAssertTrue(schedule.contains("isToday ? V6Tokens.canvas"))
    }
}
