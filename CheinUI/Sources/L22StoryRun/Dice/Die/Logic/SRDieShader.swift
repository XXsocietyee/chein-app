import Foundation

/// 着色器原文，运行时编译。逐段照网页 die.js 的片元着色器翻，数值一个不改。
/// 放在 Logic 里是因为它只是一段字：Linux 上能把它抽出来当 C++ 编译，检查类型、画出样张。
enum SRDieShader {
    static let vertex = "srDieVertex", fragment = "srDieFragment", groundVertex = "srDieGroundVertex", groundFragment = "srDieGroundFragment"
    static let twinVertex = "srDieTwinVertex", twinFragment = "srDieTwinFragment", smearFragment = "srDieSmearFragment"

    static let source = """
    #include <metal_stdlib>
    using namespace metal;

    struct U {
        float4 place, turn, seeX, seeY, seeZ, seeW, eye, look, front;
        float4 base, ink, edge, glow, result, warm, gold;
        float4 lamps, luck, text, shade, floorGlow, ground, core, blaze;
    };
    struct V { packed_float3 p; packed_float3 n; packed_float2 q; float number; float seam; };
    struct Mid {
        float4 position [[position]];
        float3 o; float3 n; float3 wn; float3 w; float2 q; float number; float seam;
    };
    struct GroundMid { float4 position [[position]]; float2 p; };

    static float3 spin(float4 q, float3 v) { float3 t = 2.0 * cross(q.xyz, v); return v + q.w * t + cross(q.xyz, t); }
    /* 投影 × 镜头，四列，SRDieLens.matrix 算好交过来：手里那颗用收平的镜头，飞出去以后就是场景那一套 */
    static float4 lensed(constant U& u, float3 w) { return u.seeX * w.x + u.seeY * w.y + u.seeZ * w.z + u.seeW; }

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
    /* 一个单位里有 k 道的花纹，在一个点宽 pix 的地方还留几成 */
    static float fine(float pix, float k) { return 1.0 - smoothstep(0.35, 0.90, pix * k); }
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

    /* cuts：刻痕的两道壁要不要细看。水里那颗不看，少取两次图 */
    static float4 srDieBody(Mid in, constant U& u, texture2d_array<float> map, sampler smp, bool cuts) {
        const float t = u.eye.w, face = u.look.w, kind = u.front.w, dk = u.base.w, h = u.ink.w, lit = u.edge.w, sm = u.glow.w, fill = u.result.w, front = u.warm.w, dimN = u.gold.w;
        const float gold = u.lamps.x, gild = u.lamps.y, ash = u.lamps.z, lw = u.lamps.w, lk = u.luck.x, cv = u.luck.y, au = u.luck.z, burn = u.luck.w, cool = u.text.x, own = u.core.w, cr = u.ground.z, sw = u.ground.w;
        const float3 fn = u.front.xyz, base = u.base.xyz, ink = u.ink.xyz, edge = u.edge.xyz, glow = u.glow.xyz, res = u.result.xyz, lc = u.warm.xyz, gm = u.gold.xyz;
        const float3 grey = float3(0.3, 0.59, 0.11);
        const float3 o = in.o; const float2 q = in.q; const float f = in.number;
        float3 N = normalize(in.n), W = normalize(in.wn), L = normalize(float3(-0.5, 0.72, 0.5)), VW = normalize(u.eye.xyz - in.w);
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
        /* 刻痕：你那颗从头到尾都是这一套暗刻字，亮的只有停稳后朝人的那一面。换的是灯，不是字 */
        float cut = clamp(dimN * (1.0 - me * mix(1.0, lit, own)) * (1.0 - own * la * (1.0 - lit)), 0.0, 1.0);
        float bloom = la * (1.0 - la) * 4.0, A = max(au * kp, me * lw), gs = max(au * kp * gild, lw);
        la = max(la * kp, me * lw) * (1.0 - 0.35 * dimN * (1.0 - me));
        float3 RV = reflect(-VW, W), G = mix(mix(glow, gm, gs * 0.8), res, go);

        /* 离面的边多近；一个点在骰子身上有多宽：花纹细过一个点就收掉，小骰子上不碎 */
        float e1 = -q.y, e2 = 0.866 * q.x + 0.5 * q.y, e3 = -0.866 * q.x + 0.5 * q.y, ed = max(e1, max(e2, e3)), edw = fwidth(ed), pix = length(fwidth(o)) * 0.6;
        /* 面上哪一边朝着上头的光：刻进去的字，靠上的那道壁背光，靠下的那道壁受光 */
        float high = dot(in.w, float3(-0.25, 1.0, 0.30)), highX = dfdx(high), highY = dfdy(high);
        float2 qx = dfdx(q), qy = dfdy(q), rise = float2(highX * qy.y - highY * qx.y, highY * qx.x - highX * qy.x) * (qx.x * qy.y - qx.y * qy.x < 0.0 ? -1.0 : 1.0);
        rise = dot(rise, rise) > 1e-20 ? rise / length(rise) : float2(0.0, 1.0);

        /* 实心料：什么都不透，体量全靠明暗。料的底色自己定，配色只染一点；配色给的是深字，就用那个浅底，字才看得清 */
        float lm = dot(base, grey), dark = smoothstep(0.2, 0.45, dot(ink, grey)), gls = 0.0, pw = 60.0, rim0 = 0.0;
        float3 M = float3(0.0), cold = float3(0.76, 0.86, 1.0);
        if (kind < 0.5) {
            /* 星尘：抛光的黑曜石 */
            M = float3(0.030, 0.032, 0.038);
            W = normalize(W + 0.05 * (float3(noise3(o * 3.0), noise3(o * 3.0 + 7.0), noise3(o * 3.0 + 13.0)) - 0.5));
            gls = 1.0; pw = 150.0; rim0 = 0.85;
        } else if (kind < 1.5) {
            /* 纸本：压实的厚纸，侧面看得见一层层 */
            float3 ax = float3(0.577, 0.577, 0.577);
            float sd = 1.0 - smoothstep(0.70, 0.93, abs(dot(N, ax))), ly = dot(o, ax) * 23.0, k = abs(fract(ly) - 0.5) * 2.0;
            float fb = step(0.80, noise3(o * float3(46.0, 9.0, 46.0) + 3.0));
            M = float3(0.360, 0.324, 0.268) * mix(1.0, mix(0.86, 0.42 + 0.58 * smoothstep(0.0, 0.30, k), fine(pix, 23.0)) * (0.93 + 0.14 * hash1(float3(floor(ly), 1.0, 1.0))), sd) * (1.0 + 0.12 * (noise3(o * 70.0) - 0.5) * fine(pix, 70.0)) + fb * 0.030;
            gls = 0.04; pw = 12.0; rim0 = 0.10;
        } else if (kind < 2.5) {
            /* 末世：锻过的旧铁。磨痕都顺着一个方向；漆从棱边上掉，露出里面的铁，断口带一点锈 */
            const float3 across = float3(0.808, 0.303, -0.505), along = float3(0.189, 0.850, 0.492);
            float x = dot(o, across), y = dot(o, along);
            float thin = (noise3(float3(x * 62.0, y * 2.2, 3.0)) - 0.5) * fine(pix, 62.0), broad = noise3(float3(x * 21.0, y * 1.1, 9.0)) - 0.5;
            float worn = smoothstep(0.66, 0.80, (f > 0.5 ? smoothstep(0.17, 0.275, ed) : 1.0) * 0.50 + noise3(o * 15.0) * 0.44);
            W = normalize(W + across * (thin * 0.24 + broad * 0.12));
            M = mix(float3(0.128, 0.134, 0.144), mix(float3(0.180, 0.112, 0.080), float3(0.205, 0.199, 0.190), smoothstep(0.25, 0.85, worn)), smoothstep(0.0, 0.45, worn)) * (1.0 + 0.80 * thin + 0.40 * broad);
            gls = 0.16 + 0.16 * worn; pw = 16.0; rim0 = 0.30;
        } else {
            /* 城市：磨过的深色石头 */
            float sp = hash1(floor(o * 52.0));
            M = float3(0.092, 0.102, 0.122) * (0.84 + 0.32 * noise3(o * 5.0)) + (0.055 * step(0.90, sp) - 0.02 * step(sp, 0.10)) * fine(pix, 52.0);
            gls = 0.30; pw = 42.0; rim0 = 0.38;
        }
        bool isPaper = kind > 0.5 && kind < 1.5;
        /* 深字不掺里面的光，掺了反而浅 */
        cut = mix(smoothstep(0.0, 0.4, cut), cut, dark);
        M = mix(base * dk * 0.95 * mix(float3(1.0), M / (isPaper ? float3(0.360, 0.324, 0.268) : float3(max(dot(M, float3(0.333)), 0.01))), isPaper ? 0.75 : kind < 0.5 ? 0.35 : 0.65) * 0.98,
                max(M + (base - float3(lm)) * 0.42, float3(0.012)), dark);
        d = max(dot(W, L), 0.0); hm = 0.5 + 0.5 * W.y; fr = pow(1.0 - max(dot(W, VW), 0.0), 3.0);
        float3 Hh = normalize(L + VW), SR = reflect(-VW, W);
        /* 受光面、背光面、地上反上来的一点、贴地那圈压暗 */
        float sh = 0.24 + 0.22 * hm + 1.15 * d + 0.20 * max(-W.y, 0.0);
        /* 纸和浅色的料是哑的，明暗收一收：亮的那面盖不过字，暗的那面也看得见字 */
        float soft = isPaper ? 1.0 : 1.0 - dark;
        sh = mix(sh, 0.80 + 0.28 * sh, soft);
        sh *= mix(mix(0.50, 0.78, soft), 1.0, smoothstep(0.0, 0.55, in.w.y / u.place.w));
        float3 C = M * sh;
        C += gls * (1.0 - 0.85 * me * lit) * (pow(max(dot(W, Hh), 0.0), pw) * 0.75 * float3(1.0, 0.985, 0.96)
            + cold * (smoothstep(0.30, 0.62, SR.y) * (1.0 - smoothstep(0.70, 1.0, SR.y)) * 0.085 + smoothstep(0.86, 0.90, dot(SR, normalize(float3(-0.62, 0.62, 0.48)))) * 0.22) * (kind < 0.5 ? 1.0 : 0.25));
        C += cold * fr * rim0 * (0.10 + 0.34 * (0.5 + 0.5 * W.x) + 0.12 * hm) * (1.0 - 0.7 * me * lit);
        /* 滚的时候字烧到几分（只有末世有）：要停的那一面一个数，别的面一个数 */
        float fire = f < 0.5 ? 0.0 : abs(f - u.blaze.z) < 0.5 ? u.blaze.x : u.blaze.y;
        /* 每条棱同一套倒角：背光也有一道底，朝光的更亮 */
        {
            float bv = smoothstep(0.12, 0.85, E), fa = clamp(0.5 + 0.5 * dot(W, normalize(L + VW * 0.35)), 0.0, 1.0);
            float3 ec = edge * 0.85 + 0.22 * dot(edge, float3(0.33));
            ec = mix(ec, float3(1.0, 0.45, 0.78), u.blaze.w * (1.0 - fa) * 0.75);
            C += ec * bv * (0.085 + 0.30 * fa * fa) * (kind > 0.5 && kind < 1.5 ? 0.72 : 1.0);
        }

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
        /* 掷出 20 的那一面：字缩一成、往上提一点，不贴着底边。cr 整颗一个数，在这个分支里取导数没问题 */
        float s2 = -1.0, aw2 = 0.0;
        if (cr > 0.001) {
            s2 = f > 0.5 ? carved(map, smp, u, f, mix(q, (q + float2(0.0, 0.062)) * 1.1 - float2(0.0, 0.092), cr)) + 0.05 : -1.0;
            aw2 = fwidth(s2);
        }
        if (f > 0.5) {
            float aa = max(aw, 0.004) * 0.75, inn = smoothstep(-aa, aa, s);
            /* 往上、往下各看一步：上头已经出了字，这里就是靠上的壁，背光；下头出了字，就是靠下的壁，受光 */
            float up = cuts ? carved(map, smp, u, f, q + rise * 0.015) : s, down = cuts ? carved(map, smp, u, f, q - rise * 0.015) : s;
            float roof = inn * (1.0 - smoothstep(-0.05, 0.13, up)), sill = inn * (1.0 - smoothstep(-0.05, 0.13, down)), lip = (1.0 - inn) * smoothstep(-0.05, 0.05, up), pit = 1.0 - lit * me;
            float il = dot(ink, grey), em0 = clamp(0.44 + 1.1 * h, 0.0, 1.0);
            float3 ig = mix(mix(ink, G, il < 0.4 ? 1.0 : 0.35), float3(1.0), 0.12);
            float3 nc = mix(C * 0.45, ig, em0 * (0.78 + 0.22 * smoothstep(0.0, 0.3, s)));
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
            C += G * exp(-clamp(-s, 0.0, 1.0) * 9.0) * (0.05 + 0.16 * h) * (1.0 - inn) * (1.0 - dimN) * (1.0 - la);
            /* 刻痕边上的一点余光，只有你那颗有 */
            C += mix(G, float3(1.0), 0.15) * exp(-abs(s) * 24.0) * (kind < 0.5 ? 0.7 : kind < 1.5 ? 0.5 : kind < 2.5 ? 0.8 : 0.8) * (0.13 + 0.42 * h) * (1.0 - lit) * own * (1.0 - fire) * (1.0 - la);
            C *= 1.0 - (0.08 + 0.26 * lit * me) * smoothstep(-0.16, 0.0, s) * (1.0 - inn);
            C *= 1.0 - 0.62 * h * (1.0 - lit) * (1.0 - inn) * smoothstep(-0.62, -0.04, s) * step(0.35, dot(ink, float3(0.33))) * (1.0 - own * dimN);
            C = mix(C, mix(nc, mix(C * 0.30, ink * ((kind < 0.5 ? 0.60 : isPaper ? 0.92 : kind < 2.5 ? 0.86 : 0.74) + 0.20 * min(sh, 1.3)) * (1.0 - 0.14 * clamp(sm, 0.0, 1.0)), mix(0.42, 0.94, dark)), cut), inn);
            C *= 1.0 - 0.78 * roof * (1.0 - 0.6 * sill) * pit * (1.0 - fire);
            C += (C * 0.55 + 0.05) * sill * (1.0 - roof) * pit * (1.0 - fire) + (C * 1.1 + 0.05) * lip * pit;
            /* 数字自己烧着，不看灯在哪、也不跟着磕碰忽明忽暗 */
            if (fire > 0.001) C = mix(C, mix(G, float3(1.0, 0.93, 0.72), 0.78 * smoothstep(-0.02, 0.30, s)) * (0.96 + 0.16 * noise3(float3(q * 34.0, t * 0.8))), inn * fire);
            if (me > 0.5 && lit > 0.001) {
                float hot = smoothstep(-0.02, 0.34, s);
                float gr = kind < 0.5 ? 1.0 + 0.24 * (noise3(float3(q * 34.0, t * 0.8)) - 0.5) * fine(pix, 34.0) : kind < 1.5 ? 1.0 + 0.18 * (noise3(float3(q * float2(60.0, 16.0), 1.0)) - 0.5) * fine(pix, 60.0) : kind < 2.5 ? 1.0 + 0.26 * (noise3(float3(q * 20.0, t * 1.1)) - 0.5) * fine(pix, 20.0) : 1.0;
                float3 core = mix(mix(G, mg * 1.15, lw * 0.55), float3(1.0), (kind > 2.5 ? 0.86 : 0.66) * hot * (1.0 - 0.30 * go) * (1.0 - 0.35 * gold)) * (1.08 + 0.12 * gold) * gr;
                float o1 = clamp(-s, 0.0, 1.0), bl = exp(-o1 * 7.0) * 0.50 + exp(-o1 * 2.4) * 0.13;
                C = mix(C, C * mix(0.42, 0.13, lm), lit * (1.0 - inn));
                core /= mix(1.0, max(1.0, max(core.r, core.g)), gold);
                C = mix(C, core, inn * lit);
                C += G * bl * (1.0 - inn) * lit * (0.8 + 0.2 * gr) * (1.0 - 0.75 * lw);
                C = mix(C, min(mg * 1.12, float3(1.0)), LN * lw * lit);
            }
            if (me > 0.5) {
                float2 z = q - float2(0.0, -0.062);
                C += G * fill * (exp(-dot(z, z) * 8.0) * 0.08 + 0.02);
            }
        }
        /* 缝：光先从棱里漏出来，靠近那一面的最亮 */
        float3 lq = o - u.core.xyz;
        float near = exp(-dot(lq, lq) * 1.15);
        float se = pow(E, kind > 2.5 ? 2.4 : 1.5) * (sm * (0.16 + 0.84 * fo) * (1.0 - 0.75 * clamp(h * 1.4 - 0.3, 0.0, 1.0) * (1.0 - lit)) + h * near * (1.0 - lit) * 0.95);
        C += mix(G, float3(1.0), kind > 2.5 ? 0.55 * smoothstep(0.7, 1.0, E) : 0.18 * E) * se * (kind > 2.5 ? 1.05 : 0.62);
        C = mix(C, float3(dot(C, grey)) * 0.62, ash);
        /* 掷出 20（cr）：朝人的那一面压黑，数字自己亮、笔画粗一点、边上不带晕；光从那一面的三条边往外漏到旁边几面。
           sw 是扫过去的那道亮，只走别的面和棱。这一段盖在最后，前面任何光都碰不到数字 */
        if (cr > 0.001) {
            float glint = pow(E, 1.3);
            float3 wt = mix(G, float3(1.0), 0.72);
            if (me > 0.5) {
                float aa = max(aw2, 0.004) * 0.75, inn = smoothstep(-aa, aa, s2);
                C = mix(C, mix(base * 0.045 + G * (0.012 + 0.10 * smoothstep(0.20, 0.30, ed)), mix(G, float3(1.0), 0.24 + 0.62 * smoothstep(0.03, 0.34, s2)), inn), cr);
            } else {
                float nr = exp(-max(rad - 0.42, 0.0) * 4.5), band = (abs(dot(o, normalize(cross(fn, float3(0.3, 0.9, 0.1)))) - (sw * 3.0 - 1.5))) / 0.24, bd = exp(-band * band);
                C = mix(C, C * 0.8 + G * nr * 0.75 + wt * (glint * (0.25 + 1.1 * nr) + bd * (0.30 + 0.7 * glint)), cr);
            }
        }
        return float4(clamp(C, 0.0, 1.0), 1.0);
    }
    fragment float4 srDieFragment(Mid in [[stage_in]], constant U& u [[buffer(1)]], texture2d_array<float> map [[texture(0)]], sampler smp [[sampler(0)]]) { return srDieBody(in, u, map, smp, true); }

    /* 水里的那颗，照网页 scene.js 的 twin：同一颗、同一套灯，绕水面翻过来再画一遍，只留在水洼图上湿的地方。跳起来它自己就离远了。
       P：box 场景图摆在哪 x y 宽 高（点）；wet 多实、一点几个像素、几秒、竖着拉长几倍 */
    struct P { float4 box, wet; };
    vertex Mid srDieTwinVertex(uint id [[vertex_id]], constant V* vs [[buffer(0)]], constant U& u [[buffer(1)]], constant P& w [[buffer(2)]]) {
        Mid m;
        float3 p = float3(vs[id].p), n = float3(vs[id].n);
        m.o = p; m.n = n; m.q = float2(vs[id].q); m.number = vs[id].number; m.seam = vs[id].seam;
        m.wn = spin(u.turn, n);
        m.w = u.place.xyz + spin(u.turn, p) * u.place.w;
        m.position = lensed(u, float3(m.w.x, -m.w.y * w.wet.w, m.w.z));
        return m;
    }
    static float puddle(float4 at, float3 w, constant P& p, texture2d<float> wet) {
        constexpr sampler strip(address::clamp_to_edge, filter::linear);
        float2 c = (at.xy / p.wet.y - p.box.xy) / p.box.zw;
        return wet.sample(strip, float2(c.x + sin(at.y / p.wet.y * 0.09 + p.wet.z * 1.4) * 0.0012, c.y), level(0.0)).a * p.wet.x * clamp(1.0 - w.y * 0.13, 0.35, 1.0);
    }
    fragment float4 srDieTwinFragment(Mid in [[stage_in]], constant U& u [[buffer(1)]], constant P& p [[buffer(2)]], texture2d_array<float> map [[texture(0)]], texture2d<float> wet [[texture(1)]], sampler smp [[sampler(0)]]) {
        float a = puddle(in.position, in.w, p, wet);
        if (a < 0.004) return float4(0.0);
        return float4(srDieBody(in, u, map, smp, false).rgb * 0.85 * a, a);
    }
    /* 粗石砖上照不清：糊成一片颜色往下拉长，边上化开，亮着的那一面是一团光，砖面高低把它打成一截一截 */
    fragment float4 srDieSmearFragment(Mid in [[stage_in]], constant U& u [[buffer(1)]], constant P& p [[buffer(2)]], texture2d<float> wet [[texture(1)]]) {
        float3 r = normalize(in.w - u.place.xyz), e = normalize(u.eye.xyz - u.place.xyz), o = in.o - u.front.xyz * 0.795;
        float a = puddle(in.position, in.w, p, wet), lit = clamp(u.edge.w, 0.0, 1.0), k = clamp(u.warm.w - 0.5, 0.0, 1.0);
        float row = in.position.y / p.wet.y * 0.32, i = floor(row), f = fract(row); f = f * f * (3.0 - 2.0 * f);
        a *= smoothstep(0.02, 0.75, dot(r, normalize(float3(e.x, -e.y, e.z)))) * (0.62 + 0.38 * mix(hash1(float3(i, 3.0, 7.0)), hash1(float3(i + 1.0, 3.0, 7.0)), f)) * (0.55 + 0.45 * lit);
        float3 g = mix(u.glow.xyz, u.result.xyz, k), c = float3(0.10, 0.11, 0.13) * (0.6 + 0.6 * clamp(r.y * 0.7 - r.x * 0.25 + r.z * 0.25, 0.0, 1.0)) + g * (0.10 + lit * (0.16 + 0.75 * exp(-dot(o, o) * 2.6)));
        return float4(min(c, float3(1.0)) * a, a);
    }

    /* 地上：一块影子，一点数字和棱照下来的光。离地越高越散 */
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
        /* 贴着地的时候，脚底下那一块压实 */
        sh = max(sh, min(1.0, u.shade.w * 1.9) * exp(-pow(r / 0.82, 5.0)) * (1.0 - smoothstep(0.0, 0.55, y)));
        /* 腾在半空：影子还在，越高越大越淡 */
        sh = max(sh, min(0.85, u.shade.w * 1.7) * smoothstep(0.02, 0.4, y) * exp(-pow(r / (0.80 + 0.32 * y), 3.0)) / (1.0 + 0.42 * y));
        float z = 0.75 + y, l = z / pow(z * z + r * r, 1.5) * 0.66 * (1.0 - smoothstep(1.6, 4.0, r)) * (0.25 + 0.75 * smoothstep(0.45, 1.15, r)) * k;
        return float4(u.shade.xyz * sh + u.floorGlow.xyz * l, clamp(sh + l * u.ground.y, 0.0, 1.0));
    }
    """
}
