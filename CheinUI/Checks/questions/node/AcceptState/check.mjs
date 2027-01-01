// 验收一：状态机和数据。
//   node check.mjs                      用存下的期望值核对（两秒内）
//   node check.mjs --chengyin <目录>    另外把小程序的真代码取出来现算一遍，期望值旧了会报（目录里要有 origin/feature/dice-gemini-1227-sync）
//   加 --write                          重新生成 cases.json、XCTest 里的常量、源文件指纹
// 走的是 port.mjs（照 Swift 抄的 JS），不是 Swift：过了只说明「照抄的这份规则对」，Swift 要另跑 XCTest。
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import crypto from 'node:crypto'; import { createRequire } from 'node:module'; import { execFileSync } from 'node:child_process'; import { fileURLToPath } from 'node:url';
import * as A from './port.mjs';
const here = path.dirname(fileURLToPath(import.meta.url)), ui = path.resolve(here, '../../../..'), logic = path.join(ui, 'Sources/L22StoryRun/StoryRunLogic'), src = path.join(logic, 'Sources/SRQuestions'), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
const write = process.argv.includes('--write'), { same, V } = A, tally = { 过: 0, 不过: 0, 未到: 0 };
const WATCH = ['Shared/QuestionContracts.swift', 'Shared/QuestionJudge.swift', 'Shared/QuestionKit.swift', 'Shared/QuestionSession.swift', 'Shell/ShellCore.swift', 'Shell/ShellOutbox.swift'];
const print = f => crypto.createHash('sha256').update(fs.readFileSync(path.join(src, f))).digest('hex').slice(0, 16), casesFile = path.join(here, 'cases.json');
let cases = fs.existsSync(casesFile) ? JSON.parse(fs.readFileSync(casesFile, 'utf8')) : null, old = [];
function say(ok, name, rule, why = '') {
  let s = ok === null ? '未到' : ok ? '过' : '不过'; if (old.length && ok !== null) { s = '未到'; why = '照抄的 JS 旧了，没重走'; }
  tally[s]++; console.log(`${s}\t${name}\t[${rule}]${why ? '\t' + why : ''}`);
}
const head = t => console.log('\n## ' + t);

// ---------- 小程序的真代码 ----------
const REF = process.env.CHENGYIN_REF ?? 'origin/feature/dice-gemini-1227-sync', home = arg('--chengyin') ?? process.env.CHENGYIN ?? path.resolve(ui, '../../chengyin'); let mini = null, room = null;
try {
  execFileSync('git', ['-C', home, 'rev-parse', '--verify', '-q', REF], { stdio: 'pipe' }); room = fs.mkdtempSync(path.join(os.tmpdir(), 'accept-state-'));
  const tar = execFileSync('git', ['-C', home, 'archive', REF, 'chengyinhub-xcx/pages', 'chengyinhub-xcx/utils', 'chengyinhub-xcx/behaviors', 'chengyinhub-xcx/components', 'chengyinhub-xcx/tests/playrun/m5', 'chengyinhub-xcx/tests/playrun/m5-0', 'contract/dice-run'], { maxBuffer: 1 << 30 });
  execFileSync('tar', ['x', '-C', room, '--exclude=*.png', '--exclude=*.jpg', '--exclude=*.webp', '--exclude=*.gif'], { input: tar }); const need = createRequire(path.join(room, 'x.js')), X = './chengyinhub-xcx/';
  mini = { room, C: need(X + 'pages/playrun/components/q-shell/contract.js'), view: need(X + 'pages/play/utils/playkit-view.js'), R: need('./contract/dice-run/rules.js') };
} catch (e) { if (arg('--chengyin')) { console.error('取不到小程序的代码：' + String(e.message).split('\n')[0]); process.exit(2); } mini = null; }
process.on('exit', () => { if (room) fs.rmSync(room, { recursive: true, force: true }); });

