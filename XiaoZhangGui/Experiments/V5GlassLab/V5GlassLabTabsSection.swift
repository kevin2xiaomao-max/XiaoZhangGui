import SwiftUI

/// V5 Phase 2 · L1 系统 TabView 与 iOS 18 降级对照 —— 实验代码，禁止生产引用。
///
/// 落实修正 3（坚持系统 TabView、生产页面不叠加自绘 Dock）：
/// - 系统路径 = 实验页内嵌一个**真实系统 TabView**（4 个示例 Tab）。
///   iOS 26+ 底栏由系统渲染为玻璃；iOS 18–25 运行时系统自动渲染为
///   材质底栏——同一份代码、系统分档，本实验不在底栏上做任何自绘。
/// - 「强制降级」开关切换到的是 **iOS 18–25 代码路径的实验室复刻**：
///   内容区 + ultraThinMaterial 底栏 + 发丝线的扁平结构，用来在高版本
///   模拟器上对照降级呈现。它是代码路径模拟，**不是真实 iOS 18 设备
///   渲染**，更不是候选生产实现（生产坚持系统 TabView，无此复刻）。
/// - 主题/壁纸兼容：舞台背景可在「当前 App 画布色（Fusion 现值）」与
///   「代码绘制的壁纸样张」间切换，系统玻璃底栏在两种背景上各截图。
struct V5GlassLabTabsSection: View {
    private enum BGMode: String, CaseIterable {
        case canvas, wallpaper
        var label: String { self == .canvas ? "App 画布" : "壁纸样张" }
    }

    private struct TabItem: Identifiable {
        let id: Int
        let title: String
        let icon: String
        let headline: String
        let rows: [String]
    }

    private let tabs: [TabItem] = [
        TabItem(id: 0, title: "总览", icon: "chart.bar", headline: "今日营业额 ¥3,260",
                rows: ["门店收款 42 笔", "美团外卖 18 笔", "较昨日 +8.4%"]),
        TabItem(id: 1, title: "待办", icon: "checklist", headline: "待办 5 项 · 逾期 1 项",
                rows: ["302 室送水两箱", "临期牛奶下架", "对账单确认"]),
        TabItem(id: 2, title: "日历", icon: "calendar", headline: "12 月 · 今日 6 日",
                rows: ["周密度 / 月密度切换", "选中日恒为锚点", "日程 2 条"]),
        TabItem(id: 3, title: "我的", icon: "person.circle", headline: "掌柜 · 设置入口",
                rows: ["显示模式", "数据备份", "关于"]),
    ]

    @Environment(\.colorScheme) private var colorScheme
    @State private var selected = 0
    @State private var forceDegraded = false
    @State private var bgMode: BGMode = .canvas

    private let stageHeight: CGFloat = 470

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            V5GlassLabSectionHeader(
                title: "L1 · 系统 TabView 与 iOS 18 降级对照",
                subtitle: "系统路径为真实 TabView（iOS 26 系统玻璃底栏 / 低版本系统材质底栏，同一代码系统分档）；强制降级为 iOS 18–25 代码路径的实验室复刻，非真实 iOS 18 设备。"
            )
            Picker("舞台背景", selection: $bgMode) {
                ForEach(BGMode.allCases, id: \.self) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("v5.phase2.l1.bgPicker")

            stage

            Toggle("强制降级（iOS 18–25 代码路径复刻）", isOn: $forceDegraded)
                .font(.subheadline)
                .accessibilityIdentifier("v5.phase2.l1.degrade")
            Text("判读：系统路径下底栏的玻璃/材质由系统版本决定（本机以 CI 模拟器系统为准）；两种背景下底栏与内容的可读性、选中态辨识度以截图为准。复刻底栏只用于对照，不构成生产候选。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var stage: some View {
        ZStack {
            stageBackground
            if forceDegraded {
                degradedReplica
            } else {
                systemTabView
            }
        }
        .frame(height: stageHeight)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
        }
    }

    @ViewBuilder
    private var stageBackground: some View {
        switch bgMode {
        case .canvas:
            // Fusion 画布现值（抄录对照，非引用 Token）：浅 #F3F8F5 / 深 #0B0F0D。
            v5LabColor(colorScheme == .dark ? 0x0B0F0D : 0xF3F8F5)
        case .wallpaper:
            wallpaperSample
        }
    }

    /// 代码绘制的壁纸样张（渐变 + 光斑 + 网格），模拟用户壁纸主题下
    /// 玻璃底栏的衬托关系；非真实照片，图内口径见区头说明。
    private var wallpaperSample: some View {
        ZStack {
            LinearGradient(
                colors: [v5LabColor(0x10382A), v5LabColor(0x1D5C40), v5LabColor(0xB8860B)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
            Circle()
                .fill(Color.white.opacity(0.20))
                .frame(width: 190, height: 190)
                .blur(radius: 30)
                .offset(x: -90, y: -120)
            Circle()
                .fill(Color.black.opacity(0.18))
                .frame(width: 230, height: 230)
                .blur(radius: 36)
                .offset(x: 110, y: 130)
            VStack(spacing: 14) {
                ForEach(0..<5, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(0.13))
                        .frame(height: 26)
                }
            }
            .padding(20)
        }
    }

    private var systemTabView: some View {
        TabView(selection: $selected) {
            ForEach(tabs) { tab in
                tabContent(tab)
                    .tag(tab.id)
                    .tabItem {
                        Label(tab.title, systemImage: tab.icon)
                    }
            }
        }
    }

    /// iOS 18–25 代码路径复刻：内容区 + 材质底栏（扁平、无透镜、无玻璃形态）。
    private var degradedReplica: some View {
        VStack(spacing: 0) {
            tabContent(tabs[selected])
            Divider()
            HStack(spacing: 0) {
                ForEach(tabs) { tab in
                    Button {
                        selected = tab.id
                    } label: {
                        VStack(spacing: 3) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 20))
                            Text(tab.title)
                                .font(.system(size: 10))
                        }
                        .foregroundStyle(selected == tab.id ? v5LabColor(0x146B52) : Color.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 7)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(.ultraThinMaterial)
        }
    }

    private func tabContent(_ tab: TabItem) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Text("实验素材 · 非业务数据")
                    .font(.system(size: 9, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.orange.opacity(0.85), in: Capsule())
                    .foregroundStyle(Color.black.opacity(0.75))
                Text(tab.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Text(tab.headline)
                .font(.system(size: 22, weight: .semibold).monospacedDigit())
            VStack(alignment: .leading, spacing: 8) {
                ForEach(tab.rows, id: \.self) { row in
                    HStack(spacing: 8) {
                        Circle().fill(v5LabColor(0x1FA971)).frame(width: 7, height: 7)
                        Text(row).font(.system(size: 13))
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
    }
}
