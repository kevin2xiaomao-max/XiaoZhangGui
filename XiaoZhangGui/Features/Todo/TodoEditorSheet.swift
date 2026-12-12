import SwiftUI

// MARK: - 待办编辑 Sheet：原生 Form
//
// 业务语义保持 V3.6 原样：标题必填校验、截止时间开关、优先级、图片、
// try/catch 保存 + 失败可见可重试。
// V6.1 B2（V61-017/021）：新建标题自动聚焦（少一步）；待办页「+」入口预填
// 选中日且默认开启截止（defaultHasDue，快速添加默认今天见 TodoView D-6）；
// 时间区加今天/明天/下周快捷 chip；旧令牌残留收编 V6Tokens。

struct TodoEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let todo: Todo?
    /// V3.8 P1-B1：新建时的预填日期（日历页「+」带入当前选中日）。
    /// 默认 nil = 既有行为（默认今天 09:00）；编辑已有待办时忽略。
    var initialDate: Date? = nil
    /// V6.1 B2：新建时是否默认开启截止时间（待办页「+」带入选中日时为 true；
    /// 其它入口保持既有默认关闭，不改变其新建语义）。
    var defaultHasDue: Bool = false

    @State private var title = ""
    @State private var detail = ""
    @State private var hasDue = false
    @State private var dueDate = Date()
    @State private var priority: TodoPriority = .low
    @State private var imageData: Data?
    @State private var tagsText = ""
    @State private var isInitialized = false
    /// 新建时的初始截止开关态（脏判定基准，避免预填默认被误判为用户修改）。
    @State private var initialHasDue = false
    @FocusState private var titleFocused: Bool
    @State private var saveError: String?
    @State private var showDiscardAlert = false

    /// V3.9.1 P1-8:与原记录(编辑)或空态(新增)比对,任意字段变化即为脏。
    private var isDirty: Bool {
        if let todo {
            return title != todo.title || detail != todo.detail
                || hasDue != (todo.dueDate != nil)
                || (hasDue && todo.dueDate != nil && dueDate != todo.dueDate!)
                || priority != todo.priorityLevel || imageData != todo.imageData
        }
        return !title.isEmpty || !detail.isEmpty || hasDue != initialHasDue
            || imageData != nil || !tagsText.isEmpty
    }

    private func cancelTapped() {
        if isDirty { showDiscardAlert = true } else { dismiss() }
    }

    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("要做什么？", text: $title)
                        .focused($titleFocused)
                        .submitLabel(.done)
                    TextField("补充说明（可选）", text: $detail, axis: .vertical)
                        .lineLimit(3...6)
                } header: {
                    Text("标题")
                } footer: {
                    // 保存键置灰时给出原因（原来只有禁用，没有说明为什么不能存）。
                    if !canSave {
                        Text("填写标题后即可保存。")
                    }
                }
                Section("时间") {
                    Toggle("设置截止时间", isOn: $hasDue)
                    if hasDue {
                        DatePicker("截止", selection: $dueDate, displayedComponents: [.date, .hourAndMinute])
                        HStack(spacing: 8) {
                            quickDateChip("今天", offsetDays: 0)
                            quickDateChip("明天", offsetDays: 1)
                            quickDateChip("下周", offsetDays: 7)
                        }
                    }
                }
                Section("优先级") {
                    Picker("优先级", selection: $priority) {
                        ForEach(TodoPriority.allCases) { level in
                            Text(level.label).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                Section("标签") {
                    TextField("多个标签用逗号分隔，如 配送, 重要", text: $tagsText)
                }
                Section("图片") {
                    PhotoPickerField(imageData: imageData) { imageData = $0 }
                }
            }
            .scrollContentBackground(.hidden)
            // V6 Phase 2 第 1 批：编辑 Sheet 画布令牌收编至 V6Tokens.canvas
            // （暖白 / 深黑）；表单 tint 仍走系统语义蓝，不在本批迁移面。
            .background(V6Tokens.canvas)
            .tint(V6Tokens.accent)
            .navigationTitle(todo == nil ? "新增待办" : "编辑待办")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", action: cancelTapped)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(!canSave)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(isDirty)
        .onAppear(perform: initializeIfNeeded)
        .alert("放弃未保存的修改？", isPresented: $showDiscardAlert) {
            Button("放弃修改", role: .destructive) { dismiss() }
            Button("继续编辑", role: .cancel) {}
        } message: { Text("已输入的内容将丢失。") }
        .alert("保存失败", isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
            Button("重试") { save() }
            Button("取消", role: .cancel) { saveError = nil }
        } message: { Text(saveError ?? "请稍后重试") }
    }

    /// 快捷改期 chip：保留当前时分，只换日期。
    private func quickDateChip(_ title: String, offsetDays: Int) -> some View {
        let cal = Calendar.current
        let targetDay = cal.date(byAdding: .day, value: offsetDays, to: Date().startOfDay)
            ?? Date().startOfDay
        let selected = dueDate.isSameDay(as: targetDay)
        return Button {
            let time = cal.dateComponents([.hour, .minute], from: dueDate)
            dueDate = cal.date(bySettingHour: time.hour ?? 9, minute: time.minute ?? 0,
                               second: 0, of: targetDay) ?? targetDay
            Haptic.light()
        } label: {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(selected ? V6Tokens.canvas : V6Tokens.ink2)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(Capsule().fill(selected ? V6Tokens.ink : V6Tokens.well))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("截止\(title)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func initializeIfNeeded() {
        guard !isInitialized else { return }
        isInitialized = true
        guard let todo else {
            // 新建：默认 09:00；日历页入口带入选中日（V3.8 P1-B1）。
            let base = initialDate ?? Date()
            dueDate = Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: base) ?? base
            hasDue = defaultHasDue
            initialHasDue = defaultHasDue
            // V6.1 B2：新建自动聚焦标题，键盘直接可打（少一步）。
            DispatchQueue.main.async { titleFocused = true }
            return
        }
        title = todo.title
        detail = todo.detail
        hasDue = todo.dueDate != nil
        dueDate = todo.dueDate ?? (Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()) ?? Date())
        priority = todo.priorityLevel
        imageData = todo.imageData
        tagsText = todo.tags.joined(separator: ", ")
    }

    private func save() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDetail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let repo = TodoRepository(context: context)
        do {
            if let todo {
                todo.title = trimmedTitle
                todo.detail = trimmedDetail
                todo.dueDate = hasDue ? dueDate : nil
                todo.priorityLevel = priority
                todo.imageData = imageData
                todo.tags = Tagging.parseInput(tagsText)
                try repo.update(todo)
            } else {
                try repo.add(
                    title: trimmedTitle,
                    detail: trimmedDetail,
                    dueDate: hasDue ? dueDate : nil,
                    priority: priority.rawValue,
                    imageData: imageData,
                    tagsRaw: Tagging.serialize(Tagging.parseInput(tagsText))
                )
            }
            Haptic.success()
            dismiss()
        } catch {
            Haptic.error()
            saveError = "内容未保存，请重试。"
        }
    }
}
