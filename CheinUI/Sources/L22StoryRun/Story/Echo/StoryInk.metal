#include <metal_stdlib>
using namespace metal;

// 玩家写过的话，四种材料。照网页 kinds/story 的 SH 翻，常数一个不改；网页重写这一句时「退掉」「金线」「水纹」都是 0，那几项不写。
// 坐标是网页那一页上的点：字从 (28, 282) 起，所以同一句的纹路和网页落在同一处。
// u：0 几列 1 几行（一格 2 点）· 2 图多大 · 4 手写体、5 印刷体从图的第几行起（没有是 0）· 6 图从页面哪里起 · 7 这一块的左上角在页面哪里 · 9 写了几秒 · 10 浅底 · 11 字一点几个像素
// raw 是 StoryInkField，t 是 StoryInkPlate 拼的灰图。写好的样子另有一份 Swift（StoryInkPress），改这里要一起改；
// 中间一段只用 Metal 和 GLSL 都有的写法，好拿到网页里逐像素比。

#define INK_IN device const float *u, int count, device const void *raw, int bytes, texture2d<half> t
#define INK_A device const float *u, device const uchar *d, texture2d<half> t,
#define INK_G u, d, t,
#define INK_TEX(v) float(t.sample(storyInkLinear, v).r)
#define INK_B(i) float(d[i])
constexpr sampler storyInkLinear(filter::linear, address::clamp_to_edge);

// ==== 算式 ====
static float inkMod(float x, float y) { return x - y * floor(x / y); }
static float inkHash(float x) { return fract(sin(x * 12.9898) * 43758.5453); }
// 图的左上是连着的噪点，右边是一粒一粒的，四边各多一圈，头尾接得上
static float inkF(INK_A float2 q) { return INK_TEX((fract(q / 512.0) * 512.0 + 1.0) / float2(u[2], u[3])); }
static float inkW(INK_A float2 q) { return INK_TEX((floor(fract(floor(q * 2.0) / 512.0) * 512.0 + 0.25) + 0.5 + float2(515.0, 1.0)) / float2(u[2], u[3])); }
static float inkPlane(INK_A float2 q, float scale, float2 from) {
    float2 size = float2(u[0], u[1]) * 2.0, v = q - float2(0.0, u[6]);
    if (v.x < 0.0 || v.y < 0.0 || v.x > size.x || v.y > size.y) { return 0.0; }
    return INK_TEX((from + clamp(v * scale, float2(0.5, 0.5), size * scale - 0.5)) / float2(u[2], u[3]));
}
static float inkHand(INK_A float2 q) { return inkPlane(INK_G q, u[11], float2(0.0, u[4])); }
static float inkPrint(INK_A float2 q) { return u[5] > 0.5 ? inkPlane(INK_G q, u[11], float2(0.0, u[5])) : 0.0; }
static float inkNear(INK_A float2 q) { return inkPlane(INK_G q, 0.5, float2(0.0, 516.0)); }
static float inkFar(INK_A float2 q) { return inkPlane(INK_G q, 0.5, float2(u[0] + 2.0, 516.0)); }
static float inkPrintGlow(INK_A float2 q) { return inkPlane(INK_G q, 0.5, float2(u[0] * 2.0 + 4.0, 516.0)); }
// 一格 2 点：写到没有、停了多久、还有多湿
static float3 inkCell(INK_A int x, int y) {
    int C = int(u[0]), R = int(u[1]);
    if (y < 0 || y >= R) { return float3(0.0, 0.0, 0.0); }
    int n = int(INK_B(y * 3) + 0.5);
    if (n == 0) { return float3(0.0, 0.0, 0.0); }
    int c = R * 3 + ((n - 1) * C + clamp(x, 0, C - 1)) * 4;
    if (INK_B(c + 3) < 0.5) { return float3(0.0, 0.0, 0.0); }
    return float3(INK_B(c) * INK_B(y * 3 + 1) / 255.0, 10.0 + INK_B(c + 1) * INK_B(y * 3 + 2) / 255.0, INK_B(c + 2)) / 255.0;
}
static float3 inkField(INK_A float2 q) {
    float2 a = (q - float2(0.0, u[6])) / 2.0 - 0.5, b = floor(a), f = a - b;
    int x = int(b.x), y = int(b.y);
    return mix(mix(inkCell(INK_G x, y), inkCell(INK_G x + 1, y), f.x), mix(inkCell(INK_G x, y + 1), inkCell(INK_G x + 1, y + 1), f.x), f.y);
}
static float4 inkOver(float4 a, float3 c, float k) { float v = clamp(k, 0.0, 1.0); return float4(c * v, v) + a * (1.0 - v); }

