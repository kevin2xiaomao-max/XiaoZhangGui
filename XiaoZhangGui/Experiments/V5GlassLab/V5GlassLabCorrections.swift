import SwiftUI

/// V5 Phase 2 · 提交 0（前置修正项）—— 实验代码，禁止生产引用。
///
/// 落实用户 2026-12-06 三项设计修正中的第 1、2 项（第 3 项「坚持系统
/// TabView」由 L1 落实）：
/// 1. 品牌色：保留深墨绿 + 黑白灰品牌体系；系统蓝不得取代品牌强调色，
///    绿色继续承担经营语义。本区的色值全部**抄录自生产 Token 现值**
///    （逐项注明来源），只做对照陈列，不新建、不修改任何 Token。
/// 2. 字体：金额优先系统数字字体；Editorial 衬线仅用于适合的标题与
///    阅读场景。本区以同内容三排做中文真实渲染对照，判读标准见
///    V5-PHASE2-CORRECTIONS.md（结论待 CI 截图回收后补，不预填）。

// MARK: - 色板对照

private struct V5LabSwatch: Identifiable {
    let id = UUID()
    let name: String
    let lightHex: UInt32
    let darkHex: UInt32
    let role: String
    let source: String

    init(_ name: String, light: UInt32, dark: UInt32? = nil, role: String, source: String) {
        self.name = name
        self.lightHex = light
        self.darkHex = dark ?? light
        self.role = role
        self.source = source
    }

    var hexText: String {
        if lightHex == darkHex { return String(format: "#%06X", lightHex) }
        return String(format: "浅 #%06X · 深 #%06X", lightHex, darkHex)
    }
}

struct V5GlassLabPaletteSection: View {
    /// 色值来源（2026-12-06 抄录）：
    /// - DesignSystem/V400Tokens.swift（Fusion 定案）
    /// - DesignSystem/QuietAtlasTokens.swift（阶段 3/4 迁入）
    private let swatches: [V5LabSwatch] = [
        V5LabSwatch("中性 Hero 面", light: 0xFFFFFF, dark: 0x17171A,
                    role: "V6.1 D-4 中性化：经营头卡/Hero 主体面，绿只作 accent",
                    source: "V400Tokens.heroBackground"),
        V5LabSwatch("品牌绿 brandGreen", light: 0x1FA971,
                    role: "图表 / 选中 / 图形专用；禁大面积、禁正文、禁浅底按钮",
                    source: "V400Tokens.brandGreen"),
        V5LabSwatch("经营绿字 greenInk", light: 0x146B52, dark: 0x2FBF71,
                    role: "经营语义文本：收入、涨、达成——绿色继续承担经营语义",
                    source: "V400Tokens.greenInk"),
        V5LabSwatch("主按钮绿 primaryButton", light: 0x146B52,
                    role: "主操作实心按钮底（白字 6.45:1），双模同值",
                    source: "V400Tokens.primaryButton"),
        V5LabSwatch("统一画布", light: 0xFAF9F6, dark: 0x0B0B0D,
                    role: "V6.1 统一画布（暖白/深黑中性）",
                    source: "V400Tokens.pageBackground"),
        V5LabSwatch("QA 画布", light: 0xFAF9F6, dark: 0x0B0B0D,
                    role: "Quiet Atlas 画布（中性黑白灰）；与 Fusion 画布二选一待出口评审",
                    source: "QuietAtlasTokens.canvas"),
        V5LabSwatch("QA 墨 ink", light: 0x111113, dark: 0xF5F5F7,
                    role: "正文/金额主文字色（QA 轨）",
                    source: "QuietAtlasTokens.ink"),
        V5LabSwatch("纸面 paper", light: 0xFCFBF7, dark: 0x141416,
                    role: "报表 / 确认卡纸面（A 质感表面）",
                    source: "V400Tokens.paperAdaptive"),
        V5LabSwatch("品牌强调 accent", light: 0x146B52, dark: 0x2FBF71,
                    role: "V6.1 D-9 日历金删除后唯一强调：选中环/主操作，每屏一处",
                    source: "V6Tokens.accent"),
        V5LabSwatch("系统蓝 systemBlue", light: 0x0A84FF, dark: 0x409CFF,
                    role: "界限：只许系统控件原生着色与信息语义；不得作品牌强调色、不得进品牌 Token",
                    source: "iOS 系统色 / V400Tokens.infoInk 深色值同此"),
        V5LabSwatch("气泡蓝 userBubble", light: 0x0A6ED1,
                    role: "AI 用户气泡（用户既定案，白字达标）；属既有契约，不在本轮讨论范围",
                    source: "V400Tokens.userBubble"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            V5GlassLabSectionHeader(
                title: "修正 1 · 色板对照（品牌色）",
                subtitle: "深墨绿 + 黑白灰为品牌体系，绿色承担经营语义；系统蓝只许出现在系统控件原生着色与信息语义，不进品牌 Token。本区为抄录现值对照，未改任何 Token。"
            )
            VStack(spacing: 8) {
                ForEach(swatches) { swatch in
                    swatchRow(swatch)
                }
            }
            // 区标识挂在叶子文本上（不挂容器，防 iOS 27 容器标识遮蔽子元素查询）。
            Text("判读：深色行芯片在深底上的实际观感以 CI 深色截图为准；系统蓝行的「界限」是纪律陈述，不是配色建议。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("v5.phase2.palette")
        }
    }

    private func swatchRow(_ swatch: V5LabSwatch) -> some View {
        HStack(alignment: .top, spacing: 10) {
            HStack(spacing: 4) {
                chip(swatch.lightHex)
                chip(swatch.darkHex)
            }
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(swatch.name)
                        .font(.system(size: 13, weight: .semibold))
                    Text(swatch.hexText)
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Text(swatch.role)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Text("来源：\(swatch.source)")
                    .font(.system(size: 10))
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func chip(_ hex: UInt32) -> some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(v5LabColor(hex))
            .frame(width: 30, height: 30)
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.75)
            }
    }
}

