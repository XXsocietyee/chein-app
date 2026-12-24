#if canImport(UIKit)
import Foundation

/// 输赢那一下的着色器，照 win.js 的 GROUND_FS SKY_FS AIR_FS FAN_FS STEP_* DUST_* 逐个翻过来。写成字符串，运行时编译，不加 .metal 文件。
/// 光只加颜色、不加不透明度，所以给出来的颜色可以比透明度大；混合用「自己 + 底 ×(1 − 透明度)」。
/// 常量一律四个一组：
///  0 dim mineFloor petFloor since ｜ 1 reach lit fan gain ｜ 2 gold goldReach goldWave isFull ｜ 3 look clock width height
///  4 你那颗脚下 x z、中心多高、屏幕半径 ｜ 5 宠物那颗脚下 x z、中心多高、半径（单位）｜ 6 宠物 x z、多高、有没有
///  7 亮处的颜色、spread ｜ 8 本色、是不是掷出 20 ｜ 9 宠物那颗的光、core ｜ 10 你那颗在屏幕上 x y、veil、rim
/// 11 fanTime fanSpin push pan ｜ 12 horizon 一点几个像素 focal bleed ｜ 13 head back missingFrom ember ｜ 14 steps bright 门槛几格（后面的是冲过去的） 一格多大
/// 15 底是不是浅的 dust 眼高 melt ｜ 16 对面那一撮、宠物脚下那一撮过了几秒、_ _ ｜ 17 扬起来的颜色 ｜ 18 雪粒的颜色
/// 19 宠物一格图多宽、多高，身高，离地 ｜ 20 横竖压扁多少、歪多少、翻没翻（±1）｜ 21 脚在屏幕上 x y、一个单位几个点、身上整体暗了多少
/// 22 往你那颗去的方向 x y、照到多少、自己那颗映着多少 ｜ 23 宠物那颗此刻在屏幕上 x y 半径、脚在一格图的几成高
/// 贴图 0 是宠物此刻的那一格图。
enum SRWinShader {
    static let slots = 24
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    static float H(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
    static float N(float2 p) {
        float2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
        return mix(mix(H(i), H(i + float2(1.0, 0.0)), f.x), mix(H(i + float2(0.0, 1.0)), H(i + float2(1.0, 1.0)), f.x), f.y);
    }
    // 两头可以倒着给，系统自带的那个不保证
    static float S(float a, float b, float x) { float u = clamp((x - a) / (b - a), 0.0, 1.0); return u * u * (3.0 - 2.0 * u); }
    static float M(float x, float y) { return x - y * floor(x / y); }
    static float G(float x) { return exp(-x * x); }
    static float grain(float2 p, float s, float th) {
        float2 z = floor(p / s), f = fract(p / s) - 0.5 - 0.5 * (float2(H(z + 5.0), H(z + 9.0)) - 0.5);
        return step(th, H(z)) * S(0.34, 0.12, length(f)) * (0.45 + 0.55 * H(z + 2.0));
    }
    static float gon(float2 q, float n, float r) { float a = atan2(q.y, q.x) + r, s = 6.2832 / n; return length(q) * cos(M(a, s) - s * 0.5); }
    static float3 vor(float2 p) {
        float2 i = floor(p), f = fract(p); float a = 9.0, b = 9.0, e = 9.0, h = 0.0;
        for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
            float2 g = float2(float(x), float(y)), o = float2(H(i + g), H(i + g + 17.0)); float d = length(g + o - f);
            if (d < a) { e = b; b = a; a = d; h = H(i + g + 5.0); } else if (d < b) { e = b; b = d; } else if (d < e) { e = d; }
        }
        return float3(b - a, h, e - a);
    }

    // 每种材料自己决定光照到哪儿：x 亮度，y 光头那一线
    static float passed(float d, constant float4 *v) { return v[0].w - v[7].w * pow(max(d, 0.001) / 150.0, 0.4545); }
    static float2 frontAt(float2 q, float d, float2 cell, float cd, constant float4 *v) {
        float R = v[1].x; int look = int(v[3].x + 0.5);
        if (R <= 0.0) return float2(0.0);
        if (look == 1) {
            float l = 0.0, e = 0.0;
            for (int i = 0; i < 4; i++) {
                float f = float(i), r = R * (1.0 - 0.21 * f), g = gon(q, 9.0 + f * 2.0, f * 1.7 + 0.4) * 1.04 - r;
                l += 0.25 * step(g, 0.0); e = max(e, step(0.0, g) * exp(-max(g, 0.0) / max(0.35, r * 0.045)) * (1.0 - 0.18 * f));
            }
            return float2(l, -e);
        }
        if (look == 2) { float g = (d - R) / max(1.2, R * 0.07); return float2(1.0 - S(-1.2, 0.2, g), G(g) * exp(-max(passed(d, v), 0.0) * 2.0)); }
        if (look == 3) {
            float s = passed(cd, v) - H(cell + 3.0) * 0.13, b = s < 0.0 ? 0.0 : s < 0.05 ? 1.0 : s < 0.10 ? 0.12 : s < 0.15 ? 0.8 : s < 0.19 ? 0.3 : 1.0;
            return float2(b, s < 0.0 ? 0.0 : exp(-s * 7.0));
        }
        return float2(1.0 - S(R * 0.8, R, d), 0.0);
    }