const LOOKS = { q: 'paper' }, seg = { qa: 'qa', hangman: 'hangman', sort: 'sort', match: 'match', classify: 'classify', branch: 'branch' };
const kitView = c => (c.side ? mini.C.sideKit({ side: { tries: 0, done: false, reply: null, question: { kit: c.kit, config: c.config, ...(c.title ? { q: c.title } : {}) } } }) : mini.view.pickPlayKit({ sessionId: 's', version: 1, playKit: { [seg[c.kit]]: c.config } }, new Date(0)));
const KIND = k => (k === 'choice-dot' || k === 'table' ? 'choice' : k || null);
/** App 的作答 → contract.js 认的样子 */
const forMini = (p, d) => ({ pick: () => ({ index: p.index }), picks: () => ({ indexes: p.ids.map(id => d.options.findIndex(o => o.id === id)) }), branch: () => ({ index: p.index }), slots: () => ({ picks: p.map }), order: () => ({ order: p.ids }), pairs: () => ({ pairs: p.list }), placement: () => ({ placement: p.map }), round: () => ({ bin: p.bin, rows: p.rows, in: p.inside }) })[p.t]();
function miniKit(c) {
  const k = kitView(c), kind = KIND(mini.C.kindOf(k, LOOKS.q)); if (!kind) return { kind: null };
  const d = mini.C.question(k, LOOKS.q), type = k.type, face = kind === 'spell' ? { slots: d.slots.map(s => [s.i, s.kind, s.ch]), pool: d.pool } : kind === 'story' ? { step: d.stepId, text: d.body, options: d.options.map(o => [o.id, o.label]) }
    : kind === 'match' ? { left: d.left.map(o => [o.id, o.label]), right: d.right.map(o => [o.id, o.label]) } : kind === 'sorting' ? { bins: d.bins.map(o => [o.id, o.label]), items: d.items.map(o => [o.id, o.label]) } : { items: (d.items ?? d.options).map(o => [o.id, o.label]), ...(d.kind === 'table' ? { table: { columns: d.columns, rows: d.rows, rules: d.rules } } : {}) };
  return { kind, title: kind === 'story' ? '' : d.q, face, writes: (c.ask ?? []).map(p => { const s = p.t === 'pick' && d.options[p.index]?.id !== p.id ? null : mini.C.submit(d, forMini(p, d)); return s ? { action: mini.view.serverAction(type, s.action), payload: mini.view.serverPayload(type, s.action, s.detail) } : null; }) };
}
function miniReceipt(c) {
  const k = kitView(c), d = mini.C.question(k, LOOKS.q) ?? {}, r = mini.C.receipt(k, d); if (!(r.all || r.over || r.seq > 0 || c.wrongAnyway)) return null;
  return { outcome: r.all ? 'right' : r.over ? 'over' : 'wrong', reply: r.text, cooldown: r.all || r.over ? 0 : r.cool, rule: r.all ? 0 : r.rule };
}
function miniJudge(c) {
  const k = kitView(c); let j = { stop: 1, kind: null, seq: 0, result: '', bad: [], done: null }, st = { stop: 1, run: { enabled: true, judges: {} } }; j.kind = mini.C.question(k, LOOKS.q, st).kind; j.done = { match: { pairs: [] }, sorting: { placement: {}, cats: {} }, order: { order: [] }, spell: { text: '' } }[j.kind];
  return c.steps.map((p, n) => {
    const d = mini.C.question(k, LOOKS.q, st), s = mini.C.submit(d, forMini(p, d)), payload = s ? s.payload : { cat: p.bin, rows: p.rows, in: p.inside }, v = mini.R.JUDGE[j.kind](c.answer, j.done, payload);
    // rules.js 自己记着做完了哪几类（cats），服务器下发前会去掉
    j = JSON.parse(JSON.stringify({ ...j, seq: j.seq + 1, bad: v.bad, result: v.bad.length ? 'wrong' : v.solved ? 'solved' : 'step' })); const { cats, ...done } = j.done, sent = { ...j, done }; st = { stop: 1, run: { enabled: true, judges: { 1: sent } } };
    const d2 = mini.C.question(k, LOOKS.q, st), r = mini.C.receipt(k, d2, st), f = mini.C.finish(d2, sent);
    return { payload, accepted: !!s, judge: JSON.parse(JSON.stringify(sent)), seq: r.seq, outcome: r.all ? 'right' : r.ok ? 'step' : 'wrong', wrong: r.wrong, done: j.kind === 'spell' ? d2.done.picks : j.kind === 'match' ? d2.done.pairs : j.kind === 'order' ? d2.done.order : d2.done.placement, final: f ? { action: mini.view.serverAction(k.type, f.action), payload: mini.view.serverPayload(k.type, f.action, f.detail) } : null };
  });
}
if (write || mini) {
  if (!mini) { console.error('--write 要有 --chengyin'); process.exit(2); }
  const S = await import('./cases.src.mjs'), fresh = JSON.parse(JSON.stringify({ made: 'node check.mjs --write', kits: S.kits.map(c => ({ ...c, want: miniKit(c) })), receipts: S.receipts.map(c => ({ ...c, want: miniReceipt(c) })), judges: S.judges.map(c => ({ ...c, want: miniJudge(c) })), payloads: S.payloads }));
  const { prints, ...rest } = cases ?? {}; if (!write && !same(rest, fresh)) { say(false, 'cases.json 和小程序现在的代码不一样', '第七节：小程序现在的题以 feature/dice-gemini-1227-sync 为准', '重跑 --write'); }
  if (write) {
    cases = { ...fresh, prints: Object.fromEntries(WATCH.map(f => [f, print(f)])) }; fs.writeFileSync(casesFile, JSON.stringify(cases) + '\n');
    const at = path.join(logic, 'Tests/SRQuestionsTests/AcceptState'); fs.mkdirSync(at, { recursive: true });
    const { prints: _, made: __, ...mine } = cases; fs.writeFileSync(path.join(at, 'AcceptStateCases.swift'), `// 由 CheinUI/Checks/questions/node/AcceptState/check.mjs --write 生成，不手改。和同目录的 cases.json 是同一份。\nenum AcceptStateCases {\n    static let json = #"""\n${JSON.stringify(mine)}\n"""#\n}\n`);
  }
}
if (!cases) { console.error('没有 cases.json'); process.exit(2); }

