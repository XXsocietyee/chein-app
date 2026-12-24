#include <metal_stdlib>
using namespace metal;

// 竹简的四种材料：逐句照原型 proto/kinds/choice/kind.js 的 COM 和 FS_ 翻，数值一个不改。
// 坐标和原型一样是两倍的点。u 的每一格是什么，见 ChoiceBambooPaint.swift；t 是 QZChoiceBambooArt 拼的那一张灰图。
// 只用 Metal 和 GLSL 都有的写法：CheinUI/Checks/questions/node/ChoiceBamboo/shader.mjs 会把它换成 GLSL，和原型逐像素比。

#define QZ_U device const float *u,
#define QZ_P u,
#define QZ_TEX(t, v) float((t).sample(qzbLinear, v).r)
constexpr sampler qzbLinear(filter::linear, address::clamp_to_edge);

struct QZB {
    float2 S; float4 R; float2 J; float T, I, lt, sz, W, K, A; float3 P;
    float2 atlas; float inkY, glowY; float2 glow;
    // 这一点落在哪一层：在哪、压扁坏了站住亮多少、第几层、层里从上到下几成、离缝多远、错开多少、拉伸几倍、废层的第几片
    float4 SL, ST; float ID, V, ed, SX, rr, lay; float2 q;
    // 多选：这一层往右抽出来多远，抽出来几成。单选都是 0
    float PL, PU;
};

