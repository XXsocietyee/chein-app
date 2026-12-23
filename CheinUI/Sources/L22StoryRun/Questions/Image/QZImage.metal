#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// 选图的四种材料：逐段照原型 proto/kinds/image/kind.js 的片元着色器翻，数值不改。
// u 的每一格是什么，见 QZImageScene（ImageScene.swift）；t 是 QZImageAtlas 拼的图（几张照片 ＋ 两块噪点）；
// layer 是这一帧的场：左上是笔迹的距离，右上是走到圈的哪里，左下是这里看过多少，三块都是灰的。
// 只用 Metal 和 GLSL 都有的写法：CheinUI/Checks/questions/node/Image/shader.mjs 会把它换成 GLSL，和原型逐像素比。

#define QZ_IN SwiftUI::Layer layer, texture2d<half> t, device const float *u, QZIInk c,
#define QZ_GO layer, t, u, c,
#define QZ_FIELD(v) float(layer.sample(v).r)
#define QZ_TEX(v) float3(t.sample(qziLinear, v).rgb)
constexpr sampler qziLinear(filter::linear, address::clamp_to_edge);

// ---- 从这里到「入口」两边共用

struct QZIInk { float3 bg, ink, k, acc, gold; };
struct QZIPhoto { float b, id; float2 l, h; float4 v; float3 s; float2 q; };

#define uT u[0]
#define uInkA u[1]
#define uWin u[2]
#define uBad u[3]
#define uOth u[4]
#define uIn u[5]
#define uL float4(u[6], u[7], u[8], u[9])
#define uC float4(u[10], u[11], u[12], u[13])
#define uJ float2(u[14], u[15])
#define uP float3(u[16], u[17], u[18])
#define uPick u[19]
#define uTube u[20]
#define uLt u[21]
#define uFieldAt float2(u[22], u[23])
#define uFieldSize float2(u[24], u[25])
#define uHalf float2(u[26], u[27])
#define uAtlas float2(u[28], u[29])
#define uNoiseY u[30]
#define uPixel u[31]
#define uCount u[32]
#define QZ_FIRST 36
#define QZ_EACH 13
#define TH ((1.0 - 1.0 / u[12]) * 2.3)

static float ss(float a, float b, float x) { float k = clamp((x - a) / (b - a), 0.0, 1.0); return k * k * (3.0 - 2.0 * k); }
static float lum(float3 v) { return dot(v, float3(0.3, 0.59, 0.11)); }
static float4 over(float4 a, float4 b) { return b + a * (1.0 - b.a); }
static float4 pm(float3 v, float a) { a = clamp(a, 0.0, 1.0); return float4(v * a, a); }

static float cloud(QZ_IN float2 v) { return QZ_TEX((fract(v) * 512.0 + 1.0 + float2(0.0, uNoiseY)) / uAtlas).r; }
static float fb(QZ_IN float2 p) { return cloud(QZ_GO p / 512.0); }
static float f2(QZ_IN float2 p) { return cloud(QZ_GO p / 512.0 + 0.37); }
static float wn(QZ_IN float2 p) { return QZ_TEX((floor(fract(floor(p) / 512.0) * 512.0 + 0.25) + 1.5 + float2(514.0, uNoiseY)) / uAtlas).r; }

// x 笔迹的距离，y 走到圈的哪里，z 这里看过多少
static float3 field(QZ_IN float2 q) {
    float2 v = clamp(q - uFieldAt, float2(1.5, 1.5), uFieldSize - 1.5) / uFieldSize * uHalf;
    return float3(QZ_FIELD(v), QZ_FIELD(v + float2(uHalf.x, 0.0)), QZ_FIELD(v + float2(0.0, uHalf.y)));
}
static float SD(QZ_IN float2 q) {
    float2 v = clamp(q - uFieldAt, float2(1.5, 1.5), uFieldSize - 1.5) / uFieldSize * uHalf;
    return (1.0 - QZ_FIELD(v)) * 56.0 - 8.0 + TH;
}
static float lev(float y, QZIPhoto p) { return pow(clamp((y - p.q.x) / (p.q.y - p.q.x), 0.0, 1.0), p.s.z); }

