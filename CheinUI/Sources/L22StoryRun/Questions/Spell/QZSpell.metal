#include <metal_stdlib>
using namespace metal;

// 选字的四种材料：逐段照原型 proto/kit/mat.js 的片元着色器翻，数值不改。坐标和原型一样是两倍的点，原点是画面左上角。
// u 的每一格是什么，见 SpellPlate.swift 的 uniforms；t 是 QZSpellPlate 拼的那张灰图（噪点、字、字的晕）；d 是每一帧的痕迹或灯管亮度。
// 砖缝、匾框、朱丝栏、缺口的边原型画在贴图里，这里直接算。
// 中间一段只用 Metal 和 GLSL 都有的写法：CheinUI/Checks/questions/node/Spell/shader.mjs 会把它换成 GLSL，和原型逐像素比。

#define QZ_IN device const float *u, int count, device const void *raw, int bytes, texture2d<half> t
#define QZ_A device const float *u, device const uchar *d, texture2d<half> t,
#define QZ_G u, d, t,
#define QZ_TEX(v) float(t.sample(qzSpellLinear, v).r)
#define QZ_RUB(p) qzSpellRub(u, d, p)
#define QZ_LIT(p) qzSpellLit(u, d, p)
#define QZ_GLOW(p) qzSpellGlow(u, d, p)
constexpr sampler qzSpellLinear(filter::linear, address::clamp_to_edge);

static float qzSpellPlane(device const uchar *d, int from, int w, int h, float2 q) {
    float2 a = clamp(q - 0.5, float2(0.0), float2(float(w - 1), float(h - 1)));
    int x = int(a.x), y = int(a.y), x1 = min(x + 1, w - 1), y1 = min(y + 1, h - 1);
    float2 k = a - float2(float(x), float(y));
    float top = mix(float(d[from + y * w + x]), float(d[from + y * w + x1]), k.x);
    float low = mix(float(d[from + y1 * w + x]), float(d[from + y1 * w + x1]), k.x);
    return mix(top, low, k.y) / 255.0;
}
// 一格 4 像素：显出来多少、还有多湿
static float2 qzSpellRub(device const float *u, device const uchar *d, float2 p) {
    int w = int(u[28]), h = int(u[29]);
    return float2(qzSpellPlane(d, 0, w, h, p / 4.0), qzSpellPlane(d, w * h, w, h, p / 4.0));
}
// 灯管：只有字那一块，一格 2 像素
static float qzSpellLit(device const float *u, device const uchar *d, float2 p) {
    float2 q = p - float2(u[20], u[21]);
    if (q.x < 0.0 || q.y < 0.0 || q.x >= u[22] || q.y >= u[23]) { return 0.0; }
    return qzSpellPlane(d, 0, int(u[22]) / 2, int(u[23]) / 2, q / 2.0);
}
// 光晕：整个画面，一格 8 像素
static float2 qzSpellGlow(device const float *u, device const uchar *d, float2 p) {
    int from = (int(u[22]) / 2) * (int(u[23]) / 2), w = int(u[28]), h = int(u[29]);
    float2 q = p / float2(u[0], u[1]) * float2(float(w), float(h));
    return float2(qzSpellPlane(d, from, w, h, q), qzSpellPlane(d, from + w * h, w, h, q));
}

// ---- 共用 ----
struct QZSp { float2 S, C, atlas, cell; float4 B, R, In; float T, W, I, lt, P, n; };
struct QZSm { float r, s, a, h; };

static QZSp qzSpLoad(QZ_A float zero) {
    QZSp k;
    k.S = float2(u[0], u[1]); k.C = float2(u[2], u[3]); k.B = float4(u[4], u[5], u[6], u[7]); k.R = float4(u[8], u[9], u[10], u[11]);
    k.T = u[12]; k.W = u[13]; k.I = u[14]; k.lt = u[15]; k.P = u[16]; k.n = u[17] + zero;
    k.atlas = float2(u[18], u[19]); k.In = float4(u[20], u[21], u[22], u[23]); k.cell = float2(u[26], u[27]);
    return k;
}
// 图里：左上是连着的噪点，右边是一粒一粒的，四边各多一圈，头尾接得上
static float qzSpF(QZ_A QZSp k, float2 q) { return QZ_TEX((fract(q / 512.0) * 512.0 + 1.0) / k.atlas); }
static float qzSpW(QZ_A QZSp k, float2 q) { return QZ_TEX((floor(fract(floor(q) / 512.0) * 512.0 + 0.25) + 0.5 + float2(515.0, 1.0)) / k.atlas); }
static float qzSpBox(float2 q, float4 r) { float2 a = q - r.xy, b = r.xy + r.zw - q; return min(min(a.x, a.y), min(b.x, b.y)); }
static float qzSpHeal(QZSp k, float2 q) { return clamp(k.W * 1.6 - distance(q, k.C) / (k.S.x * 0.95), 0.0, 1.0); }
static float4 qzSpOver(float4 a, float4 b) { return b + a * (1.0 - b.a); }

