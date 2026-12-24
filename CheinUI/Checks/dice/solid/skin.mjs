// SRDieSkin.swift 的 make，node 版，一行对一行；表和数从 Swift 源码里读。
import {read, ease} from './lens.mjs';
const S = read('Logic/SRDieSkin.swift'), must = re => { const m = S.match(re); if (!m) throw new Error('SRDieSkin.swift 里找不到 ' + re); return m; };
export const rgb = h => [1, 3, 5].map(i => parseInt(h.slice(i, i + 2), 16) / 255), luminance = h => rgb(h).reduce((a, v, i) => a + (v <= .04 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4) * [.2126, .7152, .0722][i], 0);
export const hex = c => '#' + c.map(v => Math.min(255, Math.max(0, Math.round(v * 255))).toString(16).padStart(2, '0')).join(''), mix = (a, b, t) => { const q = rgb(b).map(v => v * 255); return '#' + rgb(a).map(v => v * 255).map((v, i) => Math.min(255, Math.max(0, Math.round(v + (q[i] - v) * t))).toString(16).padStart(2, '0')).join(''); }, contrast = (a, b) => { const [x, y] = [luminance(a), luminance(b)].sort((p, q) => q - p); return (x + .05) / (y + .05); };
export const LOOKS = ['stardust', 'paper', 'survival', 'cyber'], PALS = ['default', 'red', 'yellow', 'blue', 'white'];
export const STONES = [...must(/static let stones[^=]*= \[(.*)\]\n/)[1].matchAll(/SIMD3\(([^)]*)\)/g)].map(m => m[1].split(',').map(Number)), DAY = +must(/static let daylight = ([\d.]+)/)[1];
const LAMPS = [...S.matchAll(/\(k, glow, pass, fail, halo\) = \((\d), "(#\w+)", "(#\w+)", "(#\w+)", "(#\w+)"\)\n\s*luck = \[([^\]]*)\]/g)].map(m => ({kind: +m[1], glow: m[2], passed: m[3], failed: m[4], luckGlow: m[5], luck: m[6].match(/#\w+/g)}));
const COPPER = must(/look == \.survival, bright \{ ink = mix\(ink, "(#\w+)", ([\d.]+)\)/), SLATE = must(/look == \.cyber \{ ink = mix\(ink, bright \? "(#\w+)" : "(#\w+)", ([\d.]+)\)/), LEAST = +must(/where contrast\(body, ink\) < ([\d.]+)/)[1];
const grey = c => c[0] * .3 + c[1] * .59 + c[2] * .11;
export const stone = (kind, base, ink, dim) => { const b = rgb(base), pale = ease((grey(rgb(ink)) - .2) / .25), light = grey(b); return hex(b.map((v, i) => { const deep = Math.min(1, Math.max(.012, STONES[kind][i] + (v - light) * .42)), low = v * (dim * .95 * .98); return (low + (deep - low) * pale) * DAY; })); };
export function make(look, pal) {
  const [, base, raw, edge, bg] = must(new RegExp(`case \\(\\.${look}, \\.${pal === 'default' ? 'standard' : pal}\\): \\("(#\\w+)", "(#\\w+)", "(#\\w+)", "(#\\w+)"`)), L = LAMPS[LOOKS.indexOf(look)], light = luminance(base), pale = light > .5, white = pale && luminance(raw) > .6; let ink = raw; const down = pale || light > .25 && luminance(ink) < light;
  for (let i = 0; i < 12 && !white && contrast(mix(base, '#000000', .3), ink) < 3.8; i++) ink = mix(ink, down ? '#000000' : '#ffffff', .12);
  const web = ink, dim = white ? .555 : .8, ground = luminance(bg), q = rgb(ink), trim = look === 'cyber' && q[0] > q[1] * 1.3 && q[2] > q[1] ? 1 : 0, bright = luminance(ink) > .25;
  if (look === 'survival' && bright) ink = mix(ink, COPPER[1], +COPPER[2]); if (look === 'cyber') ink = mix(ink, bright ? SLATE[1] : SLATE[2], +SLATE[3]);
  const body = stone(L.kind, base, ink, dim), deeper = luminance(ink) < luminance(body); for (let i = 0; i < 12 && contrast(body, ink) < LEAST; i++) ink = mix(ink, deeper ? '#000000' : '#ffffff', .12);
  const lit = mix('#000000', body, .42 + (.13 - .42) * grey(rgb(base)));
  return {...L, lit, base, edge, ink, web, body, dim, trim, gold: L.luck[4], critical: '#ffc233', shade: mix(bg, '#000000', ground > .22 ? .72 : .9), shadeStrength: ground > .22 ? .3 : .5, floorLift: L.kind === 1 ? .55 : 0};
}
