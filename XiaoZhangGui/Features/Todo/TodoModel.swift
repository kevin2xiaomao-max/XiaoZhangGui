import Foundation

// MARK: - 待办派生数据（语义对齐 Android TodoViewModel.todosForTab）
//
// V6.1 B2（V61-013…022）：待办页由五段胶囊改为「周条带选日 + 全部/逾期/已完成」
// 范围（TodoScope）。本文件只新增派生查询层（按日/全部/逾期天数/概览句/改期目标），
// 不触 SwiftData Schema / Repository；TodoFilter / TodoCounts 既有谓词与计数口径
// 原样保留（首页 chips、晨报、月报仍以此为准）。D-5：备忘 Tab 移除，TodoTab
// 不再有 records 档；D-6：选日支持未来日期，快速添加默认今天（见 TodoView），
// 无日期任务语义不变（仍归入今天视图的「待安排」），不自动改已有任务日期。

enum TodoTab: String, CaseIterable, Identifiable, Hashable {
    case today = "今天"
    case tomorrow = "明天"
    case overdue = "逾期"
    case done = "已完成"

    var id: String { rawValue }
}

/// V6.1 B2 · 待办页当前查看范围：按日（周条带选日）/ 全部未完成 / 逾期 / 已完成。
enum TodoScope: Equatable {
    case day(Date)
    case all
    case overdue
    case done
}

/// V3.9.1 P1-7 · 待办计数单次遍历(与 TodoFilter 各 Tab 谓词逐项一致)。
struct TodoCounts {
    let today: Int
    let done: Int
    let overdue: Int
    let pendingTotal: Int

    static func build(todos: [Todo], now: Date = Date()) -> TodoCounts {
        let todayStart = now.startOfDay
        let todayEnd = now.endOfDay
        var today = 0, done = 0, overdue = 0, pendingTotal = 0
        for todo in todos {
            if todo.isCompleted { done += 1; continue }
            pendingTotal += 1
            if todo.dueDate == nil || (todo.dueDate! >= todayStart && todo.dueDate! <= todayEnd) {
                today += 1
            }
            if let due = todo.dueDate, due < todayStart { overdue += 1 }
        }
        return TodoCounts(today: today, done: done, overdue: overdue, pendingTotal: pendingTotal)
    }
}

enum TodoFilter {
    /// 按 Tab 过滤并按时间排序
    static func todos(for tab: TodoTab, in all: [Todo], now: Date = Date()) -> [Todo] {
        let cal = Calendar.current
        let todayStart = now.startOfDay
        let todayEnd = now.endOfDay
        let tomorrowStart = cal.date(byAdding: .day, value: 1, to: todayStart) ?? now
        let tomorrowEnd = tomorrowStart.endOfDay

        switch tab {
        case .today:
            return all
                .filter { !$0.isCompleted && ($0.dueDate == nil || ($0.dueDate! >= todayStart && $0.dueDate! <= todayEnd)) }
                .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
        case .tomorrow:
            return all
                .filter { !$0.isCompleted && $0.dueDate != nil && $0.dueDate! >= tomorrowStart && $0.dueDate! <= tomorrowEnd }
                .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
        case .overdue:
            return all
                .filter { !$0.isCompleted && $0.dueDate != nil && $0.dueDate! < todayStart }
                .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
        case .done:
            return all
                .filter { $0.isCompleted }
                .sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
        }
    }

    /// 时间轴分组：上午 / 下午 / 晚上 / 待安排（对齐 Android 分组逻辑）
    static func grouped(_ todos: [Todo]) -> [(label: String, items: [Todo])] {
        var morning: [Todo] = []
        var afternoon: [Todo] = []
        var evening: [Todo] = []
        var unscheduled: [Todo] = []
        for todo in todos {
            guard let due = todo.dueDate else {
                unscheduled.append(todo)
                continue
            }
            switch due.dayPeriod {
            case .morning: morning.append(todo)
            case .afternoon: afternoon.append(todo)
            case .evening: evening.append(todo)
            }
        }
        var groups: [(String, [Todo])] = []
        if !morning.isEmpty { groups.append(("上午", morning)) }
        if !afternoon.isEmpty { groups.append(("下午", afternoon)) }
        if !evening.isEmpty { groups.append(("晚上", evening)) }
        if !unscheduled.isEmpty { groups.append(("待安排", unscheduled)) }
        return groups
    }