// 字：缺口里的那一块答错以后会错开一点，笔画就接不上。s 是离缺口边多远，里面是负的；a 是缺口补上没有；h 是缺口外面有没有残字
static QZSm qzSpM(QZ_A QZSp k, float2 q) {
    QZSm m; m.r = 0.0; m.s = 32.0; m.a = 0.0; m.h = 0.0;
    float2 at = q;
    float from = u[24];
    for (int i = 0; i < 12; i++) {
        if (float(i) >= k.n) { break; }
        int j = 64 + i * 8;
        float2 v = q - float2(u[j], u[j + 1]);
        if (v.x < 0.0 || v.y < 0.0 || v.x >= k.cell.x || v.y >= k.cell.y) { continue; }
        float2 e = (v - 0.5) / k.cell - 0.5 - float2(u[j + 2], u[j + 3]);
        float far = sqrt(e.x * e.x / 0.152 + e.y * e.y / 0.14) + (qzSpF(QZ_G k, (q - 0.5) * 1.1 + float2(u[j + 4] * 97.0, 0.0)) - 0.5) * 0.62;
        m.s = clamp((far - 1.0) * 0.384 * min(k.cell.x, k.cell.y), -32.0, 32.0);
        m.a = u[j + 5]; m.h = u[160 + i];
        if (m.s < 0.0) { at = q - float2(u[j + 6], u[j + 7]); } else if (m.h > 0.5) { from = u[31]; }
        break;
    }
    float2 c = at - k.In.xy;
    if (c.x >= 0.0 && c.y >= 0.0 && c.x < k.In.z && c.y < k.In.w) { m.r = QZ_TEX((c + float2(0.0, from)) / k.atlas); }
    return m;
}
// 一条粗 wide 的线，d 是离线心多远
static float qzSpLine(float d, float wide) { return clamp(wide * 0.5 + 0.5 - abs(d), 0.0, 1.0); }
static float qzSpWall(QZSp k, float2 q, float rh, float bw) {
    if (qzSpBox(q, k.B) > -6.0) { return 0.0; }
    float y = q.y - (k.B.y - rh * floor(k.B.y / rh)) + rh, row = floor(y / rh), dy = y - row * rh;
    float x = q.x - (row - 2.0 * floor(row / 2.0) > 0.5 ? 0.3 : -0.2) * bw, dx = x - bw * floor(x / bw);
    return max(qzSpLine(min(dy, rh - dy), 3.0), qzSpLine(min(dx, bw - dx), 3.0));
}
// 等回执：缺口的边一明一暗，每个缺口都一样
static float qzSpRing(QZSm m, float wide, float rough) { return (1.0 - smoothstep(1.0, wide, abs(m.s) + rough)) * step(0.5, m.a); }