    struct WinOut { float4 position [[position]]; };
    vertex WinOut srWinFull(uint id [[vertex_id]]) {
        WinOut o; o.position = float4(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0, 0.0, 1.0); return o;
    }
    static float2 spotOf(float4 at, constant float4 *v) { return at.xy / v[12].y - v[12].w; }

    // 离脚横着 dx、离地 up 的那一点在一格图的哪里，v 从下往上。和 SRWinPetPose.at 同一条算式
    static float2 petAt(float dx, float up, constant float4 *v) {
        float rest = (up - v[19].w) / max(0.01, v[20].y), high = clamp(rest / max(0.01, v[19].z) + 0.02, 0.0, 1.1);
        return float2((dx - v[20].z * high * high * v[19].z) / max(0.01, v[19].x * v[20].x) * v[20].w + 0.5, rest / max(0.01, v[19].y) + v[23].w);
    }
    constexpr sampler petSampler(filter::linear, mip_filter::linear, address::clamp_to_edge);

    // 宠物挡光：影子就是它这一格的轮廓，动作、压扁、跳起来都跟着。离它越远越糊
    static float shade(float2 p, constant float4 *v, texture2d<float> pet) {
        float2 A = v[4].xy, B = v[5].xy, P = v[6].xy, w = p - A; float hL = 3.0, rb = 1.4, o = 0.0;
        float s = abs(w.y) < 0.001 ? 0.0 : (P.y - A.y) / w.y;
        float2 u = petAt(A.x + w.x * s - P.x, hL * (1.0 - s), v); float seen = pet.sample(petSampler, float2(u.x, 1.0 - u.y), level(1.0 + 4.0 * (1.0 - s))).a;
        if (v[6].w > 0.5 && s > 0.0 && s < 1.0 && u.x > 0.0 && u.x < 1.0 && u.y > 0.0 && u.y < 1.0)
            o = seen * S(0.0, 0.1, u.x) * S(1.0, 0.9, u.x) * S(1.0, 0.96, s) * exp(-(1.0 - s) * max(length(w), 1.0) * 0.022);
        float l = dot(w, w), z = clamp(dot(B - A, w) / max(l, 0.01), 0.0, 1.0);
        if (z > 0.0 && z < 0.995 && hL * (1.0 - z) < rb * 2.0) o = max(o, 1.0 - S(rb * 0.6, rb * 1.1, length(A + w * z - B)));
        return o;
    }

