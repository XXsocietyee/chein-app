// 普通主题一步一判。
//   node check.mjs [--chengyin <目录>]   考题逐条走一遍；目录里有 origin/feature/dice-gemini-1227-sync 就起真的假服务器，四种题从头走到尾
//   加 --write                           重新生成 cases.json 和 XCTest 里的常量
// 走的是 port.mjs（照 Swift 抄的 JS），不是 Swift：Swift 要另跑 XCTest。
import fs from 'node:fs'; import os from 'node:os'; import path from 'node:path'; import http from 'node:http'; import crypto from 'node:crypto'; import { createRequire } from 'node:module'; import { execFileSync } from 'node:child_process'; import { fileURLToPath } from 'node:url';
import * as A from '../AcceptState/port.mjs'; import * as S from './port.mjs'; import * as src from './cases.src.mjs';
const here = path.dirname(fileURLToPath(import.meta.url)), ui = path.resolve(here, '../../../..'), logic = path.join(ui, 'Sources/L22StoryRun/StoryRunLogic'), arg = n => { const i = process.argv.indexOf(n); return i < 0 ? null : process.argv[i + 1]; };
let good = 0, bad = 0; const say = (ok, name, why = '') => { ok ? good++ : bad++; console.log(`${ok ? '过' : '不过'}\t${name}${why ? '\t' + why : ''}`); }, same = A.same, N = src.NODE, file = path.join(here, 'cases.json');
const WATCH = ['Step/StepReply.swift', 'Step/StepRun.swift', 'Shared/QuestionJudge.swift', 'Shared/QuestionKit.swift', 'Shared/QuestionSession.swift'], prints = Object.fromEntries(WATCH.map(f => [f, crypto.createHash('sha256').update(fs.readFileSync(path.join(logic, 'Sources/SRQuestions', f))).digest('hex').slice(0, 16)]));
const fresh = JSON.parse(JSON.stringify({ node: N, kits: src.KITS, scenarios: src.scenarios, titles: src.titles, lone: src.lone })), swift = `// 由 CheinUI/Checks/questions/node/Step/check.mjs --write 生成，不手改。和那边的 cases.json 是同一份。\nenum StepCases {\n    static let json = #"""\n${JSON.stringify(fresh)}\n"""#\n}\n`, swiftFile = path.join(logic, 'Tests/SRQuestionsTests/Step/StepCases.swift');
if (process.argv.includes('--write')) { fs.writeFileSync(file, JSON.stringify({ ...fresh, prints }) + '\n'); fs.mkdirSync(path.dirname(swiftFile), { recursive: true }); fs.writeFileSync(swiftFile, swift); }
const { prints: was, ...cases } = JSON.parse(fs.readFileSync(file, 'utf8')), stale = WATCH.filter(f => was[f] !== prints[f]);
say(!stale.length, 'port.mjs 跟得上源文件', stale.join('、')); say(same(cases, fresh) && fs.readFileSync(swiftFile, 'utf8') === swift, 'cases.json 和 XCTest 里的是同一份');

/** 只留有东西的字段，和考题的写法一样 */
const slim = v => { if (!v) return v; const o = {}; for (const [k, x] of Object.entries(v)) if (!(x == null || x === '' || (k === 'cooldown' && !x) || k === 'rounds' || k === 'step')) o[k] = x; if (v.step) o.step = v.step.id; return o; };
const show = s => (s?.done?.verdict ? { done: { verdict: slim(s.done.verdict) } } : s), kitOf = name => A.kitOf(cases.kits[name][0], cases.kits[name][1], { id: N }), reply = r => (!r ? null : r.offline ? S.OFFLINE : S.read(r.status, r.body));
for (const c of cases.scenarios) {
  const run = new S.Run(kitOf(c.kit), N, { isStarted: !!c.started }), wrong = [];
  c.moves.forEach((m, i) => {
    let got; if ('open' in m) { const o = run.open(reply(m.open)); got = { seq: o.judge?.seq ?? null, passed: o.passed?.o ?? null, missed: o.missedBefore, old: o.needsOldScreen, ...(o.question.body.word ? { word: o.question.body.word } : {}) }; }
    else if (m.ask) got = show(run.ask(m.ask)); else if (m.take) got = show(run.take(reply(m.take), m.take.id, m.take.now)); else if (m.again) got = run.again(); else got = run.takeAgain(reply(m.cleared), m.cleared.now);
    if (!same(got, m.want)) wrong.push(`第 ${i + 1} 步 ${JSON.stringify(got)}，该是 ${JSON.stringify(m.want)}`);
  });
  const end = { left: run.judge?.left ?? null, isDone: run.isDone, isStepwise: run.isStepwise, old: run.needsOldScreen }; for (const k in c.end ?? {}) if (end[k] !== c.end[k]) wrong.push(`最后 ${k}=${end[k]}，该是 ${c.end[k]}`);
  say(!wrong.length, c.name, wrong.join('；'));
}
for (const [x, want] of cases.titles) { const k = A.kitOf('hangman', { ...cases.kits.spell[1], title: undefined, ...x }, { fallbackTitle: '站点题干' }); say(x.title && x.prompt?.trim() ? k.question.title === x.title && k.question.lead === want : k.question.title === want, `选字的题目 ${JSON.stringify(x)}`, k.question.title); }
say(A.kitOf('branch', cases.lone)?.question.body.step.options.length === 1, '一段只有一个选项也接');

