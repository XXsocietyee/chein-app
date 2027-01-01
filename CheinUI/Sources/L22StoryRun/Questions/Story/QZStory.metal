#include <metal_stdlib>
using namespace metal;

// 剧情选择的四种材料：逐段照原型 proto/kinds/story/kind.js 的 SH 翻，数值一个不改。坐标是点，原点是画面左上角。
// u 的每一格是什么，见 StoryChoicePlate.swift 的 uniforms；t 是 QZStoryMap 拼的那张灰图（噪点、晕、印刷体、手写体）；
// d 是每一帧的「写到哪、停多久、多久以前、退掉多少」，排法见 StoryChoiceField.swift。
// 中间一段只用 Metal 和 GLSL 都有的写法：CheinUI/Checks/questions/node/Story/shader.mjs 会把它换成 GLSL，和原型逐像素比。

#define QZ_IN device const float *u, int count, device const void *raw, int bytes, texture2d<half> t
#define QZ_A device const float *u, device const uchar *d, texture2d<half> t,
#define QZ_G u, d, t,
#define QZ_TEX(v) float(t.sample(qzStoryLinear, v).r)
#define QZ_B(i) float(d[i])
constexpr sampler qzStoryLinear(filter::linear, address::clamp_to_edge);

struct QZSt {
    float2 size, atlas, C, hy, gp;
    float top, printK, printY, handK, handY, bloomY, T, S, Y, G, lt, split;
    int cols, rows, lines;
};

static QZSt qzStLoad(QZ_A float zero) {
    QZSt k;
    k.size = float2(u[0], u[1]); k.atlas = float2(u[2], u[3]); k.top = u[4]; k.split = u[5];
    k.printK = u[6]; k.printY = u[7]; k.handK = u[8]; k.handY = u[9]; k.bloomY = u[10];
    k.cols = int(u[11]); k.rows = int(u[12]); k.lines = int(u[13]);
    k.T = u[14] + zero; k.S = u[15]; k.Y = u[16]; k.G = u[17]; k.lt = u[18];
    k.C = float2(u[20], u[21]); k.hy = float2(u[22], u[23]); k.gp = float2(u[24], u[25]);
    return k;
}
static float qzStMod(float x, float y) { return x - y * floor(x / y); }
static float qzStHash(float x) { return fract(sin(x * 12.9898) * 43758.5453); }
// 图里：左上是连着的噪点，右边是一粒一粒的，四边各多一圈，头尾接得上
static float qzStF(QZ_A QZSt k, float2 q) { return QZ_TEX((fract(q / 512.0) * 512.0 + 1.0) / k.atlas); }
static float qzStW(QZ_A QZSt k, float2 q) { return QZ_TEX((floor(fract(floor(q * 2.0) / 512.0) * 512.0 + 0.25) + 0.5 + float2(515.0, 1.0)) / k.atlas); }
static float qzStPlane(QZ_A QZSt k, float2 v, float scale, float2 from) {
    return QZ_TEX((from + clamp(v * scale, float2(0.5, 0.5), k.size * scale - 0.5)) / k.atlas);
}
// 底图：x 故事的字，y 没写的选项，z 手写的字
static float3 qzStT(QZ_A QZSt k, float2 q) {
    float2 v = q - float2(0.0, k.top);
    if (v.x < 0.0 || v.y < 0.0 || v.x > k.size.x || v.y > k.size.y) { return float3(0.0, 0.0, 0.0); }
    float a = qzStPlane(QZ_G k, v, k.printK, float2(0.0, k.printY));
    return float3(q.y < k.split ? a : 0.0, q.y < k.split ? 0.0 : a, qzStPlane(QZ_G k, v, k.handK, float2(0.0, k.handY)));
}
// 晕：x 手写的字近处，y 手写的字远处，z 没写的选项
static float3 qzStB(QZ_A QZSt k, float2 q) {
    float2 v = q - float2(0.0, k.top);
    if (v.y < 0.0 || v.y > k.size.y) { return float3(0.0, 0.0, 0.0); }
    float w = float(k.cols) + 2.0;
    return float3(qzStPlane(QZ_G k, v, 0.5, float2(0.0, k.bloomY)), qzStPlane(QZ_G k, v, 0.5, float2(w, k.bloomY)), qzStPlane(QZ_G k, v, 0.5, float2(w * 2.0, k.bloomY)));
}
// 一格 2 点：写到没有、停了多久、还有多湿、退掉多少
static float4 qzStCell(QZ_A QZSt k, int x, int y) {
    if (y < 0 || y >= k.rows) { return float4(0.0, 0.0, 0.0, 0.0); }
    int cx = clamp(x, 0, k.cols - 1);
    for (int s = 0; s < 2; s++) {
        int a = y * 6 + s * 3, n = int(QZ_B(a) + 0.5);
        if (n == 0) { break; }
        int l = k.rows * 6 + (n - 1) * 4;
        if (float(cx) < QZ_B(l) || float(cx) >= QZ_B(l + 1)) { continue; }
        int c = k.rows * 6 + k.lines * 4 + ((n - 1) * k.cols + cx) * 3;
        float dwell = QZ_B(l + 2) > 0.5 ? 10.0 + QZ_B(c + 1) * QZ_B(a + 2) / 255.0 : 0.0;
        return float4(QZ_B(c) * QZ_B(a + 1) / 255.0, dwell, QZ_B(c + 2), QZ_B(l + 3)) / 255.0;
    }
    return float4(0.0, 0.0, 0.0, 0.0);
}
static float4 qzStField(QZ_A QZSt k, float2 q) {
    float2 a = (q - float2(0.0, k.top)) / 2.0 - 0.5, b = floor(a), f = a - b;
    int x = int(b.x), y = int(b.y);
    return mix(mix(qzStCell(QZ_G k, x, y), qzStCell(QZ_G k, x + 1, y), f.x), mix(qzStCell(QZ_G k, x, y + 1), qzStCell(QZ_G k, x + 1, y + 1), f.x), f.y);
}
static float4 qzStOver(float4 a, float3 c, float k) { float v = clamp(k, 0.0, 1.0); return float4(c * v, v) + a * (1.0 - v); }
static float3 qzStInk(QZSt k, float2 q, float3 ci, float3 ch) { return q.y > k.hy.x && q.y < k.hy.y ? ch : ci; }

