// 在 solid/shim.h 上补几样：普通贴图、四个一组的算法、赢的光和地用到的函数。不进产品。
#pragma once
#define DICE_TEX
#include "../solid/shim.h"
#include <string>
inline float4 mk4(float4 a) { return a; } inline float3 mk3(float3 a) { return a; } inline float2 mk2(float2 a) { return a; }
inline float4 mk4(float2 a, float c, float d) { return (float4){a.x, a.y, c, d}; }
inline float4 mix(float4 a, float4 b, float t) { return a + (b - a) * t; }
inline float2 max(float2 a, float2 b) { return (float2){max(a.x, b.x), max(a.y, b.y)}; } inline float2 min(float2 a, float2 b) { return (float2){min(a.x, b.x), min(a.y, b.y)}; }
inline float2 clamp(float2 a, float l, float h) { return (float2){clamp(a.x, l, h), clamp(a.y, l, h)}; }
inline float distance(float2 a, float2 b) { return length(a - b); } inline float sqrt(float a) { return std::sqrt(a); } inline float2 normalize(float2 a) { return a / length(a); }
/* 四个数一格的图，双线性，边上夹住。读一次记一次：reads[哪一层][第几张] */
struct Tex { int w = 1, h = 1; std::vector<float> d = std::vector<float>(4, 0.f);
  float4 at(float x, float y) const { x = clamp(x * w - .5f, 0, w - 1); y = clamp(y * h - .5f, 0, h - 1); int i = (int)x, j = (int)y, i1 = std::min(i + 1, w - 1), j1 = std::min(j + 1, h - 1); float u = x - i, v = y - j; auto p = [&](int a, int b) { const float *q = &d[(b * w + a) * 4]; return (float4){q[0], q[1], q[2], q[3]}; }; return (p(i, j) * (1 - u) + p(i1, j) * u) * (1 - v) + (p(i, j1) * (1 - u) + p(i1, j1) * u) * v; } };
extern long reads[8];
template <class T> struct texture2d { const Tex *t = nullptr; int slot = 7; float4 sample(sampler, float2 c) const { reads[slot]++; return t ? t->at(c.x, c.y) : mk4(0.f); } float4 sample(sampler s, float2 c, level) const { return sample(s, c); } };
