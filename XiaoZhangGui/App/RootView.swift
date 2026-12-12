import SwiftUI
import SwiftData
import Speech

// MARK: - V3.7.1 Root Shell（P0-A：纯原生 TabView）
//
// 冻结 IA：首页 / 待办 / 日历 / 经营。使用系统原生 TabView，
// 不再叠加自定义 FloatingTabDock（iOS 27 双 Tab 问题根因）。
// AI 不再是 Tab：xzg://ai / aivoice 深链与首页入口
// 都打开 AIChatView sheet（AI 执行语义不变）。
// 「我的」从首页右上角头像进入（HomeView route=.profile）。

struct RootView: View {
    @State private var tab: AppTab = .home
    @State private var showVoice = false
    @State private var showQuickRecord = false
    @State private var showAI = false
    /// V3.9.1 P1-4:首页 chips 与待办页共享的筛选导航状态。
    @State private var todoNavigation = TodoNavigationState()
    @State private var showAIVoice = false
    /// V6.1 B1 启动层状态机：undecided（首帧 canvas 遮罩，防首页闪现）→
    /// splash（日常开屏 ≤0.9s）/ onboarding（首启介绍 overlay）/ done。
    /// 仅冷启动首帧进入，热启动回前台不重播。
    private enum LaunchPhase { case undecided, splash, onboarding, done }
    @State private var launchPhase: LaunchPhase = .undecided
    @State private var deepLinkArrivedDuringLaunch = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppSettings.self) private var settings
    @Environment(\.modelContext) private var modelContext
    @Environment(ThemeStore.self) private var themeStore
    @Environment(\.scenePhase) private var scenePhase
    @State private var appLock = AppLockManager.shared
    private let canInitializeSpeechRecognizer = SpeechService.canInitializeRecognizer

    var body: some View {
        TabView(selection: $tab) {
            Tab("首页", systemImage: "house.fill", value: AppTab.home) {
                NavigationStack {
                    HomeView(
                        tab: $tab,
                        showVoice: $showVoice,
                        showQuickRecord: $showQuickRecord,
                        showAI: $showAI,
                        showsVoiceButton: canInitializeSpeechRecognizer || UITestMode.isEnabled,
                        todoNavigation: todoNavigation
                    )
                }
                .accessibilityIdentifier(V371AccessibilityID.screenHome)
            }
            .accessibilityIdentifier(V371AccessibilityID.tabHome)
            Tab("待办", systemImage: "checkmark.circle", value: AppTab.todo) {
                NavigationStack {
                    TodoView(todoNavigation: todoNavigation)
                }
                .accessibilityIdentifier(V371AccessibilityID.screenTodo)
            }
            .accessibilityIdentifier(V371AccessibilityID.tabTodo)
            Tab("日历", systemImage: "calendar", value: AppTab.calendar) {
                NavigationStack {
                    ScheduleView()
                }
                .accessibilityIdentifier(V371AccessibilityID.screenCalendar)
            }
            .accessibilityIdentifier(V371AccessibilityID.tabCalendar)
            Tab("经营", systemImage: "chart.bar.fill", value: AppTab.business) {
                NavigationStack {
                    PerformanceView()
                }
                .accessibilityIdentifier(V371AccessibilityID.screenBusiness)
            }
            .accessibilityIdentifier(V371AccessibilityID.tabBusiness)
        }
        .tint(tabBarTint)
        // 开屏淡出时首页轻微上浮衔接（Reduce Motion 不位移）。
        .offset(y: launchPhase == .splash && !reduceMotion ? 8 : 0)
        .animation(.easeOut(duration: LaunchExperienceGate.dailySplashFadeDuration),
                   value: launchPhase == .splash)
        .onChange(of: tab) { _, _ in
            // V5 Phase 3 第 1 批：Tab 切换触感统一走 Haptic 单源——点击、
            // 深链与程序化切换同路径（Haptic 唯一定义点在 FloatingDock.swift）。
            Haptic.selection()
        }
        .overlay { launchOverlay }
        .overlay { AppLockOverlay(manager: appLock) }
        .onChange(of: scenePhase) { _, phase in
            appLock.scenePhaseChanged(phase, enabled: settings.faceIDLockEnabled, isUITestMode: UITestMode.isEnabled)
        }
        .onOpenURL(perform: handleDeepLink)
        .onReceive(NotificationCenter.default.publisher(for: .xzgShortcutRoute)) { note in
            if let url = note.object as? URL { handleDeepLink(url) }
        }
        .sheet(isPresented: $showQuickRecord) {
            QuickRecordSheet()
        }
        .sheet(isPresented: $showVoice) {
            // 直接使用 App 级主 modelContext：语音数据与主 App 同库，
            // 不再创建重复容器（曾导致 UI 测试模式下内存库隔离、生产回退进演示库）。
            VoiceView(viewModel: VoiceViewModel(context: modelContext))
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showAI) {
            NavigationStack {
                AIChatView(voiceDeepLink: $showAIVoice)
            }
            .toolbar(.hidden, for: .tabBar)
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .onAppear {
            appLock.lockIfEnabled(enabled: settings.faceIDLockEnabled, isUITestMode: UITestMode.isEnabled)
            // V6 毛利 B 案：首次进入写入统计启用日（UI 测试模式不写，
            // 避免污染测试数据口径）；历史记录不回填。
            if !UITestMode.isEnabled {
                settings.ensureGrossMarginEnabledDay()
            }
            // UI 测试专用复位（DEBUG 门，Release 恒 false，见
            // LaunchExperienceOptions）：先清完成标记再做展示决策。
            if LaunchExperienceOptions.shouldResetOnboardingForUITest {
                settings.hasCompletedOnboarding = false
            }
            decideLaunchPhase()
        }
    }

    /// 启动层（在 AppLock 之下，锁定隐私优先）：首帧 canvas 遮罩 →
    /// 首启介绍 overlay（无首页闪现）或日常开屏（可跳过、不阻塞加载）。
    @ViewBuilder
    private var launchOverlay: some View {
        switch launchPhase {
        case .undecided:
            V6Tokens.canvas.ignoresSafeArea()
        case .splash:
            DailyBrandSplashView(
                onSkip: { launchPhase = .done },
                holdForUITest: LaunchExperienceOptions.forceShowSplashForUITest
            )
        case .onboarding:
            LaunchExperienceView {
                settings.hasCompletedOnboarding = true
                launchPhase = .done
            }
        case .done:
            EmptyView()
        }
    }

    private func decideLaunchPhase() {
        guard launchPhase == .undecided else { return }
        if LaunchExperienceGate.shouldPresentOnLaunch(
            hasCompletedOnboarding: settings.hasCompletedOnboarding,
            isUITestMode: UITestMode.isEnabled,
            forceShowForUITest: LaunchExperienceOptions.forceShowForUITest
        ) {
            launchPhase = .onboarding
        } else if !deepLinkArrivedDuringLaunch,
                  LaunchExperienceGate.shouldShowDailySplash(
                    hasCompletedOnboarding: settings.hasCompletedOnboarding,
                    isUITestMode: UITestMode.isEnabled,
                    forceShowForUITest: LaunchExperienceOptions.forceShowSplashForUITest
                  ) {
            launchPhase = .splash
        } else {
            launchPhase = .done
        }
    }

    /// V5 Phase 3 第 1 批（用户裁决 A 案）：底栏 tint 默认走品牌绿单源
    /// （`V5Tokens.accent`，现值 greenInk Light #146B52 / Dark #2FBF71）；
    /// 用户自选 AccentTheme（≠ 出厂默认）时沿用其主题调色板 accent，
    /// 自选覆盖权完整保留。ThemeStore 的存储键与主题档位零改动。
    private var tabBarTint: Color {
        themeStore.accentTheme == .default
            ? V5Tokens.accent
            : themeStore.accentPalette.accent
    }

    private func handleDeepLink(_ url: URL) {
        // V6.1：深链冷启动跳过日常开屏直达目标（首启介绍不跳过）。
        deepLinkArrivedDuringLaunch = true
        if launchPhase == .splash { launchPhase = .done }
        // V3.3 Deep Link 契约（AppDeepLink，可单测）：xzg://voice、
        // xzg://quickrecord（quick 别名）、xzg://ai[?mode=voice]
        guard let route = AppDeepLink.route(url: url) else { return }
        switch route {
        case .voice:
            showVoice = true
        case .quickRecord:
            showQuickRecord = true
        case .ai(let voiceMode):
            // AI 不再是 Tab：以 sheet 呈现；若已在展示则先关闭再重开，保证入口可达
            if showAI {
                showAIVoice = false
                showAI = false
            }
            showAI = true
            showAIVoice = voiceMode
        case .morningBrief:
            // V3.9.2 PR-I:晨报卡固定在首页(趋势卡与 AI 胶囊之间),回首页即见;
            // 不做 RootView 级 Sheet,避免与 HomeView 局部状态形成双数据源。
            tab = .home
        }
    }
}