static QZIPhoto near(QZ_IN float2 q) {
    QZIPhoto r;
    r.b = 1e5; r.id = -1.0; r.l = float2(0.0, 0.0); r.h = float2(1.0, 1.0); r.v = float4(0.0, 0.0, 0.0, 0.0); r.s = float3(0.0, 0.0, 1.0); r.q = float2(0.0, 1.0);
    for (int i = 0; i < int(uCount); i++) {
        int k = QZ_FIRST + i * QZ_EACH;
        float2 l = q - float2(u[k], u[k + 1]), h = float2(u[k + 2], u[k + 3]);
        if (h.x < 1.0) { continue; }
        float a = cos(u[k + 8]), b = sin(u[k + 8]);
        l = float2(l.x * a + l.y * b, -l.x * b + l.y * a);
        float2 e = abs(l) - h;
        float m = max(e.x, e.y);
        if (m < r.b) {
            r.b = m; r.id = float(i); r.l = l; r.h = h;
            r.v = float4(u[k + 4], u[k + 5], u[k + 6], u[k + 7]); r.s = float3(u[k + 8], u[k + 9], u[k + 10]); r.q = float2(u[k + 11], u[k + 12]);
        }
    }
    return r;
}
static float3 tap(QZ_IN QZIPhoto p, float2 o) { float2 v = clamp((p.l + o) / p.h * 0.5 + 0.5, float2(0.004, 0.004), float2(0.996, 0.996)); return QZ_TEX(p.v.xy + v * p.v.zw); }
// 原型的图集有多级缩小，这里没有：一个像素里取四下，缩小了也不闪
static float3 pic(QZ_IN QZIPhoto p, float2 o, float L) {
    float d = uPixel / (L > 0.5 ? 2.5 : u[12]);
    float2 a = float2(0.375, 0.125) * d, b = float2(-0.125, 0.375) * d;
    return (tap(QZ_GO p, o + a) + tap(QZ_GO p, o - a) + tap(QZ_GO p, o + b) + tap(QZ_GO p, o - b)) * 0.25;
}

// 每种材料一个 scene：q 是桌面上的点，L 是不是在镜片里

