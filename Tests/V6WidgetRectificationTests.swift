import XCTest
@testable import XiaoZhangGui

/// V6 锁屏/小组件整改契约：隐私红线与 V6Tokens 单源（源码审计）。
final class V6WidgetRectificationTests: XCTestCase {
    private func source(_ relative: String) throws -> String {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(contentsOf: root.appendingPathComponent(relative), encoding: .utf8)
    }

    func testLockScreenAccessoriesDoNotShowRevenue() throws {
        let widget = try source("XiaoZhangGuiWidget/TodayStatsWidget.swift")
        // accessory 三形态区段不得引用 todayRevenue（Medium 亦已按 D-2 隐藏）。
        let inline = try XCTUnwrap(widget.range(of: "private struct InlineView"))
        let lockSection = String(widget[inline.lowerBound...])
        XCTAssertFalse(lockSection.contains("todayRevenue"),
                       "锁屏 accessory 不得显示营业额（隐私红线）")
        XCTAssertFalse(lockSection.contains("nextTodoTitle"),
                       "锁屏 accessory 不得显示待办标题（可能含客户地址）")
    }

    func testLiveActivityDoesNotShowTodoTitle() throws {
        let live = try source("XiaoZhangGuiWidget/BusinessLiveActivityWidget.swift")
        XCTAssertFalse(live.contains("Text(state.nextTodoTitle)"),
                       "Live Activity 锁屏不得显示待办标题")
        XCTAssertFalse(live.contains("下一件：\\(todo)"),
                       "灵动岛不得显示待办标题")
        XCTAssertTrue(live.contains("V6Tokens.accentOnDark"),
                      "LA accent 必须走 V6Tokens 单源（恒深色面值）")
        XCTAssertFalse(live.contains("brandGreen"),
                       "brandGreen 退出 LA 主体（V6.1）")
        XCTAssertFalse(live.contains("heroBackground"),
                       "LA 深墨绿底已中性化（D-1/D-3）")
        XCTAssertTrue(live.contains(".keylineTint(.white.opacity(0.35))"),
                      "灵动岛 keyline 中性（D-3）")
        XCTAssertFalse(live.contains("0x3A/255"),
                       "蓝色冒充品牌绿的旧值不得复活")
    }

    func testWidgetColorsUseV6Tokens() throws {
        let workbench = try source("XiaoZhangGuiWidget/WidgetWorkbench.swift")
        XCTAssertTrue(workbench.contains("V6Tokens.accent"))
        XCTAssertFalse(workbench.contains("Georgia"),
                       "数字字体与首页 Hero 同轨，不用衬线")
        // D-2：Medium 不显示营业额（左列计数 + 下一件事时间）。
        XCTAssertFalse(workbench.contains("todayRevenue"),
                       "Medium 默认隐藏营业额（D-2 隐私口径）")
        XCTAssertFalse(workbench.contains("formatRevenue"),
                       "Medium 不得格式化营业额（D-2）")
        XCTAssertTrue(workbench.contains("今日待办"), "Medium 左列为今日计数")
        XCTAssertTrue(workbench.contains("下一件事"), "Medium 显示下一件事时间")
        XCTAssertTrue(workbench.contains("frame(width: 32, height: 32)"),
                      "勾选命中区 ≥32pt（V61-008）")
        XCTAssertFalse(workbench.contains("Color.orange"),
                       "逾期色走 warningInk 令牌（V61-009）")
    }
}