head('照抄的 JS 还对得上 Swift 吗');
{ const stale = WATCH.filter(f => print(f) !== cases.prints[f]); if (stale.length) say(null, 'port.mjs 跟得上源文件', '第四节：node 和 Swift 同一份规则', '改过：' + stale.join('、') + '。照着改 port.mjs，再 --write'); else say(true, 'port.mjs 跟得上源文件', '第四节：node 和 Swift 同一份规则', WATCH.length + ' 个文件的指纹'); old = stale; }

// ---------- 流程 ----------
const it = (t, p) => t.map((text, i) => ({ id: p + (i + 1), text }));
const Q = {
  choice: { kind: 'choice', items: it('甲乙丙'.split(''), 'o') }, multi: { kind: 'choice', items: it('甲乙丙'.split(''), 'o') }, image: { kind: 'image', items: it('甲乙丙'.split(''), 'o') }, spell: { kind: 'spell', slots: ['振', '威', '', '', '第'].map((c, index) => ({ index, kind: c ? 'PREFILLED' : 'BLANK', char: c })), pool: ['将', '军', '酱', '浆'] },
  order: { kind: 'order', items: it('甲乙丙丁'.split(''), 's'), word: null }, match: { kind: 'match', left: it('甲乙'.split(''), 'l'), right: it('甲乙丙'.split(''), 'r') }, sorting: { kind: 'sorting', bins: it('甲乙丙'.split(''), 'b'), items: it('甲乙丙'.split(''), 'i') }, story: { kind: 'story', step: { id: 's1', title: '', text: '第一段', options: it('甲乙'.split(''), 'o'), terminal: false } },
};
/** 每种题：第一次交的、不一样的第二次、一路做对要交的几次（逐项判的连同服务器的 judge） */
const PLAN = {
  multi: { a: { t: 'picks', ids: ['o1', 'o3'] }, b: { t: 'picks', ids: ['o2'] } },
  choice: { a: { t: 'pick', index: 0, id: 'o1' }, b: { t: 'pick', index: 1, id: 'o2' } }, image: { a: { t: 'pick', index: 2, id: 'o3' }, b: { t: 'pick', index: 0, id: 'o1' } },
  spell: { a: { t: 'slots', map: { 2: '酱', 3: '军' } }, b: { t: 'slots', map: { 2: '将', 3: '军' } }, bad: [2], ids: ['2'], done: { text: '振威将军第' }, final: { t: 'slots', map: { 2: '将', 3: '军' } }, empty: { text: '' } },
  order: { a: { t: 'order', ids: ['s2', 's1', 's3', 's4'] }, b: { t: 'order', ids: ['s1', 's2', 's3', 's4'] }, bad: ['s1', 's3'], ids: ['s1', 's3'], done: { order: ['s1', 's2', 's3', 's4'] }, final: { t: 'order', ids: ['s1', 's2', 's3', 's4'] }, empty: { order: [] } },
  match: { a: { t: 'pairs', list: [['l1', 'r2']] }, b: { t: 'pairs', list: [['l1', 'r1']] }, bad: ['l1', 'r2'], ids: ['l1', 'r2'], half: { pairs: [['l1', 'r1']] }, c: { t: 'pairs', list: [['l2', 'r2']] }, done: { pairs: [['l1', 'r1'], ['l2', 'r2']] }, final: { t: 'pairs', list: [['l1', 'r1'], ['l2', 'r2']] }, empty: { pairs: [] } },
  sorting: { a: { t: 'round', bin: 'b1', rows: ['i1', 'i2', 'i3'], inside: ['i2'] }, b: { t: 'round', bin: 'b1', rows: ['i1', 'i2', 'i3'], inside: ['i1'] }, bad: ['i1'], ids: ['i1'], half: { placement: { i1: 'b1' } }, c: { t: 'round', bin: 'b2', rows: ['i2', 'i3'], inside: ['i2'] }, done: { placement: { i1: 'b1', i2: 'b2', i3: 'b3' } }, final: { t: 'placement', map: { i1: 'b1', i2: 'b2', i3: 'b3' } }, empty: { placement: {} } },
  story: { a: { t: 'branch', index: 0, id: 'o1' }, b: { t: 'branch', index: 1, id: 'o2' } },
};
const NAME = { choice: '选择', multi: '多选', image: '选图', spell: '选字', order: '排序', match: '连线', sorting: '分类', story: '剧情' }, KINDS = Object.keys(NAME), STEP = A.STEPWISE;
const q = k => ({ id: '3', title: '题', ...(k === 'multi' ? { isMulti: true } : {}), body: JSON.parse(JSON.stringify(Q[k])) }), jd = (k, seq, result, done, bad = []) => ({ stop: 3, kind: k, seq, result, bad, done });
/** 服务器说错、说对：逐项判的走 judge，别的走现有接口的回执 */
const no = (k, body, seq, x = {}) => (STEP.includes(k) ? { ...A.judgeVerdict(jd(k, seq, 'wrong', PLAN[k].empty, PLAN[k].bad), body), ...x } : V('wrong', { reply: '不对', ...x })), yes = (k, body, seq) => (k === 'story' ? V('ended', { reply: '完' }) : STEP.includes(k) ? A.judgeVerdict(jd(k, seq, 'solved', PLAN[k].done), body) : V('right', { reply: '对' }));
const live = (k, x) => { const s = new A.Session(q(k), x); s.entered(); return s; }, shell = (k, x) => { const s = new A.Shell(q(k), x); s.entered(); return s; };
class Bad extends Error {} const ok = (c, m) => { if (!c) throw new Bad(m); }, eq = (a, b, m) => ok(same(a, b), `${m}：${JSON.stringify(a)}，该是 ${JSON.stringify(b)}`);
function each(name, rule, f, kinds = KINDS) { const bad = []; for (const k of kinds) try { f(k, PLAN[k]); } catch (e) { if (!(e instanceof Bad)) throw e; bad.push(NAME[k] + '：' + e.message); } say(!bad.length, name + '（' + kinds.map(k => NAME[k]).join('、') + '）', rule, bad.length > 1 && new Set(bad.map(b => b.slice(b.indexOf('：')))).size === 1 ? '都是' + bad[0].slice(bad[0].indexOf('：')) : bad.join('；')); }

