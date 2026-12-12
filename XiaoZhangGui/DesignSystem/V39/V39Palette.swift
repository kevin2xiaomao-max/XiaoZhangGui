import SwiftUI

// MARK: - V39Palette（V6.1 B3 收敛）
//
// V61-060：香槟金/夜蓝/Hero 渐变/画布渐变/金色描边等死定义已删除
//（删除前实查零生产消费；日历金 D-9、经营头卡 D-4 已中性化）。
// 仅保留 WCAG 对比度纯函数供单测锁定对比口径。

enum V39Palette {
    // MARK: WCAG 对比度纯函数(供单测锁定 P0-2,颜色值与上方常量一一对应)

    /// sRGB 通道线性化(WCAG 2.x 公式)。
    private static func linearized(_ c: Double) -> Double {
        c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
    }

    /// 两 sRGB 颜色的 WCAG 对比度(1–21);正文/重要按钮须 ≥ 4.5:1(AA)。
    static func wcagContrast(
        _ a: (r: Double, g: Double, b: Double),
        _ b: (r: Double, g: Double, b: Double)
    ) -> Double {
        let lum: ((r: Double, g: Double, b: Double)) -> Double = {
            0.2126 * linearized($0.r) + 0.7152 * linearized($0.g) + 0.0722 * linearized($0.b)
        }
        let l1 = lum(a), l2 = lum(b)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)
    }

}