    static func emptyText(for tab: TodoTab) -> String {
        switch tab {
        case .today: return "今天没有待办，去休息一下吧"
        case .tomorrow: return "明天暂无待办"
        case .overdue: return "没有逾期事项，真棒"
        case .done: return "还没有已完成的任务"
        }
    }

    /// V3.8 PR-D C1：空态副文案按 tab 语义区分（原先所有 tab 共用同一句，
    /// 在「已完成」等 tab 语义错位）。口径与 EmptyState 组件一致：一句行动指引。
    /// V6.1 B2：新建入口改为底部快速添加 + 右上角 +，文案同步指向真实入口。
    static func emptyMessage(for tab: TodoTab) -> String {
        switch tab {
        case .today: return "在下方快速添加，或点右上角 + 安排今天的事"
        case .tomorrow: return "提前安排，明天更从容"
        case .overdue: return "继续保持，安排好截止时间就不怕逾期"
        case .done: return "完成的事项会留档在这里"
        }
    }
}

// MARK: - V6.1 B2 · 按日 / 范围派生查询（纯函数，可单测）

enum TodoDayQuery {
    /// 逾期整天数：截止日早于今天才 > 0（昨天截止 = 逾期 1 天）；无日期/未逾期 = 0。
    static func overdueDays(for todo: Todo, now: Date = Date()) -> Int {
        guard !todo.isCompleted, let due = todo.dueDate else { return 0 }
        let days = Calendar.current.dateComponents(
            [.day], from: due.startOfDay, to: now.startOfDay
        ).day ?? 0
        return max(0, days)
    }

    static func isOverdue(_ todo: Todo, now: Date = Date()) -> Bool {
        overdueDays(for: todo, now: now) > 0
    }

    /// 某日未完成：截止在该日；选中今天时无日期任务一并归入（语义不变，
    /// 与 TodoFilter.today 谓词一致），其它日期不含无日期任务。
    static func pending(on day: Date, in all: [Todo], now: Date = Date()) -> [Todo] {
        let dayStart = day.startOfDay
        let dayEnd = day.endOfDay
        let isToday = dayStart == now.startOfDay
        return all
            .filter { todo in
                guard !todo.isCompleted else { return false }
                if let due = todo.dueDate { return due >= dayStart && due <= dayEnd }
                return isToday
            }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    /// 某日已完成（折叠组）：截止在该日，或（选中今天时）今天完成的事项，
    /// 让刚勾选完成的无日期任务在今天视图底部可找到、可撤销。
    static func completed(on day: Date, in all: [Todo], now: Date = Date()) -> [Todo] {
        let dayStart = day.startOfDay
        let dayEnd = day.endOfDay
        let isToday = dayStart == now.startOfDay
        return all
            .filter { todo in
                guard todo.isCompleted else { return false }
                if let due = todo.dueDate, due >= dayStart, due <= dayEnd { return true }
                if isToday, let done = todo.completedAt,
                   done >= dayStart, done <= dayEnd { return true }
                return false
            }
            .sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
    }

    /// 全部未完成（「全部」范围）：逾期在前，其后按截止升序，无日期最后。
    static func allPending(in all: [Todo]) -> [Todo] {
        all
            .filter { !$0.isCompleted }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    /// 某日未完成数（周条带状态点 / 无障碍播报）；无日期任务只计入今天，
    /// 与 pending(on:) 同口径。
    static func pendingCount(on day: Date, in all: [Todo], now: Date = Date()) -> Int {
        pending(on: day, in: all, now: now).count
    }

    /// 「全部」范围分组：逾期 / 今天 / 明天 / 更晚 / 待安排（空组不出现）。
    static func allGroups(in all: [Todo], now: Date = Date()) -> [(label: String, items: [Todo])] {
        let cal = Calendar.current
        let todayStart = now.startOfDay
        let todayEnd = now.endOfDay
        let tomorrowStart = cal.date(byAdding: .day, value: 1, to: todayStart) ?? now
        let tomorrowEnd = tomorrowStart.endOfDay
        var overdue: [Todo] = []
        var today: [Todo] = []
        var tomorrow: [Todo] = []
        var later: [Todo] = []
        var unscheduled: [Todo] = []
        for todo in allPending(in: all) {
            guard let due = todo.dueDate else { unscheduled.append(todo); continue }
            if due < todayStart { overdue.append(todo) }
            else if due <= todayEnd { today.append(todo) }
            else if due <= tomorrowEnd { tomorrow.append(todo) }
            else { later.append(todo) }
        }
        var groups: [(String, [Todo])] = []
        if !overdue.isEmpty { groups.append(("逾期", overdue)) }
        if !today.isEmpty { groups.append(("今天", today)) }
        if !tomorrow.isEmpty { groups.append(("明天", tomorrow)) }
        if !later.isEmpty { groups.append(("更晚", later)) }
        if !unscheduled.isEmpty { groups.append(("待安排", unscheduled)) }
        return groups
    }

    /// 改期目标日期：保留原截止的时分；无日期任务改期默认 09:00。
    /// offsetDays 以今天为基准（0 今天 / 1 明天 / 7 下周同日）。
    static func rescheduledDate(for todo: Todo, offsetDays: Int, now: Date = Date()) -> Date {
        let cal = Calendar.current
        let targetDay = cal.date(byAdding: .day, value: offsetDays, to: now.startOfDay) ?? now
        if let due = todo.dueDate {
            let time = cal.dateComponents([.hour, .minute], from: due)
            return cal.date(
                bySettingHour: time.hour ?? 9, minute: time.minute ?? 0, second: 0, of: targetDay
            ) ?? targetDay
        }
        return cal.date(bySettingHour: 9, minute: 0, second: 0, of: targetDay) ?? targetDay
    }

    /// 快速添加默认截止（D-6）：今天 09:00，与编辑器新建默认时分一致。
    static func quickAddDueDate(now: Date = Date()) -> Date {
        Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: now) ?? now
    }
}

/// V6.1 B2 · 顶部概览句（替代统计三联 + 进度条，V61-013）。
/// 例：「12月12日 星期六 · 今天 3 件，逾期 1 件」；逾期片段由视图以 warningInk 呈现，
/// 本结构只产出文本分段，计数口径与 TodoCounts 一致。
struct TodoOverview: Equatable {
    /// 日期段，如「12月12日 星期六」。
    let dateText: String
    /// 主段，如「今天 3 件」/「2 件待办」/「全部未完成 5 件」。
    let mainText: String
    /// 逾期段，如「逾期 1 件」；无逾期为 nil。
    let overdueText: String?