static float qzbS(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
static float qzbH(float n) { return fract(sin(n * 12.98) * 4375.5); }
static float4 qzbOver(float4 a, float4 b) { return b + a * (1.0 - b.a); }
static float qzbBox(float2 q, float4 r) { float2 a = q - r.xy, b = r.xy + r.zw - q; return min(min(a.x, a.y), min(b.x, b.y)); }
static float qzbSum(float2 v) { return v.x + v.y; }

static QZB qzbLoad(QZ_U float2 o) {
    QZB g;
    g.S = float2(u[0], u[1]); g.R = float4(u[2], u[3], u[4], u[5]); g.J = float2(u[6], u[7]);
    g.T = u[8]; g.I = u[9]; g.lt = u[10]; g.sz = u[11]; g.W = u[12]; g.K = u[13]; g.A = u[14]; g.P = float3(u[15], u[16], u[17]);
    g.atlas = float2(u[18], u[19]); g.inkY = u[20]; g.glowY = u[21]; g.glow = float2(u[22], u[23]);
    g.SL = float4(0.0, 0.0, 0.0, 0.0); g.ST = float4(0.0, 0.0, 0.0, 0.0);
    g.ID = -1.0; g.V = 0.0; g.ed = 0.0; g.SX = 0.0; g.rr = 1.0; g.lay = 0.0; g.q = o; g.PL = 0.0; g.PU = 0.0;
    for (int i = 0; i < 8; i++) {
        int a = 24 + i * 4, b = 56 + i * 4;
        if (o.y >= u[a] && o.y < u[a + 1]) {
            g.SL = float4(u[a], u[a + 1], u[a + 2], u[a + 3]); g.ST = float4(u[b], u[b + 1], u[b + 2], u[b + 3]); g.ID = float(i);
        }
    }
    if (g.ID < 0.0) { return g; }
    float h = max(1.0, g.SL.y - g.SL.x);
    g.V = (o.y - g.SL.x) / h; g.ed = min(o.y - g.SL.x, g.SL.y - o.y);
    if (g.ST.x > 1.5) { g.V *= 2.0; g.lay = floor(g.V); g.V = fract(g.V); g.ed = min(g.V, 1.0 - g.V) * h * 0.5; }
    g.rr = g.SL.w / h;
    g.SX = (qzbH(g.ID * 3.7 + g.lay * 5.0 + 1.0) - 0.5) * 14.0 * min(1.0, g.ST.x);
    g.q = float2(o.x - g.SX, g.SL.z + (o.y - g.SL.x) / h * g.SL.w);
    if (g.ST.z > 0.0) {
        float k = min(1.0, g.ST.z * 4.0), e = mix(h / g.SL.w, g.P.x, k);
        g.q = float2(g.P.y + (o.x - g.P.y) / mix(1.0, g.P.x, k), g.SL.z + g.SL.w * 0.5 + (o.y - (g.SL.x + g.SL.y) * 0.5) / e);
        g.rr = 1.0 / e;
    }
    return g;
}

// 多选的那几格和相纸的水纹是同一处，所以只有纸和灯箱读（小程序 q-choice/engine/shaders.js 的 pl、PL、PU）
static QZB qzbPull(QZ_U QZB g) {
    if (g.ID < 0.0) { return g; }
    g.PL = u[88 + int(g.ID)]; g.PU = clamp(g.PL / 60.0, 0.0, 1.0); g.q.x -= g.PL;
    return g;
}

// 图里：左上是连着的噪点，右边是一粒一粒的，下面是字，再下面是字的两圈晕。
static float qzbF(texture2d<half> t, QZB g, float2 q) { return QZ_TEX(t, (fract(q / 512.0) * 512.0 + 1.0) / g.atlas); }
static float qzbW(texture2d<half> t, QZB g, float2 q) { return QZ_TEX(t, (floor(fract(floor(q) / 512.0) * 512.0 + 0.25) + 0.5 + float2(515.0, 1.0)) / g.atlas); }
// 字按屏幕的倍数画，别的按两倍的点算：k 是差几倍
static float qzbInk(texture2d<half> t, QZB g, float2 o) {
    float k = (g.glowY - g.inkY - 1.0) / g.S.y;
    return QZ_TEX(t, (clamp(o * k, float2(0.5, 0.5), g.S * k - 0.5) + float2(0.0, g.inkY)) / g.atlas);
}
static float qzbTx(texture2d<half> t, QZB g, float2 o) {
    if (g.ST.x > 1.5 || g.ID < 0.0) { return 0.0; }
    if (g.rr < 1.35) { return qzbInk(t, g, o); }
    float a = 0.0;
    for (int i = 0; i < 5; i++) { a += qzbInk(t, g, o + float2(0.0, (float(i) - 2.0) * g.rr * 0.24)); }
    return a * 0.2;
}
static float2 qzbBl(texture2d<half> t, QZB g, float2 o) {
    if (g.ST.x > 1.5 || g.ID < 0.0) { return float2(0.0, 0.0); }
    float2 v = clamp(o / g.S * g.glow, float2(0.5, 0.5), g.glow - 0.5) + float2(0.0, g.glowY);
    return float2(QZ_TEX(t, v / g.atlas), QZ_TEX(t, (v + float2(g.glow.x, 0.0)) / g.atlas));
}
static float qzbBad(QZB g, float2 o) { return min(min(o.x - g.R.x - 22.0, g.R.x + g.R.z - 22.0 - o.x), min(o.y - g.SL.z - 5.0, g.SL.z + g.SL.w - 5.0 - o.y)); }
// 上下两道缝到这里的距离；站住的时候从中间往两头走
static float qzbJaw(QZB g, float2 o) { return min(abs(o.y - g.J.x), abs(o.y - g.J.y)); }
static float qzbMid(QZB g, float2 o) { return abs(o.x - g.S.x * 0.5) / (g.S.x * 0.5); }

// ---- 纸：折起来的一叠，站住吃足墨，坏了化开
static float4 qzbPaper(QZ_U float2 o, texture2d<half> t, float3 cb, float3 ck, float3 ca, float3 cp, float3 cz) {
    QZB g = qzbPull(QZ_P qzbLoad(QZ_P o)); float2 q = g.q; float W = g.W, T = g.T;
    float c1 = min(1.0, g.ST.x), n = qzbF(t, g, q * 0.9), n2 = qzbF(t, g, float2(o.x * 3.7, mix(q.y, o.y, c1) * 3.7));
    float fr = (qzbF(t, g, float2(o.x * 0.9, o.y * 0.9)) - 0.5) * 18.0 * (1.0 - 0.55 * c1) + (n2 - 0.5) * 7.0;
    float s = min(min(o.x - g.R.x - g.SX - g.PL, g.R.x + g.R.z + g.SX + g.PL - o.x), min(o.y - g.R.y, g.R.y + g.R.w - o.y)) + fr;
    float sh = qzbBox(o - float2(0.0, 9.0), g.R) + (qzbF(t, g, o * 0.9) - 0.5) * 18.0;
    float4 bk = float4(0.0, 0.0, 0.0, qzbS(-24.0, 14.0, sh) * 0.3);
    float3 hi = mix(cp, float3(1.0, 1.0, 1.0), g.lt > 0.5 ? 0.8 : 0.2);
    float3 c = cp * (1.0 + (qzbF(t, g, q * 0.5) - 0.5) * 0.08 + (qzbF(t, g, float2(q.x * 0.35, o.y * 1.9)) - 0.5) * 0.05);
    c = mix(c, hi, (1.0 - qzbS(0.0, 10.0, s)) * 0.85);
    // 折起来的层：上沿亮、下沿暗，压得越扁越明显
    float he = qzbS(qzbMid(g, o) - 0.1, qzbMid(g, o) + 0.1, W * 1.3 - 0.1);
    c *= 1.0 - c1 * (0.06 + 0.26 * g.V * g.V + 0.10 * qzbH(g.ID + g.lay * 3.0));
    c = mix(c, hi, c1 * (1.0 - qzbS(0.0, 0.3, g.V)) * 0.7);
    c = mix(c, ck, c1 * qzbS(0.80, 1.0, g.V) * 0.42);
    float open = 1.0 - c1;
    c = mix(c, ck, open * (1.0 - qzbS(0.0, 1.6, o.y - g.SL.x)) * 0.16 * step(g.R.y + 30.0, o.y));
    // 抽出来的那根：上沿亮起来，下沿和两道边压暗
    c = mix(c, hi, g.PU * (1.0 - qzbS(0.0, 7.0, o.y - g.SL.x)) * 0.9);
    c = mix(c, ck, g.PU * ((1.0 - qzbS(0.0, 11.0, g.SL.y - o.y)) * 0.34 + (1.0 - qzbS(0.0, 2.0, o.y - g.SL.x)) * 0.3));
    float pr = exp(-qzbJaw(g, o) / 20.0) * open * g.K;
    c *= 1.0 - 0.20 * pr * (1.0 - he);
    // 字：平时欠一点墨，站住以后吃足；坏了化开往下流
    float F = g.ST.y;
    float2 fq = q - float2((qzbF(t, g, q * 0.55 + 9.0) - 0.5) * 44.0 * F, F * F * 58.0 * qzbF(t, g, float2(q.x * 0.9, 3.0))) * open;
    float x = qzbTx(t, g, fq);
    float2 b = qzbBl(t, g, fq);
    float k = qzbS(0.3, 0.7, x + (n2 - 0.5) * 0.3 * g.sz * open);
    k = mix(k, x * 1.5, c1 * 0.6);
    float zz = g.ST.z * (1.0 - qzbS(W * 170.0 - 10.0, W * 170.0 + 10.0, qzbJaw(g, o) + (n - 0.5) * 26.0));
    float ink = k * mix(mix(0.94, 0.72, g.sz), 1.08, max(max(zz, g.PU), g.ST.w * 0.35)) * (0.88 + 0.2 * qzbF(t, g, q * 1.7));
    ink = mix(ink, b.x * (0.62 - 0.62 * qzbS(0.45, 1.0, F)), qzbS(0.0, 0.75, F * 1.5 - n * 0.7));
    ink *= 1.0 - qzbS(0.75, 1.0, F);
    ink *= 1.0 - 0.35 * c1;
    if (F > 0.0) {
        float br = qzbBad(g, q) + (n - 0.5) * 30.0 + (n2 - 0.5) * 6.0, m = qzbS(-1.5, 2.5, br), fa = qzbS(0.1, 0.6, F);
        c = mix(c, ck, m * fa * (0.055 + 0.05 * qzbF(t, g, q * 0.8 + 40.0) * (1.0 - F)));
        c = mix(c, ck, fa * m * exp(-max(br, 0.0) / 3.2) * 0.38 * open);
        c = mix(c, ck, fa * m * qzbS(0.55, 0.7, qzbF(t, g, q * 0.45 + 77.0)) * 0.05);
    }
    // 压垮的一下，墨从缝里挤出来
    float sq = g.P.z * (1.0 - qzbS(8.0, 60.0, abs(o.y - (g.J.x + g.J.y) * 0.5) + (qzbF(t, g, o * 0.8 + 30.0) - 0.5) * 70.0));
    c = mix(c, ck, sq * (0.55 + 0.4 * qzbF(t, g, o * 1.1)));
    ink = max(ink, zz * (1.0 - qzbS(0.75, 1.0, W)) * b.x * 0.42 * qzbF(t, g, q * 1.9));
    // 水从两道缝渗进来
    float dj = qzbJaw(g, o) + (n - 0.5) * 26.0 + (n2 - 0.5) * 8.0, wf = W * 150.0;
    float wet = step(0.001, W) * (1.0 - qzbS(wf - 3.0, wf + 3.0, dj)) * (open + 0.6 * c1) * (1.0 - qzbS(0.72, 1.0, W) * 0.8);
    c *= 1.0 - 0.10 * wet;
    c = mix(c, ck, step(0.001, W) * exp(-abs(dj - wf) / 3.0) * 0.16 * open * (1.0 - qzbS(0.7, 1.0, W)));
    c += wet * 0.06 * qzbS(0.60, 0.78, qzbF(t, g, q * 0.6 + float2(T * 7.0, T * 2.0)));
    c = mix(c, ck, clamp(ink, 0.0, 1.0) * 0.95);
    float al = qzbS(0.0, 1.6, s);
    return qzbOver(bk, float4(c, 1.0) * al) * min(1.0, g.I * 2.0);
}

// ---- 石：一格一格塌，坏了碎成块，站住灌金
static float4 qzbStone(QZ_U float2 o, texture2d<half> t, float3 cb, float3 ck, float3 ca, float3 cp, float3 cz) {
    QZB g = qzbLoad(QZ_P o); float2 q = g.q; float W = g.W, T = g.T;
    float c1 = min(1.0, g.ST.x), open = 1.0 - c1;
    float nb = qzbF(t, g, float2(0.8 * o.x - 0.6 * o.y, 0.6 * o.x + 0.8 * o.y) * 9.3 + qzbF(t, g, o * 0.37) * 160.0) * 0.55
        + qzbF(t, g, float2(0.6 * o.x + 0.8 * o.y, -0.8 * o.x + 0.6 * o.y) * 5.7 + 90.0) * 0.27 + qzbF(t, g, o * 0.33 + float2(200.0, 0.0)) * 0.18;
    float n = qzbF(t, g, o * 0.8);
    float s = min(min(o.x - g.R.x - g.SX, g.R.x + g.R.z + g.SX - o.x), min(o.y - g.R.y, g.R.y + g.R.w - o.y)) + (qzbF(t, g, o * 0.5) - 0.5) * 22.0 + (qzbF(t, g, o * 4.0) - 0.5) * 14.0;
    float F = g.ST.y, gone = 0.0, crk = 0.0;
    float2 v = q;
    if (F > 0.0 && g.ID >= 0.0) {
        float2 g0 = q / 46.0 + float2(qzbF(t, g, q * 0.7) - 0.5, qzbF(t, g, q * 0.7 + 50.0) - 0.5) * 0.5, ig = floor(g0), fg = fract(g0), cc = float2(0.0, 0.0);
        float d1 = 9.0, d2 = 9.0;
        for (int j = -1; j < 2; j++) {
            for (int i = -1; i < 2; i++) {
                float2 e = float2(float(i), float(j)), c = ig + e, h = float2(qzbH(c.x + c.y * 57.0), qzbH(c.x * 31.0 + c.y * 17.0 + 5.0));
                float d = length(e + h - fg);
                if (d < d1) { d2 = d1; d1 = d; cc = c; } else if (d < d2) { d2 = d; }
            }
        }
        float m = qzbS(-4.0, 4.0, qzbBad(g, q) + (qzbF(t, g, q * 1.3) - 0.5) * 18.0), r = qzbH(cc.x * 7.0 + cc.y * 13.0 + 2.0), tt = clamp((F - 0.28 - r * 0.42) / 0.26, 0.0, 1.0);
        crk = m * (1.0 - qzbS(0.02, 0.075, d2 - d1)) * qzbS(0.0, 0.2, F);
        gone = m * qzbS(0.55, 1.0, tt);
        v.y -= m * tt * tt * 46.0 * open;
        v.x -= m * tt * (r - 0.5) * 12.0;
    }
    float x = qzbTx(t, g, v), h = 1.0 - qzbS(0.36, 0.64, x + (nb - 0.5) * 0.42 * g.sz * open);
    h = mix(h, 1.0 - x * 0.7, c1 * 0.7);
    float e = clamp((qzbTx(t, g, v + float2(1.0, 1.6)) - qzbTx(t, g, v - float2(1.0, 1.6))) * 0.6, -0.5, 0.5) * open;
    float pt = qzbS(0.66, 0.80, nb) * (1.0 - qzbS(0.0, 0.12, qzbBl(t, g, v).y));
    h *= 1.0 - pt * 0.45;
    // 层与层之间一道凹缝，边上崩着口
    float jt = g.ed + (qzbF(t, g, o * float2(1.2, 2.0)) - 0.5) * 5.0;
    h *= qzbS(0.6, 2.4 + 1.4 * open, jt);
    float gw = g.ST.z * (1.0 - qzbS(W * 1.6 - 0.25, W * 1.6, qzbMid(g, o) + (qzbF(t, g, o * 1.5) - 0.5) * 0.3));
    float c = h * (0.80 + n * 0.2) * (qzbW(t, g, o) > 0.1 ? 1.0 : 0.5) * qzbS(-6.0, 14.0, s);
    c *= 1.0 - gw * (0.74 - 0.25 * qzbF(t, g, o * 0.9)) * open;
    c *= mix(1.0, 0.50 + 0.34 * qzbH(g.ID + g.lay * 3.0 + 2.0), c1);
    c *= 1.0 - gone;
    c *= 1.0 - crk * (1.0 - gone);
    c += gone * (0.045 * qzbS(0.62, 0.8, qzbF(t, g, o * 1.3)) + 0.10 * step(0.986, qzbW(t, g, o + 31.0)));
    float pr = exp(-qzbJaw(g, o) / 16.0) * open * g.K;
    c *= 1.0 - pr * 0.55 * qzbS(0.35, 0.6, qzbF(t, g, o * 2.2));
    // 掉灰：贴着缝往下落
    float du = g.A * step(0.965, qzbW(t, g, float2(o.x, o.y - T * 160.0))) * (1.0 - qzbS(0.0, 90.0, abs(o.y - g.J.x)) + 1.0 - qzbS(0.0, 70.0, abs(o.y - g.J.y)));
    float gr = (qzbF(t, g, o * 1.6) * 0.35 + qzbF(t, g, o * 5.3) * 0.4 + qzbW(t, g, o) * 0.25) * 0.62, a = max(c * qzbS(gr, gr + 0.5, g.I * 1.7), du * 0.8);
    float ae = (e < 0.0 ? -e * (g.lt > 0.5 ? 0.34 : 0.75) : e * (g.lt > 0.5 ? 0.6 : 0.2)) * (1.0 - a) * qzbS(0.0, 20.0, s) * (1.0 - gone);
    float4 r = float4(ck * a + (e < 0.0 ? 0.0 : 1.0) * ae, a + ae);
    float un = qzbS(4.0, 14.0, s) * (1.0 - gone) * 0.80 * g.I;
    r = qzbOver(float4(mix(cb, float3(0.0, 0.0, 0.0), g.lt > 0.5 ? 0.0 : 0.35) * un, un), r);
    // 金子从中间灌满两道缝，再往字的边上爬
    float gx = qzbS(qzbMid(g, o) - 0.02, qzbMid(g, o) + 0.02, W * 1.5 - 0.05 + (qzbF(t, g, o * 1.5) - 0.5) * 0.12);
    float gj = (1.0 - qzbS(3.4, 6.2, qzbJaw(g, o) + (qzbF(t, g, o * 2.3) - 0.5) * 6.0)) * step(0.0, s + 4.0), gt = qzbS(0.42, 0.6, x) * gw;
    float br = 1.0 - qzbS(0.0, 1.2, abs(qzbF(t, g, float2(o.x * 0.55, o.y * 0.55) + 11.0) - 0.5) * 42.0);
    gj = max(gj, br * (1.0 - qzbS(8.0, 46.0, qzbJaw(g, o))) * open * qzbS(0.5, 0.9, W));
    float3 gc = ca * (0.80 + 0.42 * qzbF(t, g, o * 2.0)) + 0.4 * qzbS(0.62, 0.74, qzbF(t, g, o * 0.8 + float2(T * 40.0, 0.0))) * step(W, 0.98) + 0.22 * clamp(e * 2.0, -0.5, 1.0);
    return mix(r, float4(gc, 1.0), max(gj * gx * step(0.001, W), gt));
}

// ---- 灯箱：压掉一条，剩下的更亮；站住通电，坏了灭
static float4 qzbNeon(QZ_U float2 o, texture2d<half> t, float3 cb, float3 ck, float3 ca, float3 cp, float3 cz) {
    QZB g = qzbPull(QZ_P qzbLoad(QZ_P o)); float2 q = g.q; float W = g.W, T = g.T, K = g.K;
    float c1 = min(1.0, g.ST.x), open = 1.0 - c1;
    float b = min(min(o.x - g.R.x - g.SX * 0.5 - g.PL, g.R.x + g.R.z + g.SX * 0.5 + g.PL - o.x), min(o.y - g.R.y, g.R.y + g.R.w - o.y)), x = qzbTx(t, g, q), F = g.ST.y;
    float2 gl = qzbBl(t, g, q);
    float3 c = cp * (0.86 + 0.3 * qzbF(t, g, float2(o.x * 0.25, o.y * 5.0)));
    c *= 1.0 - c1 * (0.25 + 0.35 * qzbH(g.ID + g.lay * 4.0));
    c += float3(0.5, 0.5, 0.5) * (1.0 - qzbS(0.0, 2.4, abs(b - 1.6))) * 0.20;
    c *= qzbS(0.0, 2.4, g.ed) * 0.7 + 0.3;
    c += float3(0.55, 0.6, 0.7) * (1.0 - qzbS(0.0, 1.6, abs(o.y - g.SL.x - 2.4))) * mix(0.07, 0.22, c1);
    float4 bk = float4(0.0, 0.0, 0.0, qzbS(-34.0, 0.0, qzbBox(o - float2(0.0, 12.0), g.R)) * 0.55);
    // 电就这么多：压掉一条，剩下的更亮
    float fl = F <= 0.0 ? 1.0 : F >= 0.98 ? 0.0 : (sin(F * 150.0) + sin(F * 97.0 + 1.0) > -0.3 + F * 2.4 ? 1.6 - F : 0.04);
    float cut = c1 <= 0.0 ? 1.0 : (c1 > 0.7 ? 0.0 : (sin(c1 * 60.0) > -0.2 ? 0.8 : 0.15));
    float lv = (0.46 + 0.03 * sin(T * 2.0 + g.ID * 1.7) + 0.50 * K * open + 0.50 * g.PU * open + 0.18 * g.ST.z) * fl * cut;
    c += ca * (gl.x * 0.42 + gl.y * 0.50) * lv * open;
    float d = qzbTx(t, g, q - float2(1.6, 1.6)) - qzbTx(t, g, q + float2(1.6, 1.6));
    float3 gs = mix(c * 1.25 + 0.03, float3(0.40, 0.43, 0.48), 0.42 * x) + (max(0.0, -d) * 0.5 - max(0.0, d) * 0.12) * open;
    float so = qzbS(0.62, 0.95, F);
    c *= 1.0 - qzbS(0.1, 0.9, F) * 0.45 * qzbS(-10.0, 40.0, qzbBad(g, q) + (qzbF(t, g, o * 0.7) - 0.5) * 60.0);
    float tb = qzbS(0.12, 0.5, x) * (1.0 - 0.75 * c1) * (1.0 - so);
    c = mix(c, gs, tb);
    float3 hot = mix(ca, float3(1.0, 1.0, 1.0), qzbS(0.45, 1.0, x) * (0.22 + 0.62 * lv));
    c = mix(c, hot, tb * clamp(lv * 1.1, 0.0, 1.0));
    // 两道缝里的灯管
    float jd = qzbJaw(g, o), on = (W <= 0.0 ? 0.0 : 1.0) * (1.0 - qzbS(W * 1.5 - 0.02, W * 1.5, qzbMid(g, o)));
    on *= W > 0.0 && W < 0.5 ? (sin(W * 190.0) > -0.5 ? 1.0 : 0.35) : 1.0;
    float inn = qzbS(0.0, 3.0, min(o.x - g.R.x - 18.0, g.R.x + g.R.z - 18.0 - o.x));
    // K 在等结果时会超过一（原型不会），灯管的盖度封顶
    float tu = (1.0 - qzbS(3.6, 5.2, jd)) * inn * min(1.0, max(K * step(0.98, K), step(0.001, W)));
    float3 tc = mix(float3(0.36, 0.39, 0.45) + 0.3 * (1.0 - qzbS(0.0, 1.4, abs(jd - 2.2))), mix(cz, float3(1.0, 1.0, 1.0), 1.0 - qzbS(0.5, 3.4, jd)), on);
    c = mix(c, tc, tu);
    float gw = (exp(-jd / 9.0) * 0.8 + exp(-jd / 48.0) * 0.42) * on * inn;
    c += cz * gw * (0.30 + 0.9 * c);
    float ob = max(0.0, -b);
    float halo = qzbS(38.0, 0.0, ob) * exp(-ob / 40.0) * exp(-qzbJaw(g, o) / 60.0) * 0.5 * step(0.001, W) * qzbS(0.5, 1.0, W) * (0.5 + 0.5 * qzbF(t, g, o * 1.7));
    bk = float4(bk.rgb + cz * halo, bk.a);
    // 过载的火花
    float sk = step(0.982, qzbW(t, g, float2(o.x * 0.42 + floor(T * 30.0) * 37.0, o.y * 0.42 + floor(T * 30.0) * 11.0)));
    bk = qzbOver(bk, float4(cz * 0.6 + 0.5, 1.0) * sk * g.P.z * (1.0 - qzbS(20.0, 70.0, jd)));
    c += (cz * 0.5 + 0.7) * g.P.z * (sk * (1.0 - qzbS(8.0, 60.0, jd)) + exp(-jd / 7.0) * step(0.35, qzbF(t, g, float2(o.x * 1.3, T * 300.0))));
    return qzbOver(bk, float4(c, 1.0) * qzbS(-1.0, 1.0, b)) * min(1.0, g.I * 2.0);
}

// ---- 相纸：没站住之前没显清，坏了反相、曝光过头
static float2 qzbRip(QZ_U float T, float2 v0) {
    float2 o = float2(0.0, 0.0);
    for (int i = 0; i < 8; i++) {
        int k = 88 + i * 4;
        float a = T - u[k + 2];
        if (u[k + 3] <= 0.0 || a < 0.0 || a > 3.0) { continue; }
        float2 v = v0 - float2(u[k], u[k + 1]);
        float r = length(v) + 0.01, x = r - a * 330.0;
        o += v / r * cos(x * 0.075) * exp(-x * x / 5200.0) * exp(-a * 1.7) * u[k + 3];
    }
    return o;
}
static float4 qzbPhoto(QZ_U float2 p, texture2d<half> t, float3 cb, float3 ck, float3 ca, float3 cp, float3 cz) {
    float2 rp = qzbRip(QZ_P u[8], p), o = p + rp * 8.0;
    QZB g = qzbLoad(QZ_P o); float2 q = g.q; float W = g.W, T = g.T;
    float c1 = min(1.0, g.ST.x), open = 1.0 - c1;
    float s = min(min(o.x - g.R.x - g.SX, g.R.x + g.R.z + g.SX - o.x), min(o.y - g.R.y, g.R.y + g.R.w - o.y));
    float4 sh = float4(0.0, 0.0, 0.0, qzbS(-24.0, 10.0, qzbBox(o - float2(0.0, 10.0), g.R)) * 0.5);
    float F = g.ST.y;
    float4 fr = float4(g.R.x + 18.0, g.SL.z + 3.0, g.R.z - 36.0, g.SL.w - 6.0);
    float inn = g.ST.x > 1.5 ? qzbS(1.0, 3.0, g.ed) * step(g.R.x + 18.0, o.x) * step(o.x, g.R.x + g.R.z - 18.0)
        : qzbS(-1.0, 1.0, min(min(o.x - g.SX - fr.x, fr.x + fr.z + g.SX - o.x), g.ed - mix(3.0, 1.6, c1)));
    float2 cc = fr.xy + fr.zw * 0.5;
    float to = qzbH(g.ID + 3.0), im = 0.07 + 0.07 * to + 0.09 * qzbF(t, g, q * 0.2 + g.ID * 70.0) + 0.05 * qzbF(t, g, q * 2.3);
    for (int i = 0; i < 5; i++) {
        float j = float(i) + g.ID * 5.0, r = 14.0 + 34.0 * qzbH(j * 2.3);
        float2 c = fr.xy + fr.zw * float2(qzbH(j + 1.0), qzbH(j * 1.7 + 2.0));
        float near = qzbBl(t, g, c).y + qzbBl(t, g, c + float2(r, 0.0)).y + qzbBl(t, g, c - float2(r, 0.0)).y + qzbBl(t, g, c + float2(0.0, r)).y + qzbBl(t, g, c - float2(0.0, r)).y;
        float kl = 1.0 - qzbS(0.0, 0.05, near);
        im += (1.0 - qzbS(r - 5.0, r + 3.0, distance(q, c))) * (0.05 + 0.13 * qzbH(j * 3.1)) * (1.0 + g.ST.z * 3.2) * mix(1.0, kl, g.ST.z);
    }
    im *= 1.0 - 0.45 * qzbS(0.30, 0.75, length((q - cc) / max(fr.zw, float2(1.0, 1.0))));
    float x = qzbS(0.32, 0.66, qzbTx(t, g, q));
    float2 b = qzbBl(t, g, q);
    im += (b.x * (0.10 + 0.34 * max(g.ST.z, g.ST.w * 0.3)) + b.y * 0.16 * g.ST.z) * open;
    im *= 1.0 - 0.45 * c1;
    float im2 = mix(im, mix(0.84, 1.0, g.ST.z) * mix(1.0, 0.5, c1), x);
    float d = clamp(g.I * 1.5 - qzbH(g.ID + 8.0) * 0.35 - qzbF(t, g, q * 0.6) * 0.2, 0.0, 1.0);
    float zz = g.ST.z * qzbS(qzbMid(g, o) - 0.3, qzbMid(g, o) + 0.3, W * 1.7 - 0.3);
    d *= mix(mix(0.68, 0.84, g.ST.w), 1.10, zz);
    d = clamp(d + (qzbF(t, g, q * 1.1) - 0.5) * 0.5 * d * (1.0 - d) * 2.0, 0.0, 1.0);
    float sn = 1.0 - (1.0 - im2) * qzbS(im2 * 0.55, im2 * 0.55 + 0.45, d * 1.06), hz = (1.0 - zz) * (1.0 - 0.45 * g.ST.w) * open;
    sn = mix(sn, mix(0.17, 0.86, sn), hz);
    if (F > 0.0) {
        float fg = clamp(F * 1.9 - 0.25 - qzbMid(g, o) * 0.5 * (1.0 - F) + (qzbF(t, g, q * 0.45) - 0.5) * 0.6 * (1.0 - F), 0.0, 1.0);
        sn = mix(sn, 1.0 - sn * 0.8, qzbS(0.0, 0.45, fg) * (1.0 - qzbS(0.45, 0.8, fg)));
        sn = mix(sn, 0.90 + 0.05 * qzbF(t, g, q * 0.5), qzbS(0.42, 1.0, fg));
    }
    sn += g.P.z * exp(-abs(o.y - (g.J.x + g.J.y) * 0.5) / 40.0) * 1.1;
    sn += (qzbW(t, g, o) - 0.5) * 0.10 * (1.0 - sn);
    float3 c = mix(cp * 0.035, cp, clamp(mix(mix(1.0, 0.62 + 0.3 * qzbH(g.ID + g.lay * 2.0), c1), sn, inn), 0.0, 1.2));
    c *= 1.0 - c1 * 0.30 * qzbS(0.75, 1.0, g.V);
    c *= 0.97 + 0.05 * qzbF(t, g, o * 0.35 + float2(T * 3.0, T * 2.0));
    float sq = qzbSum(rp * float2(-0.55, -0.83));
    c += max(0.0, sq) * max(0.0, sq) * 0.5 - max(0.0, -sq) * 0.10;
    return qzbOver(sh, float4(c, 1.0) * qzbS(-1.0, 1.0, s)) * min(1.0, g.I * 2.0);
}

// ---- 入口：给 colorEffect 用。at 是这一块自己的坐标（点）；color 是底下那块白，透明的地方不画 ----
#define QZ_ENTRY(name, brush) [[ stitchable ]] half4 name(float2 at, half4 color, device const float *u, int count, texture2d<half> t, half4 cb, half4 ck, half4 ca, half4 cp, half4 cz) { \
    if (count < 120) { return half4(0.0h); } \
    return half4(brush(QZ_P at * 2.0, t, float3(cb.rgb), float3(ck.rgb), float3(ca.rgb), float3(cp.rgb), float3(cz.rgb))); }
QZ_ENTRY(qz_choice_bamboo_paper, qzbPaper)
QZ_ENTRY(qz_choice_bamboo_survival, qzbStone)
QZ_ENTRY(qz_choice_bamboo_cyber, qzbNeon)
QZ_ENTRY(qz_choice_bamboo_stardust, qzbPhoto)
