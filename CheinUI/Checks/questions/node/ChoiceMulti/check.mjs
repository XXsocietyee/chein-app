// 多选：小程序的真代码、照抄的 JS 走同一串手势，逐帧比。
//   node check.mjs --chengyin <chengyin 目录>   另加 --write 重新生成 cases.json 和 XCTest 里的常量（目录里要有 origin/dice/q-next）
// 证明的是规则和时间一样；Swift 能不能编译、能不能跑要另看 XCTest（ChoiceMultiTests）。
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import { createRequire } from 'node:module'; import { execFileSync } from 'node:child_process'; import { fileURLToPath } from 'node:url';
import { scenes, texts } from './scenes.mjs'; import { Bamboo, Dots } from './port.mjs';
const here = path.dirname(fileURLToPath(import.meta.url)), ui = path.resolve(here, '../../../..'), run = path.join(ui, 'Sources/L22StoryRun'), logic = path.join(run, 'StoryRunLogic'), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const home = arg('--chengyin') ?? path.resolve(ui, '../../chengyin'), room = fs.mkdtempSync(path.join(os.tmpdir(), 'choice-multi-')); process.on('exit', () => fs.rmSync(room, { recursive: true, force: true }));
execFileSync('tar', ['x', '-C', room], { input: execFileSync('git', ['-C', home, 'archive', process.env.CHENGYIN_REF ?? 'origin/dice/q-next', 'chengyinhub-xcx/pages/playrun', 'chengyinhub-xcx/utils'], { maxBuffer: 1 << 30 }) });
const need = createRequire(path.join(room, 'x.js')), P = './chengyinhub-xcx/pages/playrun/components/', { createMulti } = need(P + 'q-choice/engine/multi.js'), { Dot } = need(P + 'q-dot/engine/model.js'), { pack } = need(P + 'q-kit/pack.js'), { colors } = need(P + 'q-kit/colors.js'), L = need(P + 'q-shell/layout.js');
let n = 0, bad = 0; const ok = (name, yes, more = '') => { n++; if (!yes) bad++; console.log((yes ? '过  ' : '错  ') + name + (more ? ' · ' + more : '')); };
const DT = 1 / 64 /* 二进制里除得尽，两边累加不差一帧 */, r5 = v => Math.round(v * 1e5) / 1e5 + 0, wide = (s, z) => [...String(s)].reduce((a, c) => a + (c.charCodeAt(0) < 128 ? 0.55 : 1) * z, 0);