    // 地：暗下去、亮起来、宠物被照出来的影子、缝里的金
    static float4 ground(float2 px, constant float4 *v, texture2d<float> pet) {
        float below = px.y - v[12].x;
        if (below <= 0.5) return float4(0.0);
        int look = int(v[3].x + 0.5); float t = v[0].w, lit = v[1].y, gain = v[1].w, dim = v[0].x, au = v[2].x, aR = v[2].y, aP = v[2].z;
        float3 cA = v[7].rgb, cF = v[8].rgb, cB = v[9].rgb;
        float z = v[15].z * v[12].z / below, x = (px.x - v[3].z * 0.5) / v[12].z * z;
        float2 p = float2(x + v[11].w, -(z + v[11].z)), q = p - v[4].xy; float d = length(q), far = 1.0 - S(70.0, 200.0, d);
        float r = floor(p.y / 3.0); float2 br = float2(p.x / 4.5 + M(r, 2.0) * 0.5, p.y / 3.0), ce = float2(floor(br.x), r), cc = float2((ce.x + 0.5 - M(r, 2.0) * 0.5) * 4.5, (r + 0.5) * 3.0);
        float2 f = frontAt(q, d, ce, distance(cc, v[4].xy), v);
        float cd = length(float3(x, v[15].z, z)), near = 1.0 - S(26.0, 72.0, cd), on = f.x * lit;
        float fall = 1.0 / (1.0 + d * d * (look == 0 ? 0.011 : look == 2 ? 0.003 : 0.0016)), sh = shade(p, v, pet) * 0.8 * near, gr = 1.0;
        if (look == 2) gr = 0.8 + 0.45 * N(p * 1.7);
        if (look == 3) { float2 e = abs(fract(br) - 0.5); gr = (0.7 + 0.5 * H(ce)) * (1.0 - 0.75 * S(0.455, 0.49, max(e.x * 0.985, e.y))) * (0.75 + 0.5 * N(float2(p.x * 3.0, p.y * 0.35))); }
        float a0 = v[0].y * exp(-d * d / 26.0), db = distance(p, v[5].xy), b0 = v[0].z * exp(-db * db / 30.0);
        // 亮只留在骰子脚边和光走过的那一段，往外很快暗下去；放开那一下扫过去的亮四分之一秒就退干净
        float2 sg = v[5].xy - v[4].xy; float sk = clamp(dot(q, sg) / max(dot(sg, sg), 0.01), 0.0, 1.0), ds = length((q - sg * sk) * float2(1.0, 0.8));
        float lane = exp(-ds * ds / 5.0) * 0.5 + exp(-d * d / 13.0) * 0.5, sweep = exp(-max(t, 0.0) * 13.0);
        float L = on * near * (1.0 - sh) * mix(lane, fall, 0.35 * sweep) + a0 * 0.9;
        float dk = dim * (1.0 - clamp(on * (1.0 - sh) + a0 + b0, 0.0, 1.0));
        if (look == 1 && f.y < 0.0) dk += 0.34 * -f.y * lit;
        dk += sh * on * 0.42;
        float3 c = cA * L * gain * gr + cF * max(f.y, 0.0) * lit * (look == 3 ? 0.5 : 0.85) * far * (0.25 + 0.75 * near) + cB * b0 * gain * 0.8;
        if (look == 2) { float2 k = floor(p * 7.0); c += float3(1.0, 0.96, 0.85) * on * S(0.5, 0.15, length(fract(p * 7.0) - 0.5)) * step(0.992, H(k)) * (0.4 + 0.6 * sin(t * 9.0 + H(k + 3.0) * 40.0)) * step(d, 34.0) * 0.7; }
        // 幸运：平常亮的是面，这回亮的是缝。砖缝、纸的折痕、冰下的裂、尘连成的线，从你那颗往外一段一段通上金
        float cv = 0.0;
        if (au > 0.001) {
            float3 k; float w1 = max(cd, 6.0) * 0.00125;
            if (look == 3) { float2 e = 0.5 - abs(fract(br) - 0.5); k = float3(min(e.x * 4.5, e.y * 3.0), H(ce), 9.0); }
            else if (look == 2) { k = vor((p + float2(N(p * 0.55), N(p * 0.55 + 9.0)) * 2.4) / 5.6); k.x *= 2.8; }
            else { float g = look == 1 ? 7.5 : 5.2; k = vor(p / g); k.x *= g * 0.5; k.z *= g * 0.5; }
            float rough = 0.45 + 1.1 * N(p * 1.3), wd = w1 * (look == 0 ? 0.8 : look == 2 ? 1.5 * rough : 1.25);
            float r1 = aR - d - k.y * 7.0, on1 = S(0.0, 2.5, r1), r2 = aP - d - k.y * 4.0, hd = G((r1 - 1.6) / 2.2) * step(0.0, r1 + 1.0) + 1.1 * G(r2 / 2.6);
            float line = 1.0 - S(wd * 0.5, wd * 1.6, k.x), ha = exp(-k.x / (w1 * 9.0 + 0.09));
            if (look == 0) { line *= 0.62; ha = ha * 0.5 + 2.6 * exp(-k.z * k.z / (w1 * w1 * 34.0 + 0.012)) + 0.6 * exp(-k.z / (w1 * 8.0 + 0.12)); }
            else if (look == 2) { ha *= 0.7 * rough; } else if (look == 1) { ha *= 0.55; }
            float3 gold = float3(1.0, 0.64, 0.12), white = float3(1.0, 0.93, 0.7); float nz = 1.0 - S(34.0, 95.0, cd), away = 1.0 / (1.0 + d * 0.022);
            c += (mix(gold, white, 0.35) * line * 1.15 + gold * ha * 0.34 + mix(gold, white, 0.6) * (line * 1.4 + ha * 0.55) * hd
                  + gold * v[2].w * step(0.66, k.y) * (0.1 + 0.16 * exp(-k.x * 1.6) + 0.5 * G(r2 / 9.0)) * S(2.0, 14.0, r1)) * on1 * au * nz * away;
            dk *= 1.0 - 0.8 * clamp(line * on1 * au, 0.0, 1.0); cv = clamp((line * 1.2 + ha * 0.55) * on1 * au * nz, 0.0, 1.0);
        }
        c /= 1.0 + 0.62 * max(c, float3(0.0));
        float al = 1.0 - S(200.0, 280.0, cd), m = clamp(below / v[15].w, 0.0, 1.0); m = m * m * (3.0 - 2.0 * m);
        return float4(c, max(clamp(dk, 0.0, 0.92), cv)) * al * m;
    }

