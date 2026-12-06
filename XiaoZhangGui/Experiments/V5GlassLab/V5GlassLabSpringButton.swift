import SwiftUI
import UIKit

/// V5 Phase 2 · L2 Glass Button 三档材质 —— 实验代码，禁止生产引用。
///
/// 同一动作、同一文案，三档并列对照：
/// - A 系统玻璃档：iOS 26 走系统 `.glass` 按钮样式（按压反馈由系统
///   玻璃提供，不受下方 spring 滑杆影响——这正是对照点）；iOS 18–25
///   分档回退为材质胶囊（与 B 档同形，界面上如实标注）。
/// - B 材质档：ultraThinMaterial 胶囊 + 发丝线，按压形变走实验室
///   spring 样式（参数滑杆可调，沿用上一轮 L-D 的实现与参数）。
/// - C 实色档：品牌主按钮绿实色（抄录 primaryButton #146B52 现值），
///   即 Reduce Transparency 语境的应有呈现，常驻作为 RT 基准。
/// RT 生效（系统设置或实验页模拟开关）时，A/B 两档一并退为实色
/// （代码路径模拟，截图附件带 -rt）；RM 生效时 spring 形变关闭、
/// 只留透明度反馈（代码路径模拟，系统实测属真机验收）。
///
/// 动作真实性：三档共用一个真实异步任务——把下方缩略舞台的背景
/// 纹理交给 detached task 做像素统计（平均亮度），状态机
/// 空闲 → 处理中 → 已完成 由 Task 真实生命周期驱动，处理中三档
/// 全部禁用；禁止定时器/假延时冒充（2.5s 回空闲只是呈现停留）。
struct V5GlassLabButtonSection: View {
    /// RT/RM 生效值（根视图合并系统设置与模拟开关后下发）。
    let rtActive: Bool
    let rmActive: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @StateObject private var cache = V5GlassLabTextureCache()

    @State private var response: Double = 0.32
    @State private var damping: Double = 0.62

    private enum JobState: Equatable {
        case idle
        case running
        case done(String)
    }