// MARK: - 字体中文渲染对照

struct V5GlassLabFontSection: View {
    private let amountText = "¥128,400"
    private let subText = "今日 ¥3,260 · 门店收款 42 笔 · 较昨日 +8.4%"

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            V5GlassLabSectionHeader(
                title: "修正 2 · 字体中文渲染对照",
                subtitle: "同内容三排：A 系统数字字体 / B Georgia 衬线 / C 衬线标题 + 系统正文。内容为实验素材（真实感中文与金额），判读标准见 CORRECTIONS 文档。"
            )
            fontRow(tag: "A · 系统数字字体（金额优先口径）") {
                rowContent(amountFont: .system(size: 34, weight: .semibold, design: .rounded).monospacedDigit(),
                           titleFont: .system(size: 15, weight: .medium))
            }
            fontRow(tag: "B · Georgia 衬线（全排）") {
                rowContent(amountFont: Font.custom("Georgia", fixedSize: 34).weight(.semibold).monospacedDigit(),
                           titleFont: Font.custom("Georgia", fixedSize: 15).weight(.medium))
            }
            fontRow(tag: "C · 衬线标题 + 系统正文（Editorial 口径）") {
                rowContent(amountFont: .system(size: 34, weight: .semibold, design: .rounded).monospacedDigit(),
                           titleFont: Font.custom("Georgia", fixedSize: 17).weight(.semibold))
            }
            // 区标识挂在叶子文本上（不挂容器，防 iOS 27 容器标识遮蔽子元素查询）。
            Text("判读点：Georgia 无中文字形，B 排的中文实际由系统字体回退渲染，只有 ¥ 与数字是真 Georgia——截图中 B 排中英文字形笔形差异即为证据；A/C 两排金额的数字对齐与清晰度以截图实测为准。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("v5.phase2.font")
        }
    }

    private func fontRow<Content: View>(tag: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tag)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func rowContent(amountFont: Font, titleFont: Font) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("本月营业额")
                .font(titleFont)
                .foregroundStyle(.secondary)
            Text(amountText)
                .font(amountFont)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(subText)
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }
}
