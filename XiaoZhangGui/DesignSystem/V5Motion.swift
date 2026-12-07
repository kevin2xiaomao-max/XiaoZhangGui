import SwiftUI

/// V5 全 App 唯一 Spring 参数表（Phase 3 第 0 批地基，2026-12-07 用户批准）。
///
/// 落位 Phase 1 方案 §2.5：页面禁止散写 `Animation.spring` 字面参数，
/// 一切弹簧经本表按语义取用；Reduce Motion 行为随档位在本表内收敛，
/// 调用方把环境值 `accessibilityReduceMotion` 传入即可，不再各自解析。
///
/// 五档初始值（response / dampingFraction，出自 §2.5 参数表，本批原样落位、
/// 不做校准；校准只许在实验室/真机手感复核后单独定版）：
/// - `press`   0.32 / 0.72 —— 按钮按压形变与回弹（带轻微过冲）。
/// - `toggle`  0.38 / 0.82 —— Tabs 选中态过渡、密度切换。
/// - `present` 0.42 / 0.86 —— Dialog / Sheet 展开收起。
/// - `settle`  0.45 / 0.90 —— 列表沉降、卡片落位（近临界阻尼，禁止弹跳）。
/// - `micro`   0.28 / 0.78 —— 徽标、印章等小元素出现。
///
/// 纪律（沿 §2.5）：过冲（dampingFraction < 0.8）只许 `press` / `micro` 两类
/// 纯触感/装饰语义；承载数据变化的动画一律近临界阻尼，禁止弹跳。
///
/// 与既有 `V38MotionTokens` 的关系：其 press / expand / contentChange 三意图
/// 由本表收编（expand → `present`，contentChange → 按场景取 `toggle` / `settle`）；
/// `V38MotionTokens` 本批不改动，既有引用保持原行为，随页面批次逐点迁移到本表。
///
/// 已知待定版差异（不在本批处理）：Phase 2 实验室 L2 的按钮实测默认值为
/// response 0.32 / damping 0.62，与本表 `press` 档 damping 0.72 有出入；
/// 以何为准按规划留待 Phase 4 首批前以真机手感复核定版，模拟器数值不算数。
enum V5Motion {

    /// 动效语义。五档覆盖全部接入点：按压 / 切换 / 呈现 / 沉降 / 微元素。
    enum Kind: Equatable, Hashable, CaseIterable {
        case press
        case toggle
        case present
        case settle
        case micro
    }

    /// 可断言的参数值（`Animation` 本身不可 Equatable，故用此值类型承载单测断言）。
    struct Spec: Equatable {
        let response: Double
        let dampingFraction: Double
    }

    /// 五档参数表（Phase 1 方案 §2.5 初始值）。
    static func spec(for kind: Kind) -> Spec {
        switch kind {
        case .press:   return Spec(response: 0.32, dampingFraction: 0.72)
        case .toggle:  return Spec(response: 0.38, dampingFraction: 0.82)
        case .present: return Spec(response: 0.42, dampingFraction: 0.86)
        case .settle:  return Spec(response: 0.45, dampingFraction: 0.90)
        case .micro:   return Spec(response: 0.28, dampingFraction: 0.78)
        }
    }

    /// 由语义 + Reduce Motion 构造 `Animation`；返回 `nil` 表示静态呈现终态
    /// （调用方 `withAnimation(nil)`，沿用 V4.0「RM 时动画参数显式 nil」纪律）。
    ///
    /// Reduce Motion 行为（§2.5）：`press` 无缩放无过冲、≤0.1s 淡变；
    /// `micro` 淡入（同取 0.1s）；`toggle` 直接切换、`present` 系统默认呈现、
    /// `settle` 瞬时落位——三者均返回 `nil`。
    static func animation(for kind: Kind, reduceMotion: Bool) -> Animation? {
        if reduceMotion {
            switch kind {
            case .press, .micro:
                return .easeInOut(duration: 0.1)
            case .toggle, .present, .settle:
                return nil
            }
        }
        let spec = spec(for: kind)
        return .spring(response: spec.response, dampingFraction: spec.dampingFraction)
    }
}
