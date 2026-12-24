// 同一颗骰子，用 App 的 Metal 和小程序的 GLSL 各画一遍，逐点比。build.mjs 先把两份着色器抽成 metal.inc、glsl.inc。
#include "shim.h"
Glyphs glyphs; int probe = 3, probeAt = 0; float probes[3][24]; long work[4] = {0, 0, 0, 0};
namespace M {
#include "metal.inc"
}
namespace G {
#include "glsl.inc"
}
static std::vector<char> slurp(const char *f) { FILE *h = fopen(f, "rb"); if (!h) { perror(f); exit(1); } std::vector<char> v; char b[65536]; size_t n; while ((n = fread(b, 1, sizeof b, h))) v.insert(v.end(), b, b + n); fclose(h); return v; }
int main(int c, char **a) {
  // 参数：网格 贴图 场景 输出前缀。场景：int 宽 int 高，再一份 U，再 GLSL 那边的 uniform（次序照 glsl.inc 的 LOAD）
  auto mesh = slurp(a[1]), tex = slurp(a[2]), scene = slurp(a[3]); glyphs.d.assign(tex.begin(), tex.end());
  int W = ((int *)scene.data())[0], H = ((int *)scene.data())[1]; const char *p = scene.data() + 8; M::U u; memcpy(&u, p, sizeof u); p += sizeof u; G::LOAD((const float *)p);
  const M::V *vs = (const M::V *)mesh.data(); int count = mesh.size() / sizeof(M::V); std::vector<float> mine(W * H * 4, 0.f), theirs(W * H * 4, 0.f); long drawn = 0, wm[4] = {0, 0, 0, 0}, wg[4] = {0, 0, 0, 0}; std::vector<double> face(21 * 8, 0.); double worst = 0, sum = 0; int wx = 0, wy = 0;
  for (int t = 0; t + 2 < count; t += 3) {
    M::Mid m[3]; float2 s[3]; for (int k = 0; k < 3; k++) { m[k] = M::srDieVertex(t + k, vs, u); float4 q = m[k].position; s[k] = mk2((q.x / q.w + 1) * .5f * W, (1 - q.y / q.w) * .5f * H); }
    float area = (s[1].x - s[0].x) * (s[2].y - s[0].y) - (s[2].x - s[0].x) * (s[1].y - s[0].y); if (area >= 0) continue; // 朝外的在屏幕上是逆时针；y 向下，所以是负的
    int x0 = std::max(0, (int)min(s[0].x, min(s[1].x, s[2].x))), x1 = std::min(W - 1, (int)max(s[0].x, max(s[1].x, s[2].x)) + 1), y0 = std::max(0, (int)min(s[0].y, min(s[1].y, s[2].y))), y1 = std::min(H - 1, (int)max(s[0].y, max(s[1].y, s[2].y)) + 1);
    auto at = [&](float x, float y) { float b1 = ((x - s[0].x) * (s[2].y - s[0].y) - (s[2].x - s[0].x) * (y - s[0].y)) / area, b2 = ((s[1].x - s[0].x) * (y - s[0].y) - (x - s[0].x) * (s[1].y - s[0].y)) / area, b0 = 1 - b1 - b2; float w0 = b0 / m[0].position.w, w1 = b1 / m[1].position.w, w2 = b2 / m[2].position.w, z = w0 + w1 + w2; w0 /= z; w1 /= z; w2 /= z;
      M::Mid r = m[0]; r.o = m[0].o * w0 + m[1].o * w1 + m[2].o * w2; r.n = m[0].n * w0 + m[1].n * w1 + m[2].n * w2; r.wn = m[0].wn * w0 + m[1].wn * w1 + m[2].wn * w2; r.w = m[0].w * w0 + m[1].w * w1 + m[2].w * w2; r.q = m[0].q * w0 + m[1].q * w1 + m[2].q * w2; r.seam = m[0].seam * w0 + m[1].seam * w1 + m[2].seam * w2; return r; };
    for (int y = y0; y <= y1; y++) for (int x = x0; x <= x1; x++) {
      float X = x + .5f, Y = y + .5f, b1 = ((X - s[0].x) * (s[2].y - s[0].y) - (s[2].x - s[0].x) * (Y - s[0].y)) / area, b2 = ((s[1].x - s[0].x) * (Y - s[0].y) - (X - s[0].x) * (s[1].y - s[0].y)) / area; if (b1 < 0 || b2 < 0 || b1 + b2 > 1) continue;
      M::Mid q[3] = {at(X, Y), at(X + 1, Y), at(X, Y + 1)}; float4 A, B;
      for (probe = 0; probe < 3; probe++) { probeAt = 0; M::srDieFragment(q[probe], u, {}, {}); } memset(work, 0, sizeof work); probeAt = 0; A = M::srDieFragment(q[0], u, {}, {}); for (int k = 0; k < 4; k++) wm[k] += work[k];
      for (probe = 0; probe < 3; probe++) { probeAt = 0; G::draw(q[probe].o, q[probe].n, q[probe].wn, q[probe].w, q[probe].q, q[probe].number, q[probe].seam); } memset(work, 0, sizeof work); probeAt = 0; B = G::draw(q[0].o, q[0].n, q[0].wn, q[0].w, q[0].q, q[0].number, q[0].seam); for (int k = 0; k < 4; k++) wg[k] += work[k];
      B.xyz = clamp((float3)B.xyz, 0, 1); A.w = 1; drawn++; { int f = (int)(m[0].number + .5f); if (f) { float2 q0 = q[0].q; float s0 = M::carved({}, {}, u, m[0].number, q0); int o = s0 > .06f ? 0 : s0 < -.12f && max(-q0.y, max(.866f * q0.x + .5f * q0.y, -.866f * q0.x + .5f * q0.y)) < .2f ? 4 : -1; if (o >= 0) { double *z = &face[f * 8 + o]; for (int k = 0; k < 3; k++) z[k] += A[k]; z[3]++; } } } for (int k = 0; k < 3; k++) { double e = std::fabs(A[k] - B[k]); sum += e; if (!(e <= worst)) { worst = e; wx = x; wy = y; } } for (int k = 0; k < 4; k++) { mine[(y * W + x) * 4 + k] = A[k]; theirs[(y * W + x) * 4 + k] = B[k]; }
    }
  }
  char f[512]; for (int j = 0; j < 2; j++) { snprintf(f, sizeof f, "%s.%s.raw", a[4], j ? "mini" : "app"); FILE *h = fopen(f, "wb"); auto &v = j ? theirs : mine; fwrite(v.data(), 4, v.size(), h); fclose(h); }
  printf("{\"drawn\":%ld,\"worst\":%.6f,\"mean\":%.8f,\"at\":[%d,%d],\"noise\":[%.2f,%.2f],\"read\":[%.2f,%.2f],\"hash\":[%.2f,%.2f],\"size\":[%zu,%zu],\"faces\":[", drawn, worst, sum / drawn / 3, wx, wy, double(wm[0]) / drawn, double(wg[0]) / drawn, double(wm[1]) / drawn, double(wg[1]) / drawn, double(wm[2]) / drawn, double(wg[2]) / drawn, sizeof(M::U), sizeof(M::V));
  bool first = true; for (int f = 1; f <= 20; f++) { double *z = &face[f * 8]; if (z[3] < 60 || z[7] < 60) continue; printf("%s[%d,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f,%.0f]", first ? "" : ",", f, z[0] / z[3], z[1] / z[3], z[2] / z[3], z[4] / z[7], z[5] / z[7], z[6] / z[7], z[3] + z[7]); first = false; } printf("]}\n");
}
