import SwiftData
import SwiftUI

// MARK: - 日历（V3.8 重建 R3：Editorial + 日期锚点 Motion）
//
// 结构（MD §7 + `Docs/V38-Page-Motion-Spec.md` §3）：
// - 顶部 editorial 月份标题 + 当日事件/全天事项平面列表（细分割线）
// - 月历 Section：月份导航 + 月/周密度 chips + 状态点月历 + 当日详情行
// - 密度切换：选中格为几何锚点（matchedGeometryEffect 选中环滑移），
//   布局由 `V38ScheduleLayout` 纯函数决定，`selectedDate` 绝不漂移
// - 当日经营摘要（数据口径不变）
//
// 数据复用 CalendarAgenda + ScheduleAgenda；计算语义零改动（§15 受保护核心）。
// V3.8 改动仅限展示层与密度状态，业务链（toggle/导航路由/数据派生）与 V3.7.1 一致。
//
// V3.9.2 PR-K · 日历页 V39 化(仅视觉层,零业务链改动):
// - 今日 = 固定香槟金实心圆(heroGold) + 深墨字(heroInk),深浅系统同一份(WCAG ≈9:1)
// - 选中 = 自适应金环(V39Style.gold),与首页/经营页的金语言对齐
// - 密度 chips 激活 = 金底深墨字;「今天」按钮/「+」新增 = 金色操作色
// - 事项状态点/完成绿等状态色语义不变(绿=收入/完成,蓝=待办,橙=临期)
// - 红线:不动 V38ScheduleLayout 锚点/ghost 沉降/两段式勾选持久化。
//
// V6 Phase 2 第 1 批(仅视觉层):本页页面级视觉令牌收编至 V6Tokens——
// 画布 v6Canvas、金语言(goldToday/goldRing/goldInk)与操作色 calendarActionInk
// 改自 V6Tokens(与原 V5Tokens 转发逐值一致)、ink 阶文本、well 层级面、
// Radius.chip、Space(pageList/sectionGap/panelGap)。状态点语义色(绿=收入/
// 蓝=待办/橙=临期)与共享组件(GroupSurface/SectionHeader/TimedRow/WorkRow/
// V371Divider)不在本批迁移面;锚点布局/ghost 沉降/勾选状态机零改动。

struct ScheduleView: View {
    @Query private var todos: [Todo]
    @Query private var performances: [Performance]
    @Query private var expenses: [Expense]
    @Query private var expiryItems: [ExpiryItem]
    @Query private var customers: [CustomerRequest]
    @Query private var memos: [Memo]

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    /// V3.9 F1 修复：masthead 日期固定 30pt 在 AX3 下被星期副标题（.subheadline 随动）
    /// 反超致层级倒挂；改与首页日期数字同范式的 @ScaledMetric（relativeTo: .largeTitle）。
    @ScaledMetric(relativeTo: .largeTitle) private var mastheadDateSize: CGFloat = 30
    @State private var selectedDate = Date()
    @State private var currentMonth: Date = Date().startOfMonth
    /// V3.8 R3：月/周展示密度（纯视图状态；周密度只取月网格中选中日期
    /// 所在的既有周行，不构造周数据，不影响 selectedDate 语义）。
    @State private var density: V38ScheduleDensity = .month
    /// V3.8 R3：选中环 matched-geometry 命名空间（Spec §3 日期锚点）。
    @Namespace private var selectionAnchor
    @State private var expandedExpiry: Set<String> = []
    @State private var stateActionError: String?
    @State private var showCustomer = false
    @State private var showMemo = false
    @State private var showPerformance = false
    /// V3.8 P1-B1：日历页原生「+」新建待办，预填当前选中日期。
    @State private var showNewTodo = false
    /// V3.8 P1-B1：勾选待办复用 TodoView 的两段式持久化状态机（G5：持久化前不宣告成功）。
    @State private var toggleMachines: [PersistentIdentifier: V38PageMotionState] = [:]
    @State private var togglingIDs: Set<PersistentIdentifier> = []
    @State private var failedToggleTodo: Todo?
    /// V3.8 P1-B1：周密度 ghost 行「二次沉降」——锚点过渡完成后收起选中行上方的
    /// 透明占位行，消除月末第 5 周约 190pt 的稳态空白；过渡期间锚点不变量不受影响。
    @State private var weekGhostSettled = false
    @State private var ghostSettleTask: Task<Void, Never>?

    /// 周一起始（日程周条用）
    private var calendar: Calendar {
        var c = Calendar.current
        c.firstWeekday = 2 // 周一起始
        return c
    }

    /// 周日起始（月历网格用，对齐原 CalendarView / Android firstDayOfWeek = 0）
    private var monthCalendar: Calendar {
        var c = Calendar.current
        c.firstWeekday = 1
        return c
    }

    private var dayData: CalendarDayData {
        CalendarAgenda.dayData(
            date: selectedDate,
            todos: todos,
            performances: performances,
            expenses: expenses,
            expiryItems: expiryItems,
            customers: customers,
            memos: memos
        )
    }

