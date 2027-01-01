#if canImport(UIKit)
import Foundation

/// 星尘进场的着色器，照 hole-a.js 的 hole、dash、dot 逐个翻过来。写成字符串，运行时编译。
/// 光只加颜色、不加不透明度；混合用「自己 + 底 ×(1 − 透明度)」。
/// 常量一律四个一组，屏幕单位是点：
///  0 屏宽 屏高、洞的正中 x y ｜ 1 离洞多远 洞边的角 天的角 焦距 ｜ 2 盘躺角的 sin cos、光带断到哪儿 拧多少
///  3 盘转过多少 盘几成 绕了多少、一个洞半径在屏幕上几点 ｜ 4 整页抽走几成、一点几个像素、散开几成、还在不在
///  5 封面平均色、洞边那圈多亮 ｜ 6 7 8 看出去的右、上、后；6 的第四个是星云多亮
///  9 真的掷骰屏此刻的正中 x y、半宽 半高 ｜ 10 露出它的那一圈 x y 半径（0 是不露）、四边收多软
/// 11 灯 x y 半径 亮度 ｜ 12 灯的颜色
/// 贴图：0 光线表 ｜ 1 丝 ｜ 2 封面绕成的圈 ｜ 3 整页。
enum SREntranceStardustShader {
    static let slots = 13
    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    // 两头可以倒着给，系统自带的那个不保证
    static float S(float a, float b, float x) { float u = clamp((x - a) / (b - a), 0.0, 1.0); return u * u * (3.0 - 2.0 * u); }
    constexpr sampler edges(filter::linear, mip_filter::linear, address::clamp_to_edge);
    constexpr sampler tiles(filter::linear, mip_filter::linear, address::repeat);
    constexpr sampler rings(filter::linear, mip_filter::linear, s_address::repeat, t_address::clamp_to_edge);

    struct Out { float4 position [[position]]; };
    vertex Out srStardustFull(uint id [[vertex_id]]) {
        Out o; o.position = float4(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0, 0.0, 1.0); return o;
    }

    // 这条光绕到 f 角时离洞多近
    static float ray(float x, float f, float ct, float R, texture2d<float> rays) {
        float l = (cos(f) + sin(f) * ct * sqrt(1.0 - 1.0 / R)) / R;
        if (x < 0.02) return 1.0;
        if (f < 3.1416) { if (l > 0.45 && ct > 0.0) return 1.0; if (l < -0.3 && x > 0.94) return -1.0; }
        return rays.sample(edges, float2(x, (f / 6.283185 * 63.0 + 0.5) / 64.0), level(0.0)).r + l;
    }

    // 盘：一圈一圈细丝，里圈转得快，外圈慢；外面是封面的颜色，往里是银白
    static float4 disc(float2 h, float r, float g, float fw, constant float4 *v, texture2d<float> silk, texture2d<float> ring) {
        float lr = log(r), a = atan2(h.y, h.x) + v[3].z, w = pow(3.0 / r, 1.5), f = (a + v[3].x * (0.22 + 0.6 * w)) * 0.159155, sh = 0.34 + v[3].x * w * 0.143;
        float n1 = silk.sample(tiles, float2(lr * 0.34 + f, f), level(clamp(log2(max(fw * 1024.0 * sh, 1.0)), 0.0, 6.0))).r;
        float n2 = silk.sample(tiles, float2(lr * 1.7 + 0.31, f * 2.0), level(clamp(log2(max(fw * 1740.0, 1.0)), 0.0, 6.0))).r;
        float cl = silk.sample(tiles, float2(lr * 0.11 - f + 0.2, f + 0.6), level(3.0)).g;
        float clump = 0.5 + 0.5 * sin(6.28318 * f * 2.0 + lr * 3.4 + 1.7 * sin(6.28318 * f + lr * 2.0));
        float d = (0.10 + 1.25 * n1 * n1 + 0.55 * n2) * (0.35 + 0.55 * clump + 0.6 * cl);
        d *= mix(1.0, 0.25 + 1.7 * clump * clump, S(0.015, 0.08, fw));
        float env = S(2.4, 3.2, r) * S(16.5, 7.0, r), lum = pow(3.4 / max(r, 2.6), 0.95) * env;
        float3 ck = ring.sample(rings, float2(f, clamp((r - 3.0) / 13.0, 0.05, 0.95)), level(4.0)).rgb;
        ck = mix(ck, v[5].rgb, 0.35); ck = mix(ck, float3(dot(ck, float3(0.33))), 0.42);
        float3 c = mix(ck * 1.5, float3(0.80, 0.86, 0.96), S(10.5, 3.6, r) * 0.9);
        return float4(c * (d * d * 2.2 + d * 0.9) * lum * g * 4.2 * v[3].y, clamp(env * (0.32 + d * 0.75), 0.0, 0.96) * v[3].y);
    }

