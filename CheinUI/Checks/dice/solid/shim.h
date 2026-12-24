// 让 Metal 和 GLSL 的片元着色器都能当普通 C++ 编：只有这两份用到的那些类型和函数。不进产品。
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <vector>
typedef float float2 __attribute__((ext_vector_type(2)));
typedef float float3 __attribute__((ext_vector_type(3)));
typedef float float4 __attribute__((ext_vector_type(4)));
typedef unsigned int uint;
struct packed_float2 { float v[2]; }; struct packed_float3 { float v[3]; };
template <class A> inline float2 mk2(A a) { float f = (float)a; return (float2){f, f}; }
inline float2 mk2(packed_float2 p) { return (float2){p.v[0], p.v[1]}; }
inline float2 mk2(float a, float b) { return (float2){a, b}; }
inline float3 mk3(float a) { return (float3){a, a, a}; }
inline float3 mk3(packed_float3 p) { return (float3){p.v[0], p.v[1], p.v[2]}; }
inline float3 mk3(float a, float b, float c) { return (float3){a, b, c}; }
inline float3 mk3(float2 a, float c) { return (float3){a.x, a.y, c}; }
inline float4 mk4(float a) { return (float4){a, a, a, a}; }
inline float4 mk4(float a, float b, float c, float d) { return (float4){a, b, c, d}; }
inline float4 mk4(float3 a, float d) { return (float4){a.x, a.y, a.z, d}; }
template <class T> struct dim { static const int n = 1; }; template <> struct dim<float2> { static const int n = 2; }; template <> struct dim<float3> { static const int n = 3; };
#define EACH(name, expr) inline float name(float a) { return expr; } inline float2 name(float2 v) { return (float2){name(v.x), name(v.y)}; } inline float3 name(float3 v) { return (float3){name(v.x), name(v.y), name(v.z)}; }
EACH(floor, std::floor(a)) EACH(fract, a - std::floor(a)) EACH(abs, std::fabs(a)) EACH(exp, std::exp(a)) EACH(sin, std::sin(a)) EACH(cos, std::cos(a))
inline float pow(float a, float b) { return std::pow(a, b); }
inline float min(float a, float b) { return a < b ? a : b; } inline float max(float a, float b) { return a > b ? a : b; }
inline float3 min(float3 a, float3 b) { return (float3){min(a.x, b.x), min(a.y, b.y), min(a.z, b.z)}; } inline float3 max(float3 a, float3 b) { return (float3){max(a.x, b.x), max(a.y, b.y), max(a.z, b.z)}; }
inline float clamp(float a, float l, float h) { return min(max(a, l), h); } inline float3 clamp(float3 a, float l, float h) { return (float3){clamp(a.x, l, h), clamp(a.y, l, h), clamp(a.z, l, h)}; }
inline float step(float e, float x) { return x < e ? 0.f : 1.f; }
inline float smoothstep(float a, float b, float x) { float t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }
inline float mix(float a, float b, float t) { return a + (b - a) * t; } inline float2 mix(float2 a, float2 b, float t) { return a + (b - a) * t; } inline float3 mix(float3 a, float3 b, float t) { return a + (b - a) * t; }
inline float dot(float2 a, float2 b) { return a.x * b.x + a.y * b.y; } inline float dot(float3 a, float3 b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
inline float length(float2 a) { return std::sqrt(dot(a, a)); } inline float length(float3 a) { return std::sqrt(dot(a, a)); }
inline float3 normalize(float3 a) { return a / length(a); }
inline float3 cross(float3 a, float3 b) { return (float3){a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
inline float3 reflect(float3 i, float3 n) { return i - n * (2 * dot(n, i)); }

/* 数字的距离图：20 格，128×160，双线性。两边读的是同一份 */
struct Glyphs { std::vector<uint8_t> d; float at(int cell, float2 c) const { float x = clamp(c.x * 128 - .5f, 0, 127), y = clamp(c.y * 160 - .5f, 0, 159); int i = (int)x, j = (int)y, i1 = std::min(i + 1, 127), j1 = std::min(j + 1, 159); const uint8_t *p = &d[cell * 128 * 160]; float u = x - i, v = y - j;
  return ((p[j * 128 + i] * (1 - u) + p[j * 128 + i1] * u) * (1 - v) + (p[j1 * 128 + i] * (1 - u) + p[j1 * 128 + i1] * u) * v) / 255; } };
extern Glyphs glyphs;
/* 导数：同一个点、右边一格、下边一格各跑一次，第几次叫 fwidth 就取第几个数的差 */
extern int probe, probeAt; extern float probes[3][24]; extern long work[4];
inline float2 slope(float v) { int k = probeAt++; if (k >= 24) abort(); if (probe < 3) { probes[probe][k] = v; return (float2){0.01f, 0.01f}; } return (float2){probes[1][k] - probes[0][k], probes[2][k] - probes[0][k]}; }
inline float dfdx(float v) { return slope(v).x; } inline float dfdy(float v) { return slope(v).y; } inline float fwidth(float v) { float2 d = slope(v); return std::fabs(d.x) + std::fabs(d.y); }
inline float2 dfdx(float2 v) { float x = dfdx(v.x), y = dfdx(v.y); return (float2){x, y}; } inline float2 dfdy(float2 v) { float x = dfdy(v.x), y = dfdy(v.y); return (float2){x, y}; }
inline float3 fwidth(float3 v) { float x = fwidth(v.x), y = fwidth(v.y), z = fwidth(v.z); return (float3){x, y, z}; }
struct texel { float r; };
struct sampler {}; struct level { float l; level(float x) : l(x) {} };
template <class T> struct texture2d_array { texel sample(sampler, float2 c, uint cell, level) const { work[1]++; return {glyphs.at((int)cell, c)}; } };
#ifndef DICE_TEX   // 水里那颗要看的水洼图，这里不画，占个位；win/shim.h 里有真的
template <class T> struct texture2d { float4 sample(sampler, float2, level) const { return mk4(0.f); } };
#endif
