#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// 分类的四种材料，照 kinds/sorting/kind.js 的 COM、FSH 翻过来。坐标 q 是画布里的点乘二，和原型一样。
// 原型把「到线多远」先算成一张图；这里直接从线上的点算：线从上往下（分条图是从左往右）不回头，二分找到附近那几段就够。
// 字的那一层是黑底白字：类名在 heads 以上，句子在下面，句子各自左右挪。进出都是预乘的颜色。

struct QZSortingEnv {
    float look, time, intro, across, front, lit, win, gold, dot, reach, gap, bands, lines, light, stretch, heads;
    float4 box, apart;
    float2 tip;
};

static QZSortingEnv qz_sorting_env(device const float *data, float2 info) {
    QZSortingEnv e;
    e.look = data[0]; e.time = data[1]; e.intro = data[2]; e.across = data[3];
    e.box = float4(data[4], data[5], data[6], data[7]);
    e.apart = float4(data[8], data[9], data[10], data[11]);
    e.front = data[12]; e.lit = data[13]; e.win = data[14]; e.gold = data[15];
    e.dot = data[16]; e.reach = data[17]; e.gap = data[18];
    e.tip = float2(data[19], data[20]);
    e.bands = data[21]; e.lines = data[22];
    e.light = info.x; e.stretch = data[0] == 1.0 ? 0.09 : 0.0; e.heads = info.y;
    return e;
}

static float qz_sorting_f(texture2d<half> noise, float2 q) {
    constexpr sampler s(coord::normalized, address::repeat, filter::linear);
    return float(noise.sample(s, q / 512.0).r);
}
static float qz_sorting_w(float2 q) {
    float2 p = fract(floor(q) * float2(0.1231, 0.4562));
    p += dot(p, p + 45.32);
    return fract((p.x + 0.37) * (p.y + 0.71) * 91.17);
}
static float qz_sorting_box(float4 r, float2 q) {
    float2 a = q - r.xy, b = r.xy + r.zw - q;
    return min(min(a.x, a.y), min(b.x, b.y));
}
static float4 qz_sorting_over(float4 a, float4 b) { return b + a * (1.0 - b.a); }
static float qz_sorting_vein(texture2d<half> noise, float2 q, float k) { return 1.0 - smoothstep(0.0, k, abs(qz_sorting_f(noise, q) - 0.5)); }
static float qz_sorting_open(float front, float y) { return smoothstep(0.0, 240.0, front - y); }

/// 字：x 是句子，y 是类名，z 是这一句拽得多紧。
static float3 qz_sorting_text(SwiftUI::Layer layer, device const float *data, QZSortingEnv e, float2 q) {
    float o = 0.0, h = 0.0;
    for (int i = 0; i < int(e.bands); i++) {
        int k = 32 + i * 4;
        if (q.y > data[k] && q.y < data[k + 1]) { o = data[k + 2]; h = data[k + 3]; }
    }
    float mid = e.box.x + e.box.z * 0.5;
    if (q.y < e.heads) { return float3(0.0, float(layer.sample(q * 0.5).r), h); }
    float2 at = float2(mid + (q.x - o - mid) / (1.0 + e.stretch * h), q.y);
    return float3(float(layer.sample(at * 0.5).r), 0.0, h);
}

