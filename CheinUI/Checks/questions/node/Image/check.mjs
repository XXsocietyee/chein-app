// 选图的数字考题：期望值直接跑原型源码得到，不手抄。
//   node check.mjs --proto <chengyin 的 proto/dice-run 检出目录>            核对
//   node check.mjs --proto <目录> --write                                    重新生成 cases.json 并写进 XCTest
// 只证明「考题 = 原型」和「XCTest 里的考题 = cases.json」，不证明 Swift 对；Swift 要另跑 XCTest。
import fs from 'node:fs'; import path from 'node:path'; import vm from 'node:vm'; import { fileURLToPath } from 'node:url';
const here = path.dirname(fileURLToPath(import.meta.url)), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const root = arg('--proto'), write = process.argv.includes('--write'); if (!root) { console.error('缺 --proto'); process.exit(2); }
const read = f => fs.readFileSync(path.join(root, 'proto', f), 'utf8'), r4 = v => Math.round(v * 1e4) / 1e4 + 0, app = path.join(here, '../../../../Sources/L22StoryRun');
const xctest = path.join(app, 'StoryRunLogic/Tests/SRQuestionsTests/Image/ImageCases.swift'), file = path.join(here, 'cases.json');

// ---------- 把 kind.js 整个跑起来，里面的函数递出来 ----------
const core = read('kit/core.js'), noise = core.slice(core.indexOf('U.noise = function'), core.indexOf('U.fb = function')); let pixels = null;
const box = { Math, Float32Array, Uint8Array, window: {}, out: {} }; vm.createContext(box);
vm.runInContext(`var NS = 512, FB, WN, JN = { a: {}, kind() {} }, U = JN.u = { cl: x => x < 0 ? 0 : x > 1 ? 1 : x, mix: (a, b, t) => a + (b - a) * t, sm(a, b, x) { x = U.cl((x - a) / (b - a)); return x * x * (3 - 2 * x); }, hx: h => [1, 3, 5].map(i => parseInt(h.substr(i, 2), 16)), lum: h => { var a = U.hx(h); return (a[0] * .3 + a[1] * .59 + a[2] * .11) / 255; }, el: () => ({ getContext: () => ({ drawImage() {}, getImageData: () => ({ data: PIX }) }) }) };\n${noise}`, box);
const kind = read('kinds/image/kind.js'), hook = "JN.kind({ id: 'image'"; if (!kind.includes(hook)) throw Error('原型变了，找不到 JN.kind');
vm.runInContext(kind.replace(hook, `out.fn = { seg, wipe, wet, seenStep, drips, shards, fall, drip, tone, pen, layout, path }; ${hook}`), box);
const P = box.out.fn, W = 390, H = 844, looks = ['stardust', 'paper', 'survival', 'cyber'];
const desk = m => ({ m, F: new Uint8Array(W * H * 4), S: new Float32Array(W * H), V: new Float32Array(W * H), R: P.layout([1.5, .75, 1, 1.78], 208, 800).map(r => ({ ...r, a: 0 })), x: {} });
const cells = (me, ch) => { const o = []; for (let y = 3; y < H; y += 7) for (let x = 2; x < W; x += 11) { const i = (y * W + x) * 4, v = ch.map(c => me.F[i + c]); if (v[0]) o.push([x, y, ...v]); } const n = Math.max(1, Math.ceil(o.length / 40)); return { n: o.length, at: o.filter((_, i) => i % n === 0) }; };

