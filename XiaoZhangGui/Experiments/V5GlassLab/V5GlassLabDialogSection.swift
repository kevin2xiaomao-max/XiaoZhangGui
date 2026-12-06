import SwiftUI

/// V5 Phase 2 · L4 原生 Dialog 与自定义玻璃 Dialog 对照 —— 实验代码，禁止生产引用。
///
/// 同页两套删除确认流程，危险操作的二次确认两套都必须保留：
/// - 原生：系统 confirmationDialog 两段链（删除 → 再次确认），
///   渲染、焦点、无障碍全部由系统负责，本区零定制。
/// - 自定义：实验室玻璃卡片（iOS 26 glassEffect / 18–25 材质 /
///   RT 实色三档，与 L2/L3 同纪律），spring 展开（response 0.32 /
///   damping 0.8，与 L2 参数族一致）；两步确认在卡内完成
///   （继续 → 确认删除）；RM 生效时改纯淡入淡出、无缩放
///   （代码路径模拟）。删除只改本区实验状态，可一键重置。
///
/// 默认预期（待截图与走查验证，不预设结论）：自定义版在一致性、
/// 无障碍与维护成本上大概率不占优；若实测如此，结论栏如实写。
struct V5GlassLabDialogSection: View {
    /// RT/RM 生效值（根视图合并系统设置与模拟开关后下发）。
    let rtActive: Bool
    let rmActive: Bool

    @Environment(\.colorScheme) private var colorScheme

    // 原生流程：0 空闲 / 1 第一段 / 2 第二段。
    @State private var nativeStep = 0
    @State private var nativeDeleted = false

    // 自定义流程。
    @State private var customShown = false
    @State private var customStep = 1
    @State private var customDeleted = false

    var body: some View {
        ZStack {
            VStack(alignment: .leading, spacing: 12) {
                V5GlassLabSectionHeader(
                    title: "L4 · 原生 Dialog 与自定义玻璃 Dialog",
                    subtitle: "同一删除场景、两套实现、都保留二次确认；自定义版用实验室玻璃表面 + spring 展开（RM 时改淡入淡出）"
                )
                Button {
                    nativeDeleted = false
                    nativeStep = 1
                } label: {
                    Label("原生：删除这条记录", systemImage: "trash")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.bordered)
                .tint(.red)
                .accessibilityIdentifier("v5.phase2.l4.btnNative")
                Text(nativeDeleted ? "原生流程：已删除（实验状态）" : "原生流程：未操作")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("v5.phase2.l4.nativeStatus")
                Button {
                    openCustom()
                } label: {
                    Label("自定义：删除这条记录", systemImage: "trash")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.bordered)
                .tint(.red)
                .accessibilityIdentifier("v5.phase2.l4.btnCustom")
                Text(customDeleted ? "自定义流程：已删除（实验状态）" : "自定义流程：未操作")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("v5.phase2.l4.customStatus")
                Button("重置实验状态") {
                    nativeDeleted = false
                    customDeleted = false
                    nativeStep = 0
                    customShown = false
                    customStep = 1
                }
                .font(.system(size: 13, weight: .medium))
                .accessibilityIdentifier("v5.phase2.l4.reset")
                Text("判读：比的不只是外观——原生版的系统渲染、VoiceOver 焦点与键盘行为是白送的；自定义版每一项都要自证。结论待 CI 截图与走查后填写。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("v5.phase2.l4")
            }
            if customShown {
                customOverlay
            }
        }
        .confirmationDialog(
            "删除这条记录？",
            isPresented: presentedBinding(step: 1),
            titleVisibility: .visible
        ) {
            Button("删除", role: .destructive) { nativeStep = 2 }
            Button("取消", role: .cancel) { nativeStep = 0 }
        } message: {
            Text("原生第一步确认。删除对象为实验状态，不涉及任何业务数据。")
        }
        .confirmationDialog(
            "再次确认：删除后不可恢复",
            isPresented: presentedBinding(step: 2),
            titleVisibility: .visible
        ) {
            Button("确认删除", role: .destructive) {
                nativeDeleted = true
                nativeStep = 0
            }
            Button("取消", role: .cancel) { nativeStep = 0 }
        } message: {
            Text("原生第二步确认（二次确认，两套实现都必须保留）。")
        }
    }

    private func presentedBinding(step: Int) -> Binding<Bool> {
        Binding(
            get: { nativeStep == step },
            set: { if !$0, nativeStep == step { nativeStep = 0 } }
        )
    }

    // MARK: - 自定义玻璃弹窗

    private func openCustom() {
        customDeleted = false
        customStep = 1
        if rmActive {
            withAnimation(.easeInOut(duration: 0.2)) { customShown = true }
        } else {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { customShown = true }
        }
    }

    private func closeCustom() {
        if rmActive {
            withAnimation(.easeInOut(duration: 0.2)) { customShown = false }
        } else {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { customShown = false }
        }
    }

    private var customOverlay: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.black.opacity(0.28))
            customCard
                .padding(24)
        }
        .frame(height: 380)
        .transition(rmActive ? .opacity : .opacity.combined(with: .scale(scale: 0.96)))
    }

    @ViewBuilder
    private var customCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("删除这条记录？", systemImage: "exclamationmark.triangle.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.red)
            Text(customStep == 1
                 ? "自定义玻璃弹窗 · 第一步确认。删除对象为实验状态，不涉及任何业务数据。"
                 : "第二步确认：删除后不可恢复（二次确认，两套实现都必须保留）。")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
            Text("步骤 \(customStep) / 2")
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                if customStep == 1 {
                    Button("取消") { closeCustom() }
                        .font(.system(size: 15, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .accessibilityIdentifier("v5.phase2.l4.customCancel")
                    Button {
                        if rmActive {
                            customStep = 2
                        } else {
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) { customStep = 2 }
                        }
                    } label: {
                        Text("继续").font(.system(size: 15, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .accessibilityIdentifier("v5.phase2.l4.customNext")
                } else {
                    Button("返回") { customStep = 1 }
                        .font(.system(size: 15, weight: .medium))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .accessibilityIdentifier("v5.phase2.l4.customBack")
                    Button {
                        customDeleted = true
                        closeCustom()
                    } label: {
                        Text("确认删除")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(Color.red, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .accessibilityIdentifier("v5.phase2.l4.customConfirm")
                }
            }
        }
        .padding(18)
        .background {
            if rtActive {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(v5LabColor(colorScheme == .dark ? 0x131815 : 0xFCFBF7))
            } else if #available(iOS 26.0, *) {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.clear)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            } else {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(.ultraThinMaterial)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.75)
        }
    }
}