// 星尘：暗房。没看过的是底片；看过的地方先白、再从暗部长出来；镜片是放大机的光圈
static float4 stardustScene(QZ_IN float2 q, float L) {
    float2 dj = q - uJ; float rj = length(dj) + 0.01;
    if (uWin > 0.0) { q += dj / rj * sin(rj * 0.16 - uWin * 13.0) * 2.6 * exp(-pow(abs(rj - uWin * 190.0) / 60.0, 2.0)) * ss(2.4, 0.8, uWin); }
    float2 dp = q - uP.xy; float rp = length(dp) + 0.01;
    if (L < 0.5) { q += dp / rp * sin(rp * 0.34 - uT * 9.0) * uP.z * 1.5 * exp(-rp / 34.0); }
    float3 f = field(QZ_GO q); float sd = (1.0 - f.x) * 56.0 - 8.0 + TH;
    QZIPhoto p = near(QZ_GO q); bool me = abs(p.id - uPick) < 0.5; float o = me ? 1.0 : uOth;
    float4 z = float4(0.0, 0.0, 0.0, 0.0); float g = wn(QZ_GO q * 2.0), n = fb(QZ_GO q * 1.4);
    float edge = ss(0.6, -0.6, p.b - 5.0);
    if (p.b < 6.0) {
        float3 v = pic(QZ_GO p, float2(0.0, 0.0), L); float y = lum(v);
        float bad = max(p.s.y, me ? ss(0.0, 1.1, uBad) : 0.0), r = length(p.l / p.h);
        float w = me ? ss(0.0, 0.5, uWin * 0.95 - (1.0 - min(r, 1.0)) * 0.75 - n * 0.35 + 0.1) : 0.0;
        float s = max(clamp(f.z + (n - 0.5) * 2.4 * f.z * (1.0 - f.z), 0.0, 1.0), w);
        float3 sil = mix(c.ink, float3(0.93, 0.94, 0.93), 0.55);
        if (uLt > 0.5) { sil = float3(0.95, 0.95, 0.93); }
        float ne = pow(1.0 - lev(y, p), 1.3);
        float3 neg = mix(float3(0.035, 0.04, 0.045), sil * 0.70, ne * 0.92 + 0.03);
        float s1 = ss(0.02, 0.3, s), dv = ss(0.16, 1.0, s), show = ss(y * 0.62, y * 0.62 + 0.36, dv), yy = mix(0.9, y, show);
        yy = ss(-0.02, 1.0, yy) * 0.96;
        float3 pos = sil * yy;
        pos = mix(pos, pow(v, float3(0.95, 0.95, 0.95)) * 1.03, me ? ss(1.15, 2.1, uWin - (1.0 - min(r, 1.0)) * 0.35) : 0.0);
        float3 col = mix(neg, pos, s1);
        col += (g - 0.5) * 0.085;
        if (L > 0.5) { col = v; }
        col = mix(col, float3(0.012, 0.013, 0.016) + col * 0.10, ss(0.0, 0.35, bad * 1.5 - y * 0.35 - n * 0.45) * (L > 0.5 ? 0.55 : 1.0));
        float inside = ss(0.5, -0.5, p.b);
        float3 rb = float3(0.02, 0.022, 0.025);
        if (uWin > 0.0 && me) { rb = mix(rb, sil * 0.97, ss(0.9, 1.6, uWin)); }
        z = pm(mix(rb, col, inside), edge) * o;
    }
    float k = ss(0.0, 0.9, uBad), wx = ss(0.28, 0.42, g * 0.55 + n * 0.62 + 0.10 - max(0.0, sd + 1.2) * 0.16);
    float ra = ss(1.1, -0.9, sd - k * 5.0 * n) * wx * uInkA;
    ra *= 1.0 - ss(-0.1, 0.5, k * 1.5 - n);
    z = over(z, pm(float3(0.0, 0.0, 0.0), ss(4.5, -1.0, sd) * 0.42 * uInkA * (1.0 - k) * (L > 0.5 ? 0.5 : 1.0)));
    return over(z, pm(c.acc, ra));
}
static float4 stardustLens(QZ_IN float2 d, float r, float4 v, float4 i) {
    float e = length(d) - r;
    float4 z = over(v * (1.0 - 0.35 * exp(-max(e, 0.0) / 26.0)), i * ss(0.7, -0.7, e));
    z += float4(i.rgb * ss(0.7, -0.7, e) * ss(-15.0, 0.0, e) * 0.28, 0.0);
    z = over(z, pm(float3(0.98, 0.98, 0.98), ss(1.5, 0.5, abs(e))));
    return z + float4(0.9, 0.9, 0.9, 0.9) * exp(-max(e, 0.0) / 11.0) * 0.16 * step(0.0, e);
}

