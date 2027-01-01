#if canImport(UIKit)
import Foundation

/// 纸本进场的着色器，照 in-paper.js 的 VS、FS、LFS 翻过来，接在地面那份后面一起编：门里的地和城就是掷骰屏自己的画法，换个镜头，落地才对得上。
/// 给的是乘过透明度的颜色。常量一律四个一组：
/// 卡 c：0 眼睛 x y z、卡开了多少 ｜ 1 横竖视野、画面正中那条线、门里的雾 ｜ 2 俯仰 cos sin、树晃、云晃 ｜ 3 光打到纸上几成、灯、暗角、立住几成 ｜ 4 票在页面的框（几成） ｜ 5 这一片多浓
/// 门里 e：0 天亮几成、灯、远处晚多少、灯下那一汪 ｜ 1 底下那一屏的缩放、挪 x y、边上空出几点 ｜ 2 阿蓬那一格的正中、半宽半高 ｜ 3 它那颗骰子 x y 半径、有没有阿蓬的图 ｜ 4 自己那颗 x y 半径、让开几成
enum SREntrancePaperShader {
    static let source = SRGroundShader.source + """

    // ---------- 卡 ----------
    constant float3 LAMP_DIR = float3(-0.48712, 0.68196, 0.54557), SIDE_DIR = float3(0.74594, 0.0, 0.66602);
    // 影子那张图里的位置：xy 0…1，z 离灯多远
    static float3 lampSpace(float3 w) {
        float3 up = cross(LAMP_DIR, SIDE_DIR), p = w - float3(0.0, 5.5, 6.0);
        return float3(dot(SIDE_DIR, p) / 27.0 + 0.5, 0.5 - dot(up, p) / 27.0, 0.5 - dot(LAMP_DIR, p) / 34.0);
    }
    struct CardOut { float4 position [[position]]; float3 world; float3 tint; float4 u; float kind [[flat]]; };
    static float3 folded(float4 P, float4 V, constant float4 *c) {
        float s = sin(c[0].w), k = cos(c[0].w);
        if (P.z < -50.0) return float3(P.x, P.y * k + P.w * s, P.y * s - P.w * k);
        float p = asin(clamp(abs(V.y) * tan(c[0].w * 0.5), 0.0, 1.0)), d = sign(V.y), t = P.w, u = V.x, m = abs(u), sx = 0.0;
        // 树绕树脚晃，云绕吊线的头晃
        if (V.y == 0.0) { sx = m > 50.0 ? sign(u) * (m - 100.0) * c[2].w : u * c[2].z; u = 0.0; }
        // 快合上时靠折线脚的地方要压实，不然会从封面里顶出来
        if (t > 0.0) t *= smoothstep(0.0, 0.4, c[0].w) * mix(s * s, 1.0, smoothstep(0.0, 0.8, P.z));
        float3 w = float3(P.x + sx + u * cos(p), P.y * k + P.z, P.y * s + d * abs(u) * sin(p) - abs(sx) * 0.6);
        return w + (abs(V.y) > 0.0 ? t * float3(-sign(V.x) * d * sin(p), 0.0, cos(p)) : float3(0.0, 0.0, t));
    }
    vertex CardOut srPaperCard(uint id [[vertex_id]], constant float4 *c [[buffer(0)]], constant float4 *m [[buffer(1)]]) {
        float4 P = m[id * 3], V = m[id * 3 + 1], C = m[id * 3 + 2]; CardOut o;
        o.world = folded(P, V, c); o.tint = C.rgb; o.kind = C.w; o.u = float4(V.zw, C.w > 16.5 && C.w < 17.5 ? C.x : P.y, P.z);
        float3 v = o.world - c[0].xyz; v = float3(v.x, v.y * c[2].x - v.z * c[2].y, v.y * c[2].y + v.z * c[2].x);
        o.position = float4(v.x * c[1].x * 2.0, v.y * c[1].y * 2.0 - c[1].z * v.z, -v.z * 1.0006 - 0.1, -v.z); return o;
    }
    struct ShadeOut { float4 position [[position]]; };
    vertex ShadeOut srPaperShade(uint id [[vertex_id]], constant float4 *c [[buffer(0)]], constant float4 *m [[buffer(1)]]) {
        float3 q = lampSpace(folded(m[id * 3], m[id * 3 + 1], c)); ShadeOut o; o.position = float4(q.x * 2.0 - 1.0, 1.0 - q.y * 2.0, q.z, 1.0); return o;
    }
    // 影子：先找挡光的有多远，越远散得越开
    static float shaded(float3 w, float3 N, float2 px, depth2d<float> map) {
        constexpr sampler exact(filter::nearest, address::clamp_to_edge);
        float3 q = lampSpace(w + N * 0.05); if (q.x < 0.01 || q.x > 0.99 || q.y < 0.01 || q.y > 0.99) return 1.0;
        float b = 0.0012 + 0.002 * (1.0 - max(dot(N, LAMP_DIR), 0.0)), a = fract(52.9829189 * fract(dot(floor(px), float2(0.06711056, 0.00583715)))) * 6.283, s = 0.0, z = 0.0, n = 0.0;
        for (int i = 0; i < 6; i++) { float r = sqrt((float(i) + 0.5) / 6.0) * 0.022, g = a + float(i) * 2.39996, d = map.sample(exact, q.xy + r * float2(cos(g), sin(g))); if (d < q.z - b) { z += d; n += 1.0; } }
        if (n < 0.5) return 1.0;
        float wide = clamp((q.z - z / n) * 0.24, 0.0010, 0.0082), at = q.z - b - wide * 0.12;
        for (int i = 0; i < 16; i++) { float r = sqrt((float(i) + 0.5) / 16.0) * wide, g = a * 0.5 + float(i) * 1.19998; float2 k = r * float2(cos(g), sin(g)); s += step(at, map.sample(exact, q.xy + k)) + step(at, map.sample(exact, q.xy - k * 0.97)); }
        return s / 32.0;
    }
    static float hair(float x, float w) { float q = fwidth(x); return 1.0 - smoothstep(w, w + q * 1.4, abs(x)); }
    static float speck(float2 p) { return fract(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453); }

    fragment float4 srPaperCardPaint(CardOut in [[stage_in]], constant float4 *c [[buffer(0)]], texture2d<float> page [[texture(0)]], texture2d<float> cover [[texture(1)]], texture2d<float> fibre [[texture(2)]], depth2d<float> map [[texture(3)]]) {
        constexpr sampler tile(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(4));
        constexpr sampler edge(address::clamp_to_edge, filter::linear, mip_filter::linear, max_anisotropy(4));
        float2 u = in.u.xy, px = in.position.xy; float k = in.kind, lit = c[3].x, lamp = c[3].y; float3 w = in.world, dx = dfdx(w), dy = dfdy(w), V = normalize(c[0].xyz - w), N = normalize(cross(dx, dy)); if (dot(N, V) < 0.0) N = -N;
        float wide = max(length(dx), length(dy)), near = length(c[0].xyz - w), barX = hair(u.x, 0.06), barY = hair(u.y - 0.95, 0.09), moon = length(u - float2(1.62, 10.5)), halo = hair(moon - 1.13, 0.03);
        float2 door = float2(u.x, 1.0 - u.y), print = float2(fract(u.x / 10.0 + 0.5), 1.0 - fract(u.y / 14.0));
        float3 fb = fibre.sample(tile, u * 0.17).rgb, f2 = fibre.sample(tile, u * 0.53 + 0.3).rgb, f3 = fibre.sample(tile, u * 1.45 + 0.7).rgb, fr = fibre.sample(tile, w.xz * 0.5).rgb, face = cover.sample(edge, door).rgb;
        float3 ink = cover.sample(tile, print).rgb - cover.sample(tile, print, bias(5.0)).rgb, col = in.tint; float fine = fibre.sample(tile, u * 4.3).b, glow = 0.0, through = 0.35;
        if (k > 8.5 && k < 9.5) {   // 门里：暗的屋子，地上一汪灯光；灯罩自己也在这一种里
            if (u.x > 2.5) return float4(mix(float3(1.0, 0.90, 0.66), float3(0.93, 0.55, 0.23), smoothstep(0.0, 1.0, clamp(u.y, 0.0, 1.0))) * (0.35 + 0.65 * clamp(lamp, 0.0, 1.0)) * (1.0 + (fr.r - 0.5) * 0.15), 1.0);
            float e = length((w.xz - float2(0.0, -2.6)) * float2(0.60, 0.40)); float3 g = col * (1.0 + (fr.r - 0.5) * 0.35 + (fr.g - 0.5) * 0.35), fog = float3(0.13, 0.070, 0.030) * lamp;
            if (u.x > 0.5) g = g * (0.8 + lamp * float3(5.2, 3.6, 2.1) * (1.0 - smoothstep(0.55, 1.15, e)) + lamp * float3(2.4, 1.4, 0.7) * exp(-e * 1.1)) + fog * smoothstep(1.0, 10.0, -w.z); else g = col * 0.8 + fog * exp(-w.y * 0.10);
            return float4(g, 1.0) * c[5].x;
        }
        float3 plain = col;   // 灯还没打上去的样子，就是票夹那一页原来的样子
        if (k > 17.5) { plain = float3(0.0); col = float3(0.52, 0.45, 0.36) * lit; }
        else if (k > 16.5) { plain = col = page.sample(edge, u).rgb; through = 1.0; }
        else if (k > 15.5) { if (abs(w.x) < 2.0 && w.y > 0.0 && w.y < 6.0 && lit >= 1.0) discard_fragment(); float2 at = float2((w.x / 10.0 + 0.5) * c[4].z + c[4].x, (1.0 - w.y / 15.0) * c[4].w + c[4].y); plain = page.sample(edge, at).rgb; col = float3(0.105, 0.094, 0.086); }
        else if (k < 0.5) {}
        else if (k < 1.5) { plain = col = page.sample(edge, float2((u.x / 10.0 + 0.5) * c[4].z + c[4].x, (1.0 - u.y / 15.0) * c[4].w + c[4].y)).rgb; through = 0.0; }
        else if (k < 2.5) { float bar = max(barX, barY); col = mix(float3(1.0, 0.72, 0.32), float3(0.30, 0.17, 0.09), bar); glow = (1.0 - bar) * (0.95 - 0.35 * length(float2(u.x, u.y - 0.7) * 0.6)); }
        else if (k < 3.5) { float r = (u.y - 0.10) * 13.0; col = mix(col, float3(1.0, 0.98, 0.93), exp(-u.y * u.y * 180.0) * 0.85) * (1.0 - 0.35 * exp(-r * r)); }   // 折线上磨亮的一道
        else if (k < 4.5) {   // 天：月亮、几颗星
            col = mix(col * 1.9 + float3(0.10, 0.05, 0.01), col * 0.95, smoothstep(0.25, 0.95, u.y / 15.0 + (fb.r - 0.5) * 0.22)); col = mix(col, float3(0.95, 0.86, 0.66), 1.0 - smoothstep(1.12, 1.12 + wide, moon)); col = mix(col, float3(1.0, 0.96, 0.86), halo);
            float2 g = u * 1.15, id = floor(g), o = fract(g) - 0.5 - float2(speck(id + 3.0) - 0.5, speck(id + 7.0) - 0.5) * 0.6; if (speck(id) > 0.60 && moon > 1.5 && u.y > 6.6) col = mix(col, float3(0.95, 0.88, 0.72), 1.0 - smoothstep(0.028, 0.028 + wide * 1.2, length(o)));
        }
        else if (k < 5.5) { float rim = min(min(u.x, 1.0 - u.x) * 4.0, min(u.y, 1.0 - u.y) * 6.0); col = mix(float3(0.96, 0.93, 0.86), face, smoothstep(0.085, 0.09 + wide * 0.5, rim)); through = 0.5; }
        else if (k < 6.5) { col *= 0.97 + 0.06 * f3.g; through = 0.8; }
        else if (k < 7.5) through = 0.0;
        else if (k > 9.5) col *= clamp(1.0 + dot(ink, float3(0.3, 0.59, 0.11)) * 1.5, 0.5, 1.6);   // 封面只留明暗，压在染好的卡纸上
        bool isFlap = k > 16.5 && k < 17.5, isPage = k > 15.5 && k < 16.5;
        // 纸：纤维、压纹、偶尔一根长毛
        float grit = (fb.r - 0.5) * 0.20 + (f2.g - 0.5) * 0.26 + (f3.b - 0.5) * 0.20 * (1.0 - smoothstep(3.0, 16.0, near)) + (fine - 0.5) * 0.22 * (1.0 - smoothstep(1.5, 7.0, near));
        col *= 1.0 + lit * (isFlap ? 0.15 : 1.0) * grit;
        float3 Nb = normalize(N + float3(f2.b - 0.5, f2.r - 0.5, 0.0) * 0.20); float nl = max(dot(Nb, LAMP_DIR), 0.0), sh = shaded(w, N, px, map);
        // 桌上的灯在左上；门里的光从后面出来，照地、照每一层的边
        float3 D = float3(0.0, 3.7, -2.6) - w; float dl = length(D); D /= dl;
        float3 warm = float3(1.0, 0.60, 0.26) * lamp * exp(-dl * 0.15) * 2.1 / (1.0 + dl * dl * 0.02) * (max(dot(Nb, D), 0.0) * 1.25 + through * 0.30 * max(-dot(N, D), 0.0));
        float ins = k > 14.5 ? 1.0 : mix(1.0, mix(0.52, 1.0, clamp(w.z / 11.0, 0.0, 1.0)), c[3].z), ao = k < 0.5 || (k > 5.5 && k < 6.5) || (k > 9.5 && k < 10.5) ? mix(0.55, 1.0, smoothstep(-0.1, 1.5, in.u.w < -50.0 ? 1.5 : in.u.w)) : 1.0, stood = c[3].w;
        float3 L = float3(0.33, 0.32, 0.36) * (0.72 + 0.28 * N.y) * ao * ins + float3(1.62, 1.40, 1.08) * nl * sh * ins * (1.0 - (k > 2.5 && k < 3.5 ? 0.22 * stood : 0.0)) + warm;
        if (k > 4.5 && k < 5.5) L += float3(0.20, 0.16, 0.12) + warm * 0.5;
        if (k > 0.5 && k < 1.5) L += float3(0.62, 0.56, 0.50) * clamp(1.25 - stood, 0.0, 1.0);
        if (k > 16.5) L = mix(L, float3(1.02), isFlap ? 0.55 : 0.0) + float3(1.0, 0.62, 0.30) * lamp * 0.22;
        else if (isPage) { float2 r = max(abs(w.xy - float2(0.0, 7.5)) - float2(5.0, 7.5), float2(0.0)); L += float3(1.5, 0.86, 0.36) * lamp * exp(-length(r) * 0.55); }
        float3 o = col * L * 1.08 + float3(1.0, 0.92, 0.75) * pow(max(dot(Nb, normalize(LAMP_DIR + V)), 0.0), 22.0) * 0.05 * sh + float3(1.0, 0.66, 0.28) * glow * 0.95;
        o /= 1.0 + max(max(o.r, o.g), o.b) * 0.14;
        return float4(mix(plain, o, lit), 1.0);
    }

    // ---------- 门里：天、灯光、底下那一屏 ---------- 地和城用上面 srGround 那几个
    fragment float4 srPaperSky(GroundOut in [[stage_in]], constant float4 *v [[buffer(0)]]) { return float4(v[19].rgb, 1.0); }

    // 从灯下先亮，往远处慢慢亮开
    static float3 dayAt(float d, constant float4 *v, constant float4 *e) {
        float k = smoothstep(0.0, 1.0, clamp(e[0].x * (1.0 + e[0].z) - e[0].z * smoothstep(10.0, 95.0, d), 0.0, 1.0));
        return mix(v[2].y > 0.5 ? float3(0.150, 0.093, 0.060) : float3(0.92, 0.76, 0.60), float3(1.0), float3(pow(k, 0.82), k, pow(k, 1.35)));
    }
    struct Veil { float3 times; float3 plus; };
    static Veil veil(float2 at, constant float4 *v, constant float4 *e) {
        float2 px = at / v[14].y; float below = px.y - v[14].x, z = v[14].z * v[9].w / max(below, 0.5), light = v[2].y, lamp = e[0].y;
        float2 p = float2((px.x - v[6].w * 0.5) / v[9].w * z, -(z + v[4].w)); float d = below > 0.0 ? min(-p.y, 75.0) : 75.0; float3 dn = dayAt(d, v, e), pb = v[18].rgb;
        float lift = max(-below, 0.0) / max(v[7].w - v[14].x, 1.0);
        Veil sky; sky.times = dn; sky.plus = float3(0.20, 0.105, 0.045) * lamp * exp(-lift * 3.2) * (1.0 - e[0].x * light);
        // 灯下一汪，往前拖成一条光路，一直铺到阿蓬脚下
        float r = length(float2(p.x / 7.0, p.y / 7.0 + 0.6) * float2(0.60, 0.40)), far = max(-p.y, 0.0), side = p.x / (5.0 + far * 0.16), way = exp(-side * side) * exp(-far / 46.0);
        float3 L = lamp * (float3(1.70, 1.05, 0.58) * (1.0 - smoothstep(0.35, 1.35, r)) * 0.62 * e[0].w + float3(0.94, 0.55, 0.24) * way * (0.62 + 0.38 * smoothstep(-6.0, 26.0, -p.y)));
        float k = light > 0.5 ? 0.42 : 1.15; float3 own = light > 0.5 ? float3(0.0) : float3(0.085, 0.064, 0.042) * (0.75 + 0.5 * N(float2(p.x, p.y) * 2.2));
        L *= (1.0 - light * dn.g * 0.9) / (1.0 + (pb.r * k * (light > 0.5 ? 1.0 : 1.5) + own.r) * L.r * 0.75);   // 压住最亮的地方，不许发白发黄
        float q = below > 0.0 ? meltAt(below, v) : 0.0; Veil o; o.times = mix(sky.times, dn + k * L, q); o.plus = mix(sky.plus, own * L, q);
        o.plus += max(o.times - 2.0, float3(0.0)) * pb; return o;   // 乘的那一遍最多两倍，多的用加的补
    }
    fragment float4 srPaperTimes(GroundOut in [[stage_in]], constant float4 *v [[buffer(0)]], constant float4 *e [[buffer(1)]]) { return float4(min(veil(in.position.xy, v, e).times * 0.5, 1.0), 1.0); }
    fragment float4 srPaperPlus(GroundOut in [[stage_in]], constant float4 *v [[buffer(0)]], constant float4 *e [[buffer(1)]]) { return float4(veil(in.position.xy, v, e).plus, 0.0); }
    // 亮纸那套，天没亮的时候城里几扇窗亮着
    fragment float4 srPaperWindows(TownOut in [[stage_in]], constant float4 *v [[buffer(0)]], constant float4 *e [[buffer(1)]]) {
        float2 q = in.paper.xy, g = float2(q.x / 1.25, q.y / 1.9), i = floor(g), w = abs(fract(g) - 0.5); float top = in.paper.z - q.y, id = floor(in.kind.x + 0.001);
        float on = step(0.74, H(i + id * 3.1)) * step(w.x, 0.24) * step(w.y, 0.30) * step(1.6, top) * step(1.5, q.y) * step(0.62, H(i + id * 7.7));
        return float4(float3(0.50, 0.29, 0.11) * on * (1.0 - e[0].x), 0.0);
    }
    // 把这一层擦薄，露出底下真的阿蓬和骰子；最后整层让开
    fragment float4 srPaperHole(GroundOut in [[stage_in]], constant float4 *v [[buffer(0)]], constant float4 *e [[buffer(1)]], texture2d<float> pet [[texture(0)]]) {
        constexpr sampler soft(address::clamp_to_zero, filter::linear, mip_filter::linear);
        float2 mid = float2(v[6].w, v[7].w) * 0.5, q = (in.position.xy / v[14].y - mid - e[1].yz) / e[1].x + mid, rim = min(q, float2(v[6].w, v[7].w) - q), b = (q - e[2].xy) / e[2].zw;
        // 照阿蓬的轮廓擦，糊开一点，它喘气时耳朵才不会被切掉
        float body = e[3].w > 0.5 ? smoothstep(0.06, 0.5, pet.sample(soft, b * 0.5 + 0.5, level(3.5)).a) : 1.0 - smoothstep(0.62, 0.95, length(b));
        float dice = max(1.0 - smoothstep(0.90, 1.02, distance(q, e[3].xy) / e[3].z), 1.0 - smoothstep(0.90, 1.02, distance(q, e[4].xy) / e[4].z));
        float inside = e[1].w < 0.01 ? 1.0 : smoothstep(0.0, min(24.0, e[1].w * 2.0) + 0.01, min(rim.x, rim.y));
        return float4(0.0, 0.0, 0.0, max(max(body, dice), e[4].w) * inside);
    }
    """
}
#endif
