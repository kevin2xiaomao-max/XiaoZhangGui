import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers

// MARK: - 我的：个人身份与分组设置（V3.7.1 分组设置页）
//
// 视觉：SectionHeader + GroupSurface + WorkRow + 行内 hairline（V371Divider）。
// 全部正式设置逐项保留：个人资料（店铺信息）、显示模式、外观（主题色）、
// 背景风格、壁纸、语音输入、月营业目标、提醒设置、Demo Mode、数据备份、
// 数据恢复、清理缓存、关于、隐私说明。
// 壁纸 / 主题色 / 背景风格确认是正式产品功能（ThemeStore 全局生效、
// 首页 Hero 与侧边栏均消费 palette，壁纸落盘持久化），非旧 demo，入口全部保留。

struct ProfileView: View {
    // V3.7.1：tab 绑定已删除（全仓确认无使用）；从首页右上角进入，无参构造。
    @Binding var showVoice: Bool
    let showsVoiceButton: Bool

    /// 无参构造保留（首页右上角进入）；需要外部控制时可注入 binding。
    init(showVoice: Binding<Bool> = .constant(false), showsVoiceButton: Bool = false) {
        _showVoice = showVoice
        self.showsVoiceButton = showsVoiceButton
    }

    @Environment(\.modelContext) private var context

    @Bindable private var settings = AppSettings.shared
    @Bindable private var demo = DemoMode.shared
    @Environment(ThemeStore.self) private var themeStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var shopDialog = false
    @State private var goalDialog = false
    @State private var themeDialog = false
    @State private var appearanceSheet = false
    @State private var accentSheet = false
    @State private var backgroundSheet = false
    @State private var wallpaperSheet = false
    @State private var voiceDialog = false
    @State private var showPaymentCodes = false
    @State private var reminderDialog = false
    @State private var aboutDialog = false
    /// V6 Phase 1 批 2：品牌启动体验在设置内重看（不改首启完成标记）。
    @State private var showIntroReplay = false
    @State private var privacyDialog = false
    @State private var clearDialog = false
    @State private var showImporter = false
    @State private var showNotificationDeniedAlert = false
    /// V3.9 PR-G:恢复前预览(条数对比)+ 确认后才落库。
    @State private var pendingRestore: BackupPreview?
    @State private var pendingRestoreData: Data?
    @State private var shareURL: URL?
    @State private var toast: String?