// ---- 纸：墨先落下，再慢慢洇，边上积一圈 ----
static float4 qzStPaper(QZ_A float2 p, float3 cb, float3 ci, float3 ck, float3 ch) {
    QZSt k = qzStLoad(QZ_G 0.0);
    float2 q = p + float2(0.0, k.S), g = p + float2(0.0, k.Y);
    float n = qzStF(QZ_G k, g * 1.1), n2 = qzStF(QZ_G k, g * 3.3 + 40.0), fi = qzStF(QZ_G k, float2(g.x * 2.2, g.y * 8.0));
    float4 fd = qzStField(QZ_G k, q + float2((n - 0.5) * 9.0 + (n2 - 0.5) * 5.0, (n2 - 0.5) * 4.0));
    float w = smoothstep(0.3, 0.7, fd.r), dw = fd.g, wet = fd.b * w, go = fd.a;
    float2 qs = q + float2((n2 - 0.5) * 7.0, -3.0 * go + (n - 0.5) * 8.0) * go * go;
    float3 T0 = qzStT(QZ_G k, qs), B0 = qzStB(QZ_G k, q);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    float dp = smoothstep(0.02, 0.34, B0.g + (n - 0.5) * 0.12) * wet * (1.0 - go);
    o = qzStOver(o, k.lt > 0.5 ? cb * 0.70 : float3(0.0, 0.0, 0.0), dp * (k.lt > 0.5 ? 0.30 : 0.42));
    float ha = smoothstep(0.10, 0.42, B0.g * (0.45 + 1.5 * dw) - 0.16 + (n - 0.5) * 0.22) * smoothstep(0.12, 0.6, dw) * (1.0 - go);
    float rim = smoothstep(0.0, 0.5, ha) * (1.0 - smoothstep(0.5, 1.0, ha));
    o = qzStOver(o, ck, (ha * 0.15 + rim * 0.12) * mix(0.45, 1.0, w));
    float la = T0.g * (1.0 - w) * (0.50 + 0.22 * fi + 0.1 * n2) * (1.0 - go * 0.84);
    o = qzStOver(o, ci, la);
    o = qzStOver(o, ci, smoothstep(0.05, 0.6, B0.b + (n - 0.5) * 0.3) * go * (1.0 - w) * 0.045);
    float gr = 0.34 * smoothstep(0.10, 0.9, dw) + 0.08 * (1.0 - wet), th = 0.86 - gr + (n2 - 0.5) * 0.22;
    float e = max(T0.b * (1.0 - 0.55 * smoothstep(0.60, 0.80, qzStF(QZ_G k, g * float2(3.0, 9.0))) * (1.0 - smoothstep(0.03, 0.14, dw))), smoothstep(th, th + 0.14, B0.r) * 0.20);
    e *= w;
    float ed = smoothstep(0.25, 0.6, e) * (1.0 - smoothstep(0.6, 1.0, B0.r * 1.25));
    o = qzStOver(o, ck, e * (0.84 + 0.16 * qzStF(QZ_G k, g * 1.9) + 0.1 * ed) * (1.0 - go * 0.90));
    return qzStOver(o, qzStInk(k, q, ci, ch), T0.r * w * 0.92);
}