    // 从洞的正中朝 d 走，多远到屏幕边
    static float edge(float2 d, constant float4 *v) {
        float2 h = float2(v[0].x * 0.5, d.y > 0.0 ? v[0].w : v[0].y - v[0].w), q = pow(abs(d) / h, float2(6.0));
        return pow(q.x + q.y, -0.16667);
    }
    // 整页：倒着问这一点的东西原来在页上哪儿。边上永远对着边上，里面的先被抽走，空出来的由外面的拉长补上
    static float4 sheet(float2 s, float2 pixel, constant float4 *v, texture2d<float> silk, texture2d<float> page) {
        float eat = v[4].x, shred = v[4].z, twist = v[2].w, gone = v[2].z;
        float R = length(s) + 1e-3, r = R / v[3].w, a = atan2(s.y, s.x), e = R / edge(s / R, v), z = max(0.0, 1.0 - e * e);
        float a0 = a + twist * z * 0.42 / (e + 0.22); float2 dr = float2(cos(a0), sin(a0));
        float A = clamp(eat * (1.0 + shred * 0.3 * (sin(a0 * 3.0 + 1.0) + 0.6 * sin(a0 * 7.0 + 2.4) + 0.4 * sin(a0 * 13.0)) * z), 0.0, 0.985);
        float r0 = twist <= 0.0 ? R : pow(A + (1.0 - A) * pow(e, 2.2), 0.4545) * edge(dr, v), st = r0 / R;
        float L = shred * clamp(log2(st) * 1.3 + 1.0, 0.0, 5.0) + shred, sp = shred * shred * (26.0 + 0.16 * r0) * st * (0.25 + 0.75 * z) + shred * 4.0;
        float jt = fract(52.9829 * fract(dot(pixel, float2(0.06711, 0.00584)))) - 0.5;
        float4 c = float4(0.0);
        for (int i = 0; i < 5; i++) {
            float2 k = dr * max(r0 - (float(i) - 0.6 + jt) * sp * 0.6, 2.0);
            c += page.sample(edges, float2(k.x + v[0].z, v[0].w - k.y) / v[0].xy, level(L));
        }
        c *= 0.2;
        float n = silk.sample(tiles, float2(a0 * 0.6366 + 0.1, 0.3 + log(r0) * 0.05), level(1.0)).r * 0.7 + silk.sample(tiles, float2(a0 * 0.3183, 0.7 + log(r0) * 0.05), level(2.0)).r * 0.7;
        float th = mix(1.0, S(shred * 0.34, shred * 0.34 + 0.35, n + 0.3 * (1.0 - shred)), S(0.0, 0.35, shred));
        c.rgb *= mix(1.0, 0.8 + 2.6 * n, shred);
        c.rgb += c.a * v[5].rgb * n * n * 0.5 * shred;
        c.rgb = mix(c.rgb, float3(0.84, 0.9, 1.0) * dot(c.rgb, float3(0.33)) * 1.5, S(9.0, 4.0, r) * shred);
        // 暗的地方先透，露出后面的盘
        float al = mix(1.0, clamp(dot(c.rgb, float3(0.33)) * 2.6 + 0.12, 0.0, 1.0), S(0.1, 0.7, shred));
        return float4(c.rgb + float3(0.0196) * (1.0 - c.a), 1.0) * al * th * S(gone - 0.3, gone + 0.3, e + 0.5 * (n - 0.4)) * S(3.0, 7.5 - 2.0 * shred, r);
    }