// 纸本：图压在薄纸底下。水到哪里哪里透；镜片是一滴水
static float4 paperScene(QZ_IN float2 q, float L) {
    float3 f = field(QZ_GO q); float n = fb(QZ_GO q * 1.3), n2 = f2(QZ_GO q * 4.2);
    QZIPhoto p = near(QZ_GO q); bool me = abs(p.id - uPick) < 0.5; float o = me ? 1.0 : uOth;
    float k = me || p.id < 0.0 ? ss(0.0, 1.3, uBad) : 0.0, bad = max(p.s.y, k);
    float4 z = float4(0.0, 0.0, 0.0, 0.0);
    float fib = fb(QZ_GO float2(q.x * 0.7 + n * 30.0, q.y * 5.0)) * 0.5 + f2(QZ_GO float2(q.x * 5.0, q.y * 0.8 + n * 30.0)) * 0.5;
    float3 pap = uLt > 0.5 ? mix(c.bg, float3(1.0, 0.995, 0.97), 0.5) : mix(float3(0.94, 0.91, 0.85), c.bg, 0.12);
    float seen = f.z + (n - 0.5) * 0.42, wet = ss(0.22, 0.62, seen), wo = ss(0.2, 0.42, seen) * (1.0 - ss(0.42, 0.75, seen));
    if (L < 0.5) { z = pm(mix(c.ink, c.bg, 0.35), (wet * 0.05 + wo * 0.11) * uOth); }
    float b = p.b + (n - 0.5) * 3.4 + (n2 - 0.5) * 1.6, ed = ss(0.7, -0.7, b);
    if (b < 9.0) {
        float dr = bad * 46.0 * pow(fb(QZ_GO float2(p.l.x * 2.3 + p.id * 70.0, 9.0)), 2.2) * ss(-1.0, 0.4, p.l.y / p.h.y);
        float3 v = pic(QZ_GO p, float2((n2 - 0.5) * bad * 5.0, -dr), L); float y = lum(v), r = length(p.l / p.h);
        float wv = uWin * 0.9 - (1.0 - min(r, 1.0)) * 0.85 - (n - 0.5) * 0.5, w = me ? ss(0.0, 0.22, wv) : 0.0;
        float we = me && uWin > 0.0 ? ss(-0.1, 0.02, wv) * (1.0 - ss(0.02, 0.26, wv)) : 0.0, s = max(wet, w), ly = mix(y, lev(y, p), 0.75);
        float3 dry = mix(pap, (float3(ly, ly, ly) * 0.94 + (v - y) * 0.5) * mix(float3(1.0, 1.0, 1.0), pap, 0.35), 0.66 + (fib - 0.5) * 0.18);
        dry = mix(dry, float3(1.0, 1.0, 1.0), 0.10 * uLt);
        float3 col = mix(dry, mix(v, v * pap, 0.55) * (1.0 + (fib - 0.5) * 0.10), s);
        col *= 1.0 - max(wo, we) * 0.26;
        col = mix(col, mix(pap, col, 0.42), bad * 0.85);
        col *= 1.0 - 0.20 * bad * ss(0.05, 0.0, abs(n * 0.7 + n2 * 0.2 + bad * 0.28 - 0.5));
        if (L > 0.5) { col = mix(v, col, bad * 0.4); }
        z = over(z, pm(mix(c.ink, float3(0.0, 0.0, 0.0), 0.3), 0.20 * ss(5.0, -1.0, b) * (1.0 - ed) * o));
        float rim = ss(-2.4, -0.2, b);
        z = over(z, pm(mix(col, pap * 0.93, rim * 0.5 * (1.0 - s)), ed * o));
    }
    float kk = uBad > 0.0 ? uBad : 0.0, sd = (1.0 - f.x) * 56.0 - 8.0 + TH;
    float a = ss(1.1, -0.9, sd + (n - 0.5) * (1.3 + kk * 1.2) + ss(0.7, 1.5, kk) * (n + 0.3) * 5.0);
    float gap = min(f.y, 1.0 - f.y), heal = uWin > 0.0 ? ss(0.0, 0.55, uWin) : 1.0;
    a *= mix(ss(0.012, 0.05, gap), 1.0, heal);
    float dens = 0.76 + 0.24 * ss(-3.4, -0.3, sd) + (n - 0.5) * 0.34;
    float hal = exp(-max(sd, 0.0) / 3.4) * 0.20 * (1.0 + 2.0 * ss(0.0, 0.5, uWin) * (1.0 - ss(0.5, 1.6, uWin)));
    dens *= 1.0 - 0.30 * ss(0.1, 0.8, kk);
    float life = uInkA * (1.0 - ss(0.75, 1.6, kk));
    hal *= 1.0 + 1.6 * ss(0.1, 0.9, kk);
    z = over(z, pm(c.acc, hal * life * (L > 0.5 ? 0.6 : 1.0)));
    return over(z, pm(c.acc * (1.0 - 0.16 * ss(-2.0, 0.0, sd)), a * dens * life));
}
static float4 paperLens(QZ_IN float2 d, float r, float4 v, float4 i) {
    float an = atan2(d.y, d.x), e = length(d) - r * (1.0 + 0.022 * sin(an * 2.0 + uT * 3.1) + 0.014 * sin(an * 3.0 - uT * 4.3));
    float2 h = d / r; float inside = ss(0.8, -0.8, e);
    float4 z = over(v, pm(float3(0.0, 0.0, 0.0), (1.0 - inside) * 0.30 * ss(13.0, 0.0, length(d - float2(3.0, 6.0)) - r)));
    float3 m = i.rgb; float cr = ss(-17.0, 0.0, e);
    m *= 1.0 - 0.34 * cr * ss(0.5, -0.9, h.y + h.x * 0.5);
    m += 0.38 * cr * ss(-0.3, 1.0, h.y * 0.9 + h.x * 0.5);
    m = mix(m, float3(1.0, 1.0, 1.0), 0.92 * ss(0.085, 0.055, length((h - float2(-0.42, -0.60)) * float2(0.8, 1.5))) + 0.7 * ss(0.035, 0.02, length(h - float2(-0.60, -0.40))));
    z = over(z, float4(m * inside, inside) * i.a);
    return over(z, pm(float3(0.12, 0.10, 0.09), 0.36 * ss(1.3, 0.2, abs(e))));
}

