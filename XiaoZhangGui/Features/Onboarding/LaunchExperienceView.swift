import SwiftUI

// MARK: - V6 品牌启动体验（App Launch Experience）
//
// 立项依据：V6-PLAN 第四节 10 条硬要求（2026-12-10 修订立项书）。
// 实现纪律：
// - 纯 View 层实现：无 IO、无数据查询、不触碰 SwiftData / Repository /
//   AI 执行链；完成状态只写 AppSettings 的 UserDefaults 标记
//   （`onboarding_completed`，沿用既有设置存储，不新立存储体系）。
// - 冷启动不阻塞：本视图由 RootView 在首帧渲染后以 fullScreenCover 呈现，
//   入场动画在 onAppear（首帧已提交）后才置位启动；动画本身只是
//   View 状态变更，不在启动路径做任何计算或落盘。
// - 视觉只走 V6Tokens 单源，不新立色值；弹簧/时长走 V6Tokens 令牌。
// - Reduce Motion：开启时入场动画降级为短淡入（无缩放/位移），
//   降级决策走 `LaunchExperienceGate.entranceStyle` 纯函数（可单测）。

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

/// 品牌启动体验：品牌页（Logo 动画 + 品牌名 + 标语）+ 四项能力介绍页
/// （待办 / 日历 / 经营 / AI），分页式呈现。
/// - 首启场景：RootView 以 fullScreenCover 呈现，`onFinish` 内落完成标记；
/// - 设置重看：ProfileView 以 sheet 呈现，`onFinish` 仅关闭，不改完成标记。
struct LaunchExperienceView: View {
    /// 走完介绍、点「跳过」或重看时关闭，三种出口统一走此回调。
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = 0
    @State private var brandShown = false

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

    private var entranceStyle: LaunchExperienceGate.EntranceStyle {
        LaunchExperienceGate.entranceStyle(reduceMotion: reduceMotion)
    }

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

                // 底部：页点 + 主按钮
                VStack(spacing: 18) {
                    HStack(spacing: 7) {
                        ForEach(0..<pageCount, id: \.self) { index in
                            Circle()
                                .fill(index == page ? V6Tokens.accent : V6Tokens.ink3)
                                .frame(width: 7, height: 7)
                        }
                    }
                    .accessibilityHidden(true)

                    if isLastPage {
                        Button("开始使用") { onFinish() }
                            .font(V6Tokens.label)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(V6Tokens.primaryButton, in: Capsule(style: .continuous))
                            .accessibilityIdentifier("v6.launch.start")
                    } else {
                        Button("下一页") {
                            withAnimation(V6Tokens.motionQuick) { page += 1 }
                        }
                        .font(V6Tokens.label)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(V6Tokens.primaryButton, in: Capsule(style: .continuous))
                        .accessibilityIdentifier("v6.launch.next")
                    }
                }
                .padding(.horizontal, V6Tokens.Space.pageHero)
                .padding(.bottom, 28)
            }
        }
        // 注意：根容器不得设 accessibilityIdentifier——SwiftUI 中祖先容器的
        // identifier 会向下覆盖子元素自设的 identifier（CI run 48450413544
        // 的 AX 快照实证：跳过/下一页按钮被覆写为根 identifier 导致 UI 测试
        // 找不到按钮）。识别锚点只设在品牌页/能力页/各按钮自身。
        .onAppear {
            // 首帧已提交后才启动入场动画，不阻塞冷启动路径。
            switch entranceStyle {
            case .animated:
                withAnimation(V6Tokens.motionPanel) { brandShown = true }
            case .reducedFade:
                withAnimation(.easeOut(duration: V6Tokens.Duration.reduceMotionFade)) { brandShown = true }
            }
        }
    }

    // MARK: 品牌页（Logo 动画 + 品牌名称 + 标语）

    private var brandPage: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: V6Tokens.Radius.panel, style: .continuous)
                    .fill(V6Tokens.heroBackground)
                    .frame(width: 104, height: 104)
                    .shadow(color: V6Tokens.panelShadowColor,
                            radius: V6Tokens.panelShadowRadius,
                            y: V6Tokens.panelShadowY)
                Image(systemName: "storefront.fill")
                    .font(.system(size: 46, weight: .semibold))
                    .foregroundStyle(V6Tokens.heroInk)
            }
            // Reduce Motion 时不缩放，仅淡入（降级决策见 entranceStyle）。
            .scaleEffect(entranceStyle == .animated && !brandShown ? 0.86 : 1)
            .opacity(brandShown ? 1 : 0)

            VStack(spacing: 8) {
                Text("你的小掌柜")
                    .font(V6Tokens.largeTitle)
                    .foregroundStyle(V6Tokens.ink)
                Text("轻量经营助手")
                    .font(V6Tokens.subline)
                    .foregroundStyle(V6Tokens.ink2)
            }
            .opacity(brandShown ? 1 : 0)
            .offset(y: entranceStyle == .animated && !brandShown ? 10 : 0)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, V6Tokens.Space.pageHero)
        .accessibilityIdentifier("v6.launch.brand")
    }

    // MARK: 能力介绍页

    private func capabilityPage(_ cap: Capability) -> some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                Circle()
                    .fill(V6Tokens.accentWash)
                    .frame(width: 104, height: 104)
                Image(systemName: cap.icon)
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(V6Tokens.accent)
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