// ---- 石头：沾墨 ----
static float qzSpRock(QZ_A QZSp k, float2 q) {
    QZSm m = qzSpM(QZ_G k, q);
    float n = qzSpF(QZ_G k, q * 6.1 + float2(90.0, 0.0)) * 0.8 + qzSpF(QZ_G k, q * 0.33 + float2(200.0, 0.0)) * 0.2;
    if (m.s < 0.0 && m.a < 0.5) { return 0.12 + qzSpF(QZ_G k, q * 0.8) * 0.3; }
    float b = qzSpBox(q, k.B), g = max(max(qzSpLine(b, 6.8), qzSpLine(b - 12.0, 2.2)), qzSpWall(k, q, 116.0, 256.0));
    float h = 1.0 - smoothstep(0.34, 0.66, max(m.r, g) + (n - 0.5) * 0.5);
    h *= 1.0 - smoothstep(0.7, 0.84, n) * 0.6;
    return h * smoothstep(1.5, 4.5, abs(m.s) + (qzSpF(QZ_G k, q * 3.0) - 0.5) * 3.0);
}
static float4 qzSpStone(QZ_A float2 p, float3 ck, float3 ca) {
    QZSp k = qzSpLoad(QZ_G 0.0);
    float h = qzSpRock(QZ_G k, p), e = clamp((qzSpRock(QZ_G k, p + float2(1.0, 1.6)) - qzSpRock(QZ_G k, p - float2(1.0, 1.6))) * 0.62 * k.I, -0.5, 0.5);
    float r = QZ_RUB(p).x, g = (qzSpF(QZ_G k, p * 1.6) * 0.35 + qzSpF(QZ_G k, p * 5.3) * 0.4 + qzSpW(QZ_G k, p) * 0.25) * 0.62;
    QZSm m = qzSpM(QZ_G k, p);
    float em = m.s < 0.0 && m.a < 0.5 ? 1.0 : 0.0;
    float c = (h * (0.74 + qzSpF(QZ_G k, p * 0.8) * 0.26) * (qzSpW(QZ_G k, p) > 0.1 ? 1.0 : 0.45) + (h < 0.2 && qzSpW(QZ_G k, p + 77.0) > 0.988 ? 0.35 : 0.0)) * (1.0 - em)
        + em * smoothstep(0.72, 0.9, qzSpF(QZ_G k, p * 1.3)) * 0.07;
    float ed = smoothstep(6.0, 74.0, min(p.y, k.S.y - p.y) + (qzSpF(QZ_G k, p * 0.5) - 0.5) * 70.0 + (qzSpF(QZ_G k, p * 2.6) - 0.5) * 26.0);
    float a = c * smoothstep(g, g + 0.5, r * ed);
    float ae = (e < 0.0 ? -e * (k.lt > 0.5 ? 0.34 : 0.75) : e * (k.lt > 0.5 ? 0.75 : 0.2)) * (1.0 - a) * ed;
    float4 o = float4(ck * a + (e < 0.0 ? 0.0 : 1.0) * ae, a + ae);
    o = mix(o, float4(ck, 1.0), qzSpRing(m, 5.0, (qzSpF(QZ_G k, p * 2.3) - 0.5) * 3.0) * k.P * 0.8);
    float join = (1.0 - smoothstep(2.5, 6.5, abs(m.s) + (qzSpF(QZ_G k, p * 2.3) - 0.5) * 4.0)) * clamp(qzSpHeal(k, p) * 3.0, 0.0, 1.0);
    return mix(o, float4(ca * (0.86 + 0.3 * qzSpF(QZ_G k, p * 2.0)), 1.0), join);
}

