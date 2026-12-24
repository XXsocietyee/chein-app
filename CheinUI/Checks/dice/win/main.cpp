// 赢的那一下，照 App 的次序一层层画：场景图、地上的影和光、赢的光、水里的骰子、骰子的影、骰子、光晕。look.mjs 先把三份着色器抽出来。
#include "shim.h"
Glyphs glyphs; int probe = 3, probeAt = 0; float probes[3][24]; long work[4] = {0, 0, 0, 0}, reads[8] = {0};
namespace W {
#include "win.inc"
}
namespace G {
#include "ground.inc"
}
namespace D {
#include "die.inc"
}
static std::vector<char> slurp(const std::string &f) { FILE *h = fopen(f.c_str(), "rb"); if (!h) { perror(f.c_str()); exit(1); } std::vector<char> v; char b[65536]; size_t n; while ((n = fread(b, 1, sizeof b, h))) v.insert(v.end(), b, b + n); fclose(h); return v; }
static Tex tex(const std::string &f) { auto b = slurp(f); Tex t; int *n = (int *)b.data(); t.w = n[0]; t.h = n[1]; t.d.resize(t.w * t.h * 4); const uint8_t *p = (const uint8_t *)b.data() + 8; for (size_t i = 0; i < t.d.size(); i++) t.d[i] = p[i] / 255.f; return t; }
int main(int c, char **a) {
  // 参数：目录 名字 屏宽 屏高 一点几个像素 老的还是新的（0 老 1 新）
  std::string dir = std::string(a[1]) + "/", id = a[2]; int w = atoi(a[3]), h = atoi(a[4]); float S = atof(a[5]); bool isNew = atoi(a[6]); int PW = w * S, PH = h * S;
  auto nums = slurp(dir + id + ".nums"); const float *f = (const float *)nums.data(); const float4 *v = (const float4 *)f, *gv = v + 25, *gs = gv + 20; const float *box = (const float *)(gs + 6), *dieP = box + 16; int isWet = (int)dieP[8], isSmear = (int)dieP[9], crit = (int)dieP[10];
  Tex pic[3], relief = tex(dir + id + ".relief"), wet, pet = tex(dir + "pet.tex"); int layers = (int)dieP[11]; for (int i = 0; i < layers; i++) pic[i] = tex(dir + id + ".pic" + std::to_string(i)); if (isWet) wet = tex(dir + id + ".wet");
  std::vector<float> out(PW * PH * 4, 0.f); auto over = [&](int x, int y, float4 s) { float *o = &out[(y * PW + x) * 4]; float k = 1 - clamp(s.w, 0, 1); for (int i = 0; i < 3; i++) o[i] = min(1, o[i] * k + max(0, min(1, s[i]))); };
  long ground = 0, count[8][8] = {{0}}; auto tally = [&](int k) { for (int i = 0; i < 8; i++) { count[k][i] += reads[i]; reads[i] = 0; } };
  for (int y = 0; y < PH; y++) for (int x = 0; x < PW; x++) { float X = (x + .5f) / S, Y = (y + .5f) / S; for (int i = 0; i < layers; i++) { const float *b = box + i * 4; float u = (X - b[0]) / b[2], q = (Y - b[1]) / b[3]; if (q < 0 || q > 1) continue; float4 t = pic[i].at(u, q); float *o = &out[(y * PW + x) * 4]; for (int k = 0; k < 3; k++) o[k] = o[k] * (1 - t.w) + t[k] * t.w; } }
  for (int y = 0; y < PH; y++) for (int x = 0; x < PW; x++) { G::GroundOut g; g.position = mk4(x + .5f, y + .5f, 0, 1); over(x, y, G::srGroundSceneFragment(g, gv, gs, {&wet, 2})); if ((y + .5f) / S > v[12].x) ground++; } tally(0);
  for (int y = 0; y < PH; y++) for (int x = 0; x < PW; x++) { W::WinOut g; float bleed = v[12].w; g.position = mk4(x + .5f + bleed * S, y + .5f + bleed * S, 0, 1); over(x, y, isNew ? W::srWinReal(g, v, {&pet, 0}, {&relief, 1}) : W::srWinScene(g, v, {&pet, 0})); } tally(1);
  auto air = [&] { for (int y = 0; y < PH; y++) for (int x = 0; x < PW; x++) { W::WinOut g; float bleed = v[12].w; g.position = mk4(x + .5f + bleed * S, y + .5f + bleed * S, 0, 1); over(x, y, W::srWinAir(g, v)); } };
  if (crit) air();
  /* 骰子：远的、近的。两份 U 是 solid/shader.mjs 照 SRDieBody.uniform 的次序排好的 */
  auto mesh = slurp(dir + "mesh.raw"), num = slurp(dir + id.substr(0, id.find('-')) + ".glyph"); glyphs.d.assign(num.begin(), num.end()); const D::V *vs = (const D::V *)mesh.data(); int n = mesh.size() / sizeof(D::V); D::U u[2]; for (int i = 0; i < 2; i++) { auto s = slurp(dir + id.substr(0, id.find('-')) + (i ? ".mine" : ".his")); memcpy(&u[i], s.data() + 8, sizeof(D::U)); }
  D::P p; memcpy(&p, dieP, sizeof p); long drawn[3] = {0, 0, 0};
  auto draw = [&](const D::U &U, int count, bool front, auto vertex, auto shade, int kind) { for (int t = 0; t + 2 < count; t += 3) { D::Mid m[3]; float2 s[3]; for (int k = 0; k < 3; k++) { m[k] = vertex(t + k); float4 q = m[k].position; s[k] = mk2((q.x / q.w + 1) * .5f * PW, (1 - q.y / q.w) * .5f * PH); }
    float area = (s[1].x - s[0].x) * (s[2].y - s[0].y) - (s[2].x - s[0].x) * (s[1].y - s[0].y); if (front ? area >= 0 : area <= 0) continue;
    int x0 = std::max(0, (int)min(s[0].x, min(s[1].x, s[2].x))), x1 = std::min(PW - 1, (int)max(s[0].x, max(s[1].x, s[2].x)) + 1), y0 = std::max(0, (int)min(s[0].y, min(s[1].y, s[2].y))), y1 = std::min(PH - 1, (int)max(s[0].y, max(s[1].y, s[2].y)) + 1);
    auto at = [&](float x, float y) { float b1 = ((x - s[0].x) * (s[2].y - s[0].y) - (s[2].x - s[0].x) * (y - s[0].y)) / area, b2 = ((s[1].x - s[0].x) * (y - s[0].y) - (x - s[0].x) * (s[1].y - s[0].y)) / area, b0 = 1 - b1 - b2, w0 = b0 / m[0].position.w, w1 = b1 / m[1].position.w, w2 = b2 / m[2].position.w, z = w0 + w1 + w2; w0 /= z; w1 /= z; w2 /= z; D::Mid r = m[0]; r.o = m[0].o * w0 + m[1].o * w1 + m[2].o * w2; r.n = m[0].n * w0 + m[1].n * w1 + m[2].n * w2; r.wn = m[0].wn * w0 + m[1].wn * w1 + m[2].wn * w2; r.w = m[0].w * w0 + m[1].w * w1 + m[2].w * w2; r.q = m[0].q * w0 + m[1].q * w1 + m[2].q * w2; r.seam = m[0].seam * w0 + m[1].seam * w1 + m[2].seam * w2; r.position = mk4(x, y, 0, 1); return r; };
    for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) { float X = x + .5f, Y = y + .5f, b1 = ((X - s[0].x) * (s[2].y - s[0].y) - (s[2].x - s[0].x) * (Y - s[0].y)) / area, b2 = ((s[1].x - s[0].x) * (Y - s[0].y) - (X - s[0].x) * (s[1].y - s[0].y)) / area; if (b1 < 0 || b2 < 0 || b1 + b2 > 1) continue;
      D::Mid q[3] = {at(X, Y), at(X + 1, Y), at(X, Y + 1)}; for (int k = 1; k < 3; k++) q[k].position = q[0].position; long hold[8]; memcpy(hold, reads, sizeof hold); for (probe = 0; probe < 3; probe++) { probeAt = 0; shade(q[probe]); } memcpy(reads, hold, sizeof hold); work[1] = 0; probeAt = 0; float4 col = shade(q[0]); reads[3] += work[1]; drawn[kind]++; over(x, y, col); } } };
  if (isNew && isWet) for (auto &U : u) draw(U, n, false, [&](int i) { return D::srDieTwinVertex(i, vs, U, p); }, [&](D::Mid q) { return isSmear ? D::srDieSmearFragment(q, U, p, {&wet, 2}) : D::srDieTwinFragment(q, U, p, {}, {&wet, 2}, {}); }, 0); tally(2);
  for (auto &U : u) for (int t = 0; t < 2; t++) { D::GroundMid m[4]; float2 s[4]; for (int i = 0; i < 4; i++) { m[i] = D::srDieGroundVertex(i, U); float4 q = m[i].position; s[i] = mk2((q.x / q.w + 1) * .5f * PW, (1 - q.y / q.w) * .5f * PH); } int ix[3] = {t, 1 + (t ? 1 : 0), t ? 3 : 2}; if (!t) { ix[0] = 0; ix[1] = 1; ix[2] = 2; } float2 A = s[ix[0]], B = s[ix[1]], C = s[ix[2]]; float area = (B.x - A.x) * (C.y - A.y) - (C.x - A.x) * (B.y - A.y);
    for (int y = 0; y < PH; y++) for (int x = 0; x < PW; x++) { float X = x + .5f, Y = y + .5f, b1 = ((X - A.x) * (C.y - A.y) - (C.x - A.x) * (Y - A.y)) / area, b2 = ((B.x - A.x) * (Y - A.y) - (X - A.x) * (B.y - A.y)) / area, b0 = 1 - b1 - b2; if (b0 < 0 || b1 < 0 || b2 < 0) continue; float w0 = b0 / m[ix[0]].position.w, w1 = b1 / m[ix[1]].position.w, w2 = b2 / m[ix[2]].position.w, z = w0 + w1 + w2; D::GroundMid g; g.p = (m[ix[0]].p * w0 + m[ix[1]].p * w1 + m[ix[2]].p * w2) / z; over(x, y, D::srDieGroundFragment(g, U)); } }
  reads[3] = 0; for (auto &U : u) draw(U, n, true, [&](int i) { return D::srDieVertex(i, vs, U); }, [&](D::Mid q) { return D::srDieFragment(q, U, {}, {}); }, 1); tally(3);
  if (!crit) air();
  FILE *o = fopen((dir + id + (isNew ? ".new" : ".old") + ".rgb").c_str(), "wb"); for (int i = 0; i < PW * PH; i++) for (int k = 0; k < 3; k++) fputc((int)(clamp(out[i * 4 + k], 0, 1) * 255 + .5f), o); fclose(o);
  printf("{\"all\":%d,\"ground\":%ld,\"scenePuddle\":%ld,\"winPet\":%ld,\"winRelief\":%ld,\"twin\":%ld,\"twinWet\":%ld,\"twinGlyph\":%ld,\"die\":%ld,\"dieGlyph\":%ld,\"U\":%zu,\"P\":%zu}\n", PW * PH, ground, count[0][2], count[1][0], count[1][1], drawn[0], count[2][2], count[2][3], drawn[1], count[3][3], sizeof(D::U), sizeof(D::P));
}