    fragment float4 srStardustHole(Out in [[stage_in]], constant float4 *v [[buffer(0)]], texture2d<float> rays [[texture(0)]],
                                   texture2d<float> silk [[texture(1)]], texture2d<float> ring [[texture(2)]], texture2d<float> page [[texture(3)]]) {
        float2 at = in.position.xy / v[4].y, s = float2(at.x - v[0].z, v[0].w - at.y);
        float3 d = float3x3(v[6].xyz, v[7].xyz, v[8].xyz) * normalize(float3(s, -v[1].w));
        float R = v[1].x, xy = max(length(d.xy), 1e-6), bk = atan2(xy, d.z), sky = v[1].z; float2 et = d.xy / xy, lean = v[2].xy;
        float k = bk < sky ? pow(clamp(1.0 - bk / sky, 0.0, 1.0), 1.0 / 3.0) : -pow(clamp((bk - sky) / v[1].y, 0.0, 1.0), 1.0 / 3.0), x = k * 0.5 + 0.5;
        float ct = -d.z / xy, b = R * xy / sqrt(max(1.0 - 1.0 / R, 1e-9));
        float3 c = float3(0.0), E2 = float3(0.0, lean.y, -lean.x), N = float3(0.0, lean.x, lean.y); float al = 0.0;
        // 盘看两次：正面，和绕到洞背后翻上来的那一次。求边宽要在分岔以前做完
        float f1 = atan2(lean.y, -et.y * lean.x);
        float2 f = float2(f1, f1 + 3.1415927), u = float2(ray(x, f.x, ct, R, rays), ray(x, f.y, ct, R, rays)), fw = clamp(fwidth(u) / max(abs(u), 0.004), 0.0, 0.5);
        float ed = max(fwidth(k), 1e-4), w = max(fwidth(bk) * 0.8, 0.006 * min(v[1].y, sky));
        // 迎着我们转过来的一侧更亮：红移只看这条光绕盘轴的角动量
        float bz = b * et.x * lean.x;
        for (int i = 0; i < 2; i++) {
            if (u[i] <= 0.05 || u[i] > 0.55) continue;
            float r = 1.0 / u[i]; float3 p = r * float3(sin(f[i]) * et, cos(f[i]));
            float g = clamp(sqrt(max(1.0 - 1.5 * u[i], 0.02)) / max(1.0 - 0.70711 * pow(u[i], 1.5) * bz, 0.12), 0.2, 2.4);
            float4 a = disc(float2(p.x, dot(p, E2)), r, g * g * mix(1.0, g, 0.6), fw[i], v, silk, ring);
            if (i == 1) a *= 1.0 - S(0.16, 0.45, fw[i]); // 细过一个像素的就淡掉，不然一圈都是虚线
            c += (1.0 - al) * a.rgb; al += (1.0 - al) * a.a;
        }
        // 洞的影子里什么都没有；紧贴洞边那一圈是绕了好几圈才出来的光，最亮的一段跟着转
        float out = S(-ed, ed, k), dl = sky - bk, near = (dl - w) / w, hs = 0.5 + 0.5 * cos(atan2(s.y, s.x) + v[3].x);
        float rg = (exp(-near * near) * 0.55 + exp(-abs(dl) / (w * 5.0)) * 0.07 * out) * v[5].w * (0.32 + 3.0 * hs * hs * hs);
        c += (1.0 - al) * float3(0.88, 0.93, 1.0) * rg;
        if (v[6].w > 0.0) {
            float fi = bk + rays.sample(edges, float2(x, 0.5), level(0.0)).g; float3 e = float3(et * sin(fi), cos(fi));
            float up = dot(e, N), az = atan2(dot(e, E2), e.x) + v[3].z, band = (up - 0.25 * sin(az)) * 2.6;
            float m = silk.sample(tiles, float2(az * 0.31831, (up * 0.5 + 0.5) * 0.8), level(5.0)).g;
            c += (1.0 - al) * out * (float3(0.17, 0.19, 0.23) * m + v[5].rgb * 0.06) * exp(-band * band) * v[6].w;
        }
        if (v[4].w > 0.0) { float4 pg = sheet(s, in.position.xy, v, silk, page) * v[4].w; c = c * (1.0 - pg.a) + pg.rgb; al = max(al, pg.a); }
        float m = max(c.r, max(c.g, c.b)) + 1e-4, y = m < 0.62 ? m : 0.62 + 0.33 * (1.0 - exp(-(m - 0.62) / 0.5));
        if (v[4].w <= 0.0 || v[4].z > 0.0) c *= y / m; // 页还没散开时照原样，不压高光
        return float4(c, max(al, 1.0 - out));
    }
    fragment float4 srStardustCopy(Out in [[stage_in]], constant float4 *v [[buffer(0)]], texture2d<float> soft [[texture(0)]]) {
        return soft.sample(edges, in.position.xy / v[4].y / v[0].xy, level(0.0));
    }

