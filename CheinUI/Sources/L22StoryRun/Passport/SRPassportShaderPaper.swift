#if canImport(UIKit)
/// 纸本：book.js 的 FS。贴图：0 平时的页，1 盖过章的页，3 光扫过去会亮起彩色的线（只用透明那一层）。
extension SRPassportShader {
    static let paper = """
    namespace paper {
    static float4 plate(Out i, constant float4 *K_) {
        float2 l = i.l; float d = rr(l, uB.xy + uB.z, uB.w + uB.z), a = cover(d), e = sm(-2.4, -0.4, d), q = dot(normalize(l - clamp(l, -uB.xy + uB.w, uB.xy - uB.w) + 1e-4), normalize(L.xy));
        float3 c = float3(0.090, 0.026, 0.135) + float3(0.30, 0.22, 0.44) * e * max(q, 0.0); c *= 1.0 - 0.55 * cards(l, K_);
        return float4(c * a, a);
    }
    static float4 side(Out i, constant float4 *K_) {
        float3 n = normalize(i.n); float l = 0.50 + 0.62 * max(dot(n, L), 0.0) + 0.22 * max(n.z, 0.0); float3 c = uTint.rgb * l;
        if (uTint.w > 0.5) c *= 0.88 + 0.12 * step(0.5, fract(i.u.y * 5.0)); else c += float3(0.20, 0.15, 0.32) * sm(0.72, 1.0, 1.0 - i.u.y);
        return float4(c, 1.0);
    }
    static float4 lining(Out i, constant float4 *K_) { float a = cover(rr(i.l, uB.xy - 0.6, uB.w)); return float4(float3(0.66, 0.64, 0.76) * a, a); }
    // 封面：线自己发亮，光扫过去更亮
    static float4 front(Out i, constant float4 *K_, texture2d<float> T_) {
        float2 l = i.l; float d = rr(l, uB.xy + uB.z, uB.w + uB.z), a = cover(d); float3 c = at(T_, i.u).rgb;
        float s = band(float2(l.x, abs(l.y) - uB.y * 0.5), -i.n, K_), g = exp(-s * s / 0.028), b = max(c.r, max(c.g, c.b)); c *= 1.0 + b * (0.35 + 2.1 * g); c += mix(float3(0.24, 0.16, 0.40), rain(s * 1.6) * 0.42, 0.5) * g * (0.20 + b * 0.7);
        float lit = clamp(dot(normalize(-i.n), L) / 0.62, 0.45, 1.15); c *= lit; c += float3(0.42, 0.34, 0.62) * sm(-2.0, -0.5, d) * 0.5;
        return float4(c * a, a);
    }
    static float4 page(Out i, constant float4 *K_, texture2d<float> ink, texture2d<float> stamped, texture2d<float> shine) {
        float2 l = i.l; float W = uB.x * 2.0, d = rr(l, uB.xy, uB.w), a = cover(d), y = abs(l.y) / W;
        float2 u = float2(l.x / W + 0.5, l.y < 0.0 ? 1.0 + l.y / uB.y : l.y / uB.y); float3 n = normalize(i.n); if (uWt.w > 0.5) n = -n;
        float3 c = at(ink, u).rgb; float2 o = l - uSeal.xy; float mark = 0.0;
        if (uSeal.z > 0.0) {   // 墨从章底下往外洇，边上不齐
            float4 s = at(stamped, u); float3 full = c * (1.0 - s.a) + s.rgb; float in_ = 1.0 - sm(uSeal.z - 5.0, uSeal.z, length(o) + (bn(l * 0.32) - 0.5) * 5.0);
            mark = sm(0.08, 0.35, length(full - c)) * in_; c = mix(c, full, in_);
        }
        float lam = clamp(dot(n, L), 0.0, 1.0) / uK.z; c *= mix(1.0, min(lam, 1.25), 0.62); c *= 1.0 - 0.30 * exp(-y / 0.007) - 0.10 * exp(-y / 0.034);
        float s = band(l, n, K_), g = exp(-s * s / 0.050); c *= mix(float3(1.0), 0.86 + 0.28 * rain(s), uW.z); c *= 0.975;
        float pa = sm(0.42, 0.84, dot(c, float3(0.3, 0.5, 0.2))); c += (float3(1.03, 1.02, 1.0) - c) * g * uW.y * (0.16 + 1.05 * pa);   // 纸是亮的，墨是哑的
        float f = flash(l, K_), e = exp(-f * f / 0.016), w = exp(-f * f / 0.045), m = at(shine, u).a, dry = sm(0.40, 0.62, dot(c, float3(0.3, 0.5, 0.2)));
        c *= 1.0 - 0.13 * uK.w * (1.0 - w); c += (1.05 - c) * e * 0.72 * pa; float3 hu = rain(f * 1.5 + l.x / W * 0.5 + 0.55); hu = float3(0.10, 0.08, 0.16) + hu * float3(0.86, 0.72, 0.92); c = mix(c, hu, clamp(m * 1.25 * w, 0.0, 0.74) * dry); c *= mix(float3(1.0), 0.92 + 0.15 * hu, w * 0.6);
        if (uWt.x > 0.0 && mark > 0.0) {   // 湿墨：中间一片反光慢慢退
            float bl = bn(l * 0.11 + 3.0), wt = uWt.x * mark * (1.0 - 0.8 * sm(uWt.x - 0.25, uWt.x + 0.12, bl * 0.7 + 0.15)), q = (l.x * 0.6 + l.y * 0.8) / W - 0.62;
            c *= 1.0 - 0.34 * wt; c += float3(0.80, 0.86, 1.0) * wt * exp(-q * q * 26.0) * (0.10 + 0.62 * sm(0.35, 0.8, bl));
        }
        float k = cards(l, K_); if (uF.w > 0.5) k = 1.0 - (1.0 - k) * (1.0 - 0.56 * slab(i.p.xy, 0.0, 1.5, K_) * uO.w); c *= mix(float3(1.0), float3(0.34, 0.31, 0.52), k * 0.86);
        if (uF.w > 0.5) c = mix(c, float3(24.0, 10.0, 52.0) / 255.0, shade(shadeAt(o, K_), 0.92, 0.8, 0.3) * uTool.y);
        c *= 1.0 - 0.06 * sm(-1.6, 0.0, d); c += 0.05 * sm(-1.8, -0.4, d) * step(l.x + l.y, 0.0); c *= uWt.y; c *= mix(float3(0.62, 0.56, 0.72), float3(1.0), under(l.y, K_) * 1.6 - 0.6);
        return float4(c * a, a);
    }
    static float4 thing(Out i, constant float4 *K_, texture2d<float> T_) {
        float4 t = at(T_, i.u); float3 n = normalize(i.n); if (uD.w < 0.0) n = -n;
        t.rgb *= under(i.l.y, K_); float s = band(i.l, n, K_), g = exp(-s * s / 0.050), lam = clamp(dot(n, L), 0.0, 1.0) / uK.z, f = flash(i.l, K_);
        t.rgb *= mix(1.0, min(lam, 1.2), 0.45); t.rgb += (t.a - t.rgb) * g * uGo.x; t.rgb += (t.a - t.rgb) * exp(-f * f / 0.016) * 0.34;
        return t * uTint.w;
    }
    }
    """
}
#endif