/// 离线多远、湿到什么程度。x 有正负：负的在左（上），正的在右（下），32 以外一律 90。
static float2 qz_sorting_near(device const float *data, QZSortingEnv e, float2 q) {
    bool across = e.across > 0.5;
    float2 c = across ? q.yx : q;
    float best = 1e6, wet = 0.0, reach = e.look == 1.0 ? 44.0 : 32.0, side = -1.0;
    for (int l = 0; l < int(e.lines); l++) {
        int from = 64 + int(data[24 + l * 2]) * 4, n = int(data[25 + l * 2]);
        if (n < 2) { continue; }
        int u = across ? 0 : 1, v = 1 - u, low = 0, high = n - 1;
        // 第一个走到 c.y - reach 的点
        for (int s = 0; s < 9; s++) {
            if (low >= high) { break; }
            int m = (low + high) / 2;
            if (data[from + m * 4 + u] < c.y - reach) { low = m + 1; } else { high = m; }
        }
        float cross = 1e6;
        if (c.y > data[from + (n - 1) * 4 + u]) { cross = across ? 1e6 : data[from + (n - 1) * 4 + v]; }
        for (int i = max(1, low); i < n; i++) {
            int k = from + i * 4;
            float2 a = float2(data[k - 4 + v], data[k - 4 + u]), b = float2(data[k + v], data[k + u]);
            if (a.y > c.y + reach) { break; }
            float2 ab = b - a, ac = c - a;
            float t = saturate(dot(ac, ab) / max(dot(ab, ab), 1e-4)), d = length(ac - ab * t);
            best = min(best, d);
            if (e.look == 1.0) {
                float wd = 9.0 + 17.0 * (1.0 - exp(-min(data[k - 2], data[k + 2]) * 1.5));
                if (d < wd + 17.0) { wet = max(wet, min(1.0, 1.0 - (d - wd + 17.0) / 34.0)); }
            }
            if ((a.y <= c.y) != (b.y <= c.y)) { cross = a.x + ab.x * (c.y - a.y) / ab.y; }
        }
        if (cross < c.x) { side = -side; }
    }
    return float2(best > 31.0 ? side * 90.0 : side * best, wet);
}

/// 离线多远（最多 400）、最近的地方是线的几成。边上被纸纹推歪一点；三段并一段，够用。
static float2 qz_sorting_far(device const float *data, QZSortingEnv e, texture2d<half> noise, float2 p) {
    float2 q = p + (float2(qz_sorting_f(noise, p * 0.9), qz_sorting_f(noise, p * 0.9 + 99.0)) - 0.5) * 56.0;
    float best = 1e12, along = 0.0;
    for (int l = 0; l < int(e.lines); l++) {
        int from = 64 + int(data[24 + l * 2]) * 4, n = int(data[25 + l * 2]);
        for (int i = 0; i + 1 < n; i += 3) {
            int j = min(i + 3, n - 1), a = from + i * 4, b = from + j * 4;
            float2 o = float2(data[a], data[a + 1]), ab = float2(data[b], data[b + 1]) - o, ac = q - o;
            float t = saturate(dot(ac, ab) / max(dot(ab, ab), 1e-4));
            float2 r = ac - ab * t;
            float d = dot(r, r);
            if (d < best) { best = d; along = mix(data[a + 3], data[b + 3], t); }
        }
    }
    return float2(min(400.0, sqrt(best)), along);
}

static float qz_sorting_jam(device const float *data, QZSortingEnv e, texture2d<half> noise, float2 q) {
    float h = 0.0, n = (qz_sorting_f(noise, q * 0.8) - 0.5) * 50.0;
    for (int i = 0; i < int(e.bands); i++) {
        int k = 32 + i * 4;
        if (data[k + 3] <= 0.0) { continue; }
        h = max(h, data[k + 3] * (1.0 - smoothstep(0.0, 54.0, abs(q.y - (data[k] + data[k + 1]) * 0.5) - (data[k + 1] - data[k]) * 0.35 + n)));
    }
    return h;
}

// 纸本：水把纸泡软，一撕就开，毛边，洇色

static float qz_sorting_fray(texture2d<half> noise, float2 q) { return (qz_sorting_f(noise, q * 2.6) - 0.5) * 11.0 + (qz_sorting_f(noise, q * 0.8 + 40.0) - 0.5) * 16.0; }

