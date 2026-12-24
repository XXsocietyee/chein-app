#if canImport(UIKit)
/// 星尘：book-stardust.js 的 LIB、plate、front、side、under、page、card、turn。
/// 页和封皮的贴图是三块版，不是颜色：红 = 银墨，绿 = 烫银，蓝 = 云母和水光；封皮的红是箔边朝不朝光。纸、墨、箔都在这里按灯算。
extension SRPassportShader {
    static let stardust = """
    namespace stardust {
    // 切口朝不朝光：1 朝着灯，-1 背着。网页那边 y 朝上，所以多一个负号
    static float cut(float d) { float2 q = float2(dfdx(d), dfdy(d)); return dot(q / max(length(q), 1e-5), normalize(L.xy)); }
    // 云母：一片片极小的镜子，各朝各的方向，灯走到谁那里谁闪一下
    static float mica(float2 l, float cell, float s, float keep) { float2 g = l / cell, i = floor(g), o = float2(bh(i + 3.0), bh(i + 17.0)) * 0.6 + 0.2; float id = bh(i + 41.0), d = length(g - i - o) * cell; return step(keep, id) * sm(0.52, 0.14, d) * pow(0.5 + 0.5 * cos(6.2832 * (bh(i + 71.0) + s * (1.2 + id))), 26.0); }
    static float3 night(float2 u) { float3 c = mix(float3(0.066, 0.072, 0.196), float3(0.040, 0.084, 0.196), sm(0.1, 0.95, u.x)); c = mix(c, float3(0.090, 0.066, 0.212), sm(0.75, 0.0, length((u - float2(0.0, 1.0)) * float2(1.0, 0.8)))); return c + float3(0.014, 0.020, 0.034) * (vn(u * float2(3.0, 4.0)) - 0.5); }
    // 银：平时是一片安静的灰银，灯到了才白
    static float3 silver(float s, float g, float t) { float e = 0.5 + 0.5 * sin(s * 7.0 + t); return mix(float3(0.68, 0.72, 0.84), float3(0.90, 0.93, 0.99), 0.30 + 0.6 * e) + float3(1.0, 0.98, 0.95) * g * 0.45; }
    // 照片离页多高，影子就落多远、散多开。K_[12] 里存的是高度除以 260
    static float shots(float2 p, constant float4 *K_) {
        float W = uB.x * 2.0, k = 0.0;
        for (int i = 0; i < 2; i++) {
            float4 a = K_[9 + i]; float2 q = i == 0 ? K_[11].xy : K_[11].zw, h = i == 0 ? K_[12].xy : K_[12].zw;
            if (a.z <= 0.0 || h.y <= 0.0) continue;
            float s = 0.0, up = h.x * 260.0;
            for (int j = 0; j < 3; j++) {
                float2 o = j == 0 ? float2(0.034, 0.066) : j == 1 ? float2(0.026, 0.030) : float2(0.005, 0.007);
                float r = j == 0 ? 0.066 : j == 1 ? 0.032 : 0.009, m = j == 0 ? 0.40 : j == 1 ? 0.36 : 0.34;
                float2 l = p - a.xy - o * W - float2(0.5, 0.7) * up; l = float2(l.x * q.x + l.y * q.y, -l.x * q.y + l.y * q.x);
                float R = r * W + up * 0.42; m /= 1.0 + up * (j == 2 ? 0.2 : 0.012); s = 1.0 - (1.0 - s) * (1.0 - m * span(l.x, a.z, R) * span(l.y, a.w, R));
            }
            k = 1.0 - (1.0 - k) * (1.0 - s);
        }
        return k;
    }
    static float4 plate(Out i, constant float4 *K_) {
        float2 l = i.l; float d = rr(l, uB.xy + uB.z, uB.w + uB.z), a = cover(d), e = sm(-2.2, -0.5, d);
        float3 c = float3(0.040, 0.043, 0.110) * (0.85 + 0.4 * vn(l * 1.7)) + float3(0.36, 0.42, 0.62) * e * max(cut(d), 0.0) * 0.6; c *= 1.0 - 0.6 * shots(l, K_);
        return float4(c * a, a);
    }
    // 侧面：纸边烫银，壳是深皮
    static float4 side(Out i, constant float4 *K_) {
        float3 n = normalize(i.n); float l = 0.50 + 0.62 * max(dot(n, L), 0.0) + 0.22 * max(n.z, 0.0); float3 c = uTint.rgb * l;
        if (uTint.w > 0.5) {
            float w = 0.5 + 0.5 * sin(i.l.x * 0.022 + 1.1), fc = dot(n.xy, normalize(L.xy)); c *= (0.40 + 0.34 * w * w) * (1.0 + 0.7 * max(fc, 0.0));
            float ln = i.u.y * 4.0, lw = max(fwidth(ln), 1e-3); c *= 1.0 - 0.52 * sm(0.5 + lw, 0.5 - lw, abs(fract(ln) - 0.5) * 2.0) * sm(1.2, 0.3, lw); c += float3(0.30) * pow(w, 14.0);
        }
        return float4(c, 1.0);
    }
    static float4 lining(Out i, constant float4 *K_) { float a = cover(rr(i.l, uB.xy - 0.6, uB.w)); return float4(float3(0.62, 0.66, 0.78) * a, a); }
    // 细皮的粒子
    static float skin(float2 p) { float2 i = floor(p), f = fract(p); float a = 9.0, b = 9.0; for (int y = -1; y < 2; y++) for (int x = -1; x < 2; x++) { float2 g = float2(float(x), float(y)), o = float2(bh(i + g), bh(i + g + 37.0)); float q = length(g + o - f); if (q < a) { b = a; a = q; } else b = min(b, q); } return sm(0.0, 0.32, b - a); }
    // 封皮：细皮的粒子自己起伏；箔压得比皮低一点，边上有一圈暗、一圈亮
    static float4 front(Out i, constant float4 *K_, texture2d<float> T_) {
        float2 vL = i.l; float d = rr(vL, uB.xy + uB.z, uB.w + uB.z), a = cover(d); float3 t = at(T_, i.u).rgb;
        float2 l = vL * 0.62 + float2(vn(vL * 0.12), vn(vL * 0.12 + 9.0)) * 3.0; float h0 = skin(l), hx = skin(l + float2(0.22, 0.0)), hy = skin(l + float2(0.0, 0.22)); float3 n = normalize(-i.n); float2 b = float2(hx - h0, hy - h0) * float2(-0.42, 0.42);
        float s = band(float2(vL.x, abs(vL.y) - uB.y * 0.5), n, K_), g = exp(-s * s / 0.045), w = mix(0.62, 1.0, exp(-s * s / 0.42)), lit = clamp(dot(normalize(n + float3(b, 0.0)), L) / 0.62, 0.2, 1.6);
        float3 c = mix(float3(0.052, 0.056, 0.150), float3(0.070, 0.082, 0.205), i.u.y) * (0.55 + 0.55 * lit) * (0.70 + 0.30 * h0);
        c += float3(0.30, 0.36, 0.62) * (0.05 + 0.50 * g + 0.16 * w) * pow(clamp(lit - 0.55, 0.0, 1.0), 2.0) * 0.75; c += float3(0.05, 0.06, 0.12) * g; c += float3(0.8, 0.88, 1.0) * mica(vL, 3.1, s, 0.8) * 0.35 * w;
        float f = t.g, rim = t.r * 2.0 - 1.0;   // 网页在这里多取四次算箔边，App 画封皮时算好放在红版里
        float3 m = silver(s * 1.4, g * 1.5, vL.x * 0.01) * (0.62 + 0.42 * w) + rain(s * 1.3 + 0.1) * g * 0.16; m *= 0.97 + 0.06 * bh(floor(vL * 3.0)); m += rim * 0.22; c *= 1.0 - 0.35 * max(-rim, 0.0) * (1.0 - f); c = mix(c, m, f * 0.96);
        float ct = cut(d); c += float3(0.50, 0.56, 0.78) * sm(-2.0, -0.6, d) * max(ct, 0.0) * (0.30 + 0.5 * w);
        return float4(c * a, a);
    }
    static float4 page(Out i, constant float4 *K_, texture2d<float> ink, texture2d<float> stamped) {
        // 掀起来那张的正面，网页算光用的是朝纸里的法线，看着比平放暗一点，照它
        float2 vL = i.l; float W = uB.x * 2.0, d = rr(vL, uB.xy, uB.w), a = cover(d), y = abs(vL.y) / W; float3 n = normalize(i.n); if (uWt.w > 0.5 || (uLf.z > 0.5 && uF.x > 0.0)) n = -n;
        float2 u = float2(vL.x / W + 0.5, vL.y / (uB.y * 2.0) + 0.5), v = float2(u.x, vL.y < 0.0 ? 1.0 + vL.y / uB.y : vL.y / uB.y), o = vL - uSeal.xy;
        float s = band(vL, n, K_), g = exp(-s * s / 0.036) * uW.y, wide = mix(0.40, 1.0, exp(-s * s / 0.30) * uW.y), lam = clamp(dot(n, L), 0.0, 1.3) / uK.z;
        float3 c = night(u); c *= 1.24 + 0.50 * wide + 0.34 * g; c += float3(0.11, 0.14, 0.23) * g * 0.42 + float3(0.030, 0.038, 0.066) * wide; c *= mix(1.0, clamp(lam, 0.86, 1.3), 0.5); float fb_ = vn(vL * float2(0.9, 3.1)) * 0.5 + vn(vL * float2(3.7, 1.1) + 9.0) * 0.5; c *= 0.955 + 0.09 * fb_;
        c += float3(0.80, 0.88, 1.0) * (mica(vL, 2.3, s, 0.55) * (0.10 + 0.75 * wide) + mica(vL + 7.0, 5.1, s * 1.3, 0.72) * (0.18 + 0.9 * wide));
        // 印只在圆圈里换成盖好的那块版；没有印的页，第二张贴图是贴在上面的东西，最后盖上去
        float3 t = at(ink, v).rgb; float rim = 0.0; bool isSeal = uSeal.z < 9e4, isIn = isSeal && uSeal.z > 0.0 && length(o) < uSeal.w * 1.06; float4 over = float4(0.0);
        if (!isSeal) over = at(stamped, v);
        if (isIn) {
            t = at(stamped, v).rgb; float2 e = float2(0.0011, 0.0);
            float gx = at(stamped, v + e.xy).g - at(stamped, v - e.xy).g, gy = at(stamped, v + e.yx * 1.64).g - at(stamped, v - e.yx * 1.64).g; rim = clamp(-gx * 0.6 - gy * 0.8, -1.0, 1.0);
        }
        // 云母和水光：平时只比纸亮一点
        c += t.b * (float3(0.030, 0.060, 0.120) + (float3(0.08, 0.14, 0.25) + rain(s * 1.2 + u.x * 0.4) * 0.13) * (g * 1.0 + wide * 0.22)); c += float3(0.5, 0.62, 0.9) * sm(0.55, 1.0, t.b) * 0.55;
        float3 pen = silver(s, g, vL.x * 0.02) * (0.92 + 0.18 * wide); pen *= 0.97 + 0.06 * bh(floor(vL * 4.0)); c = mix(c, pen * 1.05, min(1.0, t.r * (1.04 + 0.14 * g))); c += float3(0.42, 0.52, 0.75) * t.r * (1.0 - t.r) * g * 0.55;
        c = mix(c, float3(0.90, 0.93, 1.0), sm(0.5, 0.85, t.b) * t.r * 0.85);
        // 烫银：箔里映着一条灯带；压下去的边一侧亮一侧暗
        float w2 = 0.5 + 0.5 * sin(s * 5.2 + 0.9), fg = exp(-s * s / 0.060) * uW.y, sheen = vn(float2(vL.x * 0.011 + vL.y * 0.006 + 3.0, vL.y * 0.016 - vL.x * 0.010));
        float3 f = mix(float3(0.60, 0.65, 0.80), float3(0.86, 0.89, 0.96), sm(0.34, 1.02, w2 * 0.52 + sheen * 0.62)) * (0.90 + 0.14 * wide) + float3(1.0, 0.99, 0.96) * fg * 0.26 + (rain(s * 1.5 + 0.35) - 0.5) * fg * 0.09;
        f *= 0.965 + 0.07 * vn(float2(vL.x * 0.25 + vL.y * 0.2, vL.y * 2.4 - vL.x * 1.6)); f += rim * 0.28; f += float3(1.0, 0.99, 0.95) * uBr.w * 0.75; c *= 1.0 - 0.55 * max(-rim, 0.0) * (1.0 - t.g); c = mix(c, f, t.g * 0.98);
        c = mix(c, float3(1.0), sm(0.70, 0.95, t.b) * t.g); c = c * (1.0 - over.a) + over.rgb;
        float k = shots(vL, K_) * step(0.5, uO.z); if (uF.w > 0.5) { float q = slab(i.p.xy, 0.0, 1.5, K_) * uO.w; k = 1.0 - (1.0 - k) * (1.0 - 0.13 * q); } c *= mix(float3(1.0), float3(0.12, 0.10, 0.24), k); c *= 1.0 - 0.62 * exp(-y / 0.008) - 0.30 * exp(-y / 0.040);
        if (uF.w > 0.5) {   // 压下去那一下，光从印边上漏出来；印模的影子越高越大越淡，越往右下
            float q = length(o) / uSeal.w; c += float3(0.46, 0.58, 1.0) * uBr.w * (exp(-pow((q - 1.02) / 0.13, 2.0)) * 0.75 + exp(-q * q * 0.8) * 0.16);
            float h = uTool.x, m = sm(1.0 + 0.10 + h * 0.5, 1.0 - 0.06 - h * 0.5, length(o - uSeal.w * h * float2(0.55, 0.75)) / uSeal.w); c *= 1.0 - m * uTool.y * 0.40 / (1.0 + h * 0.8);
            c += float3(0.10, 0.12, 0.22) * exp(-pow((y - 0.050) / 0.026, 2.0)) * 0.55;
        }
        float ct = cut(d), ed = sm(-1.5, -0.5, d); c *= 1.0 - 0.55 * ed * max(-ct, 0.0); c += float3(0.74, 0.79, 0.92) * ed * sm(0.15, 0.95, ct) * (0.55 + 0.6 * wide);
        c *= uWt.y * under(vL.y, K_);
        return float4(c * a, a);
    }
    static float4 thing(Out i, constant float4 *K_, texture2d<float> T_) {
        float4 t = at(T_, i.u); float3 n = normalize(i.n); if (uD.w < 0.0) n = -n; float s = band(i.l, n, K_), g = exp(-s * s / 0.036), lam = clamp(dot(n, L), 0.0, 1.0) / uK.z;
        t.rgb *= mix(1.0, min(lam, 1.2), 0.45); t.rgb += (t.a - t.rgb) * g * uGo.x; t.rgb *= under(i.l.y, K_);
        return t * uTint.w;
    }
    // 印模：车出来的一件钢，一层层圆片摞起来，各层半径不同就有了肩、颈和柄。朝着人的是柄顶，不是印面。
    // uTint：这一层的半径、上一层的半径、是不是朝上的面；uGo.x 从底下透上来的热光，已经按这一层离底多高减过
    static float4 tool(Out i, constant float4 *K_) {
        float2 p = (i.u - 0.5) * 2.1 * uAt.w; float r = length(p), w = max(fwidth(r), 1e-4), a = clamp(0.5 - (r - uTint.x) / w, 0.0, 1.0), an = atan2(p.y, p.x);
        float2 n = p / max(r, 1e-3), l2 = normalize(L.xy); float d = dot(n, l2), b = pow(0.5 + 0.5 * cos(an * 2.0 + 1.35), 3.0), b2 = pow(0.5 + 0.5 * cos(an * 3.0 - 0.6), 8.0);
        float3 side = float3(0.050, 0.058, 0.125) + float3(0.50, 0.57, 0.76) * pow(max(d, 0.0), 2.2) + float3(0.95) * pow(max(d, 0.0), 22.0) * 0.5 + float3(0.10, 0.13, 0.24) * pow(max(-d, 0.0), 3.0);
        float3 top = mix(float3(0.10, 0.115, 0.21), float3(0.62, 0.67, 0.82), b * 0.85 + b2 * 0.18) * (0.94 + 0.06 * sin(r * 330.0)); top += float3(0.70, 0.76, 0.95) * sm(uTint.x - 0.045, uTint.x - 0.012, r) * (0.25 + 0.75 * max(d, 0.0)); top *= 1.0 - 0.42 * sm(uTint.y + 0.16, uTint.y, r) * step(0.001, uTint.y) * (0.55 - 0.45 * d);
        float3 c = mix(side, top, uTint.z); c += float3(0.55, 0.70, 1.0) * uGo.x * (1.0 - uTint.z);
        return float4(c, 1.0) * a * uTint.w;
    }
    }
    """
}
#endif
