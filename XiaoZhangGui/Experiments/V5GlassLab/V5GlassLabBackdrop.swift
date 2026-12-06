import SwiftUI
import UIKit

/// V5 Phase 2 · GlassLab 实验背景 —— 实验代码，禁止生产引用。
///
/// 背景采样策略（用户硬约束的落地方式）：
/// - 本实验**禁止全屏实时截图采样**。折射/色散 shader 只采样一块可控背景：
///   下方 `V5GlassLabBackdrop` 用代码绘制的模拟经营版式（金额、柱状条、文字行），
///   经 `ImageRenderer` 渲染为**静态纹理**后缓存，shader 采样该纹理。
/// - 纹理只在内容变化时重渲染：seed（背景版本）、深/浅、舞台尺寸任一变化
///   才刷新（见 `V5GlassLabTextureCache.refresh` 的 key 去重）；参数滑杆、
///   手势、光源角变化**不**触发重渲染。
/// - 背景内容是**实验素材，不是真实业务数据**：版式取真实感（金额/柱图/
///   记录行），数值由 seed 决定的固定数组生成，画面左上角恒有
///   「实验素材 · 非业务数据」标记，截图评审时可直接辨识。
/// - 与生产环境的差距：生产页面背景是实时业务视图，采样方案（离屏纹理
///   缓存粒度、更新时机、与滚动的同步）不在本实验下结论，留待 Phase 2
///   出口评审（见 V5-GLASSLAB-NOTES.md）。

/// 代码绘制的实验背景版式。颜色由 `isDark` 显式决定（不依赖环境），
/// 保证 ImageRenderer 渲染结果与显示外观严格一致。
struct V5GlassLabBackdrop: View {
    let seed: Int
    let isDark: Bool

    private var paper: Color { isDark ? Color(red: 0.07, green: 0.08, blue: 0.075) : Color(red: 0.965, green: 0.955, blue: 0.93) }
    private var ink: Color { isDark ? Color(red: 0.93, green: 0.92, blue: 0.88) : Color(red: 0.11, green: 0.105, blue: 0.09) }
    private var subInk: Color { ink.opacity(0.55) }
    private var deepGreen: Color { isDark ? Color(red: 0.25, green: 0.55, blue: 0.40) : Color(red: 0.10, green: 0.33, blue: 0.22) }
    private var gold: Color { Color(red: 0.72, green: 0.55, blue: 0.16) }

    /// 柱高（相对值 0...1）：三套固定数组，seed 决定用哪套——内容变化可辨，
    /// 又完全确定性（同一 seed 永远同一画面，便于截图对比）。
    private var barHeights: [Double] {
        switch seed % 3 {
        case 0: return [0.42, 0.58, 0.50, 0.72, 0.64, 0.86, 1.0]
        case 1: return [0.90, 0.66, 0.78, 0.52, 0.70, 0.44, 0.60]
        default: return [0.30, 0.44, 0.92, 0.58, 0.48, 0.76, 0.68]
        }
    }

    private var headlineAmount: String {
        switch seed % 3 {
        case 0: return "¥ 12,480"
        case 1: return "¥ 9,736"
        default: return "¥ 15,204"
        }
    }

    private var recordRows: [(String, String, Color)] {
        [
            ("门店收款", "+ ¥1,280", deepGreen),
            ("美团外卖", "+ ¥864", gold),
            ("配送 · 302 室", "两箱水", subInk),
            ("临期处理", "− ¥96", Color(red: 0.72, green: 0.30, blue: 0.22)),
        ]
    }

    var body: some View {
        ZStack {
            paper
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text("实验素材 · 非业务数据")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(gold.opacity(0.85), in: Capsule())
                        .foregroundStyle(Color.black.opacity(0.75))
                    Text("今日经营 · 背景纹理")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(subInk)
                    Spacer()
                }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(headlineAmount)
                        .font(.system(size: 30, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(ink)
                    Text("较昨日 +8.4%")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(deepGreen)
                }
                // 柱状条：给折射带提供高对比、方向明确的采样内容。
                HStack(alignment: .bottom, spacing: 7) {
                    ForEach(Array(barHeights.enumerated()), id: \.offset) { index, h in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(index == barHeights.count - 1 ? gold : deepGreen)
                            .frame(height: 64 * h)
                    }
                }
                .frame(height: 64, alignment: .bottom)
                Divider().overlay(subInk.opacity(0.4))
                VStack(spacing: 7) {
                    ForEach(Array(recordRows.enumerated()), id: \.offset) { _, row in
                        HStack(spacing: 8) {
                            Circle().fill(row.2).frame(width: 7, height: 7)
                            Text(row.0)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(ink)
                            Spacer()
                            Text(row.1)
                                .font(.system(size: 12, weight: .medium).monospacedDigit())
                                .foregroundStyle(row.2)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(14)
        }
    }
}

/// 背景纹理缓存：按 (seed, 深浅, 尺寸, 像素密度) 去重渲染。
/// 只被实验页引用；渲染在主线程按需发生（内容变化时一次），不是逐帧采样。
@MainActor
final class V5GlassLabTextureCache: ObservableObject {
    @Published private(set) var image: UIImage?
    /// 当前纹理对应的逻辑尺寸（pt）；与舞台尺寸不一致时视为过期。
    @Published private(set) var contentSize: CGSize = .zero
    private var renderedKey: String?

    func refresh(seed: Int, isDark: Bool, size: CGSize, scale: CGFloat) {
        guard size.width > 1, size.height > 1 else { return }
        let key = "\(seed)|\(isDark)|\(Int(size.width))x\(Int(size.height))|\(scale)"
        guard key != renderedKey else { return }
        renderedKey = key
        let content = V5GlassLabBackdrop(seed: seed, isDark: isDark)
            .frame(width: size.width, height: size.height)
        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        image = renderer.uiImage
        contentSize = size
    }
}

/// 实验内真实计算：对纹理像素求平均亮度（16×16 缩绘后 Rec.709 加权）。
/// 供 L-D 弹性按钮的异步任务调用——任务输入输出都是真实纹理数据，
/// 状态由 Task 的真实完成驱动，不用定时器冒充（见 V5GlassLabSpringButton）。
enum V5GlassLabTextureStats {
    static func averageLuminance(of image: UIImage) -> Double? {
        guard let cgImage = image.cgImage else { return nil }
        let side = 16
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        guard let context = CGContext(
            data: &pixels,
            width: side, height: side,
            bitsPerComponent: 8,
            bytesPerRow: side * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        context.interpolationQuality = .medium
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
        var sum = 0.0
        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255.0
            let g = Double(pixels[i + 1]) / 255.0
            let b = Double(pixels[i + 2]) / 255.0
            sum += 0.2126 * r + 0.7152 * g + 0.0722 * b
        }
        return sum / Double(side * side)
    }
}