static float4 qz_sorting_sheet(SwiftUI::Layer layer, device const float *data, QZSortingEnv e, texture2d<half> noise, float2 q, float right, float o, float m, float3 cp, float3 ck, float3 ct) {
    float n = qz_sorting_f(noise, q * 0.9), n2 = qz_sorting_f(noise, q * 3.7), s = qz_sorting_box(e.box, q) + (n - 0.5) * 18.0 + (n2 - 0.5) * 7.0;
    if (s <= 0.0) { return float4(0.0); }
    float3 hi = mix(cp, float3(1.0), e.light > 0.5 ? 0.8 : 0.24);
    float3 c = cp * (1.0 + (qz_sorting_f(noise, q * 0.5) - 0.5) * 0.08 + (qz_sorting_f(noise, float2(q.x * 0.35, q.y * 1.9)) - 0.5) * 0.05);
    c = mix(c, hi, (1.0 - smoothstep(0.0, 10.0, s)) * 0.85);
    float3 t = qz_sorting_text(layer, data, e, q);
    if (right > 0.0 && o > 0.0) {
        float d = qz_sorting_far(data, e, noise, q).x;
        float wa = smoothstep(-20.0, 70.0, o * e.reach - d + (n - 0.5) * 150.0) * smoothstep(0.0, 0.12, o), rim = wa * (1.0 - wa) * 4.0;
        c = mix(c, c * ct, wa * (0.86 + 0.3 * (qz_sorting_f(noise, q * 0.4) - 0.5)));
        c = mix(c, c * ct, rim * 0.35);
    }
    float g = smoothstep(0.28, 0.66, max(t.x, t.y) + (n2 - 0.5) * 0.4);
    c = mix(c, ck, g * (0.86 + 0.2 * qz_sorting_f(noise, q * 1.7)));
    float mm = m + (n - 0.5) * 0.9 * m + (n2 - 0.5) * 0.34 * m;
    float wt = smoothstep(0.32, 0.6, mm) * (1.0 - o), rm = smoothstep(0.2, 0.36, mm) * (1.0 - smoothstep(0.36, 0.62, mm)) * (1.0 - o);
    float3 wc = e.light > 0.5 ? float3(0.80, 0.845, 0.865) : float3(1.32, 1.34, 1.38);
    c = mix(c, c * wc * (0.95 + 0.1 * qz_sorting_f(noise, q * 1.3 + 60.0)), wt * (0.72 + 0.3 * qz_sorting_f(noise, q * 0.6)));
    c = mix(c, c * wc * wc, rm * 0.6);
    float h = qz_sorting_jam(data, e, noise, q);
    c *= 1.0 + h * 0.13 * sin(q.y * 0.24 + qz_sorting_f(noise, q * float2(0.35, 0.7)) * 13.0) * smoothstep(0.2, 0.8, qz_sorting_f(noise, q * float2(0.3, 1.2) + 17.0));
    return float4(c, smoothstep(0.0, 1.6, s));
}

