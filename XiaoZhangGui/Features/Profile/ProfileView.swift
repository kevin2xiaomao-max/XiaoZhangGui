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
        .v371Canvas()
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
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(V371.Colors.blue)
                        .frame(width: 44, height: 44)
                        .background(V371.Colors.tinted(V371.Colors.blue), in: Circle())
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
        WorkRow(icon: "circle.lefthalf.filled", iconColor: V371.Colors.blue,
                title: "显示模式", action: { themeDialog = true }) {
            valueTrailing(settings.themeModeLabel)
        }
        V371Divider()
        WorkRow(icon: "paintpalette", iconColor: V371.Colors.blue,
                title: "外观", action: { appearanceSheet = true }) {
            valueTrailing(themeStore.accentTheme.displayName)
        }
        V371Divider()
        WorkRow(icon: "square.on.square", iconColor: V371.Colors.gray,
                title: "背景风格", action: { backgroundSheet = true }) {
            valueTrailing(themeStore.backgroundTheme.displayName)
        }
        V371Divider()
        WorkRow(icon: "photo", iconColor: V371.Colors.orange,
                title: "壁纸", action: { wallpaperSheet = true }) {
            valueTrailing(themeStore.wallpaper.isEnabled ? "已设置" : "未设置")
        }
        V371Divider()
        WorkRow(icon: "mic.fill", iconColor: V371.Colors.green,
                title: "语音输入", action: { voiceDialog = true }) {
            valueTrailing(settings.voiceLanguage)
        }
        .accessibilityIdentifier(V371AccessibilityID.profileVoiceSettings)
    }

    @ViewBuilder
    private var businessRows: some View {
        WorkRow(icon: "scope", iconColor: V371.Colors.blue,
                title: "月营业目标", action: { goalDialog = true }) {
            valueTrailing(Fmt.groupedInt(monthlyGoal))
        }
        V371Divider()
        WorkRow(icon: "bell", iconColor: V371.Colors.orange,
                title: "提醒设置", action: { reminderDialog = true }) {
            valueTrailing((settings.todoReminderEnabled || settings.expiryReminderEnabled) ? "已开启" : "已关闭")
        }
    }

    @ViewBuilder
    private var toolRows: some View {
        WorkRow(icon: "qrcode", iconColor: V371.Colors.blue,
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
                SettingsToggleRow(icon: "wand.and.stars", iconColor: V371.Colors.blue,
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
        WorkRow(icon: "bell.badge", iconColor: BackupReminder.weeklyReminderEnabled ? V5Tokens.greenInk : V371.Colors.gray,
                title: "每周备份提醒", action: { toggleWeeklyReminder() }) {
            valueTrailing(BackupReminder.weeklyReminderEnabled ? "已开启" : "已关闭")
        }
        V371Divider()
        // V3.9.2 PR-I:每日晨报提醒开关(本地通知,每天 8:00;内容进 App 当场计算)。
        WorkRow(icon: "sun.horizon", iconColor: MorningBriefNotifier.dailyReminderEnabled ? V5Tokens.greenInk : V371.Colors.gray,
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
        WorkRow(icon: "play.circle", iconColor: V371.Colors.green,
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
        WorkRow(icon: "info.circle", iconColor: V371.Colors.blue,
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

// MARK: - 系统分享面板（分享真正的文件 URL，而非 JSON 纯文本）

struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    var onComplete: ((Bool) -> Void)? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
        controller.completionWithItemsHandler = { _, completed, _, _ in
            onComplete?(completed)
        }
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - 设置开关行（V371 行样式）

private struct SettingsToggleRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: 36, height: 36)
                .background(V371.Colors.tinted(iconColor), in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(V371.Typography.rowTitle)
                .foregroundStyle(V371.Colors.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 8)
            Toggle("", isOn: $isOn)
                .labelsHidden()
                .tint(V371.Colors.blue)
                .frame(minHeight: 44)
        }
        .padding(.horizontal, V371.Space.rowPadding)
        .padding(.vertical, 12)
        .frame(minHeight: 60)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
    }
}

// MARK: - 个人资料

private struct ShopEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let settings = AppSettings.shared
    @State private var shopName = ""
    @State private var ownerName = ""

    private var canSave: Bool {
        !shopName.trimmingCharacters(in: .whitespaces).isEmpty
        && !ownerName.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("店铺名称", text: $shopName)
                        .tint(V371.Colors.blue)
                    TextField("店主称呼", text: $ownerName)
                        .tint(V371.Colors.blue)
                }
            }
            .scrollContentBackground(.hidden)
            .background(V371.Colors.canvas)
            .tint(V371.Colors.blue)
            .navigationTitle("个人资料")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear { shopName = settings.shopName; ownerName = settings.ownerName }
    }

    private func save() {
        let s = shopName.trimmingCharacters(in: .whitespaces)
        let o = ownerName.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty, !o.isEmpty else { return }
        settings.shopName = s
        settings.ownerName = o
        Haptic.success()
        dismiss()
    }
}