// 末世：石面上的墨点。灰一擦就掉；笔是凿子，凿出一道槽；镜片是磨圆的水晶
static float4 survivalScene(QZ_IN float2 q, float L) {
    float3 f = field(QZ_GO q); float k = uBad > 0.0 ? ss(0.0, 1.2, uBad) : 0.0;
    float n = fb(QZ_GO q * 1.2), n2 = fb(QZ_GO q * 5.3 + 70.0), g = wn(QZ_GO q * 2.0);
    QZIPhoto p = near(QZ_GO q); bool me = abs(p.id - uPick) < 0.5; float o = me ? 1.0 : uOth, bad = max(p.s.y, me ? k : 0.0);
    float4 z = float4(0.0, 0.0, 0.0, 0.0);
    float cn = f2(QZ_GO float2(dot(q, float2(0.8, 0.6)) * 0.20, dot(q, float2(-0.6, 0.8)) * 0.66) + p.id * 61.0) * 0.86 + fb(QZ_GO q * 2.2) * 0.14;
    float reach = me && uBad > 0.0 ? ss(0.0, 60.0, uBad * 560.0 - length(q - uJ)) : 1.0;
    float cr = bad > 0.01 ? ss(0.0135, 0.004, abs(cn - 0.5)) * reach * ss(0.02, 0.3, bad) : 0.0;
    float2 sh = bad > 0.01 ? float2(sign(cn - 0.5) * 2.4, -sign(cn - 0.5) * 1.4) * bad * reach : float2(0.0, 0.0);
    float ch = fb(QZ_GO q * 2.3 + 130.0), b = p.b + (n2 - 0.5) * 1.7 + ss(0.66, 0.8, ch) * 5.0 * (me ? 1.0 - ss(0.3, 1.2, uWin) : 1.0), ed = ss(0.5, -0.5, b);
    if (b < 3.0) {
        float3 v = pic(QZ_GO p, sh, L); float y = lum(v), r = length(p.l / p.h);
        float w = me ? uWin * 0.95 - 0.55 - (1.0 - min(r, 1.0)) * 0.7 : 0.0;
        w = ss(0.0, 0.4, w);
        float yg = lev(y, p), tone = uLt > 0.5 ? 1.0 - yg : yg;
        tone = ss(-0.04, 1.02, tone);
        float speck = ss(0.42, 0.58, 0.5 + (tone - 0.02 - (g * 0.66 + n2 * 0.34) * 0.96) * 1.5);
        float3 slab = uLt > 0.5 ? mix(c.bg, float3(1.0, 1.0, 1.0), 0.30) : mix(float3(0.075, 0.08, 0.09), c.bg, 0.22);
        slab *= 1.0 - 0.22 * ss(0.62, 0.8, n2);
        float3 raw = mix(slab, uLt > 0.5 ? mix(c.k, float3(0.0, 0.0, 0.0), 0.2) : c.k, speck * 0.82);
        float s = max(f.z, w), cut = step(g * 0.7 + n2 * 0.3, s * 1.12);
        float3 col = mix(raw, v * (1.0 - 0.10 * ss(0.66, 0.82, n2)) * 1.02, cut);
        if (L > 0.5) { col = v; }
        col = mix(col, uLt > 0.5 ? mix(c.ink, float3(0.0, 0.0, 0.0), 0.5) : float3(0.015, 0.015, 0.015), cr);
        col *= 1.0 - bad * 0.20 * (L > 0.5 ? 0.0 : 1.0);
        z = pm(col, ed * o);
    }
    float vis = 1.0 - ss(1.0, 1.6, uBad), jag = (n2 - 0.5) * 3.0 + (g - 0.5) * 1.3;
    float sd = SD(QZ_GO q) + jag, su = SD(QZ_GO q + float2(1.6, 1.8)) + jag, sv = SD(QZ_GO q - float2(1.6, 1.8)) + jag;
    float gr = ss(0.6, -0.6, sd - 0.6), G = 0.0;
    if (uWin > 0.0) { G = ss(0.0, 0.05, uWin * 0.62 - min(f.y, 1.0 - f.y)); }
    float3 pit = mix(c.bg, float3(0.0, 0.0, 0.0), uLt > 0.5 ? 0.62 : 0.55);
    float hi = ss(0.6, -0.6, su - 0.6) * (1.0 - gr), lo = ss(0.6, -0.6, sv - 0.6) * (1.0 - gr), A = uInkA * vis, gd = clamp((sv - su) * 0.22, -1.0, 1.0);
    float3 gold = c.gold * (0.74 + 0.30 * n + 0.10 * g) + float3(0.42, 0.36, 0.24) * max(0.0, gd) * ss(0.2, -1.8, sd) - float3(0.30, 0.26, 0.20) * max(0.0, -gd);
    z = over(z, pm(uLt > 0.5 ? float3(1.0, 1.0, 1.0) : c.k, lo * 0.85 * A));
    z = over(z, pm(float3(0.0, 0.0, 0.0), hi * 0.55 * A));
    z = over(z, pm(mix(mix(pit, c.acc, 0.62 - 0.30 * ss(0.0, -3.0, sd)), gold, G), gr * A));
    float sp = step(0.978, g) * ss(20.0, 2.0, sd) * step(0.5, n2);
    return over(z, pm(G > 0.5 ? c.gold : c.k, sp * 0.75 * A));
}
static float4 survivalLens(QZ_IN float2 d, float r, float4 v, float4 i) {
    float an = atan2(d.y, d.x), e = length(d) - r * (1.0 + 0.030 * (fb(QZ_GO float2(an * 36.0, 5.0)) - 0.5) * 2.0);
    float2 h = d / r; float inside = ss(0.6, -0.6, e);
    float4 z = over(v, pm(float3(0.0, 0.0, 0.0), (1.0 - inside) * 0.5 * ss(9.0, 0.0, e)));
    float3 m = i.rgb; float ri = ss(-6.5, -5.5, e), fv = wn(QZ_GO float2(floor((an + 3.1416) / 0.42) * 3.0, 8.0));
    m = mix(m, m * 0.55 + float3(0.75, 0.75, 0.75) * (0.25 + 0.65 * fv) * ss(-1.2, 1.0, h.x * -0.5 - h.y), ri * 0.8);
    m += 0.10 * ss(0.12, 0.1, abs(h.x * 0.7 + h.y * 0.7 + 0.62));
    z = over(z, float4(m * inside, inside) * i.a);
    z = over(z, pm(float3(0.96, 0.95, 0.9), 0.8 * ss(1.1, 0.3, abs(e + 6.0))));
    return over(z, pm(float3(0.05, 0.05, 0.05), 0.9 * ss(1.6, 0.6, abs(e))));
}