static float4 qz_sorting_paper(SwiftUI::Layer layer, device const float *data, QZSortingEnv e, texture2d<half> noise, float2 p, float3 cp, float3 ck, float3 ct) {
    float o = qz_sorting_open(e.front, p.y), n = qz_sorting_f(noise, p * 0.9);
    float2 dl = float2(e.apart.x, 0.0) * o, dr = float2(e.apart.y, 0.0) * o;
    float4 c = float4(0.0, 0.0, 0.0, smoothstep(-30.0, 14.0, qz_sorting_box(e.box, p - float2(0.0, 9.0)) + (n - 0.5) * 18.0) * 0.3);
    float k = smoothstep(0.0, 0.05, o);
    if (o < 0.002) {
        float4 a = qz_sorting_sheet(layer, data, e, noise, p, -1.0, 0.0, qz_sorting_near(data, e, p).y, cp, ck, ct);
        c = qz_sorting_over(c, float4(a.rgb, 1.0) * a.a);
    } else {
        float2 ql = p - dl, qr = p - dr, nl = qz_sorting_near(data, e, ql), nr = qz_sorting_near(data, e, qr);
        float sl = nl.x + qz_sorting_fray(noise, ql) * k + e.gap, sr = nr.x + qz_sorting_fray(noise, qr) * k - e.gap;
        float3 hi = mix(cp, float3(1.0), e.light > 0.5 ? 0.9 : 0.42);
        float al = 1.0 - smoothstep(-1.0, 1.0, sl), ar = smoothstep(-1.0, 1.0, sr);
        float4 a = float4(0.0), b = float4(0.0);
        if (al > 0.0) {
            a = qz_sorting_sheet(layer, data, e, noise, ql, -1.0, o, nl.y, cp, ck, ct);
            float ka = 5.0 + 13.0 * qz_sorting_f(noise, ql * 1.3 + 9.0);
            a = float4(mix(a.rgb, hi * (0.95 + 0.1 * qz_sorting_f(noise, ql * 6.0)), (1.0 - smoothstep(ka - 3.0, ka + 2.0, -sl)) * k), a.a);
        }
        if (ar > 0.0) {
            b = qz_sorting_sheet(layer, data, e, noise, qr, 1.0, o, nr.y, cp, ck, ct);
            float kb = 3.0 + 7.0 * qz_sorting_f(noise, qr * 1.3);
            b = float4(mix(b.rgb, hi * (0.95 + 0.1 * qz_sorting_f(noise, qr * 6.0)), (1.0 - smoothstep(kb - 3.0, kb + 2.0, sr)) * k), b.a);
        }
        c.a *= 1.0 - k * (1.0 - max(al, ar)) * 0.55;
        float gd = min(max(sl, 0.0), max(-sr, 0.0));
        float2 fq = float2(p.x * 0.42 + qz_sorting_f(noise, p * 0.6) * 30.0, p.y * 3.1 + qz_sorting_f(noise, p * 0.5) * 22.0);
        float jam = qz_sorting_jam(data, e, noise, p + float2(0.0, 70.0));
        float fb = smoothstep(0.6, 0.72, qz_sorting_f(noise, fq)) * (1.0 - smoothstep(3.0, 13.0 + 30.0 * (1.0 - smoothstep(0.0, 0.4, o)) + 40.0 * jam, gd));
        c = qz_sorting_over(c, float4(hi, 1.0) * fb * 0.8 * step(0.0, qz_sorting_box(e.box, p)));
        c = qz_sorting_over(c, float4(a.rgb, 1.0) * a.a * al);
        c = qz_sorting_over(c, float4(b.rgb, 1.0) * b.a * ar);
    }
    float td = length(p - e.tip);
    if (e.dot > 0.0) { c = mix(c, float4(mix(c.rgb, ck, 0.16), c.a), 1.0 - smoothstep(e.dot * 0.6, e.dot, td + (n - 0.5) * 8.0)); }
    return c;
}

// 末世：石板上刻一道，掰开，漆灌进缝里

static float qz_sorting_chip(texture2d<half> noise, float2 q) { return (abs(qz_sorting_f(noise, q * 0.55) - 0.5) - 0.12) * 34.0 + (qz_sorting_f(noise, q * 1.9) - 0.5) * 9.0; }

static float4 qz_sorting_slab(SwiftUI::Layer layer, device const float *data, QZSortingEnv e, texture2d<half> noise, float2 q, float3 cp, float3 ck, float3 ca) {
    float s = qz_sorting_box(e.box, q) + (abs(qz_sorting_f(noise, q * 0.6 + 90.0) - 0.5) - 0.1) * 22.0 + (qz_sorting_f(noise, q * 2.1) - 0.5) * 8.0;
    if (s <= 0.0) { return float4(0.0); }
    float n = qz_sorting_f(noise, q * 5.3), n1 = qz_sorting_f(noise, q * 0.7), qt = e.light > 0.5 ? 0.55 : 1.0;
    float3 c = cp * (0.94 - 0.1 * qt + (0.2 * n1 + 0.24 * (n - 0.5) + 0.14 * (qz_sorting_w(q) - 0.5)) * qt);
    float2 q2 = q + 2.0;
    float pf = qz_sorting_f(noise, q * 6.1 + 70.0) * 0.6 + qz_sorting_f(noise, q * 2.3 + 20.0) * 0.4, pit = smoothstep(0.70, 0.80, pf);
    c *= 1.0 - pit * 0.26 * qt;
    c += cp * 0.16 * (smoothstep(0.70, 0.80, qz_sorting_f(noise, q2 * 6.1 + 70.0) * 0.6 + qz_sorting_f(noise, q2 * 2.3 + 20.0) * 0.4) - pit);
    float3 t = qz_sorting_text(layer, data, e, q);
    float tt = max(t.x, t.y), t2 = qz_sorting_text(layer, data, e, q + float2(1.6, 2.0)).x, t3 = qz_sorting_text(layer, data, e, q - float2(1.6, 2.0)).x;
    c += (e.light > 0.5 ? 0.5 : 0.2) * max(0.0, t2 - tt) * float3(1.0);
    c *= 1.0 - 0.4 * max(0.0, t3 - tt);
    float g = smoothstep(0.3, 0.6, tt + (n - 0.5) * 0.22) * (1.0 - pit * 0.35);
    c = mix(c, ck, g * 0.95);
    float h = qz_sorting_jam(data, e, noise, q);
    float cr = max(qz_sorting_vein(noise, q * 0.42 + float2(11.0, 3.0), 0.045), qz_sorting_vein(noise, q * 1.05 + float2(70.0, 31.0), 0.045) * 0.8) * smoothstep(0.1, 0.6, h);
    c = mix(c, mix(cp * 0.25, ca, e.gold), cr * 0.9);
    c += (1.0 - smoothstep(0.0, 5.0, s)) * 0.12;
    return float4(c, smoothstep(0.0, 1.4, s));
}