    // 天：在所有东西后面
    static float4 sky(float2 px, constant float4 *v) {
        float W = v[3].z, HH = v[3].w, lit = v[1].y, t = v[0].w; int look = int(v[3].x + 0.5); float3 cA = v[7].rgb, cF = v[8].rgb;
        float2 u = float2(px.x / W * 2.0 - 1.0, 1.0 - px.y / HH * 2.0), q = float2(px.x - v[10].x, v[10].y - px.y), f; float d = length(q) / W * 60.0;
        if (look == 1) { f = frontAt(q / W * 92.0, d, float2(0.0), d, v); }
        else if (look == 3) { float c = floor(u.x * 13.0), h = H(float2(c, 4.0)); f = frontAt(q, d, float2(c, 9.0), 26.0 + h * 40.0, v); f.x *= S(0.95 * h + 0.15, 0.0, (u.y - 0.28) / 1.3) * 0.8; }
        else { f = frontAt(q, d, float2(0.0), d, v); }
        float on = f.x * lit, fall = 1.0 / (1.0 + d * d * 0.0011), a = v[0].x * (1.0 - clamp(on, 0.0, 1.0));
        if (look == 1 && f.y < 0.0) a += 0.3 * -f.y * lit;
        float3 c = cA * on * v[1].w * fall * (look == 0 ? 0.16 : look == 3 ? 0.3 : 0.55) * exp(-max(t, 0.0) * 13.0);
        if (look == 0) {
            float g = (d - v[1].x * 0.62) / max(2.5, v[1].x * 0.16);
            c += mix(cA, cF, 0.4) * G(g) * (grain(q, 4.6, 0.62) + grain(q + 91.0, 2.9, 0.7) * 0.7) * lit * 1.5 * exp(-t * 0.9);
            c += cF * exp(-g * g * 0.5) * lit * 0.05 * exp(-t * 2.0);
        }
        return float4(c, clamp(a, 0.0, 0.92));
    }
    static float4 above(float4 top, float4 under) { return float4(top.rgb + under.rgb * (1.0 - top.a), top.a + under.a * (1.0 - top.a)); }

    fragment float4 srWinScene(WinOut in [[stage_in]], constant float4 *v [[buffer(0)]], texture2d<float> pet [[texture(0)]]) {
        float2 px = spotOf(in.position, v);
        return above(ground(px, v, pet), sky(px, v));
    }

    // 掷出 20：二十个面，一面一片光，从骰子里推出去。不做放射线
    fragment float4 srWinFan(WinOut in [[stage_in]], constant float4 *v [[buffer(0)]]) {
        float2 px = spotOf(in.position, v), q = float2(px.x - v[10].x, v[10].y - px.y); int look = int(v[3].x + 0.5);
        float W = v[3].z, beams = v[11].x, spin = v[11].y, glo = v[1].z, a = atan2(q.y, q.x) / 6.2832 * 20.0 + spin, k0 = floor(a), dk = 0.0; float3 c = float3(0.0), cA = v[7].rgb, cF = v[8].rgb;
        for (int j = -1; j <= 1; j++) {
            float k = k0 + float(j), m = M(k, 20.0), h = H(float2(m, 2.0)), h2 = H(float2(m, 7.0)), h3 = H(float2(m, 12.0)), g = (k + 0.5 - spin) / 20.0 * 6.2832;
            float ro = W * (0.26 + 0.92 * fract(m * 0.618 + h * 0.2)) * (1.0 - exp(-beams * (2.6 + 2.2 * h2))); float2 w = q - float2(cos(g), sin(g)) * ro;
            float sz = ro * 0.105 * (0.75 + 0.5 * h3) + 1.0, d = gon(w, 3.0, -g + (h2 - 0.5) * (1.0 + beams * 1.4) + 3.1416) - sz, b;
            if (look == 1) { b = step(d, 0.0) * (0.62 + 0.3 * h); dk = max(dk, step(0.0, d) * exp(-max(d, 0.0) / 5.0) * 0.3 * glo); }
            else if (look == 3) { b = exp(-d * d / 3.0) * 1.25 + exp(-abs(d) / 9.0) * 0.3; }
            else if (look == 0) { b = exp(-d * d / 14.0) * (grain(w + m * 37.0, 2.8, 0.12) * 1.9 + 0.16) + step(d, 0.0) * grain(w + m * 17.0, 4.4, 0.45) * 0.75; }
            else {
                float2 r = float2(cos(g), sin(g)); float sd = dot(w, float2(-r.y, r.x)) + dot(w, r) * (h - 0.5) * 0.7, ins = S(0.7, -0.7, d);
                b = ins * mix(0.10, 0.34, S(-0.6, 0.6, sd)) + ins * exp(-abs(sd) / 0.8) * 0.35 + exp(-d * d / 1.6) * 0.85 + exp(-max(d, 0.0) / 5.0) * 0.10;
            }
            c += mix(cA, cF, 0.15 + 0.4 * h3) * b * (0.55 + 0.45 * h);
        }
        return float4(c * glo * (look == 1 || look == 2 ? 0.62 : 1.0), clamp(dk, 0.0, 1.0));
    }

