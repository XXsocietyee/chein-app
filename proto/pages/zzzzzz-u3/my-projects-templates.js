/* u3 · 我的项目 › 模板 (my-projects, tab 3) — owner 12-22: 我的模板 moves into the 模板 tab of 我的项目, as in the
   mini-program (chengyinhub-xcx/subpackageA/pages/myproject, block "模板": 主题模板 cards, then the /api/template/my-list
   cards with 节点玩法 · 广场状态 · 个人审核短词, 引用 · 分钟, 审核意见, and the ops row 提交广场 / 撤回广场审核 / 从广场下架 /
   上架广场 / 审核记录 / 删除). Imported games (app only) are rows in the same list and open their old menu.
   Favourites: the mini-program's page has none, so they are not here.
   The 主题 and 活动 tabs stay exactly as the earlier files render them; this file only replaces the 模板 pane and
   turns the old id my-templates into a redirect to this tab. */
(function (P) {
  'use strict';
  const mp = P.pages['my-projects'];
  if (!mp) return;
  const esc = P.esc || ((s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])));
  const ui = P.ui;
  const I = P.icon;
  const at = ui.attrs;
  const T = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const img = (f) => (P.tt && P.tt.img ? P.tt.img(f) : 'assets/' + f);
  const reduced = () => !!(document.getElementById('phone') && document.getElementById('phone').classList.contains('reduce-motion'))
    || !!(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);
  const topScreen = () => { const s = [...document.querySelectorAll('#stack .screen')]; return s[s.length - 1]; };

  Object.assign(P.stateNames, Object.assign({ templates: '模板页签', 'tpl-loading': '模板加载中', 'tpl-error': '模板加载失败', 'tpl-denied': '模板无权限' }, P.stateNames));

  /* ---------------- data (prototype samples only) ----------------
     Fields follow /api/template/my-list as utils/template-market.js reads them:
     draft  = draftStatus 0 · review = submitted, status/checkStatus 0 · ok = both 1 · rejected = status or checkStatus 2.
     market = none (no marketTemplateId) · pending (0) · on (1) · resubmit (2) · off (3). */
  const COVER = img('route_city_cover.jpg');
  const ROWS0 = [
    // B44-myproject-template.jpg
    { id: 'u3t-old', title: '老建筑年份线索', personal: 'ok', market: 'on', uses: 8, mins: 30 },
    // subpackageA-myproject__template.jpg (in this order)
    { id: 'u3t-heat', title: '上海单人探索·高温末日逃生', personal: 'ok', market: 'none', uses: 0, mins: 10 },
    { id: 'u3t-prefab', title: '上海单人探索·预制人生', personal: 'ok', market: 'none', uses: 0, mins: 10 },
    { id: 'u3t-flavor', title: '上海单人探索·风味巡游', personal: 'ok', market: 'none', uses: 0, mins: 10 },
    { id: 'u3t-blind', title: '闭眼味觉师', personal: 'draft', market: 'none', uses: 0, mins: 5 },
    // the other statuses the page can show
    { id: 'u3t-bell', title: '弄堂寻钟', personal: 'review', market: 'none', uses: 0, mins: 15 },
    { id: 'u3t-code', title: '外滩暗号接头', personal: 'rejected', market: 'none', uses: 0, mins: 20, reason: '封面含第三方商标，请更换' },
    { id: 'u3t-film', title: '苏州河胶片机位', personal: 'ok', market: 'pending', uses: 3, mins: 25 },
    { id: 'u3t-door', title: '武康路门牌年份', personal: 'ok', market: 'off', uses: 12, mins: 40 },
    { id: 'u3t-photo', title: '思南路拍照时刻', personal: 'ok', market: 'resubmit', uses: 0, mins: 15, marketReason: '玩法说明不完整' },
  ];
  // app only: games imported as web games (old my-templates › 导入的), review status + old menu
  const GAMES0 = [
    { id: 'u3g-night', title: '夜行外滩', cover: 'assets/fe-night.jpg', status: 'review', note: '网页游戏 · 4.2 MB' },
    { id: 'u3g-clock', title: '弄堂寻钟', cover: 'assets/shanghai-slice.jpg', status: 'ok', note: '已用在 1 个玩法模板' },
    { id: 'u3g-quiz', title: '霓虹答题夜', cover: 'assets/city-camera.jpg', status: 'rejected', note: '含外部付费入口' },
  ];
  const S = { rows: ROWS0.map((r) => Object.assign({}, r)), games: GAMES0.map((g) => Object.assign({}, g)), appealed: {}, cur: null, retry: false };
  const rowById = (id) => S.rows.find((r) => r.id === id);

  // utils/template-market.js marketView(), word for word
  function view(r) {
    const ok = r.personal === 'ok';
    const m = r.market;
    return {
      short: { draft: '草稿', ok: '通过', rejected: '未通过', review: '审核中' }[r.personal] || '待确认',
      marketText: { none: '未提交广场', pending: '广场审核中', on: '广场已上架', off: '广场已下架', resubmit: '广场需重新提交' }[m] || '—',
      canSubmit: ok && (m === 'none' || m === 'resubmit'),
      canToggle: m === 'pending' || m === 'on' || (ok && m === 'off'),
      toggleText: m === 'pending' ? '撤回广场审核' : m === 'on' ? '从广场下架' : '上架广场',
      // audit-timeline.js templateTarget(): personal rejection, or a market record sent back / taken down
      audit: r.personal === 'rejected' || m === 'resubmit' || m === 'off',
    };
  }
  const SHORT_EN = { 草稿: 'Draft', 通过: 'Approved', 未通过: 'Not approved', 审核中: 'In review', 待确认: 'Unconfirmed' };

  /* ---------------- styles (scoped to this page) ---------------- */
  const SC = '.screen[data-page="my-projects"]';
  if (!document.getElementById('u3-mpt-css')) {
    const st = document.createElement('style');
    st.id = 'u3-mpt-css';
    st.textContent = `
${SC} .u3-list{padding:4px 16px 40px}
${SC} .u3-card{display:flex;flex-direction:column;background:#1c1c1e;border-radius:20px;padding:16px 16px 0;margin-top:12px;cursor:pointer;transition:transform .25s var(--spring,cubic-bezier(.2,.9,.3,1.1)),opacity .25s;overflow:hidden}
${SC} .u3-card:active{transform:scale(.98)}
${SC} .u3-card.u3-gone{opacity:0;transform:scale(.96);max-height:0!important;margin-top:0;padding-top:0;transition:opacity .2s,transform .2s,max-height .3s .1s,margin .3s .1s,padding .3s .1s}
${SC} .u3-main{display:flex;align-items:flex-start;padding-bottom:12px}
${SC} .u3-cover{width:30%;max-width:94px;height:auto;aspect-ratio:1;border-radius:12px;background:#2c2c2e;object-fit:cover;flex:none;display:block}
${SC} .u3-body{flex:1;min-width:0;margin-left:13px}
${SC} .u3-head{display:flex;flex-wrap:wrap;align-items:center;gap:4px 8px;min-height:22px}
${SC} .u3-type{flex:none;font-size:12px;line-height:18px;color:#ebebf0;background:#2c2c2e;padding:0 7px;border-radius:999px}
${SC} .u3-when{flex:1 1 auto;min-width:0;max-width:100%;font-size:13px;color:#8e8e93;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${SC} .u3-st{flex:none;margin-left:auto;font-size:13px;font-weight:600;color:#8e8e93;white-space:nowrap}
${SC} .u3-st.on{color:#fff}
${SC} .u3-more{flex:none;min-width:44px;min-height:44px;margin:-11px -10px -11px 0;border:0;background:none;color:#8e8e93;font:700 17px/1 inherit;letter-spacing:1px;display:flex;align-items:center;justify-content:center;cursor:pointer}
${SC} .u3-tit{margin-top:8px;font-size:19px;line-height:1.3;font-weight:700;color:#fff;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${SC} .u3-meta{margin-top:6px;font-size:13px;color:#8e8e93;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-variant-numeric:tabular-nums}
${SC} .u3-tags{margin-top:8px;display:flex}
${SC} .u3-why{margin-top:8px;font-size:14px;color:#ebebf0;line-height:1.35}
${SC} .u3-ops{display:flex;justify-content:flex-end;align-items:center;flex-wrap:wrap;gap:8px;padding:6px 0;border-top:.5px solid #38383a}
${SC} .u3-op{min-height:44px;padding:0 14px;border-radius:999px;border:1px solid #38383a;background:none;color:#ebebf0;font:13px inherit;display:inline-flex;align-items:center;justify-content:center;cursor:pointer;transition:transform .2s}
${SC} .u3-op:active{transform:scale(.96)}
${SC} .u3-op.del{color:#ff6961;border-color:rgba(255,105,97,.35)}
${SC} .u3-op.busy{opacity:.5;pointer-events:none}
${SC} .u3-sync{margin:12px auto 0;width:max-content;max-width:calc(100% - 32px);padding:6px 14px;border-radius:999px;background:#2c2c2e;color:#ebebf0;font-size:13px;display:flex;align-items:center;gap:8px}
${SC} .u3-state{display:flex;flex-direction:column;align-items:center;text-align:center;padding:72px 32px 40px;gap:14px}
${SC} .u3-state-ic{color:#8e8e93;display:flex}
${SC} .u3-state b{font-size:20px;line-height:1.3;font-weight:600;color:#fff}
${SC} .u3-state-btn{min-height:44px;padding:0 22px;border:0;border-radius:999px;background:#fff;color:#000;font:600 16px inherit;cursor:pointer;transition:transform .2s}
${SC} .u3-state-btn:active{transform:scale(.96)}
${SC} .u3-sk{background:#1c1c1e;border-radius:20px;padding:16px;margin-top:12px;display:flex;gap:13px}
${SC} .u3-sk i{display:block;background:#2c2c2e;border-radius:8px;animation:u3sk 1.4s ease-in-out infinite}
${SC} .u3-sk .c{width:94px;height:94px;border-radius:12px;flex:none}
${SC} .u3-sk span{flex:1;display:flex;flex-direction:column;gap:10px;padding-top:2px}
@keyframes u3sk{50%{opacity:.5}}
@media (prefers-reduced-motion: reduce){${SC} .u3-sk i{animation:none}${SC} .u3-card,${SC} .u3-op{transition:opacity .2s}}
.phone.reduce-motion ${SC} .u3-sk i{animation:none}
${SC}:has([data-pane-for="mp"][data-p="2"]:not([hidden])) .r2-cta{display:none}
${SC}:has([data-pane-for="mp"][data-p="2"]:not([hidden])),${SC}:has([data-pane-for="mp"][data-p="2"]:not([hidden])) > i{background:#000!important}
${SC}:has([data-pane-for="mp"][data-p="2"]:not([hidden])) [data-pane="mp"]{background:rgba(118,118,128,.24)}
${SC}:has([data-pane-for="mp"][data-p="2"]:not([hidden])) [data-pane="mp"] .thumb{background:#fff}
${SC}:has([data-pane-for="mp"][data-p="2"]:not([hidden])) [data-pane="mp"] button{color:#8e8e93}
${SC}:has([data-pane-for="mp"][data-p="2"]:not([hidden])) [data-pane="mp"] button.sel{color:#fff}
.sheet .u3-au{padding:0 16px 8px}
.sheet .u3-au-row{min-height:44px;display:flex;flex-direction:column;justify-content:center;gap:3px;padding:12px 0;border-bottom:.5px solid #38383a}
.sheet .u3-au-row:last-child{border-bottom:0}
.sheet .u3-au-row b{font-size:16px;font-weight:400;color:#fff}
.sheet .u3-au-row span{font-size:13px;color:#8e8e93}
`;
    document.head.appendChild(st);
  }

  /* ---------------- cards ---------------- */
  function tplCard(r) {
    const v = view(r);
    const n = r.title;
    const ops = [];
    if (v.canSubmit) ops.push(`<button class="u3-op" data-busy aria-label="${esc(T('提交广场审核', 'Submit to the square for review'))}"${at({ 'busy-then': { toast: '已提交广场审核' }, u3act: { a: 'market', id: r.id, m: 'pending' } })}>${T('提交广场', 'Submit to square')}</button>`);
    if (v.canToggle) {
      if (r.market === 'on') ops.push(`<button class="u3-op" aria-label="${esc(v.toggleText)}"${at({ dialog: { title: '从广场下架', msg: `下架后，其他人不能再从广场选用「${n}」。`, ok: '下架', then: { toast: '已从广场下架，可随时重新上架', u3act: { a: 'market', id: r.id, m: 'off' } } } })}>${T(v.toggleText, 'Take off square')}</button>`);
      else if (r.market === 'pending') ops.push(`<button class="u3-op" data-busy aria-label="${esc(v.toggleText)}"${at({ 'busy-then': { toast: '已撤回广场审核，可重新提交' }, u3act: { a: 'market', id: r.id, m: 'resubmit' } })}>${T(v.toggleText, 'Withdraw review')}</button>`);
      else ops.push(`<button class="u3-op" data-busy aria-label="${esc(v.toggleText)}"${at({ 'busy-then': { toast: '已上架广场' }, u3act: { a: 'market', id: r.id, m: 'on' } })}>${T(v.toggleText, 'Put on square')}</button>`);
    }
    if (v.audit) ops.push(`<button class="u3-op" data-sheet="u3audit" data-u3cur="${esc(r.id)}" aria-label="${esc(`查看${n}的审核记录`)}">${T('审核记录', 'Review history')}</button>`);
    const del = { title: `删除节点玩法「${n}」？`, msg: '只是不想让别人再用的话，从玩法库下架就够了。已经引用了这个玩法的节点不受影响，继续按原配置跑。此操作不可撤销，玩法配置无法找回。', ok: '删除玩法', danger: true, then: { toast: '节点玩法已删除', u3act: { a: 'del', id: r.id } } };
    if (r.market === 'on') del.alt = { t: '改为从玩法库下架', on: { toast: '已从广场下架，可随时重新上架', u3act: { a: 'market', id: r.id, m: 'off' } } };
    ops.push(`<button class="u3-op del" aria-label="${esc(`删除${n}`)}"${at({ dialog: del })}>${T('删除', 'Delete')}</button>`);
    const meta = [r.uses != null ? `${r.uses || 0} 次引用` : '', r.mins ? `${r.mins} 分钟` : ''].filter(Boolean).join(' · ');
    return `<div class="u3-card" data-u3row="${esc(r.id)}" role="button" tabindex="0"${at({ push: 'template-detail', params: { id: 'g1', mine: r.id } })}>
      <div class="u3-main"><img class="u3-cover" src="${esc(r.cover || COVER)}" alt="" loading="lazy"><div class="u3-body">
        <div class="u3-head"><span class="u3-type">${T('节点玩法', 'Node game')}</span><span class="u3-when">${esc(v.marketText)}</span><span class="u3-st${v.short === '通过' ? ' on' : ''}">${esc(T(v.short, SHORT_EN[v.short]))}</span></div>
        <div class="u3-tit">${esc(n)}</div>${meta ? `<div class="u3-meta">${esc(meta)}</div>` : ''}
        ${r.reason ? `<div class="u3-why">个人审核：${esc(r.reason)}</div>` : ''}${r.marketReason ? `<div class="u3-why">广场：${esc(r.marketReason)}</div>` : ''}</div></div>
      <div class="u3-ops">${ops.join('')}</div></div>`;
  }
  // 主题模板 (another topic saved with 另存为模板 on the 主题 tab) — mini-program: title, then a 主题模板 tag
  const topicTplCard = (t) => `<div class="u3-card" data-u3row="${esc(t.id)}" role="button" tabindex="0"${at({ push: 'topic-template-detail', params: { id: t.id } })}>
      <div class="u3-main"><img class="u3-cover" src="${esc(t.cover || COVER)}" alt="" loading="lazy"><div class="u3-body">
        <div class="u3-tit" style="margin-top:0">${esc(t.title)}</div><div class="u3-tags"><span class="u3-type">${T('主题模板', 'Topic template')}</span></div></div></div></div>`;
  // imported game: the old my-templates menu (用它做玩法模板 when approved, 试玩, 编辑信息, 删除)
  function gameMenu(g) {
    const items = g.status === 'ok' ? [{ t: '用它做玩法模板', push: 'template-editor', params: { game: 'import' } }] : [];
    items.push({ t: '试玩', toast: '打开试玩' }, { t: '编辑信息', push: 'game-import', state: 'filled' });
    items.push({ t: '删除', destructive: true, dialog: { title: `删除「${g.title}」？`, msg: '已经用了它的玩法模板会停用这一关', ok: '删除', danger: true, then: { toast: '已删除', u3act: { a: 'delgame', id: g.id } } } });
    return { title: g.title, items };
  }
  function gameCard(g) {
    const short = { ok: '通过', review: '审核中', rejected: '未通过' }[g.status];
    const menu = gameMenu(g);
    return `<div class="u3-card" data-u3row="${esc(g.id)}" role="button" tabindex="0"${at({ asheet: menu })}>
      <div class="u3-main"><img class="u3-cover" src="${esc(g.cover)}" alt="" loading="lazy"><div class="u3-body">
        <div class="u3-head"><span class="u3-type">${T('导入游戏', 'Imported game')}</span><span class="u3-when"></span><span class="u3-st${short === '通过' ? ' on' : ''}">${esc(T(short, SHORT_EN[short]))}</span><button class="u3-more" aria-label="${esc(T('更多', 'More'))}"${at({ asheet: menu })}>···</button></div>
        <div class="u3-tit">${esc(g.title)}</div><div class="u3-meta">${esc(g.note)}</div></div></div></div>`;
  }
  const skeleton = () => `<div class="u3-list" aria-busy="true" aria-label="${esc(T('加载中', 'Loading'))}">${'<div class="u3-sk"><i class="c"></i><span><i style="height:16px;width:55%"></i><i style="height:20px;width:80%"></i><i style="height:13px;width:40%"></i></span></div>'.repeat(3)}</div>`;

  /* ---------------- the 模板 pane ---------------- */
  // state blocks in black / white / grey (the shared r2 blocks are tinted warm and red)
  const block = (icon, title, action) => `<div class="u3-state"${icon === 'lock' ? '' : ' role="status"'}><span class="u3-state-ic" aria-hidden="true">${I(icon, 40)}</span><b>${esc(title)}</b>${action ? `<button class="u3-state-btn"${at(action[1])}>${esc(action[0])}</button>` : ''}</div>`;
  function pane(st, topicTpls) {
    if (st === 'tpl-denied') return block('lock', T('当前身份不能查看这些模板', 'You can’t see these templates with this role'));
    if (st === 'tpl-error') return block('wifioff', T('节点玩法加载失败', 'Couldn’t load your games'), [T('重试', 'Try again'), { state: 'tpl-loading', u3retry: '1' }]);
    if (st === 'tpl-loading') return skeleton();
    const rows = st === 'empty' ? [] : S.rows;
    const games = st === 'empty' ? [] : S.games;
    const tts = st === 'empty' ? [] : topicTpls;
    if (!rows.length && !games.length && !tts.length) {
      return block('sparkle', T('还没有模板', 'No templates yet'), [T('做一个玩法', 'Make a game'), { push: 'publish-template' }]);
    }
    const sync = st === 'refreshing' ? `<div class="u3-sync" role="status" aria-live="polite"><span class="spinner" style="width:14px;height:14px"></span>${T('正在同步最新节点玩法…', 'Syncing your games…')}</div>` : '';
    return `${sync}<div class="u3-list">${tts.map(topicTplCard).join('')}${rows.map(tplCard).join('')}${games.map(gameCard).join('')}</div>`;
  }

  /* ---------------- which tab is open ---------------- */
  const TAB = new WeakMap(); // entry params → { state, tab } (so a re-render after an action keeps the tab)
  const fresh = () => P._u3TplRedirectAt && Date.now() - P._u3TplRedirectAt < 1500;
  function selFor(ctx, fallback) {
    if (/^(templates|tpl-)/.test(ctx.state)) return 2;
    if (fresh()) { P._u3TplRedirectAt = 0; TAB.set(ctx.params, { state: ctx.state, tab: 2 }); return 2; }
    const m = TAB.get(ctx.params);
    if (m && m.state === ctx.state) return m.tab;
    if (ctx.params && ctx.params.tab === 'template') return 2;
    return fallback;
  }

  /* ---------------- wrap the existing page ---------------- */
  const r0 = mp.render;
  const b0 = mp.bind;
  mp.render = function (ctx) {
    const html = r0.call(this, ctx);
    const tpl = document.createElement('template');
    tpl.innerHTML = html;
    const seg = tpl.content.querySelector('[data-pane="mp"]');
    const panes = [...tpl.content.querySelectorAll('[data-pane-for="mp"]')];
    if (!seg || panes.length < 3) return html; // signed-out, no-permission, page loading / error: unchanged
    // 主题模板 cards the earlier file adds after 另存为模板 (ids tt-…)
    const topicTpls = [...panes[2].querySelectorAll('[data-pj^="tt-"]')].map((c) => {
      const im = c.querySelector('img');
      return { id: c.getAttribute('data-pj'), title: (c.querySelector('b') || c).textContent.trim(), cover: im ? im.getAttribute('src') : '' };
    });
    const btns = [...seg.querySelectorAll('button[data-p]')];
    const cur = Math.max(0, btns.findIndex((b) => b.classList.contains('sel')));
    const sel = selFor(ctx, cur);
    btns.forEach((b, i) => { b.classList.toggle('sel', i === sel); b.setAttribute('aria-selected', String(i === sel)); });
    panes.forEach((p, i) => { if (i === sel) p.removeAttribute('hidden'); else p.setAttribute('hidden', ''); });
    panes[2].innerHTML = pane(ctx.state, topicTpls);
    return tpl.innerHTML;
  };
  mp.bind = function (root, ctx) {
    if (b0) b0.call(this, root, ctx);
    const strip = root.querySelector('[data-pane="mp"]');
    if (strip) strip.addEventListener('click', (e) => { const b = e.target.closest('button[data-p]'); if (b) TAB.set(ctx.params, { state: ctx.state, tab: +b.dataset.p }); });
    // 重试 → loading → the list again (as retryTemplates → loadTemplates)
    if (ctx.state === 'tpl-loading' && S.retry) {
      S.retry = false;
      setTimeout(() => { const s = topScreen(); if (s === root || (s && s.dataset.page === 'my-projects' && root.isConnected)) P.nav.setState('templates'); }, 1100);
    }
  };
  mp.sheets = Object.assign({}, mp.sheets, {
    // 审核记录 (GET /api/audit/timeline): label + sub rows, 申诉 only when the record can be appealed
    u3audit: () => {
      const r = rowById(S.cur) || S.rows[0];
      const ap = S.appealed[r.id];
      const rows = r.personal === 'rejected' ? [['提交审核', '12月5日 18:20'], ['审核未通过', r.reason || '']]
        : r.market === 'resubmit' ? [['提交广场审核', '12月8日 10:12'], ['广场审核未通过', r.marketReason || '']]
          : r.market === 'off' ? [['提交广场审核', '11月28日 11:30'], ['广场审核通过', '12月1日 10:05'], ['从广场下架', '12月9日 21:40']] : [];
      const can = (r.personal === 'rejected' || r.market === 'resubmit') && !ap;
      return `<h4>${T('审核记录', 'Review history')}</h4><div class="u3-au">${rows.length ? rows.map((x) => `<div class="u3-au-row"><b>${esc(x[0])}</b>${x[1] ? `<span>${esc(x[1])}</span>` : ''}</div>`).join('') : `<div class="u3-au-row"><span>${T('暂无记录', 'No records')}</span></div>`}${ap ? `<div class="u3-au-row"><b>申诉</b><span>已提交，等待平台复核</span></div>` : ''}</div>
        <div class="pad gap8" style="margin-top:8px">${can ? `<button class="btn primary" data-sheet="appeal" data-u3cur="${esc(r.id)}">${T('申诉', 'Appeal')}</button>` : ''}${ap ? `<button class="btn secondary" data-toast="原申诉结果：平台复核中">${T('读取原申诉结果', 'Check appeal result')}</button>` : ''}</div>`;
    },
  });

  /* ---------------- live behaviour (installed once) ---------------- */
  if (!P._u3MptGlobal) {
    P._u3MptGlobal = true;
    const rerender = () => { const s = topScreen(); if (s && s.dataset.page === 'my-projects') setTimeout(() => { const m = location.hash.match(/state=([\w-]+)/); P.nav.setState(m ? m[1] : 'normal'); }, 60); };
    document.addEventListener('click', (e) => {
      const c = e.target.closest('[data-u3cur]');
      if (c) S.cur = c.dataset.u3cur;
      if (e.target.closest('[data-ttapsubmit]') && S.cur && rowById(S.cur)) { const id = S.cur; setTimeout(() => { S.appealed[id] = true; }, 900); }
      const rt = e.target.closest('[data-u3retry]');
      if (rt) S.retry = true;
      const d = e.target.closest('[data-u3act]');
      if (!d) return;
      const o = JSON.parse(d.dataset.u3act);
      const apply = () => {
        if (o.a === 'market') { const r = rowById(o.id); if (r) r.market = o.m; rerender(); return; }
        if (o.a === 'del' || o.a === 'delgame') {
          const list = o.a === 'del' ? S.rows : S.games;
          const i = list.findIndex((x) => x.id === o.id);
          if (i < 0) return;
          list.splice(i, 1);
          const scr = topScreen();
          const card = scr && scr.querySelector(`[data-u3row="${o.id}"]`);
          if (!card || reduced()) { rerender(); return; }
          card.style.maxHeight = card.offsetHeight + 'px';
          requestAnimationFrame(() => { card.classList.add('u3-gone'); setTimeout(rerender, 340); });
        }
      };
      if (d.hasAttribute('data-busy')) setTimeout(apply, 950); else apply();
    }, true);
  }

  /* ---------------- my-templates → my-projects › 模板 ---------------- */
  // Every old link (template root, template shelf, publish results, deep links #/my-templates) goes through
  // P.aliases; the getter marks the next my-projects render to open on the 模板 tab.
  Object.defineProperty(P.aliases, 'my-templates', {
    configurable: true, enumerable: true,
    get() {
      P._u3TplRedirectAt = Date.now();
      // my-projects already in the stack: the framework pops back to it without a render, so switch the tab there
      setTimeout(() => {
        const s = topScreen();
        if (!s || s.dataset.page !== 'my-projects' || !P._u3TplRedirectAt) return;
        const b = s.querySelector('[data-pane="mp"] button[data-p="2"]');
        if (b && !b.classList.contains('sel')) b.click();
        P._u3TplRedirectAt = 0;
      }, 450);
      return 'my-projects';
    },
  });
  const old = P.pages['my-templates'];
  if (old) {
    old.title = '我的模板 → 我的项目 · 模板';
    old.states = ['normal'];
    old.render = () => ''; // never shown: P.aliases sends every push and deep link to my-projects
    const i = P.order.indexOf('my-templates');
    if (i >= 0) P.order.splice(i, 1);
  }
})(window.Proto);
