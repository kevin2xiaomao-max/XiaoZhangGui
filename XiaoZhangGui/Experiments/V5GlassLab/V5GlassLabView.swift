import SwiftUI
import UIKit

/// V5 Phase 2 · GlassLab 隔离实验页（重构版）—— 实验代码，禁止生产引用。
///
/// 隔离纪律（方案 §7.1 / §7.4 + Phase 2 指令）：
/// - 只经 `--glass-lab` 启动参数可达（见 V5GlassLabLaunchOptions 与
///   XiaoZhangGuiApp 中与 MotionLab 同级的入口分支），不接 RootView、
///   不进四 Tab、不出现在任何生产导航；Release 构建排除本目录全部文件
///   （project.yml 的 Release 配置 EXCLUDED_SOURCE_FILE_NAMES，见笔记）。
/// - 本页只引用系统框架与本目录实验文件：不 import 业务模型、
///   Repository、AI 链路；页面全部数值均为实验素材（各区均有标注）。
/// - 现有生产 Token 一律不改：对照区出现的色值是「抄录现值做对照」
///   （逐项注明来源文件），不是新 Token，更不回写 DesignSystem。
///
/// 实验结构（每项独立提交、独立 CI）：
/// - 修正项（提交 0）：色板对照（V5GlassLabCorrections.swift）、
///   字体中文渲染对照（同文件）。
/// - L1：系统 TabView 与 iOS 18 降级路径对照（V5GlassLabTabsSection.swift）。
/// - L2：Glass Button 三档材质（V5GlassLabSpringButton.swift）。
/// - L3：Metal/系统材质折射对照（V5GlassLabRefractCompare.swift + shaders）。
/// - L4：原生/自定义玻璃 Dialog 对照（V5GlassLabDialogSection.swift）。
///
/// 按需渲染：无 TimelineView、无逐帧计时器、无持续渲染循环；所有
/// shader 只在 SwiftUI 因状态变化重绘对应层时执行，静止时零 GPU 工作。
/// 背景纹理为 ImageRenderer 静态缓存（见 V5GlassLabBackdrop.swift）。
struct V5GlassLabView: View {
    private enum SchemeChoice: String, CaseIterable {
        case system, light, dark

        var colorScheme: ColorScheme? {
            switch self {
            case .system: return nil
            case .light: return .light
            case .dark: return .dark
            }
        }

        var label: String {
            switch self {
            case .system: return "跟随系统"
            case .light: return "浅色"
            case .dark: return "深色"
            }
        }
    }

    @State private var schemeChoice: SchemeChoice
    /// 模拟 Reduce Transparency：仅切换实验室内的代码路径（玻璃→实色），
    /// 不是系统级设置；系统实测属真机/人工验收（与既有笔记口径一致）。
    @State private var simulatedRT = false
    /// 模拟 Reduce Motion：仅切换实验室内的动画代码路径（形变/展开→淡入淡出），
    /// 不是系统级设置。
    @State private var simulatedRM = false
    /// 降级模式：关闭全部 shader（L3 各舞台），只留材质 + 描边。
    @State private var degraded = false
    /// 背景纹理版本（0–2 轮换）。
    @State private var seed = 0
    @Environment(\.accessibilityReduceTransparency) private var systemRT
    @Environment(\.accessibilityReduceMotion) private var systemRM

    init() {
        if let initial = V5GlassLabLaunchOptions.initialColorScheme {
            _schemeChoice = State(initialValue: initial == .dark ? .dark : .light)
        } else {
            _schemeChoice = State(initialValue: .system)
        }
    }

    /// RT/RM 的生效值：系统设置与实验页模拟开关任一开启即按开启处理。
    private var effectiveRT: Bool { systemRT || simulatedRT }
    private var effectiveRM: Bool { systemRM || simulatedRM }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                header
                controls
                V5GlassLabPaletteSection()
                Divider()
                V5GlassLabFontSection()
                Divider()
                V5GlassLabTabsSection()
                Divider()
                V5GlassLabButtonSection(rtActive: effectiveRT, rmActive: effectiveRM)
                Divider()
                V5GlassLabRefractCompareSection(seed: seed, degraded: degraded)
                Divider()
                V5GlassLabDialogSection(rtActive: effectiveRT, rmActive: effectiveRM)
                Text("实验页截图与结论只陈述实测；PoC 效果不等于已实现于产品。生产页面与生产 Token 未在本实验中改动。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
        }
        .background(Color(uiColor: .systemGroupedBackground))
        .preferredColorScheme(schemeChoice.colorScheme)
        .navigationTitle("V5 GlassLab")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            // 根标识挂在标题文本元素上（不挂容器：iOS 27 下容器标识会遮蔽
            // 子元素 AX 查询，本项目 R1/R3 已实证）。
            Text("V5 GlassLab · Phase 2 实验室")
                .font(.title3.weight(.bold))
                .accessibilityIdentifier("v5.glasslab.root")
            Text("隔离实验页：不接生产导航、不读业务数据、不改生产 Token。RT/RM 在本页以模拟开关走代码路径（系统级实测属真机验收）；背景纹理为静态缓存采样，非全屏实时截图。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("外观", selection: $schemeChoice) {
                ForEach(SchemeChoice.allCases, id: \.self) { choice in
                    Text(choice.label).tag(choice)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("v5.glasslab.schemePicker")

            Toggle("模拟 Reduce Transparency（代码路径）", isOn: $simulatedRT)
                .font(.subheadline)
                .accessibilityIdentifier("v5.glasslab.simRT")
            Toggle("模拟 Reduce Motion（代码路径）", isOn: $simulatedRM)
                .font(.subheadline)
                .accessibilityIdentifier("v5.glasslab.simRM")
            Toggle("降级模式（关全部 shader，只留材质 + 描边）", isOn: $degraded)
                .font(.subheadline)
                .accessibilityIdentifier("v5.glasslab.degradeToggle")
            Button {
                seed = (seed + 1) % 3
            } label: {
                Label("换一版背景纹理（当前 \(seed + 1)/3）", systemImage: "shuffle")
                    .font(.subheadline)
            }
            .accessibilityIdentifier("v5.glasslab.seedButton")
        }
    }
}

// MARK: - 共享小组件

struct V5GlassLabSectionHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline)
            Text(subtitle)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

struct V5GlassLabSliderRow<Control: View>: View {
    let label: String
    let valueText: String
    let control: Control

    init(label: String, valueText: String, @ViewBuilder control: () -> Control) {
        self.label = label
        self.valueText = valueText
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.system(size: 12, weight: .medium).monospacedDigit())
                .frame(width: 104, alignment: .leading)
            control
            Text(valueText)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 40, alignment: .trailing)
        }
    }
}

/// 实验室本地色值构造（只供对照区按十六进制抄录现值渲染色块，
/// 不引用、不回写任何生产 Token）。
func v5LabColor(_ hex: UInt32) -> Color {
    Color(
        red: Double((hex >> 16) & 0xFF) / 255,
        green: Double((hex >> 8) & 0xFF) / 255,
        blue: Double(hex & 0xFF) / 255
    )
}