// 城市：夜里的墙。手指是灯，走了就暗；笔是灯管，通了电才算数
static float4 cyberScene(QZ_IN float2 q, float L) {
    float3 f = field(QZ_GO q); float sd = (1.0 - f.x) * 56.0 - 8.0 + TH, n = fb(QZ_GO q * 1.1), g = wn(QZ_GO q * 2.0);
    QZIPhoto p = near(QZ_GO q); bool me = abs(p.id - uPick) < 0.5; float o = me ? 1.0 : uOth;
    float4 z = float4(0.0, 0.0, 0.0, 0.0);
    float m = min(f.y, 1.0 - f.y) * 2.0, lit = 0.0, all = 0.0, lg = 1.0;
    if (uWin > 0.0) {
        lit = ss(0.0, 0.03, uWin * 1.5 - m); lg = ss(-0.02, 0.22, uWin * 1.5 - m);
        all = uWin < 0.70 ? 0.0 : (uWin < 0.76 ? 0.9 : uWin < 0.84 ? 0.15 : uWin < 0.90 ? 1.1 : uWin < 0.95 ? 0.45 : 1.0);
        lit *= uWin < 0.70 ? 1.0 : max(all, 0.12);
    }
    if (uBad > 0.0) {
        lit = ss(0.0, 0.03, uBad * 1.7 - m) * step(m, 0.93); lg = ss(-0.02, 0.22, uBad * 1.7 - m) * ss(1.0, 0.74, m);
        float w = uBad - 0.55, fl = w < 0.0 ? 1.0 : w < 0.07 ? 0.1 : w < 0.16 ? 1.25 : w < 0.24 ? 0.05 : w < 0.30 ? 0.8 : w < 0.44 ? 0.0 : w < 0.47 ? 0.5 : 0.0;
        lit *= fl; all = fl * step(0.0, w) * 0.5;
    }
    if (uTube > 0.0) { lit = max(lit, uTube * exp(-length(q - uP.xy) / 20.0) * 0.9); }
    float bad = max(p.s.y, me ? ss(0.5, 1.1, uBad) : 0.0);
    float3 nz = mix(c.acc, float3(1.0, 1.0, 1.0), 0.10);
    float glow = exp(-max(sd, 0.0) / 10.0) * (lit > 0.0 || m > 0.9 ? max(lit, m > 0.9 && uBad > 0.0 ? all * 2.0 : 0.0) : 0.0) * lg;
    if (L < 0.5) {
        float wl = f.z * f.z * 0.17 * (0.7 + n * 0.6);
        z += float4(mix(c.k, c.acc, 0.35) * wl, wl * 0.55) * uOth;
        float gg = glow * 0.55 * (0.75 + n * 0.5);
        z += float4(nz * gg, gg * 0.6);
    }
    float b = p.b, ed = ss(0.6, -0.6, b);
    if (b < 1.0) {
        float3 v = pic(QZ_GO p, float2(0.0, 0.0), L); float y = lum(v);
        float3 deep = mix(c.bg * 0.5, mix(float3(0.56, 0.66, 0.84), c.acc, 0.30), lev(y, p) * 0.66);
        deep += (g - 0.5) * 0.03; deep *= 1.0 - 0.45 * bad;
        float fx = fract(p.id * 0.37 + 0.2) - 0.5, fy = fract(p.id * 0.61 + 0.1) - 0.5;
        float fold = 1.0 - 0.13 * ss(0.012, 0.0, abs(p.l.x / p.h.x * 0.5 - fx * 0.5 + (n - 0.5) * 0.01)) - 0.09 * ss(0.016, 0.0, abs(p.l.y / p.h.y * 0.5 - fy * 0.5));
        deep *= fold;
        float w = me && uWin > 0.0 ? all * (0.62 + 0.38 * ss(1.3, 0.2, uWin - 1.4)) : 0.0;
        w = me && uWin > 1.0 ? mix(w, 1.0, ss(1.0, 1.8, uWin)) : w;
        float s = clamp(f.z * 1.15, 0.0, 1.0);
        float3 col = mix(deep, v * 1.04 * fold, max(s, w));
        if (me) { col += v * nz * all * 0.10; }
        col += v * nz * glow * 1.1 * (1.0 - max(s, w) * 0.8);
        if (me && uBad > 0.5) { col *= 1.0 - 0.55 * ss(0.5, 1.0, uBad) * (1.0 - all); }
        if (L > 0.5) { col = mix(v, v * 0.75, bad); }
        z = over(z, pm(col, ed * o));
        z = over(z, pm(mix(c.k, c.acc, 0.4), 0.35 * ss(1.1, 0.2, abs(b + 0.6)) * o * (L > 0.5 ? 0.3 : 1.0)));
    }
    float body = ss(0.6, -0.6, sd - 0.4), el = ss(0.018, 0.010, min(f.y, 1.0 - f.y)) * step(0.0, uWin + uBad - 0.0001), gl = ss(1.0, 0.2, abs(sd + 0.2));
    float3 gc = mix(c.k, float3(0.75, 0.8, 0.85), 0.5); float A = uInkA * (1.0 - ss(1.1, 1.6, uBad));
    z = over(z, pm(float3(0.02, 0.02, 0.03), body * 0.55 * A));
    z = over(z, pm(gc, (gl * 0.62 + 0.30 * ss(1.0, 0.1, abs(sd + 2.6))) * A * (1.0 - lit * 0.7)));
    z += float4(nz, 0.8) * exp(-max(sd + 2.0, 0.0) / 2.6) * lit * 0.95 * A;
    z = over(z, pm(mix(nz, float3(1.0, 1.0, 1.0), 0.86), ss(1.3, -0.5, sd + 1.7) * clamp(lit, 0.0, 1.0) * A));
    z = over(z, pm(mix(c.bg, gc, 0.45), el * body * 0.95 * A));
    if (uBad > 0.5 && uBad < 1.1) {
        float a = (f.y - 0.5) / 0.038;
        if (abs(a) < 1.0) {
            float k = floor(uT * 22.0), on = step(0.3, wn(QZ_GO float2(k, 3.0)));
            for (int i = 0; i < 2; i++) {
                float w = k * 37.0 + float(i) * 91.0, h = abs(fb(QZ_GO float2(a * 7.0 + w, w * 0.7)) - 0.42) * 26.0 * (1.0 - a * a);
                float dd = abs(sd + 3.3 - h), br = ss(0.36, 0.5, fb(QZ_GO q * 0.9 + w));
                z += float4(1.0, 0.95, 0.86, 1.0) * ss(1.2, 0.1, dd) * br * on * A * (i == 0 ? 1.0 : 0.55);
                z += float4(nz, 0.6) * exp(-dd / 4.0) * 0.45 * br * on * A;
            }
        }
    }
    return z;
}
static float4 cyberLens(QZ_IN float2 d, float r, float4 v, float4 i) {
    float e = length(d) - r, inside = ss(0.7, -0.7, e);
    float4 z = over(v, float4(i.rgb * inside, inside) * i.a);
    z += float4(i.rgb * inside * mix(float3(1.0, 1.0, 1.0), c.acc, 0.4) * 0.20 * ss(-26.0, 0.0, e), 0.0);
    float w = abs(e - 3.5) - 3.0; float3 nz = mix(c.acc, float3(1.0, 1.0, 1.0), 0.1);
    float gw = exp(-max(w, 0.0) / 9.0) * 0.62 * (e < 0.0 ? 0.55 : 1.0);
    z += float4(nz * gw, gw * 0.6);
    return over(z, pm(mix(nz, float3(1.0, 1.0, 1.0), 0.86), ss(0.8, -1.2, w)));
}