// ---------- 真的假服务器 ----------
const home = arg('--chengyin') ?? path.resolve(ui, '../../chengyin'), REF = process.env.CHENGYIN_REF ?? 'origin/feature/dice-gemini-1227-sync'; let room = null, server = null;
try {
  room = fs.mkdtempSync(path.join(os.tmpdir(), 'step-')); execFileSync('tar', ['x', '-C', room], { input: execFileSync('git', ['-C', home, 'archive', REF, 'contract/dice-run'], { stdio: 'pipe', maxBuffer: 1 << 28 }) });
  server = createRequire(path.join(room, 'x.js'))('./contract/dice-run/mock-server.js').server; await new Promise(r => server.listen(0, '127.0.0.1', r));
} catch (e) { console.log('未到\t起假服务器\t' + String(e.message).split('\n')[0]); server = null; }
if (server) {
  const port = server.address().port, log = [];
  const http1 = (method, name, form, user) => new Promise(ok => { const q = new URLSearchParams({ topicId: '0', ...form }), get = method === 'GET', r = http.request({ port, host: '127.0.0.1', method, path: '/api/play/check/run/' + name + (get ? '?' + q : ''), headers: { 'x-mock-user': encodeURIComponent(user), 'content-type': 'application/x-www-form-urlencoded' } }, s => { let b = ''; s.on('data', d => { b += d; }).on('end', () => ok({ status: s.statusCode, body: b })); }); r.on('error', () => ok(null)); r.end(get ? '' : q.toString()); });
  /** 假服务器在普通主题里不下发 words（合同写了有）：排序答对以后照合同的样子补上 */
  const wordy = (kind, r) => { const j = r && JSON.parse(r.body); if (kind !== 'order' || j?.data?.judges?.[N]?.result !== 'solved' || j.data.words) return r; j.data.words = [{ nodeId: N, text: '末班船' }]; line(kind, 'words 假服务器没有', '照合同补上'); return { ...r, body: JSON.stringify(j) }; };
  /** 现有的开题、整份交假服务器没有：照现有接口的样子回，对错拿服务器记着的那份比 */
  const line = (who, a, b) => { log.push(`${who}\t${a}\t→ ${b}`); };
  async function send(run, r, x, user, drop) {
    let s = run.ask(r), dropped = false;
    while (!s.done) {
      let got;
      if (s.start) { got = { status: 200, body: JSON.stringify({ code: 200, data: {} }) }; line(user, '开题（自己写的回应）', '200'); }
      else if (s.check) { const form = { nodeId: s.check[0], seq: s.check[1], payload: JSON.stringify(s.check[2]), ...x }; got = await http1('POST', 'check', form, user); line(user, `POST check seq=${form.seq} ${form.payload}`, got.body); got = wordy(user, got); if (drop && !dropped) { dropped = true; got = null; line(user, '回应丢在路上', '没送到'); } }
      else { const state = JSON.parse((await http1('GET', 'state', { nodeId: N }, user)).body).data.judges[N]; const okay = state.result === 'solved'; got = { status: 200, body: JSON.stringify({ code: 200, data: { passed: okay, solved: okay, attempts: 1, feedback: '好。', lastFeedback: '好。' } }) }; line(user, `交整份（自己写的回应）${s.whole[0]} ${JSON.stringify(s.whole[1])}`, okay ? '对' : '错'); }
      s = run.take(got ? S.read(got.status, got.body) : S.OFFLINE, r.id, 0);
    }
    return s.done;
  }
  const state = async user => { let r = await http1('GET', 'state', { nodeId: N }, user); line(user, 'GET state', r.body); r = wordy(user, r); return S.read(r.status, r.body); };
  const p = (l, r) => ({ t: 'pairs', list: [[l, r]] }), o = s => ({ t: 'order', ids: [...s] }), z = s => ({ t: 'slots', map: Object.fromEntries([...s].map((c, i) => [i, c])) }), b = (bin, rows, inside) => ({ t: 'round', bin, rows: [...rows], inside: [...inside] });
  const WALK = { match: [p('a', '1'), p('b', '3'), p('b', '2'), p('c', '3'), p('d', '4')], sorting: [b('x', 'edcba', 'ad'), b('y', 'ecb', 'c'), b('y', 'ecb', 'be')], order: [o('cdab'), o('abcd')], spell: [z('等他来'), z('等她来')] }, WRONG = { match: ['b', '3'], sorting: ['e'], order: ['a'], spell: ['1'] };
  for (const kind of Object.keys(WALK)) {
    const errs = [], want = (ok, m) => { if (!ok) errs.push(m); }; let run = new S.Run(kitOf(kind), N), open = run.open(await state(kind)), s = new A.Session(open.question), n = 0, missed = 0, at = 0; want(!open.judge, '没判过却有'); s.entered();
    for (const payload of WALK[kind]) {
      const r = s.submit(payload, 0, 'q' + ++n); want(r, `第 ${n} 次不收`); if (!r) break; let res = await send(run, r, {}, kind, n === 1);
      if (res.offline) { s.offline(r.id); res = await send(run, s.resend(), {}, kind); }
      want(res.verdict, `第 ${n} 次没有回执 ${JSON.stringify(res)}`); if (!res.verdict) break; s.receive(res.verdict, r.id, 0); want(s.seq === n, `第 ${n} 次以后 seq=${s.seq}（丢了回应重发，被当成两次？）`);
      if (res.verdict.o === 'wrong') { missed++; want(same(res.verdict.wrongIDs, WRONG[kind]) || kind === 'match' && same(res.verdict.wrongIDs, ['b', '3']), '错处 ' + res.verdict.wrongIDs); if (kind === 'order') want(same(res.verdict.peek, { text: '末班船', at: { a: 0, b: 1, c: 2, d: 3 } }), '露字 ' + JSON.stringify(res.verdict.peek)); s.touched(); }
      if (++at === (kind === 'match' || kind === 'sorting' ? 3 : 1) && !s.isOver) { run = new S.Run(kitOf(kind), N); open = run.open(await state(kind)); s = new A.Session(open.question, { missedBefore: open.missedBefore }); s.restore(open.judge); s.entered(); line(kind, '杀掉重进', `seq=${s.seq} 以前错过=${!s.firstTry} 认下 ${JSON.stringify(s.question.confirmed)}`); want(s.seq === n && !s.firstTry, '重进没接上'); }
    }
    want(missed === 1, `错了 ${missed} 次`); want(s.isOver && !s.canContinue && !run.isDone, '全对以后不等整份');
    // 整份还没交就杀掉：再进来接着交
    run = new S.Run(kitOf(kind), N); open = run.open(await state(kind)); s = new A.Session(open.question, { missedBefore: open.missedBefore }); s.restore(open.judge, 'z'); want(s.final && !s.canContinue, '重进没带要补交的整份'); if (kind === 'order') want(open.question.body.word === '末班船', '大词没接回来');
    if (s.final) { const res = await send(run, s.final, {}, kind); want(res.verdict?.o === 'right', '整份 ' + JSON.stringify(res)); s.finalAccepted('z', res.verdict?.reply); }
    want(s.canContinue && run.isDone && !s.firstTry, '走不到头'); say(!errs.length, `假服务器：${kind} 从头走到尾（丢一次回应、错一次、中间重进、全对以后重进）`, errs.join('；'));
  }
  { const run = new S.Run(kitOf('match'), N, { isStarted: true }), u = '限一次', q = (id, payload, seq) => send(run, { id, payload, seq }, { limit: 1 }, u); const a = await q('1', p('a', '2'), 0), c = await q('2', p('a', '1'), 1); say(a.verdict?.o === 'wrong' && run.judge.left === 0 && c.verdict?.o === 'ended', '假服务器：次数用完'); }
  { const run = new S.Run(kitOf('match'), N, { isStarted: true }), u = '重来'; await send(run, { id: '1', payload: p('a', '1'), seq: 0 }, {}, u); await send(run, { id: '2', payload: p('b', '3'), seq: 1 }, {}, u); const go = async x => { const s = run.again(), form = { nodeId: N, seq: s.check[1], payload: JSON.stringify(s.check[2]), ...x }, r = await http1('POST', 'check', form, u); line(u, `POST check seq=${form.seq} ${form.payload}${x.wait ? ' wait=' + x.wait : ''}`, r.body); return run.takeAgain(S.read(r.status, r.body), 100); };
    const a = await go({ wait: 5 }), c = await go({}); say(a.refused >= 100 && c.cleared === 3, '假服务器：重新来过，冷却只拦它', `拦住 ${JSON.stringify(a)}，放行 ${JSON.stringify(c)}`); }
  if (process.argv.includes('--log')) console.log('\n' + log.join('\n')); server.close(); server.closeAllConnections?.();
}
if (room) fs.rmSync(room, { recursive: true, force: true });
console.log(`\n小计\t过 ${good}\t不过 ${bad}`); process.exitCode = bad ? 1 : 0;