// ---- 石：手过之处立刻沾上一条干墨，字是刻进去的；写完金线填进裂缝 ----
static float4 qzStStone(QZ_A float2 p, float3 ci, float3 ck, float3 ca, float3 ch) {
    QZSt k = qzStLoad(QZ_G 0.0);
    float2 q = p + float2(0.0, k.S), g = p + float2(0.0, k.Y);
    float n = qzStF(QZ_G k, g * 1.4), n2 = qzStF(QZ_G k, g * 5.7), wh = qzStW(QZ_G k, g);
    float4 fd = qzStField(QZ_G k, q + float2((n2 - 0.5) * 9.0, (n - 0.5) * 7.0 + (n2 - 0.5) * 5.0));
    float w = smoothstep(0.42, 0.58, fd.r), dw = fd.g, go = fd.a;
    float3 T0 = qzStT(QZ_G k, q), light = k.lt > 0.5 ? float3(1.0, 1.0, 1.0) : float3(0.0, 0.0, 0.0);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    float wr = smoothstep(go * 1.25 - 0.3, go * 1.25, qzStF(QZ_G k, g * 2.7 + 90.0) * 0.8 + wh * 0.2);
    float eb = qzStT(QZ_G k, q - 0.6).g - qzStT(QZ_G k, q + 0.6).g;
    float la = T0.g * (1.0 - w) * (wh > 0.16 ? 1.0 : 0.55) * (0.56 + 0.2 * n2) * mix(1.0, 0.10 + 0.5 * wr * (1.0 - go), go);
    o = qzStOver(o, light, max(0.0, -eb) * (1.0 - w) * 0.5 * (1.0 - go));
    o = qzStOver(o, ci, la);
    float gn = n2 * 0.38 + qzStF(QZ_G k, g * 0.7 + 20.0) * 0.20 + wh * 0.36, hd = smoothstep(0.012, 0.03, dw);
    dw = max(0.0, dw - 0.04);
    float de = 0.76 + 0.5 * dw, a = hd * smoothstep(gn * 0.86, gn * 0.86 + 0.26, de * w) * (wh > 0.07 ? 1.0 : 0.35);
    float kn = smoothstep(0.30, 0.62, T0.b + (n2 - 0.5) * 0.22);
    float e2 = qzStT(QZ_G k, q - float2(0.8, 1.0)).b - qzStT(QZ_G k, q + float2(0.8, 1.0)).b;
    float cr = abs(qzStF(QZ_G k, g * float2(0.42, 0.62) + float2(160.0, 10.0)) - 0.5), vein = 1.0 - smoothstep(0.008, 0.021, cr);
    a *= 1.0 - vein * 0.92; a *= 1.0 - kn; a *= mix(1.0, 0.06 + 0.3 * wr * (1.0 - go), go);
    a = max(a, hd * (1.0 - w) * dw * smoothstep(0.62, 0.9, gn + 0.12) * 0.5 * (1.0 - go));
    o = qzStOver(o, ck, a * 0.97);
    o = qzStOver(o, light, kn * w * max(0.0, e2) * 0.7 * (1.0 - go));
    float gd = max(clamp(k.G * 1.5 - distance(q, k.C) / 430.0, 0.0, 1.0), step(k.gp.x, q.y) * step(q.y, k.gp.y));
    o = qzStOver(o, ca * (0.82 + 0.4 * n2), vein * (1.0 - kn) * w * smoothstep(0.0, 0.12, gd) * (1.0 - go) * smoothstep(0.3, 0.5, fd.r) * hd);
    return qzStOver(o, qzStInk(k, q, ci, ch), T0.r * w * (wh > 0.05 ? 0.94 : 0.6));
}

