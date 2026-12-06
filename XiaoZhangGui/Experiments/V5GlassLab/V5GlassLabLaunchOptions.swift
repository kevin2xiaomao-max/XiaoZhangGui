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
/// 已知隔离缺口（如实记录，不在本实验内解决）：本机制与 V38MotionLab 先例
/// 相同——实验符号仍会被编译进 Release 产物，只是运行时不可达；
/// 方案 §7.1 提出的「release 归档 grep 不到 V5GlassLab 符号」标准需要
/// project.yml sources excludes 或独立实验 target，属于 Phase 2 出口
/// 评审事项，本实验按主代理指令沿用既有最小足迹机制，不擅自改构建配置。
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
