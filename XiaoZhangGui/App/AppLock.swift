import Foundation
import LocalAuthentication
import SwiftUI

// MARK: - V6 Phase 5：Face ID App 锁
//
// 默认关闭，用户在「我的」开启后：冷启动与切后台后回前台需生物识别
// （deviceOwnerAuthentication，含设备密码回退）。UI 测试模式恒不锁定，
// 避免自动化被系统弹窗阻断。认证失败保持锁定，可重试。

@Observable
final class AppLockManager {
    static let shared = AppLockManager()

    private(set) var isLocked = false
    private var backgroundedAt: Date?

    /// 是否应在当前环境启用锁定（纯函数，可测）。
    static func shouldLock(enabled: Bool, isUITestMode: Bool) -> Bool {
        enabled && !isUITestMode
    }

    func lockIfEnabled(enabled: Bool, isUITestMode: Bool) {
        if Self.shouldLock(enabled: enabled, isUITestMode: isUITestMode) {
            isLocked = true
        }
    }

    func scenePhaseChanged(_ phase: ScenePhase, enabled: Bool, isUITestMode: Bool) {
        switch phase {
        case .background:
            backgroundedAt = Date()
        case .active:
            if let backgroundedAt, Date().timeIntervalSince(backgroundedAt) > 60 {
                lockIfEnabled(enabled: enabled, isUITestMode: isUITestMode)
            }
            backgroundedAt = nil
        default:
            break
        }
    }

    @MainActor
    func authenticate() async {
        guard isLocked else { return }
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            // 设备未设置密码/生物识别不可用时不锁死用户，直接放行。
            isLocked = false
            return
        }
        do {
            let ok = try await context.evaluatePolicy(
                .deviceOwnerAuthentication,
                localizedReason: "解锁你的小掌柜，查看经营数据"
            )
            if ok { isLocked = false }
        } catch {
            // 保持锁定，等待用户重试。
        }
    }
}

struct AppLockOverlay: View {
    @Bindable var manager: AppLockManager

    var body: some View {
        if manager.isLocked {
            ZStack {
                V6Tokens.canvas.ignoresSafeArea()
                VStack(spacing: 18) {
                    Image(systemName: "faceid")
                        .font(.system(size: 52, weight: .light))
                        .foregroundStyle(V6Tokens.accent)
                        .accessibilityHidden(true)
                    Text("你的小掌柜已锁定")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(V6Tokens.ink)
                    Button("使用 Face ID 解锁") {
                        Task { await manager.authenticate() }
                    }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 26)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(V6Tokens.primaryButton))
                    .accessibilityIdentifier("v6.applock.unlock")
                }
                .padding(24)
            }
            .task { await manager.authenticate() }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("v6.applock.overlay")
        }
    }
}
