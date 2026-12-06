import SwiftUI
import UIKit

/// V5 Phase 2 · L3 Metal/系统材质折射对照 —— 实验代码，禁止生产引用。
///
/// 结构（上一轮 L-A/L-B/L-C 成果并入本项，不删）：
/// 1. 三列对照舞台：同一块背景纹理、同一组文字覆盖层，三列只换
///    背景处理——Metal 折射（v5GlassRefract）/ 系统材质
///    （iOS 26 glassEffect，18–25 ultraThinMaterial）/ 纯色实底
///    （纸面现值）。可读性由 UI 测试对截图做文字区对比度近似测量
///    （方法与局限见笔记 §L3），结论须等实测数，不预填。
/// 2. 全幅折射区（原 L-A/L-B）：参数滑杆 + 色散独立开关，对照保留。
/// 3. 水滴边缘光区（原 L-C）：光源跟随手指，对照保留。
///
/// 采样纪律不变：shader 只采样 ImageRenderer 静态纹理缓存，
/// 非全屏实时截图；无逐帧驱动，静止零 GPU 工作。根视图的「降级
/// 模式」开启时全部 shader 关闭（对照列 1 退为系统材质）。
struct V5GlassLabRefractCompareSection: View {
    let seed: Int
    let degraded: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            V5GlassLabCompareStage(seed: seed, degraded: degraded)
            Divider()
            V5GlassLabRefractSection(seed: seed, degraded: degraded)
            Divider()
            V5GlassLabDropletSection(seed: seed, degraded: degraded)
        }
    }
}

// MARK: - 三列对照舞台

private struct V5GlassLabCompareStage: View {
    let seed: Int
    let degraded: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @StateObject private var cache = V5GlassLabTextureCache()

    private let stageHeight: CGFloat = 300
    // 列布局常数（UI 测试的对比度测量按同一组常数换算采样区，改这里须同步改测试）。
    private let margin: CGFloat = 16
    private let gap: CGFloat = 10
    private let cardY: CGFloat = 64
    private let cardHeight: CGFloat = 170
    private let cardRadius: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            V5GlassLabSectionHeader(
                title: "L3 · 折射对照（Metal / 系统材质 / 实底）",
                subtitle: "同纹理、同文字，三列只换背景处理；文字均为独立覆盖层（不参与采样），可读性以 UI 测试的对比度近似测量为准"
            )
            stage
            Text("列 1 的 Metal 折射参数为固定对照值（rim 18 / strength 0.85 / 色散 0.7 / 磨砂 0.35）；系统材质是否「不足」须凭截图与测量数下结论，本页不预设。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("v5.phase2.l3.compare")
        }
    }

    private func columnRects(in size: CGSize) -> [CGRect] {
        let colW = (size.width - margin * 2 - gap * 2) / 3
        return (0..<3).map { i in
            CGRect(x: margin + CGFloat(i) * (colW + gap), y: cardY, width: colW, height: cardHeight)
        }
    }

    private var stage: some View {
        GeometryReader { geo in
            let size = geo.size
            let rects = columnRects(in: size)
            let isDark = colorScheme == .dark
            ZStack {
                backdropLayer(size: size, isDark: isDark)
                // 列 1：Metal 折射（shader 对整幅纹理层生效，卡外原样返回）。
                if !degraded, let image = cache.image {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: size.width, height: size.height)
                        .layerEffect(
                            ShaderLibrary.v5GlassRefract(
                                .float4(Float(rects[0].origin.x), Float(rects[0].origin.y), Float(rects[0].width), Float(rects[0].height)),
                                .float2(Float(size.width), Float(size.height)),
                                .float(Float(cardRadius)),
                                .float(18),
                                .float(0.85),
                                .float(0.7),
                                .float(0.35)
                            ),
                            maxSampleOffset: CGSize(width: 80, height: 80)
                        )
                        .allowsHitTesting(false)
                }
                if degraded {
                    materialCard(rect: rects[0])
                }
                // 列 2：系统材质。
                materialCard(rect: rects[1])
                // 列 3：纯色实底（纸面现值抄录：浅 #FCFBF7 / 深 #131815）。
                RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                    .fill(v5LabColor(isDark ? 0x131815 : 0xFCFBF7))
                    .frame(width: rects[2].width, height: rects[2].height)
                    .position(x: rects[2].midX, y: rects[2].midY)
                    .allowsHitTesting(false)
                // 三列相同的文字覆盖层 + 列名。
                ForEach(0..<3, id: \.self) { i in
                    columnText(rect: rects[i])
                    Text(["Metal 折射", "系统材质", "纯色实底"][i])
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .position(x: rects[i].midX, y: rects[i].maxY + 16)
                        .allowsHitTesting(false)
                }
                // 三列共同描边（保证列界在任何背景处理下可辨）。
                ForEach(0..<3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.18), lineWidth: 0.75)
                        .frame(width: rects[i].width, height: rects[i].height)
                        .position(x: rects[i].midX, y: rects[i].midY)
                        .allowsHitTesting(false)
                }
            }
            .onAppear { cache.refresh(seed: seed, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: seed) { _, _ in cache.refresh(seed: seed, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: isDark) { _, _ in cache.refresh(seed: seed, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: size) { _, newSize in cache.refresh(seed: seed, isDark: isDark, size: newSize, scale: displayScale) }
        }
        .frame(height: stageHeight)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
        }
        .accessibilityIdentifier("v5.phase2.l3.stage")
    }

    @ViewBuilder
    private func backdropLayer(size: CGSize, isDark: Bool) -> some View {
        if let image = cache.image {
            Image(uiImage: image)
                .resizable()
                .frame(width: size.width, height: size.height)
        } else {
            V5GlassLabBackdrop(seed: seed, isDark: isDark)
                .frame(width: size.width, height: size.height)
        }
    }

    @ViewBuilder
    private func materialCard(rect: CGRect) -> some View {
        if #available(iOS 26.0, *) {
            Rectangle()
                .fill(Color.clear)
                .frame(width: rect.width, height: rect.height)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: cardRadius, style: .continuous))
                .position(x: rect.midX, y: rect.midY)
                .allowsHitTesting(false)
        } else {
            RoundedRectangle(cornerRadius: cardRadius, style: .continuous)
                .fill(.ultraThinMaterial)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
                .allowsHitTesting(false)
        }
    }

    private func columnText(rect: CGRect) -> some View {
        VStack(spacing: 3) {
            Text("¥3,260")
                .font(.system(size: 17, weight: .semibold, design: .rounded).monospacedDigit())
            Text("门店收款")
                .font(.system(size: 11, weight: .medium))
            Text("实验素材")
                .font(.system(size: 8.5))
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(.primary)
        .frame(width: rect.width - 8, height: rect.height)
        .position(x: rect.midX, y: rect.midY)
        .allowsHitTesting(false)
    }
}

