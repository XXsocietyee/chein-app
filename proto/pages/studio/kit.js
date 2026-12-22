/* studio-kit · 玩法编辑 — pick one of the 42 玩法库 kits for a scene and edit its parameters with a live preview card.
   Editor: App/StudioKitEditor.swift (groups, layouts, limits, draft rows, 填入一组样例, 有未应用的修改 / 撤销本次修改,
   unreadable original, 场景设置已发生变化 conflict, 应用玩法设置 / 重新检查并应用, confirm dialogs).
   Rules: App/StudioKitRules.swift (issue / open / board), App/StudioKitProjection.swift (prompt + card + icon checks),
   App/StudioKitSelection.swift (what a player can select per kind).
   Preview card mirrors the player renderers: App/StudioKitPlayer.swift (dispatcher) → StudioKitWords / Reasoning /
   Action / Visual / Rhythm / Field.swift. Sample texts are invented. */
(function (P) {
  'use strict';
  const ST = P.studio; const esc = P.esc; const I = P.icon; const ui = P.ui;
  const GL = ST.GLYPH;

  /* ---------- draft ---------- */
  const R = (t, x) => Object.assign({ t }, x || {});
  const SAMPLE = {
    choice: () => [R('邮戳', { ok: true }), R('火漆'), R('回形针')],
    outcomes: () => [R('从前门进去', { out: '柜台后的灯亮了。' }), R('绕到后门', { out: '你听见了分拣机的声音。' })],
    ordered: () => [R('春'), R('夏'), R('秋'), R('冬')],
    lines: (k) => k.min === 6 ? ['一', '二', '三', '四', '五', '六'].map((x) => R('第' + x + '面')) : k.max === 1 ? [R('一枚旧邮票')] : [R('左边的信箱'), R('右边的信箱')],
    match: () => [R('邮票', { r: '信封' }), R('钥匙', { r: '抽屉' }), R('印泥', { r: '印章' })],
    classify: () => [R('明信片', { grp: 'a' }), R('包裹单', { grp: 'b' }), R('挂号信', { grp: 'a' }), R('汇款单', { grp: 'b' })],
    pair: () => [R('蓝墨水', { ok: true }), R('红墨水'), R('钢笔', { ok: true }), R('铅笔')],
    trade: () => [R('旧邮票', { ok: true, w: '分拣单' }), R('火柴', { w: '钥匙', wok: true })],
    image: () => [R('钥匙', { ok: true }), R('小船'), R('铃铛')],
    bingo: () => ['信', '钟', '门', '灯', '票', '包', '笔', '章', '窗'].map((x) => R(x)),
    word: () => ['邮', '局', '信', '钟', '门', '票'].map((x) => R(x)),
    mixer: () => [R('雨声', { lvl: 2 }), R('钟声', { lvl: 3 }), R('脚步', { lvl: 0 })],
    archive: () => [R('档案甲', { ok: true }), R('档案乙')],
  };
  const sampleFor = (kind) => {
    const k = ST.KITS[kind]; const L = k.layout;
    const d = { kind, rows: [], answer: '', icon: '', target: '', unit: '', tol: '', open: '', close: '', cat: '', scan: '' };
    if (L === 'choice' || L === 'image') d.rows = (kind === 'trueFalse' ? [R('邮局曾是电报局', { ok: true }), R('邮局一直只寄信')] : kind === 'hiddenObject' ? [R('邮包'), R('台灯', { ok: true }), R('信箱')] : SAMPLE.choice());
    if (L === 'image') { d.rows = SAMPLE.image(); d.icon = 'key'; }
    if (L === 'outcomes') d.rows = SAMPLE.outcomes();
    if (L === 'ordered') d.rows = SAMPLE.ordered();
    if (L === 'lines') d.rows = SAMPLE.lines(k);
    if (L === 'match') d.rows = SAMPLE.match();
    if (L === 'classify') d.rows = SAMPLE.classify();
    if (L === 'pair') d.rows = SAMPLE.pair();
    if (L === 'trade') d.rows = SAMPLE.trade();
    if (L === 'bingo') d.rows = SAMPLE.bingo();
    if (L === 'word') { d.rows = SAMPLE.word(); d.answer = '邮局'; }
    if (L === 'mixer') d.rows = SAMPLE.mixer();
    if (L === 'estimate') { d.unit = '级台阶'; d.target = '42'; d.tol = '3'; }
    if (L === 'answer') d.answer = '回信';
    if (L === 'number') d.target = String(Math.round((k.min + k.max) / 2));
    if (L === 'icon') d.icon = 'boat';
    if (L === 'window') { d.open = '09:00'; d.close = '18:00'; d.rows = SAMPLE.archive(); }
    if (/^archive/.test(L)) { d.rows = SAMPLE.archive(); if (L === 'archive') d.target = String(kind === 'compass' ? 90 : Math.min(k.max, 50)); if (L === 'archivePhoto') d.cat = '文字'; if (L === 'archiveScan') d.scan = 'POST1931'; }
    return d;
  };
  const PRESET = { normal: 'qa', dirty: 'qa', applied: 'qa', failed: 'qa', conflict: 'qa', offline: 'qa', ordered: 'sort', outcomes: 'branch', timer: 'countdown', visual: 'imageGuess', word: 'hangman', mixer: 'mixer', window: 'timeWindow', field: 'steps', pairs: 'match' };
  let D = null; // { state, sceneId, d, orig, picked }
  const draftFor = (state, params) => {
    const sid = params.id || '';
    if (D && D.state === state && D.sceneId === sid) return D;
    const scene = ST.byId(sid);
    const kind = state === 'empty' ? '' : PRESET[state] || (scene && ST.KITS[scene.items] ? scene.items : 'qa');
    const d = kind ? sampleFor(kind) : { kind: '', rows: [] };
    if (state === 'dirty') d.rows.push(R('印章'));
    if (state === 'failed') { d.rows[1].t = '邮戳'; }
    D = { state, sceneId: sid, d, orig: JSON.stringify(kind ? sampleFor(kind) : d), applied: state === 'applied', failed: state === 'failed' };
    return D;
  };

  /* ---------- validation (StudioKitRules.issue + StudioKitEditorDraft.validated) ---------- */
  const textBad = (t) => !t || t.length > 80 || /[|\n]/.test(t);
  const validate = (d) => {
    const k = ST.KITS[d.kind]; if (!k) return { msg: '请先选择一种玩法', rows: [] };
    const L = k.layout; const rows = d.rows || []; const bad = [];
    const texts = rows.map((r) => (r.t || '').trim());
    const countOk = !k.min || (rows.length >= k.min && rows.length <= k.max);
    const listLayouts = ['choice', 'image', 'outcomes', 'ordered', 'lines', 'match', 'classify', 'pair', 'trade', 'bingo', 'word', 'mixer'];
    if (listLayouts.includes(L)) {
      texts.forEach((t, i) => { if (textBad(t) || texts.indexOf(t) !== i) bad.push(i); });
      if (!countOk) return { msg: `已添加 ${rows.length} 项，需要 ${k.min}～${k.max} 项`, rows: bad };
      if (bad.length) return { msg: texts.some((t, i) => t && texts.indexOf(t) !== i) ? '公开卡片存在重复内容' : '单行、不能包含竖线或控制字符', rows: bad };
    }
    if ((L === 'choice' || L === 'image') && rows.filter((r) => r.ok).length !== 1) return { msg: '选项数量、唯一性或正确选项配置不符合要求', rows: [] };
    if (L === 'image' && !d.icon) return { msg: '请填写公开图标', rows: [] };
    if (L === 'outcomes') { const b = rows.map((r, i) => (!r.out || r.out.length > 300 ? i : -1)).filter((i) => i >= 0); if (b.length) return { msg: '选项与逐行剧情后果必须数量一致', rows: b }; }
    if (L === 'match') { const all = rows.map((r) => r.t).concat(rows.map((r) => r.r || '')); if (rows.some((r) => !r.r) || new Set(all).size !== all.length) return { msg: '请填写2至4行左右配对，所有展示文字必须互异', rows: [] }; }
    if (L === 'classify' && (!rows.some((r) => r.grp === 'a') || !rows.some((r) => r.grp === 'b'))) return { msg: '必须同时包含甲类和乙类', rows: [] };
    if (L === 'pair' && rows.filter((r) => r.ok).length !== 2) return { msg: `已选 ${rows.filter((r) => r.ok).length} / 2 项`, rows: [] };
    if (L === 'trade' && (rows.filter((r) => r.ok).length !== 1 || rows.filter((r) => r.wok).length !== 1 || rows.some((r) => !r.w))) return { msg: '持有物品与可换物品各选一件正确项', rows: [] };
    if (L === 'word') { if (rows.some((r) => [...r.t].length !== 1)) return { msg: '请填写5至16张互异单字卡片，答案须含2至8字', rows: [] }; const a = [...(d.answer || '')]; if (a.length < 2 || a.length > 8 || a.some((c) => !texts.includes(c))) return { msg: '请填写5至16张互异单字卡片，答案须含2至8字', rows: [] }; }
    if (L === 'estimate') { if (!d.unit || !/^\d{1,6}$/.test(d.target) || !/^\d{1,6}$/.test(d.tol)) return { msg: '请填写一个单位，以及用竖线分隔的目标整数和容差', rows: [] }; }
    if (L === 'answer' && (!d.answer || d.answer.length > 80)) return { msg: '请填写保密答案', rows: [] };
    if (L === 'number' || L === 'archive') { const n = +d.target; if (!/^\d+$/.test(d.target) || n < k.min || n > k.max) return { msg: `允许范围 ${k.min}～${k.max} ${k.unit || ''}`, rows: [], target: true }; }
    if (L === 'icon' && !d.icon) return { msg: '请填写公开图标', rows: [] };
    if (L === 'window') { const hm = /^([01]\d|2[0-3]):[0-5]\d$/; if (!hm.test(d.open) || !hm.test(d.close) || d.open === d.close) return { msg: '请填写不同的开启和关闭时间、两张档案选项及正确档案', rows: [] }; }
    if (L === 'archiveScan' && !/^[A-Z0-9]{3,24}$/.test(d.scan || '')) return { msg: '指定码后缀须为 3～24 位大写字母或数字', rows: [] };
    if (L === 'window' || /^archive/.test(L)) { if (rows.length !== 2 || rows.filter((r) => r.ok).length !== 1 || rows.some((r) => textBad(r.t))) return { msg: '目标或档案配置不符合要求', rows: [] }; }
    return null;
  };

  /* ---------- row editor ---------- */
  const rowLabel = (L, i) => ({ outcomes: '选择 ', match: '第 ', ordered: '第 ', mixer: '音轨 ', word: '字卡 ', lines: '第 ', bingo: '', archive: '档案 ', window: '档案 ' }[L] || '选项 ') + (L === 'bingo' ? '第' + (Math.floor(i / 3) + 1) + '行' + (i % 3 + 1) : (i + 1) + (L === 'match' ? ' 对' : L === 'ordered' ? ' 步' : L === 'lines' ? ' 行' : ''));
  const er = (L, r, i, n, k, bad) => {
    const lab = `<span class="lab">${esc(rowLabel(/^archive/.test(L) ? 'archive' : L, i))}</span>`;
    const inp = `<input value="${esc(r.t)}" data-sti="kr" data-i="${i}" maxlength="${L === 'word' ? 1 : 80}" class="${bad ? 'err' : ''}" placeholder="${L === 'word' ? '单字' : '公开文字'}">`;
    const okBtn = (key, on, aria) => `<button class="ok${on ? ' on' : ''}" data-sta="kOk" data-i="${i}" data-key="${key}" aria-label="${aria}">${I('check', 16)}</button>`;
    let tail = '';
    if (['choice', 'image', 'window'].includes(L) || /^archive/.test(L)) tail = okBtn('ok', r.ok, '设为正确项');
    if (L === 'pair') tail = okBtn('ok', r.ok, '选为搭配');
    if (L === 'classify') tail = `<button class="mini" data-sta="kGrp" data-i="${i}">${r.grp === 'b' ? '乙组' : '甲组'}</button>`;
    if (L === 'mixer') tail = `<button class="mini" data-sta="kLvl" data-i="${i}">${r.lvl || 0} 档</button>`;
    if (L === 'ordered') tail = `<button class="ic" data-sta="kMv" data-i="${i}" data-d="-1" aria-label="上移"${i === 0 ? ' disabled style="opacity:.3"' : ''}>${I('st-up', 16)}</button><button class="ic" data-sta="kMv" data-i="${i}" data-d="1" aria-label="下移"${i === n - 1 ? ' disabled style="opacity:.3"' : ''}>${I('st-down', 16)}</button>`;
    if (L === 'word') tail = `<button class="mini" data-sta="kAddAns" data-i="${i}">加入答案</button>`;
    const fixed = k.min === k.max || L === 'window' || /^archive/.test(L);
    const del = fixed ? '' : `<button class="ic del" data-sta="kDel" data-i="${i}" aria-label="删除"${n <= (k.min || 1) ? ' disabled style="opacity:.3"' : ''}>${I('st-minus', 20)}</button>`;
    let main = `<div class="studio-er">${lab}${inp}${tail}${del}</div>`;
    if (L === 'outcomes') main += `<div class="studio-er"><span class="lab">后果</span><input value="${esc(r.out || '')}" data-sti="kr" data-i="${i}" data-f="out" maxlength="300" placeholder="保密 · 一行 · 300 字内"><span class="faint tiny">${(r.out || '').length}/300</span></div>`;
    if (L === 'match') main = `<div class="studio-er">${lab}${inp}<span class="faint">↔</span><input value="${esc(r.r || '')}" data-sti="kr" data-i="${i}" data-f="r" maxlength="80" placeholder="右列">${del}</div>`;
    if (L === 'trade') main = `<div class="studio-er">${lab}${inp}${okBtn('ok', r.ok, '正确持有物')}</div><div class="studio-er"><span class="lab">可换</span><input value="${esc(r.w || '')}" data-sti="kr" data-i="${i}" data-f="w" maxlength="80" placeholder="可换物品">${okBtn('wok', r.wok, '正确可换物')}${del}</div>`;
    return main;
  };
  const SEC = { choice: '公开选项与正确项', image: '公开选项与正确项', outcomes: '公开选择与保密后果', ordered: '按正确顺序填写', lines: '卡片文字', match: '对应关系', classify: '材料与分组', pair: '公开选项 · 选出 2 项', trade: '持有物品与可换物品', bingo: '九宫格内容', word: '公开字卡', mixer: '音轨与目标档位', window: '档案选项与正确项', archive: '档案选项与正确项', archivePhoto: '档案选项与正确项', archiveScan: '档案选项与正确项' };
  const ADD = { match: '添加一对', trade: '两列各添加一件物品', word: '添加字卡', mixer: '添加音轨', outcomes: '添加选择与后果' };
  const editor = (d, v, ro) => {
    const k = ST.KITS[d.kind]; const L = k.layout; const rows = d.rows || []; let h = '';
    const num = (key, label, val, cap, ph) => `<div class="studio-field${v && v.target && key === 'target' ? ' err' : ''}"><label>${esc(label)}</label><input inputmode="numeric" value="${esc(val || '')}" data-sti="kv" data-k="${key}" placeholder="${ph || '请输入整数'}"></div>${cap ? `<div class="studio-cap">${esc(cap)}</div>` : ''}`;
    if (L === 'estimate') h += `<div class="studio-sec">公开单位</div><div class="studio-field"><label>单位</label><input value="${esc(d.unit)}" data-sti="kv" data-k="unit" placeholder="例如 级台阶"></div><div class="studio-sec">估算规则</div>${num('target', '目标', d.target, '')}<div style="height:10px"></div>${num('tol', '容差 ±', d.tol, '允许范围 0～999999')}`;
    if (L === 'answer') h += `<div class="studio-sec">保密答案</div><div class="studio-field"><label>答案<span>${(d.answer || '').length}/80</span></label><input value="${esc(d.answer)}" data-sti="kv" data-k="answer" maxlength="80" placeholder="玩家需要输入的短答"></div><div class="studio-lock">${I('lock', 12)}只用于核对，不会显示给玩家</div>`;
    if (L === 'empty') h += `<div class="studio-sec">材料设置</div><div class="group"><div class="cell"><div class="tx"><b>此玩法无需额外材料或答案</b></div></div></div>`;
    if (L === 'number') h += `<div class="studio-sec">目标设置</div>${num('target', '目标', d.target, `允许范围 ${k.min}～${k.max} ${k.unit}`)}`;
    if (L === 'image' || L === 'icon') h += `<div class="studio-sec">公开图标</div><div class="group"><div class="studio-icons">${ST.ICONS.map((x) => `<button class="${d.icon === x[0] ? 'sel' : ''}" data-sta="kIcon" data-ic="${x[0]}" aria-label="${x[1]}">${GL[x[0]]}</button>`).join('')}</div></div>`;
    if (L === 'window') h += `<div class="studio-sec">开放时段 · 北京时间</div><div class="group"><div class="studio-er"><span class="lab">开启</span><input value="${esc(d.open)}" data-sti="kv" data-k="open" placeholder="HH:mm" maxlength="5"></div><div class="studio-er"><span class="lab">关闭</span><input value="${esc(d.close)}" data-sti="kv" data-k="close" placeholder="HH:mm" maxlength="5"></div></div><div class="studio-cap">可以跨过午夜</div>`;
    if (L === 'archive') h += `<div class="studio-sec">探索目标</div>${num('target', '目标', d.target, `允许范围 ${k.min}～${k.max} ${k.unit}${d.kind === 'compass' ? ' · 容差 ±15°' : ''}`)}`;
    if (L === 'archivePhoto') h += `<div class="studio-sec">探索目标</div><div class="studio-rseg">${['矩形', '文字', '条码'].map((c) => `<button class="${d.cat === c ? 'sel' : ''}" data-sta="kCat" data-c="${c}">${c}</button>`).join('')}</div>`;
    if (L === 'archiveScan') h += `<div class="studio-sec">探索目标</div><div class="studio-field${v && /指定码/.test(v.msg) ? ' err' : ''}"><label>指定码后缀</label><div class="row" style="gap:2px"><span class="faint">CHEIN-</span><input value="${esc(d.scan)}" data-sti="kv" data-k="scan" maxlength="24" placeholder="3～24 位大写字母或数字" style="text-transform:uppercase"></div></div><div class="studio-lock">${I('lock', 12)}保密 · 只印在现场的码上</div>`;
    const list = ['choice', 'image', 'outcomes', 'ordered', 'lines', 'match', 'classify', 'pair', 'trade', 'bingo', 'word', 'mixer', 'window', 'archive', 'archivePhoto', 'archiveScan'];
    if (list.includes(L)) {
      const canAdd = !(k.min === k.max || L === 'window' || /^archive/.test(L)) && rows.length < k.max;
      h += `<div class="studio-sec">${esc(SEC[L] || '公开材料')}</div><div class="group${ro ? ' studio-field ro' : ''}" style="${ro ? 'padding:0' : ''}">${rows.map((r, i) => er(L, r, i, rows.length, k, v && v.rows.includes(i))).join('')}${canAdd || (!(k.min === k.max) && !/^archive|window/.test(L)) ? `<button class="studio-add" data-sta="kAdd"${canAdd ? '' : ' disabled'}>${I('plus', 18)}${ADD[L] || '添加一项'}</button>` : ''}</div>
        <div class="studio-cap">${L === 'pair' ? `已选 ${rows.filter((r) => r.ok).length} / 2 项` : k.min === k.max || /^archive|window/.test(L) ? `共需填写 ${/^archive|window/.test(L) ? 2 : k.min} 项` : `已添加 ${rows.length} 项，需要 ${k.min}～${k.max} 项`}</div>`;
      if (L === 'word') h += `<div class="studio-sec">保密答案</div><div class="group"><div class="studio-er"><span class="lab">答案</span><input value="${esc(d.answer)}" readonly style="letter-spacing:4px"><button class="mini" data-sta="kAnsPop">删除答案末字</button></div></div><div class="studio-cap">已填写 ${[...(d.answer || '')].length} / 8 字</div>`;
    }
    return h;
  };

  /* ---------- live preview (player side) ---------- */
  const preview = (d, v, big) => {
    const k = ST.KITS[d.kind]; if (!k) return '';
    const L = k.layout; const rows = d.rows || [];
    const sc = ST.byId(D && D.sceneId) || ST.story.scenes.find((s) => s.game === 'kit');
    const prompt = (sc && sc.prompt) || '这一场的剧情会显示在这里';
    const opts = (list, n) => list.map((r, i) => `<button class="opt" data-sta="pvSel"><span class="n">${n ? n(i) : i + 1}</span>${esc(r.t || '—')}</button>`).join('');
    const pri = (t) => `<button class="btn primary go" data-sta="pvGo">${esc(t)}</button>`;
    let body = '';
    if (L === 'choice') body = `<div class="note">${d.kind === 'trueFalse' ? '你认同哪一条判断？' : d.kind === 'hiddenObject' ? '找到目标物品' : '选择一个答案'}</div>${opts(rows)}${pri(d.kind === 'trueFalse' ? '确认判断' : d.kind === 'hiddenObject' ? '确认找到的物品' : '确认答案')}`;
    else if (L === 'outcomes') body = `<div class="note">${d.kind === 'profile' ? '选择要代入的身份' : '选择接下来的行动'}</div>${opts(rows, (i) => i + 1)}${pri(d.kind === 'profile' ? '确认以此身份继续' : '确认走这条路线')}`;
    else if (L === 'ordered') { const sh = rows.slice().reverse(); body = `<div class="note">已排列 0/${rows.length}</div><div class="two" style="margin-top:8px"><div class="bin">${rows.map((_, i) => `第${i + 1}槽 · 空`).join('<br>')}</div><div class="bin">待排列<br>${sh.map((r) => esc(r.t)).join('<br>')}</div></div>${pri('确认排序')}`; }
    else if (L === 'lines') body = `<div class="big" data-sta="pvFlip">${d.kind === 'coinFlip' ? '◐' : d.kind === 'diceRoll' ? '⚄' : d.kind === 'scratchCard' ? '▒▒▒' : '？'}</div>${pri(d.kind === 'coinFlip' ? '抛起硬币' : d.kind === 'diceRoll' ? '掷出骰子' : d.kind === 'scratchCard' ? '提交刮卡进度' : '翻开卡片')}<div class="note">${d.kind === 'scratchCard' ? '刮开至少 60%' : '结果来自 ' + rows.length + ' 项中的随机一项'}</div>`;
    else if (L === 'match') body = `<div class="two"><div class="bin">左列<br>${rows.map((r) => esc(r.t)).join('<br>')}</div><div class="bin">右列<br>${rows.map((r) => esc(r.r || '—')).reverse().join('<br>')}</div></div><div class="note">已配对 0/${rows.length}</div>${pri('确认配对')}`;
    else if (L === 'classify') body = `<div class="two"><div class="bin">甲箱 · 0</div><div class="bin">乙箱 · 0</div></div><div class="note">还有 ${rows.length} 张卡片待分类</div>${opts(rows)}${pri('确认分类')}`;
    else if (L === 'pair') body = `<div class="note">${d.kind === 'pricePair' ? '我的搭配' : '选择对照项'} 0/2</div>${opts(rows)}${pri(d.kind === 'pricePair' ? '确认搭配' : '确认对照')}`;
    else if (L === 'trade') body = `<div class="two"><div class="bin">持有物件<br>${rows.map((r) => esc(r.t)).join('<br>')}</div><div class="bin">可换物件<br>${rows.map((r) => esc(r.w || '—')).join('<br>')}</div></div>${pri('确认交换')}`;
    else if (L === 'number') body = `<div class="big" data-pv-n>${d.kind === 'countdown' ? (d.target || 0) + 's' : d.kind === 'reaction' ? '准备' : d.kind === 'ballShake' ? '0 次' : '0.0s'}</div><div class="note">${d.kind === 'stopwatch' ? '目标 ' + esc(d.target) + ' 秒 · 计时隐藏' : d.kind === 'ballShake' ? '目标 ' + esc(d.target) + ' 次' : d.kind === 'reaction' ? '限时 ' + esc(d.target) + ' 毫秒' : '目标 ' + esc(d.target) + ' 秒'}</div>${pri(d.kind === 'countdown' ? '开始' : d.kind === 'stopwatch' ? '开始计时' : d.kind === 'ballShake' ? '开始感应摇动' : d.kind === 'quietHold' ? '开始静止感应' : d.kind === 'slowTask' ? '开始观察' : '准备')}<button class="link small" style="display:block;margin:10px auto 0;background:none;border:0;color:var(--ink2)" data-toast="已切换为无障碍点按计时">无障碍点按计时</button>`;
    else if (L === 'image' || L === 'icon') body = `<div class="grid9">${Array.from({ length: 9 }, (_, i) => `<button data-sta="pvCell">${L === 'icon' ? (GL[d.icon] || '·') : (i === 4 ? GL[d.icon] || '?' : '')}</button>`).join('')}</div><div class="note">${L === 'icon' ? '点两块交换位置' : '已揭开 0 / 9 格'}</div>${L === 'image' ? opts(rows) : ''}${pri(L === 'icon' ? '提交拼图' : '确认猜测')}`;
    else if (L === 'bingo') body = `<div class="grid9">${rows.map((r) => `<button data-sta="pvCell" style="font-size:16px">${esc(r.t)}</button>`).join('')}</div><div class="note">已选 0 / 3 格</div>${pri('确认观察记录')}`;
    else if (L === 'word') body = `<div class="big" style="letter-spacing:8px">${[...(d.answer || '')].map(() => '＿').join('')}</div><div class="grid9" style="grid-template-columns:repeat(6,1fr)">${rows.map((r) => `<button data-sta="pvCell" style="font-size:18px">${esc(r.t)}</button>`).join('')}</div><div class="note">已拼 0 / ${[...(d.answer || '')].length} 字</div>${pri('提交拼词')}`;
    else if (L === 'mixer') body = rows.map((r) => `<div class="note" style="color:var(--ink)">${esc(r.t)}</div><div class="meter">${[1, 2, 3].map((x) => `<i></i>`).join('')}</div>`).join('') + pri('提交混音档位');
    else if (L === 'estimate') body = `<div class="note">输入你的估计值</div><div class="big">— ${esc(d.unit)}</div>${pri('确认估计值')}`;
    else if (L === 'answer') body = `<div class="note">填写短答 · 0 / 80 字</div><div class="big" style="font-size:18px;color:var(--ink3)">在这里输入</div>${pri('提交短答')}`;
    else if (L === 'empty') body = `<div class="big" style="font-size:20px">${d.kind === 'note' ? '写一封短笺' : d.kind === 'diyName' ? '取一个故事代号' : d.kind === 'shout' ? '开始两秒声强检测' : '为本局盖章'}</div>${pri(d.kind === 'note' ? '回看短笺' : d.kind === 'diyName' ? '确认故事名牌' : d.kind === 'shout' ? '提交声音表达' : '提交本局印记')}`;
    else if (L === 'window') body = `<div class="big" style="font-size:24px">${esc(d.open)}–${esc(d.close)}</div><div class="note">北京时间 · 开放中</div>${pri('提交时段路线')}<div class="note">室内查档路线 · ${rows.length} 份档案</div>`;
    else if (/^archive/.test(L)) body = `<div class="note">仅供休闲试局，不证明真实到访</div><div class="big" style="font-size:22px">${d.kind === 'compass' ? '当前磁北朝向 —°' : L === 'archiveScan' ? '打开相机扫码' : L === 'archivePhoto' ? '打开相机拍摄 · ' + esc(d.cat) : '本次 0 ' + k.unit + ' / 目标 ' + esc(d.target) + ' ' + k.unit}</div>${pri(d.kind === 'steps' ? '开始计步' : d.kind === 'walk' ? '开始记录步行距离' : d.kind === 'compass' ? '开始测量朝向' : L === 'archiveScan' ? '打开相机扫码' : '打开相机拍摄')}<button class="link small" style="display:block;margin:10px auto 0;background:none;border:0;color:var(--ink2)" data-toast="已切换到档案答题">档案答题（替代方式）</button>`;
    return `<div class="studio-pv${v ? ' bad' : ''}"${big ? ' style="margin:0 16px"' : ''}><div class="k"><span>${esc(k.t)} · 玩家看到</span>${v ? `<span style="color:var(--red)">草稿未通过检查</span>` : `<span>${I('st-eye', 14)}</span>`}</div><h5>${esc(prompt)}</h5>${body}</div>`;
  };

  /* ---------- page ---------- */
  const visual = (L) => ['image', 'icon', 'bingo', 'word', 'mixer', 'lines'].includes(L);
  P.page({
    id: 'studio-kit', title: '玩法编辑', area: '主题工作室', route: null,
    states: ['normal', 'empty', 'dirty', 'applied', 'failed', 'conflict', 'unreadable', 'ordered', 'outcomes', 'pairs', 'timer', 'visual', 'word', 'mixer', 'window', 'field', 'loading', 'offline'],
    nav: (ctx) => ({ title: '', right: ['loading', 'unreadable', 'conflict'].includes(ctx.state) ? [] : [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '填入一组样例', sta: 'kSample' }, { t: '撤销本次修改', sta: 'kUndo' }, { t: '预览草稿画面', sheet: 'pvBig' }] } } }] }),
    sheets: {
      kits: (ctx) => { const cur = draftFor(ctx.state, ctx.params).d.kind; return { title: '选择玩法', html: `<div class="searchf">${I('search', 16)}<input type="search" placeholder="搜索玩法" data-sti="kSearch" data-no-dirty></div>${ST.KIT_GROUPS.map((g) => `<div class="group-title" data-kg>${esc(g.t)}</div><div class="group" data-kg>${g.kits.map((k) => `<div class="cell" data-sta="kPick" data-k="${k[0]}" data-name="${esc(k[1])}"><div class="tx"><b>${esc(k[1])}</b><span>${esc(k[3] ? (k[3] === k[4] ? k[3] + ' 项' : (k[5] ? k[3] + '～' + k[4] + ' ' + k[5] : k[3] + '～' + k[4] + ' 项')) : '')}</span></div>${k[0] === cur ? `<span style="color:var(--accent)">${I('check', 18)}</span>` : ''}</div>`).join('')}</div>`).join('')}<div style="height:30px"></div>` }; },
      pvBig: (ctx) => { const x = draftFor(ctx.state, ctx.params); if (!ST.KITS[x.d.kind]) return { alert: { title: '请先选择一种玩法', ok: '知道了', danger: false } }; return { title: ST.KITS[x.d.kind].layout === 'mixer' ? '试听草稿' : '预览草稿画面', tall: true, html: `${preview(x.d, validate(x.d), true)}<div class="pad" style="margin-top:16px"><button class="btn secondary" data-close>关闭预览</button></div><div style="height:20px"></div>` }; },
    },
    render: ({ state, params }) => {
      const sc = ST.byId((params || {}).id) || ST.story.scenes.find((s) => s.game === 'kit');
      const n = sc ? ST.indexOf(sc.id) + 1 : 1;
      const head = `<div class="lt">互动玩法</div><div class="studio-hd">第 ${n} 场${sc ? ' · ' + ST.routePill(sc.route) : ''}</div>`;
      if (state === 'loading') return head + ui.skeleton('detail');
      if (state === 'unreadable') return `<div class="studio">${head}<div class="studio-banner bad">${I('warn', 18)}<div class="tx"><b>原玩法设置无法读取</b><span>选择一种玩法重新设置，或保留原值</span></div></div><div class="studio-sec">原值</div><div class="group">${ui.cell({ title: '原玩法标识', value: 'quiz-v0', chev: false, on: { toast: '只读' } })}${ui.cell({ title: '原材料', value: '未填写', chev: false, on: { toast: '只读' } })}${ui.cell({ title: '原保密配置', value: '未填写', chev: false, on: { toast: '只读' } })}</div><div class="studio-dock"><button class="btn secondary" data-back>保留原值</button><button class="btn primary" data-sheet="kits">选择玩法</button></div></div>`;
      if (state === 'conflict') return `<div class="studio">${head}<div class="studio-banner bad">${I('warn', 18)}<div class="tx"><b>场景设置已发生变化</b><span>场景中的玩法设置已更新，请重新载入后再编辑</span></div></div><div class="studio-empty-cta"><button class="btn primary" data-dialog='{"title":"重新载入当前场景？","msg":"未应用的修改会丢失","ok":"重新载入","then":{"state":"normal"}}'>重新载入场景设置</button></div></div>`;
      const x = draftFor(state, params || {}); const d = x.d; const k = ST.KITS[d.kind];
      const picker = `<button class="studio-kitpick" data-sheet="kits"><span class="studio-gic g-kit">${I('st-grid', 18)}</span><div class="tx"><b>${k ? esc(k.t) : '请选择'}</b><span>${k ? esc(k.group) : '选择玩法'}</span></div>${I('chev', 14)}</button>`;
      if (!k) return `<div class="studio">${head}${picker}${ui.empty({ icon: 'st-grid', title: '还没有选择玩法', detail: '42 种玩法 · 6 组', action: { label: '选择玩法', on: { sheet: 'kits' } } })}</div>`;
      const changed = JSON.stringify(d) !== x.orig;
      const v = x.failed ? validate(d) : null;
      const status = x.applied && !changed ? `<div class="studio-banner ok">${I('check', 18)}<div class="tx"><b>玩法设置已通过检查并应用</b><span>返回场景后保存</span></div></div>`
        : v ? `<div class="studio-banner bad">${I('warn', 18)}<div class="tx"><b>没有通过检查</b><span>${esc(v.msg)}</span></div></div>`
          : changed ? `<div class="studio-banner warn">${I('pencil', 18)}<div class="tx"><b>有未应用的修改</b></div><span class="studio-tag" data-sta="kUndo">撤销本次修改</span></div>` : '';
      return `<div class="studio">${head}${state === 'offline' ? ST.offline() : ''}
        <div class="studio-sec">选择玩法</div>${picker}
        <div class="studio-tags"><button class="studio-tag" data-sta="kSample">${I('sparkle', 12)}填入一组样例</button>${visual(k.layout) ? `<button class="studio-tag" data-sheet="pvBig">${I('st-eye', 12)}${k.layout === 'mixer' ? '试听草稿' : '预览草稿画面'}</button>` : ''}</div>
        ${status}
        <div class="studio-sec">实时预览</div><div data-kpv>${preview(d, v)}</div>
        ${editor(d, v)}
        <div class="studio-cap">公开文字每项 1～80 个字，不能重复、换行或包含竖线</div>
        ${d.kind === 'scan' ? `<div class="group" style="margin-top:16px">${ui.cell({ icon: 'qr', title: '生成指定码二维码', on: { sheet: 'share' } })}</div>` : ''}
        <div class="studio-dock"><button class="btn primary" data-sta="kApply">${v ? '重新检查并应用' : '应用玩法设置'}</button></div>
        <div class="studio-cap" style="margin-top:-18px;padding-bottom:20px">编辑完成后请点击「应用玩法设置」，再由外层保存场景</div>
      </div>`;
    },
  });

  const top = () => { const st = P.nav.stack(); return st[st.length - 1] || { state: 'normal', params: {} }; };
  const X = () => { const t = top(); return draftFor(t.state, t.params || {}); };
  const soft = () => { const x = X(); x.applied = false; const el = document.querySelector('#stack .screen:last-child [data-kpv]'); if (el) el.innerHTML = preview(x.d, x.failed ? validate(x.d) : null); };
  const hard = () => { const x = X(); x.applied = false; ST.rerender(); };
  ST.inp.kr = (el) => { const x = X(); const r = x.d.rows[+el.dataset.i]; if (!r) return; r[el.dataset.f || 't'] = el.value; el.classList.remove('err'); soft(); };
  ST.inp.kv = (el) => { const x = X(); x.d[el.dataset.k] = el.dataset.k === 'scan' ? el.value.toUpperCase() : el.value; soft(); };
  ST.inp.kSearch = (el) => { const q = el.value.trim(); const sh = el.closest('.sheet'); sh.querySelectorAll('[data-sta="kPick"]').forEach((c) => { c.hidden = !!q && !c.dataset.name.includes(q); }); sh.querySelectorAll('.group[data-kg]').forEach((g) => { const any = [...g.children].some((c) => !c.hidden); g.hidden = !any; const t = g.previousElementSibling; if (t) t.hidden = !any; }); };
  Object.assign(ST.act, {
    kPick: (el) => {
      const x = X(); const kind = el.dataset.k;
      if (kind === x.d.kind) { P.closeOverlays(); return; }
      if (!x.d.kind) { x.d = sampleFor(kind); x.orig = JSON.stringify({ kind: '', rows: [] }); x.failed = false; P.closeOverlays(); setTimeout(ST.rerender, 240); return; }
      P.openDialog({ title: `切换到「${ST.KITS[kind].t}」？`, msg: '当前玩法的材料会被替换', ok: '确认切换', then: { sta: 'kDoPick', k: kind } });
    },
    kDoPick: (el) => { const x = X(); x.d = sampleFor(el.dataset.k); x.failed = false; x.applied = false; P.closeOverlays(); setTimeout(ST.rerender, 240); },
    kSample: () => { const x = X(); if (!x.d.kind) { P.toast('请先选择一种玩法'); return; } P.closeOverlays(); P.openDialog({ title: '填入玩法样例？', msg: '当前材料会被样例替换', ok: '确认填入', then: { sta: 'kDoSample' } }); },
    kDoSample: () => { const x = X(); x.d = sampleFor(x.d.kind); x.failed = false; P.closeOverlays(); setTimeout(ST.rerender, 240); },
    kUndo: () => { const x = X(); P.closeOverlays(); if (JSON.stringify(x.d) === x.orig) { P.toast('没有未应用的修改'); return; } P.openDialog({ title: '撤销本次修改？', ok: '撤销修改', danger: true, then: { sta: 'kDoUndo' } }); },
    kDoUndo: () => { const x = X(); x.d = JSON.parse(x.orig); x.failed = false; P.closeOverlays(); setTimeout(ST.rerender, 240); },
    kAdd: () => { const x = X(); const k = ST.KITS[x.d.kind]; if (x.d.rows.length >= k.max) return; x.d.rows.push(R('', k.layout === 'classify' ? { grp: 'a' } : k.layout === 'mixer' ? { lvl: 1 } : {})); hard(); setTimeout(() => { const ins = document.querySelectorAll('#stack .screen:last-child [data-sti="kr"]'); const last = ins[ins.length - 1]; if (last) last.focus(); }, 80); },
    kDel: (el) => { P.openDialog({ title: '删除这一项？', ok: '删除', danger: true, then: { sta: 'kDoDel', i: el.dataset.i } }); },
    kDoDel: (el) => { const x = X(); x.d.rows.splice(+el.dataset.i, 1); P.closeOverlays(); setTimeout(hard, 200); },
    kOk: (el) => { const x = X(); const L = ST.KITS[x.d.kind].layout; const key = el.dataset.key; const i = +el.dataset.i; if (L === 'pair') { const on = !x.d.rows[i].ok; if (on && x.d.rows.filter((r) => r.ok).length >= 2) { P.toast('最多选 2 项'); return; } x.d.rows[i].ok = on; } else x.d.rows.forEach((r, j) => { r[key] = j === i; }); hard(); },
    kGrp: (el) => { const r = X().d.rows[+el.dataset.i]; r.grp = r.grp === 'b' ? 'a' : 'b'; hard(); },
    kLvl: (el) => { const r = X().d.rows[+el.dataset.i]; r.lvl = ((r.lvl || 0) + 1) % 4; hard(); },
    kMv: (el) => { const a = X().d.rows; const i = +el.dataset.i; const j = i + (+el.dataset.d); if (j < 0 || j >= a.length) return; const t = a[i]; a[i] = a[j]; a[j] = t; hard(); },
    kIcon: (el) => { X().d.icon = el.dataset.ic; hard(); },
    kCat: (el) => { X().d.cat = el.dataset.c; hard(); },
    kAddAns: (el) => { const x = X(); const c = x.d.rows[+el.dataset.i].t; if ([...(x.d.answer || '')].length >= 8) { P.toast('答案最多 8 字'); return; } x.d.answer = (x.d.answer || '') + c; hard(); },
    kAnsPop: () => { const x = X(); x.d.answer = [...(x.d.answer || '')].slice(0, -1).join(''); hard(); },
    kApply: (el) => {
      const x = X(); const v = validate(x.d);
      el.classList.add('busy'); el.textContent = '';
      setTimeout(() => { if (v) { x.failed = true; x.applied = false; P.toast(v.msg); } else { x.failed = false; x.applied = true; x.orig = JSON.stringify(x.d); const sc = ST.byId(x.sceneId); if (sc) sc.items = x.d.kind; if (P.haptic) P.haptic('success'); } ST.rerender(); }, 650);
    },
    pvSel: (el) => { const box = el.parentElement; box.querySelectorAll('.opt').forEach((b) => b.classList.toggle('sel', b === el)); },
    pvCell: (el) => { el.classList.toggle('sel'); },
    pvFlip: (el) => { el.style.transform = 'rotateY(180deg) scale(.9)'; setTimeout(() => { el.style.transform = ''; el.textContent = '✓'; }, 380); },
    pvGo: (el) => { el.textContent = '预览中 · 不会提交'; el.disabled = true; },
  });
})(window.Proto);
