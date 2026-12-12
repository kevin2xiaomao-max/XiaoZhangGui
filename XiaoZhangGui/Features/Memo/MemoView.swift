import SwiftUI
import SwiftData

// MARK: - 备忘页（grouped list / clean rows；GroupSurface + WorkRow + hairline）
// V6 Phase 2 批 2：页面级令牌收编 V6Tokens（画布/ink 阶/层级面/accent/间距）；
// 正文衬线阅读轨保留 V5Tokens.serifReading（既定分诊决定，不强迁）；
// 色条语义色（蓝/橙/黄）与共享组件不在本批迁移面。
//
// 不使用双列 Card Wall。删除保持确认流程（confirmationDialog + 删除失败 alert）。
// V6.1 B2（D-5/V61-022）：待办页备忘 Tab 移除，MemoCard 双列网格组件退役删除
// （删除前已确认仅 TodoView 一处引用）；备忘业务/数据不动，入口为待办页导航栏图标。

struct MemoView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query private var memos: [Memo]

    @State private var searchQuery = ""
    @State private var filter: MemoFilter = .all
    @State private var showNewEditor = false
    @State private var editingMemo: Memo?
    @State private var deletingMemo: Memo?
    @State private var deleteError: String?
    private var isMockPreview: Bool { RuntimeMode.allowsMockData }

    private var filtered: [Memo] {
        MemoSearch.filtered(memos: memos, search: searchQuery, filter: filter)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: V6Tokens.Space.sectionGap) {
                searchField
                filterPicker

                if isMockPreview {
                    mockSection
                } else if filtered.isEmpty {
                    EmptyState(icon: "square.and.pencil", title: MemoSearch.emptyText)
                        .padding(.top, 12)
                } else {
                    memoSection
                }
            }
            .padding(.horizontal, V6Tokens.Space.pageList)
            .padding(.top, 8)
            .padding(.bottom, V6Tokens.Space.sectionGap)
        }
        .scrollIndicators(.hidden)
        .accessibilityIdentifier(V371AccessibilityID.screenMemo)
        .v6Canvas()
        .navigationTitle("备忘记录")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showNewEditor = true } label: { Image(systemName: "square.and.pencil") }
                    .accessibilityLabel("新建记录")
            }
        }
        .sheet(isPresented: $showNewEditor) {
            MemoEditorSheet(memo: nil)
        }
        .sheet(item: $editingMemo) { memo in
            MemoEditorSheet(memo: memo)
        }
        .confirmationDialog("删除这条备忘？", isPresented: Binding(get: { deletingMemo != nil }, set: { if !$0 { deletingMemo = nil } }), titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                if let memo = deletingMemo {
                    do { try MemoRepository(context: context).delete(memo); Haptic.warning() }
                    catch { deleteError = "备忘未删除，请重试。" }
                }
                deletingMemo = nil
            }
            Button("取消", role: .cancel) { deletingMemo = nil }
        }
        .alert("删除失败", isPresented: Binding(get: { deleteError != nil }, set: { if !$0 { deleteError = nil } })) {
            Button("知道了", role: .cancel) { deleteError = nil }
        } message: { Text(deleteError ?? "请稍后重试") }
    }

    // MARK: 搜索与筛选

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.callout.weight(.medium))
                .foregroundStyle(V6Tokens.tertiaryInk)
                .accessibilityHidden(true)
            TextField("搜索记录…", text: $searchQuery)
                .font(V371.Typography.rowTitle)
                .foregroundStyle(V6Tokens.ink)
                .tint(V6Tokens.accent)
                .submitLabel(.search)
            if !searchQuery.isEmpty {
                Button {
                    Haptic.light()
                    searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.callout)
                        .foregroundStyle(V6Tokens.tertiaryInk)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜索")
            }
        }
        .padding(.leading, V371.Space.rowPadding)
        .padding(.trailing, searchQuery.isEmpty ? V371.Space.rowPadding : 4)
        .padding(.vertical, 4)
        .frame(minHeight: 52)
        .background(
            RoundedRectangle(cornerRadius: V6Tokens.Radius.chip, style: .continuous)
                .fill(V6Tokens.surface)
        )
    }

    private var filterPicker: some View {
        Picker("筛选", selection: Binding(
            get: { filter },
            set: { setFilter($0) }
        )) {
            ForEach(MemoFilter.allCases) { item in
                Text(item.rawValue).tag(item)
            }
        }
        .pickerStyle(.segmented)
        .tint(V6Tokens.accent)
        .accessibilityLabel("记录筛选")
    }

    private func setFilter(_ newValue: MemoFilter) {
        withAnimation(V5Motion.fade) {
            filter = newValue
        }
    }

    // MARK: 列表

    private var memoSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader("记录") {
                Text("\(filtered.count)")
                    .font(V371.Typography.badge)
                    .foregroundStyle(V6Tokens.ink2)
            }
            GroupSurface {
                ForEach(Array(filtered.enumerated()), id: \.element.persistentModelID) { index, memo in
                    if index > 0 { V371Divider(leading: 62) }
                    memoRow(memo)
                }
            }
        }
    }

    private func memoRow(_ memo: Memo) -> some View {
        WorkRow(
            icon: memo.imageData == nil ? "note.text" : "photo",
            iconColor: V6Tokens.ink2,
            title: memo.title.isEmpty ? "无标题" : memo.title,
            subtitle: memo.content.isEmpty ? nil : memo.content,
            // V5 第 5 批裁决：备忘正文属阅读文本，走衬线阅读轨（详见进度文件）。
            subtitleFont: V5Tokens.serifReading(.footnote),
            action: { editingMemo = memo }
        ) {
            // V6.1 B3（V61-037）：删除不再逐行常驻 trash，移入长按菜单（确认流程不变）。
            Text("更新于 " + Fmt.memoTime(memo.updatedAt))
                .font(V371.Typography.time)
                .foregroundStyle(V6Tokens.ink2)
        }
        .contextMenu {
            Button { editingMemo = memo } label: { Label("编辑", systemImage: "pencil") }
            Button(role: .destructive) { delete(memo) } label: { Label("删除备忘", systemImage: "trash") }
        }
    }

    // V6.1 B3（V61-036）：memoAccent 三分支死代码已删除，辨识靠标题/时间层级。

    // MARK: Mock 预览（仅 Preview / UI 验收进程）

    private var mockSection: some View {
        let items = [
            ("饮料供应商下周二调价", "记得提前问一次价格", "8月29日 15:20"),
            ("302别墅客人常买矿泉水", "下次配送可以顺便问是否要冰块", "8月29日 13:10"),
            ("冰柜右边声音有点大", "观察两天，不行就联系维修", "8月28日 22:40"),
            ("泳装供应商可以退两件", "周一联系", "8月28日 18:15"),
        ]
        let tones: [Color] = [V6Tokens.ink2]
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader("记录")
            GroupSurface {
                ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                    if index > 0 { V371Divider(leading: 62) }
                    WorkRow(
                        icon: "note.text",
                        iconColor: tones[index % tones.count],
                        title: item.0,
                        subtitle: item.1,
                        subtitleFont: V5Tokens.serifReading(.footnote)
                    ) {
                        Text(item.2)
                            .font(V371.Typography.time)
                            .foregroundStyle(V6Tokens.tertiaryInk)
                    }
                }
            }
        }
    }

    // MARK: 删除（确认流程）

    private func delete(_ memo: Memo) {
        deletingMemo = memo
    }
}