static float4 qz_sorting_stone(SwiftUI::Layer layer, device const float *data, QZSortingEnv e, texture2d<half> noise, float2 p, float3 cp, float3 ck, float3 ca) {
    float o = qz_sorting_open(e.front, p.y), k = smoothstep(0.0, 0.03, o);
    float2 dl = float2(e.apart.x, e.apart.z) * o, dr = float2(e.apart.y, e.apart.w) * o;
    float4 c = float4(0.0, 0.0, 0.0, smoothstep(-22.0, 8.0, qz_sorting_box(e.box, p - float2(0.0, 8.0))) * 0.42);
    if (o < 0.002) {
        float4 a = qz_sorting_slab(layer, data, e, noise, p, cp, ck, ca);
        float s0 = qz_sorting_near(data, e, p).x, j = abs(s0) + (qz_sorting_f(noise, p * 3.1) - 0.5) * 7.0, gr = qz_sorting_w(p);
        float sco = 1.0 - smoothstep(2.4, 5.0, j);
        float3 r = mix(a.rgb, mix(cp * 0.35, ck, 0.92), sco * (0.65 + 0.35 * step(0.25, gr)));
        r = mix(r, ck, step(0.93 - 0.17 * exp(-abs(s0) / 9.0), gr) * step(abs(s0), 26.0) * 0.7);
        c = qz_sorting_over(c, float4(r, 1.0) * a.a);
    } else {
        float2 ql = p - dl, qr = p - dr;
        float sl = qz_sorting_near(data, e, ql).x + qz_sorting_chip(noise, ql) * k + e.gap, sr = qz_sorting_near(data, e, qr).x + qz_sorting_chip(noise, qr) * k - e.gap;
        float al = 1.0 - smoothstep(-1.0, 1.0, sl), ar = smoothstep(-1.0, 1.0, sr);
        float4 a = float4(0.0), b = float4(0.0);
        if (al > 0.0) { a = qz_sorting_slab(layer, data, e, noise, ql, cp, ck, ca); }
        if (ar > 0.0) { b = qz_sorting_slab(layer, data, e, noise, qr, cp, ck, ca); }
        float3 ac = mix(a.rgb, mix(cp, float3(1.0), 0.4), (1.0 - smoothstep(1.5, 5.0, -sl)) * 0.55 * (1.0 - e.gold));
        float3 bc = b.rgb * (1.0 - (1.0 - smoothstep(1.5, 8.0, sr)) * 0.4 * (1.0 - e.gold));
        float inside = smoothstep(-3.0, 3.0, qz_sorting_box(e.box, p));
        c = qz_sorting_over(c, float4(0.0, 0.0, 0.0, 0.62) * inside * (1.0 - max(al, ar)));
        c = qz_sorting_over(c, float4(ac, 1.0) * a.a * al);
        c = qz_sorting_over(c, float4(bc * 0.97, 1.0) * b.a * ar);
        if (e.gold > 0.0) {
            float down = e.gold * (e.box.w + 260.0) - (p.y - e.box.y);
            float pour = smoothstep(0.0, 50.0, down + (qz_sorting_f(noise, p * 0.6) - 0.5) * 70.0) * inside;
            float3 au = ca * (0.72 + 0.55 * qz_sorting_f(noise, p * float2(0.9, 0.5) + float2(0.0, 30.0))) + 0.35 * pow(qz_sorting_f(noise, p * 1.4 + 12.0), 4.0);
            au += 0.5 * exp(-abs(down - 30.0) / 24.0) * step(e.gold, 0.999);
            float ga = pour * (1.0 - smoothstep(-1.0, 2.2, max(-sl, sr)));
            ga = max(ga, pour * (1.0 - al) * (1.0 - ar));
            ga = max(ga, pour * (1.0 - smoothstep(2.2, 4.4, min(abs(sl), abs(sr)) + (qz_sorting_f(noise, p * 1.1) - 0.5) * 3.5)));
            c = qz_sorting_over(c, float4(au, 1.0) * ga);
        }
    }
    if (e.dot > 0.0) {
        float td = length(p - e.tip) + (qz_sorting_f(noise, p * 1.3) - 0.5) * 12.0;
        c = float4(mix(c.rgb, ck, (1.0 - smoothstep(e.dot - 3.0, e.dot, td)) * (0.6 + 0.4 * step(0.3, qz_sorting_w(p))) * 0.85), c.a);
    }
    return c;
}

