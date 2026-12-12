import SwiftUI
import SwiftData

// MARK: - 待办：V6.1 B2 重设计（V61-013…022）
//
// 结构（真升级，非换色）：
// - 顶部：large title「待办」+ 一句概览（日期 · 今天 N 件，逾期 M 件），
//   删除旧统计三联大数字 + 进度条 + 五段胶囊占首屏（V61-013）。
// - 周条带选日：周一起始、上下周、支持未来日期（D-6），今日 ink 实心圆、
//   选中 well 底 + accent 环（与日历页同语言，数据同源联动）；
//   「全部 / 逾期 / 已完成」范围 chip + 标签筛选菜单（V61-014）。
// - 列表：List(.plain) 原生滑动（右滑完成/撤销、左滑改到明天/删除）+ 长按菜单
//   （编辑/改期/优先级/删除）（V61-016）；分组逾期置顶（逾期 N 天）/
//   上午/下午/晚上/待安排（V61-015）；已完成折叠组置底显完成时间（V61-019）。
// - 行：中性灰环勾选圆、完成 accent 实心为行内唯一绿；元信息仅有信息时显
//   （高优先级才旗帜），标题 body medium（V61-018）。
// - 新建：底部快速添加栏回车即存、默认今天（D-6）、可连续添加；
//   右上角 + 打开完整编辑（预填选中日）。空状态按钮直达快速添加聚焦（V61-017/020）。
// - D-5：备忘 Tab 移除；备忘录保留独立易发现入口（导航栏 note 图标 → MemoView），
//   备忘业务与数据不动。
// 保护：原有数据/完成状态/撤销/编辑删除/提醒/日历联动/完成回执状态机
// （V38TodoToggleFlow 两段式回执）原样复用；无日期任务语义不变
// （仍归今天「待安排」）；不自动改已有任务日期（改期仅用户显式操作）；
// 不改 Schema / Repository / AI 主链。视觉：中性主体、绿仅 accent、
// 玻璃不进主内容面（快速添加栏为中性实色瞬态层）。

struct TodoView: View {
    /// V3.9.1 P1-4:首页 chips 写入的筛选请求(RootView 注入,缺省为独立实例)。
    var todoNavigation: TodoNavigationState = TodoNavigationState()
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Query private var todos: [Todo]

    /// 查看范围种类；.day 时以 selectedDate 为准。
    private enum ScopeKind: Equatable { case day, all, overdue, done }
    @State private var scopeKind: ScopeKind = .day
    @State private var selectedDate: Date = Date().startOfDay
    @State private var showNewEditor = false
    @State private var showMemo = false
    @State private var editingTodo: Todo?
    @State private var togglingIDs: Set<PersistentIdentifier> = []
    /// 保存成功后本地暂留的行：数据已写库，行以完成态视觉停留约 0.7s 后再按过滤规则移出。
    @State private var lingeringIDs: Set<PersistentIdentifier> = []
    /// 每行勾选状态机（C 线纯逻辑 `V38PageMotionState`）：saving/failed 期间驱动回执 UI。
    @State private var toggleMachines: [PersistentIdentifier: V38PageMotionState] = [:]
    /// 每行失败抖动触发计数（+1 播放一次）。
    @State private var shakeTriggers: [PersistentIdentifier: Int] = [:]
    @State private var deletingTodo: Todo?
    @State private var deleteError: String?
    @State private var stateActionError: String?
    @State private var mutationError: String?
    @State private var failedToggleTodo: Todo?
    @State private var selectedTag: String?
    @State private var doneExpanded = false
    @State private var quickAddText = ""
    @FocusState private var quickAddFocused: Bool
    @Namespace private var selectionAnchor

    private var calendar: Calendar {
        var c = Calendar.current
        c.firstWeekday = 2 // 周一起始，与日历页一致
        return c
    }

    private var scope: TodoScope {
        switch scopeKind {
        case .day: return .day(selectedDate)
        case .all: return .all
        case .overdue: return .overdue
        case .done: return .done
        }
    }

    private var counts: TodoCounts { TodoCounts.build(todos: todos) }

    private var allTags: [String] {
        Array(Set(todos.flatMap(\.tags))).sorted()
    }

    private func tagFiltered(_ items: [Todo]) -> [Todo] {
        guard let selectedTag else { return items }
        return items.filter { $0.tags.contains(selectedTag) }
    }

    /// 当前范围未完成分组（逾期置顶 / 时段 / 待安排），含暂留行去重并入。
    private var pendingGroups: [(label: String, items: [Todo])] {
        let groups: [(label: String, items: [Todo])]
        switch scopeKind {
        case .day:
            let dayPending = TodoDayQuery.pending(on: selectedDate, in: todos)
            if selectedDate.isToday {
                // 今天视图：逾期置顶组 + 上午/下午/晚上/待安排（V61-015）。
                let overdue = TodoFilter.todos(for: .overdue, in: todos)
                groups = (overdue.isEmpty ? [] : [(label: "逾期", items: overdue)])
                    + TodoFilter.grouped(dayPending)
            } else {
                groups = TodoFilter.grouped(dayPending)
            }
        case .all:
            groups = TodoDayQuery.allGroups(in: todos)
        case .overdue:
            let overdue = TodoFilter.todos(for: .overdue, in: todos)
            groups = overdue.isEmpty ? [] : [(label: "逾期", items: overdue)]
        case .done:
            groups = []
        }
        return groups
            .map { (label: $0.label, items: tagFiltered($0.items)) }
            .filter { !$0.items.isEmpty }
    }

