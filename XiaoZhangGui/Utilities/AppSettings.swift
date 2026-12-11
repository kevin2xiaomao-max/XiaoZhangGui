import Foundation
import SwiftUI
import Observation

// MARK: - 应用偏好设置（对齐 Android SharedPreferences 字段）

@Observable
final class AppSettings {
    static let shared = AppSettings()

    private let ud: UserDefaults
    /// V3.8 P0-A2：月目标跨进程共享存储（App Group）。
    /// Widget / App Intents 是独立进程，UserDefaults.standard 各自隔离，
    /// 曾导致 Widget 快照按默认目标计算。shared 不可用时（无 App Group 的
    /// 裸测试宿主）回落 legacy 行为，读写语义不变。
    private let sharedDefaults: UserDefaults?

    private static let monthGoalKey = "month_goal"

    var shopName: String {
        didSet { ud.set(shopName, forKey: "shop_name") }
    }
    var ownerName: String {
        didSet { ud.set(ownerName, forKey: "owner_name") }
    }
    var monthGoal: Double {
        didSet {
            // 双写：App Group 供 Widget 进程读取；legacy 继续写，回滚到旧版本不丢设置。
            ud.set(monthGoal, forKey: Self.monthGoalKey)
            sharedDefaults?.set(monthGoal, forKey: Self.monthGoalKey)
        }
    }
    /// system / light / dark
    var themeMode: String {
        didSet { ud.set(themeMode, forKey: "theme_mode") }
    }
    var todoReminderEnabled: Bool {
        didSet { ud.set(todoReminderEnabled, forKey: "todo_reminder") }
    }
    var expiryReminderEnabled: Bool {
        didSet { ud.set(expiryReminderEnabled, forKey: "expiry_reminder") }
    }
    var voiceLanguage: String {
        didSet { ud.set(voiceLanguage, forKey: "voice_language") }
    }
    var avatarEmoji: String {
        didSet { ud.set(avatarEmoji, forKey: "avatar_emoji") }
    }
    var avatarImageData: Data? {
        didSet {
            if let avatarImageData { ud.set(avatarImageData, forKey: "avatar_image_data") }
            else { ud.removeObject(forKey: "avatar_image_data") }
        }
    }
    /// V6 Phase 1 批 2：品牌启动体验（首启介绍）完成标记。
    /// 仅首次启动展示；走完介绍或点「跳过」均置 true，此后不再自动展示。
    /// 设置内的「产品介绍」重看入口不读此标记（随时可重看），重看也不改此值。
    var hasCompletedOnboarding: Bool {
        didSet { ud.set(hasCompletedOnboarding, forKey: "onboarding_completed") }
    }
    /// V6 Phase 3：月度经营支出预算（0 = 未设置）。仅偏好存储，不动 Schema。
    var monthlyExpenseBudget: Double {
        didSet { ud.set(monthlyExpenseBudget, forKey: "monthly_expense_budget") }
    }
    /// V6 Phase 5：Face ID App 锁（默认关闭）。
    var faceIDLockEnabled: Bool {
        didSet { ud.set(faceIDLockEnabled, forKey: "face_id_lock_enabled") }
    }
    /// V6 毛利（B 案）：统计启用日（当日 0 点 epoch，0 = 未启用）。
    /// 历史支出不回填，启用日前记录不纳入毛利口径。
    var grossMarginEnabledDayEpoch: Double {
        didSet { ud.set(grossMarginEnabledDayEpoch, forKey: "gross_margin_enabled_day") }
    }
    var grossMarginEnabledDay: Date? {
        grossMarginEnabledDayEpoch > 0
            ? Date(timeIntervalSince1970: grossMarginEnabledDayEpoch) : nil
    }
    /// 首次启用时写入启用日（幂等，已启用不改）。
    @discardableResult
    func ensureGrossMarginEnabledDay(now: Date = Date(),
                                     calendar: Calendar = .current) -> Date {
        if let existing = grossMarginEnabledDay { return existing }
        let day = calendar.startOfDay(for: now)
        grossMarginEnabledDayEpoch = day.timeIntervalSince1970
        return day
    }
    /// 备份恢复时采用更早的启用日（换机不丢统计起点）。
    func adoptGrossMarginEnabledDay(_ day: Date, calendar: Calendar = .current) {
        let candidate = calendar.startOfDay(for: day)
        if let existing = grossMarginEnabledDay, existing <= candidate { return }
        grossMarginEnabledDayEpoch = candidate.timeIntervalSince1970
    }
    // P1-4：旧 appThemeName（app_theme_name）属性已删除。
    // 主题唯一入口是 ThemeStore；旧 key 的一次性迁移在 ThemeStore.init 完成（T26）。

    init(legacy: UserDefaults = .standard, shared: UserDefaults? = XZGShared.sharedDefaults) {
        ud = legacy
        sharedDefaults = shared
        shopName = ud.string(forKey: "shop_name") ?? "天福便利店"
        ownerName = ud.string(forKey: "owner_name") ?? "掌柜"
        monthGoal = Self.loadMonthGoal(legacy: ud, shared: shared)
        themeMode = ud.string(forKey: "theme_mode") ?? "system"
        todoReminderEnabled = ud.object(forKey: "todo_reminder") as? Bool ?? true
        expiryReminderEnabled = ud.object(forKey: "expiry_reminder") as? Bool ?? true
        voiceLanguage = ud.string(forKey: "voice_language") ?? "普通话"
        avatarEmoji = ud.string(forKey: "avatar_emoji") ?? "👨🏻‍💼"
        avatarImageData = ud.data(forKey: "avatar_image_data")
        hasCompletedOnboarding = ud.object(forKey: "onboarding_completed") as? Bool ?? false
        monthlyExpenseBudget = ud.object(forKey: "monthly_expense_budget") as? Double ?? 0
        faceIDLockEnabled = ud.object(forKey: "face_id_lock_enabled") as? Bool ?? false
        grossMarginEnabledDayEpoch = ud.object(forKey: "gross_margin_enabled_day") as? Double ?? 0
    }

    /// 月目标读取顺序（V3.8 P0-A2）：
    /// 1) App Group 已有值 → 直接用（主 App 与 Widget 的共同事实源）；
    /// 2) 仅 legacy 有值 → 一次性迁移补写 App Group，**不清除、不覆盖 legacy**；
    /// 3) 都没有 → 默认 120000（不落盘，保持「未设置」语义）。
    private static func loadMonthGoal(legacy: UserDefaults, shared: UserDefaults?) -> Double {
        if let sharedValue = shared?.object(forKey: monthGoalKey) as? Double {
            return sharedValue
        }
        if let legacyValue = legacy.object(forKey: monthGoalKey) as? Double {
            shared?.set(legacyValue, forKey: monthGoalKey)
            return legacyValue
        }
        return 120000.0
    }

    var colorScheme: ColorScheme? {
        switch themeMode {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    var themeModeLabel: String {
        switch themeMode {
        case "light": return "浅色"
        case "dark": return "深色"
        default: return "跟随系统"
        }
    }
}