// 星尘：药水从线那里漫开，一半正片一半负片

static float qz_sorting_image(QZSortingEnv e, texture2d<half> noise, float2 q) {
    float a = 0.32 * qz_sorting_f(noise, q * 0.22) + 0.2 * smoothstep(0.0, e.box.w, q.y - e.box.y);
    for (int i = 0; i < 11; i++) {
        float k = float(i);
        float2 c = e.box.xy + e.box.zw * float2(fract(sin(k * 12.98 + 1.0) * 437.5), fract(sin(k * 78.23 + 2.0) * 197.3));
        float r = 26.0 + 74.0 * fract(k * 0.377);
        a += (1.0 - smoothstep(r - 5.0, r + 3.0, distance(q, c))) * (0.12 + 0.24 * fract(k * 0.71));
    }
    return min(a, 1.0);
}

static float4 qz_sorting_photo(SwiftUI::Layer layer, device const float *data, QZSortingEnv e, texture2d<half> noise, float2 p, float3 cp) {
    float2 dv = p - e.tip;
    float r = length(dv) + 0.01, rp = e.dot * 0.02 * sin(r * 0.12 - e.time * 7.0) * exp(-r / 90.0);
    float2 q = p + dv / r * rp * 3.0;
    float s = qz_sorting_box(e.box, q);
    float4 sh = float4(0.0, 0.0, 0.0, smoothstep(-34.0, 10.0, qz_sorting_box(e.box, p - float2(0.0, 10.0))) * 0.5);
    if (s <= -1.0) { return sh; }
    float n = qz_sorting_f(noise, q * 0.9), n2 = qz_sorting_f(noise, q * 2.6), o = qz_sorting_open(e.front, q.y);
    float x = qz_sorting_near(data, e, q).x + (qz_sorting_f(noise, q * 1.4) - 0.5) * 5.0;
    float away = o > 0.0 ? qz_sorting_far(data, e, noise, q).x : 400.0;
    float3 t = qz_sorting_text(layer, data, e, q);
    float tt = smoothstep(0.2, 0.7, max(t.x, t.y)), inn = smoothstep(-1.0, 1.0, s - 14.0), h = qz_sorting_jam(data, e, noise, q), ph = qz_sorting_image(e, noise, q);
    float l0 = mix(0.07 + 0.13 * ph * n + 0.04 * n2, 0.82, tt);
    float dv0 = smoothstep(-10.0, 80.0, o * e.reach - away + (n - 0.5) * 120.0 + (n2 - 0.5) * 26.0) * smoothstep(0.0, 0.09, o), tr = 1.0 - smoothstep(9.5, 11.5, abs(x));
    dv0 *= 1.0 - smoothstep(0.0, 0.5, h) * (0.75 + 0.25 * qz_sorting_f(noise, q * 0.5 + e.time * 9.0));
    float la = mix(0.985 - 0.27 * ph - 0.03 * n, 0.03, tt), lb = mix(0.02 + 0.27 * ph, 0.985, tt), sd = smoothstep(-1.2, 1.2, x), l = mix(la, lb, sd);
    l = mix(l, 0.02, smoothstep(0.0, 2.0, x) * (1.0 - smoothstep(9.0, 16.0, x)) * 0.8 * (1.0 - tt));
    float lt = mix(0.95, 0.02, sd) + 0.5 * smoothstep(8.0, 10.0, x), lm = mix(l0, l, dv0);
    lm = mix(lm, lt, tr * (1.0 - dv0));
    lm += dv0 * (1.0 - dv0) * 0.5 * (0.5 - l);
    float fg = 0.44 + 0.34 * (qz_sorting_f(noise, q * 0.7 + float2(e.time * 14.0, e.time * 5.0)) - 0.5);
    lm = mix(lm, mix(fg, 0.8, tt * 0.8), smoothstep(0.0, 0.9, h) * 0.85);
    lm += (qz_sorting_w(q) - 0.5) * 0.09 * (1.0 - abs(lm - 0.5));
    float3 c = mix(cp, cp * lm + float3(0.012), inn);
    if (e.dot > 0.0) {
        float sp = (1.0 - smoothstep(e.dot - 2.5, e.dot, r)) * smoothstep(e.dot - 9.0, e.dot - 2.0, r);
        c += sp * 0.75 * inn;
        c += (1.0 - smoothstep(e.dot * 0.2, e.dot, r)) * 0.10 * inn;
        c += cos(r * 0.12 - e.time * 7.0) * exp(-r / 90.0) * e.dot * 0.0035 * inn;
    }
    return qz_sorting_over(sh, float4(saturate(c), 1.0) * smoothstep(-1.0, 1.0, s));
}

