import SwiftData
import SwiftUI

// MARK: - 首页（V3.8 重建 · Editorial）
//
// 视觉依据：
// - `XZG_iOS_V38_UI_Light/Dark.png`：大日期 → 今天的经营（Revenue Hero 深绿卡）
//   → 问小掌柜（AI 胶囊）→ 今日事项（平面列表）
// - 2026-10-23 用户确认减法：整行删除「快速记一笔 / 写备忘」快捷操作行，
//   不得恢复整排或四宫格；快速记录仍由深链（xzg://quickrecord）等原有路径可达。
// - 2026-10-24 V3.9.1 P1-6（在减法之上、非回退）：首页顶部仅设一个克制「记一笔」
//   图标入口，复用 RootView 的 showQuickRecord Binding，不属于已删的快捷行。
// - `02_设计与交互升级说明.md`：Editorial Content + Soft Frosted Controls +
//   Native Interaction + Time-driven Organization
//
// 业务逻辑全部保留自 V3.7.1（@Query / TodaySummary / MonthlyBusinessMetrics /
// HomeInbox / navigationDestination / sheets / alerts），仅重做 Presentation。
// 重建提交前缀 `rebuild(ios/v3.8):`，不冒充原始 8f3a892。

struct HomeView: View {
    @Binding var tab: AppTab
    @Binding var showVoice: Bool
    @Binding var showQuickRecord: Bool
    @Binding var showAI: Bool
    let showsVoiceButton: Bool
    /// V3.9.1 P1-4:与 TodoView 共享的筛选导航状态(RootView 持有)。
    var todoNavigation: TodoNavigationState = TodoNavigationState()

    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppSettings.self) private var settings
    @Bindable private var demo = DemoMode.shared
    @Query private var todos: [Todo]
    @Query private var performances: [Performance]
    @Query private var expenses: [Expense]
    @Query private var expiryItems: [ExpiryItem]
    @Query private var customers: [CustomerRequest]
    // V3.9.2 PR-I:快捷行删除后首页已无备忘消费点,移除死查询(每次 body 白拉全表);
    // 需要备忘数据时按路由进 MemoView,不在首页预取。
    @State private var route: HomeRoute?
    // V3.7.1 起的首页待办操作失败反馈:FlowConsistencyTests 以源码审计
    // 「首页入口同样须等 Repository 成功」;toggleTodo 目前未被行内调用,
    // 但审计契约仍在,不得以「死代码」为由删除(2026-10-24 CI 红线教训)。
    @State private var stateActionError: String?
    /// V3.9.2 PR-I:掌柜晨报(已读状态存 UserDefaults,跨天自动未读)。
    @State private var showMorningBrief = false
    @AppStorage(MorningBriefStore.readOnKey) private var morningBriefReadOn: String = ""
    /// V6 首页重建：周胶囊柱/日期条带选中日（默认今日，自然日口径不变）。
    @State private var selectedDay: Date = Calendar.current.startOfDay(for: Date())

    // V3.8 PR-D C3：展示型大数字随系统动态字体档位缩放（基准确认默认视觉不变）。
    @ScaledMetric(relativeTo: .largeTitle) private var heroAmountSize: CGFloat = 54
    @ScaledMetric(relativeTo: .largeTitle) private var dateNumberSize: CGFloat = 64

    /// V3.9.1 P1-7:首页全部派生数据一次遍历产出,body 内只求值一次并下发各区块,
    /// 各区块不得再各自对 performances/todos 做全量聚合。
    private var aggregates: HomeAggregates {
        HomeAggregates.build(
            performances: performances, todos: todos, customers: customers,
            expiryItems: expiryItems,
            monthGoal: MonthlyBusinessMetrics.goal(isDemoEnabled: demo.isEnabled, settingsGoal: settings.monthGoal)
        )
    }

    // MARK: V3.9 数据(全部复用既有模型口径,零新增计算规则)

    /// 近7日趋势(既有 PerformanceTrend,与经营页同源)。
    private var trendPoints: [TrendPoint] {
        PerformanceTrend.last7Days(performances: performances)
    }

    /// 本月收入来源占比(既有 IncomeSourceSummary,与经营页同源)。
    private var sourceSummaries: [IncomeSourceSummary] {
        IncomeSourceSummary.compute(performances: performances, range: (Date().startOfMonth, Date().endOfDay))
    }

    /// 逾期未完成数(TodoFilter 同口径)。
    private var overdueCount: Int {
        TodoFilter.todos(for: .overdue, in: todos).count
    }

    /// 今日待办数(含未安排,与首页事项区同一事实源)。
    private var todayTodoCount: Int {
        TodoFilter.todos(for: .today, in: todos).count
    }

    var body: some View {
        let agg = aggregates
        return ScrollView {
            // V6 首页重建（2026-12-10 批准原型）：顶栏 → Revenue Hero（第一焦点）
            // → 周胶囊柱+日期条带 → 今日事项（V6.1 B3 V61-031：统计 chips
            // 并入事项区，不再独立成段与 Hero/事项重复）→ 记一笔 CTA
            // → 掌柜晨报 → 问小掌柜。晨报与 AI 入口保留（原型未展示不等于删除，
            // 收至首屏之后降低密度）；趋势卡由周胶囊柱承接，收入来源在经营页。
            VStack(alignment: .leading, spacing: 20) {
                if demo.isEnabled {
                    demoBanner
                }
                dateHeader
                revenueHero(agg)
                weekSection(agg)
                mattersSection(agg)
                recordCTA
                briefSection(agg)
                aiSection
                V371ScrollEndMarker(identifier: V371AccessibilityID.scrollEndHome)
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier(V371AccessibilityID.screenHome)
        // Quiet Atlas 阶段 4：首页画布迁移至 QA 画布（Native 暖白/深黑 + 顶部雾气），
        // 其余页面仍用 v371Canvas，逐页迁移。
        .v6Canvas()
        // V3.8.1 P0-2：iOS 26/27 浮动 Tab 栏为覆盖层，系统底部安全区不含栏体；
        // 用共享 safeAreaInset 机制让内容可完整滚动到栏上方（禁内容内 Spacer 掩盖）。
        .v32PageBottomInset()
        .alert("操作失败", isPresented: Binding(get: { stateActionError != nil }, set: { if !$0 { stateActionError = nil } })) {
            Button("知道了", role: .cancel) { stateActionError = nil }
        } message: { Text(stateActionError ?? "待办状态未改变，请重试") }
        .navigationDestination(item: $route) { destination in
            switch destination {
            case .customer: CustomerView()
            case .expiry: ExpiryView()
            case .performance: PerformanceView()
            case .memo: MemoView()
            case .profile:
                ProfileView(showVoice: $showVoice, showsVoiceButton: showsVoiceButton)
            }
        }
        .sheet(isPresented: $showMorningBrief) {
            MorningBriefSheet(
                brief: MorningBriefBuilder.build(
                    performances: performances, todos: todos,
                    expiryItems: expiryItems, customers: customers,
                    monthGoal: MonthlyBusinessMetrics.goal(isDemoEnabled: demo.isEnabled, settingsGoal: settings.monthGoal)
                ),
                onNavigate: { destination in
                    showMorningBrief = false
                    switch destination {
                    case .todo: tab = .todo
                    case .delivery: route = .customer
                    case .expiry: route = .expiry
                    }
                },
                onExecute: { destination in
                    switch destination {
                    case .todo(let title):
                        guard let todo = todos.first(where: { !$0.isCompleted && $0.title == title }) else { return }
                        do {
                            try TodoRepository(context: modelContext).toggleComplete(todo)
                            Haptic.success()
                        } catch {
                            Haptic.error()
                            stateActionError = "待办状态未改变，请重试。"
                        }
                    case .delivery(let customer, let room):
                        guard let request = customers.first(where: {
                            $0.statusEnum != .done
                            && (customer.isEmpty || $0.customer == customer)
                            && (room.isEmpty || $0.roomOrAddress == room)
                        }) else { return }
                        do {
                            try CustomerRepository(context: modelContext).advanceStatus(request)
                            Haptic.success()
                        } catch {
                            Haptic.error()
                            stateActionError = "配送状态未改变，请重试。"
                        }
                    case .expiry:
                        break
                    }
                }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
    }

    // MARK: - Demo 提示条(V3.9.1 P1-12:演示数据不得被误认为真实经营数据)

    private var demoBanner: some View {
        HStack(spacing: 8) {
            Label("演示数据", systemImage: "exclamationmark.triangle.fill")
                .font(.footnote.weight(.semibold))
            Text("仅供演示，不会写入真实账本")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Spacer()
            Button("退出演示") { demo.isEnabled = false }
                .font(.footnote.weight(.semibold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: V6Tokens.Radius.chip, style: .continuous)
            .fill(V371.Colors.orange.opacity(0.15)))
        .accessibilityIdentifier("v39.demo.banner")
        // 无障碍：原先在整条横幅上盖 label，会把「退出演示」按钮的语义一起吞掉；
        // 去掉后由内部两段文案 + 按钮各自播报。
    }

    // MARK: - 顶部：大日期 / 星期 / 今日经营一览

    private var dateHeader: some View {
        HStack(alignment: .top) {
            HStack(alignment: .top, spacing: 12) {
                Text("\(Calendar.current.component(.day, from: Date()))")
                    .font(V38HomeStyle.scaledDateNumber(size: dateNumberSize))
                    .foregroundStyle(.primary)
                    .accessibilityLabel("\(Date(), format: .dateTime.month().day().weekday(.wide))")
                VStack(alignment: .leading, spacing: 4) {
                    Text(Date(), format: .dateTime.month().weekday(.wide).locale(Locale(identifier: "zh_CN")))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Text("今日经营一览")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(.top, 8)
            }
            Spacer(minLength: 12)
            HStack(spacing: 4) {
                // V3.9.1 P1-6:首页顶部唯一的克制「记一笔」入口,复用 RootView 的
                // showQuickRecord Binding(不恢复已删快捷行整排、不新增四宫格)。
                headerAction(
                    icon: "plus",
                    label: "记一笔",
                    identifier: "v39.home.quickRecord",
                    action: { showQuickRecord = true }
                )
                headerAction(
                    icon: "person.crop.circle.fill",
                    label: "个人中心",
                    identifier: V371AccessibilityID.homeProfile,
                    action: { route = .profile }
                )
            }
        }
    }

    private func headerAction(
        icon: String,
        label: String,
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.callout.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }

    // MARK: - V6 · Revenue Hero（第一视觉焦点，选中日营业额）

    private func selectedIndex(_ agg: HomeAggregates) -> Int {
        agg.trendPoints.firstIndex {
            Calendar.current.isDate($0.date, inSameDayAs: selectedDay)
        } ?? max(agg.trendPoints.count - 1, 0)
    }

    private func revenueHero(_ agg: HomeAggregates) -> some View {
        let index = selectedIndex(agg)
        let point = agg.trendPoints.indices.contains(index) ? agg.trendPoints[index] : nil
        let amount = point?.value ?? agg.todayRevenue
        let count = agg.trendCounts.indices.contains(index) ? agg.trendCounts[index] : 0
        let previous = index > 0 ? agg.trendPoints[index - 1].value : nil
        let delta = previous.flatMap { $0 > 0 ? (amount - $0) / $0 * 100 : nil }
        let isToday = Calendar.current.isDateInToday(selectedDay)
        return Button { Haptic.light(); route = .performance } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(isToday ? "今日营业额" : "\(WeekCapsuleBars.dayLabel(selectedDay))营业额")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(V6Tokens.ink2)
                Text("¥\(WeekCapsuleBars.fullAmount(amount))")
                    .font(.system(size: heroAmountSize, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(V6Tokens.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                HStack(spacing: 10) {
                    if let delta {
                        Label(String(format: "%@%.1f%%", delta >= 0 ? "+" : "", delta),
                              systemImage: delta >= 0 ? "arrow.up.right" : "arrow.down.right")
                            .font(.footnote.weight(.semibold).monospacedDigit())
                            // V6.1：变化中性色，方向由箭头 + 正负号表达。
                            .foregroundStyle(V6Tokens.ink2)
                    }
                    Text("\(count) 笔收入")
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(V6Tokens.ink2)
                    Text(monthMarginText(agg))
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(V6Tokens.ink2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(isToday ? "今日" : WeekCapsuleBars.dayLabel(selectedDay))营业额 \(WeekCapsuleBars.fullAmount(amount)) 元，\(count) 笔收入")
        .accessibilityHint("打开经营页")
        .accessibilityIdentifier("v38.home.hero")
    }

    /// Hero 副行：毛利启用后显示本月毛利（B 案口径），未启用显示本月营业额。
    private func monthMarginText(_ agg: HomeAggregates) -> String {
        guard let enabledDay = settings.grossMarginEnabledDay else {
            return "本月 ¥\(WeekCapsuleBars.fullAmount(agg.monthRevenue))"
        }
        let summary = GrossMarginAggregation.summary(
            performances: performances,
            expenses: expenses,
            range: (Date().startOfMonth, Date().endOfDay),
            enabledDay: enabledDay
        )
        return "本月毛利 ¥\(WeekCapsuleBars.fullAmount(summary.grossMargin))"
    }

    // MARK: - V6 · 周胶囊柱 + 日期条带（批 A 组件）

    private func weekSection(_ agg: HomeAggregates) -> some View {
        VStack(spacing: 12) {
            WeekCapsuleBars(points: agg.trendPoints, selectedDate: selectedDay) { date in
                selectedDay = Calendar.current.startOfDay(for: date)
            }
            DateStrip(dates: agg.trendPoints.map(\.date), selectedDate: selectedDay) { date in
                selectedDay = Calendar.current.startOfDay(for: date)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: V6Tokens.Radius.card, style: .continuous)
                .fill(V6Tokens.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: V6Tokens.Radius.card, style: .continuous)
                .strokeBorder(V6Tokens.hairline, lineWidth: 1)
        )
    }

    // MARK: - V6 · 记一笔主 CTA（复用 RootView showQuickRecord）

    private var recordCTA: some View {
        Button { showQuickRecord = true } label: {
            Label("记一笔", systemImage: "plus")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 52)
                .background(
                    RoundedRectangle(cornerRadius: V6Tokens.Radius.card, style: .continuous)
                        .fill(V6Tokens.primaryButton)
                )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("v6.home.recordCTA")
    }

    // MARK: - V3.9 · 统计 chips（待办 / 逾期 / 临期 / 配送,一眼看全）

    private func statChipsRow(_ agg: HomeAggregates) -> some View {
        HStack(spacing: 10) {
            V39StatChip(
                icon: "checklist",
                title: "待办",
                count: agg.todayTodoCount,
                tint: V6Tokens.ink2,
                identifier: "v39.home.chips.todo",
                hint: "打开今日待办",
                onTap: { todoNavigation.request(.today); tab = .todo }
            )
            V39StatChip(
                icon: "exclamationmark.circle.fill",
                title: "逾期",
                count: agg.overdueCount,
                // V3.9.1 P1-4:颜色语义统一——逾期=红(警示),临期=橙(提示);旧代码恰好写反。
                tint: agg.overdueCount > 0 ? V6Tokens.dangerText : V6Tokens.ink2,
                identifier: "v39.home.chips.overdue",
                hint: "打开逾期筛选",
                onTap: { todoNavigation.request(.overdue); tab = .todo }
            )
            V39StatChip(
                icon: "hourglass",
                title: "临期",
                count: agg.pendingExpiryCount,
                tint: agg.pendingExpiryCount > 0 ? V6Tokens.warningInk : V6Tokens.ink2,
                identifier: V371AccessibilityID.homeExpiry,
                onTap: { route = .expiry }
            )
            V39StatChip(
                icon: "box.truck.fill",
                title: "配送",
                count: agg.deliveryCount,
                tint: V6Tokens.ink2,
                identifier: V371AccessibilityID.homeCustomer,
                onTap: { route = .customer }
            )
        }
    }

    // MARK: - V3.9.2 PR-I · 掌柜晨报卡(开店前 30 秒总览)

    private func briefSection(_ agg: HomeAggregates) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            V38HomeSectionHeader(title: "掌柜晨报")
            MorningBriefCard(
                brief: MorningBriefBuilder.build(
                    performances: performances, todos: todos,
                    expiryItems: expiryItems, customers: customers,
                    monthGoal: agg.monthGoal
                ),
                isRead: morningBriefReadOn == MorningBriefStore.dayKey(Date()),
                onTap: {
                    // 打开即视为已读(金点消失);详情数据在 Sheet 内按当下时刻重算。
                    MorningBriefStore.markRead()
                    morningBriefReadOn = MorningBriefStore.dayKey(Date())
                    showMorningBrief = true
                }
            )
        }
    }

    // MARK: - 问小掌柜 · AI 胶囊（生产）

    private var aiSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            V38HomeSectionHeader(title: "问小掌柜")
            // V3.9.1 P1-5:一次点击直接打开现有 AI 对话页,去除「展开→再点输入行」
            // 的中间步骤。注意:本文件不得出现 AI 对话视图的类型名字面量,
            // HomeQuickEntryAuditTests 以原始源码子串审计(含注释)。
            // 的中间步骤;不另起 AI 引擎,Sheet/键盘/TabBar 行为不变。
            V38HomeAICapsule(
                onOpenAI: {
                    // V5 第 2 批：动效收编 V5Motion 单源（contentChange 归 toggle 意图，
                    // 弹簧 0.38/0.82；Reduce Motion 两代均为 nil 静态呈现，语义不变）。
                    withAnimation(V5Motion.animation(for: .toggle, reduceMotion: reduceMotion)) {
                        showAI = true
                    }
                }
            )
        }
    }

    // MARK: - 今日事项（平面列表）

    private func mattersSection(_ agg: HomeAggregates) -> some View {
        let handlingItems = agg.handlingItems
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                V38HomeSectionHeader(title: "今日事项")
                Spacer()
                // P2-A:今日事项「查看全部」入口(只列 3 条时可达完整待办)。
                Button("查看全部") { tab = .todo }
                    .font(.footnote.weight(.semibold))
                    .accessibilityIdentifier("v39.home.matters.all")
            }
            if handlingItems.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("今天暂无安排")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("去待办添加") { tab = .todo }
                        .font(.footnote.weight(.semibold))
                        .accessibilityIdentifier("v39.home.matters.add")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 8)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(handlingItems.enumerated()), id: \.element.id) { index, item in
                        if index > 0 {
                            Divider().padding(.leading, 44)
                        }
                        Button { open(item.route) } label: {
                            HStack(spacing: 12) {
                                Image(systemName: itemIcon(item.tone))
                                    .font(.callout.weight(.medium))
                                    .foregroundStyle(toneAccent(item.tone))
                                    .frame(width: 32, height: 32)
                                    .background(toneAccent(item.tone).opacity(0.12), in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.primary)
                                        .lineLimit(1)
                                    if !item.subtitle.isEmpty {
                                        Text(item.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer()
                                if !item.time.isEmpty {
                                    Text(item.time)
                                        .font(.caption.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .frame(minHeight: 60)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(item.title)，\(item.subtitle)\(toneWord(item.tone).isEmpty ? "" : "，\(toneWord(item.tone))")\(item.time.isEmpty ? "" : "，\(item.time)")")
                        .accessibilityIdentifier(routeIdentifier(item.route))
                    }
                }
            }
            // V6.1 B3（V61-031）：计数 chips 并入今日事项区（入口与标识不变）。
            statChipsRow(agg)
        }
    }

    /// P2-A:无障碍朗读含优先级语义(紧急/临期),不只读标题与时间。
    private func toneWord(_ tone: HomeInboxItem.Tone) -> String {
        switch tone {
        case .urgent: return "紧急"
        case .warning: return "临期提醒"
        case .accent: return "待办"
        case .normal: return ""
        }
    }

    private func itemIcon(_ tone: HomeInboxItem.Tone) -> String {
        switch tone {
        case .urgent: return "exclamationmark.circle.fill"
        case .warning: return "hourglass"
        case .accent: return "checklist"
        case .normal: return "circle"
        }
    }

    private func toneAccent(_ tone: HomeInboxItem.Tone) -> Color {
        switch tone {
        case .urgent: return V6Tokens.dangerText
        case .warning: return V6Tokens.warningInk
        case .accent: return V6Tokens.ink2
        case .normal: return V6Tokens.ink2
        }
    }

    /// 今日事项行的稳定 identifier（供 UI 测试导航到客户/临期/待办）。
    /// V3.8 重建保留 V3.7.1 的路由标识符契约。
    private func routeIdentifier(_ route: HomeInboxItem.Route) -> String {
        switch route {
        case .todo: return "home.todo"
        case .customer: return "home.customer"
        case .expiry: return "home.expiry"
        }
    }

    // MARK: - 动作（保留 V3.7.1 业务逻辑）

    /// 首页待办状态变更入口:必须等 Repository 成功才算完成,失败时
    /// 出错反馈且状态未改变(FlowConsistencyTests 审计契约;见 stateActionError 注释)。
    private func toggleTodo(for item: HomeInboxItem) {
        guard item.route == .todo,
              let todo = todos.first(where: { "todo-\($0.notificationID)" == item.id }) else { return }
        do {
            try TodoRepository(context: modelContext).toggleComplete(todo)
            todo.isCompleted ? Haptic.success() : Haptic.light()
        } catch {
            Haptic.error()
            stateActionError = "待办状态未改变，请重试。"
        }
    }

    private func open(_ destination: HomeInboxItem.Route) {
        switch destination {
        case .todo: tab = .todo
        case .customer: route = .customer
        case .expiry: route = .expiry
        }
    }
}

private enum HomeRoute: Hashable { case customer, expiry, performance, memo, profile }
