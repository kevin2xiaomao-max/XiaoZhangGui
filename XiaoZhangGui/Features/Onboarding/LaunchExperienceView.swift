import SwiftUI

// MARK: - 品牌启动体验（App Launch Experience）
//
// 三层区分（V6.1 B1，V61-023…029，D-7/D-8）：
// 1. 静态 Launch Screen（project.yml UILaunchScreen：LaunchBackground
//    双模底色 + BrandMark 静态图）——系统在进程启动前展示，**不能播
//    动画**，职责仅防冷启动白/黑闪，与品牌动画层同底色同构图衔接；
// 2. 品牌动画层（本文件 DailyBrandSplashView 日常开屏 ≤0.9s 可点按
//    跳过 + LaunchExperienceView 首启介绍共用标识入场不播两遍）；
// 3. 数据初始化（App init / ModelContainer）不被动画阻塞，动画只是
//    View 状态变更，首页在动画层下照常渲染加载。
//
// 纪律：纯 View 层，无 IO/数据查询，不触 SwiftData/Repository/AI 链；
// 完成状态只写 AppSettings 标记（onboarding_completed，既有存储）；
// 标识取 App 图标图形（BrandMark 资产，由 AppIcon 图形抠图，D-7）；
// 首启主按钮 ink 实心不用绿（D-8）；Reduce Motion 静态短淡入。

/// 启动体验的展示与降级决策（纯函数，可单测）。
enum LaunchExperienceGate {
    /// 首启自动展示决策：
    /// - 已完成首启介绍 → 不再自动展示（设置内重看走独立入口，不经此门）；
    /// - UI 测试模式默认抑制（保全存量 UI 测试「直达首页」的前提），
    ///   仅显式强制参数放行（见 `LaunchExperienceOptions`）；
    /// - 其余情形（生产首启未完成）→ 展示。
    static func shouldPresentOnLaunch(hasCompletedOnboarding: Bool,
                                      isUITestMode: Bool,
                                      forceShowForUITest: Bool) -> Bool {
        guard !hasCompletedOnboarding else { return false }
        if isUITestMode && !forceShowForUITest { return false }
        return true
    }

    /// 日常开屏（冷启动品牌动画）展示决策：
    /// - 首启未完成 → 不播日常开屏（首启介绍即品牌入场，不播两遍）；
    /// - UI 测试模式默认抑制，仅 `--v61-splash` 强制参数放行（截图采集）；
    /// - 热启动不经此门（RootView 仅冷启动首帧置位，回前台不重播）；
    /// - 深链冷启动由 RootView 在收到深链时立即跳过（直达目标）。
    static func shouldShowDailySplash(hasCompletedOnboarding: Bool,
                                      isUITestMode: Bool,
                                      forceShowForUITest: Bool) -> Bool {
        // UI 测试强制采集（--v61-splash）不受完成标记影响，保截图用例
        // 不依赖跨用例持久状态；生产路径仍要求已完成首启。
        if isUITestMode && forceShowForUITest { return true }
        guard hasCompletedOnboarding else { return false }
        if isUITestMode { return false }
        return true
    }

    /// 日常开屏总时长上限（D-7：≤0.9s，含淡出衔接）。
    static let dailySplashDuration: Double = 0.9
    /// 淡出衔接时长（总时长内最后一段，首页轻微上浮同步）。
    static let dailySplashFadeDuration: Double = 0.2
    /// Reduce Motion 下静态标识淡入时长（随后短暂停留即淡出）。
    static let reducedMotionFadeDuration: Double = 0.15

    /// 入场动画形态：Reduce Motion 开启 → 短淡入；否则完整入场动画。
    enum EntranceStyle: Equatable {
        case animated
        case reducedFade
    }

    static func entranceStyle(reduceMotion: Bool) -> EntranceStyle {
        reduceMotion ? .reducedFade : .animated
    }
}

/// DEBUG + UI 测试模式专用启动参数门（与 V5GlassLabLaunchOptions 同一
/// 隔离机制）：`--v6-onboarding` 在 UI 测试模式下强制展示首启介绍，
/// 供 V6LaunchExperienceUITests 驱动；Release 构建恒为 false，
/// 生产展示决策只由 `AppSettings.hasCompletedOnboarding` 决定。
enum LaunchExperienceOptions {
    static var forceShowForUITest: Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("--ui-testing") || args.contains("ui-testing") else { return false }
        return args.contains("--v6-onboarding") || args.contains("v6-onboarding")
        #else
        return false
        #endif
    }

    /// DEBUG + UI 测试专用：`--v61-splash` 强制展示日常开屏并停留至
    /// 点按跳过（供截图采集稳定取帧；生产时长由 Gate 常量锁定并单测，
    /// 本钩子不改变生产路径）。Release 恒 false。
    static var forceShowSplashForUITest: Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("--ui-testing") || args.contains("ui-testing") else { return false }
        return args.contains("--v61-splash") || args.contains("v61-splash")
        #else
        return false
        #endif
    }

    /// DEBUG + UI 测试模式专用：`--v6-onboarding-reset` 在本次启动时先
    /// 清除首启完成标记。完成标记存于 UserDefaults、跨 UI 测试方法
    /// 持久（同一次 CI 运行内 App 不重装），单靠 `--v6-onboarding`
    /// 无法让每条首启类用例都拿到全新状态（CI run 48471308688 实证：
    /// 先行用例落标记后，走完型用例的品牌页不再出现）。带此参数的
    /// 用例自带复位、不依赖执行顺序。Release 恒 false，生产语义不变
    /// （完成标记在生产中永不被此路径清除）。
    static var shouldResetOnboardingForUITest: Bool {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard args.contains("--ui-testing") || args.contains("ui-testing") else { return false }
        return args.contains("--v6-onboarding-reset") || args.contains("v6-onboarding-reset")
        #else
        return false
        #endif
    }
}

