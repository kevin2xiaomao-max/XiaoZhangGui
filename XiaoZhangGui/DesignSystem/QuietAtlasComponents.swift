import SwiftUI

/// Quiet Atlas 共享组件。数值全部取自 QuietAtlasTokens（Native + Atlas Visa 规格），
/// 页面只许调用组件与 Token，禁止在页面内另写颜色 / 圆角 / 阴影。

// MARK: - 页面画布（Native §4 Atmosphere：暖白/深黑 + 顶部雾气）

extension View {
    /// Quiet Atlas 画布：canvas 满铺 + 顶部 330pt 雾气渐隐（Native Quiet 氛围）。
    /// 逐页迁移时替代旧画布修饰符；未迁移页面不受影响。
    func qaCanvas() -> some View {
        background {
            ZStack(alignment: .top) {
                QuietAtlasTokens.canvas
                LinearGradient(
                    colors: [QuietAtlasTokens.mist.opacity(0.9), QuietAtlasTokens.mist.opacity(0)],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 330)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .ignoresSafeArea()
        }
    }

    /// V6 画布（V6 Phase 2 起逐页迁移）：与 qaCanvas 同构（canvas 满铺 +
    /// 顶部 330pt 雾气渐隐），令牌源换为 V6Tokens（Light 暖白 / Dark 深黑，
    /// 雾气中性，V6.1 D-1）。未迁移页面继续用 qaCanvas，不受影响。
    func v6Canvas() -> some View {
        background {
            ZStack(alignment: .top) {
                V6Tokens.canvas
                LinearGradient(
                    colors: [V6Tokens.mist.opacity(0.9), V6Tokens.mist.opacity(0)],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 330)
                .frame(maxHeight: .infinity, alignment: .top)
            }
            .ignoresSafeArea()
        }
    }
}

// MARK: - 玻璃面板（Native §4 Glass Panel）

/// 唯一面板形态：玻璃填充 + 材质模糊 + 0.5pt 顶光边 + 全系统唯一阴影。
/// radius 按版位取 Radius.panelHero / panel / panelTile；pad 取 Space.panelPad。
struct QAPanel<Content: View>: View {
    var radius: CGFloat = QuietAtlasTokens.Radius.panel
    var pad: CGFloat = QuietAtlasTokens.Space.panelPad
    var clear: Bool = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(pad)
            .background {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: radius, style: .continuous)
                            .fill(clear ? QuietAtlasTokens.glassClear : QuietAtlasTokens.glass)
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(QuietAtlasTokens.rimGradient, lineWidth: 0.5)
            }
            .shadow(color: QuietAtlasTokens.panelShadowColor,
                    radius: QuietAtlasTokens.panelShadowRadius,
                    y: QuietAtlasTokens.panelShadowY)
    }
}

// MARK: - 大数字（Native §4 Figure）

/// 数字 + 单位同基线：单位约 40% 尺寸、ink2。currency 置于数字前（如 ¥）。
/// 行内金额不用本组件，用普通文本 + rowValue 等宽数字。
struct QAFigure: View {
    let value: String
    var unit: String? = nil
    var currency: String? = nil
    var size: CGFloat = 64

    var body: some View {
        HStack(alignment: .lastTextBaseline, spacing: 3) {
            if let currency {
                Text(currency)
                    .font(QuietAtlasTokens.figureUnit(size: size * 0.4))
                    .foregroundStyle(QuietAtlasTokens.ink2)
            }
            Text(value)
                .font(QuietAtlasTokens.figure(size: size))
                .foregroundStyle(QuietAtlasTokens.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let unit {
                Text(unit)
                    .font(QuietAtlasTokens.figureUnit(size: size * 0.4))
                    .foregroundStyle(QuietAtlasTokens.ink2)
            }
        }
    }
}

// MARK: - 护照卡（Atlas Visa §5 Passport Card）

enum QAPassportTone {
    case navy, crimson, teal

