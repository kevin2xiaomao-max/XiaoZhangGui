import SwiftUI

/// V5 全 App 唯一 Spring 参数表（Phase 3 第 0 批地基，2026-12-07 用户批准）。
///
/// 落位 Phase 1 方案 §2.5：页面禁止散写 `Animation.spring` 字面参数，
/// 一切弹簧经本表按语义取用；Reduce Motion 行为随档位在本表内收敛，
/// 调用方把环境值 `accessibilityReduceMotion` 传入即可，不再各自解析。
///
/// 六档值（response / dampingFraction，出自 §2.5 参数表原样落位；
/// `selection` 为 Phase 4 补入的 Spec §3 定案值，见下）：
/// - `press`   0.32 / 0.72 —— 按钮按压形变与回弹（带轻微过冲）。
/// - `toggle`  0.38 / 0.82 —— Tabs 选中态过渡、密度切换。
/// - `present` 0.42 / 0.86 —— Dialog / Sheet 展开收起。
/// - `settle`  0.45 / 0.90 —— 列表沉降、卡片落位（近临界阻尼，禁止弹跳）。
/// - `micro`   0.28 / 0.78 —— 徽标、印章等小元素出现。
/// - `selection` 0.35 / 1.0 —— 日历选中环（Spec §3 定案：无过冲；Phase 4 收编
///   `V38ScheduleStyle.selectionAnimation` 的原值，逐值一致、仅换源）。
///
/// 纪律（沿 §2.5）：过冲（dampingFraction < 0.8）只许 `press` / `micro` 两类
/// 纯触感/装饰语义；承载数据变化的动画一律近临界阻尼，禁止弹跳。
///
/// `press` 阻尼定版（Phase 4，2026-12-08）：维持参数表 0.72。Phase 2 实验室
/// L2 的 0.62 是实验室场景的实测默认值、非生产裁决；无真机手感证据推翻
/// 已批参数表，故不改值。真机手感复核仍为 NOT RUN，若日后真机复核推翻，
/// 另行单独定版。
///
/// 与既有 `V38MotionTokens` 的关系：其 press / expand / contentChange 三意图
/// 已由本表收编（expand → `present`，contentChange → 按场景取 `toggle` / `settle`），
/// 生产引用已清零（Phase 3 各批 + Phase 4 收尾），该类型仅作历史库与其单测保留。
enum V5Motion {

    /// 动效语义。六档覆盖全部接入点：按压 / 切换 / 呈现 / 沉降 / 微元素 / 选中环。
    enum Kind: Equatable, Hashable, CaseIterable {
        case press
        case toggle
        case present
        case settle
        case micro
        case selection
    }

    /// 可断言的参数值（`Animation` 本身不可 Equatable，故用此值类型承载单测断言）。
    struct Spec: Equatable {
        let response: Double
        let dampingFraction: Double
    }

    /// 六档参数表（Phase 1 方案 §2.5 初始值 + `selection` 的 Spec §3 定案值）。
    static func spec(for kind: Kind) -> Spec {
        switch kind {
        case .press:   return Spec(response: 0.32, dampingFraction: 0.72)
        case .toggle:  return Spec(response: 0.38, dampingFraction: 0.82)
        case .present: return Spec(response: 0.42, dampingFraction: 0.86)
        case .settle:  return Spec(response: 0.45, dampingFraction: 0.90)
        case .micro:   return Spec(response: 0.28, dampingFraction: 0.78)
        case .selection: return Spec(response: 0.35, dampingFraction: 1.0)
        }
    }

    /// 短淡变 token（非弹簧）：承接 V32Motion.quick / V371.Motion.fast 的
    /// `easeOut(0.18)`，逐值一致、仅换源（Phase 4 历史层收编）。fade 语义在
    /// V32 决策表中 RM 两态同值（短淡入本身即其 RM 降级形态），故本 token
    /// 不分 RM 档；调用方原有的 `reduceMotion ? nil :` 包装保持原样。
    static let fade: Animation = .easeOut(duration: 0.18)

    /// 由语义 + Reduce Motion 构造 `Animation`；返回 `nil` 表示静态呈现终态
    /// （调用方 `withAnimation(nil)`，沿用 V4.0「RM 时动画参数显式 nil」纪律）。
    ///
    /// Reduce Motion 行为（§2.5）：`press` 无缩放无过冲、≤0.1s 淡变；
    /// `micro` 淡入（同取 0.1s）；`toggle` 直接切换、`present` 系统默认呈现、
    /// `settle` 瞬时落位、`selection` 直接呈现终态——四者均返回 `nil`
    /// （`selection` 的 RM=nil 与原 `V38ScheduleStyle.selectionAnimation` 一致）。
    static func animation(for kind: Kind, reduceMotion: Bool) -> Animation? {
        if reduceMotion {
            switch kind {
            case .press, .micro:
                return .easeInOut(duration: 0.1)
            case .toggle, .present, .settle, .selection:
                return nil
            }
        }
        let spec = spec(for: kind)
        return .spring(response: spec.response, dampingFraction: spec.dampingFraction)
    }
}
