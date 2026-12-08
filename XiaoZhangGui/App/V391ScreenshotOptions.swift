import SwiftUI

// MARK: - V3.9.1 P2-E / 截图验收 · UI 测试专用外观覆盖
//
// 仅 DEBUG + UI 测试模式(--ui-testing)下生效,生产启动恒为 nil:
// - v391-force-dark:截图用深色外观(不写 UserDefaults,不污染后续测试与真实设置)。
// - v391-force-light:截图用浅色外观。
// 背景:Xcode 27 harness 下 XCUIDevice.appearance 不传导到 App 渲染(前科),
// 故深色截图必须走生产主题路径(preferredColorScheme),本覆盖即走该路径。

enum V391ScreenshotOptions {
    static var colorScheme: ColorScheme? {
        #if DEBUG
        guard UITestMode.isEnabled else { return nil }
        let args = ProcessInfo.processInfo.arguments
        if args.contains("v391-force-dark") { return .dark }
        if args.contains("v391-force-light") { return .light }
        return nil
        #else
        return nil
        #endif
    }
}

// MARK: - V5 Phase 4/5 · 无障碍代码路径模拟（截图验收专用）
//
// 与上方外观覆盖同一机制（DEBUG + UI 测试模式启动参数，生产启动恒为 nil）：
// - `v5-sim-reduce-transparency`：把 SwiftUI 环境 `accessibilityReduceTransparency`
//   在根视图注入为 true，使 V5GlassSurface / V38HomeGlassSurface 走 RT 实色档。
// - `v5-sim-reduce-motion`：同理注入 `accessibilityReduceMotion` = true，
//   使各页 V5Motion 的 RM 分支与 `reduceMotion ? nil :` 包装走静态终态。
// 口径（规划 §3.3）：此为「代码路径模拟，非系统级开启」；系统级开启的真实
// 观感属真机验收清单（§4.3），不在模拟器口径内宣称。
enum V5AXSimulationOptions {
    static var reduceTransparency: Bool? {
        #if DEBUG
        guard UITestMode.isEnabled else { return nil }
        return ProcessInfo.processInfo.arguments.contains("v5-sim-reduce-transparency") ? true : nil
        #else
        return nil
        #endif
    }

    static var reduceMotion: Bool? {
        #if DEBUG
        guard UITestMode.isEnabled else { return nil }
        return ProcessInfo.processInfo.arguments.contains("v5-sim-reduce-motion") ? true : nil
        #else
        return nil
        #endif
    }
}