// MARK: - 品牌标识（App 图标图形，D-7）

/// App 图标图形标识（BrandMark 资产：店面雨棚 + 叶子，透明底，
/// 深浅画布均可读）。日常开屏与首启品牌页共用同一标识同构图，
/// 与静态 Launch Screen 的 UIImageName 同源。
struct BrandMarkView: View {
    var width: CGFloat = 132

    var body: some View {
        Image("BrandMark")
            .resizable()
            .scaledToFit()
            .frame(width: width)
            .accessibilityHidden(true)
    }
}

/// 品牌入场编排（日常开屏与首启品牌页共用）：
/// 标识淡入微缩放 0–0.45s → 品牌名字距收拢淡入 0.25–0.6s →
/// 标语淡入 0.45–0.7s。easeOut 曲线禁弹跳；Reduce Motion 静态淡入。
struct BrandEntranceView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var markShown = false
    @State private var nameShown = false
    @State private var sloganShown = false

    var body: some View {
        VStack(spacing: 22) {
            BrandMarkView()
                .scaleEffect(reduceMotion || markShown ? 1 : 0.94)
                .opacity(markShown ? 1 : 0)
            VStack(spacing: 8) {
                Text("你的小掌柜")
                    .font(V6Tokens.largeTitle)
                    .foregroundStyle(V6Tokens.ink)
                    .tracking(nameShown || reduceMotion ? 0 : 6)
                    .opacity(nameShown ? 1 : 0)
                Text("轻量经营助手")
                    .font(V6Tokens.subline)
                    .foregroundStyle(V6Tokens.ink2)
                    .opacity(sloganShown ? 1 : 0)
            }
        }
        .onAppear { play() }
    }

    private func play() {
        if reduceMotion {
            withAnimation(.easeOut(duration: LaunchExperienceGate.reducedMotionFadeDuration)) {
                markShown = true
                nameShown = true
                sloganShown = true
            }
            return
        }
        withAnimation(.easeOut(duration: 0.45)) { markShown = true }
        withAnimation(.easeOut(duration: 0.35).delay(0.25)) { nameShown = true }
        withAnimation(.easeOut(duration: 0.25).delay(0.45)) { sloganShown = true }
    }
}

// MARK: - 日常开屏（冷启动 ≤0.9s，可点按跳过，不阻塞数据加载）

/// 日常冷启动品牌动画层：canvas 底（与静态 Launch Screen 同色）+
/// 品牌入场，0.7s 起整层淡出、0.9s 前移除，首页在其下已渲染。
/// 点按任意处立即跳过；深链由 RootView 调用 onSkip 同路径跳过；
/// 热启动不重播（RootView 状态仅冷启动首帧为真）。
struct DailyBrandSplashView: View {
    let onSkip: () -> Void
    /// UI 测试强制采集时停留至点按（DEBUG 钩子，生产恒 false）。
    var holdForUITest: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fading = false
    @State private var dismissed = false

