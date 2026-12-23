#include <metal_stdlib>
using namespace metal;

// 连线的四种材料：逐段照原型 proto/kinds/match/kind.js 的片元着色器翻，数值一个不改。
// 坐标和原型一样是两倍的点。u 的每一格是什么，见 QZMatchUniforms.swift；t 是 QZMatchAtlas 拼的那一张灰图。
// 只用 Metal 和 GLSL 都有的写法：CheinUI/Checks/questions/node/Match/shader.mjs 会把它换成 GLSL，和原型逐像素比。

#define QZ_IN device const float *u, int count,
#define QZ_U device const float *u,
#define QZ_P u,
#define QZ_TEX(t, v) float((t).sample(qzMatchLinear, v).r)
constexpr sampler qzMatchLinear(filter::linear, address::clamp_to_edge);

struct QZM {
    float H, N, L0, XX, R1, cw, T, lt, fa, al, side, hm, gap, fl, mode, up, wide, shift, sw;
    float2 fc, O, Cc, atlas, spin;
    float coverY, coverK, glowY, glowK;
    float rr, nr, bd, bl, wt, ts, cy, fk;
};

static float qzS(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0.0, 1.0); return t * t * (3.0 - 2.0 * t); }
static float4 qzOver(float4 a, float4 b) { return b + a * (1.0 - b.a); }

static QZM qzLoad(QZ_U float side) {
    QZM m;
    m.H = u[0]; m.N = u[1]; m.L0 = u[2]; m.XX = u[3]; m.R1 = u[4]; m.cw = u[5]; m.T = u[6]; m.lt = u[7];
    m.fa = u[8]; m.fc = float2(u[9], u[10]); m.al = u[11]; m.side = side; m.hm = u[13]; m.shift = (u[14] - u[13]) * u[0]; m.sw = 0.0;
    m.gap = u[15]; m.fl = u[16]; m.mode = u[17]; m.O = float2(u[18], u[19]); m.spin = float2(cos(u[20]), sin(u[20])); m.up = u[21];
    m.wide = u[24]; m.Cc = float2(u[25], u[26]); m.atlas = float2(u[27], u[28]);
    m.coverY = u[29]; m.coverK = u[30]; m.glowY = u[31]; m.glowK = u[32];
    m.rr = 0.0; m.nr = 0.0; m.bd = 0.0; m.bl = 0.0; m.wt = 0.0; m.ts = 0.0; m.cy = 0.0; m.fk = 1.0;
    return m;
}

// 图里：左上是连着的噪点，右边是一粒一粒的，下面两条是撕口，再下面是字和字的晕。
static float qzF(texture2d<half> t, QZM m, float2 q) { return QZ_TEX(t, (fract(q / 512.0) * 512.0 + 1.0) / m.atlas); }
static float qzW(texture2d<half> t, QZM m, float2 q) { return QZ_TEX(t, (floor(fract(floor(q) / 512.0) * 512.0 + 0.25) + 0.5 + float2(515.0, 1.0)) / m.atlas); }
static float qzSe(texture2d<half> t, QZM m, float y) { return (QZ_TEX(t, float2(clamp(fract(y / m.H) * 1024.0, 0.5, 1023.5), 515.5) / m.atlas) - 0.5) * 64.0; }
static float qzHe(texture2d<half> t, QZM m, float x) { return (QZ_TEX(t, float2(clamp(x / m.wide * 1024.0, 0.5, 1023.5), 518.5) / m.atlas) - 0.5) * 64.0; }

static float2 qzUn(QZM m, float2 v) {
    v -= m.O + m.Cc;
    return float2(m.spin.x * v.x + m.spin.y * v.y, m.spin.x * v.y - m.spin.y * v.x) + m.Cc;
}
static float qzRow(QZM m, float2 q) { return m.side < 0.5 ? clamp(floor(q.y / m.H), 0.0, m.N - 1.0) : m.hm; }
static QZM qzPick(QZ_U QZM m, float k) {
    int i = 40 + (m.side < 0.5 ? int(k) : 0) * 8;
    m.rr = u[i]; m.nr = u[i + 1]; m.bd = u[i + 2]; m.bl = u[i + 3]; m.wt = u[i + 4]; m.ts = u[i + 5]; m.cy = u[i + 6]; m.fk = u[i + 7];
    return m;
}
// 每条自己的纹理。长合扫过去以后换成这一行的，和左边连成一片：原型里条的编号就是行号，这里不是，也不能是。
static float2 qzOwn(QZM m, float2 q) { return float2(q.x, q.y + m.shift * (1.0 - m.sw)); }