    // 空气：骰子周围的光晕、放开那一下
    fragment float4 srWinAir(WinOut in [[stage_in]], constant float4 *v [[buffer(0)]]) {
        float2 px = spotOf(in.position, v); float d = distance(px, v[10].xy), x = d / max(v[4].w, 1.0);
        float3 cA = v[7].rgb, c = cA * v[9].w * (0.62 * exp(-x * x * 0.9) + 0.3 * exp(-x * 0.85)) * mix(1.0, 0.16 + 0.84 * S(0.55, 1.05, x), v[10].w)
            + mix(cA, v[8].rgb, 0.25) * v[10].z * exp(-d / v[3].z * 2.3);
        c += v[8].w * v[9].w * (mix(v[8].rgb, float3(1.0), 0.6) * 1.5 * exp(-max(x - 1.05, 0.0) * 3.2) + v[8].rgb * 0.42 * exp(-max(x - 1.0, 0.0) * 0.9));
        return float4(c / (1.0 + 0.55 * c), 0.0);
    }

    static float4 toClip(float2 at, constant float4 *v) {
        float2 size = v[3].zw + v[12].w * 2.0, p = (at + v[12].w) / size;
        return float4(p.x * 2.0 - 1.0, 1.0 - p.y * 2.0, 0.0, 1.0);
    }
    static float2 seen(float x, float y, float depth, constant float4 *v) {
        float k = v[12].z / max(depth, 0.5); return float2(v[3].z * 0.5 + (x - v[11].w) * k, v[12].x + (v[15].z - y) * k);
    }

    // 宠物身上：朝着你那颗的一边亮、有一道边光，脚边映着自己那颗。它那一层已经整个暗过一遍，这里只补上每一点差多少；骰子挡着的地方不画
    struct PetOut { float4 position [[position]]; };
    vertex PetOut srWinPet(uint id [[vertex_id]], constant float4 *v [[buffer(0)]]) {
        float k = v[21].z, wide = (v[19].x * 0.5 * max(v[20].x, 1.0) + abs(v[20].z) * v[19].z * 1.3) * k, up = (v[19].w + v[19].y * v[20].y) * k;
        PetOut o; o.position = toClip(float2(v[21].x + ((id & 1) == 0 ? -wide : wide), v[21].y + (id < 2 ? -up : 0.14 * v[19].y * k)), v); return o;
    }
    static float4 petLight(float2 px, constant float4 *v, texture2d<float> pet) {
        float2 u = petAt((px.x - v[21].x) / v[21].z, (v[21].y - px.y) / v[21].z, v), dir = float2(v[22].x * v[20].w, v[22].y);
        float4 c = pet.sample(petSampler, float2(u.x, 1.0 - u.y), level(0.0)); float2 e2 = u + dir * float2(0.01886, 0.01996), q = (u * 560.0 - float2(40.0, 26.0)) / float2(480.0, 508.0); float next = pet.sample(petSampler, float2(e2.x, 1.0 - e2.y), level(0.0)).a;
        if (c.a < 0.12 || u.x < 0.0 || u.x > 1.0 || u.y < 0.0 || u.y > 1.0) return float4(0.0);
        float3 own = c.rgb / c.a, cA = v[7].rgb, cB = v[9].rgb; float on = v[22].z, hers = v[22].w;
        float g = clamp(0.55 + dot(q - 0.5, dir) * 0.9, 0.0, 1.25), h = clamp(1.1 - length(q - float2(0.5 + dir.x * 0.42, 0.08)) * 1.5, 0.0, 1.0), k = clamp(on * g + hers * h, 0.0, 1.0);
        float want = 1.0 - v[0].x * (1.0 - k), now = max(0.02, 1.0 - v[21].w);
        float3 add = own * (cA * on * g * 0.5 + cB * hers * h * 0.5 + max(0.0, want - now)) + mix(cA, v[8].rgb, 0.4) * max(c.a - next, 0.0) * on * 0.75;
        float open = S(v[4].w * 0.92, v[4].w, distance(px, v[10].xy)) * S(v[23].z * 0.92, v[23].z, distance(px, v[23].xy));
        return float4(add, max(0.0, 1.0 - want / now)) * c.a * open;
    }
    fragment float4 srWinPetLight(PetOut in [[stage_in]], constant float4 *v [[buffer(0)]], texture2d<float> pet [[texture(0)]]) { return petLight(spotOf(in.position, v), v, pet); }