// ---- 纸：洇水 ----
static float4 qzSpPaper(QZ_A float2 p, float3 ck, float3 cp) {
    QZSp k = qzSpLoad(QZ_G 0.0);
    float2 q = p + float2(0.0, (1.0 - k.I) * 46.0);
    float n = qzSpF(QZ_G k, q * 0.9), n2 = qzSpF(QZ_G k, q * 3.7), s = qzSpBox(q, k.R) + (n - 0.5) * 18.0 + (n2 - 0.5) * 7.0;
    float sh = qzSpBox(q - float2(0.0, 9.0), k.R) + (n - 0.5) * 18.0;
    float4 o = float4(0.0, 0.0, 0.0, smoothstep(-30.0, 14.0, sh) * 0.3 * (1.0 - k.W));
    QZSm m = qzSpM(QZ_G k, q);
    float v = m.s + (n2 - 0.5) * 6.0 + (n - 0.5) * 6.0, ho = 1.0 - smoothstep(-1.0, 1.0, v), he = qzSpHeal(k, q);
    float3 hi = mix(cp, float3(1.0, 1.0, 1.0), k.lt > 0.5 ? 0.8 : 0.2);
    float3 c = cp * (1.0 + (qzSpF(QZ_G k, q * 0.5) - 0.5) * 0.08 + (qzSpF(QZ_G k, float2(q.x * 0.35, q.y * 1.9)) - 0.5) * 0.05);
    c = mix(c, hi, (1.0 - smoothstep(0.0, 10.0, s)) * 0.85);
    float2 fr = QZ_RUB(q);
    float th = 0.08 + 0.62 * qzSpF(QZ_G k, float2(q.x * 1.1, q.y * 2.4) + 30.0), rv = smoothstep(th, th + 0.16, fr.x), wt = smoothstep(th * 0.8, th * 0.8 + 0.22, fr.y);
    // 朱丝栏
    float gap = k.cell.x / (k.cell.x > 200.0 ? 3.0 : 2.0), x = q.x - k.In.x, rule = 0.0;
    float near = x - gap * floor(x / gap + 0.5), line = q.x - near;
    if (line > k.R.x + 28.0 && line < k.R.x + k.R.z - 28.0 && q.y > k.R.y + 44.0 && q.y < k.R.y + k.R.w - 44.0) { rule = qzSpLine(near, 2.0); }
    c = mix(c, ck, rule * 0.16 * (1.0 - ho));
    float pi = ho * m.a * (1.0 - he);
    c = mix(c, c * float3(0.955, 0.95, 0.93), pi);
    c = mix(c, hi, (1.0 - smoothstep(0.0, 8.0, v)) * step(0.0, v) * (1.0 - he) * 0.85);
    c *= 1.0 - pi * smoothstep(-20.0, 0.0, v) * 0.26 * (1.0 - wt * 0.6);
    float g = smoothstep(0.3, 0.7, m.r + (n2 - 0.5) * 0.45), front = smoothstep(0.04, 0.4, rv) * (1.0 - smoothstep(0.5, 1.0, rv));
    c *= 1.0 - 0.15 * wt - 0.07 * front;
    c = mix(c, ck, g * (1.0 - rv) * 0.03);
    c = mix(c, ck, clamp(g * rv * (0.84 + 0.26 * qzSpF(QZ_G k, q * 1.7)), 0.0, 1.1));
    c += wt * 0.05 * smoothstep(0.62, 0.8, qzSpF(QZ_G k, q * 0.6 + float2(k.T * 6.0, 0.0)));
    c = mix(c, ck, qzSpRing(m, 7.0, (n2 - 0.5) * 4.0) * k.P * 0.55);
    float al = smoothstep(0.0, 1.6, s), em = ho * (1.0 - m.a);
    float4 pc = mix(float4(c, 1.0), float4(0.0, 0.0, 0.0, 0.01 + 0.42 * smoothstep(-30.0, 0.0, v + (qzSpF(QZ_G k, q * 0.4) - 0.5) * 8.0)), em) * al;
    o *= 1.0 - em * al * 0.85;
    return qzSpOver(o, pc) * k.I;
}

