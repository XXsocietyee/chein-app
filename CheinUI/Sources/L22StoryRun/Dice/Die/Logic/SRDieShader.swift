import Foundation

/// 着色器原文，运行时编译。逐段照网页 die.js 的片元着色器翻，数值一个不改。
/// 放在 Logic 里是因为它只是一段字：Linux 上能把它抽出来当 C++ 编译，检查类型、画出样张。
enum SRDieShader {
    static let vertex = "srDieVertex", fragment = "srDieFragment", groundVertex = "srDieGroundVertex", groundFragment = "srDieGroundFragment"

    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct U {
        float4 place, turn, lens, eye, look, front;
        float4 base, ink, edge, glow, result, warm, gold;
        float4 lamps, luck, text, shade, floorGlow, ground;
    };
    struct V { packed_float3 p; packed_float3 n; packed_float2 q; float number; float seam; };
    struct Mid {
        float4 position [[position]];
        float3 o; float3 n; float3 wn; float3 w; float2 q; float number; float seam;
    };
    struct GroundMid { float4 position [[position]]; float2 p; };

    static float3 spin(float4 q, float3 v) { float3 t = 2.0 * cross(q.xyz, v); return v + q.w * t + cross(q.xyz, t); }
    /* 屏幕上的位置 = 宽的一半 + x·焦距/远，地平线 + (9.6 − y)·焦距/远；和 DGCamera.project 同一条式子 */
    static float4 lensed(constant U& u, float3 w) {
        float d = u.eye.z - w.z;
        float x = (w.x - u.eye.x) * u.lens.x * 2.0 / u.lens.y;
        float y = d - 2.0 * (u.lens.w * d + (u.eye.y - w.y) * u.lens.x) / u.lens.z;
        return float4(x, y, (d - 1.0) * 100.0 / 99.0, d);
    }

    vertex Mid srDieVertex(uint id [[vertex_id]], constant V* vs [[buffer(0)]], constant U& u [[buffer(1)]]) {
        Mid m;
        float3 p = float3(vs[id].p), n = float3(vs[id].n);
        m.o = p; m.n = n; m.q = float2(vs[id].q); m.number = vs[id].number; m.seam = vs[id].seam;
        m.wn = spin(u.turn, n);
        m.w = u.place.xyz + spin(u.turn, p) * u.place.w;
        m.position = lensed(u, m.w);
        return m;
    }