    var body: some View {
        Button {
            dismiss()
        } label: {
            ZStack {
                V6Tokens.canvas.ignoresSafeArea()
                BrandEntranceView()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(fading ? 0 : 1)
        .accessibilityIdentifier("v61.launch.splash")
        .accessibilityLabel("你的小掌柜，轻点跳过")
        .task {
            guard !holdForUITest else { return }
            let hold = reduceMotion
                ? 0.35
                : LaunchExperienceGate.dailySplashDuration
                    - LaunchExperienceGate.dailySplashFadeDuration
            try? await Task.sleep(for: .seconds(hold))
            guard !Task.isCancelled else { return }
            dismiss()
        }
    }

    private func dismiss() {
        guard !dismissed else { return }
        dismissed = true
        if reduceMotion || holdForUITest {
            onSkip()
            return
        }
        withAnimation(.easeOut(duration: LaunchExperienceGate.dailySplashFadeDuration)) {
            fading = true
        }
        Task {
            try? await Task.sleep(
                for: .seconds(LaunchExperienceGate.dailySplashFadeDuration))
            onSkip()
        }
    }
}

// MARK: - 首启介绍（品牌页 + 四能力）

/// 品牌启动体验：品牌页（标识入场 + 品牌名 + 标语）+ 四项能力介绍页
/// （待办 / 日历 / 经营 / AI），分页式呈现。
/// - 首启场景：RootView 以 overlay 呈现（首帧即盖住首页，无闪现），
///   `onFinish` 内落完成标记；
/// - 设置重看：ProfileView 以 sheet 呈现，`onFinish` 仅关闭，不改完成标记。
struct LaunchExperienceView: View {
    /// 走完介绍、点「跳过」或重看时关闭，三种出口统一走此回调。
    let onFinish: () -> Void

    @State private var page = 0

    private struct Capability: Identifiable {
        let id: String
        let icon: String
        let title: String
        let detail: String
    }

    /// 立项书第四节第 4 条：待办、日历、经营、AI 四项能力介绍。
    private static let capabilities: [Capability] = [
        Capability(id: "todo", icon: "checkmark.circle.fill", title: "待办",
                   detail: "要做的事逐件记清，到期及时提醒，不再漏单。"),
        Capability(id: "calendar", icon: "calendar", title: "日历",
                   detail: "每天的安排一目了然，重要日子提前有数。"),
        Capability(id: "business", icon: "chart.bar.fill", title: "经营",
                   detail: "收入与支出随手记，经营概况随时看。"),
        Capability(id: "ai", icon: "sparkles", title: "AI",
                   detail: "打字、说话、拍照，都能帮你把账记下来。"),
    ]

    /// 总页数 = 品牌页 1 + 能力页 4。
    private var pageCount: Int { Self.capabilities.count + 1 }
    private var isLastPage: Bool { page == pageCount - 1 }

    var body: some View {
        ZStack {
            V6Tokens.canvas.ignoresSafeArea()

            VStack(spacing: 0) {
                // 顶部：跳过（最后一页隐藏，出口统一为「开始使用」）
                HStack {
                    Spacer()
                    if !isLastPage {
                        Button("跳过") { onFinish() }
                            .font(V6Tokens.subline)
                            .foregroundStyle(V6Tokens.ink2)
                            .padding(.horizontal, V6Tokens.Space.pageList)
                            .padding(.vertical, 10)
                            .accessibilityIdentifier("v6.launch.skip")
                    }
                }
                .frame(height: 48)

                TabView(selection: $page) {
                    brandPage.tag(0)
                    ForEach(Array(Self.capabilities.enumerated()), id: \.element.id) { index, cap in
                        capabilityPage(cap).tag(index + 1)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))
                .animation(V6Tokens.motionQuick, value: page)

                // 底部：细长条进度（当前 accent 一处、余 hairline）+ 主按钮
                VStack(spacing: 18) {
                    HStack(spacing: 6) {
                        ForEach(0..<pageCount, id: \.self) { index in
                            Capsule(style: .continuous)
                                .fill(index == page ? V6Tokens.accent : V6Tokens.hairline)
                                .frame(width: index == page ? 22 : 8, height: 4)
                        }
                    }
                    .accessibilityHidden(true)

                    // D-8：首启主按钮 ink 实心不用绿，字色 canvas 成对反白。
                    if isLastPage {
                        Button("开始使用") { onFinish() }
                            .font(V6Tokens.label)
                            .foregroundStyle(V6Tokens.canvas)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(V6Tokens.ink, in: Capsule(style: .continuous))
                            .accessibilityIdentifier("v6.launch.start")
                    } else {
                        Button("下一页") {
                            withAnimation(V6Tokens.motionQuick) { page += 1 }
                        }
                        .font(V6Tokens.label)
                        .foregroundStyle(V6Tokens.canvas)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(V6Tokens.ink, in: Capsule(style: .continuous))
                        .accessibilityIdentifier("v6.launch.next")
                    }
                }
                .padding(.horizontal, V6Tokens.Space.pageHero)
                .padding(.bottom, 28)
            }
        }
        // 注意：根容器不得设 accessibilityIdentifier——SwiftUI 中祖先容器的
        // identifier 会向下覆盖子元素自设的 identifier（CI run 48450413544
        // 的 AX 快照实证）。识别锚点只设在品牌页/能力页/各按钮自身。
    }

    // MARK: 品牌页（与日常开屏共用标识入场，不播两遍）

    private var brandPage: some View {
        VStack(spacing: 22) {
            Spacer()
            BrandEntranceView()
            Spacer()
            Spacer()
        }
        .padding(.horizontal, V6Tokens.Space.pageHero)
        .accessibilityIdentifier("v6.launch.brand")
    }

    // MARK: 能力介绍页（图标中性面 + ink，绿仅页进度一处）

    private func capabilityPage(_ cap: Capability) -> some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(V6Tokens.well)
                    .frame(width: 104, height: 104)
                Image(systemName: cap.icon)
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(V6Tokens.ink)
            }
            VStack(spacing: 8) {
                Text(cap.title)
                    .font(V6Tokens.statement)
                    .foregroundStyle(V6Tokens.ink)
                Text(cap.detail)
                    .font(V6Tokens.subline)
                    .foregroundStyle(V6Tokens.ink2)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            Spacer()
        }
        .padding(.horizontal, V6Tokens.Space.pageHero)
        .accessibilityIdentifier("v6.launch.page.\(cap.id)")
    }
}