    // 骰子的光染到毛上（网页 run.js 的 DYE_FS）：轮廓鼓起来，一缕一缕的明暗当成高低，照出来是毛，不是盖一层色。常量见 SRPetDye.slots：
    // 4 你那颗在哪、多亮 ｜ 5 它那颗 ｜ 6 宠物 x z、朝人转了多少 ｜ 7 你那颗的颜色、没照到的地方暗多少 ｜ 8 它那颗的颜色
    static float4 furAt(float2 u, texture2d<float> pet, float l) { float4 c = pet.sample(petSampler, float2(u.x, 1.0 - u.y), level(l)); return float4(c.rgb / max(c.a, 0.004), c.a); }
    static float furLum(float2 u, texture2d<float> pet, float l) { float4 c = furAt(u, pet, l); return dot(c.rgb, float3(0.3, 0.59, 0.11)) * c.a; }
    static float3 lampOn(float4 P, float3 c, float R, float3 w, float3 rt, float3 nm, float3 n, float3 own, float l, float ed) {
        float3 v = P.xyz - w, d = float3(dot(v, rt), v.y, dot(v, nm)); float r = length(d); d /= max(r, 0.01);
        float wr = clamp((dot(n, d) + 0.18) / 1.18, 0.0, 1.0), at = 1.0 / (1.0 + pow(r / R, 3.4)) * exp(-max(0.0, w.y - P.y - 1.2) / 2.3);
        float side = max(0.0, dot(normalize(n.xy + 0.0001), normalize(d.xy + 0.0001))) * ed;
        return c * P.w * at * (wr * wr * (own * 0.95 + float3(l) * 0.75 + 0.05) + side * (0.45 + l) * 1.1);
    }
    static float4 dyed(float2 px, constant float4 *v, texture2d<float> pet) {
        float2 g = float2(px.x - v[21].x, v[21].y - px.y) / v[21].z, u = petAt(g.x, g.y, v);
        if (u.x < 0.0 || u.x > 1.0 || u.y < 0.0 || u.y > 1.0) return float4(0.0);
        float4 t = furAt(u, pet, 0.0); if (t.a < 0.12) return float4(0.0);
        float2 e = float2(0.00446, 0.00454), b = float2(0.0386, 0.0390), ex = float2(e.x, 0.0), ey = float2(0.0, e.y), bx = float2(b.x, 0.0), by = float2(0.0, b.y);
        float l = furLum(u, pet, 0.0);
        float2 k = float2(furLum(u + ex, pet, 0.0) - furLum(u - ex, pet, 0.0), furLum(u + ey, pet, 0.0) - furLum(u - ey, pet, 0.0));
        float2 a = float2(furAt(u + bx, pet, 0.0).a - furAt(u - bx, pet, 0.0).a, furAt(u + by, pet, 0.0).a - furAt(u - by, pet, 0.0).a);
        float3 n = normalize(float3(-a * 1.05 - k * 2.6, 0.62)), right = float3(cos(v[6].z), 0.0, -sin(v[6].z)), nm = float3(sin(v[6].z), 0.0, cos(v[6].z));
        float3 w = float3(v[6].x, g.y, v[6].y) + right * g.x, rt = right * v[20].w; float ed = clamp(length(a), 0.0, 1.0);
        float3 one = lampOn(v[4], v[7].rgb, 9.5, w, rt, nm, n, t.rgb, l, ed), o = one + lampOn(v[5], v[8].rgb, 4.4, w, rt, nm, n, t.rgb, l, ed);
        o *= 0.45 + S(0.05, 0.6, l); o = 0.78 * (1.0 - exp(-o * 0.95));
        float om = max(o.r, max(o.g, o.b)), hue = clamp((length(v[7].rgb - float3(1.0, 0.48, 0.16)) - 0.05) * 3.6, 0.0, 1.0) * S(0.0, 0.55, max(one.r, max(one.g, one.b)));
        return float4(o * t.a, clamp(v[7].w * (1.0 - clamp(om * 1.6, 0.0, 1.0)) + mix(0.50, 0.74, step(0.9, v[7].r) * step(v[7].g, 0.4)) * hue, 0.0, 0.8) * t.a);
    }
    fragment float4 srWinDye(PetOut in [[stage_in]], constant float4 *v [[buffer(0)]], texture2d<float> pet [[texture(0)]]) { return dyed(spotOf(in.position, v), v, pet); }