// 城市：墙上一根灯管，通电以后左右两种颜色

static float qz_sorting_on(float lit, float s) { return smoothstep(-0.004, 0.02, lit - s); }

static float4 qz_sorting_wall(SwiftUI::Layer layer, device const float *data, QZSortingEnv e, texture2d<half> noise, float2 p, float3 cp, float3 ca, float3 cb) {
    float s = qz_sorting_box(e.box, p);
    float4 sh = float4(0.0, 0.0, 0.0, smoothstep(-34.0, 0.0, qz_sorting_box(e.box, p - float2(0.0, 12.0))) * 0.5);
    if (s <= -1.0) { return sh; }
    float n = qz_sorting_f(noise, p * 1.7), x = qz_sorting_near(data, e, p).x, h = qz_sorting_jam(data, e, noise, p);
    float2 fr = qz_sorting_far(data, e, noise, p);
    float3 t = qz_sorting_text(layer, data, e, p);
    float2 b = float2(p.x - e.box.x, p.y - e.box.y) / float2(92.0, 34.0);
    b.x += (floor(b.y) - 2.0 * floor(floor(b.y) * 0.5)) * 0.5;
    float2 bf = fract(b);
    float mo = min(min(bf.x, 1.0 - bf.x) * 92.0, min(bf.y, 1.0 - bf.y) * 34.0), br = qz_sorting_f(noise, floor(b) * float2(37.0, 91.0));
    float3 al = cp * (0.8 + 0.5 * br + 0.35 * (n - 0.5) + 0.12 * (qz_sorting_w(p) - 0.5));
    al = mix(cp * 0.45, al, smoothstep(1.0, 3.0, mo + (n - 0.5) * 2.0));
    float fk = fract(sin(floor(e.time * 26.0) * 12.9) * 437.0), bl = 1.0 - smoothstep(-30.0, 60.0, p.y - e.front + (qz_sorting_f(noise, p * 0.7) - 0.5) * 70.0);
    float on = qz_sorting_on(e.lit, fr.y), power = on * bl, hd = exp(-abs(e.lit - fr.y) * 26.0) * step(0.0001, e.lit) * (1.0 - e.win);
    power *= 1.0 - h * step(0.38, fk);
    power *= mix(1.0, 0.72 + 0.28 * step(0.25, fk), hd);
    float fa = exp(-fr.x / 46.0) * 0.75 + exp(-fr.x / 190.0) * 0.62;
    float3 ne = mix(ca, cb, smoothstep(-3.0, 3.0, x));
    float te = smoothstep(0.2, 0.7, max(t.x, t.y)) * (0.9 + 0.16 * (n - 0.5));
    float3 pa = mix(al, float3(0.86, 0.88, 0.9), te), c = pa * (float3(0.72 + 0.16 * te) + ne * power * fa * 1.9);
    c += ne * power * fa * 0.13;
    c += te * power * fa * ne * 0.16;
    float ax = abs(x), rr = 6.5, pr = clamp(1.0 - ax / rr, 0.0, 1.0), tb = 1.0 - smoothstep(rr - 1.0, rr + 0.6, ax);
    c *= 1.0 - 0.5 * (1.0 - smoothstep(rr, rr + 10.0, abs(x - 5.0))) * (1.0 - power);
    float3 gs = mix(float3(0.15, 0.17, 0.21), float3(0.42, 0.46, 0.52), pr) + 0.5 * (1.0 - smoothstep(0.0, 1.6, abs(x + 2.4)));
    float3 hot = mix(ne * 1.1, float3(1.0), smoothstep(0.2, 0.8, pr) * 0.92);
    c = mix(c, mix(gs, hot, on * (1.0 - h * step(0.38, fk))), tb);
    if (h > 0.0) { c += qz_sorting_vein(noise, p * 1.15 + floor(e.time * 18.0) * float2(37.0, 51.0), 0.022) * h * step(0.3, fk) * (1.0 - smoothstep(20.0, 120.0, fr.x)) * float3(0.75, 0.88, 1.0) * 1.6; }
    if (e.dot > 0.0) {
        float td = length(p - e.tip);
        c = mix(c, float3(0.09, 0.10, 0.13), 1.0 - smoothstep(e.dot - 1.0, e.dot + 1.0, td));
        c += ne * (1.0 - smoothstep(0.0, 2.2, abs(td - e.dot * 0.62))) * 0.9;
        c += (1.0 - smoothstep(e.dot * 0.1, e.dot * 0.4, td)) * float3(1.0) * 0.9;
    }
    c += (1.0 - smoothstep(0.0, 2.0, abs(s - 3.0))) * 0.07;
    return qz_sorting_over(sh, float4(saturate(c), 1.0) * smoothstep(-1.0, 1.0, s));
}

