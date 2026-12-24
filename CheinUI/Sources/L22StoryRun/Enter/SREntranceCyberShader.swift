#if canImport(UIKit)
import Foundation

/// 城市进场的着色器，照网页 in-cyber.js 的 S 逐个翻过来，写成字符串现场编译。给出来的都是乘过透明度的颜色；光只加颜色、不加不透明度。
/// 常量一律四个一组：
///  0 眼睛 x y z、过了几秒 ｜ 1 镜头横竖、地平线抬多少 ｜ 2 掷骰那一屏的底色、calm ｜ 3 尽头那盏灯的颜色、雾 ｜ 4 灯多亮 多大、夜色、多近以内没有雾
///  5 画布宽高、一点几个像素、焦距几个像素 ｜ 6 底下那一屏缩到几成、上下挪多少、显出来几成、灯下还留几成雾 ｜ 7 屏幕宽高
///  8 街从哪开始、湿、雨、雨斜 ｜ 9 门推开多少、一米几个点、眼高、票夹页在哪 ｜ 10 票的半宽 上 下 圆角 ｜ 11 缝半宽、光多强、页面还剩多亮、一点几个像素
/// 12 门洞在屏幕上的半宽 上 下、光晕 ｜ 13 缝里的光、门多厚 ｜ 14–18 五组楼：左右、远近、转几弧度、窗亮几成 ｜ 19–21 阿蓬、它那颗、你那颗在掷骰屏上的椭圆
/// 22–31 地上映着的灯：位置、多亮 ｜ 32–41 它们的颜色 ｜ 42 票夹页的底色 ｜ 43 票在页里的贴图坐标 ｜ 44 45 46 两道霓虹、字色
enum SREntranceCyberShader {
    static let slots = 47
    static let source = """
    #include <metal_stdlib>
    using namespace metal;
    typedef constant float4 *Slots;

    static float H(float2 p) { p = fract(p * float2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
    static float N(float2 p) {
        float2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f);
        return mix(mix(H(i), H(i + float2(1.0, 0.0)), f.x), mix(H(i + float2(0.0, 1.0)), H(i + float2(1.0, 1.0)), f.x), f.y);
    }
    // 两头可以倒着给，系统自带的那个不保证
    static float S(float a, float b, float x) { float u = clamp((x - a) / (b - a), 0.0, 1.0); return u * u * (3.0 - 2.0 * u); }
    static float M(float x, float y) { return x - y * floor(x / y); }
    static float4 pj(float3 w, Slots v) {
        float3 q = w - v[0].xyz;
        return float4(q.x * v[1].x, q.z * v[1].y + v[1].z * q.y, q.y * 1.0003 - 0.03, q.y);
    }
    // 天和雾：街尽头那团光、夜色、远处一排楼的影子
    static float3 sky(float3 d, Slots v) {
        float e = max(d.z, 0.0), x = d.x; float3 lt = v[3].rgb;
        float3 c = mix(float3(0.070, 0.135, 0.170), float3(0.018, 0.034, 0.060), S(0.0, 0.55, e));
        c = mix(c, float3(0.010, 0.016, 0.032), S(0.4, 1.0, e)) * v[4].z;
        float r = length(float2(x * 1.15, (d.z - 0.03) * 0.62)) / v[4].y;
        c += mix(lt, float3(1.0), 0.35) * (1.0 - exp(-v[4].x * (exp(-r * r * 7.0) * 3.4 + exp(-r * 3.0) * 0.34)));
        float sk = 0.010 + 0.055 * H(float2(floor(x * 31.0 + 0.5), 3.0)) + 0.022 * H(float2(floor(x * 83.0), 7.0));
        c *= mix(0.55, 1.0, S(sk - 0.003, sk + 0.003, d.z));
        return mix(c, v[2].rgb, v[2].w);
    }
    static float clearness(float d, Slots v) { return exp(-max(d - v[4].w, 0.0) * v[3].w); }

    // 底下真的那一屏从哪儿露出来。x 只有灯下的阿蓬和两颗骰子，y 连地和天
    static float2 opening(float2 at, Slots v) {
        float2 c = v[7].xy * 0.5, q = (at / v[5].z - c - float2(0.0, v[6].y)) / v[6].x + c; float m = 0.0;
        for (int i = 19; i < 22; i++) m = max(m, S(1.3, 0.75, length((q - v[i].xy) / v[i].zw)));
        // 那一屏缩着的时候边是软的，看不出是一张方的
        float2 e = min(q, v[7].xy - q); float all = S(0.0, 0.3 * sqrt(min(1.0, (1.0 - v[6].x) * 10.0)) + 0.001, min(e.x, e.y) / v[7].x);
        return float2(m, max(m, all * v[2].w)) * v[6].z;
    }
    static float4 opened(float3 c, float a, float h, Slots v) { return float4(c * (1.0 - h * (1.0 - v[6].w)), a * (1.0 - h)); }

    struct Full { float4 position [[position]]; float2 v; };
    vertex Full cyFull(uint id [[vertex_id]]) {
        Full o; o.v = float2(id == 1 ? 3.0 : -1.0, id == 2 ? 3.0 : -1.0); o.position = float4(o.v, 0.99995, 1.0); return o;
    }
    fragment float4 cySky(Full in [[stage_in]], Slots v [[buffer(0)]]) {
        float3 c = sky(normalize(float3(in.v.x / v[1].x, 1.0, (in.v.y - v[1].z) / v[1].y)), v);
        return opened(c, 1.0, opening(in.position.xy, v).y, v);
    }

    // 楼：每一面都是真的面，灯光建的时候算好。只有尽头三栋会转；mirror 是 -1 就画倒影
    struct Town { float4 position [[position]]; float3 w, n, s, tint; float4 light; float2 k; };
    vertex Town cyTown(uint id [[vertex_id]], Slots v [[buffer(0)]], const device float *a [[buffer(1)]], constant float &mirror [[buffer(2)]]) {
        a += id * 15; float3 p = float3(a[0], a[1], a[2]), n = float3(a[3], a[4], a[5]); float g = a[6]; float4 b = v[14 + int(g + 0.5)]; Town o;
        if (g > 1.5) {
            float c = cos(b.z), q = sin(b.z); float3 into = float3(0.0, c, -q), up = float3(0.0, q, c);
            o.w = float3(b.x + p.x, b.y, 0.0) + into * p.y * mix(0.01, 1.0, pow(max(c, 0.0), 5.0)) + up * p.z;
            o.n = float3(n.x, 0.0, 0.0) + into * n.y + up * n.z;
        } else { o.w = p; o.n = n; }
        o.s = float3(a[7], a[8], a[9]); float t = a[10];
        o.tint = float3(floor(t / 1024.0), floor(M(t, 1024.0) / 32.0), M(t, 32.0)) / 31.0;
        o.light = float4(a[11], a[12], a[13], a[14]); o.k = float2(b.w, g); o.w.z *= mirror;
        o.position = pj(o.w, v);
        // 倒影近处让开一点，照网页
        if (mirror < 0.0) o.position.z = (o.position.w * 2.0151 - 3.0227) * 0.5;
        return o;
    }
    constexpr sampler matSampler(filter::linear, mip_filter::linear, address::clamp_to_edge, max_anisotropy(8));
    fragment float4 cyTownLight(Town in [[stage_in]], Slots v [[buffer(0)]], constant float &mirror [[buffer(2)]], texture2d<float> mat [[texture(0)]]) {
        float4 t = mat.sample(matSampler, in.s.xy);
        if (mirror * in.w.z < -0.002 || in.w.y < v[8].x) discard_fragment();
        float3 e = in.w - v[0].xyz; float d = length(e); float3 dv = e / d, n = normalize(in.n), c;
        float a = 1.0, ty = floor(in.s.z + 0.5), on = in.k.x, z = abs(in.w.z), fk = clearness(d, v);
        float left = (1.0 - v[2].w) * (mirror < 0.0 ? 1.0 : 1.0 - opening(in.position.xy, v).x);
        // 霓虹：红的一路是灯管，绿的一路是管子边上的一圈光
        if (ty > 3.5) return float4((in.light.rgb * t.g * 0.55 + mix(in.light.rgb, float3(1.0), 0.55) * t.r * 1.15) * on * fk, min(t.r + t.b * 0.5, 1.0) * fk) * left;
        // 玻璃：越斜越亮，照出街尽头的天
        if (ty > 1.5 && ty < 2.5) { float f = 0.05 + 0.55 * pow(1.0 - abs(dot(dv, n)), 3.0); return float4(sky(reflect(dv, n), v) * f * fk, (0.10 + f * 0.45) * fk) * left; }
        if (ty > 0.5 && ty < 1.5) { c = t.rgb * in.light.rgb * on + t.rgb * 0.03 * v[4].z; }
        else {
            if (ty > 2.5) { a = t.a; if (a < 0.03) discard_fragment(); t.rgb /= max(a, 0.001); }
            // 墙：水渍从上往下拖，墙脚返潮
            float g = N(float2((in.w.x + in.w.y) * 0.9, z * 0.33) + in.k.y * 7.0), h = N(float2((in.w.x - in.w.y) * 3.7, z * 0.55 + 3.0));
            float3 m = t.rgb * in.tint * 2.0 * (0.62 + 0.52 * g) * (1.0 - 0.30 * S(0.52, 0.80, h)); m *= mix(0.62, 1.0, S(0.0, 0.9, z + 0.5 * h));
            float f = pow(1.0 - abs(dot(dv, n)), 3.0), gz = clamp(n.y * 0.8 + 0.12 * (1.0 - abs(n.y)), 0.0, 1.0);
            float3 L = float3(0.150, 0.205, 0.245) * v[4].z * (0.75 + 0.25 * n.z) + v[3].rgb * v[4].x * (gz * 2.2 + f * 0.55) * (0.35 + 0.65 * exp(-max(8.0 - z, 0.0) * 0.05));
            c = m * (L * in.light.a + in.light.rgb * on); c += sky(reflect(dv, n), v) * f * 0.10 * in.light.a * (0.4 + 0.6 * h) * v[4].z;
            c = c / (1.0 + 0.28 * max(c.r, max(c.g, c.b)));
        }
        if (in.k.y > 1.5) c *= z < 3.05 ? 0.4 : 1.0;
        return float4(mix(sky(dv, v), c, fk) * a, a) * left;
    }

    // 地：湿石板，和掷骰那一屏同一块；街上多一层尽头的光照出来的水面、招牌拉长的倒影
    struct Floor { float4 position [[position]]; float3 w; };
    vertex Floor cyFloor(uint id [[vertex_id]], Slots v [[buffer(0)]]) {
        Floor o; o.w = float3((id & 1) == 0 ? -120.0 : 120.0, id < 2 ? v[8].x : v[0].y + 400.0, 0.0); o.position = pj(o.w, v); return o;
    }
    static void over(thread float4 &A, float3 c, float a) { a = clamp(a, 0.0, 1.0); A = float4(mix(A.rgb * A.a, c, a), a + A.a * (1.0 - a)); if (A.a > 0.0001) A.rgb /= A.a; }
    static float ln(float x, float wd) { float f = abs(fract(x - 0.5) - 0.5), q = fwidth(x); return (1.0 - S(wd, wd + q * 1.3, f)) * clamp(wd * 2.6 / max(q, 0.0001), 0.0, 1.0); }
    static float2 brick(float2 p) { return float2(p.x / 4.6 + M(floor(p.y / 3.1), 2.0) * 0.5, p.y / 3.1); }
    static float3 tile(float2 p, float z, float sx, Slots v) {
        float4 A = float4(0.0); float2 q = brick(p); float h = H(float2(floor(q.x), floor(q.y))), j = max(ln(q.x, 0.011), ln(q.y, 0.016)); float3 ink = v[46].rgb;
        over(A, float3(0.0), (0.06 + 0.20 * h) * 0.7); over(A, ink, 0.018 * h); over(A, ink, (ln(q.x + 0.018, 0.008) + ln(q.y + 0.03, 0.010)) * 0.07 * (1.0 - j)); over(A, float3(0.0), j * 0.55);
        float wob = N(p * 1.7) * 0.05 + h * 0.02, s1 = N(float2((sx + wob) * 15.0 + 3.0, 1.0)), s2 = N(float2((sx + wob) * 11.0 + 31.0, 4.0));
        float k = v[6].z * 1.7 * (0.35 + 0.65 * N(p * float2(0.7, 0.9))) * S(16.0, 60.0, z) * (1.0 - j * 0.6);
        over(A, v[44].rgb, pow(s1, 5.0) * k); over(A, v[45].rgb, pow(s2, 5.0) * k);
        float m = z < 0.5 ? 1.0 : clamp(v[5].w / v[5].z * 9.6 / z / 170.0, 0.0, 1.0); m = m * m * (3.0 - 2.0 * m);
        return mix(v[2].rgb, A.rgb, A.a * m);
    }
    fragment float4 cyFloorLight(Floor in [[stage_in]], Slots v [[buffer(0)]]) {
        float sx = (in.position.x / v[5].x * 2.0 - 1.0) / v[1].x; float3 e = in.w - v[0].xyz; float d = length(e), al = 1.0, wet = v[8].y; float2 w = in.w.xy, p = float2(w.x * 6.0, -130.0 - w.y * 6.0);
        float3 b = tile(p, w.y * 6.0, sx, v);
        if (wet > 0.001) {
            float2 q = brick(p); float r = floor(q.y), h = H(float2(floor(q.x), r)), j = max(ln(q.x, 0.011), ln(q.y, 0.016)), pd = S(0.40, 0.60, N(w * 0.62 + 4.0) * 0.62 + N(w * 2.3) * 0.38), fr = pow(1.0 - clamp(-e.z / d, 0.0, 1.0), 3.0);
            // 每块砖微微不平，水面映出来的东西一块一块错开
            float2 tl = (float2(h, H(float2(r, floor(q.x) + 3.0))) - 0.5) * 0.045 * (1.0 - 0.75 * pd) + (float2(N(w * float2(9.0, 5.0)), N(w * float2(8.0, 6.0) + 7.0)) - 0.5) * 0.05;
            float3 sk = sky(normalize(float3(e.x / d + tl.x, e.y / d, abs(e.z) / d + tl.y + 0.012)), v), c = float3(0.028, 0.036, 0.044) * v[4].z * (0.5 + h) * (0.6 + 0.8 * N(w * 5.0));
            float pa = abs(e.x / d + tl.x * 1.4) / (0.085 * v[4].y + 0.05 * N(float2(w.y * 3.0, w.x * 2.0)));
            pa = exp(-pa * pa) * (0.30 + 0.70 * N(float2(w.x * 7.0, w.y * 3.1))) * S(0.0, 0.35, fr);
            c += sk * (0.10 + 0.62 * fr) * (0.55 + 0.45 * pd) + v[3].rgb * v[4].x * pa * (0.34 + 0.30 * pd);
            float2 a = normalize(e.xy); float dd = length(e.xy);
            for (int i = 0; i < 10; i++) {
                float4 L = v[22 + i]; float2 t = L.xy - v[0].xy; float D = length(t), x = a.x * t.y / D - a.y * t.x / D + tl.x * 0.5, k = log(dd / (D * v[0].z / (v[0].z + L.z))) / 0.62, wd = 0.030 + 0.035 * N(float2(w.y * 2.7, float(i) * 7.0));
                float3 col = v[32 + i].rgb * L.w; float2 u = w - L.xy;
                c += col * exp(-x * x / (wd * wd)) * exp(-k * k * (k > 0.0 ? 2.6 : 0.9)) * (0.25 + 0.75 * N(float2(w.x * 9.0, w.y * 4.3))) * (0.45 + 0.75 * pd) * step(dd, D * 1.02) * S(0.0, 4.0, t.y);
                c += col * (0.05 + 0.11 * h) / (0.5 + dot(u, u) * 0.55);
            }
            c *= 1.0 - 0.62 * j; float fo = clearness(d, v); c = mix(sky(e / d, v), c, fo);
            al = mix(1.0, 1.0 - (0.34 + 0.30 * pd) * (1.0 - j * 0.5) * fo, wet); b = mix(b, c + b * 0.25 * step(-15.0, w.y), wet);
        }
        return opened(b * al, al, opening(in.position.xy, v).y, v);
    }

    // 低清的倒影贴回来：每块石板歪一点，水面再抖一点，灯就断成一截一截
    constexpr sampler softSampler(filter::linear, address::clamp_to_edge);
    fragment float4 cyMirror(Full in [[stage_in]], Slots v [[buffer(0)]], texture2d<float> town [[texture(0)]]) {
        float q = (in.v.y - v[1].z) / v[1].y; if (q > -0.004) discard_fragment();
        float y = v[0].z / max(-q, 0.004); float2 g = float2(in.v.x / v[1].x * y + v[0].x, v[0].y + y), b = brick(float2(g.x * 6.0, -130.0 - g.y * 6.0)); float h = H(floor(b));
        float a = min(1.0, 7.0 / y) * S(1.5, 7.0, y + 1.0), s = 0.012 * min(1.0, 7.0 / y);
        float2 o = float2(N(g * float2(7.0, 5.0)) - 0.5 + (h - 0.5) * 0.5, (N(g * float2(4.0, 16.0)) - 0.5) * 2.2 + (h - 0.5) * 1.6) * float2(0.011, 0.012) * a, u = in.v * 0.5 + 0.5 + o; u.y = 1.0 - u.y;
        float4 c = town.sample(softSampler, u) * 0.34 + town.sample(softSampler, u - float2(0.0, s)) * 0.24 + town.sample(softSampler, u + float2(0.0, s)) * 0.24 + town.sample(softSampler, u - float2(0.0, s * 2.4)) * 0.18;
        return c * (1.0 - opening(in.position.xy, v).y);
    }

    // 雨：细线，只有背着光才看得见
    struct Rain { float4 position [[position]]; float k, q; };
    vertex Rain cyRain(uint id [[vertex_id]], Slots v [[buffer(0)]], const device float4 *drops [[buffer(1)]]) {
        const float2 at[6] = { float2(-1.0, 0.0), float2(1.0, 0.0), float2(1.0, 1.0), float2(-1.0, 0.0), float2(1.0, 1.0), float2(-1.0, 1.0) };
        float4 a = drops[id / 6]; float2 c = at[id % 6]; Rain o;
        float3 p = float3((a.x - 0.5) * 9.0, fract(a.y - v[0].y / 22.0) * 22.0 + v[0].y, fract(a.z - v[0].w * (0.95 + 0.5 * a.w)) * 10.5 - 0.4);
        p.z += c.y * (0.30 + 0.34 * a.w); p.y += c.y * v[8].w; p.x += c.y * 0.02; float d = p.y - v[0].y;
        o.position = pj(p, v); o.position.x += c.x * max(1.0, 0.0035 * v[5].w / max(d, 0.1)) / v[5].x * o.position.w;
        if (p.y < v[8].x || d < 0.45) o.position = float4(2.0, 2.0, 2.0, 1.0);
        o.q = c.y; o.k = S(0.45, 1.1, d) * S(22.0, 14.0, d) * (0.4 + 0.6 * a.w) * v[8].z; return o;
    }
    fragment float4 cyRainLight(Rain in [[stage_in]], Slots v [[buffer(0)]]) { return float4(v[3].rgb * in.k * in.q * (1.0 - in.q) * 1.68, 0.0); }

    // 灯和招牌在湿空气里的一团，一盏三组：位置、半宽半高、颜色
    struct Puff { float4 position [[position]]; float2 v; float3 c; };
    vertex Puff cyPuff(uint id [[vertex_id]], uint which [[instance_id]], Slots v [[buffer(0)]], constant float4 *a [[buffer(1)]]) {
        a += which * 3; Puff o; o.v = float2((id & 1) == 0 ? -1.0 : 1.0, id < 2 ? -1.0 : 1.0); o.c = a[2].rgb;
        o.position = pj(a[0].xyz + float3(o.v.x * a[1].x, 0.0, o.v.y * a[1].y), v); return o;
    }
    fragment float4 cyPuffLight(Puff in [[stage_in]]) { return float4(in.c * max(exp(-dot(in.v, in.v) * 4.6) - 0.01, 0.0), 0.0); }
    // 灯照下来的一柱湿空气
    vertex Puff cyBeam(uint id [[vertex_id]], Slots v [[buffer(0)]], constant float4 *a [[buffer(1)]]) {
        Puff o; o.v = float2(((id & 1) == 0 ? -1.0 : 1.0) * a[1].y, id < 2 ? 0.0 : 1.0); o.c = a[2].rgb;
        o.position = pj(float3(a[0].x + o.v.x, a[0].y, a[0].z * o.v.y), v); return o;
    }
    fragment float4 cyBeamLight(Puff in [[stage_in]], constant float4 *a [[buffer(1)]]) {
        float x = in.v.x / mix(a[1].y, a[1].x, in.v.y); return float4(in.c * max(1.0 - x * x, 0.0) * (0.10 + 0.90 * in.v.y * in.v.y), 0.0);
    }

    // 票夹页：一张能被推皱的底，上面贴着四块。单位是点，中心在屏幕正中，y 朝下
    // d：0 哪一块 ｜ 1 是什么（0 底 1 贴着的 2 影子）、影子拖多长、边上多亮 ｜ 2 挪到哪、是不是整块翘 ｜ 3 里侧 上沿翘多少、横竖切几格
    struct Page { float4 position [[position]]; float2 q; float3 P; };
    static float4 onPage(float3 P, Slots v) { return pj(float3(P.x / v[9].y, v[9].w - P.z / v[9].y, v[9].z - P.y / v[9].y), v); }
    vertex Page cyPage(uint id [[vertex_id]], Slots v [[buffer(0)]], constant float4 *d [[buffer(1)]]) {
        const float2 at[6] = { float2(0.0, 0.0), float2(1.0, 0.0), float2(1.0, 1.0), float2(0.0, 0.0), float2(1.0, 1.0), float2(0.0, 1.0) };
        uint cell = id / 6, cols = uint(d[3].z); float2 u = (float2(cell % cols, cell / cols) + at[id % 6]) / d[3].zw, a = u * 2.0 - 1.0, p = d[0].xy + u * d[0].zw; Page o; o.q = p;
        if (d[2].w > 0.5) { o.P = float3(p + d[2].xy, d[2].z + abs(d[3].x) * (0.5 + 0.5 * a.x * sign(d[3].x)) + d[3].y * (0.5 - 0.5 * a.y)); }
        else {
            float dy = max(max(v[10].y - p.y, p.y - v[10].z), 0.0), s = v[9].x * exp(-dy * dy / 9000.0), ax = abs(p.x), sg = p.x < 0.0 ? -1.0 : 1.0, h = 0.0, L = 330.0, e = ax - v[10].x;
            if (e > 0.0) {
                float c = (L - s) / L, k = e / L * 7.0 + 0.35 * sin(p.y * 0.011 + sg) + 0.12 * sin(p.y * 0.031);
                ax = v[10].x + s + e * c; h = (1.0 - abs(fract(k) - 0.5) * 2.0) * L / 14.0 * sqrt(max(1.0 - c * c, 0.0)) * min(1.0, e / 12.0);
            } else { float k = ax / v[10].x; ax += s * k * k * k; }
            o.P = float3(sg * ax, p.y, h);
        }
        o.position = onPage(o.P, v); return o;
    }
    static float3 paper(float2 q, Slots v, texture2d<float> page) { return page.sample(softSampler, q / v[7].xy + 0.5).rgb; }
    // 和页面底色差多少，就当这里贴着东西
    static float printed(float2 q, Slots v, texture2d<float> page) { return S(0.02, 0.10, length(paper(q, v, page) - v[42].rgb)); }
    fragment float4 cyPageLight(Page in [[stage_in]], Slots v [[buffer(0)]], constant float4 *d [[buffer(1)]], texture2d<float> page [[texture(0)]]) {
        float3 P = in.P, lt = v[3].rgb; float g = v[11].x, I0 = v[11].y, top = v[10].y, bot = v[10].z; float3 n = normalize(cross(dfdx(P), dfdy(P))); if (n.z < 0.0) n = -n;
        if (g > 0.0 && abs(P.x) < g && P.y > top && P.y < bot) discard_fragment();
        float2 c = float2(clamp(P.x, -g, g), clamp(P.y, top + 8.0, bot - 8.0)), dl = P.xy - c; float r = length(dl); float2 ld = dl / max(r, 0.01);
        float I = I0 * max(dot(n, normalize(float3(-ld * r, 46.0))), 0.0) * 110.0 / (r + 70.0), k = min(1.0, I0);
        if (d[1].x < 0.5) return float4(mix(paper(in.q, v, page), v[42].rgb, k) + lt * float3(0.80, 0.95, 1.0) * I * 0.105 + (H(in.position.xy) - 0.5) / 255.0 * k, 1.0);
        if (d[1].x > 1.5) {
            // 影子朝背光那边拖
            float a = 0.0, m = d[1].y + 6.0; float2 low = d[0].xy + m, high = d[0].xy + d[0].zw - m;
            for (int i = 0; i < 10; i++) { float t = (float(i) + 0.5 + 0.8 * (H(in.q) - 0.5)) / 10.0; float2 z = P.xy - d[2].xy - ld * t * d[1].y; if (all(z > low) && all(z < high)) a = max(a, printed(z, v, page) * (1.0 - t * 0.85)); }
            return float4(0.0, 0.0, 0.0, a * 0.92 * k);
        }
        float3 t = paper(in.q, v, page); float a = printed(in.q, v, page), rim = max(a - printed(in.q - ld * 2.2, v, page), 0.0), bk = max(a - printed(in.q + ld * 2.2, v, page), 0.0);
        float3 col = t * mix(1.0, min(v[11].z + I * d[1].z, 1.12), k) + lt * rim * k * d[1].w * (120.0 / (r + 60.0)); col *= 1.0 - 0.75 * bk * k * min(1.0, d[1].w * 1.3);
        a = mix(1.0, a, k); return float4(col * a, a);
    }

    // 两扇门和它们的厚度。一个顶点七个数：位置 3、票上的坐标 2、哪一面、跟哪扇门走
    struct Leaf { float4 position [[position]]; float3 P; float4 k; };
    vertex Leaf cyLeaf(uint id [[vertex_id]], Slots v [[buffer(0)]], const device float *a [[buffer(1)]]) {
        a += id * 7; Leaf o; o.P = float3(a[0] + v[9].x * a[6], a[1], a[2]); o.k = float4(a[3], a[4], a[5], a[6]); o.position = onPage(o.P, v); return o;
    }
    fragment float4 cyLeafLight(Leaf in [[stage_in]], Slots v [[buffer(0)]], texture2d<float> page [[texture(0)]]) {
        float3 P = in.P, lt = v[3].rgb; float4 k = in.k, tk = v[10], at = v[43]; float2 uv = k.xy; float3 c = page.sample(softSampler, at.xy + uv * at.zw).rgb;
        if (k.z > 1.5 && abs(P.x) > v[11].x + 0.5) discard_fragment();
        if (k.z < 0.5) {
            float edge = abs(uv.x - 0.5) * 2.0 * tk.x; float2 b = abs(float2((uv.x - 0.5) * 2.0 * tk.x, (uv.y - 0.5) * (tk.z - tk.y))) - float2(tk.x, (tk.z - tk.y) * 0.5) + tk.w;
            float a = clamp(0.5 - (length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - tk.w) * v[11].w, 0.0, 1.0);
            // 背着光：正面暗下去，只有靠缝的一条被照亮
            float3 o = c * mix(1.0, 0.26 + 0.62 * exp(-edge / 14.0) + 0.42 * exp(-edge / 70.0), min(1.0, v[11].y * 0.9)); o += lt * min(1.0, v[11].y) * (1.0 - S(0.5, 1.6, edge)) * 0.5;
            return float4(o * a, a);
        }
        // 厚度：封面的颜色一直透到边上，被门里的光照亮
        float dp = clamp(-P.z / v[13].y, 0.0, 1.0);
        if (k.z < 1.5) {
            float3 e = page.sample(softSampler, at.xy + float2(0.5 + sign(k.w) * 0.004, min(uv.y, 0.74)) * at.zw).rgb;
            return float4((mix(e, float3(dot(e, float3(0.33))), 0.15) * 1.05 + 0.05) * lt * (0.9 + 0.1 * sin(dp * 31.0 + N(P.yz * float2(0.2, 3.0)) * 2.0)) * (0.30 + 0.95 * dp) * 1.25 + lt * (S(0.07, 0.0, dp) * 0.7 + S(0.93, 1.0, dp) * 0.35), 1.0);
        }
        return float4(float3(0.02, 0.026, 0.03) + lt * (0.05 + 0.30 * dp * dp + 0.55 * S(0.92, 1.0, dp) + 0.6 * S(0.06, 0.0, dp) * step(2.5, k.z)) * (0.85 + 0.15 * N(P.xz * float2(0.08, 1.0))), 1.0);
    }

    // 最上面一层：缝里漏出来的光
    fragment float4 cyLeak(Full in [[stage_in]], Slots v [[buffer(0)]]) {
        float2 p = in.v * v[7].xy * float2(0.5, -0.5), e = max(abs(float2(p.x, p.y - (v[12].y + v[12].z) * 0.5)) - float2(v[12].x, (v[12].z - v[12].y) * 0.5), 0.0); float r = length(e);
        float3 c = v[3].rgb * v[12].w * (0.42 * exp(-r / 2.6) + 0.13 * exp(-r / 16.0) + 0.055 * exp(-r / 110.0));
        if (r <= 0.0) c = c * v[13].x * 0.4 + v[3].rgb * v[13].x;
        return float4(c + (H(in.position.xy) - 0.5) / 255.0 * min(1.0, v[12].w), 0.0);
    }
    """
}
#endif