// ---- 灯管：电跟着手跑，照亮后面的墙；停久了烧白；被放弃的闪几下灭掉 ----
static float4 qzStNeon(QZ_A float2 p, float3 ci, float3 cn, float3 ch) {
    QZSt k = qzStLoad(QZ_G 0.0);
    float2 q = p + float2(0.0, k.S), g = p + float2(0.0, k.Y);
    float4 fd = qzStField(QZ_G k, q);
    float w = smoothstep(0.4, 0.6, fd.r), dw = fd.g, go = fd.a;
    float3 T0 = qzStT(QZ_G k, q), B0 = qzStB(QZ_G k, q);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    float tk = floor(k.T * 26.0), fr = smoothstep(0.1, 0.45, fd.r) * (1.0 - smoothstep(0.55, 0.98, fd.r));
    float fk = mix(1.0, 0.25 + 0.75 * step(0.42, qzStHash(tk + floor(q.x / 9.0))), fr);
    fk *= mix(1.0, 0.55 + 0.45 * step(0.3, qzStHash(tk * 1.7)), fd.b * 0.7);
    float df = 1.0 - go, li = w * fk * df, gw = (B0.g * 1.25 + B0.r * 0.35) * (1.0 + 0.5 * dw);
    float3 hc = mix(cn, float3(1.0, 0.93, 0.86), smoothstep(0.45, 1.0, dw) * 0.42);
    // 只有字的晕里才去看左右亮了没有：这一段最贵
    if (gw > 0.0) {
        float2 b = float2(g.x + qzStMod(floor(g.y / 13.0), 2.0) * 17.0, g.y), m = float2(qzStMod(b.x, 34.0), qzStMod(b.y, 13.0));
        float mo = smoothstep(0.0, 1.3, min(min(m.x, 34.0 - m.x), min(m.y, 13.0 - m.y)));
        float br = (0.42 + 0.58 * mo) * (0.62 + 0.55 * qzStF(QZ_G k, g * 2.6)) * (0.75 + 0.5 * qzStHash(floor(b.x / 34.0) + floor(b.y / 13.0) * 7.0));
        float lw = 0.0, ax = q.x / 2.0 - 0.5, fx = fract(ax);
        int cx = int(floor(ax)), cy = int(floor((q.y - k.top) / 2.0));
        for (int i = -3; i < 4; i++) {
            float4 e = mix(qzStCell(QZ_G k, cx + i * 3, cy), qzStCell(QZ_G k, cx + i * 3 + 1, cy), fx);
            lw += smoothstep(0.4, 0.6, e.r) * step(0.02, e.g) * (1.0 - e.a);
        }
        lw /= 7.0;
        float gf = lw * mix(fk, 1.0, 0.4);
        o = float4(hc * gw * gf * br * 0.95, clamp(gw * gf * 0.30, 0.0, 0.6));
    }
    o = qzStOver(o, float3(0.01, 0.01, 0.01), smoothstep(0.25, 0.9, dw) * (1.0 - w) * B0.b * 0.55 * (1.0 - go));
    o = qzStOver(o, ci, T0.g * (1.0 - w) * 0.60 * mix(0.20, 1.0, df));
    float tb = smoothstep(0.05, 0.30, T0.b);
    o = qzStOver(o, mix(float3(0.42, 0.44, 0.50), float3(0.2, 0.2, 0.2), go * 0.6), tb * w * (1.0 - li) * mix(0.75, 0.42, go));
    o = qzStOver(o, mix(hc, float3(1.0, 1.0, 1.0), smoothstep(0.30, 0.85, T0.b) * 0.92), tb * li);
    return qzStOver(o, qzStInk(k, q, ci, ch), T0.r * w * 0.94);
}