    var fullText: String {
        var text = "\(dateText) · \(mainText)"
        if let overdueText { text += "，\(overdueText)" }
        return text
    }

    static func build(scope: TodoScope, counts: TodoCounts, dayPendingCount: Int,
                      now: Date = Date()) -> TodoOverview {
        let overdueText = counts.overdue > 0 ? "逾期 \(counts.overdue) 件" : nil
        switch scope {
        case .day(let day):
            let isToday = day.startOfDay == now.startOfDay
            let isTomorrow = day.startOfDay
                == (Calendar.current.date(byAdding: .day, value: 1, to: now.startOfDay) ?? now)
            let main: String
            if isToday {
                main = counts.today > 0 ? "今天 \(counts.today) 件" : "今天暂无待办"
            } else if isTomorrow {
                main = dayPendingCount > 0 ? "明天 \(dayPendingCount) 件" : "明天暂无待办"
            } else {
                main = dayPendingCount > 0 ? "\(dayPendingCount) 件待办" : "暂无待办"
            }
            return TodoOverview(
                dateText: dateText(for: day),
                mainText: main,
                // 逾期提示只在今天视图出现（逾期组置顶于此）；其它范围不重复播报。
                overdueText: isToday ? overdueText : nil
            )
        case .all:
            return TodoOverview(
                dateText: dateText(for: now),
                mainText: counts.pendingTotal > 0
                    ? "全部未完成 \(counts.pendingTotal) 件" : "全部完成",
                overdueText: overdueText
            )
        case .overdue:
            return TodoOverview(
                dateText: dateText(for: now),
                mainText: counts.overdue > 0 ? "逾期 \(counts.overdue) 件" : "没有逾期事项",
                overdueText: nil
            )
        case .done:
            return TodoOverview(
                dateText: dateText(for: now),
                mainText: counts.done > 0 ? "已完成 \(counts.done) 件" : "还没有已完成的任务",
                overdueText: nil
            )
        }
    }

    static func dateText(for date: Date) -> String {
        let cal = Calendar.current
        let month = cal.component(.month, from: date)
        let day = cal.component(.day, from: date)
        return "\(month)月\(day)日 \(weekdayText(for: date))"
    }

    static func weekdayText(for date: Date) -> String {
        let symbols = ["星期日", "星期一", "星期二", "星期三", "星期四", "星期五", "星期六"]
        let index = Calendar.current.component(.weekday, from: date) - 1
        return symbols.indices.contains(index) ? symbols[index] : ""
    }
}
