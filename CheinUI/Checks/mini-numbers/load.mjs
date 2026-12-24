// 两件事：把小程序的真代码跑起来（画布、显卡给假的，记下它交给着色器的数）；按原文查行号。
import fs from 'node:fs'; import path from 'node:path'; import Module, {createRequire} from 'node:module'; import {fileURLToPath} from 'node:url';
const HERE = path.dirname(fileURLToPath(import.meta.url)); export const APP = path.resolve(HERE, '../../Sources/L22StoryRun');
let MINI = ''; export const setMini = d => { MINI = path.resolve(d); }; export const mini = p => path.join(MINI, p);
const text = new Map(), read = f => { if (!text.has(f)) text.set(f, fs.readFileSync(f, 'utf8').split('\n')); return text.get(f); };
const find = (root, tag) => (f, s) => { const i = read(path.join(root(), f)).findIndex(l => l.includes(s)); if (i < 0) throw new Error(`${tag} ${f} 里找不到「${s}」：原文变了，抄的那份要跟着改`); return `${f}:${i + 1}`; };
/** 原文在第几行。找不到就报错 */
export const app = find(() => APP, 'App'), wx = find(() => MINI, '小程序');
const need = createRequire(import.meta.url);
/** 载入小程序的一个文件，顺手拿出没导出的几个名字；mock 换掉它 require 的东西 */
export function inside(file, names = [], mock = {}) {
  const f = mini(file), m = new Module(f); m.filename = f; m.paths = []; const real = createRequire(f); m.require = id => (id in mock ? mock[id] : real(id));
  m._compile(`${fs.readFileSync(f, 'utf8')}\n;module.exports.__in={${names.join(',')}};`, f); return {...m.exports, ...m.exports.__in};
}
export const wxNeed = f => need(mini(f));
/** 假显卡：什么都点头，uniform 都按名字记进 log */
export function fakeGL(W, H, log = {}) {
  const cv = {width: W, height: H}, own = {drawingBufferWidth: W, drawingBufferHeight: H, canvas: cv, getUniformLocation: (p, n) => n, getExtension: () => ({HALF_FLOAT_OES: 1}), getParameter: () => 4096, getShaderParameter: () => true, getProgramParameter: (p, k) => (k === 'AU' ? 0 : true), getShaderInfoLog: () => '', getProgramInfoLog: () => '', getActiveUniform: () => null, isContextLost: () => false, checkFramebufferStatus: () => 1, FRAMEBUFFER_COMPLETE: 1};
  return new Proxy(own, {get(t, k) { if (k in t) return t[k]; if (typeof k !== 'string') return undefined; if (/^uniform/.test(k)) return (n, ...v) => { if (n != null) log[n] = ArrayBuffer.isView(v[0]) || Array.isArray(v[0]) ? [...v[0]] : typeof v[0] === 'boolean' ? [...v[1]] : v; }; if (/^[A-Z0-9_]+$/.test(k)) return k; if (/^create/.test(k)) return () => ({}); return () => {}; }});
}
