import XCTest
@testable import XiaoZhangGui

/// V6.1 B3 其他页面整改契约（V61-030…071 收官批）。
/// 源码契约钉住：绿收编、死代码删除、重复层删除、备忘删除入口、
/// Small 小组件一处绿、个人中心拆分。视觉证据见 B3 批报告截图索引。
final class V61B3ContractTests: XCTestCase {

    private func source(_ path: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(path), encoding: .utf8)
    }

    func testBrandGreenAndGreenInkDefinitionsRetired() throws {
        for path in [
            "XiaoZhangGui/DesignSystem/V6Tokens.swift",
            "XiaoZhangGui/DesignSystem/V5Tokens.swift",
            "XiaoZhangGui/DesignSystem/V400Tokens.swift",
            "XiaoZhangGui/DesignSystem/V21Color.swift",
        ] {
            let s = try source(path)
            XCTAssertFalse(s.contains("static let brandGreen"), "\(path) brandGreen 定义已退役")
            XCTAssertFalse(s.contains("static var greenInk"), "\(path) greenInk 定义已退役")
            XCTAssertFalse(s.contains("static var greenTint"), "\(path) greenTint 定义已退役")
        }
        let todoStyle = try source("XiaoZhangGui/Features/Todo/V38/V38TodoStyle.swift")
        XCTAssertFalse(todoStyle.contains("static var businessGreen"), "businessGreen 转发已退役")
        let homeStyle = try source("XiaoZhangGui/Features/Home/V38/V38HomeStyle.swift")
        XCTAssertFalse(homeStyle.contains("static var businessGreen"), "businessGreen 转发已退役")
    }

    func testProductionPagesHaveNoBrandGreenOrGreenInk() throws {
        for path in [
            "XiaoZhangGui/Features/Home/V39/MorningBrief.swift",
            "XiaoZhangGui/Features/Performance/V39/MonthlyReport.swift",
            "XiaoZhangGui/Features/Performance/PerformanceView.swift",
            "XiaoZhangGui/Features/Performance/V38/V38ChipSelector.swift",
            "XiaoZhangGui/Features/Assistant/AI/UI/ActionCardView.swift",
            "XiaoZhangGui/Features/Profile/ProfileView.swift",
            "XiaoZhangGui/Features/Customer/CustomerView.swift",
        ] {
            let s = try source(path)
            XCTAssertFalse(s.contains("brandGreen"), "\(path) 不得残留 brandGreen")
            XCTAssertFalse(s.contains("greenInk"), "\(path) 不得残留 greenInk 绿字")
        }
    }

    func testMonthlyReportDeltaNeutralAndChannelNeutral() throws {
        let s = try source("XiaoZhangGui/Features/Performance/V39/MonthlyReport.swift")
        XCTAssertFalse(s.contains("change >= 0 ? V5Tokens"), "月报涨跌不得红绿")
        XCTAssertTrue(s.contains("case .store: return V6Tokens.ink"), "渠道色中性阶")
        XCTAssertTrue(s.contains("case .meituan: return V6Tokens.tertiaryInk"), "渠道色中性阶")
    }

    func testScheduleDuplicateDetailLayerRemoved() throws {
        let s = try source("XiaoZhangGui/Features/Schedule/ScheduleView.swift")
        XCTAssertFalse(s.contains("dayDetailSection"), "当日详情重复层已删除（V61-033）")
        XCTAssertFalse(s.contains("ScheduleDetailItem"), "当日详情行模型已删除")
        XCTAssertTrue(s.contains("timelineSection"), "当日时间为唯一清单之一")
        XCTAssertTrue(s.contains("allDaySection"), "全天事项为唯一清单之一")
    }

    func testMemoDeadAccentAndTrashRemoved() throws {
        let s = try source("XiaoZhangGui/Features/Memo/MemoView.swift")
        XCTAssertFalse(s.contains("func memoAccent"), "memoAccent 死代码已删除（V61-036）")
        XCTAssertTrue(s.contains(".contextMenu"), "删除移入长按菜单（V61-037）")
        XCTAssertTrue(s.contains("confirmationDialog"), "删除确认流程保留")
    }

    func testHomeChipsMergedIntoMatters() throws {
        let s = try source("XiaoZhangGui/Features/Home/HomeView.swift")
        XCTAssertTrue(s.contains("statChipsRow(agg)"), "chips 入口保留")
        // chips 只在事项区内出现一次调用（不再独立成段）。
        XCTAssertEqual(s.components(separatedBy: "statChipsRow(agg)").count - 1, 1,
                       "chips 并入事项区后仅一处调用（V61-031）")
    }

    func testSmallWidgetSingleAccent() throws {
        let s = try source("XiaoZhangGuiWidget/WidgetWorkbench.swift")
        XCTAssertTrue(s.contains(".fill(Color.secondary)"), "Small 品牌圆点中性（每组件一处绿）")
        XCTAssertTrue(s.contains("emphasized ? workbenchAccent"), "Small 唯一绿为问小掌柜图标")
    }

    func testProfileSplitIntoSheetsFile() throws {
        let profile = try source("XiaoZhangGui/Features/Profile/ProfileView.swift")
        let sheets = try source("XiaoZhangGui/Features/Profile/ProfileSheets.swift")
        XCTAssertTrue(profile.contains("struct ProfileView"), "个人中心主文件保留")
        XCTAssertFalse(profile.contains("struct AboutSheet"), "子页已拆出主文件（V61-049）")
        XCTAssertTrue(sheets.contains("struct AboutSheet"), "子页在 ProfileSheets")
        XCTAssertTrue(sheets.contains("struct WallpaperSheet"), "壁纸子页在 ProfileSheets")
        XCTAssertFalse(sheets.contains(".presentationDetents([.medium])"),
                       "拆分后弹层仍须允许展开到 large")
    }

    func testDeadDesignComponentsRemoved() throws {
        let qa = try source("XiaoZhangGui/DesignSystem/QuietAtlasComponents.swift")
        for dead in ["struct QAPassportCard", "struct QASectionHead", "struct QAChip", "struct QARow", "func qaCanvas"] {
            XCTAssertFalse(qa.contains(dead), "QA 死组件不得复活：\(dead)")
        }
        XCTAssertTrue(qa.contains("func v6Canvas"), "V6 画布保留")
    }
}
