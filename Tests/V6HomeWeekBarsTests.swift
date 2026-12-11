import XCTest
@testable import XiaoZhangGui

/// V6 首页重建批 A 契约测试：周胶囊柱归一化与金额/星期文案纯函数。
/// 组件为数据注入式、无业务逻辑；营业额口径仍由 HomeAggregates 锁定。
final class V6HomeWeekBarsTests: XCTestCase {

    func testNormalizedHeightsPeakFillsMax() {
        let heights = WeekBarLayout.normalizedHeights(values: [0, 50, 100],
                                                      maxHeight: 64, minHeight: 8)
        XCTAssertEqual(heights.count, 3)
        XCTAssertEqual(heights[0], 8, accuracy: 0.001)
        XCTAssertEqual(heights[1], 36, accuracy: 0.001)
        XCTAssertEqual(heights[2], 64, accuracy: 0.001)
    }

    func testNormalizedHeightsAllZeroKeepsMinHeight() {
        let heights = WeekBarLayout.normalizedHeights(values: [0, 0, 0])
        XCTAssertEqual(heights, [8, 8, 8])
    }

    func testNormalizedHeightsEmptyAndNegativeSafe() {
        XCTAssertTrue(WeekBarLayout.normalizedHeights(values: []).isEmpty)
        let heights = WeekBarLayout.normalizedHeights(values: [-10, 10],
                                                      maxHeight: 64, minHeight: 8)
        XCTAssertEqual(heights[0], 8, accuracy: 0.001)
        XCTAssertEqual(heights[1], 64, accuracy: 0.001)
    }

    func testCompactAmountFormatting() {
        XCTAssertEqual(WeekCapsuleBars.compactAmount(0), "0")
        XCTAssertEqual(WeekCapsuleBars.compactAmount(12480), "1.2万")
        XCTAssertEqual(WeekCapsuleBars.compactAmount(9999), "9999")
    }

    func testWeekdayLabelMapping() {
        // 2026-12-11 为星期五（Calendar weekday = 6）。
        var components = DateComponents()
        components.year = 2026
        components.month = 12
        components.day = 11
        components.hour = 12
        let date = Calendar.current.date(from: components)!
        XCTAssertEqual(DateStrip.weekdayLabel(date), "五")
    }
}