head('七种题的流程（照抄的 QZSession、QZShell）');
const G3 = '第三节：', R6 = '第六节第 1 条：';
each('进场时不能交，进完能交', R6 + '选', (k, p) => { const s = new A.Session(q(k)); ok(!s.submit(p.a, 0, 'x'), '进场就收了'); s.entered(); ok(s.submit(p.a, 0, 'a'), '进完还不收'); });
each('交上去等着，不能再交一份', R6 + '交、等、连点', (k, p) => { const s = live(k), r = s.submit(p.a, 0, 'a'); eq(r.payload, p.a, '交的不是摆的那份'); eq(r.seq, STEP.includes(k) ? 0 : null, '第几次'); eq(s.phase, 'sending', '交了以后'); for (const n of [1, 2, 3]) ok(!s.submit(n % 2 ? p.a : p.b, 0, 'a' + n), '连点收了第二份'); });
each('错了：说错在哪，摆的还能改，不算过', R6 + '错；合同第 9 节 bad', (k, p) => { const s = live(k); s.submit(p.a, 0, 'a'); ok(s.receive(no(k, s.body, 1), 'a', 0), '没收回执'); eq([s.phase, s.misses, s.firstTry, s.canContinue], ['wrong', 1, false, false], '错了以后'); if (p.ids) eq(s.verdict.wrongIDs, p.ids, '错在哪'); else eq(s.verdict.wrongIDs, null, '服务器没说却有错处'); }, KINDS.filter(k => k !== 'story'));
each('错了一动手就能再答，再对', R6 + '再来；第三节 .touched', (k, p) => { const s = live(k); s.submit(p.a, 0, 'a'); s.receive(no(k, s.body, 1), 'a', 0); s.touched(); eq(s.phase, 'playing', '动手以后'); const r = s.submit(p.b, 0, 'b'); ok(r, '再交不收'); eq(r.seq, STEP.includes(k) ? 1 : null, '第几次'); }, KINDS.filter(k => k !== 'story'));
each('对了：不能再交；逐项判的等整份交成才能继续', R6 + '对；合同第 9 节 solved 以后', (k, p) => {
  const s = live(k); let n = 0; if (p.half) { s.submit(p.b, 0, 'h'); s.receive(A.judgeVerdict(jd(k, ++n, 'step', p.half), s.body), 'h', 0); eq(s.phase, 'playing', '对了一步'); ok(!s.submit(p.b, 0, 'h2'), '认下的又收了一遍'); }
  s.submit(p.c ?? p.b, 0, 'z'); s.receive(yes(k, s.body, ++n), 'z', 0); ok(s.isOver, '对了没收尾'); ok(!s.submit(p.a, 9, 'zz'), '过了还收'); if (!STEP.includes(k)) return ok(s.canContinue && !s.final, '不能继续');
  ok(!s.canContinue, '整份没交成就能继续'); eq([s.final.payload, s.final.seq], [p.final, null], '补交的整份'); s.finalAccepted('别的'); ok(!s.canContinue, '别人的回执也认'); s.finalAccepted(s.final.id, '话'); ok(s.canContinue && s.verdict.reply === '话', '交成了还不能继续');
});
each('没送到：答案留着，同一个编号重交，不算错', R6 + '没送到重交；第三节 .unsent', (k, p) => { const s = live(k), r = s.submit(p.a, 0, 'a'), was = JSON.stringify(r); s.offline('a'); eq(s.phase, 'unsent', '断网以后'); ok(!s.submit(p.b, 0, 'b'), '没送到时另交了一份'); s.offline('a'); eq(JSON.stringify(s.resend()), was, '重交的变了'); ok(!s.resend(), '重交连点发了两次'); eq(s.misses, 0, '断网算了错'); });
each('来晚的回执：没送到以后才来，照样认', R6 + '来晚的回执', (k, p) => { const s = live(k); s.submit(p.b, 0, 'a'); s.offline('a'); ok(s.receive(yes(k, s.body, 1), 'a', 5), '没认'); ok(s.isOver && s.firstTry, '没收尾'); });
each('别的一次的、重复的回执都不理', R6 + '重复的回执', (k, p) => { const s = live(k); s.submit(p.a, 0, 'a'); ok(!s.receive(yes(k, s.body, 1), '别的', 0), '认了别的一次的'); const v = k === 'story' ? V('next', { step: { ...Q.story.step, id: 's2' } }) : no(k, s.body, 1); s.receive(v, 'a', 0); const m = s.misses, p0 = s.phase; ok(!s.receive(v, 'a', 0) && !s.receive(yes(k, s.body, 1), 'a', 0), '同一张认了两次'); eq([s.misses, s.phase], [m, p0], '重复的改了状态'); s.offline('a'); s.refused('a'); eq(s.phase, p0, '旧编号的断网改了状态'); });
each('冷却里不收，到点收', R6 + '冷却', (k, p) => { const s = live(k); s.submit(p.a, 10, 'a'); s.receive(no(k, s.body, 1, { cooldown: 5 }), 'a', 10); s.touched(); ok(!s.submit(p.b, 14.9, 'b'), '冷却里收了'); eq(s.phase, 'playing', '冷却里交'); ok(s.submit(p.b, 15, 'b'), '到点不收'); }, KINDS.filter(k => k !== 'story'));
each('服务器明确没收：放开、不算错、到时候能交', R6 + '服务器明确没收', (k, p) => { for (const off of [false, true]) { const s = live(k); s.submit(p.a, 0, 'a'); if (off) s.offline('a'); s.refused('别的'); ok(s.pending, '别的编号也放开了'); s.refused('a', 5); eq([s.phase, s.misses, s.firstTry, s.pending], ['playing', 0, true, null], '没收以后'); ok(!s.submit(p.a, 4, 'b') && s.submit(p.a, 5, 'b'), '到点不对'); } });
each('别的题的作答、编号对不上的，不发出去', G3 + '题型不符不交', (k, p) => { for (const o of KINDS) if (o !== k && !(['choice', 'image'].includes(k) && ['choice', 'image'].includes(o))) ok(!live(k).submit(PLAN[o].a, 0, 'x'), '收了' + NAME[o]); });
each('杀掉重进：没送到的摆回来，同一个编号', R6 + '杀掉重进', (k, p) => { const s = shell(k), [, [, r]] = s.submit(p.a, 0, 'a'), t = new A.Shell(q(k), { saved: JSON.parse(JSON.stringify(s.box)) }); eq([t.s.phase, t.s.pending.id, t.s.pending.payload, t.isRestored], ['unsent', 'a', p.a, true], '重进以后'); eq(t.resend()[0][1].id, r.id, '重交的编号'); ok(new A.Shell(q(k), { saved: { ...s.box, scope: '别的局' } }).s.phase === 'entering', '别的局的也摆出来了'); });
each('杀掉重进：服务器其实判过了，不再重交', R6 + '杀掉重进；合同第 9 节 seq', (k, p) => { const s = shell(k); s.submit(p.a, 0, 'a'); const t = new A.Shell(q(k), { saved: s.box, judge: jd(k, 1, 'wrong', p.empty, p.bad) }); eq(t.s.phase, 'entering', '又摆成没送到'); t.entered(); eq(t.s.seq, 1, '接着第几次'); ok(!t.s.firstTry, '以前错过没记住'); }, STEP);
each('杀掉重进：做到一半接着做，对了的还在', R6 + '杀掉重进；第三节 question.confirmed', (k, p) => { const t = new A.Shell(q(k), { judge: jd(k, 1, 'step', p.half) }); t.entered(); eq(t.s.question.confirmed, A.confirmedOf(jd(k, 1, 'step', p.half), Q[k]), '认下的'); ok(!t.s.submit(p.b, 0, 'x') && t.s.submit(p.c, 0, 'x')?.seq === 1, '接着做不对'); }, ['match', 'sorting']);
each('杀掉重进：全对了、整份没交，打开就补交', '合同第 9 节 solved 以后', (k, p) => { const t = new A.Shell(q(k), { judge: jd(k, 1, 'solved', p.done) }); ok(!t.canContinue, '没补交就能继续'); const [[save, record], [send, f]] = t.opened(); eq([save, send, record.requestID], ['save', 'send', f.id], '先存再交'); eq(f.payload, p.final, '补交的'); t.receive({ offline: true }, f.id, 0); eq(t.finalState, 'unsent', '断网'); eq(t.resend()[1][1].id, f.id, '补交编号'); t.receive({ verdict: V('right', { reply: '话' }) }, f.id, 0); ok(t.canContinue, '补交成了不能继续'); }, STEP);
each('重进时，错过又做对一步的，不能算一次答对', 'RULES 逐项判「答错次数 +1，这一站就不算一次答对」；小程序 machine.js slips()', (k, p) => { const half = p.half ? 'step' : 'solved', t = new A.Shell(q(k), { judge: jd(k, 2, half, p.half ?? p.done) }); ok(!t.s.firstTry, 'judge.seq=2 而认下的只有 1 步，firstTry 还是 true，会多给一颗星'); ok(new A.Shell(q(k), { judge: jd(k, 1, half, p.half ?? p.done) }).s.firstTry, '一路没错的也算成错过'); }, STEP);
each('次数用完、没做对：不能给星、不能演成一次答对', '第三节「对错由服务器定」；小程序 machine.js read() over 不叫 good', (k, p) => { const s = shell(k); s.submit(p.a, 0, 'a'); s.receive({ verdict: V('ended', { reply: '用完了' }) }, 'a', 0); const fx = s.settle().map(x => x[0]); ok(s.isLost && s.stage === 'reading', '没停到回应上'); eq(fx, [], '星和宠物都不该来'); eq(s.closing, '用完了', '回应'); }, KINDS.filter(k => k !== 'story'));
each('剧情多段：一段接一段，上一段的不能再交，走到头收尾', R6 + '剧情多段', () => { const s = shell('story'), n = i => ({ id: 's' + i, title: '', text: '第' + i, options: [{ id: 'x' + i, text: '走' }, { id: 'y' + i, text: '停' }], terminal: false }); s.submit(PLAN.story.a, 0, 'a'); s.receive({ verdict: V('next', { step: n(2) }) }, 'a', 0); eq([s.s.phase, s.s.body.step.id], ['playing', 's2'], '第二段'); ok(!s.s.submit(PLAN.story.a, 0, 'b'), '上一段的还收'); s.submit({ t: 'branch', index: 1, id: 'y2' }, 0, 'c'); s.receive({ verdict: V('next', { step: { ...n(3), options: [], terminal: true } }) }, 'c', 0); eq(s.s.phase, 'ended', '走到头'); eq(s.path, [{ stepID: 's1', option: 'o1' }, { stepID: 's2', option: 'y2' }], '选了什么'); s.settle(); ok(s.canContinue, '不能继续'); }, ['story']);
each('剧情杀掉重进：走到第二段了，第一段那份算送到了', R6 + '剧情多段、杀掉重进', () => { const s = shell('story'); s.submit(PLAN.story.a, 0, 'a'); const two = { ...q('story'), body: { kind: 'story', step: { ...Q.story.step, id: 's2' } } }, t = new A.Shell(two, { saved: s.box }); eq(t.s.phase, 'entering', '又摆成没送到'); eq(A.standing(s.box, two, '局'), 'delivered', '算什么'); }, ['story']);
each('剧情走到头：最后一段只写一次', '任务书 a5-12 第六节第 3 条', () => {
  const last = V('next', { step: { id: 's9', title: '天亮了', text: '灯又亮了。', options: [], terminal: true } }), run = v => { const s = shell('story'); s.submit(PLAN.story.a, 0, 'a'); s.receive({ verdict: v }, 'a', 0); return s; };
  let s = run(last); eq([s.isEndingWritten, s.closing], [true, ''], '画面写了，外壳不写'); s = run({ ...last, reply: '楼下没有人。' }); eq([s.isEndingWritten, s.closing], [false, '楼下没有人。'], '有回应就写回应');
  s = run(last); s.overdue(); eq(s.closing, '天亮了\n灯又亮了。', '画面卡住，外壳接着写'); const saved = shell('story'); saved.submit(PLAN.story.a, 0, 'a'); const t = new A.Shell(q('story'), { saved: saved.box }); t.resend(); t.receive({ verdict: last }, 'a', 0); eq([t.stage, t.closing], ['reading', '天亮了\n灯又亮了。'], '找回来的那份由外壳写');
}, ['story']);
each('答错的话写在哪：竹简写在竹片里，剧情交给画面，别的写在题面底下', '任务书 a5-12 第六节第 2、8 条', (k, p) => { const s = shell(k); s.submit(p.a, 0, 'a'); if (k === 'story') { s.receive({ verdict: V('next', { step: { ...Q.story.step, id: 's2' }, reply: '门开了。' }) }, 'a', 0); return eq([s.feedback, s.storyHint], ['', '门开了。'], '剧情'); } s.receive({ verdict: no(k, s.s.body, 1, { reply: '不对' }) }, 'a', 0); eq([s.feedback, s.storyHint], [k === 'choice' ? '' : '不对', ''], '题面底下'); });
each('大词跟着整份的回执来，成品上也有', '任务书 a5-12 第六节第 4 条', (k, p) => { const s = shell(k); s.submit(p.b, 0, 'a'); s.receive({ verdict: yes(k, s.s.body, 1) }, 'a', 0); s.receive({ verdict: V('right', { reply: '话', word: '平安' }) }, s.s.final.id, 0); eq([s.s.body.word, s.answered.body.word, s.s.verdict.word], ['平安', '平安', '平安'], '大词'); }, ['order']);
each('分类空的一轮也算做完了', 'Shared/QuestionJudge.swift 的 rounds：服务器给了 done.rounds 就用它', (k, p) => { const t = done => A.judgeVerdict(jd(k, 2, 'step', done), Q[k]).rounds; eq([t({ placement: { i1: 'b1' }, rounds: 2 }), t({ placement: { i1: 'b1' } }), t({ rounds: 9, placement: {} })], [2, 1, 3], '做完几轮'); eq(A.slips(jd(k, 2, 'step', { placement: { i1: 'b1' }, rounds: 2 }), Q[k]), 0, '空的一轮算成了错过'); }, ['sorting']);
each('残字少一样、有不是数的就当没有', 'Shared/QuestionKit.swift 的 stub()', () => { const fine = { box: [0, -800, 900, 100], o: [.1, 0], d: [[0, 0, 10, 0, 10, 10]] }; ok(A.stubOf(fine), '好的没收'); for (const x of [{ box: [0, 0, 0] }, { box: [9, 0, 0, 9] }, { o: [.6, 0] }, { o: null }, { d: [[0, 0, 1, 1]] }, { d: [[0, 0, 1, 1, 'x', 2]] }]) ok(!A.stubOf({ ...fine, ...x }), '坏的收了 ' + JSON.stringify(x)); }, ['spell']);
each('.next 只该改剧情题的题面', 'Shared/QuestionSession.swift 的 receive()', (k, p) => { const s = live(k); s.submit(p.a, 0, 'a'); s.receive(V('next', { step: Q.story.step }), 'a', 0); eq(s.body.kind, Q[k].kind, '题面被换成了'); }, KINDS.filter(k => k !== 'story'));