// ---- 相纸：显影 ----
static float2 qzSpRip(QZ_A QZSp k, float2 q) {
    float2 o = float2(0.0, 0.0);
    for (int i = 0; i < 8; i++) {
        int j = 32 + i * 4;
        float a = k.T - u[j + 2], w = u[j + 3];
        if (w <= 0.0 || a < 0.0 || a > 3.0) { continue; }
        float2 v = q - float2(u[j], u[j + 1]);
        float r = length(v) + 0.01, x = r - a * 330.0;
        o += v / r * cos(x * 0.075) * exp(-x * x / 5200.0) * exp(-a * 1.7) * w;
    }
    return o;
}
static float qzSpPrint(QZ_A QZSp k, float2 q) {
    QZSm m = qzSpM(QZ_G k, q);
    float b = qzSpBox(q, k.B), st = 0.05 + 0.07 * qzSpF(QZ_G k, q * 0.22) + 0.04 * qzSpF(QZ_G k, q * 2.4);
    for (int i = 0; i < 9; i++) {
        float j = float(i), r = 12.0 + 30.0 * fract(j * 0.377);
        float2 c = k.R.xy + k.R.zw * float2(fract(sin(j * 12.98 + 1.0) * 437.5), fract(sin(j * 78.23 + 2.0) * 197.3));
        st += (1.0 - smoothstep(r - 4.0, r + 2.0, distance(q, c))) * (0.10 + 0.2 * fract(j * 0.71));
    }
    float bd = 0.15 + 0.07 * qzSpF(QZ_G k, float2(q.x * 0.3, q.y * 3.0)) - 0.05 * smoothstep(0.0, k.B.w, q.y - k.B.y) + 0.06;
    float l = mix(st * (1.0 - 0.4 * smoothstep(-40.0, 0.0, b)), bd, smoothstep(-1.0, 1.0, b));
    l += (1.0 - smoothstep(1.0, 3.5, abs(b - 12.0))) * 0.34;
    // 字的晕：四分之一大，四周各多 12 格
    float2 z = (q - 0.5 - k.In.xy) / 4.0 + 12.5;
    if (z.x > 0.5 && z.y > 0.5 && z.x < k.In.z / 4.0 + 23.5 && z.y < k.In.w / 4.0 + 23.5) { l += QZ_TEX((z + float2(0.0, u[25])) / k.atlas) * 0.42; }
    l = mix(l, 0.98, smoothstep(0.35, 0.65, m.r));
    float v = m.s + (qzSpF(QZ_G k, q * 2.2) - 0.5) * 7.0, ho = 1.0 - smoothstep(-1.5, 1.5, v);
    l = mix(l, 1.0, ho * (1.0 - m.a));
    l = mix(l, 1.0, (1.0 - smoothstep(1.0, 3.5, abs(v))) * (1.0 - qzSpHeal(k, q)));
    return l * (1.0 - 0.4 * smoothstep(0.32, 0.78, length((q - k.R.xy - k.R.zw * 0.5) / k.R.zw)));
}
static float4 qzSpPhoto(QZ_A float2 p, float3 cp) {
    QZSp k = qzSpLoad(QZ_G 0.0);
    float2 o = qzSpRip(QZ_G k, p), q = p + o * 9.0 + float2(0.0, (1.0 - k.I) * 60.0);
    float s = qzSpBox(q, k.R);
    float4 sh = float4(0.0, 0.0, 0.0, smoothstep(-34.0, 10.0, qzSpBox(q - float2(0.0, 10.0), k.R)) * 0.5);
    float inn = smoothstep(-1.0, 1.0, qzSpBox(q, k.R + float4(16.0, 16.0, -32.0, -32.0))), d0 = QZ_RUB(q).x;
    d0 = clamp(d0 + (qzSpF(QZ_G k, q * 1.1) - 0.5) * 0.5 * d0 * (1.0 - d0) * 2.0, 0.0, 1.0);
    float l = qzSpPrint(QZ_G k, q), sn = 1.0 - (1.0 - l) * smoothstep(l * 0.55, l * 0.55 + 0.45, d0 * 1.06);
    sn += (qzSpW(QZ_G k, q) - 0.5) * 0.10 * (1.0 - sn) * d0;
    sn = mix(sn, 0.25, qzSpRing(qzSpM(QZ_G k, q), 5.0, 0.0) * k.P * 0.6);
    float3 c = mix(cp * 0.035, cp, mix(1.0, sn, inn));
    c *= 0.97 + 0.05 * qzSpF(QZ_G k, q * 0.35 + float2(k.T * 3.0, k.T * 2.0));
    float sp = max(0.0, dot(o, float2(-0.55, -0.83)));
    c += sp * sp * 0.5 - max(0.0, -dot(o, float2(-0.55, -0.83))) * 0.10;
    return qzSpOver(sh, float4(c, 1.0) * smoothstep(-1.0, 1.0, s)) * k.I;
}

