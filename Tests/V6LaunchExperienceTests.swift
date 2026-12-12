import XCTest
@testable import XiaoZhangGui

/// V6 Phase 1 批 2：品牌启动体验的完成状态持久化与展示决策。
///
/// 覆盖：
/// - `AppSettings.hasCompletedOnboarding` 默认未完成、置位后跨实例持久
///   （UserDefaults key `onboarding_completed`，沿用 AppSettings 存储模式）；
/// - `LaunchExperienceGate.shouldPresentOnLaunch` 决策矩阵：已完成永不
///   自动展示；UI 测试模式默认抑制、显式强制参数放行；生产首启展示；
/// - `LaunchExperienceGate.entranceStyle` 的 Reduce Motion 降级决策。
final class V6LaunchExperienceTests: XCTestCase {

    private let suiteName = "test.xzg.v6.onboarding"

    private func makeDefaults() -> UserDefaults {
        let ud = UserDefaults(suiteName: suiteName)!
        ud.removePersistentDomain(forName: suiteName)
        return ud
    }

    // MARK: 完成状态持久化

    /// 全新安装（无任何已存值）→ 未完成，首启应展示；
    /// 且仅构造设置对象不落盘（保持「未设置」语义，与 monthGoal 同例）。
    func testOnboardingDefaultsToIncomplete() {
        let ud = makeDefaults()
        let settings = AppSettings(legacy: ud, shared: nil)
        XCTAssertFalse(settings.hasCompletedOnboarding)
        XCTAssertNil(ud.object(forKey: "onboarding_completed"))
    }

    /// 置 true → 落盘到既定 key，且新实例读回 true（跨启动持久）。
    func testOnboardingCompletionPersistsAcrossInstances() {
        let ud = makeDefaults()
        AppSettings(legacy: ud, shared: nil).hasCompletedOnboarding = true
        XCTAssertEqual(ud.object(forKey: "onboarding_completed") as? Bool, true)
        let reread = AppSettings(legacy: ud, shared: nil)
        XCTAssertTrue(reread.hasCompletedOnboarding)
    }

    // MARK: 展示决策矩阵

    /// 生产首启未完成 → 展示。
    func testGateShowsForFreshProductionLaunch() {
        XCTAssertTrue(LaunchExperienceGate.shouldPresentOnLaunch(
            hasCompletedOnboarding: false, isUITestMode: false, forceShowForUITest: false))
    }

    /// 已完成 → 任何模式都不再自动展示（强制参数也不越过完成标记）。
    func testGateHidesAfterCompletion() {
        XCTAssertFalse(LaunchExperienceGate.shouldPresentOnLaunch(
            hasCompletedOnboarding: true, isUITestMode: false, forceShowForUITest: false))
        XCTAssertFalse(LaunchExperienceGate.shouldPresentOnLaunch(
            hasCompletedOnboarding: true, isUITestMode: true, forceShowForUITest: true))
    }

    /// UI 测试模式默认抑制（保全存量 UI 测试直达首页），强制参数放行。
    func testGateSuppressesInUITestModeUnlessForced() {
        XCTAssertFalse(LaunchExperienceGate.shouldPresentOnLaunch(
            hasCompletedOnboarding: false, isUITestMode: true, forceShowForUITest: false))
        XCTAssertTrue(LaunchExperienceGate.shouldPresentOnLaunch(
            hasCompletedOnboarding: false, isUITestMode: true, forceShowForUITest: true))
    }

    // MARK: 日常开屏决策（V6.1 D-7）

    /// 已完成首启的生产冷启动 → 播日常开屏；首启未完成 → 不播（不播两遍）。
    func testDailySplashGateMatrix() {
        XCTAssertTrue(LaunchExperienceGate.shouldShowDailySplash(
            hasCompletedOnboarding: true, isUITestMode: false, forceShowForUITest: false))
        XCTAssertFalse(LaunchExperienceGate.shouldShowDailySplash(
            hasCompletedOnboarding: false, isUITestMode: false, forceShowForUITest: false))
        XCTAssertFalse(LaunchExperienceGate.shouldShowDailySplash(
            hasCompletedOnboarding: true, isUITestMode: true, forceShowForUITest: false))
        XCTAssertTrue(LaunchExperienceGate.shouldShowDailySplash(
            hasCompletedOnboarding: true, isUITestMode: true, forceShowForUITest: true))
    }

    /// 日常开屏总时长 ≤0.9s（D-7），淡出包含在总时长内。
    func testDailySplashDurationWithinBudget() {
        XCTAssertLessThanOrEqual(LaunchExperienceGate.dailySplashDuration, 0.9)
        XCTAssertLessThan(LaunchExperienceGate.dailySplashFadeDuration,
                          LaunchExperienceGate.dailySplashDuration)
        XCTAssertEqual(LaunchExperienceGate.reducedMotionFadeDuration, 0.15, accuracy: 0.001)
    }

    // MARK: Reduce Motion 降级决策

    /// Reduce Motion 开启 → 入场降级为短淡入；关闭 → 完整动画。
    func testEntranceStyleRespectsReduceMotion() {
        XCTAssertEqual(LaunchExperienceGate.entranceStyle(reduceMotion: true), .reducedFade)
        XCTAssertEqual(LaunchExperienceGate.entranceStyle(reduceMotion: false), .animated)
    }
}