    // 一格一格，平躺在地上；冲过去的那几格立在空中，朝着人。cells：x、多远、第几格、多高
    struct StepOut { float4 position [[position]]; float2 u; float n [[flat]]; };
    vertex StepOut srWinStep(uint id [[vertex_id]], uint which [[instance_id]], constant float4 *v [[buffer(0)]], constant float4 *cells [[buffer(1)]]) {
        float4 c = cells[which]; float depth = max(c.y - v[11].z, 0.5), n = c.z;
        float size = v[14].w * (1.0 + 0.22 * v[13].w * step(v[13].z, n + 0.5)), s = size * depth / v[12].z;
        float2 k = float2((id & 1) == 0 ? -1.0 : 1.0, id < 2 ? -1.0 : 1.0);
        StepOut o; o.position = toClip(c.w > 0.0 ? seen(c.x, c.w, depth, v) + float2(k.x, -k.y) * size : seen(c.x + k.x * s, 0.09, depth + k.y * s * 1.55, v), v); o.u = k; o.n = n; return o;
    }
    fragment float4 srWinStepLight(StepOut in [[stage_in]], constant float4 *v [[buffer(0)]]) {
        // 亮的是实心，没走到的是空心：关掉颜色，看实和空就知道走了几格、差几格。底是浅的，外面压一圈深边
        float2 u = in.u, w = abs(u); float n = in.n, head = v[13].x, bk = v[13].y, need = v[14].z, op = v[14].x, bright = v[14].y, pale = v[15].x, d = length(u); int look = int(v[3].x + 0.5);
        float isRoad = step(n, need - 0.5), past = 1.0 - isRoad;
        float l = max(clamp(head - n, 0.0, 1.0), clamp(n + 1.0 - (need - bk), 0.0, 1.0) * step(0.001, bk) * isRoad), m = step(v[13].z, n + 0.5) * isRoad * v[13].w;
        float q = look == 1 ? max(w.x * 0.9 + w.y * 0.5, w.y) / 0.60 : look == 3 ? max(w.x * 0.80, w.y) / 0.56 : d / 0.60, aa = max(fwidth(q), 0.02);
        float on = S(1.0 + aa, 1.0 - aa, q * mix(1.0, 1.12, past)), ring = S(1.0 + aa, 1.0 - aa, q) * S(0.60 - aa, 0.60 + aa, q), h = exp(-d * d * 3.0);
        float ahead = max(head - n - 1.0, 0.0), behind = max(n - (need - bk), 0.0), hot = max(exp(-ahead * ahead * 0.12) * step(n, head), bk > 0.0 ? exp(-behind * behind * 0.08) : 0.0);
        float3 cA = v[7].rgb, cF = v[8].rgb, cU = pale > 0.5 ? float3(0.114, 0.141, 0.188) : float3(1.0);
        float a = ring * (1.0 - l) * mix(0.46, 0.95 + 0.05 * sin(v[3].y * 3.0 + n), m) * (1.0 - past);
        float3 o = mix(cU, float3(1.0, 0.29, 0.196), 0.30 * m) * a;
        a = max(a, S(1.3 + aa, 1.3 - aa, q) * (1.0 - l) * (1.0 - past) * (1.0 - pale) * 0.62);
        float3 hc = mix(mix(mix(cA, cF, 0.18), float3(1.0), 0.45 * hot), cF * 0.30, pale); float eg = S(1.35 + aa, 1.35 - aa, q) * l * (1.0 - pale), dark = eg * (0.55 + 0.4 * pale);
        o = mix(o, cF * 0.16, dark * (1.0 - on)); a = max(a, dark);
        o = mix(o, hc * mix(mix(0.62, 1.0, clamp(bright, 0.0, 1.0)), 1.0, pale), on * l); a = max(a, on * l);
        o += cF * h * l * bright * (0.30 + 0.45 * hot) * (1.0 - on) * (1.0 - 0.8 * pale);
        return float4(o * op, clamp(a, 0.0, 1.0) * op);
    }

