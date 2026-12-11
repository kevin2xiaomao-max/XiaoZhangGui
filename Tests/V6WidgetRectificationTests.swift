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
        // accessory 三形态区段不得引用 todayRevenue（主屏 Medium 保留营业额）。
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
        XCTAssertTrue(live.contains("V6Tokens.brandGreen"),
                      "品牌绿必须走 V6Tokens 单源")
        XCTAssertFalse(live.contains("0x3A/255"),
                       "蓝色冒充品牌绿的旧值不得复活")
    }

    func testWidgetColorsUseV6Tokens() throws {
        let workbench = try source("XiaoZhangGuiWidget/WidgetWorkbench.swift")
        XCTAssertTrue(workbench.contains("V6Tokens.accent"))
        XCTAssertFalse(workbench.contains("Georgia"),
                       "金额字体与首页 Hero 同轨，不用衬线")
    }
}