// p 是画面上的点。先画桌面，镜片打开了再把镜片盖上去
#define QZ_PAINT(NAME, SCENE, LENS) \
static float4 NAME(QZ_IN float2 p) { \
    float4 z = SCENE(QZ_GO (p - uC.xy) / uC.z, 0.0); \
    if (uL.w > 2.0) { \
        float2 d = p - uL.xy; float e = length(d); \
        if (e < uL.w + 30.0) { \
            float4 i = float4(0.0, 0.0, 0.0, 0.0); \
            if (e < uL.w + 4.0) { \
                float w = e / uL.w; float2 at = float2(uC.w, uL.z) + d * mix(1.0 / 2.5, 1.0 / 1.55, w * w * w * w); \
                i = over(float4(mix(c.bg, float3(0.0, 0.0, 0.0), 0.12) * 0.96, 0.96), SCENE(QZ_GO at, 1.0)); \
            } \
            z = LENS(QZ_GO d, uL.w, z, i); \
        } \
    } \
    return z * uIn; \
}
QZ_PAINT(qziStardust, stardustScene, stardustLens)
QZ_PAINT(qziPaper, paperScene, paperLens)
QZ_PAINT(qziSurvival, survivalScene, survivalLens)
QZ_PAINT(qziCyber, cyberScene, cyberLens)

// ---- 入口

#define QZ_ENTRY(NAME, PAINT) \
[[ stitchable ]] half4 NAME(float2 position, SwiftUI::Layer layer, device const float *u, int count, texture2d<half> t, \
                            half4 bg, half4 ink, half4 k, half4 acc, half4 gold) { \
    if (count < QZ_FIRST + int(uCount) * QZ_EACH) { return half4(0.0); } \
    QZIInk c = { float3(bg.rgb), float3(ink.rgb), float3(k.rgb), float3(acc.rgb), float3(gold.rgb) }; \
    return half4(PAINT(layer, t, u, c, position)); \
}
QZ_ENTRY(qz_image_stardust, qziStardust)
QZ_ENTRY(qz_image_paper, qziPaper)
QZ_ENTRY(qz_image_survival, qziSurvival)
QZ_ENTRY(qz_image_cyber, qziCyber)
