/* studio · H1 · studio-new 用玩法模板新建 — pick 玩法 (a template or blank + game types) → route (one or two routes,
   the scene sequence by 共同 / 路线一 / 路线二) → name, style and cover → create a local draft.
   Based on: LocalStoryStudioView.swift (用模板新建 section, 只用玩法和路线新建主题 = emptyAdaptation, 保存失败 alert,
   editor fields 主题名 / 风格, 添加游戏 menu, scene 本段出现场合 picker, 按天气和时间推荐路线 toggle),
   LocalStoryStudio.swift (StudioStory.Style, Route, Game labels, routeIssue: 共同选择最多四段 and each route needs its
   own scene before the next choice), StudioBranchMap.swift (route preview). Templates and names are invented. */
(function (P) {
  'use strict';
  const S = P.studioH1;
  const esc = P.esc;
  const I = P.icon;
  const at = (o) => P.ui.attrs(o);

  const TPL = [
    { id: 't1', title: '旧邮局的信', style: 'paper', games: ['quiz', 'fork', 'find', 'partners', 'order', 'scratch'], routes: 2 },
    { id: 't2', title: '钟楼停摆', style: 'cyber', games: ['order', 'shake', 'quiz', 'scratch'], routes: 1 },
  ];
  const st = { tpl: 't1', games: new Set(TPL[0].games), routes: 2, scenes: 6, style: 'paper', cover: 0, name: '', weather: false };
  const pickTpl = (id) => {
    st.tpl = id; const t = TPL.find((x) => x.id === id);
    if (t) { st.games = new Set(t.games); st.routes = t.routes; st.scenes = t.games.length; st.style = t.style; }
    else { st.games = new Set(['quiz', 'order']); st.routes = 1; st.scenes = 3; }
  };
  // scene sequence: a fork after the shared opening when there are two routes
  const sequence = () => {
    const g = [...st.games]; const out = [];
    const n = Math.max(st.scenes, 2);
    if (st.routes === 1) { for (let i = 0; i < n; i++) out.push({ r: 'both', g: g[i % g.length] || 'quiz' }); return out; }
    const pool = g.filter((x) => x !== 'fork'); const gx = (i) => pool[i % Math.max(pool.length, 1)] || 'quiz';
    out.push({ r: 'both', g: gx(0) }); out.push({ r: 'both', g: 'fork' });
    const mid = Math.max(2, n - 3); for (let i = 0; i < mid; i++) out.push({ r: i % 2 ? 'second' : 'first', g: gx(i + 1) });
    out.push({ r: 'both', g: gx(mid + 1) });
    return out;
  };

  const steps = (n) => `<div class="sth-nw-steps" aria-label="第 ${n} 步，共 3 步">${['玩法', '路线', '名字和封面'].map((t, i) => `<div class="${i < n ? 'on' : ''}"><i></i><span>${t}</span></div>`).join('')}</div>`;
  const STEP = { normal: 1, 'step-play': 1, adapt: 2, 'step-route': 2, 'step-title': 3, 'title-error': 3, creating: 3, 'save-failed': 3, offline: 1 };

  const pagePlay = (state) => {
    const tcard = (t) => `<button class="sth-nw-tpl${st.tpl === t.id ? ' sel' : ''}" data-sth-tpl="${t.id}" aria-pressed="${st.tpl === t.id}">${S.cover(t.title, t.style, { z: 120, r: 18, cls: 'big' })}<b>${esc(t.title)}</b><span>${S.styleName(t.style)} · ${t.games.length} 场 · ${t.routes === 2 ? '两条路线' : '一条路线'}</span><em>${I('check', 14)}</em></button>`;
    const blank = `<button class="sth-nw-tpl blank${st.tpl === 'blank' ? ' sel' : ''}" data-sth-tpl="blank" aria-pressed="${st.tpl === 'blank'}"><span class="sth-nw-blank">${I('plus', 30)}</span><b>空白</b><span>自己挑玩法</span><em>${I('check', 14)}</em></button>`;
    const grid = S.GAMES.map(([k, name, ic]) => `<button class="sth-nw-game${st.games.has(k) ? ' on' : ''}" data-sth-game="${k}" aria-pressed="${st.games.has(k)}"><span class="ic">${I(ic, 20)}</span><span>${esc(name)}</span></button>`).join('');
    return `${state === 'offline' ? S.banner('wifioff', '离线 · 新建只在本机进行') : ''}${steps(1)}
      ${S.sec('从模板开始')}<div class="sth-nw-rail">${TPL.map(tcard).join('')}${blank}</div>
      ${S.sec('玩法', { more: { sheet: 'games' }, moreLabel: '说明' })}<div class="sth-nw-games">${grid}</div>
      <div class="sth-gf" data-sth-gcount>已选 ${st.games.size} 种</div>
      <div class="sth-dock"><button class="btn primary${st.games.size ? '' : ' is-off'}" data-state="step-route" data-sth-next>下一步</button></div>`;
  };

  const pageRoute = (state) => {
    const seq = sequence();
    const forks = seq.filter((s) => s.g === 'fork').length;
    return `${state === 'adapt' ? S.banner('sth-branch', '只用玩法和路线 · 来自「旧邮局的信」v2，文字为空', 'ok') : ''}${steps(2)}
      <div class="sth-pad" style="margin-top:16px">${P.ui.seg(['一条路线', '两条路线'], st.routes - 1, null, 'segmented').replace('data-seg', 'data-seg data-sth-routes')}</div>
      ${S.list([
        { title: '场数', value: `<span class="sth-step"><button data-sth-sc="-1" aria-label="减少一场">−</button><b>${st.scenes}</b><button data-sth-sc="1" aria-label="增加一场">+</button></span>`, chev: false },
        ...(st.routes === 2 ? [{ title: '分岔处按天气和时间推荐', toggle: st.weather, plain: '分岔处按天气和时间推荐' }] : []),
      ], { title: '结构' })}
      ${S.sec('路线预览', { more: { push: 'studio-branch-map' }, moreLabel: '分支检查' })}
      <div class="sth-nw-map sth-pad">${seq.map((s, i) => `<div class="sth-nw-node rt-${s.r} sth-in" style="animation-delay:${i * 0.03}s"><span class="n">${i + 1}</span><span class="g">${esc(S.gameName(s.g))}</span><span class="r">${S.ROUTE[s.r]}</span></div>`).join('')}</div>
      <div class="sth-gf">${st.routes === 2 ? `${forks} 次分岔 · 共同选择最多四段 · 每条路线各有独有场景` : '所有玩家走同一条路线'}</div>
      <div class="sth-dock"><button class="btn primary" data-state="step-title">下一步</button></div>`;
  };

  const pageTitle = (state) => {
    const err = state === 'title-error';
    const name = err ? '' : state === 'step-title' ? st.name : (st.name || '旧邮局的信');
    const FK = P.fk;
    const field = FK ? FK.field({ k: 'name', label: '主题名', value: name, max: 24, req: 1, error: err ? '请填写主题名' : '', help: '玩家在目录里看到的名字' })
      : `<input class="sth-id-ta" value="${esc(name)}" aria-label="主题名">`;
    const styleSeg = S.STYLES.map(([k, n]) => `<button class="sth-nw-style${st.style === k ? ' sel' : ''}" data-sth-style="${k}" aria-pressed="${st.style === k}">${S.cover(name || '题', k, { z: 56 })}<span>${esc(n)}</span></button>`).join('');
    const covers = [0, 1, 2].map((i) => `<button class="sth-nw-cover v${i}${st.cover === i ? ' sel' : ''}" data-sth-cover="${i}" aria-label="封面 ${i + 1}" aria-pressed="${st.cover === i}">${S.cover(name || '题', st.style, { z: 96, r: 16 })}</button>`).join('')
      + `<button class="sth-nw-cover add" data-asheet='${esc(JSON.stringify({ items: [{ t: '从相册选取', toast: '已打开相册' }, { t: '拍照', toast: '相机已打开' }] }))}' aria-label="自己的图片">${I('camera', 22)}<span>自己的图片</span></button>`;
    const banner = state === 'save-failed' ? S.banner('warn', '未保存 · 检查设备空间，或缩短草稿后再试', 'bad') : '';
    const busy = state === 'creating';
    return `${banner}${steps(3)}<div class="sth-pad sth-fk" style="margin-top:16px">${field}</div>
      ${S.sec('风格')}<div class="sth-nw-styles sth-pad">${styleSeg}</div>
      ${S.sec('封面')}<div class="sth-nw-covers">${covers}</div>
      <div class="sth-gf">草稿只在这台设备上 · 能用这台设备的人可以打开</div>
      <div class="sth-dock"><button class="btn primary${busy ? ' busy' : ''}${err ? ' is-off' : ''}" data-busy data-busy-then='${state === 'save-failed' ? '{"state":"save-failed"}' : '{"push":"studio-editor","params":{"id":"new"}}'}' data-done="已创建草稿">${busy ? '' : '创建草稿'}</button></div>`;
  };

  P.page({
    id: 'studio-new', title: '新建主题', area: '主题工作室', route: null, parent: 'studio-home',
    states: ['normal', 'step-route', 'step-title', 'title-error', 'creating', 'save-failed', 'adapt', 'offline'],
    nav: (ctx) => {
      const n = STEP[ctx.state] || 1;
      if (n === 1) return { left: `<button class="glass-btn" data-dialog='${esc(JSON.stringify({ title: '放弃新建？', ok: '放弃', danger: true, then: { back: '' }, cancel: '继续' }))}' aria-label="取消">${I('xmark', 18)}</button>` };
      return { left: `<button class="glass-btn" data-state="${n === 3 ? 'step-route' : 'normal'}" aria-label="上一步">${I('back', 21)}</button>`, right: [{ text: '', icon: 'xmark', label: '取消', on: { dialog: { title: '放弃新建？', ok: '放弃', danger: true, then: { back: '' }, cancel: '继续' } } }] };
    },
    render: ({ state }) => {
      const n = STEP[state] || 1;
      if (n === 1) return pagePlay(state);
      if (n === 2) return pageRoute(state);
      return pageTitle(state);
    },
    bind: (root, ctx) => {
      if (P.fk && P.fk.bind) P.fk.bind(root);
      const rerender = () => P.nav.setState(ctx.state);
      root.querySelectorAll('[data-sth-tpl]').forEach((b) => b.addEventListener('click', () => { pickTpl(b.dataset.sthTpl); rerender(); }));
      root.querySelectorAll('[data-sth-game]').forEach((b) => b.addEventListener('click', () => {
        const k = b.dataset.sthGame; if (st.games.has(k)) st.games.delete(k); else st.games.add(k);
        b.classList.toggle('on', st.games.has(k)); b.setAttribute('aria-pressed', String(st.games.has(k)));
        const c = root.querySelector('[data-sth-gcount]'); if (c) c.textContent = `已选 ${st.games.size} 种`;
        const nx = root.querySelector('[data-sth-next]'); if (nx) nx.classList.toggle('is-off', !st.games.size);
        if (k === 'fork' && st.games.has('fork')) st.routes = 2;
      }));
      const seg = root.querySelector('[data-sth-routes]');
      if (seg) seg.querySelectorAll('button').forEach((b, i) => b.addEventListener('click', () => { st.routes = i + 1; if (i === 1) st.games.add('fork'); setTimeout(rerender, 220); }));
      root.querySelectorAll('[data-sth-sc]').forEach((b) => b.addEventListener('click', (e) => { e.stopPropagation(); st.scenes = Math.min(16, Math.max(st.routes === 2 ? 4 : 2, st.scenes + +b.dataset.sthSc)); rerender(); }));
      const tg = root.querySelector('.sth-row .toggle'); if (tg) tg.addEventListener('click', () => { st.weather = !st.weather; });
      root.querySelectorAll('[data-sth-style]').forEach((b) => b.addEventListener('click', () => { st.style = b.dataset.sthStyle; keepName(root); rerender(); }));
      root.querySelectorAll('[data-sth-cover]').forEach((b) => b.addEventListener('click', () => { st.cover = +b.dataset.sthCover; root.querySelectorAll('[data-sth-cover]').forEach((x) => { x.classList.toggle('sel', x === b); x.setAttribute('aria-pressed', String(x === b)); }); }));
      const inp = root.querySelector('[data-fk="name"] input, input.sth-id-ta');
      if (inp) inp.addEventListener('input', () => { st.name = inp.value; const lb = inp.closest('.fk-f'); if (lb && inp.value.trim()) { lb.classList.remove('err'); const m = lb.parentNode.querySelector('.fk-m'); if (m) m.classList.remove('on'); const b = root.querySelector('.sth-dock .btn.is-off'); if (b) b.classList.remove('is-off'); } root.querySelectorAll('.sth-nw-style .sth-cv i, .sth-nw-cover .sth-cv i').forEach((x) => { x.textContent = (inp.value.trim().charAt(0)) || '题'; }); });
      const pri = root.querySelector('.sth-dock [data-busy]');
      if (pri && inp) pri.addEventListener('click', (e) => { if (!inp.value.trim()) { e.stopImmediatePropagation(); P.nav.setState('title-error'); } }, true);
    },
    sheets: {
      games: () => ({ title: '玩法', tall: true, html: S.list(S.GAMES.map(([k, n, ic]) => ({ icon: ic, tint: '#33415C', title: esc(n), sub: ({ quiz: '选一个答案', order: '排出正确顺序', find: '在画面里找到东西', scratch: '刮开看内容', fork: '玩家选一条路线', shake: '摇手机或连续点按', partners: '两人各看一半线索', field: '对着现场互动', kit: '从玩法库选一种' })[k], chev: false }))) }),
    },
  });
  const keepName = (root) => { const i = root.querySelector('[data-fk="name"] input'); if (i) st.name = i.value; };

  const css = document.createElement('style');
  css.textContent = `
.sth-nw-steps{display:grid;grid-template-columns:repeat(3,1fr);gap:6px;margin:0 16px}
.sth-nw-steps>div{display:flex;flex-direction:column;gap:6px;font:500 12px var(--sys);color:var(--ink3)}
.sth-nw-steps i{height:4px;border-radius:2px;background:var(--raised);transition:background .3s}
.sth-nw-steps>div.on{color:var(--ink)}.sth-nw-steps>div.on i{background:var(--ink)}
.sth-nw-rail{display:flex;gap:12px;overflow-x:auto;padding:2px 16px 6px!important;margin:0!important;scroll-padding:0 16px;scroll-snap-type:x mandatory;scrollbar-width:none}
.sth-nw-rail::-webkit-scrollbar{display:none}
.sth-nw-tpl{position:relative;flex:none;width:150px;scroll-snap-align:start;display:flex;flex-direction:column;gap:2px;padding:10px 10px 12px;border:0;border-radius:20px;background:var(--a1-card,var(--elev));color:var(--ink);text-align:left;cursor:pointer;box-shadow:inset 0 0 0 1.5px transparent;transition:box-shadow .2s,transform .25s var(--spring)}
.sth-nw-tpl:active{transform:scale(.96)}
.sth-nw-tpl.sel{box-shadow:inset 0 0 0 2px var(--ink)}
.sth-nw-tpl .sth-cv{width:100%;height:110px;margin-bottom:8px}
.sth-nw-tpl b{font:600 16px/21px var(--sys)}
.sth-nw-tpl>span:not(.sth-cv):not(.sth-nw-blank){font:400 12px/17px var(--sys);color:var(--ink2)}
.sth-nw-tpl em{position:absolute;top:16px;right:16px;width:24px;height:24px;border-radius:50%;display:grid;place-items:center;background:var(--ink);color:var(--bg);opacity:0;transform:scale(.6);transition:all .3s var(--spring)}
.sth-nw-tpl.sel em{opacity:1;transform:none}
.sth-nw-blank{display:grid;place-items:center;width:100%;height:110px;margin-bottom:8px;border-radius:18px;border:1.5px dashed var(--line);color:var(--ink2)}
.sth-nw-games{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin:0 16px}
.sth-nw-game{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;height:88px;border:0;border-radius:18px;background:var(--a1-card,var(--elev));color:var(--ink2);font:500 13px var(--sys);cursor:pointer;box-shadow:inset 0 0 0 1.5px transparent;transition:all .25s var(--spring)}
.sth-nw-game:active{transform:scale(.94)}
.sth-nw-game .ic{width:36px;height:36px;border-radius:11px;display:grid;place-items:center;background:var(--raised);color:var(--ink2);transition:all .25s}
.sth-nw-game.on{color:var(--ink);box-shadow:inset 0 0 0 2px var(--ink)}
.sth-nw-game.on .ic{background:#B8281F;color:#fff}
.sth-step{display:inline-flex;align-items:center;gap:0;height:32px;border-radius:9px;background:var(--raised);overflow:hidden}
.sth-step button{width:44px;height:32px;border:0;background:none;color:var(--ink);font:500 20px var(--sys);cursor:pointer}
.sth-step button:active{background:var(--strong)}
.sth-step b{min-width:28px;text-align:center;font:600 16px var(--sys);color:var(--ink);font-variant-numeric:tabular-nums}
.sth-nw-map{display:grid;grid-template-columns:1fr 1fr;gap:8px}
.sth-nw-node{display:flex;align-items:center;gap:10px;padding:10px 12px;border-radius:14px;background:var(--a1-card,var(--elev));font:400 14px var(--sys);color:var(--ink)}
.sth-nw-node.rt-both{grid-column:1 / -1}
.sth-nw-node.rt-second{grid-column:2}.sth-nw-node.rt-first{grid-column:1}
.sth-nw-node .n{width:24px;height:24px;border-radius:50%;display:grid;place-items:center;background:var(--raised);font:600 12px var(--sys);flex:none}
.sth-nw-node .g{flex:1;min-width:0}
.sth-nw-node .r{font:500 12px var(--sys);color:var(--ink3)}
.sth-nw-node.rt-first .n{background:rgba(255,111,97,.2);color:#FF8A7E}.sth-nw-node.rt-second .n{background:rgba(95,194,164,.2);color:#5FC2A4}
.sth-nw-styles{display:grid;grid-template-columns:repeat(4,1fr);gap:10px}
.sth-nw-style{display:flex;flex-direction:column;align-items:center;gap:6px;padding:8px 0;border:0;border-radius:16px;background:none;color:var(--ink2);font:500 13px var(--sys);cursor:pointer}
.sth-nw-style .sth-cv{box-shadow:0 0 0 2px transparent;transition:box-shadow .2s,transform .25s var(--spring)}
.sth-nw-style.sel{color:var(--ink)}.sth-nw-style.sel .sth-cv{box-shadow:0 0 0 2px var(--bg),0 0 0 4px var(--ink);transform:scale(1.04)}
.sth-nw-covers{display:flex;gap:12px;overflow-x:auto;padding:4px 16px 8px!important;margin:0!important;scroll-padding:0 16px;scrollbar-width:none}
.sth-nw-covers::-webkit-scrollbar{display:none}
.sth-nw-cover{flex:none;padding:0;border:0;border-radius:18px;background:none;cursor:pointer;box-shadow:0 0 0 2px transparent;transition:box-shadow .2s}
.sth-nw-cover.sel{box-shadow:0 0 0 2px var(--bg),0 0 0 4px var(--ink)}
.sth-nw-cover.v1 .sth-cv{filter:saturate(.6) brightness(1.1)}.sth-nw-cover.v2 .sth-cv{filter:hue-rotate(25deg)}
.sth-nw-cover.add{width:96px;height:96px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;background:var(--a1-card,var(--elev));color:var(--ink2);font:500 12px var(--sys)}
.sth-dock .btn.is-off{opacity:.4;pointer-events:none}
`;
  document.head.appendChild(css);
  if (P.review) P.review['studio-new'] = { kind: 'new', status: 'pending', date: '12-21', note: '主题工作室 · 用玩法模板新建：三步（玩法 → 路线 → 名字和封面）；模板或空白 + 九种玩法；一条 / 两条路线预览；风格四选一，按风格生成封面' };
})(window.Proto);
