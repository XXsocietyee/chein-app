#if canImport(UIKit)
/// 末世：book-survival.js 的 lib 和 make。一盏提灯挂在左上，近处暖，远处冷下去。贴图：0 没盖印的页，1 盖过章的页，都是没打灯的原色，烧穿的一角是透明的。
/// 网页的灯会晃，脚本里没有那几个数，这里取它停稳的位置（uLamp、uS、uBeam 的静止值）。
extension SRPassportShader {
    static let survival = """
    namespace survival {
    // n 是看的人那边的法线。灯罩的几根铁条投出很淡的影
    static float3 lamp(float3 n, float am, float3 vP, constant float4 *K_) {
        float3x3 uM = float3x3(K_[0].xyz, K_[1].xyz, K_[2].xyz); float3 uLamp = float3(-0.78, -1.05, 1.42);
        float W = uB.x * 2.0; float3 d = uLamp * W - vP; float r = length(d) / W, l = max(dot(n, uM * normalize(d)), 0.0); float2 q = vP.xy - uLamp.xy * W; float bar = 1.0 - 0.10 * sm(0.55, 0.95, cos(atan2(q.y, q.x) * 9.0 + uLamp.x * 5.0));
        return mix(float3(0.60, 0.70, 0.84), float3(1.0), sm(3.4, 1.9, r)) * am + float3(1.04, 0.94, 0.76) * l * bar * 1.16 * pow(1.82 / r, 1.05);
    }
    static float4 plate(Out i, constant float4 *K_) {
        float2 vL = i.l; float d = rr(vL, uB.xy + uB.z, uB.w + uB.z) + (vn(vL * 0.9) - 0.5) * 1.1, a = cover(d); float2 u = vL / 2.1; float w = 0.62 + 0.38 * abs(sin(3.1416 * u.x) * sin(3.1416 * (u.y + step(1.0, wrap(floor(u.x), 2.0)))));
        float3 c = mix(float3(0.30, 0.31, 0.19), float3(0.60, 0.56, 0.41), sm(-1.8, -0.2, d) * 0.8 * vn(vL * 0.12)) * w; c *= lamp(normalize(i.n), 0.34, i.p, K_); c *= 1.0 - 0.6 * cards(vL, K_);
        return float4(c * a, a);
    }
    static float4 side(Out i, constant float4 *K_) {
        float3 c = uTint.rgb; if (uTint.w > 0.5) c *= 0.66 + 0.34 * step(0.42, fract(i.u.y * 5.0 + vn(float2(i.u.x * 3.0, i.u.y * 4.0)) * 0.5)); c *= lamp(normalize(i.n), 0.40, i.p, K_);
        return float4(c, 1.0);
    }
    // 烧穿的那一角看见的是后面的帆布封皮
    static float4 lining(Out i, constant float4 *K_) {
        float2 vL = i.l; float d = rr(vL, uB.xy - 0.6, uB.w), a = cover(d), W = uB.x * 2.0; float2 q = vL / W - float2(0.5, uB.y / W), u = vL / 2.1; float r = length(q * float2(0.6, 1.0));
        float3 c = float3(0.60, 0.50, 0.33) * 0.8, k = mix(float3(0.30, 0.31, 0.19), float3(0.56, 0.53, 0.38), vn(vL * 0.10) * 0.6) * (0.55 + 0.55 * abs(sin(3.1416 * u.x) * sin(3.1416 * (u.y + step(1.0, wrap(floor(u.x), 2.0)) * 0.5))));
        k *= mix(1.15, 0.34, sm(0.022, 0.050, r + (q.x + q.y) * 0.12)); c = mix(k, c, step(0.12, r)); c *= lamp(normalize(i.n), 0.36, i.p, K_);
        return float4(c * a, a);
    }
    static float4 front(Out i, constant float4 *K_, texture2d<float> T_) {
        float2 vL = i.l; float d = rr(vL, uB.xy + uB.z, uB.w + uB.z) + (vn(vL * 0.9) - 0.5) * 1.2, a = cover(d); float3 c = at(T_, i.u).rgb; c *= lamp(normalize(-i.n), 0.36, i.p, K_);
        return float4(c * a, a);
    }
    static float4 page(Out i, constant float4 *K_, texture2d<float> ink, texture2d<float> stamped) {
        float2 vL = i.l; float W = uB.x * 2.0, d = rr(vL, uB.xy, uB.w) + (vn(vL * 0.55) - 0.5) * 1.3, a = cover(d), y = abs(vL.y) / W;
        float2 uv = float2(vL.x / W + 0.5, vL.y < 0.0 ? 1.0 + vL.y / uB.y : vL.y / uB.y); float4 t = at(ink, uv); float3 n = normalize(i.n); if (uWt.w > 0.5) n = -n;
        // uGo.w 洇开了几成（1 就是盖好晾干的），uWt.x 多湿，uDim.w 压得多深
        float pen = 0.0, rim = 0.0; float2 rd = vL - uSeal.xy;
        if (uF.w > 0.5 && uSeal.z > 0.0 && uSeal.z < 9e4) {
            float4 b = t; t = at(stamped, uv);
            if (uGo.w < 1.0) {
                float s = clamp(dot(b.rgb - t.rgb, float3(-0.1, 0.8, 0.8)), 0.0, 1.0), th = mix(0.62, -0.2, uGo.w), R = length(rd), e = (R - uSeal.w * 0.985) / W + (vn(vL * 0.33) - 0.5) * 0.010 + (vn(vL * 1.1) - 0.5) * 0.004, w = 0.003 + 0.013 * uGo.w;
                float rg = 1.0 - sm(uSeal.z - W * 0.02, uSeal.z, R + (vn(vL * 0.3) - 0.5) * W * 0.03); pen = s * rg;
                t.rgb = mix(b.rgb, t.rgb, rg * max(sm(th, th + 0.2, s), sm(0.02, 0.10, dot(t.rgb - b.rgb, float3(0.33)))));   // 印里头的铅笔当场就让开
                t.rgb *= mix(float3(1.0), float3(0.74, 0.55, 0.55), pen * uWt.x); t.rgb *= mix(float3(1.0), float3(0.86, 0.36, 0.30), rg * uWt.x * 0.62 * exp(-e * e / (w * w)));   // 湿的时候深一点，边上多出来的墨往纸里爬
            }
        }
        float uRm = 1.16 / 3.0; rim = exp(-pow((length(rd) - uSeal.w * 1.01 * uRm) / (W * 0.016 * mix(0.45, 1.0, uRm)), 2.0)) * uDim.w * step(0.5, uF.w);
        // 折过、攥过的纸：平的地方也不平
        float2 p = vL / W; float f = p.x; n.x += sign(f) * 0.13 * exp(-abs(f) / 0.055); float g = p.y + 0.318; n.y += sign(g) * 0.11 * exp(-abs(g) / 0.05) * step(p.y, -0.02); float2 e = float2(0.012, 0.0), u = p * 5.5;
        float z0 = abs(vn(u) - 0.5) + 0.5 * abs(vn(u * 2.3 + 7.0) - 0.5), zx = abs(vn(u + e.xy * 5.5) - 0.5) + 0.5 * abs(vn((u + e.xy * 5.5) * 2.3 + 7.0) - 0.5), zy = abs(vn(u + e.yx * 5.5) - 0.5) + 0.5 * abs(vn((u + e.yx * 5.5) * 2.3 + 7.0) - 0.5); n = normalize(n + float3(z0 - zx, z0 - zy, 0.0) * 0.62);
        // 盖下去那一下纸陷一圈
        n = normalize(n + float3(rd / max(length(rd), 1.0), 0.0) * rim * 0.9); float3 c = t.rgb * lamp(n, 0.34, i.p, K_); float3x3 uM = float3x3(K_[0].xyz, K_[1].xyz, K_[2].xyz);
        c += float3(1.0, 0.86, 0.72) * pen * uWt.x * 0.22 * pow(max(dot(n, normalize(normalize(uM * float3(-0.78, -1.05, 1.42)) + float3(0.0, 0.0, 1.0))), 0.0), 24.0); c *= 1.0 - 0.34 * exp(-y / 0.007) - 0.13 * exp(-y / 0.036);
        float k = cards(vL, K_); if (uF.w > 0.5) { float q = slab(i.p.xy, 0.0, 1.5, K_) * uO.w; k = 1.0 - (1.0 - k) * (1.0 - 0.62 * q); } c *= mix(float3(1.0), float3(0.27, 0.21, 0.17), k * 0.92);
        if (uF.w > 0.5) c = mix(c, float3(30.0, 16.0, 6.0) / 255.0, shade(shadeAt(rd, K_), 0.9, 0.76, 0.28) * uTool.y);
        c *= 1.0 - 0.16 * sm(-2.4, 0.0, d); c *= uWt.y; c *= mix(float3(0.50, 0.44, 0.38), float3(1.0), under(vL.y, K_) * 1.5 - 0.5);
        if (uWt.w > 0.5) { float3 m = float3(0.80, 0.755, 0.63); c = mix(c, m + (c - m) * 0.42, step(float3(0.0), c - m)); }   // 翻起来的背面，太亮的收一收
        return float4(c * a, t.a * a);
    }
    static float4 thing(Out i, constant float4 *K_, texture2d<float> T_) {
        float4 t = at(T_, i.u); float3 n = normalize(i.n); if (uD.w < 0.0) n = -n; t.rgb *= under(i.l.y, K_); t.rgb *= mix(float3(1.0), lamp(n, 0.40, i.p, K_), 0.86);
        float s = band(i.l, n, K_); t.rgb += (t.a - t.rgb) * exp(-s * s / 0.03) * uGo.x;
        return t * uTint.w;
    }
    }
    """
}
#endif