// 纸：墨先落下，再慢慢洇，边上积一圈
static float4 inkPaper(INK_A float2 q, float3 cb, float3 ci, float3 ck) {
    float n = inkF(INK_G q * 1.1), n2 = inkF(INK_G q * 3.3 + 40.0), fi = inkF(INK_G float2(q.x * 2.2, q.y * 8.0));
    float3 fd = inkField(INK_G q + float2((n - 0.5) * 9.0 + (n2 - 0.5) * 5.0, (n2 - 0.5) * 4.0));
    float w = smoothstep(0.3, 0.7, fd.x), dw = fd.y, wet = fd.z * w, hand = inkHand(INK_G q), near = inkNear(INK_G q), far = inkFar(INK_G q);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    float dp = smoothstep(0.02, 0.34, far + (n - 0.5) * 0.12) * wet;
    o = inkOver(o, u[10] > 0.5 ? cb * 0.70 : float3(0.0, 0.0, 0.0), dp * (u[10] > 0.5 ? 0.30 : 0.42));
    float ha = smoothstep(0.10, 0.42, far * (0.45 + 1.5 * dw) - 0.16 + (n - 0.5) * 0.22) * smoothstep(0.12, 0.6, dw);
    float rim = smoothstep(0.0, 0.5, ha) * (1.0 - smoothstep(0.5, 1.0, ha));
    o = inkOver(o, ck, (ha * 0.15 + rim * 0.12) * mix(0.45, 1.0, w));
    o = inkOver(o, ci, inkPrint(INK_G q) * (1.0 - w) * (0.50 + 0.22 * fi + 0.1 * n2));
    float gr = 0.34 * smoothstep(0.10, 0.9, dw) + 0.08 * (1.0 - wet), th = 0.86 - gr + (n2 - 0.5) * 0.22;
    float dry = 1.0 - 0.55 * smoothstep(0.60, 0.80, inkF(INK_G q * float2(3.0, 9.0))) * (1.0 - smoothstep(0.03, 0.14, dw)); // 飞白
    float k = max(hand * dry, smoothstep(th, th + 0.14, near) * 0.20) * w;
    float ed = smoothstep(0.25, 0.6, k) * (1.0 - smoothstep(0.6, 1.0, near * 1.25));
    return inkOver(o, ck, k * (0.84 + 0.16 * inkF(INK_G q * 1.9) + 0.1 * ed));
}

// 石：手过之处沾上一整片干墨，字是刻进去的；几行共用一片底，边沿着噪点撕开
static float4 inkStone(INK_A float2 q, float3 ci, float3 ck) {
    float n = inkF(INK_G q * 1.4), n2 = inkF(INK_G q * 5.7), wh = inkW(INK_G q);
    float3 fd = inkField(INK_G q + float2((n2 - 0.5) * 9.0, (n - 0.5) * 7.0 + (n2 - 0.5) * 5.0));
    float w = smoothstep(0.42, 0.58, fd.x), hd = smoothstep(0.012, 0.03, fd.y), dw = max(0.0, fd.y - 0.04);
    float3 light = u[10] > 0.5 ? float3(1.0, 1.0, 1.0) : float3(0.0, 0.0, 0.0);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    float eb = inkPrint(INK_G q - 0.6) - inkPrint(INK_G q + 0.6);
    o = inkOver(o, light, max(0.0, -eb) * (1.0 - w) * 0.5);
    o = inkOver(o, ci, inkPrint(INK_G q) * (1.0 - w) * (wh > 0.16 ? 1.0 : 0.55) * (0.56 + 0.2 * n2));
    float gn = n2 * 0.38 + inkF(INK_G q * 0.7 + 20.0) * 0.20 + wh * 0.36, de = 0.76 + 0.5 * dw;
    float a = hd * smoothstep(gn * 0.86, gn * 0.86 + 0.26, de * w) * (wh > 0.07 ? 1.0 : 0.35);
    float kn = smoothstep(0.30, 0.62, inkHand(INK_G q) + (n2 - 0.5) * 0.22);
    float e2 = inkHand(INK_G q - float2(0.8, 1.0)) - inkHand(INK_G q + float2(0.8, 1.0));
    float cr = abs(inkF(INK_G q * float2(0.42, 0.62) + float2(160.0, 10.0)) - 0.5), vein = 1.0 - smoothstep(0.008, 0.021, cr);
    a *= (1.0 - vein * 0.92) * (1.0 - kn);
    a = max(a, hd * (1.0 - w) * dw * smoothstep(0.62, 0.9, gn + 0.12) * 0.5);
    o = inkOver(o, ck, a * 0.97);
    return inkOver(o, light, kn * w * max(0.0, e2) * 0.7);
}