// 正 = 在外面。hl 是长合了多少（口子不再算边）
static float qzSeam(texture2d<half> t, QZM m, float2 q, float hl, float ext) {
    float z = (q.y - qzRow(m, q) * m.H - m.cy) / (m.H * 0.34), g = q.x - m.XX - qzSe(t, m, q.y);
    g = m.side < 0.5 ? g : -g;
    return g - m.bl * exp(-z * z) - hl * ext;
}
static float qzOuter(texture2d<half> t, QZM m, float2 q, float freq, float amp) {
    float e = amp <= 0.0 ? 0.0 : (qzF(t, m, float2(m.side < 0.5 ? 9.0 : 200.0, qzOwn(m, q).y * freq)) - 0.5) * amp;
    return (m.side < 0.5 ? m.L0 - q.x : q.x - m.R1) + e;
}
static float qzTb(texture2d<half> t, QZM m, float2 q, float h2, float ext) {
    float hx = qzHe(t, m, q.x), a, b;
    if (m.side < 0.5) { a = hx - q.y; b = q.y - m.N * m.H - hx; }
    else {
        a = m.hm * m.H + hx - q.y; b = q.y - (m.hm + 1.0) * m.H - hx;
        if (m.hm > 0.5) { a -= h2 * ext; }
        if (m.hm < m.N - 1.5) { b -= h2 * ext; }
    }
    return max(a, b);
}
static float qzNosh(texture2d<half> t, QZM m, float2 q, float r, float h2) {
    if (m.side < 0.5) { return 1.0; }
    float a = qzS(3.0, -3.0, q.x - m.XX - qzSe(t, m, q.y)) * r, y = q.y - (m.hm + 0.5) * m.H;
    return 1.0 - max(a, qzS(m.H * 0.5 - 3.0, m.H * 0.5 + 3.0, abs(y)) * h2);
}
static float qzRec(QZM m, float2 q, float n) {
    float y = q.y - qzRow(m, q) * m.H;
    return qzS(0.0, 1.0, (m.rr - length(float2(q.x - m.XX, (y - m.cy) * 1.15)) - n * 44.0) / 50.0);
}
static float qzFin(QZM m, float2 q, float n) { return m.fa <= 0.0 ? 0.0 : qzS(0.0, 1.0, (m.fa - distance(q, m.fc) - n * 60.0) / 70.0); }
// 字：x 是笔画，y 是晕
static float2 qzText(texture2d<half> t, QZM m, float2 q) {
    float k = qzRow(m, q);
    float2 v = float2(q.x - (m.side < 0.5 ? m.L0 : m.XX) - m.ts, q.y - k * m.H);
    if (v.x <= 0.0 || v.x >= m.cw || v.y <= 1.0 || v.y >= m.H - 1.0) { return float2(0.0, 0.0); }
    float2 at = float2(v.x + (m.side < 0.5 ? 0.0 : m.cw), v.y + k * m.H + (m.side < 0.5 ? 0.0 : m.shift));
    return float2(QZ_TEX(t, (at * m.coverK + float2(0.0, m.coverY)) / m.atlas), QZ_TEX(t, (at * m.glowK + float2(0.0, m.glowY)) / m.atlas));
}
static float qzCell(texture2d<half> t, QZM m, float2 q, float hl, float cr) {
    float y = q.y - qzRow(m, q) * m.H, a = m.side < 0.5 ? m.L0 - q.x : q.x - m.R1, b = qzSeam(t, m, q, hl, 400.0), c = max(-y, y - m.H);
    float2 v = float2(max(a, b) + cr, c + cr);
    return length(max(v, float2(0.0, 0.0))) + min(max(v.x, v.y), 0.0) - cr;
}
// 离最近一条行线多远；行线只在两行之间有
static float qzLine(QZM m, float2 q) { return q.y - floor(q.y / m.H + 0.5) * m.H; }
static float qzInner(QZM m, float2 q) { return step(m.H * 0.5, q.y) * step(q.y, m.N * m.H - m.H * 0.5); }

