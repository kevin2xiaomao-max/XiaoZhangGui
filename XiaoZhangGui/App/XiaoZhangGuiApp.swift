import SwiftUI
import SwiftData
import WidgetKit

@main
struct XiaoZhangGuiApp: App {
    /// 仅在 XCTest 单元测试宿主进程中为 true。
    /// 测试宿主渲染空页面并跳过全部启动副作用（持久容器构建、通知授权、
    /// 快照落盘、WidgetCenter、Live Activity），规避预发布版 CI 模拟器
    /// CoreDevice lockdown 停滞时启动期主线程争用导致的测试宿主挂起。
    /// 单元测试各自构建 in-memory ModelContainer，不依赖 App 启动。
    /// XCUITest 会将 XCTest 注入被测 App，因此不能只检查 XCTestCase；
    /// 带 UI 测试启动参数的 AUT 必须继续走真实 RootView 启动路径。
    /// 生产进程中永远为 false，生产启动路径逻辑保持不变。
    private static var isUnitTesting: Bool {
        NSClassFromString("XCTestCase") != nil && !UITestMode.isEnabled
    }

    // P0-2：持久化失败时 container 为 nil 且保留错误原因，
    // 绝不静默回退到可写 in-memory store（避免「假装保存成功、重启数据蒸发」）。
    private let container: ModelContainer?
    private let databaseError: Error?

