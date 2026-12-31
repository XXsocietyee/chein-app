// 考题原稿。回应照合同第 9 节和 mock-server.js 的样子写；期望值手写，不从 port 里倒出来。
// 一条 = 一道题从头走的几步：open 读 state、ask 画面交上来、take 回应到了、again / cleared 重新来过。want 是该得到的。
export const NODE = '9004';
const rows = s => [...s].map(id => ({ id, label: '条' + id }));
export const KITS = {
  match: ['match', { prompt: '谁的', left: rows('abcd'), right: rows('1234') }], sorting: ['classify', { prompt: '分一分', bins: rows('xyz'), items: rows('abcde') }], two: ['classify', { prompt: '分一分', bins: rows('xy'), items: rows('ab') }],
  order: ['sort', { prompt: '先后', items: rows('abcd') }], spell: ['hangman', { title: '□□□', inputMode: 'pool', pool: ['等', '她', '来', '他'], slots: [0, 1, 2].map(i => ({ i, kind: 'BLANK' })) }],
  choice: ['qa', { mode: 'PICK', title: '哪一个', options: rows('ab') }], story: ['branch', { currentStep: { id: 's1', body: '灯还亮着。', options: rows('ab') } }],
};
const pair = (l, r) => ({ t: 'pairs', list: [[l, r]] }), order = s => ({ t: 'order', ids: [...s] }), slots = s => ({ t: 'slots', map: Object.fromEntries([...s].map((c, i) => [i, c])) }), round = (bin, r, i) => ({ t: 'round', bin, rows: [...r], inside: [...i] });
const J = (kind, seq, result, done, x = {}) => ({ nodeId: NODE, kind, seq, result, bad: [], done, left: null, ...x });
const ok = data => ({ status: 200, body: { code: 200, msg: 'ok', data } }), judged = (j, x = {}) => ok({ v: 1, enabled: false, judges: { [NODE]: j }, ...x }), no = (errorCode, code = 409, data) => ({ status: 200, body: { code, msg: '不行', errorCode, ...(data ? { data } : {}) } });
const ask = (id, payload, seq, want) => ({ ask: { id, payload, ...(seq == null ? {} : { seq }) }, want }), take = (id, reply, want, now = 100) => ({ take: { id, now, ...reply }, want });
const START = { start: 1 }, check = (seq, payload) => ({ check: [NODE, seq, payload] }), whole = (action, payload) => ({ whole: [action, payload] }), done = r => ({ done: r }), verdict = (o, x = {}) => done({ verdict: { o, rule: 0, ...x } }), OFF = { offline: true }, off = done({ offline: 1 }), refused = t => done({ refused: t });
const started = ok({ sessionId: '1' }), open = (reply, want) => ({ open: reply, want }), fresh = { seq: null, passed: null, missed: false, old: false };
const PAIRS = [['a', '1'], ['b', '2'], ['c', '3'], ['d', '4']], all = whole('SUBMIT_MATCH', { pairs: PAIRS }), PL = { a: 'x', b: 'y', c: 'z', d: 'x', e: 'y' };
export const scenarios = [
  { name: '一局一题只开一次；一步对了接着做', kit: 'match', moves: [
    open(ok({ v: 1, enabled: false }), fresh), ask('1', pair('a', '1'), 0, START), take('1', started, check(0, { pair: ['a', '1'] })), take('1', judged(J('match', 1, 'step', { pairs: [['a', '1']] })), verdict('step', { seq: 1, confirmed: { t: 'pairs', list: [['a', '1']] } })),
    ask('2', pair('b', '3'), 1, check(1, { pair: ['b', '3'] })), take('2', judged(J('match', 2, 'wrong', { pairs: [['a', '1']] }, { bad: ['b', '3'], left: 2, text: '再看看。' })), verdict('wrong', { seq: 2, reply: '再看看。', wrongIDs: ['b', '3'], confirmed: { t: 'pairs', list: [['a', '1']] } })),
  ], end: { left: 2, isDone: false, isStepwise: true, old: false } },
  { name: '重发同一份：次数不变，服务器回同一份，只算一次', kit: 'match', started: true, moves: [
    ask('1', pair('a', '2'), 0, check(0, { pair: ['a', '2'] })), take('1', OFF, off), ask('1', pair('a', '2'), 0, check(0, { pair: ['a', '2'] })), take('1', judged(J('match', 1, 'wrong', { pairs: [] }, { bad: ['a', '2'] })), verdict('wrong', { seq: 1, wrongIDs: ['a', '2'] })), take('1', judged(J('match', 1, 'wrong', { pairs: [] }, { bad: ['a', '2'] })), null),
  ], end: { isDone: false } },
  { name: '来晚了的回应不认', kit: 'match', started: true, moves: [
    ask('1', pair('a', '1'), 0, check(0, { pair: ['a', '1'] })), take('0', judged(J('match', 1, 'step', { pairs: [['a', '1']] })), null), take('1', OFF, off), take('1', judged(J('match', 1, 'step', { pairs: [['a', '1']] })), null),
  ], end: { isDone: false } },
  { name: '没开起来：重新开一次再交，次数不变', kit: 'order', started: true, moves: [
    ask('1', order('abcd'), 0, check(0, { order: ['a', 'b', 'c', 'd'] })), take('1', no('DR_ORDER'), START), take('1', started, check(0, { order: ['a', 'b', 'c', 'd'] })), take('1', judged(J('order', 1, 'solved', { order: ['a', 'b', 'c', 'd'] }), { words: [{ nodeId: '7', text: '别的' }, { nodeId: NODE, text: '末班船' }] }), verdict('right', { seq: 1, word: '末班船', confirmed: order('abcd') })),
  ], end: { isDone: false } },
  { name: '没开起来：只重来一次', kit: 'order', moves: [ask('1', order('abcd'), 0, START), take('1', started, check(0, { order: ['a', 'b', 'c', 'd'] })), take('1', no('DR_ORDER'), START), take('1', started, check(0, { order: ['a', 'b', 'c', 'd'] })), take('1', no('DR_ORDER'), refused(0))] },
  { name: '开题就不行：不收，不是答错；下次再开', kit: 'spell', moves: [ask('1', slots('等她来'), 0, START), take('1', no('DR_ORDER'), refused(0)), ask('2', slots('等她来'), 0, START), take('2', OFF, off), ask('2', slots('等她来'), 0, START), take('2', started, check(0, { text: '等她来' }))] },
  { name: '冷却和限流：等一下再交，不算答错', kit: 'spell', started: true, moves: [
    ask('1', slots('等他来'), 0, check(0, { text: '等他来' })), take('1', no('DR_WAIT', 409, { wait: 5 }), refused(105)), ask('2', slots('等他来'), 0, check(0, { text: '等他来' })), take('2', { status: 429, body: {} }, refused(110)), ask('3', slots('等他来'), 0, check(0, { text: '等他来' })), take('3', { status: 200, body: { code: 429, msg: '太快了', data: { wait: 3 } } }, refused(103)),
    ask('4', slots('等他来'), 0, check(0, { text: '等他来' })), take('4', judged(J('spell', 1, 'wrong', { text: '' }, { bad: [1] })), verdict('wrong', { seq: 1, wrongIDs: ['1'] })),
  ] },
  { name: '次数用完：这题结束了，不是对', kit: 'match', started: true, moves: [
    ask('1', pair('a', '2'), 0, check(0, { pair: ['a', '2'] })), take('1', judged(J('match', 1, 'wrong', { pairs: [] }, { bad: ['a', '2'], left: 0, text: '他早走了。' })), verdict('wrong', { seq: 1, reply: '他早走了。', wrongIDs: ['a', '2'] })), ask('2', pair('a', '1'), 1, check(1, { pair: ['a', '1'] })), take('2', no('DR_ENDED'), verdict('ended', { reply: '他早走了。' })),
  ], end: { left: 0, isDone: false } },
  { name: '次数用完以后重进：一打开就是结束', kit: 'match', moves: [open(judged(J('match', 1, 'wrong', { pairs: [] }, { bad: ['a', '2'], left: 0, text: '他早走了。' })), { seq: 1, passed: 'ended', missed: true, old: false })] },
  { name: '不是我的、别的错：没收，不算错，不退回整份', kit: 'order', started: true, moves: ['DR_NOT_YOURS', 'DR_CONFLICT', 'DR_LOGIN', '别的'].flatMap((c, i) => [ask('n' + i, order('abcd'), 0, check(0, { order: ['a', 'b', 'c', 'd'] })), take('n' + i, { status: c === 'DR_NOT_YOURS' ? 404 : 200, body: no(c, 404).body }, refused(0))]), end: { isStepwise: true } },
  { name: '看不懂、服务器出错：不知道收没收到', kit: 'order', started: true, moves: [{ status: 502, body: '<html>' }, { status: 200, body: '<html>' }, ok({ v: 1, enabled: false })].flatMap((r, i) => [ask('n' + i, order('abcd'), 0, check(0, { order: ['a', 'b', 'c', 'd'] })), take('n' + i, r, off)]), end: { isStepwise: true } },
  ...[['404', { status: 404, body: '' }], ['DR_OFF', no('DR_OFF')], ['DR_BAD_REQUEST', no('DR_BAD_REQUEST', 400)]].map(([n, r]) => ({ name: '退回整份交：' + n, kit: 'order', started: true, moves: [
    ask('1', order('bacd'), 0, check(0, { order: ['b', 'a', 'c', 'd'] })), take('1', r, whole('SUBMIT_SORT', { order: ['b', 'a', 'c', 'd'] })), take('1', ok({ playKit: { sort: { attempts: 1, lastFeedback: '有一处接不上', mistakeCooldownSec: 5 } } }), verdict('wrong', { reply: '有一处接不上', cooldown: 5 })),
    ask('2', order('abcd'), 0, whole('SUBMIT_SORT', { order: ['a', 'b', 'c', 'd'] })), take('2', ok({ playKit: { sort: { attempts: 2, passed: true, lastFeedback: '好。' } }, words: [{ nodeId: NODE, text: '末班船' }] }), verdict('right', { reply: '好。', word: '末班船', confirmed: order('abcd') })), ask('2-all', order('abcd'), null, verdict('right', { reply: '好。', word: '末班船', confirmed: order('abcd') })),
  ], end: { isStepwise: false, isDone: true, old: false } })),
  { name: '老后端的连线：画面攒不出整份，换现有画面', kit: 'match', started: true, moves: [ask('1', pair('a', '1'), 0, check(0, { pair: ['a', '1'] })), take('1', { status: 404, body: '' }, refused(0))], end: { isStepwise: false, old: true } },
  { name: '老后端：开题时知道没有逐项接口，连线仍可整份提交', kit: 'match', moves: [open({ status: 404, body: '' }, fresh)], end: { isStepwise: false, old: false } },
  { name: '老后端：分类只有两类，一次就是整份', kit: 'two', started: true, moves: [open({ status: 404, body: '' }, fresh), ask('1', round('x', 'ab', 'a'), 0, whole('SUBMIT_CLASSIFY', { placement: { a: 'x', b: 'y' } })), take('1', ok({ classify: { passed: true, attempts: 1 } }), verdict('right', { confirmed: { t: 'placement', map: { a: 'x', b: 'y' } } }))], end: { isDone: true, old: false } },
  { name: '全对以后整份交，两次都成了才算完；内容用服务器的', kit: 'match', started: true, moves: [
    ask('1', pair('d', '4'), 3, check(3, { pair: ['d', '4'] })), take('1', judged(J('match', 4, 'solved', { pairs: PAIRS })), verdict('right', { seq: 4, confirmed: { t: 'pairs', list: PAIRS } })),
    ask('1-all', { t: 'pairs', list: [['a', '2'], ['b', '1'], ['c', '3'], ['d', '4']] }, null, all), take('1-all', OFF, off), ask('1-all', { t: 'pairs', list: PAIRS }, null, all), take('1-all', ok({ playKit: { match: { attempts: 1, passed: true, lastFeedback: '都对上了。' } } }), verdict('right', { reply: '都对上了。', confirmed: { t: 'pairs', list: PAIRS } })),
  ], end: { isDone: true } },
  { name: '整份交回「错」：照答错，不说成对', kit: 'spell', started: true, moves: [
    ask('1', slots('等她来'), 0, check(0, { text: '等她来' })), take('1', judged(J('spell', 1, 'solved', { text: '等她来' })), verdict('right', { seq: 1, confirmed: slots('等她来') })), ask('1-all', slots('等她来'), null, whole('SUBMIT_HANGMAN', { slots: { 0: '等', 1: '她', 2: '来' } })), take('1-all', ok({ playKit: { hangman: { solved: false, lastFeedback: '不是这几个字。' } } }), verdict('wrong', { reply: '不是这几个字。' })),
  ], end: { isDone: false } },
  { name: 'solved 以后断网、杀掉再进来：接着交整份', kit: 'sorting', moves: [
    open(judged(J('sorting', 2, 'solved', { placement: PL })), { seq: 2, passed: null, missed: false, old: false }), ask('r', { t: 'placement', map: PL }, null, whole('SUBMIT_CLASSIFY', { placement: PL })), take('r', no('DR_ORDER'), START), take('r', started, whole('SUBMIT_CLASSIFY', { placement: PL })), take('r', ok({ playKit: { classify: { passed: true, attempts: 1 } } }), verdict('right', { confirmed: { t: 'placement', map: PL } })),
  ], end: { isDone: true } },
  { name: '重进：做到一半摆回来，已经开过的不再开', kit: 'match', moves: [open(judged(J('match', 2, 'step', { pairs: [['a', '1']] }, { left: 2 })), { seq: 2, passed: null, missed: true, old: false }), ask('1', pair('b', '2'), 2, check(2, { pair: ['b', '2'] }))], end: { left: 2 } },
  { name: '重进读不到状态：照样能做，次数对不上时服务器回它记着的', kit: 'match', moves: [open(OFF, fresh), ask('1', pair('b', '3'), 0, START), take('1', started, check(0, { pair: ['b', '3'] })), take('1', judged(J('match', 2, 'step', { pairs: [['a', '1']] })), verdict('step', { seq: 2, confirmed: { t: 'pairs', list: [['a', '1']] } }))] },
  { name: '重进排序：大词接回来', kit: 'order', moves: [open(judged(J('order', 1, 'solved', { order: ['a', 'b', 'c', 'd'] }), { words: [{ nodeId: NODE, text: '末班船' }] }), { seq: 1, passed: null, missed: false, old: false, word: '末班船' })] },
  { name: '排序错了露字：只说每一截头一条，后面照刚交的往下数', kit: 'order', started: true, moves: [ask('1', order('cdab'), 0, check(0, { order: ['c', 'd', 'a', 'b'] })), take('1', judged(J('order', 1, 'wrong', { order: [] }, { bad: ['a'], peek: { text: '末班船', at: { c: 2, a: 0 } } })), verdict('wrong', { seq: 1, wrongIDs: ['a'], peek: { text: '末班船', at: { a: 0, b: 1, c: 2, d: 3 } } }))] },
  { name: '重新来过：次数接着数，只有它会被冷却拦', kit: 'match', started: true, moves: [
    { again: 1, want: null }, open(judged(J('match', 2, 'wrong', { pairs: [['a', '1']] }, { bad: ['b', '3'] })), { seq: 2, passed: null, missed: true, old: false }), { again: 1, want: check(2, { again: true }) }, { cleared: { now: 100, ...no('DR_WAIT', 409, { wait: 5 }) }, want: { refused: 105 } }, { again: 1, want: check(2, { again: true }) }, { cleared: { now: 106, ...judged(J('match', 3, '', { pairs: [] })) }, want: { cleared: 3 } },
    open(judged(J('match', 3, '', { pairs: [] })), { seq: 3, passed: null, missed: true, old: false }), ask('1', pair('a', '1'), 3, check(3, { pair: ['a', '1'] })), take('1', judged(J('match', 4, 'step', { pairs: [['a', '1']] })), verdict('step', { seq: 4, confirmed: { t: 'pairs', list: [['a', '1']] } })),
  ] },
  { name: '别处重新来过了：手上这一份用新的次数再问', kit: 'match', started: true, moves: [ask('1', pair('b', '2'), 1, check(1, { pair: ['b', '2'] })), take('1', judged(J('match', 2, '', { pairs: [] })), check(2, { pair: ['b', '2'] })), take('1', judged(J('match', 3, 'step', { pairs: [['b', '2']] })), verdict('step', { seq: 3, confirmed: { t: 'pairs', list: [['b', '2']] } }))] },
  { name: '次数用完不能重新来过', kit: 'match', started: true, moves: [open(judged(J('match', 1, 'wrong', { pairs: [] }, { left: 1 })), { seq: 1, passed: null, missed: true, old: false }), { again: 1, want: check(1, { again: true }) }, { cleared: { now: 1, ...no('DR_ENDED') }, want: { ended: 1 } }] },
  { name: '选择：开题以后直接交整份', kit: 'choice', moves: [open(null, fresh), ask('1', { t: 'pick', index: 1, id: 'b' }, null, START), take('1', started, whole('SUBMIT_QA', { optionId: 'b' })), take('1', ok({ playKit: { qa: { attempts: 1, lastFeedback: '不是它', mistakeCooldownSec: 5 } } }), verdict('wrong', { reply: '不是它', cooldown: 5 })), ask('2', { t: 'pick', index: 0, id: 'a' }, null, whole('SUBMIT_QA', { optionId: 'a' })), take('2', no('DR_BAD_REQUEST', 400), refused(0)), ask('3', { t: 'pick', index: 0, id: 'a' }, null, whole('SUBMIT_QA', { optionId: 'a' })), take('3', ok({ playKit: { qa: { attempts: 2, passed: true, lastFeedback: '是它' } } }), verdict('right', { reply: '是它' }))], end: { isDone: true } },
  { name: '剧情：走到只有一个选项的一段，再走到结尾', kit: 'story', moves: [open(null, fresh), ask('1', { t: 'branch', index: 0, id: 'a' }, null, START), take('1', started, whole('CHOOSE', { optionId: 'a' })), take('1', ok({ playKit: { branch: { currentStep: { id: 's2', body: '门开了。', options: rows('c') } } } }), verdict('next', { step: 's2' })), ask('2', { t: 'branch', index: 0, id: 'c' }, null, whole('CHOOSE', { optionId: 'c' })), take('2', ok({ branch: { currentStep: { id: 'z', body: '门关上了。', terminal: true } } }), verdict('ended', { reply: '门关上了。' }))], end: { isDone: true } },
];
/** 选字的题目从哪来 */
export const titles = [[{ prompt: '一', title: '二', question: '三' }, '一'], [{ prompt: ' ', title: '二', question: '三' }, '二'], [{ question: '三' }, '三'], [{}, '站点题干']];
/** 一段只有一个选项也接 */
export const lone = { currentStep: { id: 's', body: '只有一条路。', options: rows('a') } };