// 云和颗粒
const no = vm.runInContext('U.noise()', box), grain = []; for (let i = 0; i < 40; i++) { const k = i * 6553 + 17; grain.push([k, no.fb[k] * 255 | 0, no.wn[k] * 255 | 0]); }
// 合上的一圈：每套主题
const ring = looks.map((look, m) => { const me = desk(m), Q = P.path(me, 1, 90), len = [0]; let L = 0; for (let i = 1; i < Q.length; i++) len[i] = L += Math.hypot(Q[i][0] - Q[i - 1][0], Q[i][1] - Q[i - 1][1]); P.wipe(me); for (let i = 1; i < Q.length; i++) P.seg(me, Q[i - 1], Q[i], len[i - 1] / L, len[i] / L); return { look, ...cells(me, [0, 1]) }; });
// 看过的地方：看两眼，过 0.1、0.5、1.5 秒
const seen = looks.map((look, m) => { const me = desk(m), out = []; P.wet(me, 120, 300, m === 1 ? 27 : 25, 1); P.wet(me, 141.5, 306.25, m === 1 ? 27 : 25, 1); let t = 0; for (const to of [6, 30, 90]) { for (; t < to; t++) P.seenStep(me, 1 / 60); const o = []; for (let y = 276; y < 334; y += 6) for (let x = 95; x < 170; x += 7) { const v = me.F[(y * W + x) * 4 + 2]; if (v) o.push([x, y, v]); } out.push({ steps: to, at: o }); } return { look, out }; });
// 坏掉
const Qp = P.path(desk(1), 1, 90), Qs = P.path(desk(2), 1, 90), drips = P.drips(Qp).map(d => [d.x, d.y, d.l, d.w, d.d, d.v, d.q].map(r4)), shards = P.shards(Qs).map(h => [...h.c, h.p.length, h.d, h.vx, h.w, h.g].map(r4));
const broken = [1, 2].map(m => { const me = desk(m), Q = m === 1 ? Qp : Qs; P.wipe(me); for (let i = 1; i < Q.length; i++) P.seg(me, Q[i - 1], Q[i], .5, .5); me.drips = m === 1 ? P.drips(Q) : null; me.shards = m === 2 ? P.shards(Q) : null; return { look: looks[m], out: [.2, .5, .9, 1.6].map(t => { if (me.drips) P.drip(me, t); if (me.shards) P.fall(me, t); return { t, ...cells(me, [0]) }; }) }; });
// 明暗
const tone = [i => i % 256, i => 30 + i % 20, i => 200 + i % 9, i => (i * 37) % 97, i => i < 40 ? 250 : 12].map((f, k) => { const n = 2304, d = new Uint8Array(n * 4); for (let i = 0; i < n; i++) d[i * 4] = d[i * 4 + 1] = d[i * 4 + 2] = f(i); box.PIX = d; return { k, out: P.tone({}).map(r4) }; });
// 笔的颜色
const pens = []; for (const [bg, acc] of [['#0a0a0a', '#ffffff'], ['#0a0a0a', '#1c2026'], ['#f2efe8', '#1a1a1a'], ['#f2efe8', '#c0452c'], ['#f2efe8', '#e8dcc0'], ['#203040', '#e0b060']]) for (let m = 0; m < 3; m++) { const lt = parseInt(bg.slice(1, 3), 16) > 128, c = P.pen({ bg, acc, lt, gold: lt ? '#B8842B' : '#EDBB5C' }, m); pens.push([looks[m], bg, acc, c.toLowerCase()]); }
// 台词
const got = {}; vm.runInNewContext(read('kinds/image/pet.js'), { BUDDY: { set: (_, o) => { got.o = o; } }, JN: { kinds: {} }, PET: {}, DICE: {}, document: {}, ph: () => 0 }); const pet = { ok: [...got.o.ok], ok2: [...got.o.ok2], bad: [...got.o.bad], waitBad: got.o.wait.bad };

const text = JSON.stringify({ ratios: [1.5, .75, 1, 1.78], top: 150, bottom: 800, grain, ring, seen, drips, shards, broken, tone, pens, pet }), swift = `// 由 CheinUI/Checks/questions/node/Image/check.mjs --write 生成，不手改。和同目录的 cases.json 是同一份。\nenum ImageCases {\n    static let json = #"""\n${text}\n"""#\n}\n`;
if (write) { fs.writeFileSync(file, text + '\n'); fs.writeFileSync(xctest, swift); console.log('已写入 cases.json 和 ImageCases.swift'); }
let bad = 0; const near2 = (a, b) => Math.abs(a - b) < 1e-6, ok = (n, v) => { console.log((v ? 'ok   ' : 'FAIL ') + n); if (!v) bad++; };
ok(`一圈 ${ring.map(r => r.n).join('/')} 格，看过 ${seen.map(s => s.out.map(o => o.at.length).join(',')).join(' ')} 格`, ring.every(r => r.at.length > 20) && seen.every(s => s.out[0].at.length > 20));
ok(`淌下来 ${drips.length} 道，断成 ${shards.length} 截，明暗 ${tone.length} 种，笔色 ${pens.length} 种`, drips.length > 2 && shards.length > 8 && tone.every(t => t.out.every(Number.isFinite)));
ok('cases.json = 原型源码现跑的结果', fs.readFileSync(file, 'utf8') === text + '\n'); ok('ImageCases.swift = cases.json', fs.readFileSync(xctest, 'utf8') === swift);