    // 真的掷骰屏缩小时四边会露，用黑盖住；只露阿蓬那一圈，越近圈越大，到位时正好退出屏幕
    static float cover(float2 at, constant float4 *v) {
        if (v[10].z <= 0.0) return 1.0;
        float2 q = abs(at - v[9].xy) / v[9].zw;
        return 1.0 - (1.0 - S(v[10].z * 0.6, v[10].z, distance(at, v[10].xy))) * (1.0 - S(1.0 - v[10].w, 1.0, max(q.x, q.y)));
    }
    fragment float4 srStardustCover(Out in [[stage_in]], constant float4 *v [[buffer(0)]]) { return float4(0.0, 0.0, 0.0, cover(in.position.xy / v[4].y, v)); }

    struct Dash { float4 ends, color, half_; };
    struct Spot { float4 position [[position]]; float2 uv; float4 color; };
    static float4 placed(float2 at, constant float4 *v) { return float4(at.x / v[0].x * 2.0 - 1.0, 1.0 - at.y / v[0].y * 2.0, 0.0, 1.0); }
    vertex Spot srStardustDash(uint id [[vertex_id]], uint n [[instance_id]], constant float4 *v [[buffer(0)]], const device Dash *all [[buffer(1)]]) {
        Dash s = all[n]; float2 uv = float2(id & 1 ? 1.0 : -1.0, id & 2 ? 1.0 : -1.0), way = s.ends.xy - s.ends.zw; float l = length(way), w = s.half_.x * 1.6;
        way = l < 0.01 ? float2(1.0, 0.0) : way / l;
        Spot o; o.uv = uv; o.color = s.color; o.position = placed((uv.x > 0.0 ? s.ends.xy : s.ends.zw) + way * w * uv.x + float2(-way.y, way.x) * w * uv.y, v); return o;
    }
    fragment float4 srStardustDashInk(Spot in [[stage_in]], constant float4 *v [[buffer(0)]]) {
        float a = abs(in.uv.y), e = exp(-a * a * 5.0) * S(1.0, 0.6, a) * S(1.0, 0.2, abs(in.uv.x));
        return float4(in.color.rgb * e * in.color.a * cover(in.position.xy / v[4].y, v), 0.0);
    }
    vertex Spot srStardustLamp(uint id [[vertex_id]], constant float4 *v [[buffer(0)]]) {
        Spot o; o.uv = float2(id & 1 ? 1.0 : -1.0, id & 2 ? 1.0 : -1.0); o.color = float4(v[12].rgb, v[11].w); o.position = placed(v[11].xy + o.uv * v[11].z, v); return o;
    }
    fragment float4 srStardustLampInk(Spot in [[stage_in]]) {
        float r = length(in.uv), e = S(1.0, 0.5, r); float3 m = in.color.rgb;
        return float4((mix(m, float3(1.0, 0.86, 0.66), 0.55) * S(0.16, 0.07, r) + m * (exp(-r * r * 40.0) * 0.6 + exp(-r * r * 7.0) * 0.16 * e)) * in.color.a, 0.0);
    }
    """
}
#endif