// ---- 纸：返潮，长在一起 ----
static float4 qzPaper(QZ_U float2 p, texture2d<half> t, float3 ck, float3 cp, float3 cr) {
    QZM m = qzLoad(QZ_P u[12]);
    float2 q = qzUn(m, p);
    m = qzPick(QZ_P m, qzRow(m, q));
    float2 g = m.mode > 0.5 ? q : qzOwn(m, q);
    float n = qzF(t, m, g * 0.9), r = qzRec(m, q, n * 0.8), h2 = qzFin(m, q, n);
    m.sw = m.mode > 0.5 ? step(0.5, r) : 0.0; g = qzOwn(m, q);
    float n2 = qzF(t, m, g * 3.7), n3 = qzF(t, m, g * 1.9 + 40.0);
    float o_ = qzOuter(t, m, q, 3.1, 11.0);
    float d = max(max(o_, qzTb(t, m, q, h2, 13.0)), qzSeam(t, m, q, r, 15.0)), e = max(max(o_, qzTb(t, m, q, h2, 60.0)), qzSeam(t, m, q, r, 60.0));
    float2 qs = qzUn(m, p - float2(0.0, 7.0 + 15.0 * m.up));
    float sh = max(max(qzOuter(t, m, qs, 3.1, 11.0), qzTb(t, m, qs, h2, 60.0)), qzSeam(t, m, qs, r, 60.0));
    float4 o = float4(0.0, 0.0, 0.0, qzS(12.0 + 22.0 * m.up, -20.0, sh) * (0.27 + 0.06 * m.up) * qzNosh(t, m, qs, r, h2));
    float3 hi = mix(cp, float3(1.0, 1.0, 1.0), m.lt > 0.5 ? 0.88 : 0.24);
    float3 c = cp * (1.0 + (qzF(t, m, g * 0.5) - 0.5) * 0.09 + (qzF(t, m, float2(g.x * 0.35, g.y * 1.9)) - 0.5) * 0.05);
    c = mix(c, hi, qzS(-7.0 - n3 * 9.0, 0.0, e) * 0.92);
    // 朱丝栏
    float rl = m.side < 0.5 ? q.x - (m.L0 + 15.0) : (m.R1 - 13.0) - q.x, ln = max(1.0 - qzS(0.6, 1.8, abs(rl)), 0.55 * (1.0 - qzS(0.3, 1.2, abs(rl - 6.0))));
    float kn = qzInner(m, q) * (1.0 - qzS(0.3, 1.3, abs(qzLine(m, q)))) * step(6.0, rl) * (m.side < 0.5 ? 1.0 : h2);
    c = mix(c, cr, max(ln * 0.55, kn * 0.36));
    // 返潮
    float sd = m.side < 0.5 ? m.XX + qzSe(t, m, q.y) - q.x : q.x - m.XX - qzSe(t, m, q.y), z = (q.y - qzRow(m, q) * m.H - m.cy) / (m.H * 0.62);
    float v = m.wt * 1.12 - length(float2(max(sd, 0.0), z * m.H * 0.62 * 0.62)) - (n3 - 0.5) * 38.0 - (n2 - 0.5) * 7.0, wo = clamp(m.wt / 26.0, 0.0, 1.0);
    float wm = qzS(-5.0, 22.0, v) * wo;
    c *= mix(float3(1.0, 1.0, 1.0), m.lt > 0.5 ? float3(0.94, 0.925, 0.89) : float3(0.70, 0.69, 0.68), wm * 0.9);
    c *= 1.0 - exp(-max(v, 0.0) / 7.0) * step(0.0, v) * 0.10 * wo;
    float2 x = qzText(t, m, q);
    float tk = qzS(0.30, 0.70, x.x + (n2 - 0.5) * 0.32 * r);
    c = mix(c, ck, x.y * 0.16 * r * (1.0 - tk)); c = mix(c, ck, tk * (mix(0.82, 0.98, r) - 0.28 * m.bd * wm)); c = mix(c, ck, m.bd * wm * x.y * 0.30);
    return qzOver(o, float4(c, 1.0) * qzS(0.8, -0.8, d)) * m.al;
}

