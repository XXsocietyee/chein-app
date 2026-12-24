// SRDieHand.swift 里的 SRDieLens、SRDieMotion.swift 里什么时候换镜头，node 版，一行对一行；数从 Swift 源码里读。
import fs from 'node:fs'; import {fileURLToPath} from 'node:url';
export const SRC = fileURLToPath(new URL('../../../Sources/L22StoryRun/Dice/Die/', import.meta.url)), read = f => fs.readFileSync(SRC + f, 'utf8');
const hand = read('Logic/SRDieHand.swift'), num = re => { const m = hand.match(re); if (!m) throw new Error('SRDieHand.swift 里找不到 ' + re); return m.slice(1).map(Number); };
export const [SHARE, WIDE, PULL] = num(/static let share = ([\d.]+), wide = ([\d.]+), pull = ([\d.]+)/), [OUT, BACK] = num(/static let out = ([\d.]+), back = ([\d.]+)/);
const PHI = (1 + Math.sqrt(5)) / 2; export const RADIUS = +read('Logic/SRDieGeometry.swift').match(/static let radius = ([\d.]+)/)[1], INNER = PHI * PHI / Math.sqrt(3) / Math.sqrt(PHI * PHI + 1), EYE = 9.6;
export const clamp = (v, a, b) => Math.min(b, Math.max(a, v)), ease = t => { const u = clamp(t, 0, 1); return u * u * (3 - 2 * u); };
export const camera = (width, height, o = {}) => { const c = {width, height, push: 0, pan: 0, lift: 0, zoom: 1, rise: 0, ...o}; c.focal = 603 * Math.max(.72, height / 844) * c.zoom; c.line = r => 200 + (height - 350) * r; c.horizon = c.line(.1) - c.rise; c.distance = y => EYE * c.focal / Math.max(8, y - c.horizon); return c; };
export const small = (c, z) => Math.min(1, SHARE * c.width * Math.max(4, -z - c.push) / (WIDE * RADIUS * c.focal));
export const size = (c, z, near) => 1 - (1 - small(c, z)) * near;
export const sink = (k, y) => { const flat = INNER * RADIUS; return flat * (1 - k) * (1 - ease((y - flat) / 2)); };
export const step = (n, dt, away) => clamp(away ? 0 : 1, n - dt / OUT, n + dt / BACK);
export const eye = (c, p, near) => { const e = [c.pan, EYE + c.lift, -c.push]; return p.map((v, i) => v + (e[i] - v) * (1 + (PULL - 1) * near)); };
export function matrix(c, p, u) {
  const e = [c.pan, EYE + c.lift, -c.push], a = 2 * c.focal / c.width, b = 2 * c.focal / c.height, s = 1 - 2 * c.horizon / c.height, deep = 1000 / 999;
  const scene = [[a, 0, 0, 0], [0, b, 0, 0], [0, -s, -deep, -1], [-a * e[0], s * e[2] - b * e[1], deep * (e[2] - 1), e[2]]]; if (!(u > 0)) return scene;
  const D = e[2] - p[2], v = e.map((q, i) => q - p[i]), far = Math.hypot(...v), q = v.map(x => x / far), n = Math.hypot(q[0], q[2]), r = [q[2] / n, 0, -q[0] / n], up = [q[1] * r[2] - q[2] * r[1], q[2] * r[0] - q[0] * r[2], q[0] * r[1] - q[1] * r[0]], dot = (m, k) => m[0] * k[0] + m[1] * k[1] + m[2] * k[2];
  const mid = clip(scene, p), X = mid[0] / D, Y = mid[1] / D, col = (w, x, y, z) => [X * w + a / D * x, Y * w + b / D * y, deep * w + z, w], far4 = PULL * far;
  const flat = [col(-q[0] / far4, r[0], up[0], 0), col(-q[1] / far4, r[1], up[1], 0), col(-q[2] / far4, r[2], up[2], 0), col(1 + dot(q, p) / far4, -dot(r, p), -dot(up, p), -deep / D)];
  return scene.map((l, i) => l.map((x, j) => x * (1 - u) / D + flat[i][j] * u));
}
export const clip = (m, v) => [0, 1, 2, 3].map(j => m[0][j] * v[0] + m[1][j] * v[1] + m[2][j] * v[2] + m[3][j]);
export const project = (m, v, c) => { const q = clip(m, v); return [(q[0] / q[3] + 1) / 2 * c.width, (1 - q[1] / q[3]) / 2 * c.height]; };