    static float hash1(float3 a) { float3 p = fract(a * float3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
    static float noise3(float3 p) {
        float3 i = floor(p), u = fract(p);
        u = u * u * (3.0 - 2.0 * u);
        return mix(mix(mix(hash1(i), hash1(i + float3(1, 0, 0)), u.x), mix(hash1(i + float3(0, 1, 0)), hash1(i + float3(1, 1, 0)), u.x), u.y),
                   mix(mix(hash1(i + float3(0, 0, 1)), hash1(i + float3(1, 0, 1)), u.x), mix(hash1(i + float3(0, 1, 1)), hash1(i + float3(1, 1, 1)), u.x), u.y), u.z);
    }
    /* 面上这一点离数字的边多远：里面正，外面负。换字的时候旧的边先烧化，再长成新的 */
    static float carved(texture2d_array<float> map, sampler s, constant U& u, float number, float2 p) {
        float2 c = float2(p.x / 0.64 + 0.5, 0.5 - p.y / 0.8);
        if (c.x < 0.01 || c.x > 0.99 || c.y < 0.01 || c.y > 0.99) return -1.0;
        if (u.text.w > -0.5 && abs(number - u.look.w) < 0.5) {
            float mx = u.text.y;
            float a = map.sample(s, c, uint(u.text.z + 0.5), level(0.0)).r * 2.0 - 1.0, b = map.sample(s, c, uint(u.text.w + 0.5), level(0.0)).r * 2.0 - 1.0;
            float g = noise3(float3(p * 26.0, 3.0)) - 0.5, mid = 1.0 - abs(mx * 2.0 - 1.0);
            return mix(a, b, clamp(mx * 1.6 - 0.3 + g * 0.6 * mid, 0.0, 1.0)) - 0.55 * mid * (0.35 + g);
        }
        return map.sample(s, c, uint(number - 0.5), level(0.0)).r * 2.0 - 1.0;
    }
    /* 金：随着转动和视线，从暗铜扫到亮白 */
    static float3 metalSheen(float3 r, float2 p, float3 gm, float t) {
        float a = 0.5 + 0.5 * sin(r.y * 5.0 + r.x * 3.5 + p.y * 6.0 + p.x * 3.0);
        a = a * a * (3.0 - 2.0 * a);
        float sw = pow(max(0.0, sin(t * 0.8 - (p.x + p.y) * 2.2)), 30.0);
        return (a < 0.5 ? mix(gm * float3(0.80, 0.70, 0.52), gm, a * 2.0) : mix(gm, mix(gm, float3(1.0, 0.98, 0.9), 0.72), a * 2.0 - 1.0)) + sw * 0.35;
    }
    static float star4(float2 a, float r) { float2 p = abs(a) / r; return smoothstep(0.0, 0.22, 1.0 - pow(p.x + 0.0001, 0.52) - pow(p.y + 0.0001, 0.52)); }

    fragment float4 srDieFragment(Mid in [[stage_in]], constant U& u [[buffer(1)]], texture2d_array<float> map [[texture(0)]], sampler smp [[sampler(0)]]) {
        const float t = u.eye.w, face = u.look.w, kind = u.front.w, dk = u.base.w, h = u.ink.w, lit = u.edge.w, sm = u.glow.w, fill = u.result.w, front = u.warm.w, dimN = u.gold.w;
        const float gold = u.lamps.x, gild = u.lamps.y, ash = u.lamps.z, lw = u.lamps.w, lk = u.luck.x, cv = u.luck.y, au = u.luck.z, burn = u.luck.w, cool = u.text.x;
        const float3 fn = u.front.xyz, base = u.base.xyz, ink = u.ink.xyz, edge = u.edge.xyz, glow = u.glow.xyz, res = u.result.xyz, lc = u.warm.xyz, gm = u.gold.xyz;
        const float3 grey = float3(0.3, 0.59, 0.11);
        const float3 o = in.o; const float2 q = in.q; const float f = in.number;
        float3 N = normalize(in.n), Vo = normalize(u.look.xyz - o), W = normalize(in.wn), L = normalize(float3(-0.5, 0.72, 0.5)), VW = normalize(u.eye.xyz - in.w);
        float d = max(dot(W, L), 0.0), hm = 0.5 + 0.5 * W.y, fr = pow(1.0 - max(dot(W, VW), 0.0), 3.0);
        float E = clamp(in.seam, 0.0, 1.0), me = (f > 0.5 && abs(f - face) < 0.5) ? 1.0 : 0.0;
        float rad = length(o - fn * 0.795), fo = smoothstep(-0.35, 0.95, dot(normalize(o), fn)), go = 1.0 - smoothstep(front - 0.35, front, rad);
        /* 幸运：第几面亮了几分；烧掉时从里面一块块化开，边上还红着 */
        float la = (f > 0.5 && f < 5.5) ? clamp(lk - f + 1.0, 0.0, 1.0) : 0.0, kp = 1.0, em = 0.0;
        if (burn > 0.001) {
            float bn = noise3(o * 6.0 + 3.0) * 0.62 + noise3(o * 17.0) * 0.38, bf = 0.17 + burn * 0.66;
            kp = smoothstep(bf, bf + 0.05, bn);
            em = exp(-abs(bn - bf - 0.02) * 26.0) * (1.0 - smoothstep(0.8, 1.0, burn));
        }
        float bloom = la * (1.0 - la) * 4.0, A = max(au * kp, me * lw), gs = max(au * kp * gild, lw);
        la = max(la * kp, me * lw) * (1.0 - 0.35 * dimN * (1.0 - me));
        float3 RV = reflect(-VW, W), G = mix(mix(glow, gm, gs * 0.8), res, go);

        /* 肚子里的光：星尘、灯笼纸、余烬、灯管 */
        float3 rd = refract(-Vo, N, 0.7), I = float3(0.0);
        if (kind < 0.5) {
            float a = 0.0, c2 = cos(t * 0.55), s2 = sin(t * 0.55);
            float3 st = float3(0.0);
            for (int i = 0; i < 6; i++) {
                float3 p = o + rd * (0.10 + 0.23 * float(i));
                float r = length(p), tw = 2.4 * (1.0 - r), c = cos(tw), s = sin(tw);
                float2 xz = float2(c2 * p.x + s2 * p.z, -s2 * p.x + c2 * p.z);
                p = float3(xz.x, p.y, xz.y);
                float2 xy = float2(c * p.x + s * p.y, -s * p.x + c * p.y);
                p = float3(xy.x, xy.y, p.z);
                float z = noise3(p * 3.1 + float3(0.0, t * 0.12, 0.0));
                a += smoothstep(0.42, 0.88, z) * (1.0 - smoothstep(0.15, 1.0, r)) * 0.34 + exp(-r * r * 7.0) * 0.12;
                float3 g = p * (7.0 + float(i) * 0.7), k = floor(g);
                float v = hash1(k + 7.0);
                if (v > 0.86) {
                    float3 j = fract(g) - 0.5 - (float3(hash1(k + 1.0), hash1(k + 2.0), hash1(k + 3.0)) - 0.5) * 0.5;
                    st += mix(float3(1.0), G, 0.35) * exp(-dot(j, j) * 70.0) * (0.55 + 0.45 * sin(t * 3.0 + v * 90.0)) * (1.0 - smoothstep(0.7, 1.02, r));
                }
            }
            I = G * (a * a * 1.25 + a * 0.42);
            I *= 1.0 / (1.0 + 1.15 * dot(I, float3(0.33)));
            I += st * 1.2;
        } else if (kind < 1.5) {
            float b = length(cross(o, rd)), fb = noise3(o * float3(20.0, 5.0, 20.0)) * 0.55 + noise3(o * float3(6.0, 24.0, 9.0) + 4.0) * 0.45;
            I = (mix(G, float3(1.0, 0.96, 0.82), 0.30 * exp(-b * b * 6.0)) * (exp(-b * b * 2.2) * 1.25 + 0.20)) * (0.50 + 0.85 * fb);
        } else if (kind < 2.5) {
            float3 p = o * 2.7;
            p += 0.35 * (noise3(p * 1.7) - 0.5);
            float a = 1.0 - abs(2.0 * noise3(p) - 1.0), b = 1.0 - abs(2.0 * noise3(p * 2.3 + 9.0) - 1.0);
            float cr = smoothstep(0.84, 0.985, a) + 0.55 * smoothstep(0.88, 0.99, b), br = 0.45 + 0.75 * noise3(o * 2.2 + float3(0.0, -t * 0.35, t * 0.2));
            I = mix(G, float3(1.0, 0.93, 0.75), 0.35 * smoothstep(0.8, 1.4, cr * br)) * cr * br * 1.35 + G * 0.10 * br;
        } else {
            float3 ax = float3(0.0, 1.0, 0.0), cr = cross(rd, ax);
            float l = max(length(cr), 0.05), b = abs(dot(o, cr)) / l, al = clamp(1.2 - abs(dot(o + rd * 0.8, ax)) * 1.1, 0.0, 1.0);
            float fl = step(0.06, noise3(float3(t * 9.0, 1.0, 1.0)));
            I = (mix(G, float3(1.0), 0.55) * (1.0 - smoothstep(0.045, 0.10, b)) * 0.9 + G * exp(-b * 5.5) * 0.55) * al * mix(1.0, fl, step(h, 0.6));
        }

        /* 外壳 */
        float lm = dot(base, grey);
        float3 B = mix(base, edge, E * 0.42 * (1.0 - 0.55 * lm));
        float sh = 0.40 + 0.34 * hm + 0.42 * d;
        if (kind > 0.5 && kind < 1.5) B *= 0.93 + 0.12 * noise3(o * float3(26.0, 7.0, 26.0));
        if (kind > 1.5 && kind < 2.5) B *= 0.72 + 0.5 * noise3(o * 7.0) * noise3(o * 19.0 + 3.0) + 0.12;
        float3 C = B * sh * mix(1.0, dk, lm);
        C *= 1.0 - (kind < 1.5 ? 0.46 : 0.30) * lit;
        float tr = kind < 0.5 ? 0.86 : kind < 1.5 ? 0.42 : kind < 2.5 ? 0.55 : 0.35;
        C *= 1.0 - tr * clamp(h, 0.0, 1.0);
        C += I * h;
        float3 Hh = normalize(L + VW);
        float gl = (1.0 - 0.9 * me * max(lit, h)) * (1.0 - 0.45 * lit) * (kind < 0.5 ? 0.8 : kind < 1.5 ? 0.16 : kind < 2.5 ? 0.22 : 1.15);
        C += gl * (pow(max(dot(W, Hh), 0.0), kind > 2.5 ? 120.0 : 70.0) * 0.55 + fr * (0.16 + 0.2 * W.y));

        /* 棱上的金：每套一种长法 */
        float nk = 0.0;
        if (gs > 0.002) {
            float gd = smoothstep(0.05, 0.55, E);
            float3 mz = metalSheen(RV, float2(o.x, o.y) * 1.5 + o.z, gm, t);
            if (kind < 0.5) {
                C = mix(C, mz * 0.95, gs * gd * 0.9);
                float3 g = o * 13.0, kk = floor(g), j = fract(g) - 0.5;
                float v = hash1(kk + 11.0);
                if (v > 0.80) nk = exp(-dot(j, j) * 26.0) * pow(0.5 + 0.5 * sin(t * 2.6 + v * 160.0 + dot(RV, float3(9.0))), 4.0) * 1.6;
            } else if (kind < 1.5) {
                float lf = smoothstep(0.26, 0.44, noise3(o * 9.0) * 0.75 + noise3(o * 24.0) * 0.25);
                C = mix(C, mz * (0.84 + 0.22 * noise3(o * 30.0)), gs * smoothstep(0.0, 0.3, E) * lf);
                nk = smoothstep(0.70, 0.76, noise3(o * 9.0 + 2.0) * 0.7 + noise3(o * 33.0) * 0.3);
            } else if (kind < 2.5) {
                float3 p = o * 3.1;
                p += 0.35 * (noise3(p * 1.7) - 0.5);
                float v = smoothstep(0.93, 0.985, 1.0 - abs(2.0 * noise3(p) - 1.0)), fl = 0.65 + 0.5 * noise3(o * 3.0 + float3(0.0, -t * 0.5, 0.0));
                C = mix(C, mix(gm, float3(1.0, 0.95, 0.7), 0.5 * fl) * fl * 1.1, gs * smoothstep(0.35, 0.8, E + 0.35 * (noise3(o * 13.0) - 0.5)));
                nk = v;
            } else {
                float pu = pow(0.5 + 0.5 * sin(dot(o, float3(5.0, 8.0, 3.0)) - t * 3.0), 8.0);
                C = mix(C, gm * (0.75 + 0.9 * pu) + pu * 0.25, gs * smoothstep(0.35, 0.75, E));
            }
        }

        if (f < 0.5) C += float3(1.0, 0.42, 0.10) * em * au * 0.8;
        /* 刻在面上的数。导数要在分支外面取，不然边上会花 */
        float s = f > 0.5 ? carved(map, smp, u, f, q) : -1.0;
        float aw = fwidth(s);
        float e1 = -q.y, e2 = 0.866 * q.x + 0.5 * q.y, e3 = -0.866 * q.x + 0.5 * q.y, ed = max(e1, max(e2, e3)), edw = fwidth(ed);
        if (f > 0.5) {
            float aa = max(aw, 0.004) * 0.75, inn = smoothstep(-aa, aa, s);
            float2 k = float2(-0.007, 0.007);
            float bev = clamp((carved(map, smp, u, f, q + k) - carved(map, smp, u, f, q - k)) * 2.6, -1.0, 1.0);
            float rim = 1.0 - smoothstep(0.0, 0.22, abs(s));
            float3 nc = ink * (0.62 + 0.5 * hm);
            if (kind > 0.5 && kind < 1.5) nc = mix(nc, base * 0.05, smoothstep(0.06, 0.34, h) * 0.97 * (1.0 - lit * me));
            nc = mix(nc, float3(dot(nc, grey)) * float3(0.97, 1.0, 1.06), cool * kp * (1.0 - lit * me));
            float3 ll = lc * (0.72 + 0.36 * hm) * (1.0 + 0.35 * h), mg = metalSheen(RV, q, gm, t);
            if (kind > 0.5 && kind < 1.5) mg *= 0.92 + 0.20 * noise3(float3(q * 30.0, 2.0));
            else if (kind > 1.5 && kind < 2.5) {
                float fl = noise3(float3(q * 9.0 - float2(0.0, t * 0.35), 1.0));
                mg = mix(gm * float3(0.95, 0.72, 0.5), mix(gm, float3(1.0, 0.96, 0.78), 0.75), smoothstep(0.15, 0.8, fl)) * 1.05;
            } else if (kind > 2.5) mg = mix(gm, float3(1.0, 0.97, 0.8), smoothstep(0.05, 0.28, s) * 0.7) * 1.04;
            float3 line = mix(ll, mg, A);
            float LN = 0.0, cw = max(cv, me * lw * 1.1);
            if (gs > 0.002) C = mix(C, mg, nk * gs * (1.0 - la) * (1.0 - smoothstep(-0.42, -0.12, s)) * (kind < 0.5 ? 1.0 : 0.8) * (1.0 - 0.8 * lit));
            if (la > 0.001) {
                float3 pl = mix(base * 0.42, float3(0.062, 0.052, 0.05), smoothstep(0.10, 0.32, lm));
                C = mix(C, pl * sh + gm * (0.018 + 0.05 * A) + C * 0.10 * h, la * 0.94);
                /* 刻线：从三个角往中间走，几颗幸运走多远；满了才合上 */
                float al = ed == e1 ? abs(q.x) : ed == e2 ? abs(0.866 * q.y - 0.5 * q.x) : abs(0.866 * q.y + 0.5 * q.x);
                float tc = al / 0.45, co = smoothstep(1.0 - cw - 0.05, 1.0 - cw, tc), ap = max(edw, 0.003), ln = 0.0;
                float2 c1 = q - float2(0.0, 0.41), c2 = q - float2(-0.355, -0.205), c3 = q - float2(0.355, -0.205);
                if (kind < 0.5) {
                    ln = (1.0 - smoothstep(0.006, 0.006 + ap, abs(ed - 0.258))) * co * 0.8;
                    float r = 0.05 + 0.075 * min(cw, 1.0) * (0.9 + 0.1 * sin(t * 2.0));
                    ln = max(ln, max(star4(c1, r * 1.25), max(star4(c2, r), star4(c3, r))));
                } else if (kind < 1.5) {
                    float rg = (noise3(float3(q * 34.0, 4.0)) - 0.5) * 0.022;
                    ln = (1.0 - smoothstep(0.0, ap * 1.6, abs(ed - 0.251 + rg) - 0.017)) * co * smoothstep(0.07, 0.17, noise3(float3(q * 20.0, 9.0)));
                } else if (kind < 2.5) {
                    float rg = (noise3(float3(q * 8.0, f)) - 0.5) * 0.05 + (noise3(float3(q * 30.0, f)) - 0.5) * 0.014;
                    ln = (1.0 - smoothstep(0.0, ap * 1.4, abs(ed - 0.246 + rg * 0.8) - 0.007 - 0.006 * A)) * co;
                    float v = smoothstep(0.90, 0.98, 1.0 - abs(2.0 * noise3(float3(q * 6.5, f * 3.0)) - 1.0)) * (1.0 - smoothstep(-0.3, -0.10, s));
                    ln = max(ln, v * smoothstep(0.75 - cw * 0.5, 1.05 - cw * 0.5, tc));
                } else {
                    ln = (1.0 - smoothstep(0.0, ap * 1.3, abs(ed - 0.252) - 0.006)) * co;
                    float pd = min(length(c1), min(length(c2), length(c3)));
                    ln = max(ln, 1.0 - smoothstep(0.0, ap * 1.3, abs(pd - 0.026) - 0.008));
                    ln = max(ln, (1.0 - smoothstep(0.0, ap, abs(ed - 0.222) - 0.004)) * smoothstep(1.0 - cw * 0.62, 1.0 - cw * 0.62 + 0.03, tc) * step(tc, 0.80));
                    ln *= 0.8 + 0.7 * pow(0.5 + 0.5 * sin(tc * 7.0 + t * 3.4 + f), 6.0) * max(A, 0.25);
                }
                LN = clamp(ln, 0.0, 1.0) * la * (1.0 - inn);
                C = mix(C, line * (1.0 + 0.25 * A), LN);
                C += line * exp(-clamp(-s, 0.0, 1.0) * 6.0) * (0.05 + 0.11 * cv + 0.12 * A) * la * (1.0 - inn);
                nc = mix(nc, line, la);
                nc += lc * bloom * 0.8;
                C += lc * bloom * 0.25;
            }
            C += float3(1.0, 0.42, 0.10) * em * step(0.002, max(clamp(lk - f + 1.0, 0.0, 1.0) * step(f, 5.5), au * 0.5)) * 1.1;
            float con = abs(lm - dot(ink, grey));
            C *= 1.0 - (0.34 * smoothstep(-0.16, 0.0, s) * (1.0 - inn)) * (con < 0.35 ? 1.0 : 0.45);
            if (kind > 0.5 && kind < 1.5) rim *= 1.0 - smoothstep(0.06, 0.34, h);
            else C *= 1.0 - 0.62 * h * (1.0 - lit) * (1.0 - inn) * smoothstep(-0.62, -0.04, s) * step(0.35, dot(ink, float3(0.33)));
            C = mix(C, mix(nc, C * 0.55, clamp(dimN * (1.0 - me), 0.0, 1.0)), inn);
            C += rim * bev * 0.20 * (1.0 - 0.7 * lit * me);
            if (me > 0.5 && lit > 0.001) {
                float hot = smoothstep(-0.02, 0.34, s);
                float gr = kind < 0.5 ? 0.84 + 0.32 * noise3(float3(q * 34.0, t * 0.8)) : kind < 1.5 ? 0.86 + 0.22 * noise3(float3(q * float2(60.0, 16.0), 1.0)) : kind < 2.5 ? 0.74 + 0.5 * noise3(float3(q * 20.0, t * 1.1)) : 1.0;
                float3 core = mix(mix(G, mg * 1.15, lw * 0.55), float3(1.0), (kind > 2.5 ? 0.86 : 0.66) * hot * (1.0 - 0.30 * go) * (1.0 - 0.35 * gold)) * (1.08 + 0.12 * gold) * gr;
                float o1 = clamp(-s, 0.0, 1.0), bl = exp(-o1 * 7.0) * 0.50 + exp(-o1 * 2.4) * 0.13;
                C = mix(C, C * mix(0.42, 0.24, lm), lit * (1.0 - inn));
                core /= mix(1.0, max(1.0, max(core.r, core.g)), gold);
                C = mix(C, core, inn * lit);
                C += G * bl * (1.0 - inn) * lit * (0.8 + 0.2 * gr);
                C = mix(C, min(mg * 1.12, float3(1.0)), LN * lw * lit);
            }
            if (me > 0.5) {
                float2 z = q - float2(0.0, -0.062);
                C += G * fill * (exp(-dot(z, z) * 8.0) * 0.16 + 0.05);
            }
        }
        /* 缝：光先从棱里漏出来，靠近那一面的最亮 */
        float se = pow(E, kind > 2.5 ? 2.4 : 1.5) * sm * (0.16 + 0.84 * fo);
        C += mix(G, float3(1.0), kind > 2.5 ? 0.55 * smoothstep(0.7, 1.0, E) : 0.18 * E) * se * (kind > 2.5 ? 1.05 : 0.62);
        C = mix(C, float3(dot(C, grey)) * 0.62, ash);
        return float4(clamp(C, 0.0, 1.0), 1.0);
    }

    /* 地上：一点影子，一点从骰子肚子里漏出来的光。离地越高越散 */
    vertex GroundMid srDieGroundVertex(uint id [[vertex_id]], constant U& u [[buffer(1)]]) {
        GroundMid m;
        m.p = float2((id & 1) == 0 ? -4.0 : 4.0, (id & 2) == 0 ? -4.0 : 4.0);
        m.position = lensed(u, float3(u.place.x + m.p.x * u.place.w, 0.06, u.place.z + m.p.y * u.place.w));
        return m;
    }
    fragment float4 srDieGroundFragment(GroundMid in [[stage_in]], constant U& u [[buffer(1)]]) {
        float r = length(in.p), y = u.ground.x, a = 1.0 + y * 0.5, k = u.floorGlow.w;
        if (r > 4.0) return float4(0.0);
        float sh = u.shade.w * (exp(-r * r / (0.62 * a * a)) * 0.75 + exp(-r * r / (1.5 * a * a)) * 0.35) / (a * a);
        float z = 0.75 + y, l = z / pow(z * z + r * r, 1.5) * 0.66 * (1.0 - smoothstep(1.6, 4.0, r)) * (0.25 + 0.75 * smoothstep(0.45, 1.15, r)) * k;
        return float4(u.shade.xyz * sh + u.floorGlow.xyz * l, clamp(sh + l * u.ground.y, 0.0, 1.0));
    }
    """
}