// ---------- 两边包成一样的手 ----------
const STATE = { '': 'open', hold: 'hold', crush: 'crush', win: 'win', done: 'done', end: 'over' };
function miniBamboo(list, look, reduced, top, bottom) {
  const cues = []; let at = 0, sent = null, label = ''; const m = createMulti({ options: list.map((t, i) => ({ id: 'o' + i, label: t })), mat: look, W: 390, top, bottom, measure: wide, reduced, now: () => at, answer: a => { sent = a; cues.push('submit:' + a); }, ready: s => { label = s; }, changed: () => cues.push('changed'), settle: d => { if (d.ok || m.g.over) cues.push('settled'); } /* 中间答错那几次外壳不听，App 不报 */, feel: f => cues.push({ right: 'won', wrong: 'crushed' }[f] ?? f) }); m.step(0, 0);
  const y = i => m.g.rows[i].y + m.height(m.g.rows[i]) / 2; let p = [0, 0];
  return { m, rows: m.g.rows.map(r => ({ top: r.y0, extent: r.H })), cues, step: () => { at += DT; m.step(DT, at); }, down: i => { p = [200, y(i)]; m.down(1, ...p); }, move: (x, d) => m.move(1, p[0] + x, p[1] + d), up: c => m.up(1, c), go: () => m.submit(), tell: v => m.receive(v === 'right' ? { kind: 'win', picks: sent.map(i => 'o' + i) } : v === 'back' ? { kind: 'back' } : { kind: 'wrong', over: v === 'ended', answers: [] }), lost: () => m.receive({ kind: 'back' }), again: () => m.submit(), demo: () => m.demo(),
    see: () => ({ stage: STATE[m.g.state], button: label, num: [m.g.shown, m.g.glow, m.g.dust, ...m.g.jaw, ...m.g.rows.flatMap(r => [r.y, m.height(r), r.pull, r.shake || 0, r.fail, r.win, Math.min(1, r.s)])] }) };
}
function mineBamboo(rows, look, reduced) {
  const m = new Bamboo(rows, look, reduced); let p = [0, 0]; const y = i => m.slats[i].top + m.slats[i].height / 2;
  return { m, cues: m.cues, step: () => m.step(DT), down: i => { p = [200, y(i)]; m.down(...p); }, move: (x, d) => m.move(p[0] + x, p[1] + d), up: c => m.up(c), go: () => m.submit(), tell: v => (v === 'back' ? m.release() : m.receive(v)), lost: () => m.setUnsent(true), again: () => m.setUnsent(false), demo: () => { const off = m.slats.flatMap((s, i) => (s.isOn ? [] : [i])); m.demo = { i: off[m.turn % off.length], at: m.time }; },
    see: () => ({ stage: m.stage, button: m.button, num: [m.shown, m.glow, m.dust, ...m.jaws, ...m.slats.flatMap(s => [s.top, s.height, s.pull, s.shake, s.fail, s.win, s.squash])] }) };
}
const PEN = { font: '', measureText(s) { return { width: wide(s, parseFloat(/([\d.]+)px/.exec(this.font)[1])) }; } };
const DSTATE = { '': 'idle', hold: 'hold', bad: 'bad', win: 'win', gone: 'gone', end: 'idle' };
function miniDots(list, look, reduced, foot) {
  const cues = []; let label = '', kit = { seq: 0, fail: 0, all: false, picks: [] }; const S = pack(colors(look, 'default'), look, 1); S.mc = PEN;
  const g = Dot({ S, data: { q: '哪些是她落下的？', multi: true, options: list.map((t, i) => ({ id: 'o' + i, label: t })), hints: [] }, H: 844, top: 112, foot, reduced, emit: (k, v) => { if (k === 'ready') label = v; if (k === 'feel') cues.push(v); if (k === 'answer') { kit.sent = v.indexes; cues.push('submit:' + v.indexes); } if (k === 'settle' && (v.at || g.many.state === 'end')) cues.push('settled'); } });
  while (g.ph !== 'play') g.step(DT); const pos = i => g.pos(g.o[i]); let p = [0, 0];
  const hear = x => { kit = { ...kit, ...x }; g.receipt(kit, 'x'); };
  return { g, cues, geo: { width: 390, c: g.C, reach: g.RH, r: g.r, angles: g.o.map(q => q.a0) }, shift: d => { g.now += d; g.pt += d; g.lt += d; g.full += d; }, step: () => g.step(DT), down: i => { p = pos(i).slice(0, 2); g.down(p); }, move: (x, d) => g.move([p[0] + x, p[1] + d]), up: c => g.up(c), go: () => g.many.submit(), demo: () => g.demo(), lost: () => hear({ fail: kit.fail + 1 }), again: () => g.many.submit(),
    tell: v => (v === 'right' ? hear({ all: true, picks: kit.sent.map(i => 'o' + i) }) : v === 'back' ? hear({ fail: kit.fail + 1 }) : hear({ seq: kit.seq + 1, text: '有一样不是她的。', over: v === 'ended', answers: [] })),
    see: () => { const st = g.many.state; return { stage: g.ph === 'play' ? 'play' : g.ph, state: DSTATE[st], button: label, num: [g.hs.x, g.ht.x, ...g.o.flatMap((q, i) => (st === 'gone' ? [0, 0, 0, 0] : [q.lit, ...pos(i)]))] }; } };
}
function mineDots(geo, look, reduced) {
  const m = new Dots(geo, look, reduced); let p = [0, 0];
  return { m, cues: m.cues, step: () => m.step(DT), down: i => { p = m.place(i).slice(0, 2); m.down(...p); }, move: (x, d) => m.move(p[0] + x, p[1] + d), up: c => m.up(c), go: () => m.submit(), tell: v => (v === 'back' ? m.release() : m.receive(v)), lost: () => m.setUnsent(true), again: () => m.setUnsent(false), demo: () => { const off = m.isOn.flatMap((v, i) => (v ? [] : [i])); m.demo = off[m.turn % off.length]; m.demoT = 0; },
    see: () => ({ stage: { play: 'play', hit: 'hit', seal: 'good', settled: 'done', over: 'play' }[m.stage], state: m.state, button: m.button, num: [m.hs.x, m.ht.x, ...m.isOn.flatMap((_, i) => (m.state === 'gone' ? [0, 0, 0, 0] : [m.lit[i], ...m.place(i)]))] }) };
}
/** 照剧本走，每帧看一眼 */
function play(h, steps) {
  const out = [], tick = () => { h.step(); out.push(h.see()); };
  for (const [k, a, b, c] of steps) {
    if (k === 'run') for (let i = 0; i < Math.round(a * 64); i++) tick();
    else if (k === 'tap') { h.down(a); tick(); tick(); h.up(false); } else if (k === 'drag') { h.down(a); for (let i = 1; i <= 8; i++) { h.move(b * i / 8, c * i / 8); tick(); } h.up(false); } else if (k === 'hold') { h.down(a); for (let i = 1; i <= 8; i++) { h.move(b * i / 8, 0); tick(); } }
    else if (k === 'up') h.up(false); else if (k === 'cancel') h.up(true); else if (k === 'go') h.go(); else if (k === 'lost') h.lost(); else if (k === 'again') h.again(); else if (k === 'refused') h.tell('back'); else if (k === 'demo') h.demo(); else h.tell(k);
  }
  return out;
}
// 小程序停下来那一帧把弹簧直接归位（不到 0.2 点），App 让它自己走完，所以句号的位置放宽一点
const near = (j, dots) => (!dots ? 1e-6 : j < 2 ? 0.02 : (j - 2) % 4 ? 0.25 : 1e-6);
function compare(name, a, b, A, B, dots = false) {
  let worst = 0, at = -1, why = ''; a.forEach((x, i) => { const y = b[i]; if (!why && (x.stage !== y.stage || x.state !== y.state || x.button !== y.button)) why = `第 ${i} 帧 小程序 ${[x.stage, x.state, x.button]}，App ${[y.stage, y.state, y.button]}`; x.num.forEach((v, j) => { const d = Math.abs(v - y.num[j]) / near(j, dots); if (d > worst) { worst = d; at = `${i} 帧第 ${j} 个`; } }); });
  const ca = A.join(' '), cb = B.join(' '); if (ca !== cb) why += ` 动静 小程序「${ca}」App「${cb}」`;
  ok(name, !why && worst < 1, `${a.length} 帧，最大差是许可的 ${(worst * 100).toFixed(1)}%` + (why || worst >= 1 ? ` ${why} ${at}` : ''));
}