// ---- 显影：手过以后字才浮出来，水面有波纹；停久了过曝；被放弃的起雾 ----
static float2 qzStRipple(QZ_A QZSt k, float2 q) {
    float2 o = float2(0.0, 0.0);
    for (int i = 0; i < 6; i++) {
        float4 r = float4(u[26 + i * 4], u[27 + i * 4], u[28 + i * 4], u[29 + i * 4]);
        float a = k.T - r.z;
        if (r.w <= 0.0 || a < 0.0 || a > 2.6) { continue; }
        float2 v = q - r.xy;
        float l = length(v) + 0.01, x = l - a * 150.0;
        o += v / l * cos(x * 0.17) * exp(-x * x / 760.0) * exp(-a * 1.8) * r.w;
    }
    return o;
}
static float4 qzStPhoto(QZ_A float2 p, float3 ci, float3 ck, float3 ch) {
    QZSt k = qzStLoad(QZ_G 0.0);
    float2 g0 = p + float2(0.0, k.Y), o1 = qzStRipple(QZ_G k, p);
    float bd = qzStField(QZ_G k, p + float2(0.0, k.S)).r;
    float2 sw = float2(sin(g0.y * 0.06 + k.T * 1.1) + sin(g0.y * 0.021 - k.T * 0.7), cos(g0.x * 0.05 + k.T * 0.9)) * 0.55 * smoothstep(0.1, 0.6, bd);
    float2 q = p + float2(0.0, k.S) + o1 * 3.6 + sw, g = q - float2(0.0, k.S) + float2(0.0, k.Y);
    float n = qzStF(QZ_G k, g * 0.9), n2 = qzStF(QZ_G k, g * 3.1), wh = qzStW(QZ_G k, g);
    float4 fd = qzStField(QZ_G k, q + float2((n - 0.5) * 12.0, (n2 - 0.5) * 5.0));
    float w = smoothstep(0.2, 0.8, fd.r), dw = fd.g, go = fd.a, dev = w * (1.0 - fd.b * 0.96);
    float3 T0 = qzStT(QZ_G k, q), B0 = qzStB(QZ_G k, q), white = float3(1.0, 1.0, 1.0);
    float4 o = float4(0.0, 0.0, 0.0, 0.0);
    float hd = step(0.02, fd.g), wt = fd.b * w * (1.0 - go) * hd;
    float lv = B0.g * smoothstep(0.12, 0.55, fd.r) * (0.45 + 1.1 * qzStF(QZ_G k, g * 2.1 + 130.0)) + (n - 0.5) * 0.03 + (o1.x + o1.y) * 0.5 * 0.08;
    float pool = smoothstep(0.05, 0.11, lv), me = smoothstep(0.035, 0.065, lv) * (1.0 - smoothstep(0.08, 0.15, lv));
    float sl = qzStB(QZ_G k, q + float2(2.0, 3.0)).g - qzStB(QZ_G k, q - float2(2.0, 3.0)).g;
    o = qzStOver(o, ck, pool * wt * (0.10 + 0.10 * n) * (1.0 - 0.5 * k.lt) + pool * (1.0 - fd.b) * w * hd * (1.0 - go) * 0.035);
    o = qzStOver(o, mix(ck, white, 0.6), me * smoothstep(0.05, 0.5, wt) * smoothstep(0.15, 0.5, fd.r) * clamp(0.34 + sl * 3.2, 0.06, 0.95) * (k.lt > 0.5 ? 0.55 : 0.9));
    float gr = n2 * 0.5 + wh * 0.5, ha = (B0.g * 1.15 * smoothstep(0.10, 0.9, dw) + B0.r * 0.16) * dev * (1.0 - go);
    o = qzStOver(o, ck, ha * (0.62 + 0.3 * wh) * 0.62);
    float la = T0.g * (0.46 + 0.26 * gr) * (1.0 - smoothstep(0.0, 0.55, dev));
    o = qzStOver(o, ck, smoothstep(0.12, 0.7, dw) * (1.0 - w) * B0.b * 0.34 * (1.0 - go) * (0.5 + gr));
    float fo = smoothstep(0.0, 0.5, go) * (1.0 - smoothstep(0.5, 1.0, go)) * smoothstep(0.03, 0.3, B0.b) * 0.09;
    la *= 1.0 - go * 0.86;
    o = qzStOver(o, ci, la + fo * gr * (1.0 - w));
    float v = T0.b * smoothstep(gr * 0.72, gr * 0.72 + 0.34, dev * 1.12) * (1.0 - 0.10 * wh);
    o = qzStOver(o, ck, v * (1.0 - go * 0.92));
    float sp = max(0.0, dot(o1, float2(-0.6, -0.8)));
    o = qzStOver(o, ck, sp * sp * 0.5 * smoothstep(6.0, 26.0, length(p - float2(u[26], u[27])) + 20.0 * step(u[29], 0.0)));
    return qzStOver(o, qzStInk(k, q, ci, ch), T0.r * smoothstep(gr * 0.7, gr * 0.7 + 0.4, w * (1.0 - fd.b * 0.8) * 1.15) * 0.95);
}