// ---------- 着色器和 Swift 说的是同一个数 ----------
const src = d => fs.readdirSync(path.join(app, d)).filter(f => /\.(swift|metal)$/.test(f)).map(f => [f, fs.readFileSync(path.join(app, d, f), 'utf8')]);
const logic = src('StoryRunLogic/Sources/SRQuestions/Image'), ui = src('Questions/Image'), one = f => [...logic, ...ui].find(q => q[0] === f)[1], metal = one('QZImage.metal'), scene = one('ImageScene.swift');
const names = metal.match(/#define u[A-Z]\w* .*/g).flatMap(l => { const [, n, r] = l.match(/#define (\w+) (.*)/); return [...r.matchAll(/u\[(\d+)\]/g)].map(m => [+m[1], n]); }), order = ['clocks', 'glass', 'marks', 'sheet', 'art'].flatMap(k => { const m = scene.match(new RegExp(`let ${k}: \\[Double\\] = \\[(.*)\\]\\n`)); let deep = 0; return [...m[1]].reduce((a, c) => { if ('([{'.includes(c)) deep++; if (')]}'.includes(c)) deep--; if (c === ',' && !deep) a.push(''); else a[a.length - 1] += c; return a; }, ['']).map(s => s.trim()); });
const want = { uT: 'time', uInkA: 'ink', uWin: 'won', uBad: 'broken', uOth: 'others', uIn: 'shown', uL: 'lens', uC: 'camera', uJ: 'join', uP: 'tip', uPick: 'picked', uTube: 'tube', uLt: 'isLight', uFieldAt: 'origin', uFieldSize: 'field', uHalf: '/ 2', uAtlas: 'map', uNoiseY: 'noiseY', uPixel: 'pixel', uCount: 'photos.count' }, loose = { 13: 'lens.atX', 18: 'touch' };
ok(`着色器的 ${order.length} 个数和 Swift 排的次序一样`, names.length === order.length && names.every(([i, n], j) => i === j && order[i].includes(loose[i] || want[n])) && /QZ_FIRST 36/.test(metal) && /QZ_EACH 13/.test(metal) && /first = 36, each = 13/.test(scene));
ok('四个入口都在，名字和主题对得上', looks.every(l => metal.includes(`QZ_ENTRY(qz_image_${l},`)) && one('QZImageArt.swift').includes('"qz_image_" + skin.look.rawValue'));
// ---------- 四处修正 ----------
{ const board = one('ImageBoard.swift'), art = one('QZImageArt.swift'), L = await import('../AcceptLayout/layouts.mjs');
  ok('没做对就结束按答错演，坏完停住', /if v\.outcome == \.wrong \|\| isEnded \{ stage = \.wrong/.test(board) && /rest\(\); if isEnded \{ stage = \.settled; cues\.append\(\.settled\) \}/.test(board));
  ok('占位灰从主题取', !/0\.47/.test(art) && /color = QZImageScene\.blank/.test(one('QZImageModel.swift')) && /blank: QZImageScene\.blank/.test(one('QZImageView.swift')) && /ground\.mixed\(skin\.ink, 0\.47\)/.test(scene));
  ok('减弱动态的示范摆到手碰上', !/t > 1\.6 \{ stopDemo/.test(board) && !/!fading, !reduced/.test(board));
  // 宠物看得见的顶：网页那张垂头的图，看得见的部分从 62.8 开始（150 高的格子，绕 88% 缩放）；和版面验收用同一组数
  const pet = (l, screen) => 50 - Math.min(50, Math.max(0, (l.bottom - Math.max(...l.photos.map(p => p.y + p.halfHeight))) / .72)) + Math.max(0, (44 - (screen - l.bottom)) / .72), far = [];
  for (const look of L.LOOKS) for (const n of [2, 3, 4, 5, 6]) for (const [w, h, foot] of [[375, 667, 20], [375, 812, 44], [393, 852, 44], [402, 874, 44], [440, 956, 44]]) { const l = L.image(Array(n).fill(4 / 3), { look, width: w, top: h === 667 ? 127 : 154, bottom: h - foot }), low = Math.max(...l.photos.map(p => p.y + p.halfHeight)), base = 50 - Math.min(50, Math.max(0, (l.bottom - low) / .72)); far.push([h, pet(l, h) - base, (h - low) / .72 + pet(l, h)]); }
  ok(`宠物：小屏多藏 ${far[0][1].toFixed(1)}（24 点 ÷ 0.72），别的屏不变；头顶到图底的空，小屏 ${Math.min(...far.filter(f => f[0] === 667).map(f => f[2])).toFixed(1)}，别的 ${Math.min(...far.filter(f => f[0] !== 667).map(f => f[2])).toFixed(1)}，不比别的屏小`, far.every(f => near2(f[1], f[0] === 667 ? 24 / .72 : 0)) && Math.min(...far.filter(f => f[0] === 667).map(f => f[2])) >= Math.min(...far.filter(f => f[0] !== 667).map(f => f[2])) - 1e-6 && /\(44 - \(\(screen \?\? layout\.bottom \+ 44\) - layout\.bottom\)\) \/ 0\.72/.test(scene)); }
// ---------- 源码里的守则 ----------
const plain = s => s.replace(/\/\/.*$/gm, '');
ok('纯逻辑只引 Foundation、SRCore、SRSkins', logic.every(([, s]) => [...s.matchAll(/^import (\w+)/gm)].every(m => ['Foundation', 'SRCore', 'SRSkins'].includes(m[1]))));
ok('没有本地判对错', [...logic, ...ui].every(([, s]) => !/\b(isRight|isCorrect|correctID|answerID|rightID|isAnswer)\b/.test(plain(s))) && !ui.some(([f, s]) => f !== 'QZImagePreviews.swift' && /QZVerdict\(/.test(plain(s))) && !logic.some(([, s]) => /QZVerdict\(/.test(plain(s))));
ok('界面不直接震动、不自己发请求（图走共用管道）', ui.every(([, s]) => !/URLSession|UIImpactFeedback|UINotificationFeedback|sensoryFeedback/.test(plain(s))));
ok('没有写死宠物名', [...logic, ...ui].every(([, s]) => !/阿蓬|豆芽|咕嘟|麻薯|绵绵/.test(plain(s))));
console.log(bad ? `${bad} 项没过` : '全部通过'); process.exit(bad ? 1 : 0);
