import XCTest

/// V3.9.2 PR-K · 日历页 V39 化契约(源码审计,同 HomeQuickEntryAuditTests 模式:
/// 纯 SwiftUI 视图不做渲染比对,xcodebuild test 在同一工作区,#filePath 定位源文件)。
///
/// 锁定三件事:
/// 1. 金语言落地:V4.0 日历 dayCell 用定案金(goldToday #D4A017 / goldInk #1A1D21 / goldRing #B8860B，
///    设计 01 §9 + 用户 V4 指令，取代 V3.9.2 的 heroGold/heroInk/V39Style.gold)；chips 金底、操作色金暂保持 V39 金，
///    待日历页全量换金时再统一；
///    已批规约变更（V5 Phase 3 第 3 批，2026-12-07）：金引用单源收编至 V5Tokens
///    （转发 V400Tokens 同值），本文件断言字面量随之重钉，金值与断言强度不变；
///    已批规约变更（V6 Phase 2 第 1 批，2026-12-10）：金引用与操作色令牌源再
///    收编至 V6Tokens（值定义层，与 V400Tokens 定案金逐值一致，由
///    V6TokensContractTests / V6Phase2TokenMigrationTests 锁定），断言字面量
///    随之重钉，金值与断言强度不变；
/// 2. 旧蓝绿 accent 退场:ScheduleView 内不得再出现 V38ScheduleStyle.accent;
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

    func testGoldLanguageApplied() throws {
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        XCTAssertTrue(schedule.contains("V6Tokens.goldToday"), "今日圆必须用 V4 定案金 #D4A017(深浅系统同色；经 V6Tokens 单源)")
        XCTAssertTrue(schedule.contains("V6Tokens.goldInk"), "金底必须配深墨字 goldInk #1A1D21(白字对比不足)")
        XCTAssertTrue(schedule.contains("V6Tokens.goldRing.opacity(0.14)"), "选中淡底为金")
        XCTAssertTrue(schedule.contains("fill(V6Tokens.goldToday)"), "今日圆底为金")
        // 操作色:今天按钮 + 新增待办 = 金(至少两处 gold 前景)。
        let foregroundGolds = schedule.components(separatedBy: ".foregroundStyle(V6Tokens.calendarActionInk)").count - 1
        XCTAssertGreaterThanOrEqual(foregroundGolds, 2, "「今天」与「+」操作色须为金")
    }

    func testLegacyAccentFullyRetired() throws {
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        XCTAssertFalse(
            schedule.contains("V38ScheduleStyle.accent"),
            "V3.8 深绿 accent 已被 V39 金语言整体替代,不得混用"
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
        // 状态色语义:收入 ink 点/待办 accent 点仍在（视觉整改 P1-5）(金只接管「今日/选中/操作」,不碰状态色)。
        XCTAssertTrue(schedule.contains("ScheduleEventDot(color: V6Tokens.ink)"))
        XCTAssertTrue(schedule.contains("ScheduleEventDot(color: V6Tokens.accent)"))
        XCTAssertTrue(schedule.contains("ScheduleEventDot(color: V371.Colors.orange)"))
    }

    func testTodayMarkerUsesFixedPairForContrast() throws {
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        // 今日数字必须用 goldInk(金底深墨),不得回退白字。
        XCTAssertFalse(
            schedule.contains("isToday ? Color.white"),
            "金底白字对比不足(P0-2 教训),今日数字必须深墨"
        )
        XCTAssertTrue(schedule.contains("isToday ? V6Tokens.goldInk"))
    }
}
