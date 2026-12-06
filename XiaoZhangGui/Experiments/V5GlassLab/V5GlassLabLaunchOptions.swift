import SwiftUI

/// V5 Phase 2 · GlassLab 隔离实验入口的启动参数 —— 实验代码，禁止生产引用。
///
/// 全部只在 DEBUG + UI 测试模式下生效；Release 构建中 `isGlassLabSession`
/// 恒为 false，生产启动路径、生产页面、RootView 本体均不受影响
/// （与 V38MotionLab 的 `V38QALaunchOptions` 同一隔离机制、同一足迹）。
///
/// 启动参数（XCUITest 用 `--` 前缀形式；`xcrun simctl launch` 直启用无横线
/// 别名，避免宿主对 `--` 参数的解析歧义，与既有实验入口同约定）：
/// - `--glass-lab`：以 GlassLab 实验页替代 RootView 作为 App 根视图
///   （分支位于 `XiaoZhangGuiApp.productionContent`，与 MotionLab 分支同级）。
/// - `--glass-lab-scheme light|dark`：实验页初始外观（不传则跟随系统；
///   实验页内另有外观切换控件，深/浅对比不依赖重启）。
///
/// Release 排除（Phase 2 独立提交落地）：V3.8 先例只有运行时门控、
/// 没有编译排除；本实验室改用 project.yml 的 Release 配置
/// EXCLUDED_SOURCE_FILE_NAMES 按文件名排除全部 V5GlassLab*.swift 与
/// V5GlassLabShaders.metal（Debug 不受影响，UI 测试管线照常），且
/// App 入口的 GlassLab 分支已按本文件注明的「完整语句」办法移到
/// #if DEBUG 的链外包装中，Release 编译不引用任何实验室符号。
/// 是否真排除以 CI 的 Release 归档 grep 为准（口径见实验室笔记）；
/// 若 grep 仍命中，退路为独立实验 target（Phase 2 出口评审裁决）。
enum V5GlassLabLaunchOptions {
    private static var args: [String] { ProcessInfo.processInfo.arguments }

    private static func has(_ dashed: String, _ plain: String) -> Bool {
        let a = args
        return a.contains(dashed) || a.contains(plain)
    }

    static var isGlassLabSession: Bool {
        #if DEBUG
        let a = args
        guard a.contains("--ui-testing") || a.contains("ui-testing") else { return false }
        return has("--glass-lab", "glass-lab")
        #else
        return false
        #endif
    }

    static var initialColorScheme: ColorScheme? {
        #if DEBUG
        let a = args
        for flag in ["--glass-lab-scheme", "glass-lab-scheme"] {
            if let i = a.firstIndex(of: flag), a.indices.contains(i + 1) {
                switch a[i + 1].lowercased() {
                case "dark": return .dark
                case "light": return .light
                default: break
                }
            }
        }
        #endif
        return nil
    }
}
