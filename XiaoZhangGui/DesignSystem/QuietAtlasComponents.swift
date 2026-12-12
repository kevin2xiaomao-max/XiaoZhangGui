import SwiftUI

/// Quiet Atlas 共享组件（V6.1 B3 收敛：QAPanel/QAFigure/QAPassportCard/
/// QASectionHead/QAChip/QARow/qaCanvas 死组件已删除，删除前实查零生产引用；
/// 护照卡藏青/绯红/青渐变随之退场）。仅保留 V6 画布。

// MARK: - 页面画布（暖白/深黑 + 顶部中性雾气，V6.1 D-1）

extension View {
    /// V6 画布：canvas 满铺 + 顶部 330pt 中性雾气渐隐（Light 暖白 / Dark 深黑，V6.1 D-1）。
    func v6Canvas() -> some View {
        background {
            ZStack(alignment: .top) {
                V6Tokens.canvas
                LinearGradient(
                    colors: [V6Tokens.mist.opacity(0.9), V6Tokens.mist.opacity(0)],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 330)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .ignoresSafeArea()
        }
    }
}
