import SwiftUI

/// V4.0 Fusion 经营页视觉；类型名保留以兼容既有调用与图表。
enum V38PerformanceStyle {
    /// Quiet Atlas：图表强调统一为唯一品牌绿（Native 图表规则）。
    /// V5 Phase 3 第 4 批单源收编至 V5Tokens.accent；V6 Phase 2 批 2 再收编至
    /// `V6Tokens.accent`（品牌绿逐值一致）；
    /// 旧注释「系统蓝」为 84b3189 改值前的残留，随本批一并订正）。
    static var accent: Color { V6Tokens.accent }

    /// Quiet Atlas：经营大数字按 Native 规则（系统字体 500 中等字重 + 等宽），不再用衬线粗体。
    /// 本月营业额：54pt（页面最重点金额；展示型固定，@ScaledMetric 随动为后续项）。
    /// V5 第 4 批字体引用改走 V5Tokens 转发；V6 Phase 2 批 2 收编至 V6Tokens（同值）。
    static let heroAmount: Font = V6Tokens.figure(size: 54).monospacedDigit()
    /// 分类汇总金额：30pt。
    static let summaryAmount: Font = V6Tokens.figure(size: 30).monospacedDigit()
    /// 次级金额（今日 / 期间合计）：20pt。
    static let secondaryAmount: Font = V6Tokens.figure(size: 20).monospacedDigit()
    /// Hero 上方小标签（"本月营业额"）。V3.8 PR-D C3：15 → subheadline 语义缩放。
    static let heroLabel: Font = .subheadline.weight(.semibold)
    /// Chip 文案。V3.8 PR-D C3：14 → subheadline（默认 15pt，+1pt；同组 chip 同步缩放，
    /// 「chip 等高」UI 测试口径不受影响）。
    static let chipLabel: Font = .subheadline.weight(.semibold)
    /// 图表选中读数行文案（V3.8.1 P1-7）。保持固定：读数行有固定 18pt 高度防布局跳动
    /// （V38TrendBarChart，语义缩放在特大字号会截断；随动改造需连读数行一起，见交接说明）。
    static let readoutLabel: Font = .system(size: 13, weight: .semibold)
}