    /// 已完成项：.done 范围为全部已完成；.day 范围为该日已完成（折叠组置底）。
    private var doneItems: [Todo] {
        switch scopeKind {
        case .done:
            return tagFiltered(TodoFilter.todos(for: .done, in: todos))
        case .day:
            return tagFiltered(TodoDayQuery.completed(on: selectedDate, in: todos))
                .filter { !lingeringIDs.contains($0.persistentModelID) }
        case .all, .overdue:
            return []
        }
    }

    /// 当前实际渲染的全部行（含暂留行）：勾选守卫以此为准，
    /// 移出动画中的旧行点按不反转保存结果（既有口径）。
    private var visibleTodos: [Todo] {
        var seen = Set<PersistentIdentifier>()
        var result: [Todo] = []
        let base = pendingGroups.flatMap(\.items) + doneItems
        for todo in base where seen.insert(todo.persistentModelID).inserted {
            result.append(todo)
        }
        for todo in todos
        where lingeringIDs.contains(todo.persistentModelID)
            && seen.insert(todo.persistentModelID).inserted {
            result.append(todo)
        }
        return result
    }

    /// 暂留行（已完成但停留 0.7s）：单独渲染在未完成分组之后、已完成组之前，
    /// 避免完成瞬间行直接消失（回执可见）。
    private var lingeringTodos: [Todo] {
        let grouped = Set(pendingGroups.flatMap(\.items).map(\.persistentModelID))
        return todos.filter {
            lingeringIDs.contains($0.persistentModelID)
                && !grouped.contains($0.persistentModelID)
                && scopeKind != .done
        }
    }

    private var overview: TodoOverview {
        TodoOverview.build(
            scope: scope,
            counts: counts,
            dayPendingCount: TodoDayQuery.pendingCount(on: selectedDate, in: todos)
        )
    }

