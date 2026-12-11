/* gameplay · play kits (玩法). The game prototype has 44 kits (games.js / moregames.js / stopgames.js); the 24 below cover
   every inventory shot F42–F105 and are reused by play-session, poi-challenge, play-merchant and the kit gallery page.
   Every kit is live: select → confirm → correct / incorrect, hints, retries, rewards. All behaviour is delegated
   (data-gp) so the kits also work inside sheets. */
(function (P) {
  'use strict';
  const GP = P.gp; const esc = P.esc; const I = P.icon;
  const K = (GP.kits = {});
  const head = (k, title, icon) => `<div class="gameplay-kitk"><span>${esc(k)}</span>${icon ? I(icon, 16) : ''}</div>${title ? `<h3>${esc(title)}</h3>` : ''}`;
  const wrap = (key, inner, extra) => `<div class="gameplay-kit" data-kit="${key}"${extra || ''}>${inner}<div class="gameplay-kitout"></div></div>`;
  const out = (root) => root.querySelector('.gameplay-kitout');

  /* verdict + reward; play-session listens through GP.onKitDone */
  GP.kitVerdict = (root, ok, title, body, opts) => {
    const o = opts || {};
    const box = out(root);
    box.innerHTML = `<div class="gameplay-verdict"><div class="okm${ok ? '' : ' bad'}">${I(ok ? 'check' : 'xmark', 30)}</div><b style="font-size:19px">${esc(title || (ok ? '对了' : '再想想'))}</b>${body ? `<p class="gameplay-sub" style="margin:0;max-width:300px">${esc(body)}</p>` : ''}${ok && o.reward !== false ? `<div class="row" style="justify-content:center;gap:6px;margin-top:4px">${GP.pill('+' + (o.points || 30) + ' 解谜分', 'gold')}${o.item ? GP.pill('获得 ' + esc(o.item), 'green') : ''}</div>` : ''}${ok ? `<button class="btn primary" style="margin-top:10px" data-gp="kit-continue">继续</button>` : `<button class="btn secondary small" style="margin-top:6px" data-gp="kit-retry">重新作答</button>`}</div>`;
    if (ok) GP.haptic();
    root.dataset.result = ok ? 'ok' : 'bad';
    if (GP.onKitDone && ok) GP.onKitDone(root, o);
  };
  GP.on('kit-continue', (el) => { const root = GP.scope(el); const nx = el.closest('[data-kit-next]'); if (nx) { P.closeOverlays(); P.nav.setState(nx.dataset.kitNext); return; } if (GP.onKitContinue) GP.onKitContinue(root); else { P.closeOverlays(); P.toast('已记在你的收藏里'); } });
  GP.on('kit-retry', (el) => { const root = GP.scope(el); out(root).innerHTML = ''; root.querySelectorAll('.gameplay-opt').forEach((b) => b.classList.remove('bad', 'ok', 'sel')); root.dataset.result = ''; });
  GP.on('kit-hint', (el) => {
    const root = GP.scope(el); const hs = JSON.parse(root.dataset.hints || '[]'); const lv = Math.min((+root.dataset.hlv || 0) + 1, hs.length); root.dataset.hlv = lv;
    root.querySelector('.gameplay-hints').innerHTML = `<div class="gameplay-hint">提示 ${lv}/${hs.length}　${esc(hs[lv - 1] || '')}</div>`;
    if (lv >= hs.length) el.textContent = '实在解不出，揭示答案', el.dataset.gp = 'kit-reveal';
  });
  GP.on('kit-reveal', (el) => { const root = GP.scope(el); const ok = root.querySelector('.gameplay-opt[data-ok="1"]'); if (ok) { ok.classList.add('ok'); } GP.kitVerdict(root, true, '看了答案', root.dataset.fail || '这一站记为「看了答案」，解谜分减半。', { points: 15 }); });
  const hintRow = (hints) => hints && hints.length ? `<div class="gameplay-hints"></div><div class="row" style="gap:16px;margin:6px 0"><button class="link" style="background:none;border:0;color:var(--ink2);cursor:pointer;font-size:14px" data-gp="kit-hint">要个提示</button><span class="gameplay-sub">当前最高 90 解谜分</span></div>` : '';

  /* ---------- 问答 ---------- */
  K.qa = { name: '选项问答', cat: '问答', ref: 'F44-game-choice-answer', render: (d) => {
    const q = d || { title: '外滩海关大楼顶上的大钟，每到整点会敲响哪首曲子？', options: [{ t: '《东方红》', ok: true, fb: '对，1966 年起报时曲改为《东方红》，2003 年后整点又响起它。' }, { t: '《茉莉花》', ok: false, fb: '《茉莉花》是很多城市的报时曲，但不是海关大楼。' }, { t: '《威斯敏斯特》钟声', ok: false, fb: '建成时确实用它，后来换掉了。' }], hints: ['想想 1966 年。'] };
    return wrap('qa', `${head('选项问答', q.title, 'bubble')}${q.lead ? `<p class="gameplay-sub" style="margin:-6px 0 12px">${esc(q.lead)}</p>` : ''}${q.options.map((o, i) => `<button class="gameplay-opt" data-gp="qa-pick" data-ok="${o.ok ? 1 : 0}" data-fb="${esc(o.fb || '')}"><span class="o">${'ABCD'[i]}</span>${esc(o.t)}</button>`).join('')}${hintRow(q.hints)}<button class="btn primary" style="margin-top:6px" data-gp="qa-confirm">确认</button>`, ` data-hints='${esc(JSON.stringify(q.hints || []))}' data-pass="${esc(q.pass || '')}" data-fail="${esc(q.fail || '')}"`);
  } };
  GP.on('qa-pick', (el) => { const root = GP.scope(el); if (root.dataset.result === 'ok') return; root.querySelectorAll('.gameplay-opt').forEach((b) => b.classList.toggle('sel', b === el)); root.querySelectorAll('.gameplay-opt.bad').forEach((b) => b.classList.remove('bad')); out(root).innerHTML = ''; });
  GP.on('qa-confirm', (el) => {
    const root = GP.scope(el); const sel = root.querySelector('.gameplay-opt.sel');
    if (!sel) return P.toast('先选一个选项');
    const ok = sel.dataset.ok === '1'; sel.classList.add(ok ? 'ok' : 'bad');
    const tries = (+root.dataset.tries || 0) + 1; root.dataset.tries = tries;
    GP.kitVerdict(root, ok, ok ? '对了' : '还差一点', ok ? (root.dataset.pass || sel.dataset.fb) : (sel.dataset.fb || root.dataset.fail || '再想想，答案就在附近'), { item: ok && tries === 1 ? '一张旧明信片' : null, points: tries === 1 ? 90 : 60 });
  });

  K.type = { name: '文字问答', cat: '问答', ref: 'F42-game-text-answer', render: (d) => wrap('type', `${head('文字问答', (d && d.title) || '石库门的“石库”指的是门框的什么材料？打一个字。', 'bubble')}<input class="gameplay-input" placeholder="把你找到的字填在这里" aria-label="答案">${hintRow(['传统上海民居大门外圈用坚固的条石围框。', '“库”是“箍”的谐音。'])}<button class="btn primary" style="margin-top:12px" data-gp="type-submit">提交</button>`, ` data-answer="${esc((d && d.answer) || '石')}" data-hints='["传统上海民居大门外圈用坚固的条石围框。","“库”是“箍”的谐音。"]'`) };
  GP.on('type-submit', (el) => {
    const root = GP.scope(el); const v = root.querySelector('input').value.trim();
    if (!v) return P.toast('先写下答案');
    const ok = v.includes(root.dataset.answer);
    if (!ok) { const cd = 5; el.disabled = true; let n = cd; el.textContent = n + ' 秒后重试'; const t = setInterval(() => { n -= 1; if (n <= 0) { clearInterval(t); el.disabled = false; el.textContent = '提交'; } else el.textContent = n + ' 秒后重试'; }, 1000); }
    GP.kitVerdict(root, ok, ok ? '对了' : '线索核对冷却中', ok ? '“石箍门”——大门外圈的那副石框。' : '线索核对冷却中，5 秒后可再次提交');
  });

  K.photo = { name: '拍照打卡', cat: '挑战', ref: 'F43-game-photo-proof', render: (d) => wrap('photo', `${head('拍照打卡', (d && d.title) || '永嘉路街角 · 红砖与路牌留影', 'camera')}<p class="gameplay-sub" style="margin:-4px 0 12px">${esc((d && d.note) || '站在交叉口公共人行道，拍下路牌、红砖老院墙或洋房门头等固定建筑')}</p><div class="gameplay-shot" style="height:220px;border-radius:18px;background:repeating-linear-gradient(45deg,rgba(255,255,255,.05) 0 10px,transparent 10px 20px);display:grid;place-items:center;border:1.5px dashed rgba(255,255,255,.2)"><div style="text-align:center">${I('camera', 34)}<div class="gameplay-sub">${esc((d && d.req) || '画面包含路牌或红砖墙')}</div></div></div><div class="row" style="margin-top:12px"><button class="btn secondary" data-gp="photo-take">拍照上传</button><button class="btn primary" data-gp="photo-submit" disabled style="opacity:.5">提交</button></div>`) };
  GP.on('photo-take', (el) => {
    const root = GP.scope(el); const s = root.querySelector('.gameplay-shot'); el.classList.add('busy'); el.textContent = '';
    setTimeout(() => { el.classList.remove('busy'); el.textContent = '重新拍摄'; s.style.background = 'url(assets/gameplay/ch-9914611.jpg) center/cover'; s.innerHTML = ''; const sub = root.querySelector('[data-gp="photo-submit"]'); sub.disabled = false; sub.style.opacity = 1; root.dataset.shots = (+root.dataset.shots || 0) + 1; }, 700);
  });
  GP.on('photo-submit', (el) => { const root = GP.scope(el); el.classList.add('busy'); setTimeout(() => { el.classList.remove('busy'); const ok = (+root.dataset.shots || 0) >= 1 && !(root.dataset.reject === '1' && (+root.dataset.shots) < 2); GP.kitVerdict(root, ok, ok ? '照片已通过' : '还差一点', ok ? '红砖配梧桐，开场仪式感有了。' : '画面里没看到路牌，请重新拍摄照片', { item: ok ? '街角明信片' : null }); }, 900); });

  K.scan = { name: '扫码参与', cat: '营销', ref: 'F45-game-qr-scan', render: () => wrap('scan', `${head('扫码参与', '扫描现场的二维码', 'qr')}<div style="height:240px;border-radius:20px;background:#111;position:relative;overflow:hidden;display:grid;place-items:center"><div style="width:170px;height:170px;border:3px solid rgba(255,255,255,.8);border-radius:20px"></div><i style="position:absolute;left:20%;right:20%;height:2px;background:#30D158;top:30%;animation:gameplay-draw 1.5s linear infinite alternate"></i></div><p class="gameplay-sub">扫完即完成，没有限时、没有次数。</p><button class="btn primary" data-gp="scan-go">扫码</button>`) };
  GP.on('scan-go', (el) => { const root = GP.scope(el); el.textContent = '扫描中…'; el.classList.add('busy'); setTimeout(() => { el.classList.remove('busy'); el.textContent = '扫码'; GP.kitVerdict(root, true, '已到达', '扫到了这一站的二维码', { points: 20 }); }, 1000); });

  /* ---------- 推理 ---------- */
  K.branch = { name: '分支剧情', cat: '问答', ref: 'F48-advanced-branch', render: (d) => {
    const k = d || { start: 's', steps: { s: { title: '门楼下的十分钟之约', body: '三种告别都轻柔体面，选一个最符合你心意的收尾吧。', opts: [{ t: '今天不用猫主持', next: 'a' }, { t: '她自己定了时间', next: 'b' }, { t: '三条不用回的消息', next: 'c' }] }, a: { title: '结局 · 今天不用猫主持', body: '四点二十，门楼底下不用胖猫当借口。', end: true }, b: { title: '结局 · 她自己定了时间', body: '群里冒出一排“早就等着你开口啦”。', end: true }, c: { title: '结局 · 三条不用回的消息', body: '她把三条消息一条一条看完。', end: true } } };
    const s = k.steps[k.start];
    return wrap('branch', `${head('分支剧情', s.title, 'route')}<p class="gameplay-p" style="font-size:15px">${esc(s.body)}</p>${s.opts.map((o) => `<button class="gameplay-opt" data-gp="branch-go" data-next="${esc(o.next)}"><span class="o">${I('chev', 12)}</span>${esc(o.t)}</button>`).join('')}<p class="gameplay-sub">不判对错，所以没有次数、没有对错色。</p>`, ` data-steps='${esc(JSON.stringify(k.steps))}'`);
  } };
  GP.on('branch-go', (el) => {
    const root = GP.scope(el); const steps = JSON.parse(root.dataset.steps); const s = steps[el.dataset.next];
    if (!s) return;
    if (s.end || !s.opts || !s.opts.length) { root.querySelectorAll('.gameplay-opt').forEach((b) => { b.disabled = true; b.classList.toggle('sel', b === el); }); GP.kitVerdict(root, true, s.title, s.body, { points: 30, item: s.label || null }); return; }
    root.querySelector('h3').textContent = s.title; root.querySelector('.gameplay-p').textContent = s.body;
    root.querySelectorAll('.gameplay-opt').forEach((b) => b.remove());
    root.querySelector('.gameplay-p').insertAdjacentHTML('afterend', s.opts.map((o) => `<button class="gameplay-opt" data-gp="branch-go" data-next="${esc(o.next)}"><span class="o">›</span>${esc(o.t)}</button>`).join(''));
  });

  K.sort = { name: '排序', cat: '推理', ref: null, render: () => wrap('sort', `${head('排序', '按年代从早到晚排好', 'filter')}<div class="gameplay-sortlist">${[['东方明珠落成', 1994], ['外滩开埠', 1843], ['大世界开业', 1917], ['国际饭店落成', 1934]].map(([t, y], i) => `<div class="gameplay-sortrow" data-y="${y}"><b>${i + 1}</b><span>${t} ${y}</span><button data-gp="sort-up" aria-label="上移">↑</button><button data-gp="sort-down" aria-label="下移">↓</button></div>`).join('')}</div><button class="btn primary" style="margin-top:6px" data-gp="sort-ok">确认顺序</button>`) };
  const renum = (list) => [...list.children].forEach((r, i) => { r.querySelector('b').textContent = i + 1; });
  GP.on('sort-up', (el) => { const r = el.closest('.gameplay-sortrow'); if (r.previousElementSibling) r.parentNode.insertBefore(r, r.previousElementSibling); renum(r.parentNode); });
  GP.on('sort-down', (el) => { const r = el.closest('.gameplay-sortrow'); if (r.nextElementSibling) r.parentNode.insertBefore(r.nextElementSibling, r); renum(r.parentNode); });
  GP.on('sort-ok', (el) => { const root = GP.scope(el); const ys = [...root.querySelectorAll('.gameplay-sortrow')].map((r) => +r.dataset.y); const ok = ys.every((y, i) => !i || ys[i - 1] <= y); GP.kitVerdict(root, ok, ok ? '顺序对了' : '顺序不对', ok ? '1843 → 1917 → 1934 → 1994' : '还有 ' + ys.filter((y, i) => i && ys[i - 1] > y).length + ' 处颠倒'); });

  K.match = { name: '连线', cat: '推理', ref: null, render: () => wrap('match', `${head('连线', '把旧路名和今天的路名配起来', 'route')}<div class="row" style="align-items:flex-start;gap:10px"><div style="flex:1">${['霞飞路', '福开森路', '贝当路'].map((t, i) => `<button class="gameplay-opt" data-gp="match-l" data-k="${i}">${t}</button>`).join('')}</div><div style="flex:1">${[['衡山路', 2], ['淮海中路', 0], ['武康路', 1]].map(([t, k]) => `<button class="gameplay-opt" data-gp="match-r" data-k="${k}">${t}</button>`).join('')}</div></div><button class="btn primary" data-gp="match-ok">提交</button>`) };
  GP.on('match-l', (el) => { const root = GP.scope(el); root.querySelectorAll('[data-gp="match-l"]').forEach((b) => b.classList.toggle('sel', b === el)); });
  GP.on('match-r', (el) => {
    const root = GP.scope(el); const l = root.querySelector('[data-gp="match-l"].sel'); if (!l) return P.toast('先点左边一项');
    const n = (+root.dataset.n || 0) + 1; root.dataset.n = n;
    [l, el].forEach((b) => { b.classList.remove('sel'); b.dataset.pair = n; b.querySelector('.o') || b.insertAdjacentHTML('afterbegin', `<span class="o" style="opacity:1">${n}</span>`); b.disabled = true; });
    l.dataset.ok = l.dataset.k === el.dataset.k ? '1' : '0';
  });
  GP.on('match-ok', (el) => { const root = GP.scope(el); const ls = [...root.querySelectorAll('[data-gp="match-l"]')]; if (ls.some((b) => !b.dataset.pair)) return P.toast('还有没连上的'); const ok = ls.every((b) => b.dataset.ok === '1'); GP.kitVerdict(root, ok, ok ? '全部连对' : '有连错的', ok ? '霞飞路=淮海中路，福开森路=武康路，贝当路=衡山路' : '点「重新作答」再连一次'); if (!ok) root.querySelectorAll('[data-pair]').forEach((b) => { b.disabled = false; delete b.dataset.pair; const o = b.querySelector('.o'); if (o) o.remove(); }); });

  K.classify = { name: '分类', cat: '推理', ref: null, render: () => wrap('classify', `${head('分类', '每条证据归到一个人', 'filter')}${['扇骨磨得发亮的折扇', '钴蓝色水彩痕', '毛笔字启事'].map((t, i) => `<div class="gameplay-card" style="margin-bottom:8px;padding:12px"><div style="margin-bottom:8px">${t}</div>${P.ui.chips(['周伯', '林眠', '小苏']).replace('class="chips"', `class="chips" style="padding:0;margin:0" data-ans="${[0, 1, 0][i]}"`)}</div>`).join('')}<button class="btn primary" data-gp="classify-ok">提交</button>`) };
  GP.on('classify-ok', (el) => { const root = GP.scope(el); const ok = [...root.querySelectorAll('.chips')].every((c) => [...c.children].findIndex((b) => b.classList.contains('sel')) === +c.dataset.ans); GP.kitVerdict(root, ok, ok ? '分对了' : '有一条分错了', ok ? '折扇和毛笔字都是周伯的笔路。' : '再看看毛笔字的笔路。'); });

  K.hangman = { name: '逐字猜词', cat: '问答', ref: null, render: () => wrap('hangman', `${head('逐字猜词', '弄堂口那块牌子上写的是什么？', 'pencil')}<div class="row" style="justify-content:center;gap:8px;margin:10px 0 16px">${['步', '', '里'].map((c) => `<div style="width:56px;height:64px;border-radius:12px;background:${c ? 'rgba(255,255,255,.14)' : 'transparent'};border:2px ${c ? 'solid transparent' : 'dashed rgba(255,255,255,.4)'};display:grid;place-items:center;font:700 28px var(--sysd)" class="${c ? '' : 'gameplay-blank'}">${c}</div>`).join('')}</div><div class="row" style="flex-wrap:wrap;gap:8px;justify-content:center">${['高', '成', '慎', '嘉', '安'].map((c) => `<button class="btn secondary small" style="width:52px" data-gp="hang-pick">${c}</button>`).join('')}</div>`) };
  GP.on('hang-pick', (el) => { const root = GP.scope(el); const b = root.querySelector('.gameplay-blank'); b.textContent = el.textContent; const ok = el.textContent === '高'; GP.kitVerdict(root, ok, ok ? '步高里' : '不是这个字', ok ? '1930 年建成，中法双语牌楼。' : '提示：步步高升。'); });

  K.accusation = { name: '指认', cat: '推理', ref: null, render: () => wrap('accusation', `${head('指认结案', '三张启事，是谁先贴的？', 'person')}<div class="gameplay-g2" style="grid-template-columns:repeat(3,1fr)">${[['周伯', '“顺路就是顺路。”'], ['林眠', '“它答应过要来的。”'], ['小苏', '“我只是来送猫粮。”']].map(([n, q], i) => `<button class="gameplay-opt" style="flex-direction:column;align-items:flex-start;min-height:120px" data-gp="acc-pick" data-ok="${i === 0 ? 1 : 0}"><b>${n}</b><span class="gameplay-sub">${q}</span></button>`).join('')}</div><p class="gameplay-sub">已获证词 3 条 · 指认后不能更改</p><button class="btn primary" data-gp="acc-go">指认</button>`) };
  GP.on('acc-pick', (el) => { GP.scope(el).querySelectorAll('.gameplay-opt').forEach((b) => b.classList.toggle('sel', b === el)); });
  GP.on('acc-go', (el) => { const root = GP.scope(el); const s = root.querySelector('.gameplay-opt.sel'); if (!s) return P.toast('先选一个人'); if (el.dataset.sure !== '1') { el.dataset.sure = '1'; el.textContent = '确认指认 ' + s.querySelector('b').textContent + '？'; return; } GP.kitVerdict(root, s.dataset.ok === '1', s.dataset.ok === '1' ? '真相大白' : '指认错了', s.dataset.ok === '1' ? '扇面上的毛笔字，和右边那张启事是一个笔路。' : '他有不在场的理由。'); el.dataset.sure = '0'; el.textContent = '指认'; });

  /* ---------- 互动 ---------- */
  K.estimate = { name: '猜数字', cat: '互动', ref: null, render: () => wrap('estimate', `${head('猜数字', '步高里一共有多少户人家？', 'info')}<div class="gameplay-lcd gameplay-est">80</div><input type="range" min="10" max="200" value="80" style="width:100%" data-gp-range aria-label="估计数量"><p class="gameplay-sub">答案与容差都不下发 · 明天 10:00 揭晓</p><button class="btn primary" data-gp="est-go">押这个数</button>`) };
  document.addEventListener('input', (e) => { if (e.target.matches('[data-gp-range]')) { const r = GP.scope(e.target); r.querySelector('.gameplay-est').textContent = e.target.value; } });
  GP.on('est-go', (el) => { const root = GP.scope(el); el.disabled = true; out(root).innerHTML = `<div class="gameplay-verdict"><b>已押 ${root.querySelector('.gameplay-est').textContent} 户</b><p class="gameplay-sub">竞猜不当场出结果，揭晓后通知你。</p><button class="btn primary" data-gp="kit-continue">好</button></div>`; GP.onKitDone && GP.onKitDone(root, {}); });

  K.random = { name: '抽卡', cat: '互动', ref: 'F47-advanced-random', render: () => wrap('random', `${head('城市随机卡', '翻开一张，照着做', 'sparkle')}<div class="gameplay-flip" style="height:240px"><div class="in" style="height:100%"><div class="face gameplay-card" style="height:100%;display:grid;place-items:center;background:#0A84FF;color:#fff;font:800 28px var(--sysd)">？</div><div class="back gameplay-card" style="height:100%;background:#FFD60A;color:#000"><div class="gameplay-k" style="color:#000">行动</div><h3 class="gameplay-randt">去找一扇蓝色的门</h3><p class="gameplay-randb">拍下它，再找一个同行者交换一个发现。</p></div></div></div><button class="btn primary" style="margin-top:14px" data-gp="rand-go">翻开一张</button><p class="gameplay-sub gameplay-randn">已翻开 0 / 2</p>`) };
  const CARDS = [['去找一扇蓝色的门', '拍下它，再找一个同行者交换一个发现。', '#FFD60A'], ['问一位店主一个问题', '问他这条街以前叫什么。', '#FF453A'], ['数一数梧桐', '从这里到下一个路口有几棵？', '#0A84FF']];
  GP.on('rand-go', (el) => { const root = GP.scope(el); const n = (+root.dataset.n || 0); if (n >= 2) return GP.kitVerdict(root, true, '两张都翻过了', '得分 40', { points: 40 }); const f = root.querySelector('.gameplay-flip'); const c = CARDS[n % 3]; f.classList.remove('on'); setTimeout(() => { root.querySelector('.gameplay-randt').textContent = c[0]; root.querySelector('.gameplay-randb').textContent = c[1]; root.querySelector('.back').style.background = c[2]; f.classList.add('on'); }, 200); root.dataset.n = n + 1; root.querySelector('.gameplay-randn').textContent = `已翻开 ${n + 1} / 2`; if (n + 1 === 2) el.textContent = '完成'; });

  K.bingo = { name: '九宫格', cat: '互动', ref: null, render: () => wrap('bingo', `${head('九宫格', '走到一处点亮一格，连成一线就换奖', 'qr')}<div class="gameplay-grid3">${['永嘉路', '慎成里', '嘉澜庭', '襄阳南路', '步高里', '建国西路', '陕西南路', '衡山路', '复兴中路'].map((t, i) => `<button class="gameplay-cellb${[0, 1, 4].includes(i) ? ' on' : ''}" data-gp="bingo-cell" data-i="${i}"><small>0${i + 1}</small>${t}</button>`).join('')}</div><p class="gameplay-sub" style="text-align:center">演示：点一格 = 走到那里</p>`) };
  GP.on('bingo-cell', (el) => {
    const root = GP.scope(el); el.classList.toggle('on'); const on = [...root.querySelectorAll('.gameplay-cellb')].map((b) => b.classList.contains('on'));
    const L = [[0, 1, 2], [3, 4, 5], [6, 7, 8], [0, 3, 6], [1, 4, 7], [2, 5, 8], [0, 4, 8], [2, 4, 6]];
    if (L.some((l) => l.every((i) => on[i]))) GP.kitVerdict(root, true, '连成一线', '凭这一屏去柜台换奖', { item: '城市徽章' }); else out(root).innerHTML = '';
  });

  K.note = { name: '留言', cat: '互动', ref: null, render: () => wrap('note', `${head('留言', '给下一个路过的人留一句', 'pencil')}<div class="gameplay-notes">${['猫在三号门口晒太阳。', '慎成里的阿婆人很好。'].map((t) => `<div class="gameplay-card" style="padding:10px 12px;margin-bottom:6px;font-size:14px">${t}</div>`).join('')}</div>${P.ui.chips(['到此一游', '这里很安静', '猫猫好胖'])}<textarea class="gameplay-input" placeholder="写一句只属于你的话" maxlength="60"></textarea><button class="btn primary" style="margin-top:10px" data-gp="note-go">留下</button>`) };
  GP.on('note-go', (el) => { const root = GP.scope(el); const t = root.querySelector('textarea').value.trim() || (root.querySelector('.chips .sel') || {}).textContent; if (!t) return P.toast('先写一句'); root.querySelector('.gameplay-notes').insertAdjacentHTML('afterbegin', `<div class="gameplay-card gameplay-rise" style="padding:10px 12px;margin-bottom:6px;font-size:14px;border:1px solid #30D158">${esc(t)}<span class="gameplay-sub"> · 刚刚</span></div>`); root.querySelector('textarea').value = ''; GP.kitVerdict(root, true, '留言已贴上', '后面的人会看到它', { points: 10 }); });

  K.pref = { name: '偏好题组', cat: '互动', ref: 'F46-game-preference-quiz', render: () => wrap('pref', `${head('装机校准 1 / 3', '今天你更想要哪一种下午？')}${['安静坐着', '一直在走', '和人聊天'].map((t) => `<button class="gameplay-opt" data-gp="pref-pick"><span class="o"></span>${t}</button>`).join('')}<button class="btn primary" data-gp="pref-next">下一步</button>`) };
  GP.on('pref-pick', (el) => { GP.scope(el).querySelectorAll('.gameplay-opt').forEach((b) => b.classList.toggle('sel', b === el)); });
  GP.on('pref-next', (el) => { const root = GP.scope(el); if (!root.querySelector('.sel')) return P.toast('先选一个'); const n = (+root.dataset.n || 1) + 1; root.dataset.n = n; if (n > 3) { GP.kitVerdict(root, true, '收下本站建议', '慢一点，坐在口袋广场的长椅上。', { reward: false }); return; } root.querySelector('.gameplay-kitk span').textContent = `装机校准 ${n} / 3`; root.querySelector('h3').textContent = ['', '', '你更愿意走哪条路？', '要不要带上一个人？'][n]; root.querySelectorAll('.gameplay-opt').forEach((b) => b.classList.remove('sel')); });

  K.coop = { name: '多人协作', cat: '互动', ref: 'F49-advanced-multiplayer', render: () => wrap('coop', `${head('多人协作 · 第 2 / 3 轮', '三个人各拿一块碎片')}${[['我', '侦察员', true], ['林野', '记录员', true], ['阿青', '解码员', false]].map(([n, r, d]) => `<div class="gameplay-kv"><b>${n} <span class="gameplay-sub">· ${r}</span></b><span>${d ? '已完成本轮' : '等待中…'}</span></div>`).join('')}<button class="btn primary" style="margin-top:12px" data-gp="coop-go">提醒阿青</button>`) };
  GP.on('coop-go', (el) => { const root = GP.scope(el); el.classList.add('busy'); setTimeout(() => { el.classList.remove('busy'); root.querySelectorAll('.gameplay-kv span')[2].textContent = '已完成本轮'; GP.kitVerdict(root, true, '本轮协作完成', '三块碎片拼出了下一站的方向', { points: 40 }); }, 1200); });

  K.board = { name: '排行榜', cat: '互动', ref: 'F50-advanced-leaderboard', render: () => wrap('board', `${head('本局榜单', '同行者榜')}${[['第一队', 320], ['河岸队', 280], ['我们', 240]].map(([n, s], i) => `<div class="gameplay-kv"><b>${i + 1} · ${n}</b><span>${s} 分</span></div>`).join('')}<p class="gameplay-sub">当前得分 240 · 再答对一站就能超过河岸队</p><button class="btn secondary" data-gp="kit-continue">知道了</button>`) };

  /* ---------- 挑战 ---------- */
  K.reaction = { name: '变色就点', cat: '挑战', ref: null, render: () => wrap('reaction', `${head('变色就点', '屏幕一变色就点', 'sparkle')}<div class="gameplay-react wait" data-gp="react-tap">点一下开始</div><p class="gameplay-sub" style="text-align:center">三轮 · <span class="gameplay-rr">0</span> / 3</p>`) };
  GP.on('react-tap', (el) => {
    const root = GP.scope(el); const st = el.dataset.st || 'idle';
    if (st === 'idle' || st === 'shown') { el.className = 'gameplay-react'; el.textContent = '等变绿…'; el.dataset.st = 'wait'; clearTimeout(root._t); root._t = setTimeout(() => { el.classList.add('go'); el.textContent = '点！'; el.dataset.st = 'go'; root._t0 = performance.now(); }, 900 + Math.random() * 1600); }
    else if (st === 'wait') { clearTimeout(root._t); el.className = 'gameplay-react wait'; el.textContent = '太早了，再来'; el.dataset.st = 'idle'; }
    else if (st === 'go') { const ms = Math.round(performance.now() - root._t0); const r = (+root.dataset.r || 0) + 1; root.dataset.r = r; root.querySelector('.gameplay-rr').textContent = r; el.className = 'gameplay-react wait'; el.textContent = ms + ' 毫秒 · 再点一次'; el.dataset.st = 'shown'; if (r >= 3) { el.dataset.st = 'done'; GP.kitVerdict(root, true, '三轮完成', '最好成绩 ' + ms + ' 毫秒'); } }
  });
  K.stopwatch = { name: '精准停表', cat: '挑战', ref: null, render: () => wrap('stopwatch', `${head('精准停表', '停在 10.00 秒', 'gp-timer')}<div class="gameplay-lcd gameplay-sw">0.00</div><p class="gameplay-sub" style="text-align:center">容差 ±0.20 秒 · 还能停 3 次</p><button class="btn primary" data-gp="sw-go">开始</button>`) };
  GP.on('sw-go', (el) => {
    const root = GP.scope(el); const lcd = root.querySelector('.gameplay-sw');
    if (!root._run) { root._t0 = performance.now(); root._run = setInterval(() => { const v = (performance.now() - root._t0) / 1000; lcd.textContent = v < 3 ? v.toFixed(2) : '?.??'; }, 30); el.textContent = '停'; return; }
    clearInterval(root._run); root._run = null; const v = (performance.now() - root._t0) / 1000; lcd.textContent = v.toFixed(2); el.textContent = '再来';
    const ok = Math.abs(v - 10) <= 0.2; const left = (root.dataset.left ? +root.dataset.left : 3) - 1; root.dataset.left = left; root.querySelector('.gameplay-sub').textContent = `容差 ±0.20 秒 · 还能停 ${left} 次`;
    GP.kitVerdict(root, ok, ok ? '正中！' : '差了 ' + Math.abs(v - 10).toFixed(2) + ' 秒', ok ? v.toFixed(2) + ' 秒' : (left > 0 ? '再试一次' : '次数用完了'));
  });
  K.countdown = { name: '倒计时', cat: '挑战', ref: null, render: () => wrap('countdown', `${head('倒计时', '60 秒内找到三个红色邮筒', 'gp-timer')}<div class="gameplay-lcd gameplay-cd" style="background:#F8F8F8;color:#000;border-radius:20px">60</div><div class="row" style="margin-top:12px"><button class="btn secondary" data-gp="cd-found">找到一个 (0/3)</button><button class="btn primary" data-gp="cd-go">开始</button></div>`) };
  GP.on('cd-go', (el) => { const root = GP.scope(el); if (root._t) return; let n = 60; el.disabled = true; root._t = setInterval(() => { n -= 3; root.querySelector('.gameplay-cd').textContent = Math.max(0, n); if (n <= 0) { clearInterval(root._t); GP.kitVerdict(root, false, '时间到', '找到 ' + (+root.dataset.f || 0) + ' / 3 个'); } }, 300); });
  GP.on('cd-found', (el) => { const root = GP.scope(el); const f = (+root.dataset.f || 0) + 1; root.dataset.f = f; el.textContent = `找到一个 (${f}/3)`; if (f >= 3) { clearInterval(root._t); GP.kitVerdict(root, true, '三个都找到了', '剩余 ' + root.querySelector('.gameplay-cd').textContent + ' 秒'); } });
  K.walk = { name: '计步挑战', cat: '挑战', ref: null, render: () => wrap('walk', `${head('计步挑战', '还差多少步')}<div class="gameplay-lcd gameplay-steps" style="color:#FFB340;background:#1a1200;border-radius:18px;text-shadow:0 0 12px #FF9F0A">1200</div><p class="gameplay-sub" style="text-align:center">目标是商家配的，玩家改不得 · 低碳 +12 g</p><button class="btn primary" data-gp="walk-go">同步微信运动</button>`) };
  GP.on('walk-go', (el) => { const root = GP.scope(el); const s = root.querySelector('.gameplay-steps'); const v = Math.max(0, (+s.textContent) - 400); GP.countUp(s, v, 600); if (v <= 0) setTimeout(() => GP.kitVerdict(root, true, '走够了', '一共走了 1200 步'), 650); else P.toast('又走了 400 步'); });
  K.compass = { name: '罗盘指向', cat: '挑战', ref: null, render: () => wrap('compass', `${head('罗盘指向', '朝外滩的方向转身', 'compass')}<div style="width:200px;height:200px;border-radius:50%;margin:10px auto;border:2px solid rgba(255,255,255,.3);position:relative;display:grid;place-items:center"><b style="position:absolute;top:8px">N</b><i class="gameplay-needle" style="width:4px;height:80px;background:linear-gradient(#FF453A 50%,#fff 50%);border-radius:2px;transition:transform .6s var(--spring)"></i></div><p class="gameplay-sub" style="text-align:center">转动手机 · 注意脚下和车辆</p><button class="btn primary" data-gp="compass-go">开始</button>`) };
  GP.on('compass-go', (el) => { const root = GP.scope(el); const n = root.querySelector('.gameplay-needle'); const a = (+root.dataset.a || 0) + 40; root.dataset.a = a; n.style.transform = `rotate(${a}deg)`; el.textContent = '再转一点'; if (a >= 120) GP.kitVerdict(root, true, '已对准', '你已经对准过这个方向了'); });
  K.d20 = { name: 'D20 三档难度', cat: '决定', ref: null, render: () => wrap('d20', `${head('D20 检定', '翻过院墙看一眼（难度 12）', 'gp-dice')}${P.ui.chips(['简单 DC 8', '普通 DC 12', '困难 DC 16'], 1)}<div style="margin:16px 0">${GP.d20(20)}</div><button class="btn primary" data-gp="d20-go">掷骰</button>`) };
  GP.on('d20-go', (el) => { const root = GP.scope(el); const d = root.querySelector('.gameplay-d20'); const dc = [8, 12, 16][[...root.querySelectorAll('.chips button')].findIndex((b) => b.classList.contains('sel'))]; const n = 1 + Math.floor(Math.random() * 20); GP.rollAnim(d, () => { d.querySelector('b').textContent = n; d.classList.toggle('lost', n < dc); GP.kitVerdict(root, n >= dc, n >= dc ? '成了' : '没过', `掷出 ${n}，需要 ≥ ${dc}`); }); });

  /* ---------- 决定 ---------- */
  K.dice = { name: '掷骰子', cat: '决定', ref: null, render: () => wrap('dice', `${head('掷骰子', '掷到几，就做第几件事', 'gp-dice')}<div class="row" style="justify-content:center;gap:18px;margin:18px 0" data-gp="dice-go">${GP.d6(3)}${GP.d6(4)}</div><div class="gameplay-g2" style="grid-template-columns:repeat(3,1fr);font-size:12px">${['2–3 买一杯咖啡', '4–5 拍一扇窗', '6–7 问路一次', '8–9 找一只猫', '10–11 唱一句', '12 请同行吃糖'].map((t) => `<div class="gameplay-card" style="padding:8px">${t}</div>`).join('')}</div><button class="btn primary" style="margin-top:12px" data-gp="dice-go">掷骰子</button>`) };
  GP.on('dice-go', (el) => { const root = GP.scope(el); const ds = root.querySelectorAll('.gameplay-d6'); const a = 1 + Math.floor(Math.random() * 6), b = 1 + Math.floor(Math.random() * 6); ds.forEach((d) => d.classList.add('gameplay-rolling')); setTimeout(() => { ds[0].outerHTML = GP.d6(a); root.querySelectorAll('.gameplay-d6')[1].outerHTML = GP.d6(b); GP.kitVerdict(root, true, '点数和 ' + (a + b), '照着格子做吧', { reward: false }); }, GP.reduced() ? 100 : 900); });
  K.coin = { name: '抛硬币', cat: '决定', ref: null, render: () => wrap('coin', `${head('抛硬币', '正面左转，反面右转', 'sparkle')}<div class="gameplay-coin" data-gp="coin-go">?</div><div class="row" style="margin-top:14px"><div class="gameplay-card" style="flex:1;text-align:center">正面 · 左转去慎成里</div><div class="gameplay-card" style="flex:1;text-align:center">反面 · 右转去嘉澜庭</div></div><button class="btn primary" style="margin-top:12px" data-gp="coin-go">抛</button>`) };
  GP.on('coin-go', (el) => { const root = GP.scope(el); const c = root.querySelector('.gameplay-coin'); c.classList.remove('flip'); void c.offsetWidth; c.classList.add('flip'); const h = Math.random() < 0.5; setTimeout(() => { c.textContent = h ? '正' : '反'; GP.kitVerdict(root, true, h ? '正面' : '反面', h ? '左转去慎成里' : '右转去嘉澜庭', { reward: false }); }, GP.reduced() ? 50 : 900); });

  GP.KIT_ORDER = ['qa', 'type', 'branch', 'hangman', 'sort', 'match', 'classify', 'accusation', 'estimate', 'random', 'bingo', 'note', 'pref', 'coop', 'board', 'photo', 'scan', 'reaction', 'stopwatch', 'countdown', 'walk', 'compass', 'd20', 'dice', 'coin'];
  /* a node from theme data → kit html */
  GP.nodeKit = (node) => {
    const k = node.kit;
    if (k.type === 'qa') return K.qa.render({ title: k.title, lead: k.lead, options: k.options, hints: node.hints, pass: node.pass, fail: node.fail });
    if (k.type === 'photo') return K.photo.render(k);
    if (k.type === 'branch') return K.branch.render(k);
    return K.type.render({ title: k.title });
  };
})(window.Proto);