    // 尘和雪。每粒两组数：往哪飞 xyz ｜ 四个随机数
    struct DustOut { float4 position [[position]]; float size [[point_size]]; float glow; float hue; };
    vertex DustOut srWinDust(uint id [[vertex_id]], constant float4 *v [[buffer(0)]], constant float4 *grains [[buffer(1)]]) {
        float3 dir = grains[id * 2].xyz; float4 q = grains[id * 2 + 1]; float t = v[0].w, o, s; float3 A = float3(v[4].x, v[4].z, v[4].y), p; int look = int(v[3].x + 0.5);
        if (look == 2) {
            float r = 3.0 + q.x * 46.0, b = v[7].w * pow(r / 150.0, 0.4545), k = t - b - q.y * 0.05, up = (4.0 + 7.0 * q.z) * (1.0 - q.x * 0.35);
            p = A + float3(dir.x, 0.0, dir.z) * (r + (1.5 + 3.0 * q.w) * max(k, 0.0)); p.y = 0.1 + up * k - 6.5 * k * k;
            o = step(0.0, k) * step(0.0, p.y) * S(0.0, 0.05, k) * 0.95; s = 0.34 + 0.5 * q.w;
        } else {
            float e = 1.0 - exp(-t * (1.6 + 2.6 * q.y)); p = A + dir * (2.0 + 34.0 * q.x * e) + float3(sin(t * 0.5 + q.w * 6.0), cos(t * 0.4 + q.z * 6.0), 0.0) * 0.15 * t;
            o = S(0.0, 0.04, t) * (0.42 + 0.58 * exp(-t * 1.4)) * (0.45 + 0.55 * sin(q.w * 9.0 + t * 5.0)); s = 0.16 + 0.42 * q.z * q.z;
        }
        float depth = -p.z - v[11].z; if (depth < 4.0) o *= 0.25;
        if (v[8].w > 0.5 && distance(seen(p.x, p.y, max(depth, 0.5), v), v[10].xy) < v[4].w * 1.05) o = 0.0;   // 掷出 20 的碎光不飘到数字前面
        DustOut out; out.position = depth > 0.5 ? toClip(seen(p.x, p.y, depth, v), v) : float4(2.0, 2.0, 0.0, 1.0);
        out.size = clamp(s * v[12].z / max(0.5, depth), 0.75, 13.0) * v[12].y; out.glow = o; out.hue = q.x; return out;
    }
    fragment float4 srWinDustLight(DustOut in [[stage_in]], float2 at [[point_coord]], constant float4 *v [[buffer(0)]]) {
        float d = length(at - 0.5) * 2.0; return float4(max(float3(0.0), mix(v[7].rgb, v[18].rgb, in.hue * 0.6) * S(1.0, 0.15, d) * in.glow * v[15].y), 0.0);
    }

    // 脚下扬起来的一小撮：对面那颗灭的时候一团，宠物愣住的时候三团
    struct PuffOut { float4 position [[position]]; float2 u; float4 color; };
    vertex PuffOut srWinPuff(uint id [[vertex_id]], uint which [[instance_id]], constant float4 *v [[buffer(0)]]) {
        bool his = which == 0; float t = his ? v[16].x : v[16].y, i = float(which), k = his ? 0.5 : 1.0; float2 at = his ? v[5].xy : v[6].xy;
        float3 r = float3(H(float2(i, 3.0)), H(float2(i, 5.0)), H(float2(i, 8.0))), go = float3((r.x - 0.5) * 5.0, 1.5 + r.y * 2.4, (r.z - 0.5) * 4.0);
        float3 p = float3(at.x + (r.y - 0.5) * 1.5 + go.x * t, max(0.2, (his ? 0.7 : 0.3) + go.y * t - 3.5 * t * t), at.y + (r.x - 0.5) + go.z * t);
        float depth = max(-p.z - v[11].z, 0.5), size = (0.8 + t * 2.6) * k * 0.5 * v[12].z / depth; float2 q = float2((id & 1) == 0 ? -1.0 : 1.0, id < 2 ? -1.0 : 1.0);
        PuffOut o; o.position = toClip(seen(p.x, p.y, depth, v) + q * size, v); o.u = q;
        o.color = float4(his ? v[9].rgb : v[17].rgb, t < 0.0 || t > 0.6 ? 0.0 : clamp(0.7 - t * 1.2, 0.0, 1.0)); return o;
    }
    fragment float4 srWinPuffLight(PuffOut in [[stage_in]]) { float a = S(1.0, 0.0, length(in.u)) * in.color.a; return float4(in.color.rgb * a, a); }
    """
}
#endif
