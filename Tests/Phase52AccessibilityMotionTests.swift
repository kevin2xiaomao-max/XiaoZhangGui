import XCTest

final class Phase52AccessibilityMotionTests: XCTestCase {
    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    func testReduceMotionBranchesRemainExplicitForCoreInteractions() throws {
        let home = try source("XiaoZhangGui/Features/Home/HomeView.swift")
        let drawer = try source("XiaoZhangGui/Features/Home/V35SideUtilityDrawer.swift")
        let todo = try source("XiaoZhangGui/Features/Todo/TodoView.swift")
        let schedule = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        let customer = try source("XiaoZhangGui/Features/Customer/CustomerView.swift")
        // V3.8 重建：Home 使用生产级动效令牌（Reduce Motion 时返回 nil，即静态呈现）。
        // 已批规约变更（V5 Phase 3 第 2 批，2026-12-07）：动效单源由 V38MotionTokens
        // 收编至 V5Motion，断言随之重钉到新单源；RM 显式处理的要求与强度不变。
        XCTAssertTrue(
            home.contains("V5Motion.animation(for:") && home.contains("reduceMotion: reduceMotion"),
            "Home 必须显式处理 Reduce Motion（V5Motion）"
        )
        XCTAssertTrue(drawer.contains("reduceMotion ? .easeOut(duration: 0.16)"))
        // V3.8 重建 R2：Todo 使用生产级动效令牌（Reduce Motion 时返回 nil，即静态呈现）。
        // 已批规约变更（V5 Phase 3 第 3 批，2026-12-07）：动效单源由 V38MotionTokens
        // 收编至 V5Motion，断言随之重钉到新单源；RM 显式处理的要求与强度不变。
        XCTAssertTrue(
            todo.contains("V5Motion.animation(for:") && todo.contains("reduceMotion ? nil : V5Motion.animation"),
            "Todo 必须显式处理 Reduce Motion（V5Motion）"
        )
        // 已批规约变更（V5 Phase 4，2026-12-08）：历史动效层收编至 V5Motion 单源，
        // 两处断言随之重钉——Schedule 临期行展开与 Customer 完成 toast 均取 present 档
        // （damping 0.86 与原 softSpring 一致，response 依已批参数表 0.35 → 0.42）；
        // RM 显式 nil 的要求与断言强度不变。
        XCTAssertTrue(schedule.contains("reduceMotion ? nil : V5Motion.animation(for: .present, reduceMotion: false)"))
        XCTAssertTrue(customer.contains("reduceMotion ? nil : V5Motion.animation(for: .present, reduceMotion: false)"))
    }

    func testCoreRowsKeepAccessibleHitTargetsAndStateLabels() throws {
        let drawer = try source("XiaoZhangGui/Features/Home/V35SideUtilityDrawer.swift")
        let todo = try source("XiaoZhangGui/Features/Todo/TodoView.swift")
        let actionCard = try source("XiaoZhangGui/Features/Assistant/AI/UI/ActionCardView.swift")
        XCTAssertTrue(drawer.contains("frame(minHeight: 44)"))
        XCTAssertTrue(todo.contains("accessibilityLabel(\"删除待办\")"))
        XCTAssertTrue(actionCard.contains("正在保存…"))
        XCTAssertTrue(actionCard.contains("重试保存"))
    }

    func testRapidInteractionGuardsRemainInPlace() throws {
        let todo = try source("XiaoZhangGui/Features/Todo/TodoView.swift")
        let ai = try source("XiaoZhangGui/Features/Assistant/AI/UI/AIConversationViewModel.swift")
        let card = try source("XiaoZhangGui/Features/Assistant/AI/UI/ActionCardView.swift")
        XCTAssertTrue(todo.contains("guard !togglingIDs.contains(pid) else { return }"))
        XCTAssertTrue(ai.contains("if updated.status == .executed"))
        XCTAssertTrue(card.contains("proposal.status != .failed"))
    }
}