head('提交的数据和小程序六个组件');
for (const c of cases.payloads) {
  const name = `${NAME[c.kind]}${c.note ? '（' + c.note + '）' : ''} = ${c.at}`, mine = c.typed ? { mode: 'type', input: A.text(c.app.map, [0, 1].map(index => ({ index, char: '' }))) } : A.payloadJSON(c.app);
  say(same(mine, c.detail), name, '第六节第 2 条', same(mine, c.detail) ? JSON.stringify(mine) : `App ${JSON.stringify(mine)}，小程序 ${JSON.stringify(c.detail)}`);
}
{ // port 里的字段名和 Swift 源码里写的是不是一样
  const s = fs.readFileSync(path.join(src, 'Shared/QuestionContracts.swift'), 'utf8'), want = ['["mode": "pick", "index": index, "optionId": id]', '["mode": "pick", "optionIds": ids]', '["slots":', '["order": ids]', '["pairs":', '["placement": map]', '["cat": bin, "rows": rows, "in": inside]', '["index": index, "optionId": id]'], miss = want.filter(w => !s.includes(w));
  say(!miss.length, 'Swift 源码里的字段名就是上面这些', '第六节第 2 条', miss.length ? 'QuestionContracts.swift 找不到 ' + miss.join(' ') : 'QuestionContracts.swift 的 json');
}
if (mini) {
  try { const out = execFileSync('node', [path.join(mini.room, 'chengyinhub-xcx/tests/playrun/m5-0/payload.test.js')], { encoding: 'utf8' }), got = out.split('\n').filter(l => l.startsWith('✓')).map(l => JSON.parse(l.slice(l.indexOf('{'))).detail), miss = cases.payloads.filter(c => c.kind !== 'multi' && !got.some(g => same(g, c.detail))); say(!miss.length, '真的点小程序六个组件，抛出来的和固定样本一样', '第六节第 2 条', miss.length ? miss.map(c => c.at).join('、') : got.length + ' 份'); }
  catch (e) { say(false, '真的点小程序六个组件', '第六节第 2 条', String(e.stderr || e.message).split('\n')[0]); }
} else say(null, '真的点小程序六个组件', '第六节第 2 条', '没有 chengyin，加 --chengyin <目录>');

