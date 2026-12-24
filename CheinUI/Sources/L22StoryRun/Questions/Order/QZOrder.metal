#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// 排序的四种材料，照 kinds/order/kind.js 的 ptex()、dev()、whole()、mask() 翻过来。
// look：0 星尘 1 纸本 2 末世 3 城市。原型按两倍像素取噪声，这里先把点乘二。进出都是预乘的颜色。

static float qz_order_soft(texture2d<half> noise, float2 q) {
    constexpr sampler s(coord::normalized, address::repeat, filter::nearest);
    return float(noise.sample(s, (floor(q) + 0.5) / 512.0).r);
}
static float qz_order_smooth(texture2d<half> noise, float2 q) {
    constexpr sampler s(coord::normalized, address::repeat, filter::linear);
    return float(noise.sample(s, (q + 0.5) / 512.0).r);
}
static float qz_order_white(float2 q) {
    float2 p = fract(floor(q) * float2(0.1231, 0.4562));
    p += dot(p, p + 45.32);
    return fract((p.x + 0.37) * (p.y + 0.71) * 91.17);
}
static float qz_order_ramp(float a, float b, float x) { float t = saturate((x - a) / (b - a)); return t * t * (3.0 - 2.0 * t); }
static float qz_order_along(texture2d<half> noise, float x, float r) {
    float f = floor(x), t = x - f;
    t = t * t * (3.0 - 2.0 * t);
    return mix(qz_order_soft(noise, float2(f, r)), qz_order_soft(noise, float2(f + 1.0, r)), t);
}
static float qz_order_edge(texture2d<half> noise, float x, int look) {
    if (look == 1) { return (qz_order_along(noise, x * 0.32, 40.0) - 0.5) * 11.0 + (qz_order_along(noise, x * 1.6, 91.0) - 0.5) * 3.2; }
    if (look == 2) {
        float q = x / 13.0, a = floor(q), t = q - a;
        return mix(qz_order_soft(noise, float2(a * 7.0, 140.0)), qz_order_soft(noise, float2(a * 7.0 + 7.0, 140.0)), t) * 13.0 - 6.5
            + (qz_order_along(noise, x * 1.3, 210.0) - 0.5) * 1.8;
    }
    return 0.0;
}

/// 一条（一整张）的底纹。info：look、第几条（题面的次序，不是答案的）、这张多高、是不是整张；size：多宽、相纸多白。
[[ stitchable ]] half4 qz_order_sheet(float2 p, half4 color, float4 info, float2 size, texture2d<half> noise) {
    if (color.a <= 0.0h) { return color; }
    int look = int(info.x + 0.5);
    float x = floor((p.x - 10.0) * 2.0), y = floor(p.y * 2.0), a = info.y * 131.0 + 17.0, b = info.y * 57.0 + 9.0;
    float3 c = float3(color.rgb);
    float alpha = float(color.a);
    if (look == 0 && info.w > 0.5) {
        // 显完影的整张：黑底，留一圈相纸边
        float2 q = p - 10.0;
        float n = qz_order_soft(noise, float2(x * 0.4 + 30.0, y * 0.4)), v = 0.05 + n * 0.1;
        if (q.x < 6.0 || q.y < 6.0 || q.x > size.x - 6.0 || q.y > info.z - 6.0) { v = size.y; }
        v = saturate(v + (qz_order_white(float2(x, y)) - 0.5) * 0.09 * (1.0 - abs(v - 0.5)));
        return half4(half3(float3(v, v, v * 0.985) * alpha), color.a);
    }
    float n = qz_order_soft(noise, float2(x * 0.22 + a, y * 0.22 + b)), f = qz_order_white(float2(x + a, y + b)), v = 0.0, k = 0.0;
    if (look == 1) {
        float fiber = qz_order_soft(noise, float2(x * 0.5 + a, y * 3.1 + b));
        v = n > 0.5 ? 1.0 : 0.235;
        k = abs(n - 0.5) * 0.07 + (fiber > 0.86 ? 0.02 : 0.0);
        if (f > 0.994) { v = 0.353; k = 0.2; }
    } else if (look == 2) {
        float g = qz_order_soft(noise, float2(x * 6.3 + a, y * 6.3 + b));
        float ch = qz_order_soft(noise, float2((x + y * 0.55) * 0.5 + a, (y - x * 0.55) * 7.0 + b));
        float w = (g - 0.5) * 0.17 + (n - 0.5) * 0.1 + (f - 0.5) * 0.12 + (ch > 0.8 ? -(ch - 0.8) * 0.5 : 0.0);
        v = w > 0.0 ? 1.0 : 0.0;
        k = abs(w);
    } else if (look == 0) {
        v = f > 0.5 ? 1.0 : 0.0;
        k = abs(f - 0.5) * 0.13 + (n < 0.5 ? (0.5 - n) * 0.1 : 0.0);
    } else {
        v = 1.0;
        k = max(0.0, 0.035 - y / ((info.z + 20.0) * 2.0) * 0.03) + (f > 0.5 ? 0.012 : 0.0);
    }
    return half4(half3(mix(c, float3(v * alpha), k)), color.a);
}