// ---- 入口：给 colorEffect 用。at 是这一块自己的坐标（点），u[19] 是它离画面顶上多远 ----
[[ stitchable ]] half4 qz_story_paper(float2 at, half4 color, QZ_IN, half4 cb, half4 ci, half4 ck, half4 ca, half4 cn, half4 ch) {
    return half4(qzStPaper(u, (device const uchar *)raw, t, at + float2(0.0, u[19]), float3(cb.rgb), float3(ci.rgb), float3(ck.rgb), float3(ch.rgb)));
}
[[ stitchable ]] half4 qz_story_survival(float2 at, half4 color, QZ_IN, half4 cb, half4 ci, half4 ck, half4 ca, half4 cn, half4 ch) {
    return half4(qzStStone(u, (device const uchar *)raw, t, at + float2(0.0, u[19]), float3(ci.rgb), float3(ck.rgb), float3(ca.rgb), float3(ch.rgb)));
}
[[ stitchable ]] half4 qz_story_cyber(float2 at, half4 color, QZ_IN, half4 cb, half4 ci, half4 ck, half4 ca, half4 cn, half4 ch) {
    return half4(qzStNeon(u, (device const uchar *)raw, t, at + float2(0.0, u[19]), float3(ci.rgb), float3(cn.rgb), float3(ch.rgb)));
}
[[ stitchable ]] half4 qz_story_stardust(float2 at, half4 color, QZ_IN, half4 cb, half4 ci, half4 ck, half4 ca, half4 cn, half4 ch) {
    return half4(qzStPhoto(u, (device const uchar *)raw, t, at + float2(0.0, u[19]), float3(ci.rgb), float3(ck.rgb), float3(ch.rgb)));
}
