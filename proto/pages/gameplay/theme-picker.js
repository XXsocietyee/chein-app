/* gameplay · theme picker (主题页 of the game prototype: hero card + collapsed strips, look per theme) and the theme
   editor (look family × palette × font × background × text size, live preview). App-only screens. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  let sel = 0;
  const live = [11, 11, 12, 9, 10];

  function hero(t, i) {
    const fam = GP.famOf(t.look);
    return `<div class="gameplay-themecard gameplay-rise"><div class="hero" style="background-image:url(${t.cover})" data-push="template-detail" data-params='{"id":"${t.id}"}' role="button" aria-label="${esc(t.name)}"><span class="no">No.00${i + 1}</span><b>${esc(t.name)}</b><small>${esc(t.city)} · ${GP.famLabel(fam)}</small></div>
      <div class="bd"><p style="margin:0 0 12px;font-size:13px;line-height:1.6;color:var(--ink2)">${esc(t.subtitle)}</p><div class="between" style="text-align:center">${GP.stat(t.mins, '分钟')}${GP.stat(t.km, '公里')}${GP.stat(t.chapters.filter((c) => !c.end).length, '章')}<div class="gameplay-stat gameplay-tap" data-push="theme-editor" data-params='{"theme":${i}}' role="button"><b style="font:700 20px var(--sysd)">${GP.famLabel(fam)}</b><span>外观 ›</span></div></div></div>
      <div class="ft"><div><div class="gameplay-live">● ${live[i]} 人正在玩这条线</div><div class="gameplay-sub">一条步行路线 · ${esc(t.city)}</div></div><button class="btn primary small" style="height:44px;padding:0 28px;font-size:15px" data-gp="pick-theme" data-i="${i}">选择</button></div></div>`;
  }

  P.page({
    id: 'theme-picker', title: '主题', area: '玩法', route: null,
    states: ['normal', 'loading', 'empty', 'error', 'offline'],
    nav: { title: '主题', right: [{ text: '组件库', label: '组件库', on: { push: 'play-kit' } }] },
    render: ({ state }) => {
      const ts = GP.themes();
      if (state === 'loading') return `<div class="pad gap12"><div class="sk" style="height:380px;border-radius:28px"></div>${'<div class="sk" style="height:56px;border-radius:16px"></div>'.repeat(4)}</div>`;
      if (state === 'empty') return ui.empty({ icon: 'route', title: '这座城还没有主题', detail: '换一座城市看看，或者自己发布一条路线', action: { label: '换个城市', on: { push: 'city-picker' } } });
      if (state === 'error') return ui.error({ title: '主题没加载出来' });
      const others = ts.map((t, i) => i === sel ? '' : `<div class="gameplay-strip" style="background-image:url(${t.cover})" data-gp="sel-theme" data-i="${i}" role="button"><b style="font-size:17px">${esc(t.name)}</b><span class="gameplay-sub" style="color:#fff">${esc(t.city)} · ${GP.famLabel(GP.famOf(t.look))}</span></div>`).join('');
      const games = [['xmas-intro', '圣诞寻树', '在城里走一个狄更斯的圣诞故事', 'xm-sh'], ['monopoly', '城市大富翁', '圈下真实的店，别人来打卡就付你租金', 'cover-9914301'], ['city-fog', '城市迷雾', '走过的街会亮起来，点亮一个个片区', 'map-9914601-dark'], ['orienteering', '城市定向', '检查点、计时、计分，和同场队伍比一比', 'map-9914601-light']];
      return `${state === 'offline' ? ui.offline() : ''}<div class="pad">${hero(ts[sel], sel)}${others}
        <div class="sec" style="margin:24px 0 12px"><h3>城市玩法</h3></div><div class="gameplay-g2">${games.map(([id, n, s, img]) => `<div class="gameplay-tile" style="background-image:url(assets/gameplay/${img}.jpg)" data-push="${id}" role="button"><div class="c"><b>${n}</b><span>${s}</span></div></div>`).join('')}</div>
        <div class="sec" style="margin:24px 0 12px"><h3>自由探索</h3></div><div class="gameplay-strip" style="background-image:url(assets/gameplay/cover-9914301.jpg)" data-push="play-session" data-pstate="free" role="button"><b>城市附近发现</b><span class="gameplay-sub" style="color:#fff">6 家商家 · 卡包</span></div><div class="gameplay-strip" style="background-image:url(assets/gameplay/cover-9914001.jpg)" data-push="free-explore" role="button"><b>自由探索权益</b><span class="gameplay-sub" style="color:#fff">预约 · 换店 · 评价</span></div><div style="height:30px"></div></div>`;
    },
  });
  GP.on('sel-theme', (el) => { sel = +el.dataset.i; P.nav.setState((location.hash.match(/state=([\w-]+)/) || [0, 'normal'])[1]); GP.top().scrollTo({ top: 0, behavior: GP.reduced() ? 'auto' : 'smooth' }); });
  GP.on('pick-theme', (el) => {
    const i = +el.dataset.i; const t = GP.theme(i); const fam = GP.famOf(t.look);
    Object.assign(GP.look, { theme: i, fam, pal: t.look.palette || GP.defaultPal(fam), font: t.look.font || 'hand' }); GP.saveLook();
    Object.assign(GP.S, { done: {}, points: 0, items: [], ci: 0, cur: null, results: {} });
    P.nav.push('play-session', {}, 'intro');
  });

  /* ---------------- theme editor ---------------- */
  let draft = null;
  const preview = (d) => {
    const t = GP.theme(d.theme);
    return `<div class="${GP.lookClass(d)}" style="${GP.lookStyle(d)};--gp-cover:url(${t.cover})"><div class="gameplay-k">第一章 · ${esc(t.chapters[0].name)}</div><div class="gameplay-h1" style="font-size:24px">${esc(t.name)}</div><p class="gameplay-p" style="font-size:${d.size}px;line-height:1.7">${esc((t.chapters[0].blocks.find((b) => b.k === 'text') || {}).text || '').slice(0, 70)}…</p><div class="gameplay-card" style="padding:12px;margin-bottom:12px"><div class="gameplay-k">下一站 · 第 1 站</div><b>${esc(GP.stops(t)[0].name)}</b></div><button class="btn primary" style="height:44px" tabindex="-1">到了，开始</button></div>`;
  };
  const palRow = (d) => {
    const order = GP.PAL_ORDER[d.fam].concat(d.fam === 'stardust' ? ['xmas'] : []);
    return order.map((p) => { const tk = GP.tokens(d.fam, p); return `<div style="text-align:center"><button class="gameplay-swatch${p === d.pal ? ' sel' : ''}" style="background:linear-gradient(135deg,${tk[0]} 50%,${tk[4]} 50%)" data-pal="${p}" aria-label="${esc(GP.palLabel(d.fam, p))}"></button><div class="gameplay-sub" style="font-size:12px;margin-top:4px">${esc(GP.palLabel(d.fam, p))}</div></div>`; }).join('');
  };
  P.page({
    id: 'theme-editor', title: '外观', area: '玩法', route: null,
    states: ['normal', 'submitting', 'success', 'error'],
    nav: { title: '外观与配色', right: [{ text: '重置', label: '重置', on: { dialog: { title: '恢复主题默认外观？', msg: '会回到作者给这条线配的外观和配色。', ok: '恢复默认', then: { state: 'normal' } } } }] },
    render: ({ state, params }) => {
      if (!draft || state === 'normal') { draft = Object.assign({}, GP.look); if (params && params.theme != null) { const t = GP.theme(+params.theme); draft.theme = +params.theme; draft.fam = GP.famOf(t.look); draft.pal = t.look.palette || GP.defaultPal(draft.fam); draft.font = t.look.font || 'hand'; } }
      const d = draft;
      const okBanner = state === 'success' ? `<div class="banner" style="margin:0 16px 12px;background:rgba(48,209,88,.14);color:#5BE584">${I('check', 16)}已保存 · 下次进入这条线就用这套外观</div>` : state === 'error' ? `<div class="banner err" style="margin:0 16px 12px">${I('warn', 16)}没保存上，网络开小差了 <button class="link" style="margin-left:auto" data-state="submitting">重试</button></div>` : '';
      return `${okBanner}<div class="pad"><div class="gameplay-preview" id="gameplay-ed-prev">${preview(d)}</div></div>
        <div class="group-title">外观</div><div class="pad">${ui.seg(GP.LOOKS.map((l) => l[1]), GP.LOOKS.findIndex((l) => l[0] === d.fam)).replace('role="tablist"', 'role="tablist" data-ed="fam"')}</div>
        <div class="group-title" id="gameplay-ed-palh">${GP.PAL_HEAD[d.fam]}</div><div class="pad row" style="gap:14px;flex-wrap:wrap" id="gameplay-ed-pals">${palRow(d)}</div><div class="group-foot">圣诞配色只给「星尘」外观，用于圣诞寻树主题。</div>
        <div class="group-title">字体</div><div class="chips" data-ed="font">${GP.FONTS.map((f) => `<button class="${f[0] === d.font ? 'sel' : ''}" data-v="${f[0]}" style="font-family:${f[2]}">${f[1]}</button>`).join('')}</div>
        <div class="group-title">背景</div><div class="chips" data-ed="bg">${GP.BGS.map((b) => `<button class="${b[0] === d.bg ? 'sel' : ''}" data-v="${b[0]}">${b[1]}</button>`).join('')}</div>
        <div class="group-title">正文字号</div><div class="group"><div class="cell"><div class="tx"><b>字号</b><span id="gameplay-ed-size">${d.size} pt</span></div><div class="stepper"><button data-ed-size="-1" aria-label="减小">−</button><button data-ed-size="1" aria-label="增大">+</button></div></div><div class="cell"><div class="tx"><b>减少动态效果</b><span>星空漂移、雪花与路线绘制</span></div><button class="toggle" data-toggle="已减少动态效果" aria-label="减少动态效果"></button></div></div>
        <div class="cta" style="margin-top:20px"><button class="btn secondary" data-push="play-session" data-pstate="normal">试玩一下</button><button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-gp="ed-save">${state === 'submitting' ? '' : '保存外观'}</button></div>`;
    },
    bind: (root, { state }) => {
      const prev = root.querySelector('#gameplay-ed-prev');
      const paint = () => { prev.innerHTML = preview(draft); root.querySelector('#gameplay-ed-pals').innerHTML = palRow(draft); root.querySelector('#gameplay-ed-palh').textContent = GP.PAL_HEAD[draft.fam]; root.querySelector('#gameplay-ed-size').textContent = draft.size + ' pt'; };
      root.querySelector('[data-ed="fam"]').addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; draft.fam = GP.LOOKS[+b.dataset.p][0]; if (!GP.PAL_ORDER[draft.fam].includes(draft.pal) || draft.pal === 'xmas' && draft.fam !== 'stardust') draft.pal = GP.defaultPal(draft.fam); paint(); });
      root.querySelector('#gameplay-ed-pals').addEventListener('click', (e) => { const b = e.target.closest('[data-pal]'); if (!b) return; draft.pal = b.dataset.pal; paint(); });
      root.querySelectorAll('[data-ed="font"],[data-ed="bg"]').forEach((c) => c.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; draft[c.dataset.ed] = b.dataset.v; paint(); }));
      root.querySelectorAll('[data-ed-size]').forEach((b) => b.addEventListener('click', () => { draft.size = Math.max(14, Math.min(22, draft.size + +b.dataset.edSize)); paint(); }));
      if (state === 'submitting') setTimeout(() => { if (GP.top() === root) { Object.assign(GP.look, draft); GP.saveLook(); P.nav.setState('success'); } }, 900);
    },
  });
  GP.on('ed-save', () => P.nav.setState('submitting'));
})(window.Proto);
