// V5 Phase 2 · GlassLab 实验着色器 —— 实验代码，禁止生产引用。
//
// 本文件是本仓库第一个 .metal 文件，实现两个 SwiftUI Shader API
// （layerEffect）函数，供 Experiments/V5GlassLab 实验页验证光学原理：
//
// 1. v5GlassRefract —— 边缘折射 + RGB 色彩分离（L-A / L-B）
//    移植自参考项目 sudarshanmg/liquid-glass 的 quickshell/components/refract.frag
//    （GLSL → Metal 的原理移植，未复制其运行时/桌面代码）：
//    - 圆角矩形 SDF（sdRound）+ 有限差分求法线；
//    - rim 带内 t = clamp(1 + d/rim)，bend = t³ 衰减；
//    - 采样点 = 中心轻微放大（1 − 0.05·strength）+ 沿法线外推 bend·rim·1.4·strength；
//    - 色散 = 沿法线 ±ca 分别采 R/B 通道，ca = n·bend·3·strength·dispersion。
//    与参考实现的差异（有意为之，见 V5-GLASSLAB-NOTES.md）：
//    - 参考的 rimOnly 模式（采样恒在形状外、中心留给磨砂）是为「实时截屏含
//      自身上一帧」设计的；本实验采样源是静态纹理缓存（不存在自采样），
//      故采用参考的 full 模式折射，中心磨砂另以 5-tap 盒式平均近似，
//      以 frost 参数控制、随 (1 − bend) 向中心增强。
//    - 采样坐标被 clamp 到舞台纹理范围内，避免舞台边缘出现透明黑边。
//
// 2. v5GlassDropletLight —— 水滴边缘光（L-C）
//    移植自同项目 quickshell/dock/droplet.frag：
//    - 单一光源角 angle（0 = 正上方、顺时针）同时照亮入射/出射两侧；
//    - 入射侧：rim 内侧薄高光环，按深度 1.4/1.8/2.2 分 R/G/B 三环（棱镜分离）；
//    - 出射侧：对侧内缘焦散——暖色芯 ring 3.2 + 蓝色 fringe ring 5.6；
//    - 透镜效应：向边缘轻微压暗 exp(−depth/14)；
//    - 角度用尺寸归一化 atan2(v.x/h.x, −v.y/h.y)，与 chromeedge.frag 的
//      边缘高光模型同口径，保证高光落在光源所指的边角上。
//    本函数不采样层内容（layer 参数仅为签名所需），只按几何生成光色，
//    以预乘 alpha 输出（rgb 已乘 a），由 SwiftUI 标准 source-over 合成到
//    下层材质胶囊之上——与参考的预乘输出约定一致。
//
// 采样策略声明（硬约束）：两个函数都只采样「所在层」的纹理。折射层的层内容
// 是 ImageRenderer 渲染的静态背景纹理（见 V5GlassLabBackdrop.swift），
// 不是全屏实时截图采样；背景内容变化时才重渲染。生产环境的背景采样方案
// 不在本实验下结论，留待 Phase 2 出口评审。
//
// 按需渲染声明：本文件无时间参数、无动画循环；仅当 SwiftUI 因状态变化
// （参数滑杆/手势/开关）重绘该层时执行，静止时零 GPU 工作。

#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

