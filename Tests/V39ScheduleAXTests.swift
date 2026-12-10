import XCTest
@testable import XiaoZhangGui

/// V3.9 F1 源码回归钉：日历 masthead 层级倒挂 + 密度切换无障碍缺失。
///
/// masthead 日期曾固定 30pt，AX3 下被星期副标题（.subheadline 随动）反超；
/// V6 批 3 删月视图后，无障碍字号日期选择由纵向周列表承接。本测试钉住形态，行为由
/// V39ScheduleAX3UITests 在 AX3 真机语义下验证。
final class V39ScheduleAXTests: XCTestCase {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    func testMastheadDateScalesWithDynamicType() throws {
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        XCTAssertTrue(
            schedule.contains("@ScaledMetric(relativeTo: .largeTitle) private var mastheadDateSize"),
            "masthead 日期必须随动态字体缩放（F1 层级倒挂回归钉）"
        )
        // 已批规约变更（V5 Phase 3 第 3 批，2026-12-07）：masthead 字体轨由 Georgia
        // 衬线分诊为系统数字轨，字号构造由 fixedSize: 改为 size:；F1 的本质——
        // 字号必须由 @ScaledMetric 缩放值构造（上一断言）——与本断言强度均不变。
        XCTAssertTrue(
            schedule.contains("size: mastheadDateSize, weight: .bold"),
            "masthead 日期必须使用缩放后的字号构造"
        )
    }

    func testWeekListAvailableInAccessibilitySizes() throws {
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        // V6 批 3（用户裁决删月视图）:无障碍字号下日期选择走纵向周列表，
        // 与周条同标识、同状态；密度切换随月视图一并删除，不得残留。
        XCTAssertTrue(
            schedule.contains("accessibleWeekList"),
            "无障碍字号必须渲染纵向周列表承接日期选择"
        )
        XCTAssertTrue(
            schedule.contains("isAccessibilitySize"),
            "周条/周列表必须按动态字号分流"
        )
        XCTAssertFalse(
            schedule.contains("densityChips"),
            "密度切换已随月视图删除，不得残留"
        )
    }
}