// ---- 磁石：铁屑咬住，灌金 ----
static float qzHh(texture2d<half> t, QZM m, float2 q, float r, float h2) {
    return max(max(qzOuter(t, m, q, 1.3, 13.0), qzTb(t, m, q, h2, 60.0)), qzSeam(t, m, q, r, 60.0)) + (qzF(t, m, qzOwn(m, q) * 3.3) - 0.5) * 3.0;
}
static float4 qzStone(QZ_U float2 p, texture2d<half> t, float3 ck, float3 cp, float3 ci, float3 cg) {
    QZM m = qzLoad(QZ_P u[12]);
    float2 q = qzUn(m, p);
    m = qzPick(QZ_P m, qzRow(m, q));
    float2 g = m.mode > 0.5 ? q : qzOwn(m, q);
    float n1 = qzF(t, m, g * 0.42), r = qzRec(m, q, n1 * 0.5), h2 = qzFin(m, q, n1);
    m.sw = m.mode > 0.5 ? step(0.5, r) : 0.0; g = qzOwn(m, q);
    float n2 = qzF(t, m, g * 3.3);
    float d = max(max(qzOuter(t, m, q, 1.3, 13.0), qzTb(t, m, q, h2, 8.0)), qzSeam(t, m, q, r, 9.0)) + (n2 - 0.5) * 2.0, e = qzHh(t, m, q, r, h2);
    float2 qs = qzUn(m, p - float2(0.0, 8.0 + 16.0 * m.up));
    float4 o = float4(0.0, 0.0, 0.0, qzS(14.0 + 24.0 * m.up, -18.0, qzHh(t, m, qs, r, h2)) * (0.5 + 0.1 * m.up) * qzNosh(t, m, qs, r, h2));
    float2 bump = float2(1.6, 2.0);
    float slope = clamp((qzHh(t, m, q + bump, r, h2) - qzHh(t, m, q - bump, r, h2)) * 0.24, -1.0, 1.0), bv = qzS(-9.0, -1.0, e);
    float l = 0.84 + n1 * 0.22 + (n2 - 0.5) * 0.17 + (qzW(t, m, g) - 0.5) * 0.07 - qzS(0.74, 0.86, qzF(t, m, g * 1.7 + 60.0) * 0.55 + qzF(t, m, g * 4.1 + 20.0) * 0.45) * 0.20 - slope * bv * (m.lt > 0.5 ? 0.42 : 0.95);
    float ky = qzLine(m, q) + (qzF(t, m, float2(q.x, 9.0)) - 0.5) * 4.0, kn = qzInner(m, q) * (1.0 - h2);
    if (m.side < 0.5) { l += kn * (qzS(2.4, 0.8, abs(ky - 2.2)) * 0.16 - qzS(2.6, 0.8, abs(ky)) * 0.42); }
    float3 c = cp * l;
    float2 x = qzText(t, m, q);
    float t1 = qzText(t, m, q - float2(1.5, 1.7)).x, tk = qzS(0.32, 0.68, x.x + (n2 - 0.5) * 0.2);
    c *= 1.0 - max(0.0, t1 - x.x) * (m.lt > 0.5 ? -0.25 : 0.55);
    float3 au = cg * (0.84 + 0.32 * qzF(t, m, g * 2.1) + max(0.0, x.x - t1) * 0.3);
    c = mix(c, mix(ci, au, r), tk * 0.94);
    float gs = qzS(5.2, 1.6, abs(q.x - m.XX - qzSe(t, m, q.y)) + (qzF(t, m, q * 2.3) - 0.5) * 7.0) * r;
    float where = m.side < 0.5 ? step(qzRow(m, q) * m.H, q.y) * qzInner(m, q) : (((m.hm > 0.5 && q.y < m.hm * m.H + m.H * 0.5) || (m.hm < m.N - 1.5 && q.y > m.hm * m.H + m.H * 0.5)) ? 1.0 : 0.0);
    gs = max(gs, where * qzS(4.6, 1.4, abs(qzLine(m, q) - qzHe(t, m, q.x) * (m.side < 0.5 ? 0.0 : 1.0)) + (qzF(t, m, q * 2.3 + 30.0) - 0.5) * 6.0) * h2);
    c = mix(c, au * 1.06, gs);
    float4 z = qzOver(o, float4(c, 1.0) * qzS(1.0, -1.0, d));
    // 铁屑：一排磁极，线从茬口长出来；吸住就弯到对面，顶着就互相躲开
    if (m.side > 0.5 && m.nr > 0.0) {
        float2 va = q - float2(m.XX - m.gap - 7.0, m.hm * m.H + m.cy), vb = q - float2(m.XX + 7.0, m.hm * m.H + m.cy);
        float ta = atan2(va.y, va.x), tb = atan2(vb.y, vb.x), la = length(va), lb = length(vb);
        float ps = m.mode > 0.5 ? ta - tb : (m.mode < -0.5 ? ta + tb : (la < lb ? ta : tb));
        float bn = abs(fract(ps * 20.0 / 6.28318 + (qzF(t, m, q * 0.8) - 0.5) * 0.3) - 0.5) * 2.0;
        float gr = qzS(0.55, 0.95, bn + (qzW(t, m, q * 0.6) - 0.5) * 0.8) * step(0.38, qzW(t, m, q * 0.5 + 31.0));
        float far = exp(-min(la, lb) / (22.0 + 34.0 * m.nr));
        if (m.mode < -0.5) { far *= qzS(1.0, 14.0, abs(la - lb)); }
        z = qzOver(z, float4(ck, 1.0) * min(1.0, gr * far * 1.9) * m.nr * (1.0 - tk));
    }
    return z * m.al;
}

