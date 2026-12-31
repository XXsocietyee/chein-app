// 考题的原稿。`check.mjs --chengyin <目录> --write` 用小程序真的代码算出期望值，写成 cases.json 和 XCTest 里的常量。
// todo：小程序有、App 还没做的，报「未到」，不算过；做好了会提醒去掉。diff：有意不同。
// from：这一条搬自 chengyin dice/questions-integ 的哪个考题。ct = tests/playrun/m5/contract.test.js，pt = tests/playrun/m5-0/payload.test.js，st = tests/playrun/m5-0/side.test.js。
const two = [{ id: 'a', label: '甲' }, { id: 'b', label: '乙' }], pic = two.map(o => ({ ...o, img: 'https://x.test/a.jpg' })), rows = s => [...s].map(c => ({ id: c, label: c }));
const P = (index, id) => ({ t: 'pick', index, id }), PS = (...ids) => ({ t: 'picks', ids }), S = map => ({ t: 'slots', map }), O = (...ids) => ({ t: 'order', ids }), M = (...list) => ({ t: 'pairs', list }), C = map => ({ t: 'placement', map }), B = (index, id) => ({ t: 'branch', index, id });
const pick = (x, o = two) => ({ mode: 'PICK', title: '哪一样？', options: o, ...x }), blanks = n => Array.from({ length: n }, (_, i) => ({ i, kind: 'BLANK' }));
export const kits = [
  { name: '单选', from: 'ct「单选与选图」', kit: 'qa', config: pick(), ask: [P(1, 'b'), P(0, 'b')] },
  { name: '选图', from: 'ct「单选与选图」', kit: 'qa', config: pick({}, pic), ask: [P(0, 'a')] },
  { name: '单选，不判对错', from: 'pt「单选，不判对错」', kit: 'qa', config: pick({ judge: false }), ask: [P(1, 'b')] },
  { name: '多选', from: 'contract.js question() 的 multi、whole()', kit: 'qa', config: pick({ multi: true }, rows('甲乙丙')), ask: [PS('丙', '甲'), PS('乙'), PS()] },
  { name: '多选，不判对错就当单选', from: 'contract.js many()', kit: 'qa', config: pick({ multi: true, judge: false }), ask: [P(1, 'b')] },
  { name: '支线多选', from: 'contract.js sideKit()', side: true, kit: 'qa', config: pick({ multi: true }, rows('甲乙丙')), ask: [PS('甲', '乙')] },
  { name: '多选，选项是图', from: 'contract.js kindOf、q-image 的 multi', kit: 'qa', config: pick({ multi: true }, pic), todo: '小程序的选图也能多选，App 的选图还没搬，走现有画面' },
  { name: '有表格、和选项对不上', from: 'contract.js tableOf()', kit: 'qa', config: pick({ table: { rows: [1] } }), ask: [P(1, 'b')] },
  { name: '有表格，行和选项次序反了', from: 'tests/playrun/v-1/rules.test.js「表对不上」', kit: 'qa', config: pick({ table: { columns: ['人', '哪天'], rows: [{ id: 'b', cells: ['乙', '周二'] }, { id: 'a', cells: ['甲', '周一'] }] } }), ask: [P(0, 'a')] },
  { name: '有表格，只有一列', from: 'v-1/rules.test.js「表对不上」', kit: 'qa', config: pick({ table: { columns: ['人'], rows: [{ id: 'a', cells: ['甲'] }, { id: 'b', cells: ['乙'] }] } }) },
  { name: '证据表', from: 'contract.js tableOf()；v-1/rules.test.js「表：点一行就是选它」', kit: 'qa', config: pick({ table: { columns: ['人', '哪天'], rows: [{ id: 'a', cells: ['甲', '周一'] }, { id: 'b', cells: ['乙'] }] }, rules: [{ k: '①', t: '周一没人来' }] }), ask: [P(1, 'b'), P(0, 'b')] },
  { name: '证据表，七行、选项没有字', from: 'contract.js tableOf() 没有上限', kit: 'qa', config: pick({ table: { columns: ['人', '哪天'], rows: [...'1234567'].map(id => ({ id, cells: [id, '周' + id] })) } }, [...'1234567'].map(id => ({ id, label: '' }))), ask: [P(6, '7')] },
  { name: '支线的证据表', from: 'v-1/rules.test.js「支线：judge 和规则也带过来」', side: true, kit: 'qa', config: pick({ table: { columns: ['人', '哪天'], rows: [{ id: 'a', cells: ['甲', '周一'] }, { id: 'b', cells: ['乙', '周二'] }] }, rules: [{ k: '①', t: '周一没人来' }] }) },
  { name: '又多选又有表格，当多选', from: 'contract.js tableOf() 的 k.multi', kit: 'qa', config: pick({ multi: true, table: { columns: ['人', '哪天'], rows: [{ id: 'a', cells: ['甲', '周一'] }, { id: 'b', cells: ['乙', '周二'] }] } }), ask: [PS('甲')] },
  { name: '空表格', from: 'contract.js tableOf()', kit: 'qa', config: pick({ table: {} }) },
  { name: '只有一半有图不接', from: 'ct「新题不接的」', kit: 'qa', config: pick({}, [pic[0], two[1]]) },
  { name: '有声音不接', from: 'ct「新题不接的」', kit: 'qa', config: pick({ audioUrl: 'https://x.test/a.mp3' }) },
  { name: '有大图不接', from: 'contract.js kindOf', kit: 'qa', config: pick({ imageUrl: 'https://x.test/a.jpg' }) },
  { name: '打字题没有候选字不接', from: 'ct「新题不接的」', kit: 'qa', config: { mode: 'TYPE', title: '□' } },
  { name: '拍照题不接', from: 'ct「新题不接的」', kit: 'qa', config: { mode: 'SHOT', title: '拍' } },
  { name: '只有一项不接', from: 'contract.js kindOf', kit: 'qa', config: pick({}, [two[0]]) },
  { name: '七项', from: 'contract.js 没有上限', kit: 'qa', config: pick({}, rows('甲乙丙丁戊己庚')), diff: '竹简和圆圈画不下七项，App 走现有画面（KitTests 写明是有意的）' },
  { name: '选项的编号是数字', from: 'contract.js str()', kit: 'match', config: { prompt: 'p', left: rows('ab'), right: [{ id: 1, label: '一' }, { id: 2, label: '二' }] }, ask: [M(['a', '2'], ['b', '1'])] },
  { name: '键盘猜词不接', from: 'ct「新题不接的」', kit: 'hangman', config: { inputMode: 'keyboard', slots: blanks(1), pool: ['渡'] } },
  { name: '选字，打字题字符池', from: 'ct「选字 = 打字题字符池」', kit: 'qa', config: { mode: 'TYPE', title: '□□', letterPool: { chars: ['渡', '口', '山'], answerLength: 2 } }, ask: [S({ 0: '渡' }), S({ 0: '渡', 1: '口' })] },
  { name: '选字，逐字猜词字母池', from: 'pt「选字 = 逐字猜词字母池」', kit: 'hangman', config: { title: '□□', inputMode: 'pool', slots: blanks(2), pool: ['渡', '口', '山', '头'] }, ask: [S({ 0: '渡', 1: '山' }), S({ 0: '渡' })] },
  { name: '选字，有写好的字和间隔', from: 'ct「选字说错哪格」', kit: 'hangman', config: { title: 't', inputMode: 'pool', slots: [{ i: 0, kind: 'PREFILLED', ch: '老' }, { i: 1, kind: 'SEPARATOR', ch: '·' }, { i: 2, kind: 'BLANK' }, { i: 3, kind: 'BLANK' }], pool: ['渡', '口', '山'] }, ask: [S({ 2: '渡', 3: '口' })] },
  { name: '选字，服务器记着一格', from: 'ct「选字 = 逐字猜词字母池」', kit: 'hangman', config: { title: 't', inputMode: 'pool', slots: [{ i: 0, kind: 'PREFILLED', ch: '老' }, { i: 1, kind: 'BLANK' }, { i: 2, kind: 'FILLED', ch: '口' }], pool: ['渡', '山', '口'] }, ask: [S({ 1: '渡', 2: '口' })] },
  { name: '选字，只补没记着的那一格', from: 'ct「选字 = 逐字猜词字母池」', kit: 'hangman', config: { title: 't', inputMode: 'pool', slots: [{ i: 1, kind: 'BLANK' }, { i: 2, kind: 'FILLED', ch: '口' }], pool: ['渡', '山'] }, ask: [S({ 1: '渡' })], diff: '小程序只交新补的那格也行，App 要整份才算做完。整份一定从 confirmed 来（带着记着的那格），走不到' },
  { name: '排序', from: 'ct「排序、连线、分类、剧情选择」', kit: 'sort', config: { prompt: 'p', items: rows('ab') }, ask: [O('b', 'a'), O('b', 'b'), O('b')] },
  { name: '排序有图不接', from: 'contract.js kindOf', kit: 'sort', config: { prompt: 'p', items: [{ id: 'a', label: '甲', img: 'x' }, { id: 'b', label: '乙' }] } },
  { name: '连线', from: 'ct「排序、连线、分类、剧情选择」', kit: 'match', config: { prompt: 'p', left: rows('12'), right: rows('xy') }, ask: [M(['1', 'y'], ['2', 'x']), M(['1', 'y'])] },
  { name: '连线右边多几条', from: 'ct「连线右边多出几条」', kit: 'match', config: { prompt: 'p', left: rows('ab'), right: rows('xyz') }, ask: [M(['a', 'x'], ['b', 'z'])] },
  { name: '连线右边不够不接', from: 'contract.js kindOf', kit: 'match', config: { prompt: 'p', left: rows('abc'), right: rows('xy') } },
  { name: '分类', from: 'ct「排序、连线、分类、剧情选择」', kit: 'classify', config: { prompt: 'p', bins: rows('xy'), items: rows('12') }, ask: [C({ 1: 'x', 2: 'x' }), C({ 1: 'x' })] },
  { name: '剧情选择', from: 'ct「排序、连线、分类、剧情选择」', kit: 'branch', config: { currentStep: { id: 's1', title: 't', body: 'b', options: two } }, ask: [B(1, 'b')] },
  { name: '剧情走到头不接着问', from: 'ct「新题不接的」ended', kit: 'branch', config: { currentStep: { id: 's9', body: '门关上了。', terminal: true, options: [] } }, ended: true },
  { name: '支线选择', from: 'ct「支线的题」、st「选择」', side: true, kit: 'qa', config: pick(), ask: [P(1, 'b')] },
  { name: '支线选字，题面在外面', from: 'ct「支线的题」、st「选字」', side: true, kit: 'hangman', title: '墙上写着', config: { inputMode: 'pool', slots: [{ kind: 'BLANK' }, { kind: 'BLANK' }], pool: ['灯', '塔', '海'] }, ask: [S({ 0: '灯', 1: '塔' })] },
  { name: '支线剧情，给的是整份 steps', from: 'ct「支线的题」、st「剧情」', side: true, kit: 'branch', config: { steps: [{ id: 's1', title: '纸条', body: '第三样', terminal: false, options: two }] }, ask: [B(0, 'a')] },
  { name: '支线连线，右边多一条', from: 'ct「支线的题」', side: true, kit: 'match', config: { left: rows('ab'), right: rows('xyz') }, ask: [M(['a', 'x'], ['b', 'y'])] },
  { name: '题面写在 title、prompt 是空串', from: 'contract.js question()：k.prompt || k.title', kit: 'qa', config: pick({ prompt: '' }), ask: [] },
];
// 服务器回来的那一段 → 对错和要说的话。小程序：contract.receipt + playkit-view
export const receipts = [
  { name: '多选错了，没写回应', kit: 'qa', config: pick({ multi: true, attempts: 1, lastOptionIds: ['a'] }) },
  { name: '多选错了，写了回应', kit: 'qa', config: pick({ multi: true, attempts: 1, lastFeedback: '有一样不是。', lastOptionIds: ['a'] }) },
  { name: '多选对了', kit: 'qa', config: pick({ multi: true, attempts: 1, passed: true, finished: true, lastFeedback: '就是它们。', lastOptionIds: ['a', 'b'] }) },
  { name: '对了', kit: 'qa', config: pick({ attempts: 1, passed: true, finished: true, lastFeedback: '就是它。' }) },
  { name: '错了，还能再来，有冷却', kit: 'qa', config: pick({ attempts: 1, lastFeedback: '再看看', mistakeCooldownSec: 5 }) },
  { name: '冷却最多 30 秒', kit: 'qa', config: pick({ attempts: 2, lastFeedback: '再看看', mistakeCooldownSec: 90 }) },
  { name: '次数用完，没做对', kit: 'qa', config: pick({ attempts: 3, finished: true, passed: false, lastFeedback: '他早走了' }) },
  { name: '证据表错了，说违反第几条', kit: 'qa', config: pick({ attempts: 1, lastFeedback: '那天没有船。', lastOptionId: 'a', lastRule: 1, table: { columns: ['人', '哪天'], rows: [{ id: 'a', cells: ['甲', '周一'] }, { id: 'b', cells: ['乙', '周二'] }] }, rules: [{ k: '①', t: '周一没人来' }] }) },
  { name: '还没答过', kit: 'qa', config: pick({ attempts: 0 }) },
  { name: '排序错了', kit: 'sort', config: { prompt: 'p', items: rows('ab'), attempts: 1, lastFeedback: '有一处接不上' } },
  { name: '逐字猜词对了，上次的错话还留着', kit: 'hangman', config: { title: 't', inputMode: 'pool', slots: [{ i: 0, kind: 'FILLED', ch: '渡' }], pool: ['渡'], solved: true, feedback: '渡口。', lastFeedback: '船从哪儿开？' } },
  { name: '逐字猜词错了，服务器不给次数', kit: 'hangman', config: { title: 't', inputMode: 'pool', slots: [{ i: 0, kind: 'FILLED', ch: '山' }], pool: ['渡', '山'], solved: false, lastFeedback: '船从哪儿开？' }, wrongAnyway: true, diff: 'App 分不出（回 nil），小程序看 version 变了算错。App 的选字走逐项判，整份只在全对以后补交，走不到' },
];
// 逐项判：用合同的参考实现 contract/dice-run/rules.js 判。w = 这一步的作答；换成回执以后和 contract.receipt 比
export const judges = [
  { name: '连线：错、对、全对', from: 'ct「连线一对一对判」', kit: 'match', config: { left: rows('ab'), right: rows('xy') }, answer: [['a', 'x'], ['b', 'y']], steps: [M(['a', 'y']), M(['b', 'y']), M(['a', 'x'])] },
  { name: '连线右边多一条', from: 'ct「连线右边多出几条」', kit: 'match', config: { left: rows('ab'), right: rows('xyz') }, answer: { pairs: [['a', 'x'], ['b', 'y']], extra: ['z'] }, steps: [M(['a', 'z']), M(['a', 'x']), M(['b', 'y'])] },
  { name: '分类三类：错、对、最后两类一起', from: 'ct「分类一轮一类」', kit: 'classify', config: { bins: rows('xyz'), items: rows('abc') }, answer: { cats: ['x', 'y', 'z'], placement: { a: 'x', b: 'y', c: 'z' } }, steps: [{ t: 'round', bin: 'x', rows: ['c', 'b', 'a'], inside: ['b'] }, { t: 'round', bin: 'x', rows: ['c', 'b', 'a'], inside: ['a'] }, { t: 'round', bin: 'y', rows: ['c', 'b'], inside: ['b'] }] },
  { name: '分类：第一类就把句子分完了', from: '合同第 9 节，rules.js judgeSort', kit: 'classify', config: { bins: rows('xyz'), items: rows('ab') }, answer: { cats: ['x', 'y', 'z'], placement: { a: 'x', b: 'x' } }, steps: [{ t: 'round', bin: 'x', rows: ['a', 'b'], inside: ['a', 'b'] }, { t: 'round', bin: 'y', rows: [], inside: [] }], miniRefuses: 1 },
  { name: '分类两类一次分完', from: 'ct「分类一轮一类」two', kit: 'classify', config: { bins: rows('xy'), items: rows('ab') }, answer: { cats: ['x', 'y'], placement: { a: 'x', b: 'y' } }, steps: [{ t: 'round', bin: 'x', rows: ['a', 'b'], inside: ['a'] }] },
  { name: '排序说断在哪', from: 'ct「排序说断在哪」', kit: 'sort', config: { items: rows('abcd') }, answer: ['a', 'b', 'c', 'd'], steps: [O('b', 'c', 'a', 'd'), O('a', 'b', 'c', 'd')] },
  { name: '选字说错哪格（打字题）', from: 'ct「选字说错哪格」', kit: 'qa', config: { mode: 'TYPE', letterPool: { chars: ['渡', '口', '山'], answerLength: 2 } }, answer: '渡口', steps: [S({ 0: '渡', 1: '山' }), S({ 0: '渡', 1: '口' })] },
  { name: '选字格号不从 0 起、有写好的字', from: 'ct「选字说错哪格」h', kit: 'hangman', config: { inputMode: 'pool', slots: [{ i: 4, kind: 'PREFILLED', ch: '老' }, { i: 5, kind: 'BLANK' }, { i: 6, kind: 'BLANK' }], pool: ['渡', '口', '山'] }, answer: '老渡口', steps: [S({ 5: '山', 6: '口' }), S({ 5: '渡', 6: '口' })] },
];
// 小程序六个组件抛出来的 detail，形状照源码抄，行号是 chengyin feat/dice-run 的 chengyinhub-xcx/pages/playkit/components/
export const payloads = [
  { kind: 'choice', at: 'playkit-qa/index.js:724', event: 'submit', app: P(2, 'o3'), detail: { mode: 'pick', index: 2, optionId: 'o3' } },
  { kind: 'choice', at: 'playkit-qa/index.js:762', event: 'submit', note: '不判对错的那种', app: P(1, 'o2'), detail: { mode: 'pick', index: 1, optionId: 'o2' } },
  { kind: 'multi', at: 'playkit-qa/index.js:732', event: 'submit', app: PS('o1', 'o3'), detail: { mode: 'pick', optionIds: ['o1', 'o3'] } },
  { kind: 'image', at: 'playkit-qa/index.js:724', event: 'submit', app: P(3, 'o4'), detail: { mode: 'pick', index: 3, optionId: 'o4' } },
  { kind: 'spell', at: 'playkit-hangman/index.js:388', event: 'submit', app: S({ 0: '渡', 1: '山' }), detail: { slots: { 0: '渡', 1: '山' } } },
  { kind: 'spell', at: 'playkit-qa/index.js:773', event: 'submit', note: '打字题：App 由 QZKit.whole 拼成 input', app: S({ 0: '渡', 1: '口' }), typed: true, detail: { mode: 'type', input: '渡口' } },
  { kind: 'order', at: 'playkit-sort/index.js:168', event: 'submit', app: O('a1', 'a3', 'a4', 'a2'), detail: { order: ['a1', 'a3', 'a4', 'a2'] } },
  { kind: 'match', at: 'playkit-match/index.js:276', event: 'submit', app: M(['l1', 'r2'], ['l2', 'r1'], ['l3', 'r3'], ['l4', 'r4']), detail: { pairs: [['l1', 'r2'], ['l2', 'r1'], ['l3', 'r3'], ['l4', 'r4']] } },
  { kind: 'sorting', at: 'playkit-classify/index.js:180', event: 'submit', app: C({ i1: 'b1', i2: 'b2', i3: 'b1', i4: 'b3' }), detail: { placement: { i1: 'b1', i2: 'b2', i3: 'b1', i4: 'b3' } } },
  { kind: 'story', at: 'playkit-branch/index.js:87', event: 'choose', app: B(1, 'o2'), detail: { index: 1, optionId: 'o2' } },
];
