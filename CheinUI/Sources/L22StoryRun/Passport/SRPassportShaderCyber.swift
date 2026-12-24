#if canImport(UIKit)
/// 城市：book-cyber.js 的 LIB 和 FS。贴图存的是「哪里刻了多少」：
///  0 面上的线：红、绿是网，蓝是字 ｜ 1 有印的页：红是印，绿是印的光晕；别的页是夹在里头的东西 ｜ 2 路线：红，绿是它的光晕，蓝是骰子上的数字 ｜ 3 深层：红街、绿江、蓝水纹 ｜ 4 桌面，隔着板看得见
extension SRPassportShader {
    static let cyber = """
    namespace cyber {
    constant float3 uC0 = float3(0.1971, 0.2748, 0.3429), CY = float3(0.20, 0.90, 0.97), YE = float3(1.0, 0.86, 0.20), INK = float3(0.93, 1.0, 0.27), ED = float3(0.66, 0.95, 0.98);
    constant float GP = 0.0062;
    static float hash(float2 p) { float3 q = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973)); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
    static float pos(float2 l, constant float4 *K_) { return (l.x * 0.62 + l.y * 0.78) / (uB.x * 2.0); }
    static float leaf(float2 l, constant float4 *K_) { float s = l.y < 0.0 ? -1.0 : 1.0, g = GP * uB.x * 2.0; return rr(l - float2(0.0, s * (uB.y + g) * 0.5), float2(uB.x, (uB.y - g) * 0.5), uB.w * (abs(l.y) > uB.y * 0.5 ? 1.0 : 0.42)); }
    static float edgeLamp(float2 l, constant float4 *K_) { return uGo.y * (0.62 + 0.38 * (1.0 - sm(-0.55, 0.55, pos(l, K_)))); }
    // 沿口朝哪边：迎光的那道切口亮，别的几乎看不见。翻开那一下灯冲上来，才整圈亮一瞬
    static float cut(float2 n, constant float4 *K_) { float f = max(dot(normalize(n + 1e-5), float2(-0.34, -0.94)), 0.0); return 0.045 + 1.15 * f * f * f + 0.85 * max(uGo.y - 1.0, 0.0) + 0.5 * sm(0.0, 0.6, uDim.w); }
    // 往下看一个像素深，横着错开多少。镜头的第三行就是朝人的方向
    static float2 lean(constant float4 *K_) {
        float3 V = float3(K_[0].z, K_[1].z, K_[2].z); float y = V.y, z = V.z;
        if (uLf.z > 0.5) { float c = -cos(uLf.x), s = sin(uLf.x); y = (V.y * c - V.z * s) * (uF.x < 0.0 ? 1.0 : -1.0); z = V.y * s + V.z * c; }
        else if (uF.x < 0.0) { y = V.y * uF.y - V.z * uF.z; z = V.y * uF.z + V.z * uF.y; }
        z = max(0.25, abs(z)); return float2(-V.x, -y) / z / 1.5;
    }
    // 卡在夹层里，影子只落到下一层：近、软
    static float shots(float2 p, constant float4 *K_) {
        float W = uB.x * 2.0, k = 0.0;
        for (int i = 0; i < 2; i++) {
            float4 a = K_[9 + i]; if (a.z <= 0.0) continue; float on = i == 0 ? K_[12].y : K_[12].w;
            float2 q = i == 0 ? K_[11].xy : K_[11].zw, l = p - a.xy - float2(0.030, 0.042) * W; l = float2(l.x * q.x + l.y * q.y, -l.x * q.y + l.y * q.x); k = 1.0 - (1.0 - k) * (1.0 - 0.62 * on * span(l.x, a.z, 0.050 * W) * span(l.y, a.w, 0.050 * W));
        }
        return k;
    }
    static float2 rimOf(float2 l, float d, constant float4 *K_) { return float2(rr(l + float2(0.5, 0.0), uB.xy + uB.z, uB.w + uB.z) - d, rr(l + float2(0.0, 0.5), uB.xy + uB.z, uB.w + uB.z) - d); }
    // 硬壳：磨砂、深色，沿口漏光；铰链是一道软的，横着七八条细棱
    static float4 plate(Out i, constant float4 *K_) {
        float2 vL = i.l; float d = rr(vL, uB.xy + uB.z, uB.w + uB.z), a = cover(d); float3 c = uC0 * 0.34 + 0.02; c += ED * 0.55 * exp(d / 1.0) * edgeLamp(vL, K_) * cut(rimOf(vL, d, K_), K_);
        float y = abs(vL.y) / (GP * uB.x * 2.0); if (y < 1.6) { float r = 0.5 + 0.5 * cos(vL.x * 6.2832 / (uB.x * 2.0) * 46.0); c = mix(c, uC0 * 0.12 + uC0 * 0.30 * r * (1.0 - y * 0.5) + CY * 0.10 * sm(0.6, 1.0, y) * uGo.y, 1.0 - sm(1.2, 1.6, y)); }
        c += (hash(floor(vL * 3.0)) - 0.5) * 0.012;
        return float4(c * a, a);
    }
    // 三张透明的板叠着，每张的边都亮
    static float4 side(Out i, constant float4 *K_) {
        float3 n = normalize(i.n); float l = 0.35 + 0.65 * max(dot(n, L), 0.0), y = i.u.y; float3 c;
        if (uTint.w > 0.5) { float f = fract(y * 3.0), b = sm(0.05, 0.22, f) * (1.0 - sm(0.62, 0.95, f)); c = uC0 * 0.10 + ED * mix(b, 0.45, clamp(length(float2(dfdx(y), dfdy(y))) * 4.5, 0.0, 1.0)) * uGo.y * (0.10 + 0.55 * l * l); }
        else { c = uC0 * (0.20 + 0.55 * l) * (1.0 - 0.4 * y); c += mix(CY, ED, 0.35) * (0.60 * exp(-y / 0.30) + 0.08) * uGo.y * (l * l * 0.8 + 0.8 * max(uGo.y - 1.0, 0.0)); }
        return float4(c, 1.0);
    }
    // 封面：光从里面透出来，隔着磨砂只剩一团。贴图上五分之四是面上的线，下五分之一是里头那团光（红路线、绿印），画的时候已经揉开
    static float4 front(Out i, constant float4 *K_, texture2d<float> T_) {
        float2 vL = i.l; float d = rr(vL, uB.xy + uB.z, uB.w + uB.z), a = cover(d), W = uB.x * 2.0; float3 t = at(T_, float2(i.u.x, min(i.u.y, 0.998) * 0.8)).rgb, n = normalize(-i.n); float2 q = float2(vL.x, -vL.y) + lean(K_) * 4.0;
        float3 h = at(T_, float2(q.x / W + 0.5, 0.8 + 0.2 * clamp(q.y / uB.y, 0.02, 0.98))).rgb;
        float3 c = uC0 * 0.30 + 0.016; c += uC0 * 0.50 * exp(d / 26.0); c += CY * 0.10 * exp(d / 20.0) * max(uGo.y - 0.7, 0.0) * 1.6; c += (INK * h.r * 0.16 + INK * h.g * 0.13 * step(0.5, uSeal.z)) * (0.35 + 0.65 * uGo.y);
        float s = pos(float2(vL.x, -vL.y - uB.y * 0.5), K_) - uW.x, g = exp(-s * s / 0.030) * uW.y, lit = clamp(dot(n, L) / 0.62, 0.35, 1.2); c *= 0.55 + 0.45 * lit; c += (uC0 * 1.3 + 0.10) * g * 0.55;
        c += CY * t.r * (0.24 + 1.5 * exp(-pow((s + 0.13) / 0.13, 2.0)) * uW.y) + YE * t.g * (0.15 + 1.5 * exp(-pow((s - 0.13) / 0.13, 2.0)) * uW.y); c = mix(c, float3(0.90, 0.97, 0.98) * (0.86 + 0.3 * g), t.b); c += (hash(floor(vL * 4.0)) - 0.5) * 0.030 * (0.5 + g);
        // 铰链那一边：一道软槽，几条细棱，再起一条亮边
        float y = abs(vL.y), h0 = 0.030 * uB.x * 2.0, k = 1.0 - sm(h0 - 0.6, h0 + 0.6, y), rb = 0.5 + 0.5 * cos(vL.x * 6.2832 / (uB.x * 2.0) * 46.0); c = mix(c, uC0 * (0.16 + 0.42 * rb * sm(0.0, h0 * 0.4, y) * (1.0 - sm(h0 * 0.6, h0, y))) + 0.01, k);
        c += ED * (0.42 * exp(-abs(y - h0 - 0.6) / 0.7) + 0.55 * exp(-y / 0.8)) * edgeLamp(vL, K_); float2 nv = rimOf(vL, d, K_); c += ED * exp(-abs(d + 0.9) / 0.8) * edgeLamp(vL, K_) * (cut(float2(nv.x, -nv.y), K_) * 0.35 + cut(nv, K_) * 0.75 + 0.05);
        return float4(c * a, a);
    }
    static float4 page(Out i, constant float4 *K_, texture2d<float> ink, texture2d<float> stamped, texture2d<float> glow, texture2d<float> shine, texture2d<float> desk) {
        float2 vL = i.l; float W = uB.x * 2.0, d = leaf(vL, K_), a = cover(d); if (a <= 0.0) discard_fragment(); float3 n = normalize(i.n); if (uWt.w > 0.5) n = -n;
        #define UV_(l) float2((l).x / W + 0.5, vL.y < 0.0 ? 1.0 + (l).y / uB.y : (l).y / uB.y)
        // 沿口磨过一道斜边，隔着它看，底下的线往里弯
        float2 mx_ = float2(leaf(vL + float2(0.5, 0.0), K_) - d, leaf(vL + float2(0.0, 0.5), K_) - d) * 2.0, uVd = lean(K_); float bev = sm(-0.012 * W, 0.0, d); float2 bend = -mx_ * bev * bev * 0.030 * W;
        float2 l1 = vL + uVd * 2.4 + bend * 0.5, l2 = vL + uVd * 8.0 + bend * 0.45, l3 = vL + uVd * 24.0 + bend * 1.6;
        // 有印的那两页才有江、路、印；盖了没有：uSeal.z
        float kp = uSeal.z < 9e4 ? 1.0 : 0.0, on = kp * step(0.5, uSeal.z), rd = length(vL - uSeal.xy); bool isIn = kp > 0.5 && rd < uSeal.w * 1.2;
        float3 t = at(ink, UV_(vL)).rgb; t.rg = at(ink, UV_(l1)).rg; float3 g = at(glow, UV_(l2)).rgb, m = at(shine, UV_(l2)).rgb, k3 = at(ink, float2(0.5 - l3.x / W, UV_(l3).y)).rgb; float2 h = float2(g.g, 0.0); float seal = 0.0, sh = 0.0; float4 over = float4(0.0);
        // 印里头没有字，字的影子和印只取一样；没有印的页取夹在里头的东西
        if (isIn) { seal = at(stamped, UV_(vL)).r; h.y = at(stamped, UV_(l2)).g; } else { sh = at(ink, UV_(vL + float2(-0.9, -1.4) + uVd * 3.0)).b; if (kp < 0.5) over = at(stamped, UV_(vL)); }
        float rl_ = cut(mx_, K_), lamp = edgeLamp(vL, K_), disc = on * (1.0 - sm(0.90, 0.95, rd / uSeal.w)), nm = kp * uF.w * (1.0 - sm(-0.03 * W, 0.055 * W, rr(vL - float2(-0.262 * W, uB.y * 0.435), float2(0.200 * W, uB.y * 0.275), 0.05 * W))); t.rg *= 1.0 - 0.80 * nm;
        // 板子自己：烟色，靠边更亮，底下的地透上来一点。网页那张底图缩到 26 格宽，这里取一样粗的那一层
        float3 env = desk.sample(smp, i.position.xy / uK.xy, level(log2(max(1.0, uK.x / 26.0)))).rgb; float3 c = uC0 * 0.50 + 0.040 + env * 0.66; c += (uC0 * 0.72 + CY * 0.045) * exp(d / (0.10 * W)) * lamp * (0.30 + 0.70 * min(rl_, 1.0)); c += ED * 0.16 * exp(d / (0.026 * W)) * lamp * rl_; c += uC0 * 0.16 * (1.0 - sm(-0.8, 0.6, pos(vL, K_)));
        c += (CY * k3.r + YE * k3.g) * 0.085 + float3(0.5, 0.7, 0.75) * k3.b * 0.022;   // 再下面一张卡
        // 江和街
        float3 wa = mix(uC0, CY, 0.55); c = mix(c, c * 0.46 + wa * 0.115, m.g); c += wa * m.b * 0.56 * (1.0 - 0.6 * disc); c += float3(0.66, 0.88, 0.94) * m.r * 0.40 * (1.0 - 0.65 * disc) * (1.0 - 0.62 * nm);
        // 路线：一直亮着（光走到终点以后的样子）
        float3 rl = mix(INK, float3(1.0, 1.0, 0.86), 0.45); float hid = 1.0 - 0.72 * disc; c += INK * h.x * 0.44 * hid; c = mix(c, float3(0.03, 0.075, 0.07), g.b); c = mix(c, rl, g.r * hid); c *= 1.0 - 0.40 * disc * sm(-0.02, 0.20, uW.x - pos(vL, K_));
        float cs = shots(vL + uVd * 4.0 + bend, K_) * 0.9; c *= 1.0 - 0.62 * cs; if (uF.w > 0.5) { float q2 = slab(i.p.xy, 0.0, 1.5, K_) * uO.w; c *= 1.0 - 0.62 * q2; }
        // 面上的网：正着看只有一点灰，斜着对上灯才分出青和黄
        float s = pos(vL, K_), r = s - uW.x, b = n.y * 0.9 - n.x * 0.35, ga = s + b + 0.30, cy_ = 0.17 + 0.62 * exp(-pow((ga + 0.20) / 0.19, 2.0)) + 1.5 * uW.y * exp(-pow((r + 0.12) / 0.12, 2.0)), ye_ = 0.11 + 0.58 * exp(-pow((ga - 0.20) / 0.19, 2.0)) + 1.5 * uW.y * exp(-pow((r - 0.12) / 0.12, 2.0));
        c += (CY * t.r * cy_ + YE * t.g * ye_) * 0.62 * (1.0 - 0.75 * disc); c *= 1.0 - 0.26 * nm - 0.20 * kp * uF.w * sm(0.80, 0.86, vL.y / uB.y) * (1.0 - sm(0.93, 0.97, vL.y / uB.y));
        c *= 1.0 - 0.50 * sh * (1.0 - t.b); c = mix(c, float3(0.97, 1.0, 1.0), t.b);   // 字：磨白的，影子掉在下一层
        if (kp * uF.w > 0.5) {   // 印：荧光墨。没盖只有一圈细虚线等着；湿的时候墨是满的，还会反光
            float ro = rd - uSeal.w * 0.974, an = fract(atan2(vL.y - uSeal.y, vL.x - uSeal.x) / 6.2832 * 60.0); c += float3(0.62, 0.80, 0.84) * 0.30 * (1.0 - on) * exp(-ro * ro / 0.5) * sm(0.0, 0.06, an) * (1.0 - sm(0.55, 0.61, an));
            seal *= on; h.y *= on; seal = mix(seal, sm(0.04, 0.45, seal), uWt.x * 0.8);
            float far = uTool.x * 120.0, up = far / W, q = length(vL - uSeal.xy - float2(0.46, 0.62) * far * 0.75) / W - uSeal.w / W * 1.085; c *= 1.0 - uTool.y * (0.62 - 0.9 * up) * (1.0 - sm(-0.012 - up * 0.30, 0.012 + up * 0.30, q));   // 章的影子
            float lit = sm(-0.02, 0.20, uW.x - pos(vL, K_)), hot = exp(-pow((uW.x - pos(vL, K_) - 0.10) / 0.13, 2.0)) * uW.y; c += INK * h.y * (0.27 + 0.75 * uWt.x) * lit * (1.0 - seal);
            c = mix(c, mix(uC0 * 0.9 + 0.10, INK * (1.02 - 0.16 * sm(-0.35, 0.55, pos(vL, K_)) + 0.4 * hot) + float3(0.30, 0.32, 0.42) * uWt.x * (0.55 + 0.8 * exp(-pow((pos(vL - uSeal.xy, K_) + 0.10 - 0.25 * (1.0 - uWt.x)) / 0.06, 2.0))), lit), seal * mix(0.34, 0.97, lit));
        }
        c = c * (1.0 - over.a) + over.rgb * 0.93;
        // 面上的反光：硬边的一条灯管，旁边一条细的
        float tube = sm(-0.105, -0.095, ga) * (1.0 - sm(0.06, 0.10, ga)), thin = sm(0.128, 0.132, ga) * (1.0 - sm(0.142, 0.150, ga)), sw = exp(-r * r / 0.010) * uW.y; c += float3(0.72, 0.92, 1.0) * (tube * 0.055 + thin * 0.075 + sw * 0.30);
        c += ED * exp(-abs(d + 0.7) / 0.6) * (0.05 + 1.05 * lamp * rl_); c += ED * 0.16 * exp(-abs(d + 0.012 * W) / 0.6) * lamp * rl_; c += (hash(i.position.xy) - 0.5) / 160.0;
        c *= uWt.y * under(vL.y, K_); a *= uLf.z > 0.5 && uF.x < 0.0 && kp < 0.5 ? 0.955 : 1.0;
        return float4(c * a, a);
        #undef UV_
    }
    static float4 thing(Out i, constant float4 *K_, texture2d<float> T_) { float4 t = at(T_, i.u); t.rgb *= 0.95 * under(i.l.y, K_); return t * uTint.w; }
    // 圆章：一块透明的塑料，隔着它看得见底面的荧光墨。uTint：0 底面 1 侧面的一圈圈 2 顶面；盖下去以后墨留在页上，章上只剩一点印子
    static float4 tool(Out i, constant float4 *K_, texture2d<float> T_) {
        float2 p = i.l - uSeal.xy; float r = uSeal.w * 1.085, d = length(p) - r, a = cover(d), f = max(dot(normalize(p + 1e-4), float2(-0.34, -0.94)), 0.0); float4 c;
        if (uTint.x < 0.5) { float2 q = p / (2.1 * uSeal.w); float s = max(abs(q.x), abs(q.y)) < 0.5 ? at(T_, q + 0.5).g : 0.0; c = float4(uC0 * 0.10, 0.30) * a; c = mix(c, float4(INK * 0.92, 1.0), s * mix(0.95, 0.06, uTint.y)); }
        else if (uTint.x < 1.5) { float k = exp(-abs(d + 0.8) / 0.9); c = float4(ED * (0.05 + 0.34 * f * f) * k, 0.16 * k) * a; }
        else { float g = sm(-0.10, -0.09, pos(p, K_) + 0.12) * (1.0 - sm(0.05, 0.06, pos(p, K_) + 0.12)); c = float4(float3(0.72, 0.92, 1.0) * (0.035 + 0.10 * g), 0.07) * a; c += float4(ED, 1.0) * exp(-abs(d + 0.8) / 0.7) * (0.16 + 0.80 * f * f) * a; }
        return c * uTint.w;
    }
    }
    """
}
#endif