    var body: some View {
        List {
            headerSection
            contentSections
            V371ScrollEndMarker(identifier: V371AccessibilityID.scrollEndTodo)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .onAppear {
            if let requested = todoNavigation.consume() { apply(requested) }
        }
        .onChange(of: todoNavigation.requestedTab) { _, newValue in
            if let newValue {
                apply(newValue)
                todoNavigation.requestedTab = nil
            }
        }
        .accessibilityIdentifier(V371AccessibilityID.screenTodo)
        .v6Canvas()
        // 快速添加栏（瞬态层，中性实色）；其下再留浮动 Tab 栏避让。
        .safeAreaInset(edge: .bottom, spacing: 0) { quickAddBar }
        .v32PageBottomInset()
        .navigationTitle("待办")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                // D-5：备忘录独立易发现入口（业务/数据不动）。
                Button { showMemo = true } label: {
                    Image(systemName: "note.text")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(V6Tokens.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("备忘录")
                .accessibilityIdentifier("v61.todo.memo")
                Button { showNewEditor = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(V6Tokens.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("新增待办")
                .accessibilityIdentifier("v61.todo.add")
            }
        }
        .navigationDestination(isPresented: $showMemo) { MemoView() }
        .sheet(isPresented: $showNewEditor) {
            TodoEditorSheet(todo: nil, initialDate: selectedDate, defaultHasDue: true)
        }
        .sheet(item: $editingTodo) { TodoEditorSheet(todo: $0) }
        .confirmationDialog("删除这条待办？", isPresented: Binding(get: { deletingTodo != nil }, set: { if !$0 { deletingTodo = nil } }), titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if let todo = deletingTodo {
                    let pid = todo.persistentModelID
                    do {
                        try TodoRepository(context: context).delete(todo)
                        toggleMachines[pid] = nil
                        lingeringIDs.remove(pid)
                        togglingIDs.remove(pid)
                        Haptic.warning()
                    }
                    catch { deleteError = "待办未删除，请重试。" }
                }
                deletingTodo = nil
            }
            Button("取消", role: .cancel) { deletingTodo = nil }
        }
        .alert("删除失败", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("知道了", role: .cancel) { deleteError = nil }
        } message: { Text(deleteError ?? "请稍后重试") }
        .alert("操作失败", isPresented: Binding(get: { mutationError != nil }, set: { if !$0 { mutationError = nil } })) {
            Button("知道了", role: .cancel) { mutationError = nil }
        } message: { Text(mutationError ?? "操作未完成，请重试") }
        .alert("操作失败", isPresented: Binding(get: { stateActionError != nil }, set: { if !$0 { stateActionError = nil } })) {
            Button("重试") {
                stateActionError = nil
                if let todo = failedToggleTodo {
                    // 失败态保留在 toggleMachines 中；toggle() 从 failed 态走同一重试入口。
                    toggle(todo)
                }
            }
            .accessibilityIdentifier(V371AccessibilityID.reliabilityRetry)
            Button("取消", role: .cancel) {
                stateActionError = nil
                failedToggleTodo = nil
                // 行内失败条保留，用户仍可从行内重试或放弃。
            }
        } message: { Text(stateActionError ?? "待办状态未改变，请重试") }
    }

    /// 首页 chips / 深链筛选请求 → 新范围映射（口径不变）。
    private func apply(_ tab: TodoTab) {
        switch tab {
        case .today:
            selectedDate = Date().startOfDay
            scopeKind = .day
        case .tomorrow:
            selectedDate = calendar.date(byAdding: .day, value: 1, to: Date().startOfDay)
                ?? Date().startOfDay
            scopeKind = .day
        case .overdue:
            scopeKind = .overdue
        case .done:
            scopeKind = .done
        }
    }

    // MARK: - 顶部：概览句 + 周条带 + 范围 chip

    private var headerSection: some View {
        Section {
            overviewRow
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 2, leading: V6Tokens.Space.pageList,
                                          bottom: 6, trailing: V6Tokens.Space.pageList))
            weekStrip
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: V6Tokens.Space.pageList,
                                          bottom: 6, trailing: V6Tokens.Space.pageList))
            scopeRow
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: 6, leading: V6Tokens.Space.pageList,
                                          bottom: 10, trailing: V6Tokens.Space.pageList))
        }
    }

    private var overviewRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text("\(overview.dateText) · \(overview.mainText)")
                    .font(.subheadline)
                    .foregroundStyle(V6Tokens.ink2)
                if let overdueText = overview.overdueText {
                    Text("，\(overdueText)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(V6Tokens.warningInk)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(overview.fullText)
            .accessibilityIdentifier("v61.todo.overview")
            Spacer(minLength: 8)
            if scopeKind != .day || !selectedDate.isToday {
                Button {
                    withAnimation(reduceMotion ? nil : V5Motion.fade) {
                        selectedDate = Date().startOfDay
                        scopeKind = .day
                    }
                    Haptic.light()
                } label: {
                    Text("回到今天")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(V6Tokens.ink)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("v61.todo.backToToday")
            }
        }
    }

    private var weekDates: [Date] {
        ScheduleWeek.weekDates(containing: selectedDate, calendar: calendar)
    }

    private var weekStrip: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                Text(selectedDate, format: .dateTime.year().month(.wide).locale(Locale(identifier: "zh_CN")))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(V6Tokens.ink2)
                Spacer(minLength: 8)
                weekButton("chevron.left", label: "上一周", identifier: "v61.todo.prevWeek") {
                    navigateWeek(by: -1)
                }
                weekButton("chevron.right", label: "下一周", identifier: "v61.todo.nextWeek") {
                    navigateWeek(by: 1)
                }
            }
            if dynamicTypeSize.isAccessibilitySize {
                accessibleWeekList
            } else {
                HStack(spacing: 2) {
                    ForEach(weekDates, id: \.self) { date in
                        weekDayCell(date)
                    }
                }
                // 不给周条容器挂 identifier——会遮蔽内部按钮 identifier（日历页实证）。
            }
        }
    }

    private func navigateWeek(by direction: Int) {
        withAnimation(reduceMotion ? nil : V5Motion.fade) {
            selectedDate = calendar.date(byAdding: .day, value: 7 * direction, to: selectedDate)
                ?? selectedDate
            scopeKind = .day
        }
        Haptic.light()
    }

    private func weekButton(_ icon: String, label: String, identifier: String,
                            action: @escaping () -> Void) -> some View {
        Button {
            Haptic.light()
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(V6Tokens.secondaryInk)
                .frame(width: 36, height: 36)
                .background(Circle().fill(V6Tokens.well))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    /// 周条日期格：星期字 + 日期数字 + 未完成状态点；
    /// 今日 = ink 实心圆 + canvas 数字；选中 = well 底 + accent 环（周条唯一绿）。
    private func weekDayCell(_ date: Date) -> some View {
        let isSelected = scopeKind == .day && date.isSameDay(as: selectedDate)
        let isToday = date.isToday
        let pending = TodoDayQuery.pendingCount(on: date, in: todos)
        let hasOverdue = todos.contains {
            !$0.isCompleted && ($0.dueDate?.isSameDay(as: date) ?? false)
                && TodoDayQuery.isOverdue($0)
        }
        return Button {
            withAnimation(reduceMotion ? nil : V5Motion.fade) {
                selectedDate = date.startOfDay
                scopeKind = .day
            }
            Haptic.light()
        } label: {
            VStack(spacing: 5) {
                Text(weekdayShortText(date))
                    .font(.caption.weight(isToday ? .semibold : .regular))
                    .foregroundStyle(isToday ? V6Tokens.ink : V6Tokens.tertiaryInk)
                ZStack {
                    if isToday {
                        Circle().fill(V6Tokens.ink).frame(width: 38, height: 38)
                    } else if isSelected {
                        Circle().fill(V6Tokens.well).frame(width: 38, height: 38)
                    }
                    if isSelected {
                        Circle()
                            .strokeBorder(V6Tokens.accent, lineWidth: 1.5)
                            .frame(width: 38, height: 38)
                            .matchedGeometryEffect(id: "v61.todo.selectionRing",
                                                   in: selectionAnchor)
                    }
                    Text("\(calendar.component(.day, from: date))")
                        .font(.body.weight(isSelected || isToday ? .semibold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(isToday ? V6Tokens.canvas
                                         : (isSelected ? V6Tokens.ink : V6Tokens.secondaryInk))
                }
                Circle()
                    .fill(hasOverdue ? V6Tokens.warningInk : V6Tokens.ink2)
                    .frame(width: 5, height: 5)
                    .opacity(pending > 0 ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(dayAccessibilityLabel(date: date, pending: pending))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("v61.todo.day.\(Self.isoDateString(date))")
    }

    /// 辅助功能字号：纵向周列表，避免七列挤压（与日历页同策略）。
    private var accessibleWeekList: some View {
        VStack(spacing: 0) {
            ForEach(weekDates, id: \.self) { date in
                let isSelected = scopeKind == .day && date.isSameDay(as: selectedDate)
                let pending = TodoDayQuery.pendingCount(on: date, in: todos)
                Button {
                    withAnimation(reduceMotion ? nil : V5Motion.fade) {
                        selectedDate = date.startOfDay
                        scopeKind = .day
                    }
                    Haptic.light()
                } label: {
                    HStack(spacing: 12) {
                        Text(TodoOverview.dateText(for: date))
                            .font(.body.weight(isSelected ? .semibold : .regular))
                            .foregroundStyle(V6Tokens.ink)
                        if date.isToday {
                            Text("今天")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(V6Tokens.ink2)
                        }
                        Spacer(minLength: 8)
                        Text(pending > 0 ? "\(pending) 件" : "无待办")
                            .font(.footnote)
                            .foregroundStyle(V6Tokens.ink2)
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(V6Tokens.accent)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: 48)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(dayAccessibilityLabel(date: date, pending: pending))
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier("v61.todo.day.\(Self.isoDateString(date))")
            }
        }
    }

    private func dayAccessibilityLabel(date: Date, pending: Int) -> String {
        var label = TodoOverview.dateText(for: date)
        if date.isToday { label += "，今天" }
        label += pending > 0 ? "，\(pending) 件待办" : "，无待办"
        return label
    }

    private func weekdayShortText(_ date: Date) -> String {
        let symbols = ["日", "一", "二", "三", "四", "五", "六"]
        let index = calendar.component(.weekday, from: date) - 1
        return symbols.indices.contains(index) ? symbols[index] : ""
    }

    private static let isoDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    private static func isoDateString(_ date: Date) -> String {
        isoDateFormatter.string(from: date)
    }

    // MARK: 范围 chip + 标签菜单

    private var scopeRow: some View {
        HStack(spacing: 8) {
            scopeChip(title: "全部", kind: .all, identifier: "v61.todo.scope.all")
            scopeChip(title: counts.overdue > 0 ? "逾期 \(counts.overdue)" : "逾期",
                      kind: .overdue, identifier: "v61.todo.scope.overdue",
                      accessibilityLabel: "逾期",
                      accessibilityValue: counts.overdue > 0 ? "\(counts.overdue) 件" : "无")
            scopeChip(title: "已完成", kind: .done, identifier: "v61.todo.scope.done")
            Spacer(minLength: 8)
            if !allTags.isEmpty { tagMenu }
        }
    }

    private func scopeChip(title: String, kind: ScopeKind, identifier: String,
                           accessibilityLabel: String? = nil,
                           accessibilityValue: String? = nil) -> some View {
        let selected = scopeKind == kind
        return Button {
            withAnimation(reduceMotion ? nil : V5Motion.fade) {
                // 再次点选已选范围 → 回到按日视图。
                scopeKind = selected ? .day : kind
            }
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
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityValue(accessibilityValue ?? "")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(identifier)
    }

    private var tagMenu: some View {
        Menu {
            Button {
                selectedTag = nil
            } label: {
                if selectedTag == nil {
                    Label("全部标签", systemImage: "checkmark")
                } else {
                    Text("全部标签")
                }
            }
            ForEach(allTags, id: \.self) { tag in
                Button {
                    selectedTag = selectedTag == tag ? nil : tag
                } label: {
                    if selectedTag == tag {
                        Label(tag, systemImage: "checkmark")
                    } else {
                        Text(tag)
                    }
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "tag")
                    .font(.system(size: 13, weight: .semibold))
                Text(selectedTag ?? "标签")
                    .font(.footnote.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(selectedTag == nil ? V6Tokens.ink2 : V6Tokens.ink)
            .padding(.horizontal, 12)
            .frame(minHeight: 36)
            .background(Capsule().fill(V6Tokens.well))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(selectedTag.map { "标签筛选，当前 \($0)" } ?? "标签筛选")
        .accessibilityIdentifier("v6.todo.tagFilter")
    }

    // MARK: - 内容分组

    @ViewBuilder
    private var contentSections: some View {
        if pendingGroups.isEmpty && lingeringTodos.isEmpty && doneItems.isEmpty {
            Section {
                emptyState
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 24, leading: V6Tokens.Space.pageList,
                                              bottom: 24, trailing: V6Tokens.Space.pageList))
            }
        } else {
            ForEach(pendingGroups, id: \.label) { group in
                Section {
                    ForEach(group.items, id: \.persistentModelID) { todo in
                        todoRow(todo)
                    }
                } header: {
                    groupHeader(group.label, count: group.items.count)
                }
            }
            if !lingeringTodos.isEmpty {
                Section {
                    ForEach(lingeringTodos, id: \.persistentModelID) { todo in
                        todoRow(todo)
                    }
                }
            }
            if scopeKind == .day && !doneItems.isEmpty {
                Section {
                    if doneExpanded {
                        ForEach(doneItems, id: \.persistentModelID) { todo in
                            todoRow(todo)
                        }
                    }
                } header: {
                    doneGroupHeader
                }
            }
            if scopeKind == .done && !doneItems.isEmpty {
                Section {
                    ForEach(doneItems, id: \.persistentModelID) { todo in
                        todoRow(todo)
                    }
                } header: {
                    groupHeader("已完成", count: doneItems.count)
                }
            }
            if pendingGroups.isEmpty && scopeKind == .day && !doneItems.isEmpty {
                Section {
                    emptyState
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 16, leading: V6Tokens.Space.pageList,
                                                  bottom: 8, trailing: V6Tokens.Space.pageList))
                }
            }
        }
    }

    private func groupHeader(_ title: String, count: Int) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(title == "逾期" ? V6Tokens.warningInk : V6Tokens.ink2)
            Text("\(count)")
                .font(.footnote)
                .monospacedDigit()
                .foregroundStyle(V6Tokens.tertiaryInk)
        }
        .textCase(nil)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)，\(count) 件")
        .accessibilityAddTraits(.isHeader)
        .listRowInsets(EdgeInsets(top: 14, leading: V6Tokens.Space.pageList,
                                  bottom: 2, trailing: V6Tokens.Space.pageList))
    }

    private var doneGroupHeader: some View {
        Button {
            withAnimation(reduceMotion ? nil : V5Motion.fade) {
                doneExpanded.toggle()
            }
            Haptic.light()
        } label: {
            HStack(spacing: 6) {
                Text("已完成")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(V6Tokens.ink2)
                Text("\(doneItems.count)")
                    .font(.footnote)
                    .monospacedDigit()
                    .foregroundStyle(V6Tokens.tertiaryInk)
                Image(systemName: doneExpanded ? "chevron.down" : "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(V6Tokens.tertiaryInk)
                Spacer(minLength: 8)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .textCase(nil)
        .accessibilityLabel("已完成，\(doneItems.count) 件")
        .accessibilityValue(doneExpanded ? "已展开" : "已折叠")
        .accessibilityHint(doneExpanded ? "轻点折叠" : "轻点展开")
        .accessibilityIdentifier("v61.todo.doneGroup")
        .listRowInsets(EdgeInsets(top: 10, leading: V6Tokens.Space.pageList,
                                  bottom: 2, trailing: V6Tokens.Space.pageList))
    }

    /// 空状态（V61-020）：图标 + 一句 + 「添加待办」按钮直达快速添加聚焦；
    /// 无夸张插画/营销文案。本地实现而非共享 EmptyState——其 combine
    /// 无障碍合并会吞掉按钮语义，VoiceOver 无法激活。
    private var emptyState: some View {
        let copy = emptyCopy
        return VStack(spacing: 10) {
            Image(systemName: "checkmark.circle")
                .font(.system(size: 34, weight: .regular))
                .foregroundStyle(V6Tokens.ink3)
                .accessibilityHidden(true)
            Text(copy.title)
                .font(.headline)
                .foregroundStyle(V6Tokens.ink)
                .multilineTextAlignment(.center)
            if let message = copy.message {
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(V6Tokens.ink2)
                    .multilineTextAlignment(.center)
            }
            if copy.showsAddButton {
                Button {
                    quickAddFocused = true
                } label: {
                    Text("添加待办")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(V6Tokens.canvas)
                        .padding(.horizontal, 20)
                        .frame(minHeight: 44)
                        .background(Capsule().fill(V6Tokens.ink))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
                .accessibilityIdentifier("v61.todo.emptyAdd")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
        // 不给容器挂 identifier——会遮蔽内部按钮 identifier（周条同理）。
    }

    private var emptyCopy: (title: String, message: String?, showsAddButton: Bool) {
        if let selectedTag {
            return ("没有带「\(selectedTag)」标签的待办", "换个标签，或清除筛选看看", false)
        }
        switch scopeKind {
        case .day:
            if selectedDate.isToday {
                return (TodoFilter.emptyText(for: .today),
                        TodoFilter.emptyMessage(for: .today), true)
            }
            if calendar.isDateInTomorrow(selectedDate) {
                return (TodoFilter.emptyText(for: .tomorrow),
                        TodoFilter.emptyMessage(for: .tomorrow), true)
            }
            if selectedDate < Date().startOfDay {
                return ("这一天没有待办", "过去的日期只看记录，新建请回到今天", false)
            }
            return ("这一天暂无待办", "点右上角 + 提前安排这一天", true)
        case .all:
            return ("没有未完成待办", "在下方快速添加，或点右上角 + 新建", true)
        case .overdue:
            return (TodoFilter.emptyText(for: .overdue),
                    TodoFilter.emptyMessage(for: .overdue), false)
        case .done:
            return (TodoFilter.emptyText(for: .done),
                    TodoFilter.emptyMessage(for: .done), true)
        }
    }

    // MARK: - 行（含滑动 / 长按）

    private func todoRow(_ todo: Todo) -> some View {
        TodoListRow(
            todo: todo,
            suppressFailureBar: stateActionError != nil,
            phase: phase(for: todo),
            shakeTrigger: shakeTriggers[todo.persistentModelID, default: 0],
            onToggle: { toggle(todo) },
            onRetry: { toggle(todo) },
            onDismissFailure: { dismissFailure(todo) },
            onEdit: { editingTodo = todo }
        )
        .listRowBackground(Color.clear)
        .listRowSeparatorTint(V6Tokens.hairline)
        .listRowInsets(EdgeInsets(top: 0, leading: V6Tokens.Space.pageList,
                                  bottom: 0, trailing: V6Tokens.Space.pageList))
        .alignmentGuide(.listRowSeparatorLeading) { _ in V38TodoStyle.dividerLeading }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button {
                toggle(todo)
            } label: {
                Label(todo.isCompleted ? "标为未完成" : "完成",
                      systemImage: todo.isCompleted ? "arrow.uturn.backward" : "checkmark")
            }
            .tint(todo.isCompleted ? V6Tokens.ink2 : V6Tokens.accent)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                deletingTodo = todo
            } label: {
                Label("删除", systemImage: "trash")
            }
            if !todo.isCompleted {
                Button {
                    reschedule(todo, offsetDays: 1)
                } label: {
                    Label("改到明天", systemImage: "calendar.badge.clock")
                }
                .tint(V6Tokens.ink2)
            }
        }
        .contextMenu {
            Button("编辑待办", systemImage: "pencil") { editingTodo = todo }
            if !todo.isCompleted {
                Menu {
                    Button("今天") { reschedule(todo, offsetDays: 0) }
                    Button("明天") { reschedule(todo, offsetDays: 1) }
                    Button("下周") { reschedule(todo, offsetDays: 7) }
                    if todo.dueDate != nil {
                        Button("清除日期") { clearDueDate(todo) }
                    }
                } label: {
                    Label("改期", systemImage: "calendar")
                }
                Menu {
                    ForEach(TodoPriority.allCases) { level in
                        Button {
                            setPriority(todo, level)
                        } label: {
                            if todo.priorityLevel == level {
                                Label(level.label, systemImage: "checkmark")
                            } else {
                                Text(level.label)
                            }
                        }
                    }
                } label: {
                    Label("优先级", systemImage: "flag")
                }
            }
            Button("删除待办", systemImage: "trash", role: .destructive) {
                deletingTodo = todo
            }
            .accessibilityLabel("删除待办")
        }
    }

    // MARK: - 快速添加（D-6：默认今天，回车即存，可连续添加）

    private var quickAddBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus.circle")
                .font(.system(size: 20, weight: .regular))
                .foregroundStyle(V6Tokens.tertiaryInk)
                .accessibilityHidden(true)
            TextField(quickAddPlaceholder, text: $quickAddText)
                .font(.body)
                .foregroundStyle(V6Tokens.ink)
                .tint(V6Tokens.accent)
                .submitLabel(.done)
                .focused($quickAddFocused)
                .onSubmit { submitQuickAdd() }
                .accessibilityLabel("快速添加待办")
                .accessibilityHint("输入后回车保存，默认安排在今天")
                .accessibilityIdentifier("v61.todo.quickAdd")
            if !quickAddText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button {
                    submitQuickAdd()
                } label: {
                    Text("添加")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(V6Tokens.canvas)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 36)
                        .background(Capsule().fill(V6Tokens.ink))
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("添加待办")
                .accessibilityIdentifier("v61.todo.quickAddSubmit")
            }
        }
        .padding(.horizontal, V6Tokens.Space.pageList)
        .padding(.vertical, 8)
        .background(V6Tokens.surface)
        .overlay(alignment: .top) {
            Rectangle().fill(V6Tokens.hairline).frame(height: 0.5)
        }
    }

    private var quickAddPlaceholder: String {
        if scopeKind == .day && !selectedDate.isToday {
            return "快速添加（默认今天）"
        }
        return "快速添加，回车保存"
    }

    private func submitQuickAdd() {
        let title = quickAddText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        do {
            try TodoRepository(context: context).add(
                title: title,
                dueDate: TodoDayQuery.quickAddDueDate()
            )
            quickAddText = ""
            Haptic.success()
            announce("已添加：\(title)")
            // 保持聚焦，支持连续添加；若当前不在今天视图，切回今天让新项可见。
            if scopeKind != .day || !selectedDate.isToday {
                selectedDate = Date().startOfDay
                scopeKind = .day
            }
            quickAddFocused = true
        } catch {
            Haptic.error()
            mutationError = "待办未保存，请重试。"
        }
    }

    // MARK: - 显式改期 / 优先级（用户操作，经 Repository，失败回滚）

    private func reschedule(_ todo: Todo, offsetDays: Int) {
        let old = todo.dueDate
        todo.dueDate = TodoDayQuery.rescheduledDate(for: todo, offsetDays: offsetDays)
        do {
            try TodoRepository(context: context).update(todo)
            Haptic.light()
            announce("已改期")
        } catch {
            todo.dueDate = old
            Haptic.error()
            mutationError = "改期未保存，请重试。"
        }
    }

    private func clearDueDate(_ todo: Todo) {
        let old = todo.dueDate
        todo.dueDate = nil
        do {
            try TodoRepository(context: context).update(todo)
            Haptic.light()
            announce("已清除日期")
        } catch {
            todo.dueDate = old
            Haptic.error()
            mutationError = "操作未保存，请重试。"
        }
    }

    private func setPriority(_ todo: Todo, _ level: TodoPriority) {
        let old = todo.priority
        todo.priorityLevel = level
        do {
            try TodoRepository(context: context).update(todo)
            Haptic.light()
        } catch {
            todo.priority = old
            Haptic.error()
            mutationError = "优先级未保存，请重试。"
        }
    }

    // MARK: - 勾选回执状态机（原样复用，V61-076 资产）

    /// 行的当前勾选相位：有在途/失败状态机时以状态机为准，否则以已落库的模型态为准。
    private func phase(for todo: Todo) -> V38PageTogglePhase {
        toggleMachines[todo.persistentModelID]?.phase ?? .idle(isDone: todo.isCompleted)
    }

    /// 两段式勾选（规格 §2 / G5）：先渲染「保存中」，回写成功后才渲染完成态。
    /// 防重复点击：保存窗口内忽略同一项（失败态点按 = 重试，走同一入口）。
    private func toggle(_ todo: Todo) {
        let pid = todo.persistentModelID
        // 移出动画中的旧行仍可能接到点按；已不属于当前列表的行不能再次反转保存结果。
        // 已完成筛选中的真实可见行仍可正常标为未完成，失败行仍可重试。
        guard visibleTodos.contains(where: { $0.persistentModelID == pid }) else { return }
        guard !togglingIDs.contains(pid) else { return }
        let current = toggleMachines[pid] ?? V38PageMotionState(isDone: todo.isCompleted)
        guard let saving = V38TodoToggleFlow.begin(from: current) else { return }
        toggleMachines[pid] = saving
        togglingIDs.insert(pid)
        announce("正在保存")
        Task { @MainActor in
            let resolved = V38TodoToggleFlow.resolve(saving) {
                try UITestFailureInjection.throwIfRequested(.todoToggle)
                try TodoRepository(context: context).toggleComplete(todo)
            }
            if case .failed = resolved.phase {
                // 失败：回到未勾选态（模型未变），抖动 + 行内重试 + 既有失败 alert。
                toggleMachines[pid] = resolved
                togglingIDs.remove(pid)
                failedToggleTodo = todo
                Haptic.error()
                shakeTriggers[pid, default: 0] += 1
                announce("保存失败，可重试")
                stateActionError = "待办状态未改变，请重试。"
            } else {
                // 成功回执到达后才允许完成态渲染（模型已由 Repository 更新）。
                toggleMachines[pid] = resolved
                failedToggleTodo = nil
                if todo.isCompleted { Haptic.success() } else { Haptic.light() }
                announce("已保存")
                // 视觉层以完成态停留约 0.7s 后，再按过滤规则移出当前列表。
                lingeringIDs.insert(pid)
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    withAnimation(reduceMotion ? nil : V5Motion.animation(for: .settle, reduceMotion: false)) {
                        lingeringIDs.remove(pid)
                    }
                    togglingIDs.remove(pid)
                    toggleMachines[pid] = nil
                }
            }
        }
    }

    /// 放弃失败重试：状态机回到点按前的已确认态，行内失败条消失。
    private func dismissFailure(_ todo: Todo) {
        let pid = todo.persistentModelID
        toggleMachines[pid]?.dismissFailure()
        toggleMachines[pid] = nil
        if failedToggleTodo?.persistentModelID == pid { failedToggleTodo = nil }
    }

    /// VoiceOver 状态播报（保存中 / 已保存 / 保存失败可重试）。
    private func announce(_ message: String) {
        AccessibilityNotification.Announcement(message).post()
    }
}

// MARK: - 待办行（V6.1 B2：中性灰环 + 元信息仅有信息时显）
//
// 勾选圆：未完成中性灰环（不随优先级染色）；完成 accent 实心对勾（行内唯一绿）；
// 保存中转圈（不宣告成功）、失败红点 + 抖动 + 行内重试（回执口径不变）。
// 标题 body medium；元信息一行：逾期（warningInk + 逾期 N 天）/ 时间 /
// 高优先级旗帜 / 说明 / 图片标记，仅有信息时出现。已完成：标题 ink2 + 删除线、
// 元信息显完成时间，不做整行 opacity 弱化（V61-019）。行点击 = 编辑；
// 删除/改期/优先级走滑动与长按菜单。

private struct TodoListRow: View {
    let todo: Todo
    /// V3.9.1 P1-11:模态失败 Alert 在位时行内失败条隐藏,避免同一失败双通道重复提示;
    /// Alert 取消后状态机仍为 failed,行内条恢复(重试入口不丢)。
    var suppressFailureBar: Bool = false
    let phase: V38PageTogglePhase
    var shakeTrigger: Int = 0
    let onToggle: () -> Void
    let onRetry: () -> Void
    let onDismissFailure: () -> Void
    let onEdit: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isSaving: Bool {
        if case .saving = phase { return true }
        return false
    }

    /// 只有已落库确认的完成态才为 true —— 保存中/失败一律 false（G5）。
    private var showsChecked: Bool {
        if case .idle(let isDone) = phase { return isDone }
        return false
    }

    private var isFailed: Bool {
        if case .failed = phase { return true }
        return false
    }

    private var overdueDays: Int { TodoDayQuery.overdueDays(for: todo) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                toggleButton
                Button(action: onEdit) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(DisplayText.visible(todo.title, fallback: "待办事项"))
                            .font(.body.weight(.medium))
                            .foregroundStyle(showsChecked ? V6Tokens.ink2 : V6Tokens.ink)
                            .strikethrough(showsChecked, color: V6Tokens.ink2)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        if !metaItems.isEmpty {
                            metaLine
                        }
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                // 无障碍：合并标题 + 元信息（VoiceOver 不只读标题）。
                .accessibilityElement(children: .combine)
                .accessibilityHint("轻点编辑待办")
            }
            if isFailed && !suppressFailureBar { failureBar }
        }
        .padding(.vertical, 8)
        .frame(minHeight: V38TodoStyle.rowMinHeight)
        .modifier(V38ShakeEffect(
            travel: reduceMotion ? 0 : 6,
            animatableData: CGFloat(shakeTrigger)
        ))
        .animation(reduceMotion ? nil : V5Motion.animation(for: .micro, reduceMotion: false), value: shakeTrigger)
    }

    // MARK: 元信息

    private struct MetaItem: Identifiable {
        let id: Int
        let text: String
        let color: Color
        var icon: String? = nil
        var semibold: Bool = false
    }

    private var metaItems: [MetaItem] {
        var items: [MetaItem] = []
        if showsChecked {
            items.append(MetaItem(id: items.count, text: completedText, color: V6Tokens.ink2))
        } else {
            if overdueDays > 0 {
                items.append(MetaItem(id: items.count,
                                      text: "逾期 \(overdueDays) 天",
                                      color: V6Tokens.warningInk, semibold: true))
            }
            if let timeText {
                items.append(MetaItem(id: items.count, text: timeText,
                                      color: overdueDays > 0 ? V6Tokens.warningInk : V6Tokens.ink2))
            }
            if todo.priorityLevel == .high {
                items.append(MetaItem(id: items.count, text: "高优先级",
                                      color: V6Tokens.dangerText, icon: "flag.fill"))
            }
        }
        let detail = DisplayText.visible(todo.detail)
        if !detail.isEmpty {
            items.append(MetaItem(id: items.count, text: detail, color: V6Tokens.ink2))
        }
        if todo.imageData != nil {
            items.append(MetaItem(id: items.count, text: "图片",
                                  color: V6Tokens.ink2, icon: "photo"))
        }
        return items
    }

    private var metaLine: some View {
        HStack(spacing: 5) {
            ForEach(Array(metaItems.enumerated()), id: \.element.id) { index, item in
                if index > 0 {
                    Text("·").foregroundStyle(V6Tokens.tertiaryInk)
                }
                HStack(spacing: 3) {
                    if let icon = item.icon {
                        Image(systemName: icon)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    Text(item.text)
                        .lineLimit(1)
                }
                .foregroundStyle(item.color)
                .font(.footnote.weight(item.semibold ? .semibold : .regular))
            }
        }
        .lineLimit(1)
    }

    /// 时间文本：今天/明天带相对日，其它带月日；00:00 为全天（与 DayTimeLabel 同口径）。
    /// 无日期返回 nil（「待安排」分组已传达，不逐行重复）。
    private var timeText: String? {
        guard let due = todo.dueDate else { return nil }
        let hasClock = DayTimeLabel.hasClock(due)
        if due.isToday {
            return hasClock ? "今天 \(Fmt.time(due))" : "今天全天"
        }
        if Calendar.current.isDateInTomorrow(due) {
            return hasClock ? "明天 \(Fmt.time(due))" : "明天全天"
        }
        return DayTimeLabel.label(due, unscheduledText: "")
    }

    private var completedText: String {
        guard let done = todo.completedAt else { return "已完成" }
        if done.isToday { return "已完成 今天 \(Fmt.time(done))" }
        if Calendar.current.isDateInYesterday(done) {
            return "已完成 昨天 \(Fmt.time(done))"
        }
        return "已完成 \(Fmt.monthDayTime(done))"
    }


    // MARK: 勾选按钮与失败条

    private var toggleButton: some View {
        Button(action: onToggle) {
            ZStack {
                if isSaving {
                    ProgressView()
                        .controlSize(.small)
                } else if showsChecked {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 24, weight: .medium))
                        .foregroundStyle(V6Tokens.accent)
                } else {
                    Image(systemName: "circle")
                        .font(.system(size: 24, weight: .regular))
                        .foregroundStyle(V6Tokens.ink3)
                }
                if isFailed {
                    Circle()
                        .fill(V6Tokens.dangerText)
                        .frame(width: 10, height: 10)
                        .offset(x: 13, y: -13)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: V38TodoStyle.toggleHitSize, height: V38TodoStyle.toggleHitSize)
            .contentShape(Rectangle())
        }
        .buttonStyle(V38TodoToggleButtonStyle(reduceMotion: reduceMotion))
        .disabled(isSaving)
        .accessibilityLabel(todo.isCompleted ? "标为未完成" : "标为已完成")
        .accessibilityValue(accessibilityPhaseValue)
        .accessibilityIdentifier(V371AccessibilityID.todoToggle)
    }

    /// VoiceOver 状态值：与播报口径一致（正在保存 / 已保存结果 / 保存失败可重试）。
    private var accessibilityPhaseValue: String {
        if isSaving { return "正在保存" }
        if isFailed { return "保存失败，可重试" }
        return showsChecked ? "已完成" : "未完成"
    }

    /// 失败行内条：文案 + 重试 + 放弃（规格 §2；Reduce Motion 下以此静态条 + 红点传达）。
    private var failureBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(V6Tokens.dangerText)
            Text("保存失败，可重试")
                .foregroundStyle(V6Tokens.dangerText)
            Spacer()
            Button("重试", action: onRetry)
                .fontWeight(.bold)
                .foregroundStyle(V6Tokens.accent)
                .frame(minHeight: 44)
                .accessibilityIdentifier(V38TodoAccessibilityID.inlineRetry)
            Button("放弃", action: onDismissFailure)
                .foregroundStyle(V6Tokens.ink2)
                .frame(minHeight: 44)
                .accessibilityIdentifier(V38TodoAccessibilityID.inlineDismiss)
        }
        .font(.footnote)
        .padding(.leading, V38TodoStyle.dividerLeading)
        .transition(.opacity)
    }
}

/// 复选框按压反馈（规格 §2：按下 scale 0.92 → 弹回；Reduce Motion 时不缩放）。
private struct V38TodoToggleButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.92 : 1)
            .animation(V5Motion.animation(for: .press, reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