head('转换层 QZKit 和小程序 contract.js');
const R7 = '第七节：contract.js 的考题逐条对', faceOf = (b, t) => (t ? { items: b.items.map(o => [o.id, o.text]), table: { columns: t.columns, rows: t.rows, rules: t.rules } } : b.kind === 'spell' ? { slots: b.slots.map(s => [s.index, s.kind, s.char]), pool: b.pool } : b.kind === 'story' ? { step: b.step.id, text: b.step.text, options: b.step.options.map(o => [o.id, o.text]) } : b.kind === 'match' ? { left: b.left.map(o => [o.id, o.text]), right: b.right.map(o => [o.id, o.text]) } : b.kind === 'sorting' ? { bins: b.bins.map(o => [o.id, o.text]), items: b.items.map(o => [o.id, o.text]) } : { items: b.items.map(o => [o.id, o.text]) });
const known = (bad, c) => (bad.length && c.diff ? [true, '有意不同：' + c.diff] : bad.length ? [false, bad.join('；')] : c.diff ? [false, '写着不同，其实一样了，去掉 diff'] : [true, '']);
for (const c of cases.kits) {
  const k = A.kitOf(c.kit, c.config, { title: c.title }), w = c.want, bad = [];
  if (c.ended) { if (!(k?.passed?.o === 'ended')) bad.push('走到头没认出来'); } else if ((k?.question.body.kind ?? null) !== w.kind) bad.push(`App ${k?.question.body.kind ?? '不接'}，小程序 ${w.kind ?? '不接'}`);
  else if (k) {
    if (k.question.title !== w.title) bad.push(`题面 App「${k.question.title}」，小程序「${w.title}」`); if (!same(faceOf(k.question.body, k.question.table), w.face)) bad.push('题面里的条目不一样 ' + JSON.stringify(faceOf(k.question.body, k.question.table)) + ' / ' + JSON.stringify(w.face));
    (c.ask ?? []).forEach((p, i) => { const mine = A.wholeOf(k, p); if (!same(mine, w.writes[i])) bad.push(`交 ${JSON.stringify(p)}：App ${JSON.stringify(mine)}，小程序 ${JSON.stringify(w.writes[i])}`); });
  }
  if (c.todo) { say(bad.length ? null : false, c.name, R7 + '；' + c.from, bad.length ? `App 还没做：${c.todo}` : '已经一样了，去掉 todo'); continue; }
  say(known(bad, c)[0], c.name, R7 + '；' + c.from, known(bad, c)[1]);
}
for (const c of cases.receipts) {
  const v = A.verdictOf(c.config), mine = v && { outcome: v.o === 'ended' ? 'over' : v.o, reply: v.reply, cooldown: v.o === 'wrong' ? v.cooldown : 0, rule: v.rule }, bad = same(mine, c.want) ? [] : [`App ${JSON.stringify(mine)}，小程序 ${JSON.stringify(c.want)}`];
  say(known(bad, c)[0], '回执：' + c.name, R7 + '；contract.js receipt', known(bad, c)[1]);
}
for (const c of cases.judges) {
  const k = A.kitOf(c.kit, c.config), s = new A.Session(k.question), bad = [], notes = []; s.entered();
  c.steps.forEach((p, i) => {
    const w = c.want[i], r = s.submit(p, 0, 'j' + i), at = `第 ${i + 1} 步`; if (!r) return bad.push(at + ' App 不收'); if (r.seq !== i) bad.push(at + ' 次数是 ' + r.seq);
    if (!same(A.checkOf(p, s.body), w.payload)) bad.push(`${at} 交的 ${JSON.stringify(A.checkOf(p, s.body))}，小程序 ${JSON.stringify(w.payload)}`);
    if (!w.accepted) notes.push(`${at} 小程序自己不肯交（contract.js perm() 把空表当没做完），服务器收`);
    const v = A.judgeVerdict(w.judge, s.body); if (v.o !== w.outcome) bad.push(`${at} App ${v.o}，小程序 ${w.outcome}`);
    // 连线：小程序只留左边那个，App 两个都带着，第一个要一样
    if (v.o === 'wrong' && !same(s.body.kind === 'match' ? v.wrongIDs.slice(0, 1) : v.wrongIDs, w.wrong)) bad.push(`${at} 错处 App ${JSON.stringify(v.wrongIDs)}，小程序 ${JSON.stringify(w.wrong)}`);
    s.receive(v, 'j' + i, 0); s.touched(); const f = w.final && A.wholeOf(k, s.final?.payload ?? { t: '' }); if (w.final && !same(f, w.final)) bad.push(`${at} 整份 App ${JSON.stringify(f)}，小程序 ${JSON.stringify(w.final)}`);
  });
  say(!bad.length, '逐项判：' + c.name, R7 + '；' + c.from, [...bad, ...notes].join('；'));
}
console.log(`\n小计\t过 ${tally.过}\t不过 ${tally.不过}\t未到 ${tally.未到}`); process.exitCode = tally.不过 ? 1 : 0;