// 灯管：电跟着手跑，照亮后面的墙；停久了烧白
static float4 inkNeon(INK_A float2 q, float3 ci, float3 cn) {
    float3 fd = inkField(INK_G q);
    float w = smoothstep(0.4, 0.6, fd.x), dw = fd.y, hand = inkHand(INK_G q), tk = floor(u[9] * 26.0);
    float fr = smoothstep(0.1, 0.45, fd.x) * (1.0 - smoothstep(0.55, 0.98, fd.x));
    float fk = mix(1.0, 0.25 + 0.75 * step(0.42, inkHash(tk + floor(q.x / 9.0))), fr);
    fk *= mix(1.0, 0.55 + 0.45 * step(0.3, inkHash(tk * 1.7)), fd.z * 0.7);
    float li = w * fk, gw = (inkFar(INK_G q) * 1.25 + inkNear(INK_G q) * 0.35) * (1.0 + 0.5 * dw);
    float3 hc = mix(cn, float3(1.0, 0.93, 0.86), smoothstep(0.45, 1.0, dw) * 0.42);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    if (gw > 0.0) { // 砖只在字的晕里看得见
        float2 b = float2(q.x + inkMod(floor(q.y / 13.0), 2.0) * 17.0, q.y), m = float2(inkMod(b.x, 34.0), inkMod(b.y, 13.0));
        float mo = smoothstep(0.0, 1.3, min(min(m.x, 34.0 - m.x), min(m.y, 13.0 - m.y)));
        float br = (0.42 + 0.58 * mo) * (0.62 + 0.55 * inkF(INK_G q * 2.6)) * (0.75 + 0.5 * inkHash(floor(b.x / 34.0) + floor(b.y / 13.0) * 7.0));
        float lw = 0.0;
        for (int i = -3; i < 4; i++) { float3 e = inkField(INK_G q + float2(float(i) * 6.0, 0.0)); lw += smoothstep(0.4, 0.6, e.x) * step(0.02, e.y); }
        float gf = lw / 7.0 * mix(fk, 1.0, 0.4);
        o = float4(hc * gw * gf * br * 0.95, clamp(gw * gf * 0.30, 0.0, 0.6));
    }
    o = inkOver(o, float3(0.01, 0.01, 0.01), smoothstep(0.25, 0.9, dw) * (1.0 - w) * inkPrintGlow(INK_G q) * 0.55);
    o = inkOver(o, ci, inkPrint(INK_G q) * (1.0 - w) * 0.60);
    float tb = smoothstep(0.05, 0.30, hand);
    o = inkOver(o, float3(0.42, 0.44, 0.50), tb * w * (1.0 - li) * 0.75);
    return inkOver(o, mix(hc, float3(1.0, 1.0, 1.0), smoothstep(0.30, 0.85, hand) * 0.92), tb * li);
}