static float qz_order_glow(SwiftUI::Layer layer, float2 p, float r) {
    float sum = float(layer.sample(p).r) * 2.0;
    for (int i = 0; i < 8; i++) {
        float a = float(i) * 0.7853982, q = (i & 1) == 0 ? r : r * 0.55;
        sum += float(layer.sample(p + float2(cos(a), sin(a)) * q).r);
    }
    return sum / 10.0;
}

/// 城市灯管贴身的光：网页化开约 3 点再乘 1.5。
static float qz_order_tube(SwiftUI::Layer layer, float2 p) {
    float sum = float(layer.sample(p).r) * 0.03;
    for (int i = 0; i < 6; i++) { float a = float(i) * 1.0471976; sum += float(layer.sample(p + float2(cos(a), sin(a)) * 1.5).r) * 0.0425; }
    for (int i = 0; i < 10; i++) { float a = float(i) * 0.6283185 + 0.3; sum += float(layer.sample(p + float2(cos(a), sin(a)) * 3.5).r) * 0.038; }
    for (int i = 0; i < 12; i++) { float a = float(i) * 0.5235988; sum += float(layer.sample(p + float2(cos(a), sin(a)) * 5.8).r) * 0.0279; }
    return saturate(sum * 1.5);
}

/// 显字。画面里只有大词（黑底白字）；词还不许出来时整块是黑的，只剩工具走过的痕迹。
/// box：从整张哪一点起、一条多高、第几条、look。tear：上沿、下沿扯坏多少，灭没灭，是不是整张。
/// clock：现在、词从什么时候起可以出来（负数是还不行）、减弱动态、相纸多白。
/// data：前 column.y 个是每一行（两点一行）什么时候走过的，后面三个一组是末世拍的每一下。column.x 是那一栏多宽。
[[ stitchable ]] half4 qz_order_trace(float2 p, SwiftUI::Layer layer, float4 box, float4 tear, float4 clock, float2 column, half4 c1, half4 c2,
                                      device const float *data, int count, texture2d<half> noise) {
    int look = int(box.w + 0.5), rows = min(int(column.y + 0.5), count);
    float h = box.y, ly = p.y - 10.0, gx = box.x + p.x, e = qz_order_edge(noise, gx, look), dt = ly - e, db = h + e - ly;
    if (dt < 0.0 || db <= 0.0 || rows < 2) { return half4(0.0h); }
    bool whole = tear.w > 0.5, dead = tear.z > 0.5, shows = whole || clock.y >= 0.0;
    float x = floor(p.x * 2.0), y = floor(p.y * 2.0), ax = box.x * 2.0 + box.z * 37.0, bx = p.x - 26.0;
    float spread = look == 1 ? 0.0035 : look == 3 ? 0.0004 : look == 0 ? 0.0022 : 0.0, jitter = look == 1 ? 0.3 : look == 3 ? 0.05 : look == 0 ? 0.28 : 0.0;
    float at = clamp(p.y / 2.0, 0.0, float(rows - 1)), t0 = data[int(at)], t1 = data[min(int(at) + 1, rows - 1)];
    float base = t1 < 1e5 ? mix(t0, t1, fract(at)) : t0;
    float came = base + abs(bx - column.x * 0.5) * spread + qz_order_soft(noise, float2(x * 0.6 + box.z * 50.0, y * 0.6)) * jitter;
    float a = whole ? 1000.0 : clock.x - came, aw = whole ? 1000.0 : clock.x - max(came, clock.y);
    if (!whole && look != 2 && (t0 > 1e5 || a < 0.0)) { return half4(0.0h); }
    float mm = 0.0, b = 0.0;
    if (shows && aw > 0.0) {
        mm = float(layer.sample(p).r);
        b = look == 3 ? qz_order_tube(layer, p) : qz_order_glow(layer, p, look == 0 ? 2.6 : look == 1 ? 2.0 : 1.4);
    }
    bool late = !whole && shows && clock.y > came;
    float sd = 0.0;
    if (!whole) {
        if (tear.x > 0.0 && dt < 22.0) { sd = tear.x * (1.0 - dt / 22.0); }
        if (tear.y > 0.0 && db < 22.0) { sd = max(sd, tear.y * (1.0 - db / 22.0)); }
    }

    if (look == 1) {
        float n = qz_order_soft(noise, float2(x * 0.9 + ax, y * 0.9)), g = qz_order_soft(noise, float2(x * 3.0 + ax, y * 0.7));
        float reach = bx + (qz_order_soft(noise, float2(x * 0.3 + ax, y * 0.3 + 70.0)) - 0.4) * 30.0 + (g - 0.5) * 5.0 + (n - 0.5) * 5.0 - 9.0 * (1.0 - saturate(a * 0.9));
        float w = qz_order_ramp(-9.0, 9.0, reach) * qz_order_ramp(0.0, 0.35, a), th = mix(1.02, 0.4, qz_order_ramp(0.1, 1.5, aw - n * 0.55));
        float k = shows && aw > 0.0 ? qz_order_ramp(th - 0.13, th + 0.13, b + (g - 0.5) * 0.26) : 0.0;
        k = mix(k, max(mm, k * 0.5 * mm), qz_order_ramp(1.3, 2.1, aw));
        k *= 0.8 + n * 0.24;
        if (sd > 0.0) {
            k *= 1.0 - qz_order_ramp(0.2, 0.85, sd + (n - 0.5) * 0.5);
            k = max(k, sd * sd * qz_order_ramp(0.42, 0.7, g * 0.5 + b * 0.5) * 0.5 * saturate(a * 2.0));
            w = min(1.0, w + sd * 0.7 * w);
        }
        // 原型一捋就出词；这里词要等服务器，先洇开一层淡墨让人看得出捋到哪，词出来时墨收进笔画里
        float pale = (shows ? 1.0 - qz_order_ramp(0.2, 1.5, aw) : 1.0) * w * (0.2 + (n - 0.5) * 0.16 + (g - 0.5) * 0.1) * (1.0 - sd * 0.8);
        k = max(k, pale);
        k = saturate(k) * qz_order_ramp(0.0, 0.35, a) * (w > 0.02 ? 1.0 : 0.0);
        float wash = saturate(w * (0.13 + (g - 0.5) * 0.05 + (n - 0.5) * 0.06) + sd * w * 0.22);
        return half4(half3(float3(c1.rgb) * k + float3(c2.rgb) * wash * (1.0 - k)), half(k + wash * (1.0 - k)));
    }
    if (look == 2) {
        float level = whole ? 0.94 : 0.0;
        if (!whole) {
            float r = column.x * 0.6;
            for (int i = rows; i + 2 < count; i += 3) {
                float2 d = float2((gx - data[i]) / (r * 1.06), (ly - data[i + 1]) / r);
                float q = 1.0 - dot(d, d), s = data[i + 2];
                if (q <= 0.0) { continue; }
                q = qz_order_ramp(0.0, 0.3, q + (qz_order_soft(noise, float2(x * 0.7 + s, y * 0.7)) - 0.5) * 0.32);
                float l = q * (0.62 + qz_order_soft(noise, float2(x * 1.7 + s, y * 1.7 + s)) * 0.5);
                level = min(1.0, l > level ? l : level + q * 0.22);
            }
            // 前沿还没过这一条的上沿，墨不许漫过来
            float top = data[min(5, rows - 1)];
            level *= top > 1e5 ? 0.0 : qz_order_ramp(0.0, 0.12, clock.x - top);
            if (level <= 0.0) { return half4(0.0h); }
        }
        float n = qz_order_soft(noise, float2(x * 0.8 + ax, y * 0.8)), show = late ? qz_order_ramp(0.0, 0.35, aw) : 1.0;
        float gr = qz_order_soft(noise, float2(x * 9.7 + 90.0 + ax, y * 9.7)) * 0.7 + qz_order_white(float2(x + ax, y + 9.0)) * 0.3;
        float hh = 1.0 - qz_order_ramp(0.34, 0.66, mm * show + (gr - 0.5) * 0.42);
        hh *= 1.0 - qz_order_ramp(0.6, 0.82, gr) * 0.5;
        hh *= qz_order_ramp(-9.0, 3.0, bx + (qz_order_soft(noise, float2(x * 0.5 + ax, y * 0.5 + 31.0)) - 0.42) * 17.0);
        if (sd > 0.0) { hh *= 1.0 - qz_order_ramp(0.35, 0.6, sd + (n - 0.5) * 0.7); }
        float k = hh * (0.84 + n * 0.2) * level;
        if (qz_order_white(float2(x + ax, y)) < 0.05) { k *= 0.5; }
        k = saturate(k);
        return half4(half3(float3(c1.rgb) * k), half(k));
    }
    if (look == 3) {
        // 词没出来之前，走过的地方只留一点余辉；断电的那几条不亮
        float middle = saturate(1.0 - abs(bx - column.x * 0.5) / (column.x * 0.62)), rest = dead || whole || (shows && !late) ? 0.0 : (0.24 + 0.3 * exp(-a * 3.0)) * middle * middle;
        float k = rest;
        float3 c = float3(c1.rgb);
        if (shows && aw > 0.0) {
            float z = 1.0;
            if (clock.z < 0.5 && !whole) {
                float fl = qz_order_white(float2(box.z * 9.0 + 3.0, floor(y / 44.0) + floor(aw * 22.0) * 31.0));
                z = aw < 0.06 ? 1.5 : aw < 0.62 ? (fl > 0.42 + aw * 0.2 - (aw > 0.3 ? 0.45 : 0.0) ? 1.0 : 0.18) : 1.0;
            }
            // 断电的那几条闪一下就灭；裂口上面那条接触不良
            float alive = dead ? max(0.0, exp(-aw * 5.5) - 0.02) : 1.0;
            z *= alive;
            if (sd > 0.0 && !dead && clock.z < 0.5) { z *= 0.75 + 0.25 * sin(clock.x * 40.0 + y); }
            float core = mm * z, lit = saturate(core * 0.78 - 0.1);
            c = mix(c, float3(1.0), lit);
            if (z < 0.3 && mm > 0.2) { c = mix(c, float3(0.745, 0.784, 0.839), (1.0 - z / 0.3) * 0.6); }
            k = max(rest * (1.0 - saturate(aw * 2.0)), saturate(core + b * z * 0.62 + mm * 0.2 * alive));
        }
        return half4(half3(c * k), half(k));
    }
    float n = qz_order_soft(noise, float2(x * 0.45 + ax, y * 0.45)), gn = qz_order_white(float2(x + ax, y)) - 0.5;
    float wm = qz_order_ramp(0.3, 0.7, b * 0.45 + mm * 0.55);
    if (whole) { float v = saturate(0.93 + gn * 0.05) * wm; return half4(half3(float3(v, v, v * 0.985)), half(wm)); }
    float edge = qz_order_ramp(-1.2, 1.2, bx + 3.0 + sin(y * 0.021 + box.z * 2.1) * 5.0 + sin(y * 0.049 + box.z) * 2.5);
    if (late) { wm *= 1.0 - exp(-max(0.0, aw - n * 0.35) * 2.2); }
    float tone = mix(0.05 + n * 0.1, 0.93, wm), q = 1.0 - exp(-max(0.0, a - n * 0.35) * mix(3.1, 1.1, tone));
    if (dead) { q *= 0.52 + n * 0.2; }
    if (sd > 0.0) { q *= 1.0 - sd * 0.55 * (0.4 + n); }
    float v = mix(clock.w, tone, q * edge);
    v += gn * 0.1 * (1.0 - abs(v - 0.5)) * edge;
    if (sd > 0.0) { v = mix(v, 0.62 + gn * 0.1, sd * 0.55 * edge); }
    v = saturate(v);
    float alpha = edge * saturate(a * 6.0);
    return half4(half3(float3(v, v, v * 0.985) * alpha), half(alpha));
}

/// 长合：几条化成一张的范围。纸从每条缝往外长，药水从大词那里漫开。size：整张宽、高、一条多高、大词中线；info：look、几成。
[[ stitchable ]] half4 qz_order_fuse(float2 p, half4 color, float4 size, float2 info, texture2d<half> noise) {
    float2 q = p - 10.0;
    float n = qz_order_smooth(noise, q * 0.7), r;
    if (int(info.x + 0.5) == 1) {
        float d = q.y - qz_order_edge(noise, clamp(q.x, 0.0, size.x), 1) + size.z * 0.5;
        r = abs(d - floor(d / size.z) * size.z - size.z * 0.5) / (size.z * 0.5);
        r = r * 0.75 + n * 0.4 + (1.0 - q.x / size.x) * 0.25;
    } else {
        r = length(float2(q.x - size.w, (q.y - size.y * 0.5) * 0.8)) / size.x * 0.8 + (n - 0.5) * 0.28;
    }
    return color * half(qz_order_ramp(0.0, 0.16, info.y * 1.55 - r));
}