// MARK: - 月目标

private struct GoalEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    private let settings = AppSettings.shared
    @State private var text = ""

    private var canSave: Bool { (Double(text) ?? 0) > 0 }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 8) {
                        Text("¥")
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(V371.Colors.textSecondary)
                        TextField("目标金额", text: $text)
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(V371.Colors.textPrimary)
                            .tint(V371.Colors.blue)
                            .keyboardType(.decimalPad)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(V371.Colors.canvas)
            .tint(V371.Colors.blue)
            .navigationTitle("月营业目标")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let value = Double(text), value > 0 {
                            settings.monthGoal = value
                            // V3.8 P0-A2：目标变更立即重算快照并重载 Widget/Live Activity，
                            // 避免主 App 已保存而小组件长时间按旧目标显示。
                            SnapshotSyncManager.refreshAll(context: modelContext)
                            Haptic.success()
                            dismiss()
                        }
                    }
                    .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .onAppear { text = String(Int(settings.monthGoal)) }
    }
}

// MARK: - 提醒

private struct ReminderSettingsSheet: View {
    @Bindable var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    GroupSurface {
                        SettingsToggleRow(icon: "bell", iconColor: V371.Colors.blue,
                                          title: "待办提醒", isOn: $settings.todoReminderEnabled)
                        V371Divider()
                        SettingsToggleRow(icon: "clock.badge.exclamationmark", iconColor: V371.Colors.orange,
                                          title: "临期退货提醒", isOn: $settings.expiryReminderEnabled)
                    }
                }
                .padding(.horizontal, V371.Space.page)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("提醒设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .v371Canvas()
    }
}

// MARK: - 显示模式

private struct ThemeChoiceSheet: View {
    @Environment(\.dismiss) private var dismiss
    private let settings = AppSettings.shared
    private let options: [(key: String, label: String, icon: String)] = [
        ("system", "跟随系统", "circle.lefthalf.filled"),
        ("light", "浅色模式", "sun.max"),
        ("dark", "深色模式", "moon.stars"),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    GroupSurface {
                        ForEach(Array(options.enumerated()), id: \.element.key) { index, option in
                            if index > 0 { V371Divider() }
                            WorkRow(icon: option.icon, iconColor: V371.Colors.blue,
                                    title: option.label,
                                    action: {
                                        settings.themeMode = option.key
                                        Haptic.light()
                                        dismiss()
                                    }) {
                                if settings.themeMode == option.key {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(V371.Colors.blue)
                                        .accessibilityHidden(true)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, V371.Space.page)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("显示模式")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .v371Canvas()
    }
}

// MARK: - 主题色选择（b28 T25）

@MainActor
private struct AccentThemeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeStore.self) private var themeStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: V371.Space.section) {
                    GroupSurface {
                        ForEach(Array(AccentTheme.allCases.enumerated()), id: \.element.rawValue) { index, theme in
                            if index > 0 { V371Divider() }
                            Button {
                                themeStore.setAccent(theme)
                                Haptic.light()
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    Circle()
                                        .fill(theme.palette.accent)
                                        .frame(width: 32, height: 32)
                                        .overlay(Circle().strokeBorder(V371.Colors.divider, lineWidth: 1))
                                        .accessibilityHidden(true)
                                    Text(theme.displayName)
                                        .font(V371.Typography.rowTitle)
                                        .foregroundStyle(V371.Colors.textPrimary)
                                        .lineLimit(1)
                                    Spacer(minLength: 8)
                                    if themeStore.accentTheme == theme {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(V371.Colors.blue)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .padding(.horizontal, V371.Space.rowPadding)
                                .padding(.vertical, 12)
                                .frame(minHeight: 60)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(theme.displayName)
                            .accessibilityAddTraits(themeStore.accentTheme == theme ? .isSelected : [])
                        }
                    }
                    Text("主题色影响点缀色（按钮、图标、选中态）与 Hero 渐变。")
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V371.Colors.textTertiary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, V371.Space.page)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("主题色")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .v371Canvas()
    }
}

// MARK: - 背景风格选择（b28 T25）

@MainActor
private struct BackgroundThemeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeStore.self) private var themeStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: V371.Space.section) {
                    GroupSurface {
                        ForEach(Array(BackgroundTheme.allCases.enumerated()), id: \.element.rawValue) { index, theme in
                            if index > 0 { V371Divider() }
                            Button {
                                themeStore.setBackground(theme)
                                Haptic.light()
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    ZStack {
                                        Circle().fill(theme.palette.pageBG)
                                        Circle().fill(theme.palette.card)
                                            .frame(width: 20, height: 20)
                                        Circle().fill(theme.palette.pageBGSecondary)
                                            .frame(width: 9, height: 9)
                                    }
                                    .frame(width: 32, height: 32)
                                    .overlay(Circle().strokeBorder(V371.Colors.divider, lineWidth: 1))
                                    .accessibilityHidden(true)
                                    Text(theme.displayName)
                                        .font(V371.Typography.rowTitle)
                                        .foregroundStyle(V371.Colors.textPrimary)
                                        .lineLimit(1)
                                    Spacer(minLength: 8)
                                    if themeStore.backgroundTheme == theme {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(V371.Colors.blue)
                                            .accessibilityHidden(true)
                                    }
                                }
                                .padding(.horizontal, V371.Space.rowPadding)
                                .padding(.vertical, 12)
                                .frame(minHeight: 60)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(theme.displayName)
                            .accessibilityAddTraits(themeStore.backgroundTheme == theme ? .isSelected : [])
                        }
                    }
                    Text("背景风格影响页面底色、卡片、分割线与中性文本。主题切换即时全局生效。")
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V371.Colors.textTertiary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, V371.Space.page)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("背景风格")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .v371Canvas()
    }
}