    @State private var settings = AppSettings.shared
    @State private var demo = DemoMode.shared
    @State private var themeStore = ThemeStore.shared
    @Environment(\.scenePhase) private var scenePhase
    // V5 Phase 4/5 截图验收：无障碍代码路径模拟的回落值（系统实际设置）。
    // 无模拟参数时把系统值原样注入，对生产呈现零影响（见 V5AXSimulationOptions）。
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    init() {
        #if DEBUG
        if V38CaptureTestHost.isEnabled {
            // 隔离动效演示宿主：跳过全部启动副作用（持久容器/种子数据/快照/通知）。
            container = nil
            databaseError = nil
            return
        }
        #endif
        if Self.isUnitTesting {
            // 测试宿主：不构建持久容器、不触发任何真实业务启动工作。
            container = nil
            databaseError = nil
            return
        }
        #if DEBUG
        if UITestMode.isEnabled {
            do {
                let testContainer = try AppDatabase.makeInMemoryContainer()
                UITestSeed.seed(ModelContext(testContainer))
                container = testContainer
                databaseError = nil
            } catch {
                container = nil
                databaseError = error
            }
            return
        }
        #endif
        // V3.3 Lite Payment QR：全屏收款码若在上次异常终止时遗留「亮度提升中」标记，
        // 启动即恢复合理亮度并清标记（正常退出/后台恢复在 PaymentCodeFullScreenView 内处理）。
        PaymentCodeBrightnessGuard.applyStartupRecovery()
        do {
            let resolved = try AppDatabase.makeContainer()
            container = resolved
            databaseError = nil
        } catch {
            container = nil
            databaseError = error
        }
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if V38CaptureTestHost.isEnabled {
                // 仅 XCUITest 以 --v38-capture-demo 启动参数触发的独立演示宿主；
                // 生产启动路径（RootView/TabView）不受影响。
                V38CaptureDemoHost()
            } else {
                productionContent
            }
            #else
            productionContent
            #endif
        }
        .onChange(of: scenePhase) { _, phase in
            guard !Self.isUnitTesting else { return }
            guard phase == .active || phase == .background,
                  let container else { return }
            // V3.8 PR-C：进后台/回前台前先落地 Repository 去抖合并中挂起的刷新，
            // 保证「App 已保存、Widget/Live Activity 长时间旧数据」在切后台瞬间也不可能发生。
            SnapshotSyncManager.flushDebouncedRefresh()
            let contextContainer = UITestMode.isEnabled ? container : (demo.isEnabled ? DemoCatalog.container : container)
            // P1-4：查询失败不覆盖旧快照，Widget / Live Activity 继续显示上次有效数据
            guard let snapshot = SnapshotSyncManager.buildSnapshot(context: ModelContext(contextContainer)) else { return }
            snapshot.save()
            WidgetCenter.shared.reloadAllTimelines()
            if phase == .active {
                LiveActivityManager.startIfNeeded(snapshot: snapshot)
            }
        }
    }

    /// 生产启动内容。V3.8 B 线隔离 PoC 只在 body 外层做 DEBUG 分流，不改动此路径。
    /// 注：Swift 不允许 #if/#else 把单个 if-else 语句链拆成两段（CI build 曾因此失败），
    /// 故将生产链抽为完整的 @ViewBuilder 属性，两分支各自是完整语句。
    /// V5 Phase 2 Release 排除：GlassLab 分支按同一办法置于链外——Release
    /// 配置下实验文件不参与编译（project.yml 的 Release 配置
    /// EXCLUDED_SOURCE_FILE_NAMES），主链内不得引用任何 V5GlassLab 符号。
    @ViewBuilder
    private var productionContent: some View {
        #if DEBUG
        if V5GlassLabLaunchOptions.isGlassLabSession {
            // V5 Phase 2：DEBUG + UI 测试模式下的隔离 GlassLab 光学实验入口
            // （Experiments/V5GlassLab，仅 --glass-lab 启动参数可达）。
            // 生产页、RootView 本体、数据容器路径均不动。
            NavigationStack { V5GlassLabView() }
        } else {
            mainProductionContent
        }
        #else
        mainProductionContent
        #endif
    }

    @ViewBuilder
    private var mainProductionContent: some View {
        if Self.isUnitTesting {
            // 最小测试宿主：无 RootView、无快照、无 Live Activity。
            Color.clear
        } else if V38QALaunchOptions.isMotionLabSession {
            // E·QA：DEBUG + UI 测试模式下的隔离动效演示入口（集成时自 C/E 合并）。
            // Release 下 isMotionLabSession 恒为 false；生产页、RootView 本体、数据容器路径均不动。
            NavigationStack { V38MotionLabView() }
                .preferredColorScheme(V38QALaunchOptions.colorScheme)
                .modifier(V38QAAccessibilityOverrides())
        } else if let container {
            RootView()
                .id(demo.sessionID)
                // UI tests must always use their freshly seeded in-memory store.
                // Demo mode is persisted in UserDefaults and can otherwise leak
                // across launches, replacing UITestSeed with DemoCatalog data.
                .modelContainer(UITestMode.isEnabled ? container : (demo.isEnabled ? DemoCatalog.container : container))
                .environment(settings)
                .environment(themeStore)
                .environment(\.accessibilityReduceTransparency, V5AXSimulationOptions.reduceTransparency ?? systemReduceTransparency)
                .environment(\.accessibilityReduceMotion, V5AXSimulationOptions.reduceMotion ?? systemReduceMotion)
                .tint(V32.brand)
                .preferredColorScheme(V391ScreenshotOptions.colorScheme ?? settings.colorScheme)
                .task {
                    NotificationManager.requestAuthorization()
                    // 首次启动即构建当日快照并尝试创建 Live Activity，
                    // 不依赖 scenePhase 的 onChange
                    let contextContainer = UITestMode.isEnabled ? container : (demo.isEnabled ? DemoCatalog.container : container)
                    // P1-4：只有成功构建完整快照才落盘，失败时保留上一次有效快照
                    if let snapshot = SnapshotSyncManager.buildSnapshot(context: ModelContext(contextContainer)) {
                        snapshot.save()
                        WidgetCenter.shared.reloadAllTimelines()
                        LiveActivityManager.startIfNeeded(snapshot: snapshot)
                    }
                }
        } else {
            // P0-2：存储不可用时显式告知，不伪装成正常 App
            ContentUnavailableView(
                "数据存储暂不可用",
                systemImage: "externaldrive.badge.exclamationmark",
                description: Text(databaseError?.localizedDescription ?? "请重新启动应用")
            )
            .preferredColorScheme(settings.colorScheme)
        }
    }
}