/// 圆角矩形有向距离场：返回值 < 0 在形状内，0 在边缘上。
static float v5GlassSdRoundBox(float2 p, float2 halfSize, float r) {
    float2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

/// 角度差（弧度，归一到 [0, π]）；用 floor 实现恒正取模（GLSL mod 语义），
/// 避免 Metal fmod 对负数返回负值。
static float v5GlassWrapDelta(float a, float b) {
    float m = a - b + M_PI_F;
    m = m - 2.0 * M_PI_F * floor(m / (2.0 * M_PI_F));
    return abs(m - M_PI_F);
}

/// 高斯瓣：角度与 centre 的环形距离衰减。
static float v5GlassLobe(float a, float centre, float width) {
    float w = v5GlassWrapDelta(a, centre) / width;
    return exp(-w * w);
}

/// 高斯环：深度与 at 的距离衰减。
static float v5GlassRing(float depth, float at, float width) {
    float w = (depth - at) / width;
    return exp(-w * w);
}

/// L-A / L-B：边缘折射 + 色散。
/// - position / cardRect / stageSize 单位均为层内逻辑点（pt）。
/// - cardRect = (x, y, width, height)：玻璃卡在舞台坐标中的矩形。
/// - rim：折射带深度（pt）；strength：0..1 总强度；
/// - dispersion：0..1 色散量（0 = 只折射不分离，L-B 对比开关）；
/// - frost：0..1 中心磨砂量。
[[ stitchable ]]
half4 v5GlassRefract(float2 position, SwiftUI::Layer layer,
                     float4 cardRect, float2 stageSize,
                     float radius, float rim, float strength,
                     float dispersion, float frost) {
    float2 center = cardRect.xy + cardRect.zw * 0.5;
    float2 halfSize = cardRect.zw * 0.5;
    float2 p = position - center;
    float r = min(radius, min(halfSize.x, halfSize.y));
    float d = v5GlassSdRoundBox(p, halfSize, r);
    if (d > 0.5) {
        // 卡外：原样返回背景纹理（本层即整幅舞台图，卡外不应有任何改变）。
        return layer.sample(position);
    }

    // SDF 有限差分求法线（与参考 refract.frag 同法，采样步长 1pt）。
    float e = 1.0;
    float2 grad = float2(
        v5GlassSdRoundBox(p + float2(e, 0.0), halfSize, r) - v5GlassSdRoundBox(p - float2(e, 0.0), halfSize, r),
        v5GlassSdRoundBox(p + float2(0.0, e), halfSize, r) - v5GlassSdRoundBox(p - float2(0.0, e), halfSize, r));
    float2 n = normalize(grad + float2(1e-6, 0.0));

    float t = clamp(1.0 + d / max(rim, 1.0), 0.0, 1.0);   // 边缘 1、深入 rim 后 0
    float bend = t * t * t;

    // 采样点：中心轻微放大 + 沿法线外推（参考 full 模式公式）。
    float2 at = center + p * (1.0 - 0.05 * strength) + n * bend * rim * 1.4 * strength;
    // 色散偏移：沿法线 ±ca 分别采 R/B。
    float2 ca = n * bend * 3.0 * strength * dispersion;

    float2 lo = float2(1.0);
    float2 hi = stageSize - 1.0;
    half4 col;
    col.r = layer.sample(clamp(at + ca, lo, hi)).r;
    col.g = layer.sample(clamp(at, lo, hi)).g;
    col.b = layer.sample(clamp(at - ca, lo, hi)).b;
    col.a = half(1.0);

    // 中心磨砂：5-tap 盒式平均（单 pass 近似），权重随 (1 − bend) 向中心增强；
    // 轻微提亮模拟磨砂散射。强度由 frost 控制，可完全关闭。
    float frostMix = clamp(frost, 0.0, 1.0) * (1.0 - bend) * 0.85;
    if (frostMix > 0.001) {
        float2 o = float2(2.5, 2.5);
        half4 avg = layer.sample(clamp(position, lo, hi)) * 0.36;
        avg += layer.sample(clamp(position + float2(o.x, 0.0), lo, hi)) * 0.16;
        avg += layer.sample(clamp(position - float2(o.x, 0.0), lo, hi)) * 0.16;
        avg += layer.sample(clamp(position + float2(0.0, o.y), lo, hi)) * 0.16;
        avg += layer.sample(clamp(position - float2(0.0, o.y), lo, hi)) * 0.16;
        avg.rgb = mix(avg.rgb, half3(1.0), half(0.06));
        col = mix(col, avg, half(frostMix));
    }

    // 边缘亮线：|d|≈0 处叠加一条细白线，读出玻璃边缘厚度（非参考公式，
    // 为实验页肉眼辨识卡界而加，量级 0.16 可随 strength 关闭——strength=0 时
    // 采样已退化为原图，此线仍在，属有意保留的边界指示）。
    float edge = (1.0 - smoothstep(0.0, 1.6, abs(d))) * 0.16;
    col.rgb += half3(edge);
    return col;
}

/// L-C：水滴边缘光。rect = (x, y, width, height) 为水滴胶囊在层内矩形；
/// angle 为光源方向（弧度，0 = 正上方、顺时针，与参考 droplet.frag 同约定）；
/// strength 为总强度（参考中随 hover 提升，本实验由滑杆/固定值给出）。
[[ stitchable ]]
half4 v5GlassDropletLight(float2 position, SwiftUI::Layer layer,
                          float4 rect, float radius,
                          float angle, float strength) {
    // layer 不采样：光色只由几何与光源角决定（见文件头声明）。
    float2 halfSize = rect.zw * 0.5;
    float2 v = position - (rect.xy + halfSize);
    float r = min(radius, min(halfSize.x, halfSize.y));
    float d = v5GlassSdRoundBox(v, halfSize, r);
    if (d > 0.5) {
        return half4(0.0);
    }
    float inside = 1.0 - smoothstep(-0.5, 0.5, d);
    float depth = -d;
    // 与参考同式：薄胶囊时光环深度按高度缩放（本实验胶囊高 118pt，scale = 1）。
    float scale = min(halfSize.y, 24.0) / 24.0;

    // 尺寸归一化角度：保证高光落在光源所指的边角，与 chrome 边缘同口径。
    float ang = atan2(v.x / halfSize.x, -v.y / halfSize.y);
    float nearLobe = v5GlassLobe(ang, angle, 0.55);
    float farLobe = v5GlassLobe(ang, angle + M_PI_F, 0.7);

    // 入射高光：rim 内侧薄环，按深度 1.4/1.8/2.2 分 RGB 三环（棱镜分离）。
    half3 entry = half3(v5GlassRing(depth, 1.4 * scale, 0.8 * scale),
                        v5GlassRing(depth, 1.8 * scale, 0.8 * scale),
                        v5GlassRing(depth, 2.2 * scale, 0.8 * scale))
                * half(nearLobe * 0.5);

    // 出射焦散：对侧内缘，暖色芯（ring 3.2）+ 蓝色 fringe（ring 5.6）。
    half3 exitLight = half3(1.0, 0.82, 0.58) * half(v5GlassRing(depth, 3.2 * scale, 1.5 * scale) * 0.32)
                    + half3(0.5, 0.66, 1.0) * half(v5GlassRing(depth, 5.6 * scale, 1.6 * scale) * 0.18);
    exitLight *= half(farLobe);

    half3 light = entry + exitLight;
    float la = clamp(max(float(light.r), max(float(light.g), float(light.b))), 0.0, 1.0);

    // 透镜效应：向边缘轻微压暗（被光照亮处不压暗）。
    float dark = 0.12 * exp(-depth / (14.0 * scale)) * (1.0 - la);

    // 预乘输出：rgb = light × a（光部分），a 含压暗分量（rgb=0、a=dark 时
    // source-over 自然把下层压暗 (1 − dark) 倍，与参考的双分量和等价近似）。
    float a = clamp(la + dark, 0.0, 1.0) * strength * inside;
    return half4(light * half(a), half(a));
}