// ---- 灯牌：接通一圈灯管 ----
static float4 qzNeon(QZ_U float2 p, texture2d<half> t, float3 cp, float3 ci, float3 ca) {
    QZM m = qzLoad(QZ_P u[12]);
    float2 q = qzUn(m, p);
    m = qzPick(QZ_P m, qzRow(m, q));
    m.sw = m.mode > 0.5 ? 1.0 : 0.0;
    float2 g = qzOwn(m, q);
    float r = qzRec(m, q, 0.25), o_ = qzOuter(t, m, q, 0.0, 0.0), tb = qzTb(t, m, q, 0.0, 0.0), d = max(max(o_, tb), qzSeam(t, m, q, r, 9.0));
    float2 qs = qzUn(m, p - float2(0.0, 8.0 + 14.0 * m.up));
    float4 o = float4(0.0, 0.0, 0.0, qzS(18.0 + 22.0 * m.up, -18.0, max(max(qzOuter(t, m, qs, 0.0, 0.0), qzTb(t, m, qs, 0.0, 0.0)), qzSeam(t, m, qs, r, 60.0))) * 0.55 * qzNosh(t, m, qs, r, 0.0));
    float ce = qzCell(t, m, q, r, 15.0), tk = abs(ce + 13.0), sd = abs(q.x - m.XX - qzSe(t, m, q.y));
    float hot = m.nr * exp(-max(sd - 14.0, 0.0) / 26.0) * m.fl, li = max(r, hot) * m.fk, gw = (exp(-tk / 11.0) * 0.60 + exp(-tk / 52.0) * 0.34) * li;
    float3 c = cp * (0.84 + 0.32 * qzF(t, m, float2(g.x * 0.25, g.y * 5.0)));
    float bv = qzS(-4.0, -1.0, max(max(o_, tb), qzSeam(t, m, q, r, 60.0)));
    c += bv * 0.10 * (q.y < (qzRow(m, q) + 0.5) * m.H ? 1.0 : 0.3);
    if (m.side < 0.5) {
        float ky = qzLine(m, q), kn = qzInner(m, q);
        c *= 1.0 - kn * qzS(2.4, 1.0, abs(ky)) * 0.6; c += kn * qzS(2.2, 0.8, abs(ky - 2.4)) * 0.10;
    }
    c += ca * gw * (0.26 + 0.7 * c);
    float pr = clamp(1.0 - tk / 5.0, 0.0, 1.0), tube = qzS(0.0, 0.3, pr);
    c *= 1.0 - 0.45 * qzS(8.0, 2.0, abs(qzCell(t, m, q - float2(2.0, 4.0), r, 15.0) + 13.0)) * (1.0 - tube);
    float3 glass = mix(cp * 1.5 + 0.05, float3(0.46, 0.48, 0.54), pr * pr * 0.8);
    c = mix(c, glass, tube * 0.95); c = mix(c, mix(ca, float3(1.0, 1.0, 1.0), qzS(0.2, 0.95, pr) * 0.9), tube * li);
    float2 x = qzText(t, m, q);
    float tr = r * m.fk;
    c += ca * x.y * tr * 0.85; c = mix(c, mix(ci, float3(1.0, 1.0, 1.0), tr), qzS(0.25, 0.75, x.x) * mix(0.82, 1.0, tr) * (1.0 - 0.45 * m.bd));
    float4 z = qzOver(o, float4(c, 1.0) * qzS(1.0, -1.0, d));
    // 还没碰上：电弧先跳过去
    if (m.side > 0.5 && m.nr > 0.3 && m.gap > 1.0) {
        float v = (q.x - (m.XX - m.gap + qzSe(t, m, q.y))) / max(m.gap, 1.0);
        for (int i = 0; i < 3; i++) {
            float k = float(i), tt = floor(m.T * 26.0 + k * 5.0), yy = m.hm * m.H + m.H * (0.18 + 0.32 * k) + (fract(sin(tt * 12.98 + k) * 437.5) - 0.5) * 30.0;
            float j = (qzF(t, m, float2(v * 50.0 + tt * 37.0, tt * 11.0 + k * 90.0)) - 0.5) * 30.0 * sin(clamp(v, 0.0, 1.0) * 3.1416), h = q.y - yy - j;
            float s = step(0.5, fract(sin(tt * 78.2 + k * 3.0) * 437.5)) * qzS(0.3, 0.9, m.nr) * qzS(-0.12, 0.05, v) * qzS(1.12, 0.95, v);
            z += float4((mix(ca, float3(1.0, 1.0, 1.0), 0.75) * exp(-abs(h) / 1.5) + ca * exp(-abs(h) / 10.0) * 0.6) * s, 0.0);
        }
    }
    return z * m.al;
}