    private var scheduleDay: ScheduleDay {
        let undated = todos.filter { !$0.isCompleted && $0.dueDate == nil }
        var day = ScheduleAgenda.make(from: dayData, undatedTodos: undated)
        // P1-1：已完成项按 completedAt 归属当天（与首页「今日已完成」同一事实源），
        // 分类逻辑在 ScheduleAgenda 纯函数内（可单测）；
        // 不改 CalendarAgenda.dayData / eventFlags 口径。
        let done = ScheduleAgenda.completedTodosForDay(
            todos.filter(\.isCompleted), date: selectedDate, calendar: calendar
        )
        day.timedEvents += done.timed

        // P1-1：补齐「当天完成、但配送时间不在今天」的 done 配送（去重 dayData 已收录项），
        // 保证首页今日完成计数点进来后每一项都能在当天日程追踪到。
        let existingDeliveryIDs = Set(
            day.timedEvents.map(\.id)
            + day.allDay.deliveries.map { "delivery-\($0.notificationID)" }
        )
        let doneDeliveries = ScheduleAgenda.completedDeliveriesForDay(
            customers,
            date: selectedDate,
            alreadyIncludedIDs: existingDeliveryIDs,
            calendar: calendar
        )
        day.timedEvents += doneDeliveries.timed
        day.timedEvents.sort { $0.date < $1.date }
        day.allDay.todos += done.allDay
        day.allDay.deliveries += doneDeliveries.allDay
        return day
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: V6Tokens.Space.sectionGap) {
                masthead
                timelineSection
                allDaySection
                monthSection
                summarySection
                V371ScrollEndMarker(identifier: V371AccessibilityID.scrollEndCalendar)
            }
            .padding(.horizontal, V6Tokens.Space.pageList)
            .padding(.top, 8)
            .padding(.bottom, V6Tokens.Space.sectionGap)
            .animation(reduceMotion ? nil : V5Motion.fade, value: selectedDate)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier(V371AccessibilityID.screenCalendar)
        .v6Canvas()
        // V3.8.1 P0-2：共享浮动 Tab 栏底部避让（safeAreaInset，非内容内 Spacer）。
        .v32PageBottomInset()
        .alert("操作失败", isPresented: Binding(get: { stateActionError != nil }, set: { if !$0 { stateActionError = nil } })) {
            Button("重试") {
                stateActionError = nil
                if let todo = failedToggleTodo { toggleTodo(todo) }
            }
            .accessibilityIdentifier(V371AccessibilityID.reliabilityRetry)
            Button("知道了", role: .cancel) {
                stateActionError = nil
                failedToggleTodo = nil
            }
        } message: { Text(stateActionError ?? "事项状态未改变，请重试") }
        .navigationTitle("日历")
        .navigationBarTitleDisplayMode(.inline)
        // V3.8 P1-B1：原生「+」新建待办（预填选中日期），与待办页同款 44pt 触点。
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showNewTodo = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(V6Tokens.calendarActionInk)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("新增待办")
                .accessibilityIdentifier(V371AccessibilityID.todoAdd)
            }
        }
        .sheet(isPresented: $showNewTodo) {
            TodoEditorSheet(todo: nil, initialDate: selectedDate)
        }
        .navigationDestination(isPresented: $showCustomer) { CustomerView() }
        .navigationDestination(isPresented: $showMemo) { MemoView() }
        .navigationDestination(isPresented: $showPerformance) { PerformanceView() }
        .onChange(of: selectedDate) { _, newValue in
            // 周条选中跨月日期时，月历网格跟随到该月（仅视图状态同步，不改计算语义）
            currentMonth = newValue.startOfMonth
            // 周密度下锚点行变化：重新走一次 ghost 沉降节奏（先展开锚定再收起）。
            if density == .week { settleWeekGhosts() }
        }
        .onChange(of: density) { _, newValue in
            if newValue == .week {
                settleWeekGhosts()
            } else {
                ghostSettleTask?.cancel()
                weekGhostSettled = false
            }
        }
        .onDisappear { ghostSettleTask?.cancel() }
    }

    // MARK: - Editorial 顶部（月标题 + 轻量周日期 strip）

    private var masthead: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 3) {
                Text(selectedDate, format: .dateTime.month(.wide).day().locale(Locale(identifier: "zh_CN")))
                    // V5 Phase 3 第 3 批字体分诊：报头日期属数据展示（数字领衔、
                    // 中英混排），Georgia 无中文字形会造成混排不一致，
                    // 由衬线轨迁系统数字轨；字号仍由 @ScaledMetric 驱动（F1 修复本质不变）。
                    .font(.system(size: mastheadDateSize, weight: .bold).monospacedDigit())
                    .foregroundStyle(V6Tokens.ink)
                Text(scheduleWeekdayText(selectedDate))
                    .font(.subheadline)
                    .foregroundStyle(V6Tokens.tertiaryInk)
            }
            Spacer(minLength: 8)
            Button("今天") {
                Haptic.selection()
                selectedDate = Date()
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(V6Tokens.calendarActionInk)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(.thinMaterial, in: Capsule(style: .continuous))
            .buttonStyle(.plain)
            .frame(minHeight: 44)
            .accessibilityLabel("回到今天")
        }
    }

    // MARK: - 当日事件（TimedRow）

    @ViewBuilder
    private var timelineSection: some View {
        // P1：当日聚合只取一次（scheduleDay 每引用一次就会重跑一遍全表过滤）。
        let day = scheduleDay
        if !day.timedEvents.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader("当日时间")
                GroupSurface {
                    ForEach(Array(day.timedEvents.enumerated()), id: \.element.id) { index, event in
                        if index > 0 { V371Divider() }
                        timedEventRow(event)
                    }
                }
            }
            // V3.8 R3：切换日期时事项列表 contentChange 交叉淡入，不整列闪烁（Spec §3）
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private func timedEventRow(_ event: ScheduleEvent) -> some View {
        switch event {
        case .todo(let todo):
            TimedRow(
                time: Fmt.time(event.date),
                title: eventTitle(event),
                subtitle: eventSubtitle(event),
                accent: todo.isCompleted ? V371.Colors.gray : V371.Colors.blue,
                action: { toggleTodo(todo) }
            ) {
                scheduleToggleIcon(for: todo)
            }
            .accessibilityHint(todo.isCompleted ? "已完成，轻点标记为未完成" : "轻点标记为完成")
        case .delivery(_, let date):
            TimedRow(
                time: Fmt.time(date),
                title: eventTitle(event),
                subtitle: eventSubtitle(event),
                accent: V371.Colors.blue,
                action: { showCustomer = true }
            ) {
                V371Chevron()
            }
            .accessibilityHint("轻点查看客户配送")
        }
    }

    // MARK: - 全天事项（WorkRow）

    @ViewBuilder
    private var allDaySection: some View {
        // P1：scheduleDay 是计算属性（两次全表 filter + 聚合 + 排序），
        // 原实现经 4 个计算属性 + 3 处内联各跑一遍，这里取一次复用。
        let day = scheduleDay
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("全天事项") {
                if !day.allDay.isEmpty {
                    Text(allDayCount(day))
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V6Tokens.tertiaryInk)
                }
            }

            if day.allDay.isEmpty && day.timedEvents.isEmpty {
                // V3.8 P1-C1：空态统一为 EmptyState（清晰标题 + 一句行动指引），
                // 与待办/经营页同一组件；行动指引指向本页新增的「+」入口。
                EmptyState(
                    icon: "sun.max",
                    title: "该日期暂无事项",
                    message: "点右上角 +，把安排放到这一天"
                )
                .padding(.vertical, 8)
                .accessibilityElement(children: .combine)
            } else if !day.allDay.isEmpty {
                GroupSurface {
                    VStack(spacing: 0) {
                        ForEach(day.allDay.todos, id: \.persistentModelID) { todo in
                            allDayTodoRow(todo)
                            if todo.persistentModelID != day.allDay.todos.last?.persistentModelID
                                || !day.allDay.deliveries.isEmpty || !day.allDay.expiry.isEmpty || !day.allDay.memos.isEmpty {
                                V371Divider()
                            }
                        }
                        ForEach(day.allDay.deliveries, id: \.persistentModelID) { request in
                            allDayDeliveryRow(request)
                            if request.persistentModelID != day.allDay.deliveries.last?.persistentModelID
                                || !day.allDay.expiry.isEmpty || !day.allDay.memos.isEmpty {
                                V371Divider()
                            }
                        }
                        ForEach(day.allDay.expiry, id: \.persistentModelID) { item in
                            expiryRow(item)
                            if item.persistentModelID != day.allDay.expiry.last?.persistentModelID || !day.allDay.memos.isEmpty {
                                V371Divider()
                            }
                        }
                        ForEach(day.allDay.memos, id: \.persistentModelID) { memo in
                            allDayMemoRow(memo)
                            if memo.persistentModelID != day.allDay.memos.last?.persistentModelID {
                                V371Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    private func allDayCount(_ day: ScheduleDay) -> String {
        let n = day.allDay.todos.count
            + day.allDay.deliveries.count
            + day.allDay.expiry.count
            + day.allDay.memos.count
        return "\(n) 项"
    }

    private func allDayTodoRow(_ todo: Todo) -> some View {
        WorkRow(
            icon: todo.isCompleted ? "checkmark.circle.fill" : "circle",
            iconColor: todo.isCompleted ? V371.Colors.green : V371.Colors.blue,
            title: DisplayText.visible(todo.title, fallback: "待办事项"),
            subtitle: (todo.priority >= TodoPriority.high.rawValue && !todo.isCompleted) ? "高优先级" : nil,
            action: { toggleTodo(todo) }
        ) {
            EmptyView()
        }
        .accessibilityHint(todo.isCompleted ? "已完成，轻点标记为未完成" : "轻点标记为完成")
    }

    private func allDayDeliveryRow(_ request: CustomerRequest) -> some View {
        let done = request.statusEnum == .done
        return WorkRow(
            icon: done ? "checkmark.circle.fill" : "box.truck.fill",
            iconColor: done ? V371.Colors.green : V371.Colors.blue,
            title: request.displayTitle,
            subtitle: request.displaySubtitle.isEmpty ? "客户配送" : request.displaySubtitle,
            action: { showCustomer = true }
        ) {
            V371Chevron()
        }
    }

    private func allDayMemoRow(_ memo: Memo) -> some View {
        WorkRow(
            icon: "note.text",
            iconColor: V371.Colors.gray,
            title: memo.title,
            subtitle: memo.content,
            action: { showMemo = true }
        ) {
            V371Chevron()
        }
    }

    /// 临期行默认折叠，点击展开备注/照片
    private func expiryRow(_ item: ExpiryItem) -> some View {
        let isExpanded = expandedExpiry.contains(item.notificationID)
        let days = item.daysLeft(from: selectedDate)

        return VStack(spacing: 0) {
            WorkRow(
                icon: "hourglass",
                iconColor: V371.Colors.orange,
                title: "\(DisplayText.visible(item.name, fallback: "临期商品")) × \(item.quantity)",
                subtitle: expiryHint(days),
                action: {
                    withAnimation(reduceMotion ? nil : V5Motion.animation(for: .present, reduceMotion: false)) {
                        if isExpanded { expandedExpiry.remove(item.notificationID) } else { expandedExpiry.insert(item.notificationID) }
                    }
                }
            ) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(V6Tokens.tertiaryInk)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
            }

            if isExpanded {
                VStack(alignment: .leading, spacing: 10) {
                    if !item.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Text(DisplayText.visible(item.note, fallback: "退货备注"))
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.secondaryInk)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: V6Tokens.Radius.chip, style: .continuous)
                                    .fill(V6Tokens.well)
                            )
                    }
                    if let data = item.imageData, let image = UIImage(data: data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(maxWidth: .infinity)
                            .frame(height: 140)
                            .clipped()
                            .clipShape(RoundedRectangle(cornerRadius: V6Tokens.Radius.chip, style: .continuous))
                    }
                }
                .padding(.horizontal, V6Tokens.Space.panelGap)
                .padding(.bottom, 12)
            }
        }
    }

    private func expiryHint(_ days: Int) -> String {
        if days < 0 { return "已临期 \(abs(days)) 天" }
        if days == 0 { return "今天临期" }
        return "\(days) 天后到期"
    }

    /// V3.8 P1-B1：勾选待办复用 TodoView 同款两段式状态机（V38TodoToggleFlow +
    /// V38PageMotionState，G5：持久化完成前不宣告成功）。
    /// 保存中 → 行图标转圈；失败 → alert 重试（行内模型态未变，绝不显示已完成）。
    private func phase(for todo: Todo) -> V38PageTogglePhase {
        toggleMachines[todo.persistentModelID]?.phase ?? .idle(isDone: todo.isCompleted)
    }

    private func toggleTodo(_ todo: Todo) {
        let pid = todo.persistentModelID
        guard !togglingIDs.contains(pid) else { return }
        let current = toggleMachines[pid] ?? V38PageMotionState(isDone: todo.isCompleted)
        guard let saving = V38TodoToggleFlow.begin(from: current) else { return }
        toggleMachines[pid] = saving
        togglingIDs.insert(pid)
        AccessibilityNotification.Announcement("正在保存").post()
        Task { @MainActor in
            let resolved = V38TodoToggleFlow.resolve(saving) {
                try UITestFailureInjection.throwIfRequested(.todoToggle)
                try TodoRepository(context: modelContext).toggleComplete(todo)
            }
            toggleMachines[pid] = resolved
            if case .failed = resolved.phase {
                togglingIDs.remove(pid)
                failedToggleTodo = todo
                Haptic.error()
                AccessibilityNotification.Announcement("保存失败，可重试").post()
                stateActionError = "事项状态未改变，请重试。"
            } else {
                failedToggleTodo = nil
                if todo.isCompleted { Haptic.success() } else { Haptic.light() }
                AccessibilityNotification.Announcement("已保存").post()
                // 短暂暂留后清理状态机（行渲染回归已落库的模型态）。
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 700_000_000)
                    togglingIDs.remove(pid)
                    toggleMachines[pid] = nil
                }
            }
        }
    }

    /// V3.8 P1-B1：周密度 ghost 行二次沉降。锚点过渡（contentChange 时序）完成后，
    /// 再以动画收起选中行上方的透明占位行——过渡期间选中格位置不变量不受影响，
    /// 稳态下不再留大片空白（月末第 5 周场景约 190pt）。
    private func settleWeekGhosts() {
        ghostSettleTask?.cancel()
        weekGhostSettled = false
        ghostSettleTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 500_000_000)
            guard !Task.isCancelled else { return }
            withAnimation(reduceMotion ? nil : V5Motion.animation(for: .settle, reduceMotion: false)) {
                weekGhostSettled = true
            }
        }
    }

    // MARK: - 月历 Section（月份导航 + 状态点月历 + 当日详情；整月能力保留）

    private var monthSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("月历")
            VStack(spacing: 0) {
                monthNavigator
                    .padding(.bottom, 4)
                // V3.9 F1 修复：密度切换在无障碍字号下此前整段缺失（AX3 下根本找不到），
                // 现两档均渲染；无障碍列表同步响应 density（周档只列选中周行，与网格同模型）。
                densityChips
                    .padding(.bottom, 2)
                if dynamicTypeSize.isAccessibilitySize {
                    accessibleMonthList
                        .padding(.vertical, 6)
                } else {
                    weekdayHeader
                    monthGrid
                        .padding(.vertical, 6)
                }
                V371Divider(leading: 0)
                dayDetail
                    .padding(.bottom, 6)
            }
        }
    }

    // MARK: - V3.8 R3 月/周密度切换（chip 样式）

    /// 月/周密度 chips。只切换网格展示密度：
    /// 周密度展示月网格中选中日期所在的既有周行，`selectedDate` 不变、
    /// 选中格位置不变（Spec §3 锚点模型，实现见 `V38ScheduleLayout`）。
    private var densityChips: some View {
        HStack {
            Spacer(minLength: 8)
            HStack(spacing: 2) {
                densityChip(.month, title: "月", label: "月视图")
                densityChip(.week, title: "周", label: "周视图")
            }
            .padding(3)
            .background(Capsule(style: .continuous).fill(V6Tokens.well))
        }
    }

    private func densityChip(_ value: V38ScheduleDensity, title: String, label: String) -> some View {
        let isActive = density == value
        return Button {
            Haptic.selection()
            withAnimation(reduceMotion ? nil : V5Motion.animation(for: .toggle, reduceMotion: false)) {
                density = value
            }
        } label: {
            Text(title)
                .font(.subheadline.weight(.semibold))
                // 金底配深墨字(P0-2 口径),不用白字:浅色档金偏浅,白字对比不足。
                .foregroundStyle(isActive ? V6Tokens.goldInk : V6Tokens.secondaryInk)
                .padding(.horizontal, 16)
                .frame(minHeight: 36)
                .background {
                    if isActive {
                        Capsule(style: .continuous).fill(V6Tokens.goldToday)
                            .overlay(Capsule().strokeBorder(V6Tokens.goldRing, lineWidth: 1))
                    }
                }
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.vertical, 4) // 命中区 ≥44pt（36 + 上下各 4）
        .accessibilityLabel(label)
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .accessibilityIdentifier(value == .month ? "v38.schedule.density.month" : "v38.schedule.density.week")
    }

    private var monthNavigator: some View {
        HStack {
            monthButton("chevron.left", label: density == .week ? "上一周" : "上个月") {
                navigatePeriod(by: -1)
            }
            Spacer()
            // 周密度下标题跟随选中日期所在月；月密度下为网格月份。
            Text(density == .week ? selectedDate : currentMonth, format: .dateTime.year().month(.wide).locale(Locale(identifier: "zh_CN")))
                .font(V371.Typography.sectionTitle)
                .foregroundStyle(V6Tokens.ink)
            Spacer()
            monthButton("chevron.right", label: density == .week ? "下一周" : "下个月") {
                navigatePeriod(by: 1)
            }
        }
    }

    /// 周期导航：月密度按月移动网格（选中日期不变，V3.7.1 原行为）；
    /// 周密度按周移动选中日期（标准周视图行为，月份由 onChange 同步跟随）。
    private func navigatePeriod(by direction: Int) {
        withAnimation(reduceMotion ? nil : V5Motion.animation(for: .toggle, reduceMotion: false)) {
            switch density {
            case .month:
                currentMonth = monthCalendar.date(byAdding: .month, value: direction, to: currentMonth) ?? currentMonth
            case .week:
                selectedDate = calendar.date(byAdding: .day, value: 7 * direction, to: selectedDate) ?? selectedDate
            }
        }
    }

    private func monthButton(_ icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptic.light()
            action()
        } label: {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(V6Tokens.secondaryInk)
                .frame(width: 44, height: 44)
                .background(Circle().fill(V6Tokens.well))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var weekdayHeader: some View {
        HStack(spacing: 2) {
            ForEach(["日", "一", "二", "三", "四", "五", "六"], id: \.self) { day in
                Text(day)
                    .font(V371.Typography.rowSubtitle)
                    .foregroundStyle(V6Tokens.tertiaryInk)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
        }
    }

    /// V3.8 R3 网格：按周行渲染（不用 LazyVGrid），密度形态由
    /// `V38ScheduleLayout` 纯函数决定 —— 选中格 (row, col) 在月/周密度下
    /// 恒定，选中行上方行保留高度（ghost）、下方行收起（collapsed），
    /// 容器高度过渡不引起选中格位移（Spec §3 锚点 ≤1pt）。
    private var monthGrid: some View {
        // 周密度锚定选中日期所在月；月密度展示导航月份（V3.7.1 原语义）。
        let gridMonth = density == .week ? selectedDate : currentMonth
        let rows = V38ScheduleLayout.rows(
            month: gridMonth,
            calendar: monthCalendar,
            selectedDate: selectedDate,
            density: density
        )
        return VStack(spacing: 4) {
            ForEach(rows, id: \.index) { row in
                weekRowView(row)
            }
        }
        // 注意：不给网格容器挂 accessibilityIdentifier——iOS 26/27 实证
        // （R1 commit 7b92d3b）：容器 identifier 会遮蔽其内部按钮的
        // identifier。此前这里挂 `v38.schedule.grid` 导致全部日期格按钮的
        // `v38.schedule.day.*` 在无障碍树中不可见（run 39794952408 实测
        // 5 个断言失败）。网格几何基准由 UI 测试改用密度 chip 元素作地标。
    }

    @ViewBuilder
    private func weekRowView(_ row: V38ScheduleLayout.WeekRow) -> some View {
        // V3.8 P1-B1：沉降后的展示形态由纯函数决定（过渡期 ghost 保留高度锚定，
        // settleWeekGhosts 完成后收起，消除稳态空白）。
        let presentation = V38ScheduleLayout.settledPresentation(
            for: row, density: density, weekSettled: weekGhostSettled
        )
        return HStack(spacing: 2) {
            ForEach(Array(row.cells.enumerated()), id: \.offset) { _, date in
                if let date {
                    dayCell(date)
                } else {
                    Color.clear
                        .frame(maxWidth: .infinity)
                        .frame(height: V38ScheduleStyle.cellHeight)
                }
            }
        }
        .frame(height: presentation == .collapsed ? 0 : V38ScheduleStyle.cellHeight)
        .opacity(presentation == .full ? 1 : 0)
        .clipped()
        .allowsHitTesting(presentation == .full)
        .accessibilityHidden(presentation != .full)
    }

    /// V3.8 P1-B1：时间线行的勾选图标按相位渲染（与待办页同口径）——
    /// 保存中转圈（不宣告成功）、已确认完成绿对勾、失败红点角标。
    @ViewBuilder
    private func scheduleToggleIcon(for todo: Todo) -> some View {
        let togglePhase = phase(for: todo)
        ZStack {
            if case .saving = togglePhase {
                ProgressView()
                    .controlSize(.small)
            } else if case .idle(let isDone) = togglePhase, isDone {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(V371.Colors.green)
            } else {
                Image(systemName: "circle")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(V6Tokens.tertiaryInk)
            }
            if case .failed = togglePhase {
                Circle()
                    .fill(V371.Colors.red)
                    .frame(width: 10, height: 10)
                    .offset(x: 13, y: -13)
            }
        }
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
    }

    /// V3.8 R3 日期格：大日期数字 + 真实事项状态点；
    /// 今日 = 定案金圆 #D4A017（浅底带 1pt 金环 #B8860B）；选中 = 金环 #B8860B（matchedGeometryEffect 以格为锚滑移）。
    @ViewBuilder
    private func dayCell(_ date: Date) -> some View {
        let isSelected = date.isSameDay(as: selectedDate)
        let isToday = date.isToday
        let flags = eventFlags(for: date)
        Button {
            withAnimation(V38ScheduleStyle.selectionAnimation(reduceMotion: reduceMotion)) {
                selectedDate = date
            }
            Haptic.light()
        } label: {
            ZStack {
                if isToday {
                    // V4.0:今日 = 定案金圆 #D4A017 + 深墨数字——深浅系统同色。
                    // 浅底金圆必须带 1pt 金环（01 §9），未选中时补 1pt 金环；选中时用 1.5pt 深墨环。
                    Circle().fill(V6Tokens.goldToday)
                        .frame(width: 40, height: 40)
                } else if isSelected {
                    Circle().fill(V6Tokens.goldRing.opacity(0.14))
                        .frame(width: 40, height: 40)
                }
                if isToday && !isSelected {
                    // 浅底金圆 1pt 金环（01 §9）。
                    Circle()
                        .strokeBorder(V6Tokens.goldRing, lineWidth: 1)
                        .frame(width: 40, height: 40)
                }
                if isSelected {
                    // 选中环:全网格唯一实例,切换选中日期时滑到新格,格子 frame 不变。
                    // 金环;今日选中时用深墨环(金底上可见)。
                    Circle()
                        .strokeBorder(isToday ? V6Tokens.goldInk : V6Tokens.goldRing, lineWidth: 1.5)
                        .frame(width: 40, height: 40)
                        .matchedGeometryEffect(id: "v38.schedule.selectionRing", in: selectionAnchor)
                }
                VStack(spacing: 2) {
                    Text("\(monthCalendar.component(.day, from: date))")
                        .font(isSelected || isToday ? V38ScheduleStyle.dayNumberFontEmphasized : V38ScheduleStyle.dayNumberFont)
                        .foregroundStyle(isToday ? V6Tokens.goldInk : (isSelected ? V6Tokens.ink : V6Tokens.secondaryInk))
                    HStack(spacing: 2) {
                        if flags.hasRevenue { ScheduleEventDot(color: V371.Colors.green) }
                        if flags.hasTodo { ScheduleEventDot(color: V371.Colors.blue) }
                        if flags.hasExpiry { ScheduleEventDot(color: V371.Colors.orange) }
                        if flags.hasCustomer { ScheduleEventDot(color: V371.Colors.gray) }
                        if flags.hasMemo { ScheduleEventDot(color: V6Tokens.tertiaryInk) }
                    }
                    .frame(height: 4)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: V38ScheduleStyle.cellHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(calendarAccessibilityLabel(date: date, flags: flags))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("v38.schedule.day.\(Self.isoDateString(date))")
    }

    /// UI 测试定位用的稳定日期标识（yyyy-MM-dd，本地时区）。
    /// P1：月网格每帧要渲染 30-42 格，原实现每格新建 DateFormatter（约 0.1ms/次），
    /// 改为静态缓存（与 `Fmt` 同一策略；仅在主线程使用）。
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

    /// 无障碍列表的日期范围：月档列整月；周档只列选中日期所在周行
    ///（与网格同取 V38ScheduleLayout.rows 的选中行，保证两档口径一致）。
    private var accessibleListDates: [Date] {
        guard density == .week else { return monthDates(for: currentMonth) }
        let rows = V38ScheduleLayout.rows(
            month: selectedDate, calendar: monthCalendar,
            selectedDate: selectedDate, density: .week
        )
        if let selectedRow = rows.first(where: \.containsSelectedDate) {
            return selectedRow.cells.compactMap { $0 }
        }
        return monthDates(for: currentMonth)
    }

    /// 辅助功能字号改用纵向日期列表，避免七列网格挤压；日期选择与详情仍复用同一状态。
    private var accessibleMonthList: some View {
        LazyVStack(spacing: 0) {
            ForEach(accessibleListDates, id: \.self) { date in
                let flags = eventFlags(for: date)
                Button {
                    withAnimation(reduceMotion ? nil : V5Motion.fade) {
                        selectedDate = date
                    }
                    Haptic.light()
                } label: {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(date, format: .dateTime.day().weekday(.wide).locale(Locale(identifier: "zh_CN")))
                                .font(V371.Typography.rowTitle)
                                .foregroundStyle(V6Tokens.ink)
                            Text(flags.accessibilitySummary)
                                .font(V371.Typography.rowSubtitle)
                                .foregroundStyle(V6Tokens.secondaryInk)
                                .multilineTextAlignment(.leading)
                        }
                        Spacer(minLength: 8)
                        if date.isSameDay(as: selectedDate) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(V6Tokens.calendarActionInk)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(.horizontal, V6Tokens.Space.panelGap)
                    .padding(.vertical, 12)
                    .frame(minHeight: 60)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(calendarAccessibilityLabel(date: date, flags: flags))
                .accessibilityAddTraits(date.isSameDay(as: selectedDate) ? .isSelected : [])

                if date != accessibleListDates.last { V371Divider() }
            }
        }
    }

    private func monthDates(for month: Date) -> [Date] {
        V38ScheduleLayout.gridDates(month: month, calendar: monthCalendar).compactMap { $0 }
    }

    private func eventFlags(for date: Date) -> CalendarAgenda.EventFlags {
        CalendarAgenda.eventFlags(
            date: date,
            todos: todos,
            performances: performances,
            expenses: expenses,
            expiryItems: expiryItems,
            customers: customers,
            memos: memos
        )
    }

    private func calendarAccessibilityLabel(date: Date, flags: CalendarAgenda.EventFlags) -> String {
        let dateText = date.formatted(.dateTime.month().day().weekday(.wide).locale(Locale(identifier: "zh_CN")))
        let todayText = date.isToday ? "，今天" : ""
        return "\(dateText)\(todayText)，\(flags.accessibilitySummary)"
    }

    // MARK: - 当日详情（去玻璃卡，保留行 + hairline）

    private var detailItems: [ScheduleDetailItem] {
        var items: [ScheduleDetailItem] = []
        if !dayData.revenues.isEmpty || !dayData.expenses.isEmpty {
            items.append(ScheduleDetailItem(
                dotColor: V371.Colors.green,
                label: "营业额 / 收支",
                sublabel: "收入 \(dayData.revenues.count) 笔 · 支出 \(dayData.expenses.count) 笔",
                rightText: "¥\(Fmt.groupedInt(dayData.revenueTotal))",
                rightColor: V371.Colors.blue
            ))
        }
        if !dayData.todos.isEmpty {
            let summary = dayData.todos.prefix(2).map { todo in
                // P1-3：nil / 00:00 → 全天，不出现 00:00
                "\(DayTimeLabel.label(todo.dueDate, unscheduledText: "全天")) \(todo.title)"
            }.joined(separator: " · ")
            items.append(ScheduleDetailItem(dotColor: V371.Colors.blue, label: "待办事项", sublabel: summary, rightText: "", rightColor: V6Tokens.ink))
        }
        if !dayData.memos.isEmpty {
            let summary = dayData.memos.prefix(2).map(\.title).joined(separator: " · ")
            items.append(ScheduleDetailItem(dotColor: V6Tokens.tertiaryInk, label: "记录", sublabel: summary, rightText: "", rightColor: V6Tokens.ink))
        }
        if !dayData.expiry.isEmpty {
            let summary = dayData.expiry.prefix(2).map { "\($0.name) ×\($0.quantity)" }.joined(separator: " · ")
            items.append(ScheduleDetailItem(dotColor: V371.Colors.orange, label: "临期提醒", sublabel: summary, rightText: "", rightColor: V6Tokens.ink))
        }
        if !dayData.customers.isEmpty {
            let summary = dayData.customers.prefix(2).map { request in
                let info = CustomerDeliveryStorage.decode(request.customer)
                // P1-2：只表达配送时间，不与状态冲突
                let time = info.deliveryTime.map(Fmt.time) ?? "未设配送时间"
                let address = DisplayText.visible(request.roomOrAddress, fallback: DisplayText.visible(info.legacyCustomer ?? "", fallback: "客户配送"))
                return "\(time) \(address)"
            }.joined(separator: " · ")
            items.append(ScheduleDetailItem(dotColor: V371.Colors.gray, label: "客户需求", sublabel: summary, rightText: "", rightColor: V6Tokens.ink))
        }
        return items
    }

    private var dayDetail: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(calendar.component(.month, from: selectedDate))月\(calendar.component(.day, from: selectedDate))日 · \(scheduleWeekdayText(selectedDate))")
                .font(V371.Typography.rowTitle)
                .foregroundStyle(V6Tokens.ink)
                .padding(.horizontal, V6Tokens.Space.panelGap)
                .padding(.vertical, 12)

            if detailItems.isEmpty {
                Text("当天暂无经营记录")
                    .font(V371.Typography.rowSubtitle)
                    .foregroundStyle(V6Tokens.tertiaryInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, V6Tokens.Space.panelGap)
                    .padding(.bottom, 14)
            } else {
                ForEach(Array(detailItems.enumerated()), id: \.offset) { index, item in
                    if index > 0 { V371Divider(leading: V6Tokens.Space.panelGap) }
                    HStack(spacing: 10) {
                        Circle()
                            .fill(item.dotColor)
                            .frame(width: 8, height: 8)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.label)
                                .font(V371.Typography.rowTitle)
                                .foregroundStyle(V6Tokens.ink)
                            Text(item.sublabel)
                                .font(V371.Typography.rowSubtitle)
                                .foregroundStyle(V6Tokens.tertiaryInk)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        if !item.rightText.isEmpty {
                            Text(item.rightText)
                                .font(V371.Typography.rowTitle)
                                .foregroundStyle(item.rightColor)
                        }
                    }
                    .padding(.horizontal, V6Tokens.Space.panelGap)
                    .padding(.vertical, 12)
                    .frame(minHeight: 44)
                }
            }
        }
    }

    private func scheduleWeekdayText(_ date: Date) -> String {
        let symbols = ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"]
        let index = Calendar.current.component(.weekday, from: date) - 1
        guard symbols.indices.contains(index) else { return "" }
        return symbols[index]
    }

    // MARK: - 当日经营摘要（不逐笔列流水；数据口径不变）

    /// ViewBuilder 内不允许局部 let 声明，摘要数据上提到计算属性。
    private var summaryData: ScheduleDaySummary { scheduleDay.summary }

    @ViewBuilder
    private var summarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader("当日经营")
            GroupSurface {
                WorkRow(
                    icon: "chart.bar.fill",
                    iconColor: V371.Colors.green,
                    title: "收支概览",
                    subtitle: "收入 ¥\(Fmt.groupedAmount(summaryData.revenue)) · 支出 ¥\(Fmt.groupedAmount(summaryData.expense))",
                    action: { showPerformance = true }
                ) {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("¥" + Fmt.groupedAmount(summaryData.net))
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(V6Tokens.ink)
                        Text("净额")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                    }
                }
            }
        }
    }

    // MARK: - 事件展示辅助（语义沿用原 ScheduleView）

    private func eventTitle(_ event: ScheduleEvent) -> String {
        switch event {
        case .todo(let todo): return DisplayText.visible(todo.title, fallback: "待办事项")
        case .delivery(let request, _): return request.displayTitle
        }
    }

    private func eventSubtitle(_ event: ScheduleEvent) -> String {
        switch event {
        case .todo(let todo):
            return DisplayText.visible(todo.detail, fallback: todo.priorityLevel.label)
        case .delivery(let request, _):
            let parts = [
                request.displayCustomerName,
                DisplayText.visible(request.roomOrAddress),
                request.statusEnum.rawValue
            ].filter { !$0.isEmpty }
            return parts.joined(separator: " · ")
        }
    }
}

// MARK: - 事项状态点（日期格内，颜色沿用 V371 语义色：收入/待办/临期/客户/备忘）

private struct ScheduleEventDot: View {
    let color: Color
    var body: some View {
        Circle().fill(color).frame(width: 4, height: 4)
    }
}

// MARK: - 当日详情行模型

private struct ScheduleDetailItem {
    let dotColor: Color
    let label: String
    let sublabel: String
    let rightText: String
    let rightColor: Color
}