    private var monthlyGoal: Double {
        demo.isEnabled ? DemoCatalog.monthlyGoal : settings.monthGoal
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: V371.Space.section) {
                profileHero
                settingsSection("个性化") { personalRows }
                settingsSection("经营") { businessRows }
                settingsSection("工具") { toolRows }
                demoSection
                settingsSection("安全") {
                    SettingsToggleRow(icon: "faceid", iconColor: V6Tokens.accent,
                                      title: "Face ID 锁定", isOn: $settings.faceIDLockEnabled)
                }
                settingsSection("数据与应用") { dataRows }
                Text("v\(appVersion)")
                    .font(V371.Typography.rowSubtitle)
                    .foregroundStyle(V371.Colors.textTertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 4)
                V371ScrollEndMarker(identifier: V371AccessibilityID.scrollEndProfile)
            }
            .padding(.horizontal, V371.Space.page)
            .padding(.top, 8)
            .padding(.bottom, V371.Space.section)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier(V371AccessibilityID.screenProfile)
        // 容器 identifier 可能向下覆盖：保留子元素独立标识
        .accessibilityElement(children: .contain)
        .v6Canvas()
        .navigationTitle("我的")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast)
                    .font(V371.Typography.rowTitle)
                    .foregroundStyle(V371.Colors.textPrimary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(
                        Capsule(style: .continuous)
                            .fill(V371.Colors.group)
                            .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
                    )
                    .padding(.bottom, 12)
                    .transition(.opacity.combined(with: reduceMotion ? .identity : .move(edge: .bottom)))
            }
        }
        .sheet(isPresented: $shopDialog) { ShopEditSheet() }
        .sheet(isPresented: $goalDialog) { GoalEditSheet() }
        .sheet(isPresented: $themeDialog) { ThemeChoiceSheet() }
        .sheet(isPresented: $appearanceSheet) { AppearanceSettingsView() }
        .sheet(isPresented: $accentSheet) { AccentThemeSheet() }
        .sheet(isPresented: $backgroundSheet) { BackgroundThemeSheet() }
        .sheet(isPresented: $wallpaperSheet) { WallpaperSheet() }
        .sheet(isPresented: $voiceDialog) {
            VoiceSettingsSheet(showVoice: $showVoice, showsVoiceButton: showsVoiceButton)
        }
        .navigationDestination(isPresented: $showPaymentCodes) { PaymentCodeView() }
        .sheet(isPresented: $reminderDialog) { ReminderSettingsSheet(settings: settings) }
        // V6 Phase 1 批 2：产品介绍重看（同一 LaunchExperienceView，
        // 关闭仅 dismiss，不读写首启完成标记）。
        .sheet(isPresented: $showIntroReplay) {
            LaunchExperienceView { showIntroReplay = false }
        }
        .sheet(isPresented: $aboutDialog) { AboutSheet() }
        .sheet(isPresented: $privacyDialog) {
            InfoSheet(title: "隐私说明", text: "店铺、客户、商品和营业数据默认仅保存在本机 SwiftData 数据库。麦克风仅在你主动开始语音识别时使用；图片仅在你拍照或选择相册时读取。导出数据必须由你在系统分享面板中确认。")
        }
        .confirmationDialog("清理缓存？", isPresented: $clearDialog, titleVisibility: .visible) {
            Button("确认清理") {
                URLCache.shared.removeAllCachedResponses()
                showToast("缓存已清理")
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("仅删除图片加载缓存和临时文件，不会删除商品、待办、客户或营业额数据。")
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.json]) { result in
            restore(from: result)
        }
        // V3.9 PR-G:恢复前预览确认(条数对比 + 追加语义声明),确认才落库。
        .alert("恢复这份备份？", isPresented: Binding(
            get: { pendingRestore != nil },
            set: { if !$0 { pendingRestore = nil; pendingRestoreData = nil } }
        )) {
            Button("恢复", action: confirmRestore)
            Button("取消", role: .cancel) { pendingRestore = nil; pendingRestoreData = nil }
        } message: {
            if let preview = pendingRestore {
                Text(Self.restorePreviewMessage(preview))
            }
        }
        // V3.9：通知授权被拒时不假装“已开启”，给出去设置的路。
        .alert("通知未开启", isPresented: $showNotificationDeniedAlert) {
            Button("去设置") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("知道了", role: .cancel) {}
        } message: {
            Text("备份提醒需要通知权限。请到“设置 → 通知 → 你的小掌柜”开启，否则每周一的提醒无法送达。")
        }
        .sheet(isPresented: Binding(
            get: { shareURL != nil },
            set: { presenting in if !presenting { shareURL = nil } }
        )) {
            // P0-1：以真正的 .json 文件形式分享（系统面板可保存到文件/邮件/IM）。
            // 用户完成分享才记“已备份”；取消分享不记。
            if let shareURL {
                ShareSheet(activityItems: [shareURL]) { completed in
                    if completed {
                        BackupReminder.markBackedUp()
                        Haptic.light()
                    }
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
    }

    // MARK: 店铺信息（个人资料入口）

    private var profileHero: some View {
        Button {
                shopDialog = true
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "storefront.fill")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(V6Tokens.ink)
                        .frame(width: 44, height: 44)
                        .background(V6Tokens.well, in: Circle())
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(DisplayText.visible(settings.shopName, fallback: "我的小店"))
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(V371.Colors.textPrimary)
                            .lineLimit(1)
                        Text("\(DisplayText.visible(settings.ownerName, fallback: "老板")) · 你的小掌柜")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V371.Colors.textTertiary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    V371Chevron()
                }
                .padding(.horizontal, V371.Space.rowPadding)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("个人资料")
            .accessibilityHint("编辑店铺名称与店主称呼")
    }

    // MARK: 分组

    private func settingsSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title)
            GroupSurface {
                content()
            }
        }
    }

    private func valueTrailing(_ value: String) -> some View {
        HStack(spacing: 4) {
            Text(value)
                .font(V371.Typography.rowSubtitle)
                .foregroundStyle(V371.Colors.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            V371Chevron()
        }
    }

    @ViewBuilder
    private var personalRows: some View {
        WorkRow(icon: "circle.lefthalf.filled", iconColor: V6Tokens.tertiaryInk,
                title: "显示模式", action: { themeDialog = true }) {
            valueTrailing(settings.themeModeLabel)
        }
        V371Divider()
        WorkRow(icon: "paintpalette", iconColor: V6Tokens.tertiaryInk,
                title: "外观", action: { appearanceSheet = true }) {
            valueTrailing(themeStore.accentTheme.displayName)
        }
        V371Divider()
        WorkRow(icon: "square.on.square", iconColor: V371.Colors.gray,
                title: "背景风格", action: { backgroundSheet = true }) {
            valueTrailing(themeStore.backgroundTheme.displayName)
        }
        V371Divider()
        WorkRow(icon: "photo", iconColor: V6Tokens.ink2,
                title: "壁纸", action: { wallpaperSheet = true }) {
            valueTrailing(themeStore.wallpaper.isEnabled ? "已设置" : "未设置")
        }
        V371Divider()
        WorkRow(icon: "mic.fill", iconColor: V6Tokens.ink2,
                title: "语音输入", action: { voiceDialog = true }) {
            valueTrailing(settings.voiceLanguage)
        }
        .accessibilityIdentifier(V371AccessibilityID.profileVoiceSettings)
    }

    @ViewBuilder
    private var businessRows: some View {
        WorkRow(icon: "scope", iconColor: V6Tokens.tertiaryInk,
                title: "月营业目标", action: { goalDialog = true }) {
            valueTrailing(Fmt.groupedInt(monthlyGoal))
        }
        V371Divider()
        WorkRow(icon: "bell", iconColor: V6Tokens.ink2,
                title: "提醒设置", action: { reminderDialog = true }) {
            valueTrailing((settings.todoReminderEnabled || settings.expiryReminderEnabled) ? "已开启" : "已关闭")
        }
    }

    @ViewBuilder
    private var toolRows: some View {
        WorkRow(icon: "qrcode", iconColor: V6Tokens.tertiaryInk,
                title: "收款码", action: { showPaymentCodes = true }) {
            V371Chevron()
        }
        .accessibilityIdentifier(V371AccessibilityID.profilePaymentCodes)
    }

    @ViewBuilder
    private var demoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader("演示")
            GroupSurface {
                SettingsToggleRow(icon: "wand.and.stars", iconColor: V6Tokens.tertiaryInk,
                                  title: "Demo Mode", isOn: $demo.isEnabled)
                if demo.isEnabled {
                    Text("当前页面和 AI 使用演示数据，导入不会写入真实数据。")
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V371.Colors.orange)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, V371.Space.rowPadding)
                        .padding(.vertical, 8)
                    V371Divider()
                    WorkRow(icon: "arrow.clockwise", iconColor: V371.Colors.gray,
                            title: "重置演示数据",
                            subtitle: "独立内存",
                            action: {
                                demo.resetDemoData()
                                showToast("演示数据已重置")
                            }) {
                        EmptyView()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var dataRows: some View {
        // P0-1：备份生成真正的 .json 文件（含状态/时间/图片 base64），经系统面板分享
        WorkRow(icon: "square.and.arrow.down", iconColor: V371.Colors.gray,
                title: "数据备份", action: { exportBackupFile() }) {
            // V3.9 PR-G:行尾显示最近备份状态(超 7 天提示该备份了)。
            valueTrailing(BackupReminder.statusText())
        }
        V371Divider()
        // V3.9 PR-G:每周备份提醒开关(本地通知,周一 10:00)。
        WorkRow(icon: "bell.badge", iconColor: BackupReminder.weeklyReminderEnabled ? V6Tokens.ink2 : V371.Colors.gray,
                title: "每周备份提醒", action: { toggleWeeklyReminder() }) {
            valueTrailing(BackupReminder.weeklyReminderEnabled ? "已开启" : "已关闭")
        }
        V371Divider()
        // V3.9.2 PR-I:每日晨报提醒开关(本地通知,每天 8:00;内容进 App 当场计算)。
        WorkRow(icon: "sun.horizon", iconColor: MorningBriefNotifier.dailyReminderEnabled ? V6Tokens.ink2 : V371.Colors.gray,
                title: "每日晨报提醒", action: { toggleMorningBriefReminder() }) {
            valueTrailing(MorningBriefNotifier.dailyReminderEnabled ? "已开启" : "已关闭")
        }
        V371Divider()
        WorkRow(icon: "arrow.clockwise", iconColor: V371.Colors.gray,
                title: "数据恢复", action: { showImporter = true }) {
            valueTrailing("先预览")
        }
        V371Divider()
        // V6 Phase 1 批 2：品牌启动体验重看入口（立项书第四节第 7 条）。
        WorkRow(icon: "play.circle", iconColor: V6Tokens.ink2,
                title: "产品介绍", action: { showIntroReplay = true }) {
            V371Chevron()
        }
        .accessibilityIdentifier("v6.profile.replayIntro")
        V371Divider()
        WorkRow(icon: "paintbrush", iconColor: V371.Colors.gray,
                title: "清理缓存", action: { clearDialog = true }) {
            V371Chevron()
        }
        V371Divider()
        WorkRow(icon: "info.circle", iconColor: V6Tokens.tertiaryInk,
                title: "关于你的小掌柜", action: { aboutDialog = true }) {
            V371Chevron()
        }
        V371Divider()
        WorkRow(icon: "lock.shield", iconColor: V371.Colors.gray,
                title: "隐私说明", action: { privacyDialog = true }) {
            V371Chevron()
        }
    }

    private var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private func showToast(_ text: String) {
        // V5 第 8 批：toast 显隐动效收编 V5Motion.micro 单源（RM 语义由参数表内收敛）。
        withAnimation(V5Motion.animation(for: .micro, reduceMotion: reduceMotion)) { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            withAnimation(V5Motion.animation(for: .micro, reduceMotion: reduceMotion)) { toast = nil }
        }
    }

    /// P0-1：生成真正的 .json 备份文件并弹出系统分享面板。
    /// 注意：此处只生成文件不记“已备份”；用户真正完成分享后才由 ShareSheet
    /// 回调记 markBackedUp（文件生成 ≠ 保存成功，取消分享不算备份）。
    private func exportBackupFile() {
        do {
            let url = try BackupService.exportFileURL(context: context)
            Haptic.light()
            shareURL = url
        } catch {
            Haptic.error()
            showToast("备份失败：\(error.localizedDescription)")
        }
    }

    /// V3.9 PR-G:每周备份提醒开关(本地通知,周一 10:00,重复)。
    /// 授权被拒时开关不置位，并弹“去设置”提示，不做“已开启却永远不提醒”的假承诺。
    private func toggleWeeklyReminder() {
        let next = !BackupReminder.weeklyReminderEnabled
        BackupReminder.setWeeklyReminder(next) { ok in
            if next, !ok {
                showNotificationDeniedAlert = true
            } else {
                Haptic.light()
                showToast(next ? "每周一上午 10 点提醒你备份" : "已关闭备份提醒")
            }
        }
    }

    /// V3.9.2 PR-I:每日晨报提醒开关(每天 8:00,重复;授权纪律与备份提醒一致)。
    private func toggleMorningBriefReminder() {
        let next = !MorningBriefNotifier.dailyReminderEnabled
        MorningBriefNotifier.setDailyReminder(next) { ok in
            if next, !ok {
                showNotificationDeniedAlert = true
            } else {
                Haptic.light()
                showToast(next ? "每天早上 8 点提醒你看晨报" : "已关闭晨报提醒")
            }
        }
    }

    /// V3.9 PR-G:恢复前先解析预览(条数对比),确认后才真正落库;
    /// 恢复语义仍是「追加合并」,绝不清空现有数据。
    private func restore(from result: Result<URL, Error>) {
        guard case .success(let url) = result else { return }
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        do {
            let raw = try Data(contentsOf: url)
            let base = try BackupPreviewService.makePreview(context: context, data: raw)
            // V3.9.1 P0-3:预览同时给出「预计新增 / 已存在跳过」(去重指纹口径,失败则只显示条数)。
            if let dedup = try? BackupService.previewRestore(context: context, from: raw) {
                pendingRestore = BackupPreview(
                    exportedAt: base.exportedAt, backupCounts: base.backupCounts,
                    currentCounts: base.currentCounts,
                    dedupToInsert: dedup.toInsert, dedupSkipped: dedup.skipped
                )
            } else {
                pendingRestore = base
            }
            pendingRestoreData = raw
        } catch {
            Haptic.error()
            showToast("读取备份失败：\(error.localizedDescription)")
        }
    }

    /// 预览确认后执行真正的恢复(V3.9.1 P0-3:完成反馈分列新增/跳过/失败)。
    private func confirmRestore() {
        guard let data = pendingRestoreData else { return }
        do {
            let result = try BackupService.restoreDetailed(context: context, from: data)
            Haptic.success()
            var parts = ["已恢复 \(result.inserted) 条"]
            if result.skipped > 0 { parts.append("跳过重复 \(result.skipped) 条") }
            if result.failed > 0 { parts.append("失败 \(result.failed) 条") }
            showToast(parts.joined(separator: "，"))
        } catch {
            Haptic.error()
            showToast("恢复失败：\(error.localizedDescription)")
        }
        pendingRestore = nil
        pendingRestoreData = nil
    }

    /// V3.9 PR-G:预览文案(纯函数,可单测):备份条数 + 当前库对比 + 追加语义。
    static func restorePreviewMessage(_ preview: BackupPreview) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年M月d日"
        let backupDate = formatter.string(from: preview.exportedAt)
        let parts: [String] = ["todo", "performance", "expense", "customer"].compactMap { key in
            guard let n = preview.backupCounts[key], n > 0 else { return nil }
            return "\(BackupPreview.displayNames[key] ?? key) \(n) 条"
        }
        let summary = parts.isEmpty ? "备份内没有记录" : "备份内含：" + parts.joined(separator: "、")
        var dedupLine = ""
        if let toInsert = preview.dedupToInsert, let skipped = preview.dedupSkipped {
            dedupLine = "预计新增 \(toInsert) 条，已存在跳过 \(skipped) 条（重复恢复不会翻倍）。"
        }
        return """
            \(backupDate) 导出的备份。\(summary)。当前库共 \(preview.currentTotal) 条记录。\(dedupLine)\
            恢复为追加合并，不会删除现有数据。
            """
    }
}