    var gradient: LinearGradient {
        switch self {
        case .navy:
            return LinearGradient(colors: [QuietAtlasTokens.passportNavyTop,
                                           QuietAtlasTokens.passportNavyBottom],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        case .crimson:
            return LinearGradient(colors: [QuietAtlasTokens.passportCrimsonTop,
                                           QuietAtlasTokens.passportCrimsonBottom],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        case .teal:
            return LinearGradient(colors: [QuietAtlasTokens.passportTealTop,
                                           QuietAtlasTokens.passportTealBottom],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

struct QAPassportMetric: Identifiable {
    let id = UUID()
    let label: String
    let value: String
}

/// 深色渐变数据卡：压缩大写小标签 + 36pt 压缩大数字，2 列网格（源规格 2×3，按内容取行数）。
/// crimson 仅限临期 / 风险；teal 仅限配送；其余数据场景一律 navy。
struct QAPassportCard: View {
    let title: String
    var tone: QAPassportTone = .navy
    let metrics: [QAPassportMetric]
    var footer: String? = nil

    private let columns = [GridItem(.flexible(), alignment: .leading),
                           GridItem(.flexible(), alignment: .leading)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(QuietAtlasTokens.passportLabel)
                .tracking(1.6)
                .foregroundStyle(QuietAtlasTokens.passportInk2)

            LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                ForEach(metrics) { metric in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(metric.label)
                            .font(QuietAtlasTokens.passportLabel)
                            .tracking(1.2)
                            .foregroundStyle(QuietAtlasTokens.passportInk3)
                        Text(metric.value)
                            .font(QuietAtlasTokens.passportFigure())
                            .fontWidth(.condensed)
                            .foregroundStyle(QuietAtlasTokens.passportInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
            }

            if let footer {
                Rectangle()
                    .fill(QuietAtlasTokens.passportHairline)
                    .frame(height: 0.5)
                Text(footer)
                    .font(QuietAtlasTokens.caption)
                    .foregroundStyle(QuietAtlasTokens.passportInk2)
            }
        }
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: QuietAtlasTokens.Radius.passport, style: .continuous)
                .fill(tone.gradient)
        }
    }
}

// MARK: - Editorial 分节标题（Olive Hashmark 骨架的本地化）

/// 分节靠标题 + 留白，不靠盒子。trailer 为该组数值的单位说明，右对齐 ink2。
struct QASectionHead: View {
    let title: String
    var trailer: String? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(QuietAtlasTokens.sectionHead)
                .foregroundStyle(QuietAtlasTokens.ink)
            Spacer()
            if let trailer {
                Text(trailer)
                    .font(QuietAtlasTokens.caption)
                    .foregroundStyle(QuietAtlasTokens.ink2)
            }
        }
    }
}

// MARK: - Chip（Atlas：灰药丸，永不染蓝）

struct QAChip: View {
    let title: String
    var selected: Bool = false

    var body: some View {
        Text(title)
            .font(QuietAtlasTokens.label)
            .foregroundStyle(selected ? QuietAtlasTokens.ink : QuietAtlasTokens.ink2)
            .padding(.horizontal, 13)
            .frame(height: 38)
            .background {
                Capsule().fill(selected ? QuietAtlasTokens.hairline : QuietAtlasTokens.well)
            }
    }
}

// MARK: - 列表行（Native §4 List Row：54 / 66pt，发丝线缩进至文本边）

struct QARow: View {
    let title: String
    var subline: String? = nil
    var value: String? = nil
    var isCurrent: Bool = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(isCurrent ? QuietAtlasTokens.rowTitleCurrent : QuietAtlasTokens.rowTitle)
                    .foregroundStyle(QuietAtlasTokens.ink)
                    .lineLimit(2)
                if let subline {
                    Text(subline)
                        .font(QuietAtlasTokens.subline)
                        .foregroundStyle(QuietAtlasTokens.ink2)
                        .lineLimit(1)
                }
            }
            Spacer()
            if let value {
                Text(value)
                    .font(QuietAtlasTokens.rowValue)
                    .foregroundStyle(isCurrent ? QuietAtlasTokens.accent : QuietAtlasTokens.ink2)
            }
        }
        .frame(minHeight: subline == nil ? QuietAtlasTokens.Space.row : QuietAtlasTokens.Space.rowTwoLine)
        .contentShape(Rectangle())
    }
}
