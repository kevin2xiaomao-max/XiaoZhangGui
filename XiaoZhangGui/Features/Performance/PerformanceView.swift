import SwiftUI
import SwiftData

// MARK: - 经营 · 业绩（V3.8 重建 · Editorial）
//
// 视觉依据：
// - `02_设计与交互升级说明.md`：Editorial Content + Soft Frosted Controls +
//   Native Interaction；经营页金额来自真实模型，不补演示数字。
// - Worker C `Docs/V38-Page-Motion-Spec.md` §4：金额 numericText 过渡、
//   图表柱高插值、分类 chip 的 matchedGeometryEffect 滑动选中。
//
// 业务语义全部保留自 V3.7.1（PerformanceModel / IncomeSourceSummary /
// MonthlyBusinessMetrics / Repository / 删除确认流程），仅重做 Presentation。
// 收入分类与营业额公式零改动（红线）。重建提交前缀 `rebuild(ios/v3.8):`，
// 不冒充原始 8f3a892。

struct PerformanceView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppSettings.self) private var settings
    @Bindable private var demo = DemoMode.shared
    @Query private var performances: [Performance]
    @Query private var expenses: [Expense]
    @Query private var todos: [Todo]
    @Query private var customers: [CustomerRequest]
    @Query private var expiryItems: [ExpiryItem]
    @State private var showImport = false
    @State private var showDailyReport = false
    @State private var showMonthlyReport = false
    @State private var showGoods = false
    @State private var showMemo = false
    @State private var newRecordKind: NewMoneyKind?
    @State private var editingPerformance: Performance?
    @State private var editingExpense: Expense?
    @State private var deletingRecord: MoneyRecord?
    @State private var showBudgetEditor = false
    @State private var budgetInput = ""
    @State private var recurringRules: [RecurringRule] = RecurringStore.loadRules()
    @State private var showRecurringEditor = false
    @State private var reconciliationTick = 0
    @State private var deleteError: String?

    // V3.8：图表周期与收入分类选择（纯展示层状态，不影响任何业务计算）。
    @State private var chartPeriod: PerformanceChartPeriod = .week
    @State private var sourceSelection: V38SourceSelection = .all

    /// V3.9.1 P1-7:头部四项统计一次遍历产出(旧代码每项各 filter 全量一次)。
    /// 注意:goalSection/editorialHero 由 body 一次求值后下发,不得各自再算。
    private var headerAggregates: PerformanceHeaderAggregates {
        PerformanceHeaderAggregates.build(performances: performances)
    }

    private var monthGoal: Double {
        MonthlyBusinessMetrics.goal(isDemoEnabled: demo.isEnabled, settingsGoal: settings.monthGoal)
    }

    /// 图表数据：既有模型 `PerformanceTrend.points(for:)`，不做二次计算。
    private var chartPoints: [TrendPoint] {
        PerformanceTrend.points(for: chartPeriod, performances: performances)
    }

    private var chartTotal: Double {
        chartPoints.reduce(0) { $0 + $1.value }
    }

    /// 收入分类汇总：既有模型 `IncomeSourceSummary.compute`（公式零改动）。
    private var sourceSummaries: [IncomeSourceSummary] {
        IncomeSourceSummary.compute(
            performances: performances,
            range: (Date().startOfMonth, Date().endOfDay)
        )
    }

    /// 近期记录列表仅展示最近 30 天(展示截断,另有「查看全部」进全量交易页);
    /// 本月/本年累计一律用全量 performances(headerAggregates),严禁把 30 天截断
    /// 误读为统计口径(V3.9.1 P1-7 红线:不得为性能把经营记录限制为最近两个月)。
    private var records: [MoneyRecord] {
        let start = Calendar.current.date(byAdding: .day, value: -30, to: Date().startOfDay) ?? Date()
        return MoneyRecord.merged(performances: performances, expenses: expenses, range: (start, Date().endOfDay))
    }

    var body: some View {
        let header = headerAggregates
        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if demo.isEnabled {
                    demoBanner
                }
                editorialHero(header)
                .accessibilityLabel(heroAccessibilityLabel(header))
                trendSection
                sourcesSection
                goalSection(header)
                budgetSection
                grossMarginSection
                netSection
                reconciliationSection
                recurringSection
                recordsSection
                V371ScrollEndMarker(identifier: V371AccessibilityID.scrollEndBusiness)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 20)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier(V371AccessibilityID.screenBusiness)
        // V6 Phase 2 批 2：经营页画布迁移至 V6 画布（暖白/深黑墨绿）。
        .v6Canvas()
        .onAppear { RecurringEngine.generateDue(context: context) }
        // V3.8.1 P0-2：共享浮动 Tab 栏底部避让（safeAreaInset，非内容内 Spacer）。
        .v32PageBottomInset()
        // V3.8 P1-B2：标题与 Tab 口径统一为「经营」（Tab/首页入口/页面标题三处一致）。
        .navigationTitle("经营")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .navigationBarTrailing) {
                Button { showGoods = true } label: {
                    Label("商品", systemImage: "shippingbox")
                }
                .accessibilityLabel("商品管理")
                .accessibilityIdentifier(V371AccessibilityID.businessGoods)

                // V3.9.1 P1-6:「记一笔」只含录入(收入/支出/扫呗导入);
                // 报表/备忘/日报移到独立「更多」菜单,不得再混入录入菜单。
                Menu {
                    Button("记收入") { newRecordKind = .income }
                        .accessibilityIdentifier(V371AccessibilityID.businessAddIncome)
                    Button("记支出") { newRecordKind = .expense }
                        .accessibilityIdentifier(V371AccessibilityID.businessAddExpense)
                    Button("扫呗导入", systemImage: "square.and.arrow.down") { showImport = true }
                        .accessibilityIdentifier(V371AccessibilityID.businessImport)
                } label: {
                    Label("记一笔", systemImage: "plus")
                }
                .accessibilityLabel("记一笔")
                .accessibilityIdentifier(V371AccessibilityID.businessMenu)
                Menu {
                    // V3.9 PR-H:月度报表(生成+分享图片)。
                    Button("月度报表", systemImage: "doc.richtext") { showMonthlyReport = true }
                        .accessibilityIdentifier("v39.performance.monthlyReport")
                    if let csvURL = BusinessCSVExporter.exportFile(performances: performances, expenses: expenses) {
                        ShareLink(item: csvURL) {
                            Label("导出 CSV", systemImage: "tablecells")
                        }
                        .accessibilityIdentifier("v6.performance.csvExport")
                    }
                    Button("记录", systemImage: "note.text") { showMemo = true }
                        .accessibilityIdentifier(V371AccessibilityID.businessMemo)
                    Button("今日经营日报", systemImage: "doc.text.magnifyingglass") { showDailyReport = true }
                        .accessibilityIdentifier(V371AccessibilityID.businessDailyReport)
                } label: {
                    Label("更多", systemImage: "ellipsis.circle")
                }
                .accessibilityLabel("更多")
                .accessibilityIdentifier("v39.performance.moreMenu")
            }
        }
        .navigationDestination(isPresented: $showGoods) { GoodsView() }
        .navigationDestination(isPresented: $showMemo) { MemoView() }
        .sheet(isPresented: $showImport) { SaobeiImportSheet() }
        .sheet(isPresented: $showMonthlyReport) {
            // V3.9 PR-H:月报数据全部来自当前 @Query,口径与页面一致。
            MonthlyReportSheet(report: MonthlyReportBuilder.build(
                performances: performances,
                expenses: expenses,
                todos: todos
            ))
        }
        .sheet(isPresented: $showDailyReport) {
            DailyReportSheet(
                report: .build(
                    performances: performances,
                    todos: todos,
                    customers: customers,
                    expiryItems: expiryItems
                )
            )
        }
        .sheet(isPresented: $showRecurringEditor) { RecurringRuleEditorSheet(rules: $recurringRules) }
        .sheet(item: $newRecordKind) { MoneyEditorSheet(mode: .new($0)) }
        .sheet(item: $editingPerformance) { MoneyEditorSheet(mode: .editPerformance($0)) }
        .sheet(item: $editingExpense) { MoneyEditorSheet(mode: .editExpense($0)) }
        .confirmationDialog("删除这条经营记录？", isPresented: Binding(get: { deletingRecord != nil }, set: { if !$0 { deletingRecord = nil } }), titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if let record = deletingRecord {
                    do { try deleteRecord(record) }
                    catch { deleteError = "经营记录未删除，请重试。" }
                }
                deletingRecord = nil
            }
            Button("取消", role: .cancel) { deletingRecord = nil }
        }
        .alert("设置月度支出预算", isPresented: $showBudgetEditor) {
            TextField("预算金额（元）", text: $budgetInput)
                .keyboardType(.decimalPad)
            Button("保存") {
                if let value = Double(budgetInput), value >= 0 {
                    settings.monthlyExpenseBudget = value
                }
            }
            Button("清除预算", role: .destructive) { settings.monthlyExpenseBudget = 0 }
            Button("取消", role: .cancel) {}
        } message: {
            Text("按本月经营支出累计计算，超支或花得比时间快时提醒。填 0 或清除表示不设预算。")
        }
        .alert("删除失败", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("知道了", role: .cancel) { deleteError = nil }
        } message: { Text(deleteError ?? "请稍后重试") }
    }

    // MARK: Demo 提示条(V3.9.1 P1-12,与首页同口径)

    private var demoBanner: some View {
        HStack(spacing: 8) {
            Label("演示数据", systemImage: "exclamationmark.triangle.fill")
                .font(.footnote.weight(.semibold))
            Text("仅供演示，不会写入真实账本")
                .font(.footnote)
                .foregroundStyle(V6Tokens.tertiaryInk)
            Spacer()
            Button("退出演示") { demo.isEnabled = false }
                .font(.footnote.weight(.semibold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(V371.Colors.orange.opacity(0.15)))
        .accessibilityIdentifier("v39.demo.banner.business")
        .accessibilityLabel("演示数据，仅供演示，不会写入真实账本，可退出演示")
    }

    // MARK: Hero（本月营业额 · 54pt Editorial 大数字）

    private func editorialHero(_ header: PerformanceHeaderAggregates) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("本月营业额")
                .font(V38PerformanceStyle.heroLabel)
                .foregroundStyle(V6Tokens.passportInk2)
            Text(Fmt.money(header.month))
                .font(V38PerformanceStyle.heroAmount)
                .foregroundStyle(V6Tokens.passportInk)
                .lineLimit(1)
                .minimumScaleFactor(0.58)
                .contentTransition(.numericText())
                .animation(
                    reduceMotion ? nil : V5Motion.animation(for: .settle, reduceMotion: false),
                    value: header.month
                )
            heroInfo(header)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        // Quiet Atlas：经营头卡改为 Atlas 藏青护照卡（与首页 Hero 同族，深浅两模同渐变）。
        .background(
            LinearGradient(
                colors: [V6Tokens.passportNavyTop, V6Tokens.passportNavyBottom],
                startPoint: .topLeading, endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: V6Tokens.Radius.passport, style: .continuous)
        )
        .accessibilityIdentifier("v38.performance.hero")
    }

    private func heroInfo(_ header: PerformanceHeaderAggregates) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("今日")
                .font(V371.Typography.rowSubtitle)
                .foregroundStyle(V6Tokens.passportInk2)
            Text(Fmt.money(header.today))
                .font(V38PerformanceStyle.secondaryAmount)
                .foregroundStyle(V6Tokens.passportInk)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText())
                .animation(
                    reduceMotion ? nil : V5Motion.animation(for: .settle, reduceMotion: false),
                    value: header.today
                )
            changeBadge(header)
        }
    }

    private func heroAccessibilityLabel(_ header: PerformanceHeaderAggregates) -> String {
        var parts = [
            "本月营业额 \(Fmt.money(header.month))",
            "今日 \(Fmt.money(header.today))"
        ]
        if let change = header.changePercent {
            let direction = change >= 0 ? "上涨" : "下降"
            parts.append("较昨日\(direction) \(String(format: "%.1f", abs(change)))%")
        }
        return parts.joined(separator: "，")
    }

    @ViewBuilder
    private func changeBadge(_ header: PerformanceHeaderAggregates) -> some View {
        // V4 纸面徽标使用可读的语义绿/红，保留涨跌方向与口径。
        if let change = header.changePercent {
            HStack(spacing: 4) {
                Image(systemName: change >= 0 ? "arrow.up.right" : "arrow.down.right")
                    .font(.system(size: 10, weight: .bold))
                Text("\(String(format: "%.1f", abs(change)))% 较昨日")
                    .font(V371.Typography.badge)
            }
            .foregroundStyle(change >= 0 ? V6Tokens.greenInk : V6Tokens.dangerText)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                Capsule().fill(
                    (change >= 0 ? V6Tokens.greenInk : V6Tokens.dangerText).opacity(0.04)
                )
            )
        } else {
            Text("暂无昨日对比")
                .font(V371.Typography.badge)
                .foregroundStyle(.white.opacity(0.6))
        }
    }

    // MARK: 收入趋势（周期 chip + 柱状图）

    private var trendSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            V38HomeSectionHeader(title: "收入趋势")
            V38ChipSelector(
                options: PerformanceChartPeriod.allCases,
                selection: $chartPeriod,
                title: { $0.rawValue },
                identifier: { periodIdentifier($0) }
            )
            GroupSurface {
                VStack(alignment: .leading, spacing: 10) {
                    V38TrendBarChart(points: chartPoints)
                        .accessibilityIdentifier("v38.performance.chart")
                    V371Divider(leading: 0)
                    HStack(alignment: .firstTextBaseline) {
                        Text(chartPeriod.trendTotalLabel)
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                        Spacer(minLength: 8)
                        Text(Fmt.money(chartTotal))
                            .font(V38PerformanceStyle.secondaryAmount)
                            .foregroundStyle(V6Tokens.ink)
                            .lineLimit(1)
                            .contentTransition(.numericText())
                            .animation(
                                reduceMotion ? nil : V5Motion.animation(for: .settle, reduceMotion: false),
                                value: chartTotal
                            )
                    }
                }
                .padding(V371.Space.rowPadding)
            }
        }
    }

    private func periodIdentifier(_ period: PerformanceChartPeriod) -> String {
        switch period {
        case .day: return "v38.performance.period.day"
        case .week: return "v38.performance.period.week"
        case .month: return "v38.performance.period.month"
        }
    }

    // MARK: 收入来源（分类 chip + 汇总数字 + 明细）

    private var sourcesSection: some View {
        let summaries = sourceSummaries
        let summary = V38SourceSummary.make(summaries: summaries, selection: sourceSelection)
        let active = summaries.filter { $0.amount > 0 }
        return VStack(alignment: .leading, spacing: 12) {
            V38HomeSectionHeader(title: "收入来源")
            if summary.total <= 0 {
                GroupSurface {
                    EmptyState(icon: "chart.bar", title: "本月暂无收入", message: "记录第一笔收入开始统计")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(V371.Space.rowPadding)
                }
            } else {
                V38ChipSelector(
                    options: V38SourceSelection.allCases,
                    selection: $sourceSelection,
                    title: { $0.title },
                    identifier: { $0.identifier }
                )
                // 分类汇总数字：切换 chip 时 numericText 滚动过渡（规格 §4）。
                VStack(alignment: .leading, spacing: 4) {
                    Text(sourceSelection == .all ? "本月总收入" : "\(sourceSelection.title)收入")
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V6Tokens.tertiaryInk)
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(Fmt.money(summary.amount))
                            .font(V38PerformanceStyle.summaryAmount)
                            .foregroundStyle(V6Tokens.ink)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .contentTransition(.numericText())
                            .animation(
                                reduceMotion ? nil : V5Motion.animation(for: .settle, reduceMotion: false),
                                value: summary.amount
                            )
                            .accessibilityIdentifier("v38.performance.sourceAmount")
                        if sourceSelection != .all {
                            Text("占 \(String(format: "%.0f%%", summary.ratio * 100))")
                                .font(V371.Typography.badge)
                                .foregroundStyle(V6Tokens.tertiaryInk)
                        }
                    }
                }
                GroupSurface {
                    ForEach(Array(active.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { V371Divider() }
                        let ratioText = "占 \(String(format: "%.0f%%", item.ratio * 100))"
                        WorkRow(
                            icon: sourceIcon(item.source),
                            iconColor: sourceColor(item.source),
                            title: item.source.rawValue,
                            subtitle: ratioText
                        ) {
                            Text(Fmt.money(item.amount))
                                .font(V6Tokens.figureAmount(.body))
                                .foregroundStyle(V6Tokens.ink)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                        .accessibilityLabel("\(item.source.rawValue)，\(Fmt.money(item.amount))，\(ratioText)")
                    }
                }
            }
        }
    }

    private func sourceIcon(_ source: IncomeSource) -> String {
        switch source {
        case .store: return "storefront"
        case .meituan: return "bag"
        case .other: return "ellipsis.circle"
        }
    }

    private func sourceColor(_ source: IncomeSource) -> Color {
        switch source {
        case .store: return V6Tokens.greenInk
        case .meituan: return V6Tokens.brandGreen
        case .other: return V371.Colors.gray
        }
    }

    // MARK: 月目标

    private func goalSection(_ header: PerformanceHeaderAggregates) -> some View {
        let goalProgress = monthGoal > 0 ? min(max(header.month / monthGoal, 0), 1) : 0
        return VStack(alignment: .leading, spacing: 12) {
            V38HomeSectionHeader(title: "月目标")
            GroupSurface {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(Fmt.money(header.month))
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(V6Tokens.ink)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("/ 目标 \(Fmt.money(monthGoal))")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                        Spacer(minLength: 8)
                        Text("\(Int((goalProgress * 100).rounded()))%")
                            .font(V371.Typography.badge)
                            .foregroundStyle(V6Tokens.greenInk)
                            .monospacedDigit()
                    }
                    GeometryReader { proxy in
                        Capsule()
                            .fill(V6Tokens.well)
                            .overlay(alignment: .leading) {
                                Capsule()
                                    .fill(V38PerformanceStyle.accent)
                                    .frame(width: proxy.size.width * goalProgress)
                            }
                    }
                    .frame(height: 6)
                    .animation(V5Motion.animation(for: .settle, reduceMotion: reduceMotion), value: goalProgress)
                    .accessibilityElement()
                    .accessibilityLabel("月目标完成 \(Int((goalProgress * 100).rounded()))%")
                    V371Divider(leading: 0)
                    HStack {
                        Text("本年累计")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                        Spacer(minLength: 8)
                        Text(Fmt.money(header.year))
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(V6Tokens.ink)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                    }
                }
                .padding(V371.Space.rowPadding)
            }
        }
    }

    // MARK: 近期记录

    private var recordsSection: some View {
        // 取一次：records 内含两次 Date() 与一次全表合并，原来 isEmpty 与 prefix(12) 各算一遍。
        let items = records
        return VStack(alignment: .leading, spacing: 12) {
            V38HomeSectionHeader(title: "近期记录")
            if items.isEmpty {
                GroupSurface {
                    VStack(spacing: 12) {
                        EmptyState(icon: "tray", title: "暂无交易记录", message: "记录第一笔交易开始统计")
                        Button { newRecordKind = .income } label: {
                            Label("记一笔", systemImage: "plus")
                                .font(V371.Typography.rowTitle)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .background(Capsule().fill(V6Tokens.primaryButton))
                        }
                    }
                    .padding(V371.Space.rowPadding)
                }
            } else {
                GroupSurface {
                    ForEach(Array(items.prefix(12).enumerated()), id: \.element.id) { index, record in
                        if index > 0 { V371Divider() }
                        PerformanceRecordRow(
                            record: record,
                            onEdit: {
                                if let value = record.performance { editingPerformance = value }
                                if let value = record.expense { editingExpense = value }
                            },
                            onDelete: { deletingRecord = record }
                        )
                    }
                    V371Divider(leading: 0)
                    NavigationLink {
                        TransactionHistoryView()
                    } label: {
                        HStack {
                            Text("查看全部")
                                .font(V371.Typography.rowTitle)
                                .foregroundStyle(V6Tokens.accent)
                            Spacer(minLength: 8)
                            V371Chevron()
                        }
                        .padding(.horizontal, V371.Space.rowPadding)
                        .padding(.vertical, 12)
                        .frame(minHeight: 52)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("查看全部交易")
                }
            }
        }
    }


    // MARK: V6 Phase 3 · 月度预算与超支提醒

    private var budgetSection: some View {
        let pace = BudgetPace.evaluate(expenses: expenses, budget: settings.monthlyExpenseBudget)
        return VStack(alignment: .leading, spacing: 12) {
            V38HomeSectionHeader(title: "月度预算")
            GroupSurface {
                VStack(alignment: .leading, spacing: 10) {
                    if pace.isSet {
                        HStack(alignment: .firstTextBaseline) {
                            Text("本月支出 \(Fmt.money(pace.spent))")
                                .font(V371.Typography.rowTitle)
                                .foregroundStyle(V6Tokens.ink)
                                .monospacedDigit()
                            Text("/ 预算 \(Fmt.money(pace.budget))")
                                .font(V371.Typography.rowSubtitle)
                                .foregroundStyle(V6Tokens.tertiaryInk)
                            Spacer(minLength: 8)
                            Text("\(Int((pace.usageRatio * 100).rounded()))%")
                                .font(V371.Typography.badge)
                                .foregroundStyle(pace.needsWarning ? V6Tokens.dangerText : V6Tokens.greenInk)
                                .monospacedDigit()
                        }
                        GeometryReader { proxy in
                            Capsule()
                                .fill(V6Tokens.well)
                                .overlay(alignment: .leading) {
                                    Capsule()
                                        .fill(pace.isOver ? V6Tokens.dangerText : V38PerformanceStyle.accent)
                                        .frame(width: proxy.size.width * min(pace.usageRatio, 1))
                                }
                        }
                        .frame(height: 6)
                        .accessibilityElement()
                        .accessibilityLabel("月度预算已用 \(Int((pace.usageRatio * 100).rounded()))%")
                        Text(budgetStatusText(pace))
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(pace.needsWarning ? V6Tokens.dangerText : V6Tokens.tertiaryInk)
                    } else {
                        Text("未设置预算")
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(V6Tokens.ink)
                        Text("设置后按本月支出累计提醒超支与节奏。")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                    }
                    Button(pace.isSet ? "调整预算" : "设置预算") {
                        budgetInput = pace.isSet ? String(Int(pace.budget)) : ""
                        showBudgetEditor = true
                    }
                    .font(V371.Typography.rowTitle)
                    .foregroundStyle(V6Tokens.accent)
                    .accessibilityIdentifier("v6.performance.budgetEdit")
                }
                .padding(V371.Space.rowPadding)
            }
        }
    }

    private func budgetStatusText(_ pace: BudgetPace) -> String {
        if pace.isOver {
            return "已超支 \(Fmt.money(pace.overAmount))"
        }
        let monthPct = Int((pace.monthProgress * 100).rounded())
        if pace.needsWarning {
            return "本月时间过了 \(monthPct)%，预算节奏偏快，还剩 \(Fmt.money(pace.remaining))"
        }
        return "本月时间过了 \(monthPct)%，还剩 \(Fmt.money(pace.remaining))"
    }

    // MARK: V6 毛利分析（B 案：收入 − 成本类支出；同期净额并列）

    private var grossMarginSection: some View {
        let enabledDay = settings.grossMarginEnabledDay ?? Date().startOfDay
        let summary = GrossMarginAggregation.summary(
            performances: performances,
            expenses: expenses,
            range: (Date().startOfMonth, Date().endOfDay),
            enabledDay: enabledDay
        )
        let rateText = summary.grossMarginRate.map { String(format: "%.1f%%", $0 * 100) } ?? "—"
        return VStack(alignment: .leading, spacing: 12) {
            V38HomeSectionHeader(title: "毛利分析")
            GroupSurface {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("本月毛利")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                        Spacer(minLength: 8)
                        Text(Fmt.money(summary.grossMargin))
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(summary.grossMargin >= 0 ? V6Tokens.ink : V6Tokens.dangerText)
                            .monospacedDigit()
                        Text("毛利率 \(rateText)")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.accent)
                            .monospacedDigit()
                    }
                    Text("收入 \(Fmt.money(summary.revenue)) − 成本类支出 \(Fmt.money(summary.costExpense))")
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V6Tokens.tertiaryInk)
                    V371Divider(leading: 0)
                    HStack(alignment: .firstTextBaseline) {
                        Text("同期经营净额")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                        Spacer(minLength: 8)
                        Text(Fmt.money(summary.net))
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(summary.net >= 0 ? V6Tokens.ink : V6Tokens.dangerText)
                            .monospacedDigit()
                    }
                    if !summary.isConclusive {
                        Text("样本积累中 \(summary.sampleDays)/8 天，暂不下结论。")
                            .font(V371.Typography.badge)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                    }
                    if summary.unclassifiedExpense > 0 {
                        Text("另有未分类支出 \(Fmt.money(summary.unclassifiedExpense)) 未计入成本，毛利可能偏高，可在记录中补判成本/经营。")
                            .font(V371.Typography.badge)
                            .foregroundStyle(V6Tokens.dangerText)
                    }
                    if !summary.hasCostRecorded && summary.revenue > 0 {
                        Text("本期尚无成本类支出记录，毛利暂按收入全额估算。")
                            .font(V371.Typography.badge)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                    }
                    Text("按期间进货成本估算，非单品成本核算。毛利自 \(Self.monthDayText(enabledDay)) 启用统计，启用日前记录不纳入。")
                        .font(V371.Typography.badge)
                        .foregroundStyle(V6Tokens.tertiaryInk)
                }
                .padding(V371.Space.rowPadding)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("本月毛利 \(Fmt.money(summary.grossMargin))，毛利率 \(rateText)，同期经营净额 \(Fmt.money(summary.net))。按期间进货成本估算。")
            .accessibilityIdentifier("v6.performance.grossMargin")
        }
    }

    private static func monthDayText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter.string(from: date)
    }

    // MARK: V6 Phase 3 · 经营净额与分组对比（既有 net 口径；毛利见上节 B 案）

    private var netSection: some View {
        let daily = BusinessAggregation.dailyNet(performances: performances, expenses: expenses, days: 60)
        let monthStart = Date().startOfMonth
        let monthNet = daily.filter { $0.day >= monthStart }.reduce(0) { $0 + $1.net }
        let comparison = BusinessAggregation.weekendComparison(daily: daily)
        return VStack(alignment: .leading, spacing: 12) {
            V38HomeSectionHeader(title: "经营净额")
            GroupSurface {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("本月净额")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                        Spacer(minLength: 8)
                        Text(Fmt.money(monthNet))
                            .font(V371.Typography.rowTitle)
                            .foregroundStyle(monthNet >= 0 ? V6Tokens.ink : V6Tokens.dangerText)
                            .monospacedDigit()
                    }
                    V371Divider(leading: 0)
                    if let comparison {
                        Text("周末日均净额 \(Fmt.money(comparison.groupAAverageNet))，工作日 \(Fmt.money(comparison.groupBAverageNet))，相差 \(Fmt.money(abs(comparison.delta)))")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                        Text("样本：周末 \(comparison.groupACount) 天 · 工作日 \(comparison.groupBCount) 天（近 60 天有收入日）")
                            .font(V371.Typography.badge)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                    } else {
                        Text("周末与工作日对比：数据不足（每组需至少 8 个有收入日），暂不下结论。")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                    }
                }
                .padding(V371.Space.rowPadding)
            }
        }
    }


    // MARK: V6 Phase 4 · 三渠道收款对账

    private var reconciliationSection: some View {
        _ = reconciliationTick
        let summary = Reconciliation.monthlySummary(performances: performances)
        return VStack(alignment: .leading, spacing: 12) {
            V38HomeSectionHeader(title: "收款对账（本月）")
            GroupSurface {
                if summary.isEmpty {
                    Text("本月暂无收款记录。")
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V6Tokens.tertiaryInk)
                        .padding(V371.Space.rowPadding)
                } else {
                    ForEach(Array(summary.enumerated()), id: \.element.id) { index, item in
                        if index > 0 { V371Divider() }
                        let checked = Reconciliation.isChecked(channel: item.channel)
                        Button {
                            Reconciliation.toggleChecked(channel: item.channel)
                            reconciliationTick += 1
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: checked ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(checked ? V6Tokens.greenInk : V6Tokens.tertiaryInk)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.channel.rawValue)
                                        .font(V371.Typography.rowTitle)
                                        .foregroundStyle(V6Tokens.ink)
                                    Text("\(item.count) 笔 · \(checked ? "已对账" : "待对账")")
                                        .font(V371.Typography.rowSubtitle)
                                        .foregroundStyle(V6Tokens.tertiaryInk)
                                }
                                Spacer(minLength: 8)
                                Text(Fmt.money(item.total))
                                    .font(V6Tokens.figureAmount(.body))
                                    .foregroundStyle(V6Tokens.ink)
                                    .monospacedDigit()
                            }
                            .padding(.horizontal, V371.Space.rowPadding)
                            .padding(.vertical, 12)
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(item.channel.rawValue) \(Fmt.money(item.total))，\(checked ? "已对账" : "待对账")，点按切换")
                    }
                }
            }
        }
    }

    // MARK: V6 Phase 4 · 周期记账

    private var recurringSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            V38HomeSectionHeader(title: "周期记账")
            GroupSurface {
                VStack(alignment: .leading, spacing: 10) {
                    if recurringRules.isEmpty {
                        Text("暂无周期规则。房租、水电等每月固定收支可自动生成。")
                            .font(V371.Typography.rowSubtitle)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                    } else {
                        ForEach(recurringRules) { rule in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rule.title.isEmpty ? (rule.kind == .income ? "周期收入" : "周期支出") : rule.title)
                                        .font(V371.Typography.rowTitle)
                                        .foregroundStyle(V6Tokens.ink)
                                    Text("每月 \(rule.dayOfMonth) 日 · \(rule.kind == .income ? "收入" : "支出")\(rule.enabled ? "" : " · 已停用")")
                                        .font(V371.Typography.rowSubtitle)
                                        .foregroundStyle(V6Tokens.tertiaryInk)
                                }
                                Spacer(minLength: 8)
                                Text(Fmt.money(rule.amount))
                                    .font(V6Tokens.figureAmount(.body))
                                    .foregroundStyle(V6Tokens.ink)
                                    .monospacedDigit()
                            }
                        }
                    }
                    Button("管理周期规则") { showRecurringEditor = true }
                        .font(V371.Typography.rowTitle)
                        .foregroundStyle(V6Tokens.accent)
                        .accessibilityIdentifier("v6.performance.recurringEdit")
                }
                .padding(V371.Space.rowPadding)
            }
        }
    }

    private func deleteRecord(_ record: MoneyRecord) throws {
        Haptic.warning()
        if let value = record.performance { try PerformanceRepository(context: context).delete(value) }
        if let value = record.expense { try ExpenseRepository(context: context).delete(value) }
    }
}