// ---- 相纸：在药水里一起显影 ----
static float2 qzRipple(QZ_U float2 q, float now) {
    float2 o = float2(0.0, 0.0);
    for (int i = 0; i < 8; i++) {
        float4 d = float4(u[88 + i * 4], u[89 + i * 4], u[90 + i * 4], u[91 + i * 4]);
        float a = now - d.z;
        if (d.w <= 0.0 || a < 0.0 || a > 3.0) { continue; }
        float2 v = q - d.xy;
        float r = length(v) + 0.01, x = r - a * 300.0;
        o += v / r * cos(x * 0.08) * exp(-x * x / 4600.0) * exp(-a * 1.6) * d.w;
    }
    return o;
}
static float4 qzPhoto(QZ_U float2 p, texture2d<half> t, float3 cp) {
    QZM m = qzLoad(QZ_P u[12]);
    float2 oo = qzRipple(QZ_P p, m.T), q = qzUn(m, p + oo * 7.0);
    m = qzPick(QZ_P m, qzRow(m, q));
    m.sw = m.mode > 0.5 ? 1.0 : 0.0;
    float2 g = qzOwn(m, q);
    float n = qzF(t, m, g * 1.1), r = qzS(0.0, 1.0, (m.rr - length(float2(q.x - m.XX, q.y - qzRow(m, q) * m.H - m.cy)) * 0.42 - n * 190.0 + 40.0) / 420.0), h2 = qzFin(m, q, n);
    float o_ = qzOuter(t, m, q, 0.0, 0.0), d = max(max(o_, qzTb(t, m, q, h2, 8.0)), qzSeam(t, m, q, r, 9.0)), e = max(max(o_, qzTb(t, m, q, h2, 60.0)), qzSeam(t, m, q, r, 60.0));
    float2 qs = qzUn(m, p - float2(0.0, 8.0 + 16.0 * m.up));
    float4 o = float4(0.0, 0.0, 0.0, qzS(18.0 + 24.0 * m.up, -18.0, max(max(qzOuter(t, m, qs, 0.0, 0.0), qzTb(t, m, qs, h2, 60.0)), qzSeam(t, m, qs, r, 60.0))) * 0.5 * qzNosh(t, m, qs, r, h2));
    float l = 0.13 + 0.17 * qzF(t, m, g * 0.17 + 40.0) + 0.05 * qzF(t, m, g * 1.4);
    for (int i = 0; i < 7; i++) {
        float k = float(i), a = 26.0 + 56.0 * fract(k * 0.29);
        float2 c = float2(m.L0, 0.0) + float2(m.R1 - m.L0, m.N * m.H) * float2(fract(k * 0.377 + 0.11), fract(k * 0.618 + 0.2));
        l += (1.0 - qzS(a - 8.0, a + 3.0, distance(g, c))) * (0.04 + 0.09 * fract(k * 0.71));
    }
    float ce = qzCell(t, m, q, r, 2.0), inn = qzS(-11.0, -13.0, ce);
    float2 x = qzText(t, m, q);
    float tl = l + x.y * 0.32; tl = mix(tl, 1.0, qzS(0.28, 0.72, x.x));
    float s0 = 1.0 - mix(qzS(0.25, 0.75, x.x), x.y * 0.40, m.bd) * 0.88, s1 = mix(1.0, tl, inn), dv = clamp(r * 1.3 - s1 * 0.3 * (1.0 - r), 0.0, 1.0), sn = mix(s0, s1, dv);
    float sd = abs(q.x - m.XX - qzSe(t, m, q.y));
    sn = mix(sn, 0.40, clamp(m.bd * qzS(190.0, 0.0, sd + (n - 0.5) * 150.0) * (0.5 + 0.6 * n), 0.0, 1.0) * 0.8);
    sn += (qzW(t, m, g) - 0.5) * (0.045 + 0.06 * dv);
    if (m.side < 0.5) { sn -= (1.0 - dv) * qzInner(m, q) * (1.0 - qzS(0.4, 1.4, abs(qzLine(m, q)))) * 0.22; }
    float3 c = cp * sn * (0.97 + 0.05 * qzF(t, m, g * 0.35 + float2(m.T * 3.0, m.T * 2.0)));
    c = mix(c, float3(1.0, 1.0, 1.0), qzS(-4.0, -1.0, e) * 0.35 * (1.0 - qzS(0.0, 1.0, inn * dv)));
    c = mix(c, cp, qzS(-7.0, -3.0, e + (qzF(t, m, g * 3.0) - 0.5) * 5.0) * dv);
    float sp = max(0.0, dot(oo, float2(-0.55, -0.83)));
    c += sp * sp * 0.42; c -= max(0.0, dot(oo, float2(0.55, 0.83))) * 0.13;
    return qzOver(o, float4(c, 1.0) * qzS(1.0, -1.0, d)) * m.al;
}

