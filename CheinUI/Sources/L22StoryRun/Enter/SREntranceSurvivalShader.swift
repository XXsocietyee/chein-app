#if canImport(UIKit)
import Foundation

/// 末世进场的着色器，照 in-survival.js 的 PFS、GROUND、SKY、SPR 和 bake.py 翻过来。写成字符串，运行时编译。给的是乘过透明度的颜色。
/// 四张底图开场前在显卡上各画一次，不往包里加图。阿蓬和骰子用底下真的那一屏，这一层在它们站的地方留薄。
/// 常量一律四个一组：
///  0 宽 高 focal 地平线 ｜ 1 眼睛 x y z、第几秒 ｜ 2 右、落点 z ｜ 3 上、天色换了几成 ｜ 4 前、地湿了几成 ｜ 5 火 x y z、多亮
///  6 雾多厚、沙帘、天边余光、余光在屏幕 x ｜ 7 底下那一屏的缩放、挪 x y、边上空出几点 ｜ 8 阿蓬在它自己那一屏的正中、半宽半高 ｜ 9 它那颗骰子 x y 半径、火苗多高
/// 10 自己那颗 x y 半径 ｜ 11 阿蓬脚下 x z、火苗多宽、火苗正中多高 ｜ 12 一点几个像素、让开几成 ｜ 13 票的影子 x z、多大、多黑 ｜ 14 15 两颗骰子脚下 x z、半径
/// 16 17 18 19 路上那张票：在哪、横、竖、朝向；w 是宽、高、圆角、烧了几成 ｜ 20 浪多大、浪到哪 ｜ 21 票在页里的框
/// 22 雨洇到几成、页面压暗、纸上那张票还剩几成 ｜ 23 票投在纸上的影子 x y、多黑、票的圆角 ｜ 24…29 水珠 x y、多大、有没有 ｜ 30 雨的钟、多密
enum SREntranceSurvivalShader {
    static let source = """
    #include <metal_stdlib>
    using namespace metal;
    constexpr sampler tiled(filter::linear, mip_filter::linear, address::repeat, max_anisotropy(4));
    constexpr sampler edged(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(4));
    #define TX(t, u) t.sample(tiled, u)
    #define TC(t, u) t.sample(edged, u)
    #define TL(t, u) t.sample(edged, u, level(0.0))
    #define TN(t, u) t.sample(tiled, u, level(0.0))
    constant float DEEP = 1000.0;
    constant float3 FOG = float3(0.2655, 0.2917, 0.3178), TOP = float3(0.0610, 0.0707, 0.0828), DUST = float3(0.5549, 0.5229, 0.4852), WALL = float3(0.4013, 0.4246, 0.4479), BACK = float3(0.0549, 0.0627, 0.0706);
    constant float AMB = 0.74;

    static float S(float a, float b, float x) { float u = clamp((x - a) / (b - a), 0.0, 1.0); return u * u * (3.0 - 2.0 * u); }
    static float H(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
    static float N(float2 p) {
        float2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
        return mix(mix(H(i), H(i + float2(1.0, 0.0)), f.x), mix(H(i + float2(0.0, 1.0)), H(i + float2(1.0, 1.0)), f.x), f.y);
    }
    struct FullOut { float4 position [[position]]; };
    vertex FullOut srSurvFull(uint id [[vertex_id]]) {
        FullOut o; o.position = float4(id == 1u ? 3.0 : -1.0, id == 2u ? 3.0 : -1.0, 0.0, 1.0); return o;
    }

    // ---------- 底图，开场前各画一次。照 bake.py，坐标是 390×844 的页面点 ----------
    static float2 spot(float4 at) { return at.xy / 1.5; }
    static float fbm(float2 p, float f, float s, int n) { float o = 0.0, k = 1.0; for (int i = 0; i < n; i++) { o += (N(p / 390.0 * f + s) - 0.5) * k; f *= 2.0; k *= 0.5; s += 31.0; } return o; }
    // 撕口走向的那几层噪声：格子上的数是网页那份算好的，不能换种子
    static float cell(float2 p, float f, int from, int wide, constant float4 *b) {
        float2 u = p / 390.0 * f, i = floor(u), k = u - i; k = k * k * (3.0 - 2.0 * k); int a = from + int(i.y) * wide + int(i.x), c = a + wide;
        return mix(mix(b[a / 4][a % 4], b[(a + 1) / 4][(a + 1) % 4], k.x), mix(b[c / 4][c % 4], b[(c + 1) / 4][(c + 1) % 4], k.x), k.y) - 0.5;
    }
    static float bend(float2 p, int at, constant float4 *b) {
        return 46.0 * (cell(p, 3.0, at, 5, b) + 0.5 * cell(p, 6.0, at + 45, 8, b) + 0.25 * cell(p, 12.0, at + 165, 14, b)) + 13.0 * cell(p, 18.0, at + 557, 20, b) + 5.0 * (N(p / 390.0 * 40.0 + float(at)) - 0.5);
    }
    struct Six { float3 a; float3 b; };
    static Six six(float2 p, constant float4 *b) {
        p = clamp(p, float2(0.0), float2(389.9, 843.9)); float2 w = p + float2(bend(p, 0, b), bend(p, 1377, b)), g = float2(390.0, 844.0), k = float2(1.0, 0.86); float d[6];
        d[0] = length((w - float2(0.16, 0.10) * g) * k); d[1] = length((w - float2(0.80, 0.07) * g) * k); d[2] = length((w - float2(-0.02, 0.50) * g) * k) - 26.0;
        d[3] = length((w - float2(1.04, 0.42) * g) * k) - 18.0; d[4] = length((w - float2(0.20, 0.97) * g) * k); d[5] = length((w - float2(0.84, 0.93) * g) * k);
        float2 e = (p / g - float2(0.54, 0.925)) / float2(0.15, 0.06); e *= e; d[4] -= 130.0 * exp(-dot(e, e));
        float o[6]; for (int i = 0; i < 6; i++) { float m = 1e5; for (int j = 0; j < 6; j++) if (j != i) m = min(m, d[j]); o[i] = (m - d[i]) * 0.5; }
        Six r; r.a = float3(o[0], o[1], o[2]); r.b = float3(o[3], o[4], o[5]); return r;
    }
    struct TearOut { float4 a [[color(0)]]; float4 b [[color(1)]]; };
    fragment TearOut srSurvTear(FullOut at [[stage_in]], constant float4 *b [[buffer(0)]]) {
        float2 p = spot(at.position), x = float2(6.0, 0.0), y = float2(0.0, 6.0); Six c = six(p, b), l = six(p - x, b), r = six(p + x, b), u = six(p - y, b), d = six(p + y, b);
        TearOut o; o.a = float4(clamp(c.a / max(sqrt((r.a - l.a) * (r.a - l.a) + (d.a - u.a) * (d.a - u.a)) / 12.0, float3(0.25)), float3(-51.0), float3(51.0)), 1.0);
        o.b = float4(clamp(c.b / max(sqrt((r.b - l.b) * (r.b - l.b) + (d.b - u.b) * (d.b - u.b)) / 12.0, float3(0.25)), float3(-51.0), float3(51.0)), 1.0); return o;
    }
    static float near2(float2 p, float size, float seed) {
        float g = size * 0.7636; float2 q = p / g, i = floor(q); float m = 1e5;
        for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { float2 c = i + float2(float(x), float(y)), v = (c + float2(H(c + seed), H(c + seed + 17.0)) - q) * g; float z = H(c + seed + 41.0) * size * 0.5; m = min(m, dot(v, v) + z * z); }
        return m;
    }
    static float crease(float2 p, float2 turn, float2 st, float size, float seed) {
        float2 q = float2(p.x * turn.x + p.y * turn.y, p.y * turn.x - p.x * turn.y) * st; return (near2(q, size, seed) - near2(q, size, seed + 7.0)) / size;
    }
    // 皱纹四层：大、中、细、碎。xy 往哪边斜，z 高低，w 棱上那一道细亮线
    fragment float4 srSurvFold(FullOut at [[stage_in]]) {
        float2 p = spot(at.position), g = float2(0.0); float z = 0.0, line = 0.0;
        float4 size = float4(118.0, 56.0, 27.0, 13.0), warp = float4(7.0, 4.0, 2.5, 3.0), soft = float4(6.0, 2.6, 1.2, 0.7), ang = float4(0.95, 0.70, 1.15, 0.6), st = float4(1.45, 1.6, 1.7, 1.6), k = float4(0.115, 0.115, 0.105, 0.07), glint = float4(1.0, 0.85, 0.6, 0.4);
        float4 m = float4(1.0, mix(0.45, 1.2, S(-0.22, 0.28, fbm(p, 4.0, 3.0, 2))), mix(0.15, 1.35, S(-0.22, 0.28, fbm(p, 5.0, 9.0, 2))), mix(0.0, 1.4, S(-0.22, 0.28, fbm(p, 6.0, 15.0, 2))));
        for (int i = 0; i < 4; i++) {
            float s = float(i) * 53.0, t = ang[i] + 0.38 * fbm(p, 2.2, s, 2), a = k[i] * m[i], h = soft[i], e = 1.333; float2 r = float2(cos(t), sin(t)), w = float2(1.0 / st[i], sqrt(st[i]));
            float2 q = p - float2(195.0, 422.0) + warp[i] * float2(fbm(p, 4.0, s + 5.0, 1) * 2.0 + fbm(p, 11.0, s + 6.0, 1), fbm(p, 4.0, s + 7.0, 1) * 2.0 + fbm(p, 11.0, s + 8.0, 1)), x = float2(1.0, 0.0), y = float2(0.0, 1.0);
            float c = crease(q, r, w, size[i], s);
            g += float2(crease(q + x * h, r, w, size[i], s) - crease(q - x * h, r, w, size[i], s), crease(q + y * h, r, w, size[i], s) - crease(q - y * h, r, w, size[i], s)) / (2.0 * h) * a; z += c * a;
            line = max(line, glint[i] * S(0.10, 0.55, a * (4.0 * c - crease(q + x * e, r, w, size[i], s) - crease(q - x * e, r, w, size[i], s) - crease(q + y * e, r, w, size[i], s) - crease(q - y * e, r, w, size[i], s)) / (e * e)));
        }
        float l = length(g); g *= 0.8 * tanh(l / 0.8) / max(l, 1e-6);
        return float4(g, z, line * clamp(0.62 + 1.9 * fbm(p, 9.0, 21.0, 3), 0.12, 1.0));
    }
    // x 左上来光的影子，y 凹处的暗，z 撕口两边一根根的短纤维
    fragment float4 srSurvShade(FullOut at [[stage_in]], texture2d<float> fold [[texture(0)]], texture2d<float> tearA [[texture(1)]], texture2d<float> tearB [[texture(2)]]) {
        float2 p = spot(at.position), g = float2(390.0, 844.0); float z = TL(fold, p / g).z, sh = 0.0, a5 = 0.0, a16 = 0.0, fib = 0.0;
        for (int i = 1; i < 30; i++) { float t = float(i) * 1.3; sh = max(sh, clamp((TL(fold, (p + float2(-0.66, -0.75) * t) / g).z - z - t * 0.42) / (3.0 + t * 0.2), 0.0, 1.0)); }
        for (int i = 0; i < 16; i++) { float a = float(i) * 2.4, r = sqrt((float(i) + 0.5) / 16.0); float2 o = float2(cos(a), sin(a)) * r; a5 += TL(fold, (p + o * 7.0) / g).z / 16.0; a16 += TL(fold, (p + o * 22.0) / g).z / 16.0; }
        #define SEAM(q) max(max(max(TL(tearA, (q) / g).x, TL(tearA, (q) / g).y), max(TL(tearA, (q) / g).z, TL(tearB, (q) / g).x)), max(TL(tearB, (q) / g).y, TL(tearB, (q) / g).z))
        if (abs(SEAM(p)) < 9.0) for (int y = -4; y <= 4; y++) for (int x = -4; x <= 4; x++) {
            float2 c = floor(p / 1.7) + float2(float(x), float(y)), q = (c + float2(H(c), H(c + 13.0))) * 1.7; float d = SEAM(q); if (abs(d) > 1.3) continue;
            float2 n = float2(SEAM(q + float2(1.0, 0.0)) - SEAM(q - float2(1.0, 0.0)), SEAM(q + float2(0.0, 1.0)) - SEAM(q - float2(0.0, 1.0)));
            float far = step(0.93, H(c + 29.0)), l = 0.6 + 1.9 * pow(H(c + 37.0), 2.0) + far * 5.0 * H(c + 43.0), a = atan2(n.y, n.x) + (H(c + 51.0) + H(c + 57.0) - 1.0) * 1.8; float2 k = float2(cos(a), sin(a)), v = p - q; float s = dot(v, k);
            fib = max(fib, mix(0.45 + 0.4 * H(c + 61.0), 1.0, far) * (1.0 - 0.3 * abs(s) / l) * S(l + 0.4, l - 0.4, abs(s)) * S(0.75, 0.2, abs(dot(v, float2(-k.y, k.x)) - (H(c + 71.0) - 0.5) * s * s * 0.12)));
        }
        return float4(1.0 - sh, 1.0 - clamp((a5 - z) * 0.13 + (a16 - z) * 0.035, 0.0, 1.0), fib, 1.0);
    }
    // x 雨水几时洇到这里，y 往下淌的墨道，z 水渍的边
    fragment float4 srSurvWet(FullOut at [[stage_in]], constant float4 *b [[buffer(0)]], texture2d<float> fold [[texture(0)]]) {
        float2 p = spot(at.position), g = float2(390.0, 844.0); float n = fbm(p, 7.0, 2.0, 5), n2 = fbm(p, 30.0, 8.0, 3), when = 9.0, edge = 0.0, run = 0.0, low = clamp(-TL(fold, p / g).z, 0.0, 20.0) * 1.1;
        for (int i = 0; i < 89; i++) {
            float4 d = b[689 + i]; float r = d.w * 110.0; float2 v = p - d.xy * g; float q = clamp((length(float2(v.x, v.y * (v.y > 0.0 ? 0.72 : 1.05))) * (1.0 + n * 0.95 + n2 * 0.16) - low * r / 80.0) / r, 0.0, 9.0);
            if (q < 1.0) when = min(when, d.z + (i == 0 ? 0.13 : 0.30 * r / 90.0) * pow(q, 1.7));
            float a = (q - 0.965) / (2.0 / r + 0.012), c = (q - 0.70 - n * 0.1) / (2.6 / r + 0.02), e = (q - 0.42 + n * 0.12) / (3.0 / r + 0.02); edge = max(edge, (exp(-a * a) + 0.42 * exp(-c * c) + 0.22 * exp(-e * e)) * clamp(0.7 + 1.5 * n2, 0.25, 1.0));
        }
        for (int i = 0; i < 130; i++) {
            float4 d = b[778 + i]; float y0 = d.y * 844.0 - 30.0, l = d.z * 400.0, wide = d.w * 3.0, h = H(float2(float(i), 3.0)) * 9.0, v = (p.y - y0) / l, e = (v - 0.97) * l / 5.0; if (v <= 0.0 || v >= 1.0) continue;
            float x = d.x * 390.0 + (H(float2(float(i), 8.0)) - 0.5) * 0.12 * (p.y - y0) + 3.2 * sin(p.y * 0.035 + h) + 1.4 * sin(p.y * 0.11 + h * 3.0), k = (p.x - x) / (wide * (1.25 - 0.75 * v) + 1.1 * exp(-e * e));
            run = max(run, exp(-k * k) * (0.45 + 0.55 * v) * S(0.0, 0.3, v) * S(1.0, 0.985, v));
        }
        return float4(min(when, 1.0), run, min(edge, 1.0), 1.0);
    }

    // ---------- 雨打花的颜色：颜色当成墨的浓度，水把墨冲淡、往下带 ----------
    static float3 ink(float3 c) { return -log(max(c, float3(0.018))); }
    static float soaked(float2 g, float T, texture2d<float> wet) { float w = TC(wet, g).x; return S(0.0, 0.11, T - w) * (1.0 - S(0.96, 0.985, w)); }
    static float3 bleed(float2 uv, float2 g, float2 k, float T, float keep, float3 paper, float2 page, texture2d<float> pic, texture2d<float> wet, texture2d<float> noise) {
        float3 c0 = TC(pic, uv).rgb, w = TC(wet, g).xyz; float a = soaked(g, T, wet), age = clamp((T - w.x) / 0.45, 0.0, 1.0); float2 px = g * page;
        float n = TX(noise, px * 0.011).r, m = TX(noise, px * float2(0.05, 0.012)).g, gr = TX(noise, px * 0.055).a, L = age * (7.0 + 30.0 * m * m + 46.0 * w.y) * (1.0 - 0.92 * keep); float3 D = float3(0.0), Q = float3(0.0);
        for (int i = 0; i < 8; i++) { float f = float(i) / 7.0; float3 q = exp(-f * float3(1.0, 2.1, 3.2)); D += ink(TC(pic, uv + float2(((n - 0.5) * 9.0 * f * age + (gr - 0.5) * 1.4) * (1.0 - 0.8 * keep), -L * f) * k).rgb) * q; Q += q; }
        D /= Q; float3 up = ink(TC(pic, uv - float2(0.0, L * 1.6 + 10.0) * k).rgb); float th = mix(mix(1.0, mix(0.12, 0.60, S(0.30, 0.80, n * 0.6 + m * 0.4)), age) * (0.86 + 0.28 * gr), 1.0, keep);
        D = D * th * mix(float3(1.0), float3(1.16, 1.02, 0.86), age * (1.0 - keep * 0.5)); D += (up * 0.42 + 0.10) * w.y * age * float3(1.1, 1.0, 0.9) * (1.0 - keep * 0.55); D += (D * 0.6 + 0.34 * float3(0.8, 0.95, 1.15)) * w.z * (0.45 + 0.55 * age) * (1.0 - keep * 0.25);
        return mix(c0, paper * exp(-D) * (1.0 - 0.10 * age), a);
    }

    // ---------- 路、天、火。底下真的掷骰屏自己有地、阿蓬、骰子，这里只画盖在它上面的 ----------
    static float glow(float3 d, float T, float3 v) { float b = dot(v, d), c = max(dot(v, v) - b * b, 0.0) + 0.10, s = 1.0 / sqrt(c); return s * (atan((T - b) * s) + atan(b * s)); }
    static float veil(float3 d, float T, constant float4 *v, texture2d<float> noise) {
        float a = 0.0, t0 = v[1].w; if (d.z <= 0.02) return 0.0;
        for (int i = 0; i < 4; i++) {
            float zk = (floor(v[1].z / 11.0) + float(i) + 1.0) * 11.0, dz = zk - v[1].z, t = dz / d.z; if (t >= T) continue;
            float3 q = v[1].xyz + d * t; float h = fract(zk * 0.0371), w = S(0.6, 8.0, dz) * (1.0 - S(33.0, 44.0, dz)) * S(0.0, 7.0, T - t); float4 n = TN(noise, (q.xy * float2(0.021, 0.043) + float2(h * 7.0 + t0 * 0.055, h * 3.0 - t0 * 0.012)));
            a += S(0.42, 0.86, n.r * 0.72 + n.g * 0.34) * w * exp(-max(q.y - 0.4, 0.0) * 0.17);
            float l = TN(noise, (float2(q.x * 0.045 + t0 * 0.42 + h * 5.0, q.y * 0.30 + h * 9.0 + q.x * 0.03))).g * 0.55 + TN(noise, (float2(q.x * 0.017 + t0 * 0.23 + h * 3.0, q.y * 0.13 + h))).r * 0.45; a += S(0.46, 0.70, l) * w * exp(-max(q.y, 0.0) * 1.05) * 1.35;
        }
        return a;
    }
    // kind：-1 地，0 票，0.2 柱子，1 天
    static float3 haze(float3 c, float3 P, float kind, constant float4 *v, texture2d<float> noise) {
        float end = v[3].w, ue = kind < -0.5 ? 0.0 : end; float3 r = P - v[1].xyz; float T = length(r); float3 d = r / T; float e = 0.055 * r.y, tau = kind > 0.5 ? 9.0 : v[6].x * T * exp(-0.055 * v[1].y) * (abs(e) < 0.001 ? 1.0 : (1.0 - exp(-e)) / e), f = 1.0 - exp(-tau * (1.0 - 0.55 * ue));
        if (kind > 0.1 && kind < 0.5) f = max(f, end);
        float up = clamp(d.y * 1.5, 0.0, 1.0), vl = veil(d, T, v, noise) * (1.0 - ue); float3 A = mix(mix(FOG, TOP, 1.0 - pow(1.0 - up, 2.2)), BACK, ue), fv = v[5].xyz - v[1].xyz; float fd = length(fv);
        float3 g = float3(1.0, 0.46, 0.15) * v[5].w * glow(d, T, fv) * (0.20 + 0.0062 * fd) * exp(-fd * 0.005) * (1.0 + vl) * (1.0 - ue);
        c = mix(c, A, f); return mix(c, mix(A, DUST * (0.30 + 0.7 * AMB), 0.42), clamp(vl * v[6].y, 0.0, 0.86)) + g;
    }
    static float3 lit(float3 P, float3 n, constant float4 *v) { float3 r = v[5].xyz - P; float q = dot(r, r); return float3(1.0, 0.44, 0.14) * v[5].w * max(dot(n, r) / sqrt(q) * 0.85 + 0.15, 0.0) * 11.0 / (q + 4.0); }
    // 骰子压在地上：脚下一圈最黑，背着火拖出一道影子
    static float shadow(float2 g, float3 D, float2 f) { float2 v = g - D.xy, w = D.xy - f; float l = length(w); w = l > 0.05 ? w / l : float2(0.0, -1.0); float al = dot(v, w), ac = dot(v, float2(-w.y, w.x)), r = D.z, wd = r * (0.80 + 0.16 * max(al, 0.0) / r); return max(exp(-dot(v, v) / (r * r * 0.75)), exp(-ac * ac / (wd * wd * 0.6)) * S(-r * 0.6, r * 0.3, al) * exp(-max(al - r, 0.0) * 0.55) * 0.85); }

    fragment float4 srSurvWorld(FullOut at [[stage_in]], constant float4 *v [[buffer(0)]], texture2d<float> noise [[texture(0)]]) {
        float2 px = at.position.xy / v[12].x; float W = v[0].x, F = v[0].z, end = v[3].w, wet = v[4].w; float3 e = v[1].xyz, fire = v[5].xyz;
        float3 d = normalize(v[2].xyz * ((px.x - W * 0.5) / F) + v[3].xyz * ((v[0].w - px.y) / F) + v[4].xyz); bool down = d.y < -0.0002; float T = down ? min(e.y / -d.y, 900.0) : 900.0; float3 P = e + d * T; float2 Q = P.xz;
        // 路面：裂缝、补过的疤、磨掉一半的虚线；沙从两边漫上来
        float fr = S(120.0, 20.0, T), ax = abs(Q.x); float4 n0 = TX(noise, Q * float2(0.027, 0.016)), n1 = TX(noise, Q * float2(0.11, 0.05)), n2 = TX(noise, Q * 0.47), n3 = TX(noise, Q * 0.071 + 0.4);
        float3 as = WALL * (0.20 + 0.14 * n1.r + 0.10 * n2.g * fr); as *= 1.0 - 0.38 * S(0.80, 0.96, n3.b) * fr * S(0.35, 0.6, n1.g); as *= 1.0 - 0.25 * step(0.62, n0.g);
        as = mix(as, WALL * 1.35, S(0.13, 0.09, ax) * step(fract(Q.y / 9.0), 0.42) * S(0.62, 0.40, n2.r) * 0.8); as = mix(as, WALL * 1.2, S(0.10, 0.06, abs(ax - 4.3)) * S(0.66, 0.42, n2.r) * 0.6);
        float sd = S(3.0, 8.2, ax + (n0.r - 0.5) * 5.0 + (n1.r - 0.5) * 1.6), rp = sin(Q.y * 5.2 + Q.x * 1.5 + n1.r * 6.0), close = S(14.0, 3.0, T);
        as *= 1.0 - fr * (0.55 * S(0.74, 0.95, TX(noise, Q * float2(0.17, 0.10) + 0.2).b) + 0.35 * S(0.80, 0.97, TX(noise, Q * float2(0.43, 0.27)).b) * S(0.45, 0.6, n1.r)); as *= 0.82 + 0.36 * TX(noise, Q * 1.9).a * close + 0.18 * (1.0 - close);
        float3 c = mix(as, DUST * (0.44 + 0.12 * n0.r + 0.055 * rp * S(60.0, 8.0, T) + 0.06 * n2.g * fr), sd);
        // 贴着地皮跑的沙：一缕一缕
        float t = v[1].w, s1 = TX(noise, float2(Q.x * 0.16 + n1.r * 0.04 + t * 0.10, Q.y * 0.017 + t * 0.16)).r, s2 = TX(noise, float2(Q.x * 0.42 + n1.g * 0.05, Q.y * 0.03 + t * 0.27)).g, s3 = TX(noise, float2(Q.x * 1.7 + s1 * 0.5, Q.y * 0.085 + t * 0.55)).g, sn = S(0.36, 0.80, s1 * 0.55 + s2 * 0.45) * (0.35 + 1.1 * S(0.30, 0.75, s3));
        float2 f2 = Q - fire.xz, pv = Q - v[11].xy, pw = normalize(v[11].xy - fire.xz + float2(-0.001, 0.0)); float fd = length(P - fire), fl = length(f2), k2 = 0.0; float3 L = lit(P, normalize(float3((n1.r - 0.5) * 0.5, 1.0, rp * 0.10 * sd - 0.05)), v) + float3(1.0, 0.45, 0.15) * v[5].w * (1.2 * exp(-fd * 0.045) + 2.4 * exp(-fd * 0.30)) * (0.35 + 0.65 * S(-0.2, 0.6, rp * sd + (n1.r - 0.5) * 1.6));
        c = mix(c * (AMB * 0.85 + L), DUST * (AMB * 0.62 + L * 0.8), clamp(sn * 0.66 * (1.0 - S(0.0, 0.34, wet)), 0.0, 0.8));
        { float al = dot(pv, pw), ac = dot(pv, float2(-pw.y, pw.x)); c *= 1.0 - 0.72 * exp(-ac * ac / 0.55) * S(-1.1, -0.2, al) * exp(-max(al, 0.0) * 0.42) * (1.0 - end); }
        // 沙慢慢湿成柏油，再露出底下真的那片地
        { float f = clamp(0.40 * (1.0 - S(0.4, 4.6, length(f2 * float2(1.0, 0.8)))) + 1.25 * (n0.r * 0.5 + n1.r * 0.5 - 0.5) + 0.10 * rp * sd + 0.22, 0.0, 0.9), far = S(14.0, 70.0, T), k1 = mix(S(f - 0.12, f + 0.62, wet * 2.05), end, far); k2 = mix(S(f + 0.12, f + 1.12, wet * 2.05), end, far); c = mix(c, mix(float3(dot(c, float3(0.3, 0.59, 0.11))), c, 0.72) * float3(0.40, 0.42, 0.46), k1); }
        float kind = down ? -1.0 : 1.0, bare = down ? k2 : end;
        // 天边还立着的那几根断柱子
        if (!down && end < 1.0 && d.z > 0.0) { float s = (v[2].w + 52.0 - e.z) / d.z; float3 R = e + d * s; float y = R.y + 0.3, x = (R.x + 10.0) / 1.9; int i = int(clamp((x + 1.0) * 4.5, 0.0, 8.0)); float tall[9]; tall[0] = 11.04; tall[1] = 12.19; tall[2] = 13.54; tall[3] = 14.57; tall[4] = 14.02; tall[5] = 13.30; tall[6] = 12.66; tall[7] = 12.66; tall[8] = 11.61; if (abs(x) < 1.0 && y < tall[i] - 0.5 * H(float2(floor(x * 30.0), 3.0))) { P = R; T = s; kind = 0.2; c = WALL * (0.42 + 0.3 * TN(noise, (R.xy * 0.09)).r) * AMB * 0.4; } }
        if (kind > 0.5) c = float3(0.0);
        c = haze(c, P, kind, v, noise);
        float2 sq = float2(d.x, max(d.y, 0.0)) / (d.z + 0.25); float cloud = TX(noise, sq * float2(0.16, 0.42) + float2(t * 0.004, 0.13)).r * 0.65 + TX(noise, sq * float2(0.5, 1.3) - float2(t * 0.007, 0.0)).g * 0.35;
        if (kind > 0.5) c += (DUST * AMB * 0.30 + FOG * 0.25) * (cloud - 0.5) * S(0.0, 0.10, d.y) * (1.0 - S(0.35, 1.1, d.y)) * (1.0 - end);
        // 真的那一屏缩着的时候铺不满，它的边以外都归这一层
        float2 mid = v[0].xy * 0.5, q = (px - mid - v[7].yz) / v[7].x + mid, in2 = min(q, v[0].xy - q); float inside = v[7].w < 0.01 ? 1.0 : S(0.0, min(24.0, v[7].w * 2.0) + 0.01, min(in2.x, in2.y));
        float3 under = BACK * (down ? 0.9 : 1.0), add = float3(0.0); if (down) { c = mix(c, under, k2); add = float3(1.0, 0.42, 0.12) * v[5].w * (0.55 * exp(-dot(f2, f2) * 0.55) + 0.05 * exp(-fl * 0.32)) * k2; }
        c += add; float2 g = float2((px.x - v[6].w) / W, (v[0].w - px.y) / W); c /= 1.0 + max(max(c.r, max(c.g, c.b)) - 0.82, 0.0) * 0.75; c += float3(1.0, 0.40, 0.12) * v[6].z * exp(-g.x * g.x * 3.4) * (g.y > 0.0 ? exp(-g.y * 7.5) : exp(g.y * 26.0));
        // 阿蓬和两颗骰子站着的地方留薄一点，隔着雾看得见
        float seen = max(S(1.12, 0.78, length((q - v[8].xy) / v[8].zw)), max(S(1.5, 1.0, distance(q, v[9].xy) / v[9].z), S(1.4, 1.0, distance(q, v[10].xy) / v[10].z)));
        float a = mix(1.0, (1.0 - bare) * (1.0 - 0.85 * seen), inside), sh = 0.0; c = max(c - under * (1.0 - a), float3(0.0));
        if (down) { sh = 0.85 * max(shadow(Q, float3(v[14].xy, v[14].z), fire.xz), shadow(Q, float3(v[15].xy, v[15].z), fire.xz)) * (1.0 - end); float2 tv = (Q - v[13].xy) * float2(1.7, 1.0); sh = 1.0 - (1.0 - sh) * (1.0 - v[13].w * 0.75 * exp(-dot(tv, tv) / (v[13].z * v[13].z))); c *= 1.0 - sh; a = 1.0 - (1.0 - a) * (1.0 - sh); }
        // 火苗：几条舌头，往上收，越缩越低，最后沉进骰子里
        float tall2 = v[9].w, s = (fire.z - 0.05 - e.z) / max(d.z, 0.01); float2 u = float2((e.x + d.x * s - fire.x) / v[11].z, (e.y + d.y * s - v[11].w) / max(tall2, 0.01) + 0.5);
        float fn = TN(noise, (float2(u.x * 0.64 + 0.3, u.y * 0.35 - t * 0.62))).r, fm = TN(noise, (float2(u.x * 1.8, u.y * 0.8 - t * 1.15))).g, wide = (1.0 - u.y) * (0.62 + 0.25 * sin(u.y * 5.0 - t * 7.0)) + 0.02, fx = abs(u.x * 2.0 + (fn - 0.5) * 1.1 * u.y + (fm - 0.5) * 0.5 * u.y), fb = 1.0 - fx / max(wide, 0.01) - (fm * 0.7 + fn * 0.5) * u.y * 1.1;
        if (tall2 > 0.01 && abs(u.x) < 0.5 && u.y > 0.0 && u.y < 1.0) { float fa = S(0.0, 0.22, fb) * S(0.0, 0.30, u.y + (fm - 0.5) * 0.12 - fx * fx * 0.12) * clamp(tall2 * 2.2, 0.0, 1.0); float3 fc = mix(mix(float3(0.95, 0.20, 0.03), float3(1.0, 0.62, 0.18), S(0.1, 0.5, fb)), float3(1.0, 0.93, 0.66), S(0.42, 0.85, fb)); c = c * (1.0 - fa * 0.75) + fc * fa; a = 1.0 - (1.0 - a) * (1.0 - fa * 0.75); }
        return float4(c, a) * (1.0 - v[12].y);
    }

    // ---------- 飘在路上的那张票 ----------
    struct RoadOut { float4 position [[position]]; float3 p; float3 n; float2 u; };
    vertex RoadOut srSurvRoad(uint id [[vertex_id]], constant float4 *v [[buffer(0)]]) {
        uint k = id % 6u, i = id / 6u; float2 c = float2(float(i % 14u) + (k == 1u || k == 2u || k == 4u ? 1.0 : 0.0), float(i / 14u) + (k == 2u || k == 4u || k == 5u ? 1.0 : 0.0)), q = c / float2(14.0, 20.0) - 0.5; float2 size = float2(v[16].w, v[17].w); float3 X = v[17].xyz, Y = v[18].xyz, Z = v[19].xyz, l = float3(q * size, 0.0);
        // 一道浪从一头跑到另一头
        float ph = q.y * 5.2 + q.x * 2.1 - v[20].y; l.z = v[20].x * sin(ph) * 0.17 * size.x * (0.45 + 0.55 * abs(q.y * 2.0));
        RoadOut o; o.n = normalize(Z - Y * v[20].x * cos(ph) * 0.17 * size.x * 5.2 / size.y * 0.9); o.p = v[16].xyz + X * l.x + Y * l.y + Z * l.z; o.u = float2(q.x + 0.5, 0.5 - q.y);
        float3 r = o.p - v[1].xyz, w = float3(dot(v[2].xyz, r), dot(v[3].xyz, r), dot(v[4].xyz, r)); o.position = float4(w.x * v[0].z / (v[0].x * 0.5), w.y * v[0].z / (v[0].y * 0.5) + (1.0 - 2.0 * v[0].w / v[0].y) * w.z, w.z * 0.98, w.z); return o;
    }
    fragment float4 srSurvRoadPaint(RoadOut at [[stage_in]], constant float4 *v [[buffer(0)]], texture2d<float> noise [[texture(0)]], texture2d<float> fold [[texture(1)]], texture2d<float> cover [[texture(2)]], texture2d<float> wet [[texture(3)]]) {
        float2 size = float2(v[16].w, v[17].w), q = abs(at.u - 0.5) * size - (size * 0.5 - v[18].w); float s = length(max(q, float2(0.0))) + min(max(q.x, q.y), 0.0) - v[18].w, al = clamp(0.5 - s / max(fwidth(s), 1e-5), 0.0, 1.0); float3 n = normalize(at.n);
        float n0 = TX(noise, at.u * float2(0.30, 0.20)).r * 0.42 + TX(noise, at.u * float2(0.55, 0.35) + 0.4).r * 0.14 + (1.0 - at.u.y) * 0.80, b = n0 - v[19].w * 1.5 + 0.10, bw = max(fwidth(b), 0.004);
        float3 c = bleed(at.u, (v[21].xy + at.u * v[21].zw) / v[0].xy, 1.0 / v[21].zw, 1.0, 0.74, float3(0.98, 0.95, 0.87), v[0].xy, cover, wet, noise); if (dot(n, v[1].xyz - at.p) < 0.0) c = mix(float3(0.62, 0.58, 0.50), c, 0.10);
        c *= clamp(1.0 + dot(TC(fold, at.u * float2(0.62, 0.44) + float2(0.2, 0.31)).xy, float2(0.58, 0.62)) * 0.95, 0.30, 1.7); c = c * (AMB * 1.15 + lit(at.p, n, v) * 0.9 + lit(at.p, -n, v) * 0.35 + 0.52); c = haze(c, at.p, 0.0, v, noise) * (1.0 - 0.38 * v[3].w);
        // 从朝着骰子的下沿往上烧：一道不齐的边
        if (v[19].w > 0.0) { al *= S(0.0, bw * 1.5, b); c = mix(float3(1.0, 0.42, 0.08) * 1.6, c * mix(0.12, 1.0, S(0.04, 0.22, b)), S(0.01, 0.03 + bw * 2.0, b)); }
        c /= 1.0 + max(max(c.r, max(c.g, c.b)) - 1.0, 0.0) * 0.7; return float4(c * al, al);
    }

    // ---------- 纸：先按底图鼓起来，再照两道卷边卷过去，最后整块转、挪。单位是点，z 朝人 ----------
    // s：0 第几块（6 是票）、撕开几成、多近、第几层 ｜ 1、2 两道卷边 ｜ 3 合页、大小 ｜ 4 挪多少、z ｜ 5 6 7 转 ｜ 8 皱几成、从上往下皱到哪、浪、鼓多高
    struct PaperOut { float4 position [[position]]; float3 p; float3 n; float3 t; float3 b; float2 q; float2 g; float lift; };
    static float3 rolled(float3 v, float3 d, float q, float n) { float a = dot(v, d), b = v.z; return v + d * (a * q - b * n - a) + float3(0.0, 0.0, a * n + b * q - b); }
    static void curl(float4 c, thread float3 &p, thread float3 &T, thread float3 &B, thread float3 &n0) {
        if (c.w <= 0.0) return; float s = dot(p.xy, c.xy) - c.z; if (s <= 0.0) return;
        float t = min(s / c.w, 3.3), e = s - t * c.w, q = cos(t), n = sin(t), h = p.z; float3 d = float3(c.xy, 0.0); p += d * (c.w * n + e * q - s); p.z = c.w * (1.0 - q) + e * n; p += (float3(0.0, 0.0, 1.0) * q - d * n) * h; T = rolled(T, d, q, n); B = rolled(B, d, q, n); n0 = rolled(n0, d, q, n);
    }
    vertex PaperOut srSurvPaper(uint id [[vertex_id]], constant float4 *v [[buffer(0)]], constant float4 *s [[buffer(1)]], texture2d<float> fold [[texture(1)]], texture2d<float> tearA [[texture(5)]], texture2d<float> tearB [[texture(6)]]) {
        bool isTicket = s[0].x > 5.5; float2 grid = isTicket ? float2(16.0, 24.0) : float2(40.0, 84.0); uint k = id % 6u, i = id / 6u, w = uint(grid.x); float2 c = float2(float(i % w), float(i / w)), u = (c + float2(k == 1u || k == 3u || k == 4u ? 1.0 : 0.0, k == 2u || k == 4u || k == 5u ? 1.0 : 0.0)) / grid, page = v[0].xy, size = s[3].zw, g = u * size; PaperOut o;
        int j = int(s[0].x + 0.5) % 3; if (!isTicket && (s[0].x < 2.5 ? TL(tearA, (c + 0.5) / grid)[j] : TL(tearB, (c + 0.5) / grid)[j]) < -18.0) { o.position = float4(0.0, 0.0, -1.0, 1.0); o.p = float3(0.0); o.n = o.p; o.t = o.p; o.b = o.p; o.q = u; o.g = u; o.lift = 0.0; return o; }
        float a = s[8].x * S(0.0, 1.0, (s[8].y - u.y) * 2.2), z = TL(fold, isTicket ? u * float2(0.62, 0.44) + float2(0.2, 0.31) : u).z; float3 p = float3(g, z * a * s[8].w + s[8].z * a * sin(g.y * 0.011 + g.x * 0.006 + s[8].y * 5.0) * 16.0), T = float3(1.0, 0.0, 0.0), B = float3(0.0, 1.0, 0.0), n = float3(0.0, 0.0, 1.0);
        p.xy += (size * 0.5 - g) * a * 0.035; curl(s[1], p, T, B, n); curl(s[2], p, T, B, n); float3 pv = float3(s[3].xy, 0.0), r = p - pv; p = s[5].xyz * r.x + s[6].xyz * r.y + s[7].xyz * r.z + pv + s[4].xyz;
        o.n = s[5].xyz * n.x + s[6].xyz * n.y + s[7].xyz * n.z; o.t = s[5].xyz * T.x + s[6].xyz * T.y + s[7].xyz * T.z; o.b = s[5].xyz * B.x + s[6].xyz * B.y + s[7].xyz * B.z; o.p = p; o.q = u; o.g = isTicket ? (v[21].xy + u * v[21].zw) / page : u; o.lift = a;
        // 三层各占一段深浅：远的纸、票、快贴到镜头的纸，不用中途清
        float h = (DEEP - p.z) / DEEP; o.position = float4((p.x - page.x * 0.5) / (page.x * 0.5), -(p.y - page.y * 0.5) / (page.y * 0.5), (s[0].w + clamp(0.5 - p.z / 4000.0, 0.0, 1.0)) / 3.0 * h, h); return o;
    }
    static float box(float2 p, float4 b, float r) { float2 q = abs(p - b.xy) - b.zw + r; return length(max(q, float2(0.0))) + min(max(q.x, q.y), 0.0) - r; }
    fragment float4 srSurvPaperPaint(PaperOut at [[stage_in]], constant float4 *v [[buffer(0)]], constant float4 *s [[buffer(1)]], texture2d<float> noise [[texture(0)]], texture2d<float> fold [[texture(1)]], texture2d<float> pic [[texture(2)]], texture2d<float> wet [[texture(3)]], texture2d<float> shade [[texture(4)]], texture2d<float> tearA [[texture(5)]], texture2d<float> tearB [[texture(6)]]) {
        bool isTicket = s[0].x > 5.5; float2 page = v[0].xy, g = at.g, px = g * page, nd = float2(0.0), middle = v[21].zw * 0.5; float4 n1 = TX(noise, px * 0.021), n2 = TX(noise, px * 0.13); float al = 1.0, lip = 0.0, d = 99.0, rip = s[0].y, T = v[22].x, a = at.lift; float2 cg = isTicket ? at.q * float2(0.62, 0.44) + float2(0.2, 0.31) : g;
        if (isTicket) {
            float e = box(at.q * middle * 2.0, float4(middle, middle), v[23].w); e += S(0.35, 0.95, a) * (max(0.0, TX(noise, px * 0.0072 + 0.37).r - 0.60) * 15.0 + (n1.g - 0.5) * 0.9); al = clamp(0.5 - e / max(fwidth(e), 0.001), 0.0, 1.0); d = -e;
        } else {
            int j = int(s[0].x + 0.5) % 3; bool first = s[0].x < 2.5; float2 x = float2(1.5 / page.x, 0.0), y = float2(0.0, 1.5 / page.y);
            #define FROM(o) (first ? TL(tearA, g + (o))[j] : TL(tearB, g + (o))[j])
            float a1 = FROM(x), a2 = FROM(-x), a3 = FROM(y), a4 = FROM(-y); d = (a1 + a2 + a3 + a4) * 0.25; float2 gr = float2(a1 - a2, a3 - a4); nd = -gr / max(length(gr), 0.2); float2 gx = dfdx(g), gy = dfdy(g); float dx = dfdx(d), dy = dfdy(d);
            if (rip <= 0.0) { al = d < -2.0 ? 0.0 : 1.0; } else {
                // 撕口：纸芯一条白边，有厚有薄；边上一根根短纤维支出来
                float k = min(rip * 6.0, 1.0), fb = TL(shade, g).z, e = d + max(fb - 0.14, 0.0) * 9.0 * k, w = max(length(float2(dx, dy)), 0.2); al = 0.0;
                for (int i = 0; i < 8; i++) { float q = float(i); float2 o = float2((q + 0.5) / 8.0 - 0.5, fract(q * 0.625 + 0.06) - 0.5) * 1.15; al += clamp((d + dx * o.x + dy * o.y + max(TL(shade, g + gx * o.x + gy * o.y).z - 0.14, 0.0) * 11.0 * k - 0.3 * k) / w + 0.5, 0.0, 1.0) * 0.125; }
                float th = (2.4 + 7.0 * S(0.42, 0.80, TX(noise, px * 0.0125 + 0.3).r) + 2.4 * n1.g * n1.g) * k + 0.001, st = (TX(noise, px * float2(0.012, 0.024)).g + TX(noise, px * float2(0.026, 0.010) + 0.4).g - 1.0) * th * 1.1; lip = max(1.0 - S(th * 0.62, th + 1.1, d + st), 1.0 - S(1.0, 2.0, d)) * k * (0.80 + 0.20 * S(0.1, 0.7, fb + max(d, 0.0) * 0.3));
            }
        }
        float4 cr = TC(fold, cg), sh = TC(shade, cg); float2 lean = cr.xy * a * (isTicket ? 1.8 : 2.0); float3 X = normalize(at.t), Y = normalize(at.b), N0 = normalize(at.n), n = normalize(N0 - X * lean.x - Y * lean.y), V = normalize(float3(page * 0.5, DEEP) - at.p); bool back = dot(N0, V) < 0.0; if (back) n = -n;
        float wa = soaked(g, T, wet), gz = S(0.22, 0.04, abs(dot(N0, V))), k0 = S(0.0, 0.5, a); float3 paper = mix(float3(0.80, 0.765, 0.69), float3(0.66, 0.62, 0.55), wa) * (0.93 + 0.14 * n2.g), c = bleed(at.q, g, 1.0 / (isTicket ? v[21].zw : page), T, isTicket ? 0.74 : 0.70, isTicket ? float3(0.98, 0.95, 0.87) : paper * 0.98, page, pic, wet, noise);
        if (al <= 0.04) discard_fragment();
        c = mix(c, c + paper * (0.066 + 0.034 * n2.g + 0.050 * wa) * (1.0 - c), S(0.0, 0.3, a)); if (back) c = paper * 0.80 * exp(-ink(c) * 0.10) * (0.9 + 0.2 * n1.g);
        // 折过的地方墨裂开，露出纸的白：只有棱上细细一道
        float rg = cr.w * S(0.1, 0.8, a); if (!back) c = mix(c, paper, clamp(rg * (isTicket ? 0.42 : 0.40), 0.0, 1.0) * (1.0 - wa * 0.35)); c *= 1.0 - (isTicket ? 0.07 : 0.16) * wa * k0; c = mix(c, float3(0.90, 0.87, 0.80) * (0.84 + 0.26 * n2.g) * (1.0 - 0.22 * wa), lip); if (!isTicket) c = mix(c, paper * 0.62, gz);
        // 光从左上来，亮的只有棱
        float3 L = normalize(float3(-0.58, -0.62, 0.56)), hv = normalize(L + V); float df = max(dot(n, L), 0.0) / 0.56, sp = pow(max(dot(n, hv), 0.0), 30.0) - pow(max(hv.z, 0.0), 30.0), k = clamp(a + clamp(1.0 - abs(N0.z), 0.0, 1.0) * 2.0, 0.0, 1.0);
        float li = mix(1.0, (0.50 + 0.50 * min(df, 1.6)) * mix(0.84, 1.0, mix(1.0, sh.x, clamp(a * 1.1, 0.0, 1.0))) * mix(0.74, 1.0, mix(1.0, sh.y, a)), k) * (1.0 + lip * 0.30 * dot(nd, float2(-0.68, -0.73)));
        c *= li * mix(1.0, 0.94, v[22].y); c += float3(0.50, 0.53, 0.55) * rg * max(df - 0.35, 0.0) * 0.30 * k * (back ? 0.4 : 1.0) * (isTicket ? 0.7 : 1.0); c += (float3(0.030, 0.033, 0.037) * df * df + float3(0.20, 0.22, 0.24) * max(sp, 0.0) * (0.30 + 0.8 * wa)) * k * (back ? 0.25 : 1.0 - lip);
        // 停在纸上的水珠：左上一点亮，右下透出光，外面一道影
        for (int i = 0; i < 6; i++) { float4 b = v[24 + i]; if (b.w <= 0.0) continue; float2 q = (px - b.xy) / b.z * (1.0 + 0.10 * float2(sin(b.x), cos(b.y))); float r = length(q); if (r >= 1.7) continue; float in1 = S(1.0, 0.93, r); c *= 1.0 - (1.0 - in1) * S(1.55, 0.9, length(q - float2(0.22, 0.26))) * 0.62 * b.w; c = mix(c, c * (0.62 + 0.75 * S(-0.7, 0.9, dot(q, float2(0.6, 0.7)))) + float3(0.20, 0.21, 0.22) * S(0.25, 0.95, r) * S(-0.1, 0.9, dot(q, float2(0.62, 0.70))) + float3(0.95) * S(0.20, 0.10, length((q - float2(-0.36, -0.42)) * float2(1.0, 1.5))), in1 * b.w); }
        if (!isTicket && v[23].z > 0.0 && !back) c *= 1.0 - v[23].z * S(26.0, -14.0, box(px - v[23].xy, float4(v[21].xy + middle, middle), v[23].w));
        if (isTicket) { c = mix(c, float3(0.86, 0.83, 0.76) * li, S(1.6, 0.2, d) * a * 0.8); al *= v[22].z; }
        // 贴近镜头就虚掉，只剩湿纸的颜色
        c = mix(c, float3(0.41, 0.38, 0.337) * mix(li, 1.0, s[0].z), s[0].z); return float4(c * al, al);
    }

    // ---------- 雨：细长的一丝，近的粗、快、虚 ----------
    struct RainOut { float4 position [[position]]; float3 c; };
    vertex RainOut srSurvRain(uint id [[vertex_id]], uint which [[instance_id]], constant float4 *v [[buffer(0)]], constant float4 *s [[buffer(1)]]) {
        float4 a = s[which]; float k = 0.35 + a.z * 1.15, y = fract(a.y + v[30].x * (1.1 + a.z * 1.3)), e = id > 1u ? 1.0 : 0.0, t = (id & 1u) == 0u ? -1.0 : 1.0; float2 d = normalize(float2(-0.24, 1.0)), c = float2(a.x * 1.5 * v[0].x, -140.0 + y * (v[0].y + 280.0)); c += d * (e - 0.5) * 2.0 * (20.0 + 58.0 * k) + float2(d.y, -d.x) * t * (0.35 + 0.95 * k * k * 0.7);
        RainOut o; o.c = float3(e, t, (0.10 + 0.20 * a.z) * v[30].y); o.position = float4(c.x / v[0].x * 2.0 - 1.0, 1.0 - c.y / v[0].y * 2.0, 0.0, 1.0); return o;
    }
    fragment float4 srSurvRainPaint(RainOut at [[stage_in]]) { float a = at.c.z * (1.0 - at.c.y * at.c.y) * S(0.0, 0.75, at.c.x) * S(1.0, 0.94, at.c.x); return float4(float3(0.80, 0.84, 0.88) * a, a); }
    """
}
#endif