    @State private var jobState: JobState = .idle
    @State private var jobToken: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            V5GlassLabSectionHeader(
                title: "L2 · Glass Button 三档材质",
                subtitle: "A 系统玻璃（iOS 26 系统样式）/ B 材质 + 实验室 spring / C 实色（RT 基准）；三档共用同一真实异步统计任务"
            )
            taskInputThumbnail
            tierGlass
            tierMaterial
            tierSolid
            statusLabel
            V5GlassLabSliderRow(label: "response", valueText: String(format: "%.2f", response)) {
                Slider(value: $response, in: 0.15...0.8, step: 0.01)
            }
            V5GlassLabSliderRow(label: "dampingFraction", valueText: String(format: "%.2f", damping)) {
                Slider(value: $damping, in: 0.3...1.0, step: 0.01)
            }
            Text("判读：A 档在本机系统版本下走哪条路径以 CI 模拟器为准（截图中标注行会写明）；RT 模拟开启时 A/B 退实色与 C 一致属预期。spring 滑杆只影响 B/C 两档。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("v5.phase2.l2")
        }
    }

    // MARK: - 任务输入纹理（缩略舞台：既是任务的真实输入，也供肉眼核对）

    private var taskInputThumbnail: some View {
        GeometryReader { geo in
            let size = geo.size
            let isDark = colorScheme == .dark
            ZStack(alignment: .bottomLeading) {
                if let image = cache.image {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: size.width, height: size.height)
                } else {
                    V5GlassLabBackdrop(seed: 0, isDark: isDark)
                        .frame(width: size.width, height: size.height)
                }
                Text("任务输入纹理（实验素材）")
                    .font(.system(size: 9, weight: .bold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.black.opacity(0.45), in: Capsule())
                    .foregroundStyle(.white)
                    .padding(8)
            }
            .onAppear { cache.refresh(seed: 0, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: isDark) { _, _ in cache.refresh(seed: 0, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: size) { _, newSize in cache.refresh(seed: 0, isDark: isDark, size: newSize, scale: displayScale) }
        }
        .frame(height: 110)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - 三档

    private var buttonText: String {
        jobState == .running ? "统计中…" : "统计纹理亮度"
    }

    @ViewBuilder
    private var tierGlass: some View {
        tierRow(label: rtActive ? "A · 系统玻璃档（RT 生效 → 实色）" : "A · 系统玻璃档") {
            if rtActive {
                solidCapsule(identifier: "v5.phase2.l2.btnGlass")
            } else if #available(iOS 26.0, *) {
                Button(action: runJob) {
                    HStack(spacing: 8) {
                        if jobState == .running { ProgressView().controlSize(.small) }
                        Text(buttonText).font(.system(size: 15, weight: .semibold))
                    }
                    .padding(.horizontal, 20)
                    .frame(height: 48)
                }
                .buttonStyle(.glass)
                .disabled(jobState == .running)
                .accessibilityIdentifier("v5.phase2.l2.btnGlass")
            } else {
                // iOS 18–25 分档回退：与 B 档同形材质胶囊（系统玻璃样式不可用）。
                materialCapsule(identifier: "v5.phase2.l2.btnGlass")
            }
        }
    }

    @ViewBuilder
    private var tierMaterial: some View {
        tierRow(label: rtActive ? "B · 材质档（RT 生效 → 实色）" : "B · 材质档 + spring") {
            if rtActive {
                solidCapsule(identifier: "v5.phase2.l2.btnMaterial")
            } else {
                materialCapsule(identifier: "v5.phase2.l2.btnMaterial")
            }
        }
    }

    private var tierSolid: some View {
        tierRow(label: "C · 实色档（RT 基准）") {
            solidCapsule(identifier: "v5.phase2.l2.btnSolid")
        }
    }

    private func tierRow<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 168, alignment: .leading)
            content()
            Spacer(minLength: 0)
        }
    }

    private func materialCapsule(identifier: String) -> some View {
        Button(action: runJob) {
            HStack(spacing: 8) {
                if jobState == .running { ProgressView().controlSize(.small) }
                Text(buttonText).font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(.primary)
            .padding(.horizontal, 20)
            .frame(height: 48)
            .background(.ultraThinMaterial, in: Capsule())
            .overlay {
                Capsule().strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.75)
            }
        }
        .buttonStyle(V5GlassLabSpringButtonStyle(
            response: response, dampingFraction: damping, reduceMotion: rmActive
        ))
        .disabled(jobState == .running)
        .accessibilityIdentifier(identifier)
    }

    private func solidCapsule(identifier: String) -> some View {
        Button(action: runJob) {
            HStack(spacing: 8) {
                if jobState == .running {
                    ProgressView().controlSize(.small).tint(.white)
                }
                Text(buttonText).font(.system(size: 15, weight: .semibold))
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
            .frame(height: 48)
            .background(v5LabColor(0x146B52), in: Capsule())
        }
        .buttonStyle(V5GlassLabSpringButtonStyle(
            response: response, dampingFraction: damping, reduceMotion: rmActive
        ))
        .disabled(jobState == .running)
        .accessibilityIdentifier(identifier)
    }

    // MARK: - 状态与任务

    @ViewBuilder
    private var statusLabel: some View {
        let text: String = switch jobState {
        case .idle: "状态：空闲"
        case .running: "状态：处理中"
        case .done(let detail): "状态：已完成 · \(detail)"
        }
        Text(text)
            .font(.system(size: 13, weight: .medium).monospacedDigit())
            .foregroundStyle(.secondary)
            .accessibilityIdentifier("v5.phase2.l2.status")
    }

    /// 真实异步任务：把任务输入纹理交给 detached task 做像素统计，
    /// 状态由任务的真实生命周期驱动（与上一轮 L-D 同实现）。
    private func runJob() {
        guard jobState != .running else { return }
        jobToken += 1
        let token = jobToken
        jobState = .running
        let image = cache.image
        Task {
            let detail: String
            if let image {
                let luminance = await Task.detached(priority: .userInitiated) {
                    V5GlassLabTextureStats.averageLuminance(of: image)
                }.value
                if let luminance {
                    detail = String(format: "平均亮度 %.3f", luminance)
                } else {
                    detail = "纹理不可读"
                }
            } else {
                detail = "纹理未就绪"
            }
            guard token == jobToken else { return }
            jobState = .done(detail)
            // 纯呈现停留：2.5s 后回到空闲（不影响上面的状态真实性）。
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard token == jobToken else { return }
            if case .done = jobState { jobState = .idle }
        }
    }
}

/// 按压形变 ButtonStyle（沿用上一轮 L-D）：形变只由真实 isPressed
/// 驱动；Reduce Motion 生效时不缩放、不提亮，只留透明度反馈。
struct V5GlassLabSpringButtonStyle: ButtonStyle {
    let response: Double
    let dampingFraction: Double
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && !reduceMotion
        return configuration.label
            .scaleEffect(pressed ? 0.93 : 1.0)
            .brightness(pressed ? 0.07 : 0.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(
                reduceMotion ? nil : .spring(response: response, dampingFraction: dampingFraction),
                value: configuration.isPressed
            )
    }
}
