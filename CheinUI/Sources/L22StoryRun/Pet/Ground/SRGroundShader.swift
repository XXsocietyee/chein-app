#if canImport(UIKit)
import Foundation

/// 地面的着色器，照 stage.js 的 FSH 翻过来。写成字符串，运行时编译，不加 .metal 文件。
/// 常量一律四个一组，免得两边对齐方式不一样：
///  0 k t pool patchAlpha ｜ 1 wet rain snow sun ｜ 2 neon light tooth _ ｜ 3 patchColor _
///  4 lit push ｜ 5 ink pan ｜ 6 accent width ｜ 7 accent2 height ｜ 8 die.xz pet.xz ｜ 9 paperOrigin.xz scroll focal
/// 10–13 四圈波 x z age strength ｜ 14 horizon pixelsPerPoint eye melt ｜ 15、16 车辙 x half sway phase ｜ 17 车辙 bend
/// 18 纸的本色 _ ｜ 19 远处的底色、纸城暗下去多少
/// 有场景图时走 srGroundSceneFragment，花纹一概不画，另带一组数：
///  0 图在屏上的 x y 宽 高 ｜ 1 影子往哪倒 x 远、多长、多实 ｜ 2 多软 宠物多高 宠物在不在 骰子多大 ｜ 3 骰子照亮的那一层 rgb、有没有水洼
///  4 远处那颗脚下 x z、半径几个单位、多亮 ｜ 5 它往人这边反的那一片什么颜色、有没有
enum SRGroundShader {
    static let slots = 20, sceneSlots = 6
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    static float H(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
    static float N(float2 p) {
        float2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
        return mix(mix(H(i), H(i + float2(1.0, 0.0)), f.x), mix(H(i + float2(0.0, 1.0)), H(i + float2(1.0, 1.0)), f.x), f.y);
    }
    static float4 over(float4 A, float3 c, float a) {
        a = clamp(a, 0.0, 1.0);
        float n = a + A.a * (1.0 - a);
        float3 q = mix(A.rgb * A.a, c, a);
        return float4(n > 0.0001 ? q / n : q, n);
    }
    static float seam(float x, float wd) {
        float f = abs(fract(x - 0.5) - 0.5), q = fwidth(x);
        return (1.0 - smoothstep(wd, wd + q * 1.3, f)) * clamp(wd * 2.6 / max(q, 0.0001), 0.0, 1.0);
    }
    // 星尘地上的细颗粒：一格一粒，太远了一个像素盖住好几格就跟着糊、跟着淡
    static float grain(float2 p, float s, float r, float den, float sp, float t) {
        float2 q = p * s, a = float2(fwidth(q.x), fwidth(q.y)), i = floor(q), f = fract(q) - 0.5, j = float2(H(i + 1.7), H(i + 9.2)) - 0.5;
        float b = H(i + 4.4);
        if (b > den) return 0.0;
        float ax = max(r, a.x * 0.8), ay = max(r, a.y * 0.8);
        float2 g = (f - j * 0.7) / float2(ax, ay);
        return exp(-dot(g, g) * 1.6) * clamp(r * r / (ax * ay) * 3.0, 0.0, 1.0) * (0.55 + 0.45 * sin(t * sp + b * 90.0));
    }
    static float glow(float2 p, constant float4 *v) {
        float2 a = (p - v[8].xy - float2(0.0, -1.6)) / float2(3.3, 5.4), b = (p - v[8].zw - float2(0.0, -3.0)) / float2(9.0, 11.0);
        return max(exp(-dot(a, a)), exp(-dot(b, b)) * 0.9);
    }
    static float rings(float2 p, constant float4 *v) {
        float sum = 0.0;
        for (int i = 10; i < 14; i++) {
            float a = v[i].z;
            if (a >= 0.0 && a <= 1.0) {
                float w = (length(p - v[i].xy) - a * 13.0) / (0.25 + a * 0.9);
                sum += v[i].w * exp(-w * w) * (1.0 - a);
            }
        }
        return sum;
    }
    static float meltAt(float below, constant float4 *v) { float q = clamp(below / v[14].w, 0.0, 1.0); return q * q * (3.0 - 2.0 * q); }

    // 宠物模式那条路，照 play3d.js 的 GFS 一句一句翻。kind：0 纸 1 石板 2 雪 3 太空。
    static float B(float2 p) { return N(p) * 0.5 + N(p * 2.1 + 7.0) * 0.3 + N(p * 4.3 + 3.0) * 0.2; }
    static float ln(float x, float q, float wd) { return (1.0 - smoothstep(wd, wd + q * 1.2, x)) * clamp(wd * 2.4 / max(q, 0.0001), 0.0, 1.0); }
    static float ridge(float a, float w) { return (a > 0.0 ? smoothstep(0.0, 0.004, a) * (1.0 - smoothstep(0.0, w, a)) : 0.0) - (a < 0.0 ? smoothstep(0.0, 0.004, -a) * (1.0 - smoothstep(0.0, w, -a)) : 0.0); }
    static float3 road(float2 p, float d, float below, float t, float kind, float3 g1, float3 g2, float3 sky) {
        // 求变化率的几句不能放在分支里。
        float r = floor(p.y / 3.0);
        float2 q = float2(p.x / 4.5 + (r - 2.0 * floor(r / 2.0)) * 0.5, p.y / 3.0), w = float2(fwidth(p.x / 4.5) * 4.5, fwidth(q.y) * 3.0);
        if (below <= 0.0 || kind > 2.5) return sky;
        float far = smoothstep(14.0, 150.0, d);
        float3 c;
        if (kind < 0.5) {
            float n = B(p * 0.35), fb = N(float2(p.x * 9.0 + N(p) * 3.0, p.y * 1.6)) * N(float2(p.x * 2.0, p.y * 11.0));
            c = mix(g1, g2, 0.18 + 0.30 * n * 0.6 + far * 0.4) - fb * 0.05 * (1.0 - far);
            c += 0.045 * ridge(fract(p.x / 34.0 + 0.5) - 0.5, 0.10) + 0.045 * ridge(fract(p.y / 46.0 + 0.5) - 0.5, 0.08);
        } else if (kind < 1.5) {
            float h = H(float2(floor(q.x), r));
            c = mix(g1, g2, 0.12 + 0.34 * h + far * 0.55) + (N(p * 5.0) - 0.5) * 0.022 * (1.0 - far);
            float2 f = abs(fract(q - 0.5) - 0.5) * float2(4.5, 3.0), e = abs(fract(q + float2(0.022, 0.03) - 0.5) - 0.5) * float2(4.5, 3.0);
            float j = max(ln(f.x, w.x, 0.055), ln(f.y, w.y, 0.055)), hi = max(ln(e.x, w.x, 0.03), ln(e.y, w.y, 0.03));
            c = mix(c, g2 * 0.75, j * 0.85) + hi * 0.05 * (1.0 - j);
        } else {
            float e = 0.35, n = B(p * 0.16), nx = B(p * 0.16 + float2(e * 0.16, 0.0)) - n, nz = B(p * 0.16 + float2(0.0, e * 0.16)) - n;
            c = mix(mix(g2, g1, clamp(0.62 + nx * -9.0 + nz * 7.0, 0.0, 1.0)), g2, far * 0.35);
            float2 s = floor(p * 7.0);
            c += step(0.9965, H(s)) * (0.5 + 0.5 * sin(t * 2.0 + H(s + 3.0) * 40.0)) * 0.5 * (1.0 - smoothstep(10.0, 45.0, d));
        }
        return mix(sky, clamp(c, 0.0, 1.0), 1.0 - smoothstep(70.0, 250.0, d));
    }

    struct GroundOut { float4 position [[position]]; };
    vertex GroundOut srGroundVertex(uint id [[vertex_id]]) {
        GroundOut o; o.position = float4(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0, 0.0, 1.0); return o;
    }

    fragment float4 srGroundFragment(GroundOut in [[stage_in]], constant float4 *v [[buffer(0)]],
                                     texture2d<float> paper [[texture(0)]], texture2d<float> signs [[texture(1)]], texture2d<float> strands [[texture(2)]]) {
        constexpr sampler sheet(address::mirrored_repeat, filter::linear, mip_filter::linear, max_anisotropy(8));
        constexpr sampler tile(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(8));
        constexpr sampler strip(address::clamp_to_edge, filter::linear);
        float2 px = in.position.xy / v[14].y;
        float k = v[0].x, t = v[0].y, pool = v[0].z, wet = v[1].x, snow = v[1].z, sun = v[1].w, neon = v[2].x, light = v[2].y;
        float3 lit = v[4].rgb, ink = v[5].rgb, ac = v[6].rgb, ac2 = v[7].rgb;
        float below = px.y - v[14].x, z = v[14].z * v[9].w / max(below, 0.5), sx = (px.x - v[6].w * 0.5) / v[9].w;
        float2 p = float2(sx * z + v[5].w, -(z + v[4].w) - v[9].z), c = p - v[9].xy;
        if (k > 3.5) return float4(road(p, length(float3(sx * z, v[14].z, z)), below, t, k - 4.0, v[4].rgb, v[5].rgb, v[3].rgb), 1.0);
        float pl = glow(p, v), rg = rings(p, v);
        float2 e1 = (p - v[8].xy - float2(0.0, -1.6)) / float2(3.3, 5.4);
        float4 A = float4(0.0);
        if (k < 0.5) {
            float D = clamp(pl * 1.25 + 0.16, 0.0, 1.0);
            float s = grain(p, 1.1, 0.075, 0.55 * D, 1.1, t) * 0.9 + grain(p + 3.3, 2.3, 0.10, 0.75 * D, 0.7, t) * 0.62 + grain(p + 7.1, 4.7, 0.13, 0.9 * D, 0.4, t) * 0.38;
            A = over(A, lit, pl * pool);
            A = over(A, ink, clamp(s * (0.5 + pl * 0.75) * (1.0 + rg * 3.0), 0.0, 0.95));
            A = over(A, ink, rg * 0.16);
        } else if (k < 1.5) {
            // 一张压一张的手撕纸。每张有自己的明暗和折出来的面；撕开的边露出里面的长纤维，光从左边斜着照，边的右下有一道薄影
            bool pale = light > 0.5;
            float2 u = float2(c.x * 62.2 / 410.0 + 0.5, 1.0 - c.y * 62.2 / 864.0);
            float3 pb = v[18].rgb, tx0 = paper.sample(sheet, u).rgb + (H(floor(u * float2(410.0, 864.0))) - 0.5) * v[2].z / 255.0, col = float3(0.0);
            float D = max(1.0, length(c + float2(0.0, -9.7))), pz = D * D / 5788.0, up = 1.0;
            // 地是平的，一个像素跨多少直接算得出来，不用在循环里问显卡
            float2 stepX = float2(z / v[9].w, 0.0) / v[14].y, stepY = float2(-sx * z, z) / (max(below, 0.5) * v[14].y);
            // 从最上面一张往下找，找到踩着的那张就停，上面几张的影子先记着
            for (int j = 0; j < 6; j++) {
                int i = 5 - j;
                float fi = float(i), y0 = i == 0 ? 99.0 : i == 1 ? -3.2 : i == 2 ? -9.5 : i == 3 ? -19.0 : i == 4 ? -33.0 : -52.0;
                float sl = i == 1 ? 0.20 : i == 2 ? -0.30 : i == 3 ? 0.16 : i == 4 ? -0.12 : 0.22;
                float tn = (N(float2(p.x * 0.42 + fi * 9.0, fi)) - 0.5) * 2.2 + (N(float2(p.x * 1.7, fi * 3.0 + 1.0)) - 0.5) * 0.7 + (N(float2(p.x * 7.0, fi * 5.0)) - 0.5) * 0.22 * (1.0 + pz);
                float s = i == 0 ? 9.0 : y0 - c.y + sl * c.x + tn * (0.55 + pz * 1.6);
                if (s < 0.0) { up *= 1.0 - (0.62 * exp(s / (6.0 * pz + 0.16)) + 0.20 * exp(s / (20.0 * pz + 0.6))) * (pale ? 0.55 : 0.85); continue; }
                // 这一张自己的面：斜着折过几道，每一面朝光多少不一样
                float a = 0.5 + fi * 1.13, ca = cos(a), sa = sin(a);
                float2 e = float2(11.0, 15.0), q = float2(ca * c.x + sa * c.y, ca * c.y - sa * c.x) / e + fi * 3.7, fq = fract(q) - 0.5;
                float2 fw = abs(float2(ca * stepX.x + sa * stepX.y, ca * stepX.y - sa * stepX.x) / e) + abs(float2(ca * stepY.x + sa * stepY.y, ca * stepY.y - sa * stepY.x) / e);
                float fc = H(floor(q) + fi) - 0.5, lx = (0.5 - abs(fq.x)) / max(fw.x, 0.0001), ly = (0.5 - abs(fq.y)) / max(fw.y, 0.0001), sx1 = fq.x > 0.0 ? 1.0 : -1.0, sy1 = fq.y > 0.0 ? 1.0 : -1.0;
                float cr = (exp(-lx * 0.7) * sx1 + exp(-ly * 0.7) * sy1) * 0.5, soft = (exp(-lx * 0.09) * sx1 + exp(-ly * 0.09) * sy1) * 0.5;
                float tone = 0.72 + 0.52 * H(float2(fi, 7.0)) + fc * 0.17 + soft * 0.16, wr = 1.0 - abs(2.0 * N(p * 0.9 + fi * 5.0) - 1.0);
                wr = smoothstep(0.93, 1.0, wr) * (0.4 + 0.6 * N(p * 0.3));
                float3 b = mix(pb, tx0, pale ? 0.75 : 0.25);
                b = pale ? b * (0.80 + 0.26 * tone) + cr * 0.10 - wr * 0.035 : (b * 1.55 + float3(0.030, 0.022, 0.012)) * (0.62 + 0.62 * tone) + float3(1.0, 0.86, 0.66) * (cr * 0.055 + wr * 0.03);
                // 撕边：里面的纸芯是浅的，毛的
                float w = 2.6 * pz + 0.07, fr = N(float2(p.x * 9.0, s / pz * 0.35 + fi)) * 0.6 + N(float2(p.x * 26.0, fi)) * 0.4;
                float rim = i == 0 ? 0.0 : 1.0 - smoothstep(w * (0.05 + 0.5 * fr), w * (0.45 + 1.1 * fr), s);
                b = mix(b, pale ? min(float3(1.0), pb * 1.10 + 0.05) : pb * 1.2 + float3(0.36, 0.31, 0.235), rim * (pale ? 0.85 : 0.72));
                if (i > 0) b *= 1.0 + 0.18 * exp(-s / (9.0 * pz + 0.4));
                col = b * up;
                break;
            }
            float4 fb = strands.sample(tile, float2(c.x / 8.6, -c.y / 12.0));
            col = mix(col, fb.rgb / max(fb.a, 0.01), fb.a * (pale ? 0.75 : 0.62) * (1.0 - smoothstep(16.0, 75.0, D)));
            col *= (pale ? 1.03 : 1.16) - (pale ? 0.10 : 0.34) * smoothstep(-0.4, 0.45, sx); // 斜光：左边亮，往右下暗
            A = over(A, col, 1.0);
            A = over(A, lit, pl * pool * (pale ? 0.8 : 0.62) * (1.0 + 0.25 * N(p * 3.0)));
            // 宠物踩在纸上：脚底一块实影，顺着光往右下拖一条薄影
            float2 f0 = (p - v[8].zw - float2(0.2, 0.35)) / float2(3.6, 1.3), f1 = (p - v[8].zw - float2(2.6, 1.7)) / float2(4.6, 2.3);
            A = over(A, float3(0.05, 0.025, 0.0), max(exp(-dot(f0, f0) * 1.2) * 0.62, exp(-dot(f1, f1) * 1.3) * 0.34) * (pale ? 0.62 : 0.9));
        } else if (k < 2.5) {
            float r1 = (p.x - v[15].x - v[15].z * sin(-p.y * v[17].x + v[15].w)) / v[15].y, r2 = (p.x - v[16].x - v[16].z * sin(-p.y * v[17].x + v[16].w)) / v[16].y;
            float rut = max(exp(-r1 * r1 * r1 * r1), exp(-r2 * r2 * r2 * r2)) * (0.55 + 0.45 * N(p * float2(2.2, 0.9)));
            float lip = max(exp(-pow(abs(abs(r1) - 1.35) / 0.35, 2.0)), exp(-pow(abs(abs(r2) - 1.35) / 0.35, 2.0)));
            float n = N(p * 0.22) * 0.6 + N(p * 0.55 + 4.0) * 0.4 + rut * 0.10, pd = smoothstep(0.42, 0.62, n) * wet;
            A = over(A, float3(0.02, 0.03, 0.05), (1.0 - pd) * (0.20 * wet + 0.05));
            float gl = N(float2(sx * 26.0 + N(p * 0.9) * 1.3, z * 0.10)) * N(float2(sx * 9.0, z * 0.5 + t * 0.12));
            A = over(A, ink, pd * (0.01 + 0.20 * gl));
            if (snow > 0.01) {
                float ee = 0.35, m = N(p * 0.17) * 0.65 + N(p * 0.42) * 0.35;
                float mx = N(p * 0.17 + float2(ee * 0.17, 0.0)) * 0.65 + N(p * 0.42 + float2(ee * 0.42, 0.0)) * 0.35 - m;
                float mz = N(p * 0.17 + float2(0.0, ee * 0.17)) * 0.65 + N(p * 0.42 + float2(0.0, ee * 0.42)) * 0.35 - m;
                float L = clamp(0.5 + (mx * -7.0 + mz * 6.0), 0.0, 1.0);
                A = over(A, float3(0.93, 0.96, 1.0), snow * (0.01 + 0.19 * L));
                A = over(A, float3(0.10, 0.17, 0.28), snow * (1.0 - L) * 0.26);
                A = over(A, float3(0.10, 0.17, 0.28), snow * rut * 0.16);
                A = over(A, float3(0.93, 0.96, 1.0), snow * lip * 0.035);
            }
            if (sun > 0.01) {
                float sh = smoothstep(0.40, 0.60, N(p * 0.13 + float2(t * 0.02, 0.0)) * 0.6 + N(p * 0.31 + 7.0) * 0.4), gr = N(p * 5.0) * 0.5 + N(p * 11.0) * 0.5;
                A = over(A, float3(0.03, 0.07, 0.16), sun * sh * 0.20);
                A = over(A, float3(1.0, 0.95, 0.84), sun * ((1.0 - sh) * 0.09 + 0.05 * gr) + sun * 0.15 * smoothstep(-0.35, 0.5, sx) * smoothstep(14.0, 60.0, z));
            }
            A = over(A, lit, pl * pool);
            A = over(A, ink, clamp(rg, 0.0, 1.0) * 0.5);
        } else {
            float r = floor(p.y / 3.1);
            float2 q = float2(p.x / 4.6 + (r - 2.0 * floor(r / 2.0)) * 0.5, p.y / 3.1);
            float h = H(float2(floor(q.x), r)), jx = seam(q.x, 0.011), jy = seam(q.y, 0.016), j = max(jx, jy);
            A = over(A, float3(0.0), (0.06 + 0.20 * h) * 0.7);
            A = over(A, ink, 0.018 * h);
            A = over(A, ink, (seam(q.x + 0.018, 0.008) + seam(q.y + 0.03, 0.010)) * 0.07 * (1.0 - j));
            A = over(A, float3(0.0), j * 0.55);
            float wob = N(p * 1.7) * 0.05 + h * 0.02 - 0.035;
            float2 s = signs.sample(strip, float2((sx + wob + 0.4) / 0.8, 0.5)).rg;
            float br = (0.35 + 0.65 * N(float2(p.x * 0.7, p.y * 0.9))) * smoothstep(16.0, 60.0, z) * neon * (1.0 - j * 0.6) * (0.25 + 0.75 * wet);
            A = over(A, ac, s.x * br);
            A = over(A, ac2, s.y * br);
            A = over(A, lit, pl * pool);
            A = over(A, mix(ac, float3(1.0), 0.4), clamp(rg, 0.0, 1.0) * 0.42 * (1.0 - j));
        }
        A = over(A, v[3].rgb, min(1.0, exp(-dot(e1, e1)) * 1.25) * v[0].w);
        float a = A.a * (below > 0.0 ? meltAt(below, v) : 0.0);
        return float4(A.rgb * a, a);
    }

    // 场景图上面叠的：踩实的影、顺着主光倒下去的影、骰子照亮的一摊、东西落进水洼的一圈。图本身是底下的图层。
    // 给的颜色里，光是加上去的，不盖住图；影子只写在透明度里。
    static float soft(float r) {
        return r < 0.3 ? mix(1.0, 0.8, r / 0.3) : r < 0.6 ? mix(0.8, 0.32, (r - 0.3) / 0.3) : r < 0.82 ? mix(0.32, 0.08, (r - 0.6) / 0.22) : 0.08 * clamp((1.0 - r) / 0.18, 0.0, 1.0);
    }
    fragment float4 srGroundSceneFragment(GroundOut in [[stage_in]], constant float4 *v [[buffer(0)]], constant float4 *s [[buffer(1)]], texture2d<float> puddles [[texture(0)]]) {
        constexpr sampler strip(address::clamp_to_edge, filter::linear);
        float2 px = in.position.xy / v[14].y;
        float below = px.y - v[14].x;
        if (below <= 0.0) return float4(0.0);
        float z = v[14].z * v[9].w / max(below, 0.5), sx = (px.x - v[6].w * 0.5) / v[9].w;
        float2 p = float2(sx * z + v[5].w, -(z + v[4].w) - v[9].z);
        float lit = 1.0;
        if (s[2].z > 0.001) {
            float tall = s[2].y, seen = s[2].z, k = v[9].w / max(-v[8].w - v[9].z - v[4].w, 0.5), t = tall * k;
            float2 foot = float2(v[6].w * 0.5 + (v[8].z - v[5].w) * k, v[14].x + v[14].z * k - t * 0.008), q = (px - foot) / t;
            // 顺着主光倒下去的一条：脚边最实，到头化掉，越远越散
            float2 way = float2(s[1].x, -s[1].y), a = p - v[8].zw;
            float u = dot(a, way) / (s[1].z * tall), w = abs(a.x * way.y - a.y * way.x) / tall, blur = 2.6 / s[2].x + 0.10 * clamp(u, 0.0, 1.0);
            float fade = u < 0.55 ? mix(1.0, 0.45, clamp(u / 0.55, 0.0, 1.0)) : 0.45 * clamp((1.0 - u) / 0.45, 0.0, 1.0);
            lit *= 1.0 - seen * s[1].w * fade * smoothstep(-0.04, 0.03, u) * (1.0 - smoothstep(0.27 - blur, 0.27 + blur, w));
            // 脚底：一大片淡的，两只脚各一小块实的，贴着脚边一道最黑的
            lit *= 1.0 - seen * 0.50 * soft(length(q / float2(0.56, 0.125)));
            lit *= 1.0 - seen * 0.85 * soft(length((q - float2(0.16, 0.0)) / float2(0.20, 0.045)));
            lit *= 1.0 - seen * 0.85 * soft(length((q + float2(0.16, 0.0)) / float2(0.20, 0.045)));
            lit *= 1.0 - seen * 0.80 * soft(length(q / float2(0.36, 0.036)));
        }
        // 骰子贴地的影由骰子那一层画，这里补顺着主光歪出去的一片软的，和它照亮的那一摊
        float r = s[2].w, rests = v[0].w;
        lit *= 1.0 - rests * s[1].w * 0.9 * soft(length((p - v[8].xy - float2(s[1].x, -s[1].y) * r * 0.75) / (r * float2(1.45, 1.16))));
        float2 e = (p - v[8].xy - float2(0.0, -1.0)) / float2(3.4, 4.6);
        float3 add = s[3].rgb * exp(-dot(e, e)) * rests * lit;
        // 远处那颗往人这边反的一大片：宽、长、淡，中心往外偏，一层软的底，一层照在石子尖上的碎亮点。照小程序 pic.js 的 far、gold
        if (s[5].w > 0.5 && s[4].w > 0.002) {
            float k = v[9].w / max(-s[4].y - v[9].z - v[4].w, 0.5), big = s[4].z * k;
            float2 at = float2(v[6].w * 0.5 + (s[4].x - v[5].w) * k, v[14].x + v[14].z * k), g = px - at;
            float u = length((g - float2(1.3, 3.3) * big) / (big * float2(3.7, 4.9)));
            if (u < 1.0) {
                float dots = smoothstep(0.62, 0.92, N(g / big * float2(14.0, 40.0))) * pow(1.0 - u, 1.5);
                add += (s[5].rgb * 0.15 * exp(-7.0 * u * u) * (1.0 - smoothstep(0.8, 1.0, u)) + mix(s[5].rgb, float3(1.0), 0.45) * 0.34 * dots) * s[4].w * lit;
            }
        }
        if (s[3].w > 0.5) {
            float ring = 0.0;
            for (int i = 10; i < 14; i++) {
                float a = v[i].z;
                if (a < 0.0 || a > 1.0) continue;
                float w = (length(p - v[i].xy) - a * 11.0) / (0.18 + a * 0.6);
                ring += v[i].w * exp(-w * w) * (1.0 - a);
            }
            if (ring > 0.002) add += float3(0.16, 0.17, 0.18) * min(ring, 1.0) * 0.8 * puddles.sample(strip, (px - s[0].xy) / s[0].zw).a;
        }
        return float4(add, 1.0 - lit);
    }

    // 纸本远处那座折纸的城。每个角两组数：x 高 远近 哪一面亮 ｜ 沿纸走了多远 这一处纸多高 编号 第几排
    struct TownOut { float4 position [[position]]; float4 paper; float2 kind; };
    vertex TownOut srGroundTownVertex(uint id [[vertex_id]], constant float4 *v [[buffer(0)]], constant float4 *corners [[buffer(1)]]) {
        float4 m = corners[id * 2], n = corners[id * 2 + 1];
        float far = max(m.z - v[4].w, 0.5), k = v[9].w / far;
        float2 at = float2(v[6].w * 0.5 + (m.x - v[5].w) * k, v[14].x + (v[14].z - m.y) * k);
        TownOut o;
        o.position = float4((at.x / v[6].w * 2.0 - 1.0) * far, (1.0 - at.y / v[7].w * 2.0) * far, 0.0, far);
        o.paper = float4(n.x, m.y, n.y, m.w); o.kind = n.zw;
        return o;
    }
    fragment float4 srGroundTownFragment(TownOut in [[stage_in]], constant float4 *v [[buffer(0)]], texture2d<float> strands [[texture(2)]]) {
        constexpr sampler tile(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(8));
        bool pale = v[2].y > 0.5;
        float2 q = in.paper.xy;
        float top = in.paper.z - q.y, n = in.paper.w, id = floor(in.kind.x + 0.001), k = in.kind.y;
        float3 pb = v[18].rgb, bg = v[19].rgb, c = pale ? pb * mix(0.74, 0.97, n) : (pb * 1.7 + float3(0.03, 0.022, 0.012)) * mix(0.62, 1.45, n);
        float4 f = strands.sample(tile, float2(q.x / 14.0 + id * 0.37, -(q.y / 14.0 + id * 0.37)));
        c = mix(c, f.rgb / max(f.a, 0.01), f.a * 0.35);
        c *= mix(pale ? 0.86 : 0.6, 1.06, smoothstep(0.0, 9.0, q.y));
        float px = fwidth(q.y), e = 1.0 - smoothstep(px * 0.8, px * 2.2 + 0.05, top); // 上沿露出纸的厚薄
        c = mix(c, pale ? min(float3(1.0), pb * 1.08 + 0.06) : pb * 1.3 + float3(0.30, 0.25, 0.18), e * (0.5 + 0.4 * n));
        float2 g = float2(q.x / 1.25, q.y / 1.9), i = floor(g), w = abs(fract(g) - 0.5); // 窗是剪出来的
        float on = step(0.74, H(i + id * 3.1)) * step(w.x, 0.24) * step(w.y, 0.30) * step(1.6, top) * step(1.5, q.y);
        float3 wc = pale ? pb * 0.52 : mix(pb * 0.4, float3(0.86, 0.60, 0.28), step(0.62, H(i + id * 7.7)) * 0.62);
        c = mix(c, wc, on * 0.8);
        c = mix(c, bg, (k < 0.5 ? 0.66 : k < 1.5 ? 0.40 : 0.12) * (pale ? 0.9 : 1.0));
        c = mix(c, bg, smoothstep(12.0, 24.0, q.y) * 0.5);
        return float4(c * (1.0 - v[19].w), 1.0);
    }

    // 一粒一粒的：尘、雪的闪光、空中飘的、脚印。每粒三组数：x 远近 半径 相位 ｜ 出现的门槛 多亮 快慢 种类 ｜ 高 循环多长 _ _
    struct MarkOut { float4 position [[position]]; float2 uv; float4 color; float ring; };
    vertex MarkOut srGroundMarkVertex(uint id [[vertex_id]], uint which [[instance_id]], constant float4 *v [[buffer(0)]], constant float4 *marks [[buffer(1)]]) {
        float4 m = marks[which * 3], n = marks[which * 3 + 1], g = marks[which * 3 + 2];
        float kind = n.w, t = v[0].y, d = m.y, x = m.x, y = 0.0;
        if (g.y > 0.0) { float w = m.y - 6.0 - v[9].z; d = 6.0 + w - g.y * floor(w / g.y); }
        if (kind > 1.5 && kind < 2.5) { float w = g.x + t * n.z; y = w - 24.0 * floor(w / 24.0); x += sin(t / 1.3 + m.w) * 1.43; }
        if (kind > 4.5) {
            float a = m.x + t / 90.0, flat = sqrt(max(0.0, 1.0 - g.x * g.x)), away = -sin(a) * flat * m.y;
            float2 mid = float2(v[6].w * 0.5 + cos(a) * flat * m.y * v[9].w / max(away, 1.0), v[14].x + (v[14].z - g.x * m.y) * v[9].w / max(away, 1.0));
            float2 corner = float2((id & 1) == 0 ? -1.0 : 1.0, id < 2 ? -1.0 : 1.0), at = mid + corner * m.z * v[7].w * 0.5 / max(away, 1.0);
            MarkOut o;
            o.position = away < 1.0 ? float4(2.0, 2.0, 0.0, 1.0) : float4(at.x / v[6].w * 2.0 - 1.0, 1.0 - at.y / v[7].w * 2.0, 0.0, 1.0);
            o.uv = corner; o.color = float4(n.y * (0.8 + n.x * 0.2), n.y * 0.88, n.y * (1.1 - n.x * 0.25), 1.0); o.ring = kind;
            return o;
        }
        float far = d - v[4].w, k = v[9].w / max(far, 0.5);
        float2 at = float2(v[6].w * 0.5 + (x - v[5].w) * k, v[14].x + (v[14].z - y) * k);
        float2 p = float2(x, -d - v[9].z);
        float r = m.z * k, seen = max(r, 0.8), alpha = n.y;
        float3 c = float3(1.0);
        float2 size = float2(seen);
        if (kind < 1.5) {
            float pl = glow(p, v), thin = clamp((r * r) / (seen * seen) * 3.0, 0.0, 1.0), D = clamp(pl * 1.25 + 0.16, 0.0, 1.0);
            alpha *= thin * (0.55 + 0.45 * sin(t * n.z + m.w)) * (1.0 - smoothstep(0.8, 1.0, (d - 6.0) / g.y));
            if (kind < 0.5) { c = v[5].rgb; alpha = n.x > D ? 0.0 : clamp(alpha * (0.5 + pl * 0.75) * (1.0 + rings(p, v) * 3.0), 0.0, 0.95); } else { alpha *= v[1].z; }
        } else if (kind < 2.5) { float look = v[0].x; c = (look > 0.5 && look < 1.5) || (look > 3.5 && look < 4.5) ? float3(1.0, 0.98, 0.94) : look < 0.5 || look > 6.5 ? float3(0.81, 0.84, 1.0) : float3(1.0); }
        else { size = float2(m.z * k, m.z * v[14].z * v[9].w / (max(far, 0.5) * max(far, 0.5))); c = kind > 3.5 ? v[6].rgb : float3(g.z, g.w, n.x); }
        if (kind < 1.5 || kind > 2.5) alpha *= meltAt(at.y - v[14].x, v);
        if (far < 0.8) alpha = 0.0;
        float2 q = float2((id & 1) == 0 ? -1.0 : 1.0, id < 2 ? -1.0 : 1.0);
        float reach = kind > 2.5 ? 1.15 : 1.6;
        float2 s = at + q * size * reach;
        MarkOut o;
        o.position = float4(s.x / v[6].w * 2.0 - 1.0, 1.0 - s.y / v[7].w * 2.0, 0.0, 1.0);
        o.uv = q * reach; o.color = float4(c, alpha); o.ring = kind;
        return o;
    }
    fragment float4 srGroundMarkFragment(MarkOut in [[stage_in]]) {
        float r = length(in.uv), a;
        if (in.ring > 4.5) { return float4(in.color.rgb * exp(-r * r * 4.0) * (1.0 - smoothstep(0.8, 1.0, r)), 0.0); } // 加上去的光
        if (in.ring > 3.5) { a = smoothstep(0.84, 0.90, r) * (1.0 - smoothstep(0.98, 1.05, r)); }
        else if (in.ring > 2.5) { a = 1.0 - smoothstep(0.88, 1.08, r); }
        else { a = exp(-r * r * 1.6); }
        a *= in.color.a;
        return float4(in.color.rgb * a, a);
    }
    """
}
#endif