// ---- 灯管：通电 ----
static float4 qzSpNeon(QZ_A float2 p, float3 ca, float3 cp, float3 cz) {
    QZSp k = qzSpLoad(QZ_G 0.0);
    QZSm m = qzSpM(QZ_G k, p);
    float b = qzSpBox(p, k.B), he = qzSpHeal(k, p), li = QZ_LIT(p), wall = qzSpWall(k, p, 60.0, 168.0);
    float2 g = QZ_GLOW(p);
    float br = (0.5 + 0.5 * qzSpF(QZ_G k, p * 1.7)) * (1.0 - wall * 0.65) * (0.8 + 0.4 * qzSpF(QZ_G k, p * 0.3));
    // 灯牌的边框：对了以后才亮，先闪几下
    float fl = k.W < 0.62 ? 0.0 : (fract(sin(floor(k.T * 24.0) * 12.9) * 437.0) > 0.4 || k.W > 0.8 ? 1.0 : 0.15);
    float fp = clamp(1.0 - abs(b - 15.0) / 5.5, 0.0, 1.0), fg = (exp(-abs(b - 15.0) / 16.0) * 0.7 + exp(-abs(b - 15.0) / 70.0) * 0.35) * fl;
    float3 lt = ca * (g.x * 1.1 + g.y * 0.9) + cz * fg;
    float4 o = float4(lt * br * 0.75, clamp(max(g.y, fg) * 0.35, 0.0, 0.6));
    o = qzSpOver(float4(0.0, 0.0, 0.0, (wall * 0.22 + 0.05 * qzSpF(QZ_G k, p * 1.7)) * k.I), o);
    float3 c = cp * (0.86 + 0.3 * qzSpF(QZ_G k, float2(p.x * 0.25, p.y * 5.0)));
    c += lt * (0.16 + 0.5 * c);
    c += 0.11 * (1.0 - smoothstep(0.0, 2.5, abs(b - 2.0)));
    o = qzSpOver(float4(0.0, 0.0, 0.0, smoothstep(-34.0, 0.0, qzSpBox(p - float2(0.0, 12.0), k.B)) * 0.55 * k.I), o);
    float pr = m.r, jo = (1.0 - smoothstep(1.0, 3.0, abs(m.s))) * (1.0 - he);
    float e = qzSpM(QZ_G k, p - 1.6).r - qzSpM(QZ_G k, p + 1.6).r, tb = smoothstep(0.05, 0.28, pr);
    float3 gs = mix(c * 1.25 + 0.03, float3(0.40, 0.43, 0.48), 0.5 * pr) + max(0.0, -e) * 0.55 - max(0.0, e) * 0.12;
    c *= 1.0 - 0.35 * smoothstep(0.0, 0.5, qzSpM(QZ_G k, p - float2(3.0, 5.0)).r) * (1.0 - tb);
    c = mix(c, gs, tb); c = mix(c, float3(0.05, 0.05, 0.05), jo * tb * 0.8);
    float3 hot = mix(ca, float3(1.0, 1.0, 1.0), smoothstep(0.35, 0.95, pr) * 0.86);
    c = mix(c, hot, li * tb * (1.0 - jo * 0.7));
    c = mix(c, cz, qzSpRing(m, 4.0, 0.0) * k.P * 0.8);
    float3 f2 = mix(float3(0.30, 0.30, 0.30), mix(cz, float3(1.0, 1.0, 1.0), fp * 0.7), fl);
    c = mix(c, f2, smoothstep(0.05, 0.4, fp) * (0.55 + 0.45 * fl));
    // 有残字的缺口靠断掉的笔画看出来，和原型一样；字体里没有这个字、一笔都不露的，才用一圈虚虚的边
    c = mix(c, cz, (1.0 - smoothstep(0.8, 2.6, abs(m.s))) * (1.0 - step(0.5, m.a)) * (1.0 - m.h) * u[30]);
    return qzSpOver(o, float4(c, 1.0) * smoothstep(-1.0, 1.0, b) * k.I);
}

// ---- 入口：给 colorEffect 用。at 是画面里的坐标（点） ----
[[ stitchable ]] half4 qz_spell_survival(float2 at, half4 color, QZ_IN, half4 ck, half4 ca, half4 cp, half4 cz) {
    return half4(qzSpStone(u, (device const uchar *)raw, t, at * 2.0, float3(ck.rgb), float3(ca.rgb)));
}
[[ stitchable ]] half4 qz_spell_paper(float2 at, half4 color, QZ_IN, half4 ck, half4 ca, half4 cp, half4 cz) {
    return half4(qzSpPaper(u, (device const uchar *)raw, t, at * 2.0, float3(ck.rgb), float3(cp.rgb)));
}
[[ stitchable ]] half4 qz_spell_stardust(float2 at, half4 color, QZ_IN, half4 ck, half4 ca, half4 cp, half4 cz) {
    return half4(qzSpPhoto(u, (device const uchar *)raw, t, at * 2.0, float3(cp.rgb)));
}
[[ stitchable ]] half4 qz_spell_cyber(float2 at, half4 color, QZ_IN, half4 ck, half4 ca, half4 cp, half4 cz) {
    return half4(qzSpNeon(u, (device const uchar *)raw, t, at * 2.0, float3(ca.rgb), float3(cp.rgb), float3(cz.rgb)));
}