// MARK: - 全幅折射舞台（原 L-A/L-B）

/// 参数滑杆全开：rim 宽度 / 折射强度 / 色散 / 磨砂；色散有独立开关
/// （关掉即纯折射单采样路径，回到 L-A 的形态）；静态纹理采样，
/// 非全屏实时截图。
struct V5GlassLabRefractSection: View {
    let seed: Int
    let degraded: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @StateObject private var cache = V5GlassLabTextureCache()

    @State private var rim: Double = 26
    @State private var strength: Double = 1.0
    @State private var dispersionOn: Bool = true
    @State private var dispersion: Double = 1.0
    @State private var frost: Double = 0.5

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            V5GlassLabSectionHeader(
                title: "L3 · 全幅 Metal 折射",
                subtitle: "圆角矩形 SDF + 有限差分法线 + 边缘带折射 + 可选 RGB 色散；仅采样静态纹理"
            )
            stage
            V5GlassLabSliderRow(label: "rim 边缘带", valueText: String(format: "%.0f pt", rim)) {
                Slider(value: $rim, in: 8...60, step: 1)
            }
            V5GlassLabSliderRow(label: "折射强度", valueText: String(format: "%.2f", strength)) {
                Slider(value: $strength, in: 0...1.6, step: 0.05)
            }
            Toggle("RGB 色散（沿法线三采样）", isOn: $dispersionOn)
                .font(.system(size: 13, weight: .medium))
            V5GlassLabSliderRow(label: "色散量", valueText: String(format: "%.2f", dispersion)) {
                Slider(value: $dispersion, in: 0...2.0, step: 0.05)
            }
            .disabled(!dispersionOn)
            .opacity(dispersionOn ? 1 : 0.4)
            V5GlassLabSliderRow(label: "磨砂回退", valueText: String(format: "%.2f", frost)) {
                Slider(value: $frost, in: 0...1.0, step: 0.05)
            }
            Text("判读：rim 带内应见背景被向内拉伸/推移、带外像素原样；色散开启时高对比边缘出现细微红/青分离，关闭后消失；磨砂只作用于带内。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var stage: some View {
        GeometryReader { geo in
            let size = geo.size
            let rect = CGRect(x: 56, y: 58, width: size.width - 112, height: 190)
            let isDark = colorScheme == .dark
            ZStack {
                backdropLayer(size: size, isDark: isDark)
                if !degraded, let image = cache.image {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: size.width, height: size.height)
                        .layerEffect(
                            ShaderLibrary.v5GlassRefract(
                                .float4(Float(rect.origin.x), Float(rect.origin.y), Float(rect.width), Float(rect.height)),
                                .float2(Float(size.width), Float(size.height)),
                                .float(22),
                                .float(Float(rim)),
                                .float(Float(strength)),
                                .float(dispersionOn ? Float(dispersion) : 0),
                                .float(Float(frost))
                            ),
                            maxSampleOffset: CGSize(width: 120, height: 120)
                        )
                        .allowsHitTesting(false)
                }
                // 卡片文字（独立覆盖层，不参与 shader 采样）。
                VStack(spacing: 4) {
                    Text("本月营业额")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("¥128,400")
                        .font(.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit())
                    Text("实验素材 · 非业务数据")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
                .allowsHitTesting(false)
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.22), lineWidth: 0.75)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                    .allowsHitTesting(false)
                if degraded {
                    Text("降级：shader 关闭")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.orange.opacity(0.85), in: Capsule())
                        .foregroundStyle(.black)
                        .position(x: size.width - 66, y: 20)
                }
            }
            .onAppear { cache.refresh(seed: seed, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: seed) { _, _ in cache.refresh(seed: seed, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: isDark) { _, _ in cache.refresh(seed: seed, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: size) { _, newSize in cache.refresh(seed: seed, isDark: isDark, size: newSize, scale: displayScale) }
        }
        .frame(height: 300)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
        }
        .accessibilityIdentifier("v5.glasslab.stageRefract")
    }

    @ViewBuilder
    private func backdropLayer(size: CGSize, isDark: Bool) -> some View {
        if let image = cache.image {
            Image(uiImage: image)
                .resizable()
                .frame(width: size.width, height: size.height)
        } else {
            V5GlassLabBackdrop(seed: seed, isDark: isDark)
                .frame(width: size.width, height: size.height)
        }
    }
}