// ---- 入口：给 colorEffect 用。at 是这一块自己的坐标（点） ----
[[ stitchable ]] half4 qz_match_paper(float2 at, half4 color, QZ_IN texture2d<half> t, half4 ck, half4 cp, half4 ci, half4 cg, half4 cr, half4 ca) {
    return half4(qzPaper(QZ_P at * 2.0 + float2(u[22], u[23]), t, float3(ck.rgb), float3(cp.rgb), float3(cr.rgb)));
}
[[ stitchable ]] half4 qz_match_survival(float2 at, half4 color, QZ_IN texture2d<half> t, half4 ck, half4 cp, half4 ci, half4 cg, half4 cr, half4 ca) {
    return half4(qzStone(QZ_P at * 2.0 + float2(u[22], u[23]), t, float3(ck.rgb), float3(cp.rgb), float3(ci.rgb), float3(cg.rgb)));
}
[[ stitchable ]] half4 qz_match_cyber(float2 at, half4 color, QZ_IN texture2d<half> t, half4 ck, half4 cp, half4 ci, half4 cg, half4 cr, half4 ca) {
    return half4(qzNeon(QZ_P at * 2.0 + float2(u[22], u[23]), t, float3(cp.rgb), float3(ci.rgb), float3(ca.rgb)));
}
[[ stitchable ]] half4 qz_match_stardust(float2 at, half4 color, QZ_IN texture2d<half> t, half4 ck, half4 cp, half4 ci, half4 cg, half4 cr, half4 ca) {
    return half4(qzPhoto(QZ_P at * 2.0 + float2(u[22], u[23]), t, float3(cp.rgb)));
}