// 没送到时外壳锁着、按钮由外壳写「重试」，小程序是题组件自己写：这几帧的按钮和状态不比
const mute = (list, on) => list.map((x, i) => (on(i) ? { ...x, button: '', stage: '', state: '' } : x));
const cases = { bamboo: [], dots: [] }, keep = l => l.filter((_, i) => i % 12 === 11).map(x => ({ ...x, num: x.num.map(r5) }));
// 题面底边 150，屏高 844：小程序给的 top = 150 + 47 - 3，bottom = 按钮上沿 - 14 + 2
const f = L.frame({ w: 390, h: 844, dpr: 2, safe: 34 }, { contentTop: 91, actionTop: 51, actionRight: 95 }), area = L.under({ top: 197, bottom: f.bottom }, f, { multi: true }), top = area.top - 3, bottom = Math.min(844 - 36, area.bottom + 2);
ok('竹简的上下沿：App 的算法 = 小程序 layout.js', top === 150 + 44 && bottom === 800 - 52 - 12, `${top}～${bottom}`);
for (const look of ['paper', 'cyber']) for (const reduced of [false, true]) for (const s of scenes) {
  if (reduced && ['停手以后再示范', '打开、示范'].includes(s.name)) continue;
  const key = s.name === '打开、示范' ? '长句' : '短', a = miniBamboo(texts[key], look, reduced, top, bottom), b = mineBamboo(a.rows, look, reduced); let x = play(a, s.steps), y = play(b, s.steps);
  if (s.name.startsWith('没送到')) { const off = i => b.off?.(i); const t = y.map(v => v.button === '' && v.stage === 'hold'); x = mute(x, i => t[i] && x[i].stage === 'open'); y = mute(y, i => t[i] && x[i].stage === ''); const drop = l => l.filter(v => !/^(submit|snap)/.test(v)); compare(`竹简 ${look}${reduced ? ' 减弱动态' : ''}：${s.name}`, x.map(v => ({ ...v, num: v.num.filter((_, j) => j !== 2) })), y.map(v => ({ ...v, num: v.num.filter((_, j) => j !== 2) })), drop(a.cues), drop(b.cues)); continue; }
  compare(`竹简 ${look}${reduced ? ' 减弱动态' : ''}：${s.name}`, x, y, a.cues, b.cues); if (!reduced) cases.bamboo.push({ look, name: s.name, texts: texts[key], rows: a.rows.map(r => ({ top: r5(r.top), extent: r5(r.extent) })), steps: s.steps, cues: [...a.cues], want: keep(x) });
}
const foot = 844 - area.bottom; ok('圆的下沿：App 的 low = 小程序 H - 10 - foot', 844 - 10 - foot === 804 - 4 - 52 - 24, String(844 - 10 - foot));
const drops = { wrong: 'wrong', right: 'right' };
for (const look of ['stardust', 'survival']) for (const s of scenes) {
  if (s.name === '开场没演完就点') continue; // 小程序的开场前一秒由外壳演，App 由题自己演，长短本来就不一样
  const steps = s.steps.map((v, i) => (i ? v : ['run', 0.4])), a = miniDots(texts.短, look, false, foot), b = mineDots(a.geo, look, false); a.shift(-a.g.now); a.g.now = 0; b.m.sq = a.g.o.map(q => ({ ...q.s })); b.m.hs = { ...a.g.hs }; b.m.ht = { ...a.g.ht }; const from = a.cues.length;
  let x = play(a, steps), y = play(b, steps), ca = a.cues.slice(from), cb = b.cues.filter(v => v !== 'burst');
  if (s.name.startsWith('没送到')) { const t = y.map(v => v.button === '' && v.state === 'hold'); x = mute(x, i => t[i] && x[i].state === 'idle'); y = mute(y, i => t[i] && x[i].state === ''); const drop = l => l.filter(v => !/^(submit|snap)/.test(v)); ca = drop(ca); cb = drop(cb); }
  // 没做对就结束：小程序当场报演完，App 照单选再停半秒；画面一样
  compare(`句号 ${look}：${s.name}`, x, y, ca, cb, true); cases.dots.push({ look, name: s.name, texts: texts.短, steps, cues: cb, want: keep(x).map(({ num, ...v }) => ({ ...v, num })) });
}
// 着色器要的数、XCTest 的常量
const json = JSON.stringify(cases), file = path.join(here, 'cases.json'), test = path.join(logic, 'Tests/SRQuestionsTests/ChoiceMulti/ChoiceMultiCases.swift'), swift = `// 由 CheinUI/Checks/questions/node/ChoiceMulti/check.mjs --write 生成，和 cases.json 同一份，不手改。\nenum ChoiceMultiCases {\n    static let json = #"""\n${json}\n"""#\n}\n`;
if (process.argv.includes('--write')) { fs.mkdirSync(path.dirname(test), { recursive: true }); fs.writeFileSync(file, json + '\n'); fs.writeFileSync(test, swift); console.log('已重写 cases.json 和 ChoiceMultiCases.swift'); }
ok('cases.json 就是小程序现在的数', fs.existsSync(file) && fs.readFileSync(file, 'utf8').trim() === json, Math.round(json.length / 1024) + ' KB'); ok('XCTest 里的考题就是 cases.json', fs.existsSync(test) && fs.readFileSync(test, 'utf8') === swift);
// 源码里的数字还在不在
const src = p => fs.readFileSync(path.join(p), 'utf8'), Q = path.join(logic, 'Sources/SRQuestions/Choice'), m = src(path.join(Q, 'Bamboo/ChoiceBambooMulti.swift')), d = src(path.join(Q, 'Dot/ChoiceDotRing.swift')), a = src(path.join(room, P, 'q-choice/engine/multi.js')), b = src(path.join(room, P, 'q-dot/engine/many.js')), kinds = src(path.join(room, P, 'q-shell/kinds.js'));
for (const [name, x, y] of [['抽出来 30', 'OUT = 30', 'out = 30.0'], ['两边各窄 10', 'INSET = 10', 'inset = 10.0'], ['字从 48 起', 'LEFT = 48', 'left = 48.0'], ['撞回去 1.1 秒', '0.02 : 1.1', 'crushTime = 1.1'], ['弹簧', '420 : 210', '420 : 210'], ['阻尼', '30 : 19', '30 : 19'], ['颤', 'Math.sin(t * 90 + q.i) * 0.03', 'sin(t * 90 + Double(i)) * 0.03'], ['墨晃开', '0.46 * Math.sin', '0.46 * sin'], ['示范', '* 0.62', '* 0.62']]) ok('竹简：' + name, a.includes(x) && m.includes(y));
for (const [name, x, y] of [['手滑开 34', '> 34', '> 34'], ['点亮弹 3.4、灭掉 2.6', 'q.on ? 3.4 : -2.6', 'on ? 3.4 : -2.6'], ['并成一颗 0.62', 'MERGE = 0.62', 'mergeTime = 0.62'], ['错 1.2', 'BAD = 1.2', 'badTime = 1.2'], ['颤', '* 70 + q.i) * 0.012', '* 70 + Double(i)) * 0.012'], ['字先淡 0.28', 'm.t / 0.28', 'time / 0.28'], ['连起来用顿号', "join('、')", 'separator: "、"']]) ok('句号：' + name, b.includes(x) && d.includes(y));
ok('宠物的三句', [...kinds.match(/MANY = \{ bad: \[(.+?)\] \}/)[1].matchAll(/'(.+?)'/g)].every(v => m.includes(v[1])));
console.log(`\n${n - bad}/${n} 过`); process.exitCode = bad ? 1 : 0;
