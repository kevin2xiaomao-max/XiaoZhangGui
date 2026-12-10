import SwiftUI
import UIKit

// MARK: - V6 Phase 5：主屏快捷操作（长按 App 图标）
//
// 动态 ShortcutItems：记一笔 / 语音记账 / 问 AI。触发后经通知中心
// 把既有深链路由交给 RootView（xzg://quickrecord / voice / ai），
// 不新建导航路径。

extension Notification.Name {
    static let xzgShortcutRoute = Notification.Name("xzg.shortcut.route")
}

final class AppShortcutDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        application.shortcutItems = Self.items
        if let item = launchOptions?[.shortcutItem] as? UIApplicationShortcutItem {
            Self.dispatch(item)
            return false
        }
        return true
    }

    func application(
        _ application: UIApplication,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        Self.dispatch(shortcutItem)
        completionHandler(true)
    }

    static var items: [UIApplicationShortcutItem] {
        [
            UIApplicationShortcutItem(
                type: "com.xiaozhanggui.quickrecord",
                localizedTitle: "记一笔",
                localizedSubtitle: "快速记录收入或支出",
                icon: UIApplicationShortcutIcon(systemImageName: "plus.circle.fill")
            ),
            UIApplicationShortcutItem(
                type: "com.xiaozhanggui.voice",
                localizedTitle: "语音记账",
                localizedSubtitle: "说一句话记账",
                icon: UIApplicationShortcutIcon(systemImageName: "mic.fill")
            ),
            UIApplicationShortcutItem(
                type: "com.xiaozhanggui.ai",
                localizedTitle: "问掌柜",
                localizedSubtitle: "打开 AI 助手",
                icon: UIApplicationShortcutIcon(systemImageName: "sparkles")
            )
        ]
    }

    /// 快捷操作类型 → 既有深链 URL（纯函数，可测）。
    static func routeURL(forType type: String) -> URL? {
        switch type {
        case "com.xiaozhanggui.quickrecord": return URL(string: "xzg://quickrecord")
        case "com.xiaozhanggui.voice": return URL(string: "xzg://voice")
        case "com.xiaozhanggui.ai": return URL(string: "xzg://ai")
        default: return nil
        }
    }

    private static func dispatch(_ item: UIApplicationShortcutItem) {
        guard let url = routeURL(forType: item.type) else { return }
        // 冷启动时 RootView 可能尚未订阅，延迟一拍再发。
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            NotificationCenter.default.post(name: .xzgShortcutRoute, object: url)
        }
    }
}