private struct PerformanceRecordRow: View {
    let record: MoneyRecord
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(iconColor)
                .frame(width: 36, height: 36)
                .background(V371.Colors.tinted(iconColor), in: Circle())
                .accessibilityHidden(true)
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(DisplayText.visible(record.title, fallback: record.kind == .income ? "营业额" : "支出"))
                        .font(V371.Typography.rowTitle)
                        .foregroundStyle(V6Tokens.ink)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(V371.Typography.rowSubtitle)
                        .foregroundStyle(V6Tokens.tertiaryInk)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Text(record.kind == .income ? "+\(Fmt.money(record.amount))" : "-\(Fmt.money(record.amount))")
                .font(V6Tokens.figureAmount(.body))
                .foregroundStyle(record.kind == .income ? V371.Colors.blue : V371.Colors.red)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 14))
                    .foregroundStyle(V6Tokens.tertiaryInk)
                    // V3.8 P1-B2：删除命中区提到 44×44pt 最低触控标准（原 32×44 易误触漏触）。
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("删除记录")
        }
        .padding(.horizontal, V371.Space.rowPadding)
        .padding(.vertical, 10)
        .frame(minHeight: 64)
    }

    private var subtitle: String {
        let source = record.source
        let time = Fmt.shortDateTime(record.date)
        if source.isEmpty { return time }
        return "\(source) · \(time)"
    }

    private var iconName: String {
        record.source == "扫呗" ? "qrcode" : (record.kind == .income ? "arrow.down.left" : "arrow.up.right")
    }

    private var iconColor: Color {
        if record.source == "扫呗" { return V371.Colors.gray }
        return record.kind == .income ? V371.Colors.blue : V371.Colors.red
    }
}

enum NewMoneyKind: Identifiable {
    case income, expense
    var id: Self { self }
}
