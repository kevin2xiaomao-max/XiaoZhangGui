import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers

// MARK: - 个人中心子页（V6.1 B3 V61-049：自 ProfileView.swift 纯搬移拆分，
// 设置语义/备份恢复/数据保存零改动；原 private 子页改为 internal 供 ProfileView 引用）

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

struct SettingsToggleRow: View {
    let icon: String
    let iconColor: Color
    let title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.callout.weight(.semibold))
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
                .tint(V6Tokens.accent)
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

struct ShopEditSheet: View {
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
                        .tint(V6Tokens.accent)
                    TextField("店主称呼", text: $ownerName)
                        .tint(V6Tokens.accent)
                }
            }
            .scrollContentBackground(.hidden)
            .background(V6Tokens.canvas)
            .tint(V6Tokens.accent)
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

struct GoalEditSheet: View {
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
                            .tint(V6Tokens.accent)
                            .keyboardType(.decimalPad)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(V6Tokens.canvas)
            .tint(V6Tokens.accent)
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

struct ReminderSettingsSheet: View {
    @Bindable var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    GroupSurface {
                        SettingsToggleRow(icon: "bell", iconColor: V6Tokens.tertiaryInk,
                                          title: "待办提醒", isOn: $settings.todoReminderEnabled)
                        V371Divider()
                        SettingsToggleRow(icon: "clock.badge.exclamationmark", iconColor: V6Tokens.ink2,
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
        .v6Canvas()
    }
}

// MARK: - 显示模式

struct ThemeChoiceSheet: View {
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
                            WorkRow(icon: option.icon, iconColor: V6Tokens.tertiaryInk,
                                    title: option.label,
                                    action: {
                                        settings.themeMode = option.key
                                        Haptic.light()
                                        dismiss()
                                    }) {
                                if settings.themeMode == option.key {
                                    Image(systemName: "checkmark")
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(V6Tokens.accent)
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
        .v6Canvas()
    }
}

// MARK: - 主题色选择（b28 T25）

@MainActor
struct AccentThemeSheet: View {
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
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(V6Tokens.ink)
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
        .v6Canvas()
    }
}

// MARK: - 背景风格选择（b28 T25）

@MainActor
struct BackgroundThemeSheet: View {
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
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(V6Tokens.accent)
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
        .v6Canvas()
    }
}

// MARK: - 壁纸设置（b28 T27）

@MainActor
struct WallpaperSheet: View {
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
                            sourceRow(icon: "photo.on.rectangle", iconColor: V6Tokens.tertiaryInk, title: "从相册选择")
                        }
                        .buttonStyle(.plain)
                        .disabled(processing)
                        V371Divider()
                        Button {
                            showFileImporter = true
                        } label: {
                            sourceRow(icon: "folder", iconColor: V6Tokens.tertiaryInk, title: "从文件选择")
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
        .v6Canvas()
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
                .font(.callout.weight(.semibold))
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
                            .font(.largeTitle)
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
                    WorkRow(icon: effectIcon(effect), iconColor: V6Tokens.tertiaryInk,
                            title: effectLabel(effect),
                            action: {
                                themeStore.updateWallpaperOptions(effect: effect, maskStrength: themeStore.wallpaper.maskStrength)
                                Haptic.light()
                            }) {
                        if themeStore.wallpaper.effect == effect {
                            Image(systemName: "checkmark")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(V6Tokens.accent)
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
                    WorkRow(icon: maskIcon(mask), iconColor: V6Tokens.tertiaryInk,
                            title: maskLabel(mask),
                            action: {
                                themeStore.updateWallpaperOptions(effect: themeStore.wallpaper.effect, maskStrength: mask)
                                Haptic.light()
                            }) {
                        if themeStore.wallpaper.maskStrength == mask {
                            Image(systemName: "checkmark")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(V6Tokens.accent)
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
                        .font(.subheadline.weight(.semibold))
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

struct VoiceSettingsSheet: View {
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
            .background(V6Tokens.canvas)
            .tint(V6Tokens.accent)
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

struct AboutSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var notesPresented = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Spacer(minLength: 24)
                    Image(systemName: "storefront")
                        .font(.largeTitle.weight(.semibold))
                        .foregroundStyle(V6Tokens.ink)
                        .frame(width: 72, height: 72)
                        .background(V6Tokens.well, in: Circle())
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
                                        .font(.subheadline.weight(.semibold))
                                    Text("V3.5 新变化")
                                        .font(V371.Typography.rowTitle)
                                    Spacer()
                                    V371Chevron()
                                }
                                .foregroundStyle(V6Tokens.accent)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("查看 \(ReleaseNotes.versionDisplay) 完整更新说明")
                        }
                        .padding(V371.Space.rowPadding)
                    }
                    Button { dismiss() } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.largeTitle)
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
        .v6Canvas()
        .sheet(isPresented: $notesPresented) {
            ReleaseNotesSheet()
        }
    }
}

// MARK: - 更新说明

/// App 内完整版本更新说明。内容仅描述用户可感知的功能，
/// 不放工程术语 / 提交信息；未进入本版本的能力（更大尺寸的桌面小组件、
/// 长语音、多意图、长期记忆、主动提醒、AI 建临期、改删操作等）一律不写。
struct ReleaseNotesSheet: View {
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
                                            .font(.footnote.weight(.semibold))
                                            .foregroundStyle(V6Tokens.accent)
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
        .v6Canvas()
    }
}

// MARK: - 信息说明

struct InfoSheet: View {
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
        .v6Canvas()
    }
}
