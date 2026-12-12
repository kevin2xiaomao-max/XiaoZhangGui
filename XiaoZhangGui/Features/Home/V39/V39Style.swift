import SwiftUI

// MARK: - V3.9 首页样式（V6.1 B3 收敛）
//
// V61-060：香槟金/夜蓝/画布渐变/Hero 渐变/涨跌与来源色转发已删除
//（删除前实查零生产消费；中性主体 + accent 口径见 V6Tokens）。
// 仅保留进度夹取纯函数与画布入口别名。

enum V39Style {
    /// 进度比例统一夹取 [0,1]（纯函数，单测锁定口径）。
    static func clampedProgress(numerator: Double, denominator: Double) -> Double {
        guard denominator > 0 else { return 0 }
        return min(max(numerator / denominator, 0), 1)
    }
}

// MARK: - 页面画布

/// v39Canvas 与 v371Canvas 同源（主题感知：壁纸/自选主题原样生效）。
extension View {
    func v39Canvas() -> some View { v371Canvas() }
}