/// 整张。info：浅底吗、类名到哪（乘二）、洇的颜色亮几倍。data 的排法见 SortingPicture.swift 的 packed()。
[[ stitchable ]] half4 qz_sorting_draw(float2 position, SwiftUI::Layer layer, float3 info, half4 sheet, half4 ink, half4 warm, half4 cool, half4 wash,
                                       device const float *data, int count, texture2d<half> noise) {
    if (count < 64) { return half4(0.0h); }
    QZSortingEnv e = qz_sorting_env(data, info.xy);
    float2 p = position * 2.0;
    float3 cp = float3(sheet.rgb), ck = float3(ink.rgb), ca = float3(warm.rgb), cb = float3(cool.rgb);
    float4 c;
    if (e.look == 1.0) { c = qz_sorting_paper(layer, data, e, noise, p, cp, ck, float3(wash.rgb) * info.z); }
    else if (e.look == 2.0) { c = qz_sorting_stone(layer, data, e, noise, p, cp, ck, ca); }
    else if (e.look == 3.0) { c = qz_sorting_wall(layer, data, e, noise, p, cp, ca, cb); }
    else { c = qz_sorting_photo(layer, data, e, noise, p, cp); }
    c.a = saturate(c.a);
    return half4(float4(clamp(c.rgb, float3(0.0), float3(c.a)), c.a) * e.intro);
}