// MARK: - 水滴边缘光舞台（原 L-C）

/// 触点 = 光源：入口棱镜三环高光 + 出口暖焦散 + 边缘压暗，全部由
/// v5GlassDropletLight 单次层合成；手势只在拖动时更新状态，松手
/// 不动。Reduce Transparency 时（根视图 RT 档生效）整层不挂载。
struct V5GlassLabDropletSection: View {
    let seed: Int
    let degraded: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @StateObject private var cache = V5GlassLabTextureCache()

    @State private var lightPos = CGPoint(x: 0.32, y: 0.30)
    @State private var dragging = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            V5GlassLabSectionHeader(
                title: "L3 · 水滴边缘光",
                subtitle: "手指按住拖动 = 移动光源；棱镜三环高光在入口侧、暖焦散在出口侧；Reduce Transparency 时整层关闭"
            )
            stage
            Text("判读：高光环应贴近光源一侧的卡片内缘，焦散暖斑在其对侧；松手后画面静止（无动画循环）。本区 RT 判定走系统设置（模拟开关不替代系统级 RT 对 shader 层的裁决，属真机验收项）。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var stage: some View {
        GeometryReader { geo in
            let size = geo.size
            let rect = CGRect(x: 56, y: 46, width: size.width - 112, height: 168)
            let isDark = colorScheme == .dark
            let lightPoint = CGPoint(x: lightPos.x * size.width, y: lightPos.y * size.height)
            ZStack {
                backdropLayer(size: size, isDark: isDark)
                if !degraded, !reduceTransparency, let image = cache.image {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: size.width, height: size.height)
                        .layerEffect(
                            ShaderLibrary.v5GlassDropletLight(
                                .float4(Float(rect.origin.x), Float(rect.origin.y), Float(rect.width), Float(rect.height)),
                                .float2(Float(size.width), Float(size.height)),
                                .float(24),
                                .float2(Float(lightPoint.x), Float(lightPoint.y)),
                                .float(1)
                            ),
                            maxSampleOffset: CGSize(width: 40, height: 40)
                        )
                        .allowsHitTesting(false)
                }
                VStack(spacing: 4) {
                    Text("今日待办")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                    Text("6 项 · 已完成 2")
                        .font(.system(size: 20, weight: .semibold, design: .rounded).monospacedDigit())
                    Text("实验素材 · 非业务数据")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
                .allowsHitTesting(false)
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.22), lineWidth: 0.75)
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                    .allowsHitTesting(false)
                // 光源指示点（实验页自有 UI，非生产语言）。
                Circle()
                    .fill(Color.white)
                    .frame(width: 14, height: 14)
                    .overlay { Circle().strokeBorder(Color.black.opacity(0.35), lineWidth: 1) }
                    .shadow(color: .black.opacity(0.35), radius: 4, y: 1)
                    .position(lightPoint)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        dragging = true
                        lightPos = CGPoint(
                            x: min(max(value.location.x / max(size.width, 1), 0.02), 0.98),
                            y: min(max(value.location.y / max(size.height, 1), 0.02), 0.98)
                        )
                    }
                    .onEnded { _ in dragging = false }
            )
            .onAppear { cache.refresh(seed: seed, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: seed) { _, _ in cache.refresh(seed: seed, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: isDark) { _, _ in cache.refresh(seed: seed, isDark: isDark, size: size, scale: displayScale) }
            .onChange(of: size) { _, newSize in cache.refresh(seed: seed, isDark: isDark, size: newSize, scale: displayScale) }
        }
        .frame(height: 250)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.75)
        }
        .accessibilityIdentifier("v5.glasslab.stageDroplet")
    }

    @ViewBuilder
    private func backdropLayer(size: CGSize, isDark: Bool) -> some View {
        if let image = cache.image {
            Image(uiImage: image)
                .resizable()
                .frame(width: size.width, height: size.height)
        } else {
            V5GlassLabBackdrop(seed: seed, isDark: isDark)
                .frame(width: size.width, height: size.height)
        }
    }
}