// MARK: - 壁纸设置（b28 T27）

@MainActor
private struct WallpaperSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ThemeStore.self) private var themeStore
    @State private var selectedItem: PhotosPickerItem?
    @State private var showFileImporter = false
    @State private var processing = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: V371.Space.section) {
                    previewCard
                    GroupSurface {
                        PhotosPicker(selection: $selectedItem, matching: .images) {
                            sourceRow(icon: "photo.on.rectangle", iconColor: V371.Colors.blue, title: "从相册选择")
                        }
                        .buttonStyle(.plain)
                        .disabled(processing)
                        V371Divider()
                        Button {
                            showFileImporter = true
                        } label: {
                            sourceRow(icon: "folder", iconColor: V371.Colors.blue, title: "从文件选择")
                        }
                        .buttonStyle(.plain)
                        .disabled(processing)
                    }
                    if themeStore.wallpaper.isEnabled {
                        effectSection
                        maskSection
                        deleteButton
                    }
                    if let error {
                        Text(error)
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V371.Colors.red)
                            .padding(.horizontal, 4)
                    }
                    Text("壁纸降采样后落盘到 Application Support，原图不会保留。深色模式自动增强遮罩。")
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V371.Colors.textTertiary)
                        .padding(.horizontal, 4)
                }
                .padding(.horizontal, V371.Space.page)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("壁纸")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .v371Canvas()
        .onChange(of: selectedItem) { _, item in
            handlePhotosItem(item)
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.image]) { result in
            handleFileResult(result)
        }
    }

    private func sourceRow(icon: String, iconColor: Color, title: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: 36, height: 36)
                .background(V371.Colors.tinted(iconColor), in: Circle())
                .accessibilityHidden(true)
            Text(title)
                .font(V371.Typography.rowTitle)
                .foregroundStyle(V371.Colors.textPrimary)
                .lineLimit(1)
            Spacer(minLength: 8)
            V371Chevron()
        }
        .padding(.horizontal, V371.Space.rowPadding)
        .padding(.vertical, 12)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
    }

    private var previewCard: some View {
        GroupSurface {
            Group {
                if themeStore.wallpaper.isEnabled,
                   let fileName = themeStore.wallpaper.imageFileName,
                   let data = WallpaperStorage.loadData(fileName: fileName),
                   let uiImage = UIImage(data: data) {
                    ZStack {
                        Image(uiImage: uiImage)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(height: 150)
                            .clipped()
                        Color.black.opacity(themeStore.wallpaper.maskStrength == .strong ? 0.6 : 0.35)
                        Text("当前壁纸 · \(effectLabel) · \(maskLabel)")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(.white)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: V371.Radius.group, style: .continuous))
                    .padding(8)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "photo")
                            .font(.system(size: 36))
                            .foregroundStyle(V371.Colors.textTertiary)
                            .accessibilityHidden(true)
                        Text("未设置壁纸")
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(V371.Colors.textTertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 150)
                    .padding(8)
                }
            }
        }
    }

    private var effectSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader("效果")
            GroupSurface {
                ForEach(Array(WallpaperEffect.allCases.enumerated()), id: \.element.rawValue) { index, effect in
                    if index > 0 { V371Divider() }
                    WorkRow(icon: effectIcon(effect), iconColor: V371.Colors.blue,
                            title: effectLabel(effect),
                            action: {
                                themeStore.updateWallpaperOptions(effect: effect, maskStrength: themeStore.wallpaper.maskStrength)
                                Haptic.light()
                            }) {
                        if themeStore.wallpaper.effect == effect {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(V371.Colors.blue)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
    }

    private var maskSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader("遮罩强度")
            GroupSurface {
                ForEach(Array(WallpaperMaskStrength.allCases.enumerated()), id: \.element.rawValue) { index, mask in
                    if index > 0 { V371Divider() }
                    WorkRow(icon: maskIcon(mask), iconColor: V371.Colors.blue,
                            title: maskLabel(mask),
                            action: {
                                themeStore.updateWallpaperOptions(effect: themeStore.wallpaper.effect, maskStrength: mask)
                                Haptic.light()
                            }) {
                        if themeStore.wallpaper.maskStrength == mask {
                            Image(systemName: "checkmark")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(V371.Colors.blue)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
        }
    }

    private var deleteButton: some View {
        GroupSurface {
            Button(role: .destructive) {
                themeStore.clearWallpaper()
                Haptic.light()
            } label: {
                HStack(spacing: 8) {
                    Spacer(minLength: 0)
                    Image(systemName: "trash")
                        .font(.system(size: 15, weight: .semibold))
                    Text("删除壁纸")
                        .font(V371.Typography.rowTitle)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(V371.Colors.red)
                .padding(.horizontal, V371.Space.rowPadding)
                .padding(.vertical, 14)
                .frame(minHeight: 56)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("删除壁纸")
        }
    }

    private var effectLabel: String { effectLabel(themeStore.wallpaper.effect) }
    private var maskLabel: String { maskLabel(themeStore.wallpaper.maskStrength) }

    private func effectLabel(_ e: WallpaperEffect) -> String {
        switch e {
        case .original: return "原图"
        case .soft: return "柔和"
        case .blurred: return "模糊"
        }
    }
    private func effectIcon(_ e: WallpaperEffect) -> String {
        switch e {
        case .original: return "sun.max"
        case .soft: return "circle.lefthalf.filled"
        case .blurred: return "circle.dashed"
        }
    }
    private func maskLabel(_ m: WallpaperMaskStrength) -> String {
        switch m {
        case .light: return "轻"
        case .medium: return "中"
        case .strong: return "强"
        }
    }
    private func maskIcon(_ m: WallpaperMaskStrength) -> String {
        switch m {
        case .light: return "circle"
        case .medium: return "circle.fill"
        case .strong: return "circle.large.fill"
        }
    }

    // MARK: - 图片处理

    private func handlePhotosItem(_ item: PhotosPickerItem?) {
        guard let item else { return }
        processing = true
        error = nil
        Task {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    await MainActor.run {
                        self.error = "无法读取所选图片"
                        self.processing = false
                    }
                    return
                }
                await applyImageData(data)
            } catch {
                await MainActor.run {
                    self.error = "图片加载失败：\(error.localizedDescription)"
                    self.processing = false
                }
            }
        }
    }

    private func handleFileResult(_ result: Result<URL, Error>) {
        processing = true
        error = nil
        switch result {
        case .success(let url):
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else {
                self.error = "无法读取所选文件"
                self.processing = false
                return
            }
            applyImageData(data)
        case .failure(let err):
            self.error = "文件选择失败：\(err.localizedDescription)"
            self.processing = false
        }
    }

    @MainActor
    private func applyImageData(_ data: Data) {
        let failure = themeStore.applyWallpaperImage(
            data: data,
            effect: themeStore.wallpaper.effect,
            maskStrength: themeStore.wallpaper.maskStrength
        )
        if let failure {
            self.error = failure
        } else {
            Haptic.success()
        }
        self.processing = false
    }
}

// MARK: - 语音设置

private struct VoiceSettingsSheet: View {
    @Binding var showVoice: Bool
    let showsVoiceButton: Bool
    @Environment(\.dismiss) private var dismiss
    @Bindable private var settings = AppSettings.shared

    var body: some View {
        NavigationStack {
            Form {
                Section("识别语言") {
                    Picker("识别语言", selection: Binding(
                        get: { settings.voiceLanguage == "粤语" ? 1 : 0 },
                        set: { settings.voiceLanguage = $0 == 1 ? "粤语" : "普通话" }
                    )) {
                        Text("普通话").tag(0)
                        Text("粤语").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                Section {
                    Text("语音识别由系统提供，录音仅用于实时识别，不会保存音频。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if showsVoiceButton {
                    Section {
                        Button {
                            dismiss()
                            showVoice = true
                        } label: {
                            Label("测试语音", systemImage: "mic.fill")
                        }
                        .accessibilityIdentifier(V371AccessibilityID.profileVoiceTest)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(V371.Colors.canvas)
            .tint(V371.Colors.blue)
            .navigationTitle("语音输入设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - 关于

private struct AboutSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var notesPresented = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Spacer(minLength: 24)
                    Image(systemName: "storefront")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(V371.Colors.blue)
                        .frame(width: 72, height: 72)
                        .background(V371.Colors.tinted(V371.Colors.blue), in: Circle())
                        .accessibilityHidden(true)
                    Text("你的小掌柜")
                        .font(V371.Typography.sectionTitle)
                        .foregroundStyle(V371.Colors.textPrimary)
                    Text(ReleaseNotes.versionDisplay)
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V371.Colors.textTertiary)
                    GroupSurface {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("本次更新：\(ReleaseNotes.current.headline)")
                                .font(V371.Typography.rowSubtitle)
                                .foregroundStyle(V371.Colors.textSecondary)
                                .multilineTextAlignment(.leading)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button {
                                notesPresented = true
                            } label: {
                                HStack(spacing: 8) {
                                    Image(systemName: "sparkles")
                                        .font(.system(size: 14, weight: .semibold))
                                    Text("V3.5 新变化")
                                        .font(V371.Typography.rowTitle)
                                    Spacer()
                                    V371Chevron()
                                }
                                .foregroundStyle(V371.Colors.blue)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("查看 \(ReleaseNotes.versionDisplay) 完整更新说明")
                        }
                        .padding(V371.Space.rowPadding)
                    }
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(V371.Colors.textTertiary)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("关闭")
                }
                .padding(.horizontal, V371.Space.page)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("关于")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .v371Canvas()
        .sheet(isPresented: $notesPresented) {
            ReleaseNotesSheet()
        }
    }
}

// MARK: - 更新说明

/// App 内完整版本更新说明。内容仅描述用户可感知的功能，
/// 不放工程术语 / 提交信息；未进入本版本的能力（更大尺寸的桌面小组件、
/// 长语音、多意图、长期记忆、主动提醒、AI 建临期、改删操作等）一律不写。
private struct ReleaseNotesSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: V371.Space.section) {
                    GroupSurface {
                        VStack(alignment: .leading, spacing: 14) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("你的小掌柜 \(ReleaseNotes.versionDisplay)")
                                    .font(V371.Typography.rowTitle)
                                    .foregroundStyle(V371.Colors.textPrimary)
                                Text(ReleaseNotes.current.headline)
                                    .font(V371.Typography.rowSubtitle)
                                    .foregroundStyle(V371.Colors.textTertiary)
                            }
                            ForEach(Array(ReleaseNotes.current.sections.enumerated()), id: \.element.id) { index, section in
                                if index > 0 {
                                    V371Divider(leading: 0)
                                }
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 7) {
                                        Image(systemName: section.icon)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(V371.Colors.blue)
                                            .accessibilityHidden(true)
                                        Text(section.title)
                                            .font(V371.Typography.rowTitle)
                                            .foregroundStyle(V371.Colors.textPrimary)
                                    }
                                    VStack(alignment: .leading, spacing: 6) {
                                        ForEach(section.items, id: \.self) { item in
                                            HStack(alignment: .top, spacing: 8) {
                                                Image(systemName: "circle.fill")
                                                    .font(.system(size: 4))
                                                    .foregroundStyle(V371.Colors.textTertiary)
                                                    .padding(.top, 7)
                                                    .accessibilityHidden(true)
                                                Text(item)
                                                    .font(V371.Typography.rowSubtitle)
                                                    .foregroundStyle(V371.Colors.textSecondary)
                                                    .fixedSize(horizontal: false, vertical: true)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(V371.Space.rowPadding)
                    }
                }
                .padding(.horizontal, V371.Space.page)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle("更新说明")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .v371Canvas()
    }
}

// MARK: - 信息说明

private struct InfoSheet: View {
    let title: String
    let text: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    GroupSurface {
                        Text(text)
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V371.Colors.textSecondary)
                            .padding(V371.Space.rowPadding)
                    }
                }
                .padding(.horizontal, V371.Space.page)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .v371Canvas()
    }
}