// 显影：手过以后字才浮出来，水面轻轻晃；停久了过曝
static float4 inkPhoto(INK_A float2 p, float3 ci, float3 ck) {
    float T = u[9], bd = inkField(INK_G p).x;
    float2 q = p + float2(sin(p.y * 0.06 + T * 1.1) + sin(p.y * 0.021 - T * 0.7), cos(p.x * 0.05 + T * 0.9)) * 0.55 * smoothstep(0.1, 0.6, bd);
    float n = inkF(INK_G q * 0.9), n2 = inkF(INK_G q * 3.1), wh = inkW(INK_G q);
    float3 fd = inkField(INK_G q + float2((n - 0.5) * 12.0, (n2 - 0.5) * 5.0)), white = float3(1.0, 1.0, 1.0);
    float w = smoothstep(0.2, 0.8, fd.x), dw = fd.y, dev = w * (1.0 - fd.z * 0.96), far = inkFar(INK_G q), glow = inkPrintGlow(INK_G q);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    float hd = step(0.02, fd.y), wt = fd.z * w * hd;
    float lv = far * smoothstep(0.12, 0.55, fd.x) * (0.45 + 1.1 * inkF(INK_G q * 2.1 + 130.0)) + (n - 0.5) * 0.03;
    float pool = smoothstep(0.05, 0.11, lv), me = smoothstep(0.035, 0.065, lv) * (1.0 - smoothstep(0.08, 0.15, lv));
    float sl = inkFar(INK_G q + float2(2.0, 3.0)) - inkFar(INK_G q - float2(2.0, 3.0));
    o = inkOver(o, ck, pool * wt * (0.10 + 0.10 * n) * (1.0 - 0.5 * u[10]) + pool * (1.0 - fd.z) * w * hd * 0.035);
    o = inkOver(o, mix(ck, white, 0.6), me * smoothstep(0.05, 0.5, wt) * smoothstep(0.15, 0.5, fd.x) * clamp(0.34 + sl * 3.2, 0.06, 0.95) * (u[10] > 0.5 ? 0.55 : 0.9));
    float gr = n2 * 0.5 + wh * 0.5, ha = (far * 1.15 * smoothstep(0.10, 0.9, dw) + inkNear(INK_G q) * 0.16) * dev;
    o = inkOver(o, ck, ha * (0.62 + 0.3 * wh) * 0.62);
    o = inkOver(o, ck, smoothstep(0.12, 0.7, dw) * (1.0 - w) * glow * 0.34 * (0.5 + gr));
    o = inkOver(o, ci, inkPrint(INK_G q) * (0.46 + 0.26 * gr) * (1.0 - smoothstep(0.0, 0.55, dev)));
    return inkOver(o, ck, inkHand(INK_G q) * smoothstep(gr * 0.72, gr * 0.72 + 0.34, dev * 1.12) * (1.0 - 0.10 * wh));
}
// ==== 入口：给 colorEffect 用，at 是这一块自己的坐标（点） ====

[[ stitchable ]] half4 story_ink_paper(float2 at, half4 color, INK_IN, half4 cb, half4 ci, half4 ck, half4 cn) {
    return half4(inkPaper(u, (device const uchar *)raw, t, at + float2(u[7], u[8]), float3(cb.rgb), float3(ci.rgb), float3(ck.rgb)));
}
[[ stitchable ]] half4 story_ink_survival(float2 at, half4 color, INK_IN, half4 cb, half4 ci, half4 ck, half4 cn) {
    return half4(inkStone(u, (device const uchar *)raw, t, at + float2(u[7], u[8]), float3(ci.rgb), float3(ck.rgb)));
}
[[ stitchable ]] half4 story_ink_cyber(float2 at, half4 color, INK_IN, half4 cb, half4 ci, half4 ck, half4 cn) {
    return half4(inkNeon(u, (device const uchar *)raw, t, at + float2(u[7], u[8]), float3(ci.rgb), float3(cn.rgb)));
}
[[ stitchable ]] half4 story_ink_stardust(float2 at, half4 color, INK_IN, half4 cb, half4 ci, half4 ck, half4 cn) {
    return half4(inkPhoto(u, (device const uchar *)raw, t, at + float2(u[7], u[8]), float3(ci.rgb), float3(ck.rgb)));
}
