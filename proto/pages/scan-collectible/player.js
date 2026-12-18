/* Player side: find it at the shop → collect → "My city collection" → item detail.
   sc-find = full-screen camera (type E), Apple Store "Placing an object" (× · AR|物体 · help, coaching glyph,
   "需要更多光线" capsule) + Best Buy item chips over the placed object + CapWords sticker result after collecting.
   sc-collection = CapWords sticker grid, solid silhouettes for not-yet-found, district chips.
   sc-item = IKEA product page (object on top with "View in 3D / View in room" pills) + grouped rows for the real place. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const at = P.ui.attrs;
  const SC = P.SC;
  const { sticker, ITEMS, item, rarChip } = SC;
  const CONSENT = { asked: false, keep: true };

  if (!document.getElementById('scp-css')) {
    const st = document.createElement('style'); st.id = 'scp-css';
    st.textContent = `
.scp-tap{position:absolute;inset:0;z-index:2;border:0;background:none}
.scp-res{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:0 28px 120px;text-align:center;background:radial-gradient(70% 45% at 50% 36%,#2b241e,#060606 72%);color:#fff}
.scp-res.gold{background:radial-gradient(70% 45% at 50% 36%,#3a3015,#060606 72%)}
.scp-res h2{font:700 28px var(--sysd,inherit);margin:30px 0 4px;letter-spacing:-.3px}
.scp-res .sub{color:#C7C7CC;font-size:15px}
.scp-res .ln{margin-top:14px;display:flex;align-items:center;gap:6px;color:#E5E5EA;font-size:14px;padding:8px 14px;border-radius:16px;background:rgba(255,255,255,.08)}
.scp-seal{position:absolute;right:46px;top:calc(env(safe-area-inset-top,0px) + 190px);width:92px;height:92px;border-radius:50%;border:3px solid #E2483D;color:#E2483D;display:flex;flex-direction:column;align-items:center;justify-content:center;transform:rotate(-14deg);font-weight:700;background:rgba(226,72,61,.06);animation:scseal .5s .35s cubic-bezier(.3,1.6,.5,1) both}
.scp-seal b{font-size:24px;line-height:1}.scp-seal span{font-size:10px;margin-top:4px;letter-spacing:.5px}
@keyframes scseal{from{opacity:0;transform:rotate(-14deg) scale(2.2)}}
.scp-coach{width:92px;height:92px}
/* collection */
.scc-hd{display:flex;justify-content:space-between;align-items:center;padding:0 18px 6px}
.scc-city{display:inline-flex;align-items:center;gap:4px;border:0;background:none;color:#fff;font:600 17px var(--sys,inherit);padding:0}
.scc-city svg{transform:rotate(90deg)}
.scc-n{color:#8E8E93;font-size:14px}.scc-n b{color:#fff;font-weight:600}
.scc-bar{height:6px;margin:0 18px 10px;border-radius:3px;background:#2C2C2E;overflow:hidden}.scc-bar b{display:block;height:100%;background:#fff;border-radius:3px}
.scc-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:22px 8px;padding:18px 14px 30px}
.scc-it{display:flex;flex-direction:column;align-items:center;gap:8px;border:0;background:none;color:#fff;padding:0;font-family:inherit;min-height:44px}
.scc-it .nm{font:700 14px var(--sysd,inherit);line-height:1.2;text-align:center}
.scc-it .sh{color:#8E8E93;font-size:12px;margin-top:-5px;text-align:center}
.scc-it.sil .nm{color:#8E8E93}
.scc-it .tg{position:relative}.scc-it .tg .sc-rar{position:absolute;right:-10px;top:-6px;padding:2px 6px;font-size:10px}
.scc-it[hidden]{display:none}
.scc-chips{display:flex;gap:8px;overflow-x:auto;padding:4px 16px 2px;scrollbar-width:none}
.scc-chips button{flex:none;height:34px;padding:0 14px;border-radius:17px;border:0;background:#1C1C1E;color:#fff;font:500 14px var(--sys,inherit)}
.scc-chips button.sel{background:#fff;color:#000}
/* item */
.sci .sc-hero{margin:0;height:320px}
.sci-body{padding:18px 18px 150px}
.sci-body h1{font:700 30px var(--sysd,inherit);margin:0;letter-spacing:-.4px}
.sci-tags{display:flex;gap:6px;flex-wrap:wrap;margin:10px 0 0}
.sci-story{color:#E5E5EA;font-size:16px;line-height:1.55;margin:14px 2px 0}
.sci-story.lock{color:#8E8E93}
.sci-shop{width:40px;height:40px;border-radius:12px;background:#2C2C2E center/cover;flex:none}`;
    document.head.appendChild(st);
  }

  // ---------- AR find at the shop ----------
  const COACH = '<svg class="scp-coach" viewBox="0 0 92 92" aria-hidden="true"><g fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"><path d="M46 14 72 28v30L46 72 20 58V28z"/><path d="M20 28 46 42l26-14M46 42v30"/><path d="M8 46h-4m4 0-3-3m3 3-3 3M84 46h4m-4 0 3-3m-3 3 3 3"/></g></svg>';
  const FIND = ['coaching', 'low-light', 'placed', 'object', 'consent', 'collected', 'hidden', 'already', 'not-here', 'ended'];
  const top = (seg) => `<div class="sc-top"><button class="sc-rb" aria-label="关闭"${at({ back: '' })}>${I('xmark', 18)}</button>
    <div class="sc-seg" role="tablist"><button class="${seg === 'ar' ? 'on' : ''}" role="tab" aria-selected="${seg === 'ar'}"${at({ state: 'placed' })}>AR</button><button class="${seg === 'obj' ? 'on' : ''}" role="tab" aria-selected="${seg === 'obj'}"${at({ state: 'object' })}>物体</button></div>
    <button class="sc-rb" aria-label="帮助"${at({ sheet: 'scp-help' })}>${I('info', 18)}</button></div>`;
  const placedObj = (it) => `<div class="sc-placed" style="top:50%">
      <div class="sc-chips"><button aria-label="它的故事"${at({ sheet: 'scp-story' })}>${I('info', 18)}</button><button aria-label="转一转"${at({ state: 'object' })}>${I('sparkle', 18)}</button><button aria-label="拍一张"${at({ toast: '已存到相册' })}>${I('camera', 18)}</button></div>
      <div class="sc-tag">${sticker(it.art, 24)}${esc(it.name)} · ${SC.RAR[it.rar][0]}</div>
      <span class="sc-sway">${sticker(it.art, 170)}</span><span class="sh"></span></div>`;
  const errCard = (k, h, p, acts) => `<div class="sc-card"><div class="k" style="color:#FF3B30">${k}</div><h3>${h}</h3><p>${p}</p><div class="row2">${acts}</div></div>`;
  function find(state, params) {
    const it = item(state === 'hidden' ? 'c9' : state === 'ended' ? 'c2' : (params.id || 'c1'));
    if (state === 'coaching' || state === 'low-light') return `<div class="sc-cam shop">${top('ar')}${state === 'low-light' ? '<div class="sc-cap">需要更多光线</div>' : ''}
      <button class="scp-tap" aria-label="模拟找到桌面"${at({ state: 'placed' })}></button>
      <div class="sc-coach">${COACH}<span>${state === 'low-light' ? '光线太暗，靠近灯一点' : '继续移动 iPhone'}</span></div>
      <div class="sc-bot"><p class="fine">对着桌面或地面慢慢移动</p></div></div>`;
    if (state === 'object') return `<div class="sc-cam stage">${top('obj')}
      <div class="sc-placed" data-scp-stage style="top:48%;touch-action:pan-y"><span class="scf-rot" style="display:block;transition:transform .4s cubic-bezier(.2,.8,.2,1);transform:perspective(500px) rotateY(var(--a,0deg))">${sticker(it.art, 200)}</span><span class="sh"></span></div>
      <div class="sc-bot"><p class="fine">左右拖动转一转</p><button class="btn primary"${at({ state: 'placed' })}>放回店里</button></div></div>`;
    if (state === 'collected' || state === 'hidden') {
      const gold = state === 'hidden';
      return `<div class="sc-cam dark"><div class="scp-res${gold ? ' gold' : ''}">
        <span class="sc-glow${gold ? ' gold' : ''} sc-pop">${sticker(it.art, 170)}</span>
        <h2>${esc(it.name)}</h2><span class="sub">${esc(it.shop)} · 上海 · ${esc(it.d)}</span>
        ${gold ? `<div style="margin-top:10px">${rarChip('hidden')}</div>` : ''}
        <span class="ln">${I('check', 14)}<span>已收进我的城市收藏</span><span>·</span><span>收藏编号 #${gold ? 4 : it.n}</span></span></div>
        <div class="scp-seal" aria-hidden="true"><b>收</b><span>12.18 · 上海</span></div>
        <div class="sc-top"><button class="sc-rb" aria-label="关闭"${at({ back: '' })}>${I('xmark', 18)}</button><span></span><span></span></div>
        <div class="sc-bot"><button class="btn primary"${at({ push: 'sc-clip', params: { id: it.id }, pstate: 'making' })}>做一段回顾片</button><button class="btn line"${at({ push: 'sc-collection' })}>看看我的收藏</button></div></div>`;
    }
    if (state === 'not-here') return `<div class="sc-cam shop dim">${top('ar')}
      ${errCard('还差一步', '要到店里才能收下', `<span>它只在店里出现。你现在离那儿 1.2 公里，可以先看看它。</span><br><b style="color:#000">${esc(it.shop)}</b>`, `<button class="btn line"${at({ push: 'sc-item', params: { id: it.id } })}>先看看它</button><button class="btn primary"${at({ asheet: SC.mapsSheet(it.shop) })}>导航过去</button>`)}</div>`;
    if (state === 'ended') return `<div class="sc-cam shop dim">${top('ar')}
      ${errCard('限时', '这一期已经结束', '「走马灯」只在 12月1日 到 12月15日 出现，现在收不到了。下一期开始时会提醒关注了豫园灯铺的人。', `<button class="btn line"${at({ push: 'sc-collection' })}>看看我的收藏</button><button class="btn primary"${at({ toggle: '已关注', toast: '已关注豫园灯铺' })}>关注这家店</button>`)}</div>`;
    const already = state === 'already';
    return `<div class="sc-cam shop">${top('ar')}${placedObj(it)}
      <div class="sc-bot">${already
        ? `<p class="fine">你在 12月18日 已经收下了它</p><div style="display:flex;gap:10px"><button class="btn line" style="flex:1"${at({ push: 'sc-collection' })}>看看收藏</button><button class="btn primary" style="flex:1.3"${at({ push: 'sc-clip', params: { id: it.id }, pstate: 'making' })}>做一段回顾片</button></div>`
        : `<p class="fine">你在店里，可以收下它</p><button class="btn primary"${at({ sc: 'collect' })}><span translate="no">${SC.L('收下', 'Collect')}</span></button>`}</div></div>`;
  }
  P.page({
    id: 'sc-find', title: '找到收藏品', area: '收藏品 · 玩家', route: null,
    states: FIND, nav: false, large: false, dockHide: true,
    render: ({ state, params }) => find(state, params),
    bind: (root, { state }) => {
      if (state === 'coaching') root._t = setTimeout(() => { if (root.isConnected) { P.haptic && P.haptic('selection'); P.nav.setState('placed'); } }, SC.reduce() ? 600 : 2200);
      if (state === 'consent') { CONSENT.asked = false; setTimeout(() => P.openSheet('sc-consent'), 380); }
      if (state === 'collected' || state === 'hidden') P.haptic && P.haptic('success');
      const stage = root.querySelector('[data-scp-stage]');
      if (stage) {
        const rot = stage.querySelector('.scf-rot'); let a = 0, x0 = null, a0 = 0;
        stage.addEventListener('pointerdown', (e) => { x0 = e.clientX; a0 = a; rot.style.transition = 'none'; stage.setPointerCapture(e.pointerId); });
        stage.addEventListener('pointermove', (e) => { if (x0 == null) return; a = Math.max(-75, Math.min(75, a0 + (e.clientX - x0) * 0.6)); rot.style.setProperty('--a', a + 'deg'); });
        const end = () => { x0 = null; rot.style.transition = ''; };
        stage.addEventListener('pointerup', end); stage.addEventListener('pointercancel', end);
      }
    },
  });
  P.sheets['scp-story'] = () => { const it = item('c1'); return `<h4>${esc(it.name)}</h4><div class="sc-sh" style="padding:0 18px 8px">
    <div style="display:flex;gap:6px;margin-bottom:12px">${rarChip(it.rar)}</div>
    <p style="color:#E5E5EA;font-size:16px;line-height:1.55;margin:0 2px 14px">${esc(it.story)}</p>
    <div class="sc-grp" style="background:#2C2C2E"><div class="sc-row"><span class="sci-shop" style="background-image:url(${SC.SHOP.img})"></span><span class="tx"><b>${esc(it.shop)}</b><span class="s">${esc(it.addr)}</span></span></div></div>
    <button class="btn primary" style="margin-top:14px" data-close>知道了</button></div>`; };
  P.sheets['scp-help'] = () => `<h4>怎么找到它</h4><div class="sc-sh" style="padding:0 18px 8px"><div class="sc-grp" style="background:#2C2C2E">
    <div class="sc-row"><span class="ic">${I('camera', 18)}</span><span class="tx"><b>对着桌面或地面慢慢移动</b><span class="s">找到平面后它会自己出现</span></span></div>
    <div class="sc-row"><span class="ic">${I('sparkle', 18)}</span><span class="tx"><b>光线暗时靠近灯</b><span class="s">太暗的话手机认不出平面</span></span></div>
    <div class="sc-row"><span class="ic">${I('pin', 18)}</span><span class="tx"><b>要在店里才能收下</b><span class="s">只确认一次你在店里，不会一直定位</span></span></div></div>
    <button class="btn primary" style="margin-top:14px" data-close>知道了</button></div>`;
  Object.assign(SC.on, {
    collect: () => { if (!CONSENT.asked) { P.openSheet('sc-consent'); return; } P.haptic && P.haptic('success'); P.nav.setState('collected'); },
    consent: (b) => { CONSENT.asked = true; CONSENT.keep = b.dataset.v === 'yes'; P.closeOverlays(); setTimeout(() => { if (!CONSENT.keep) P.toast('已收下，没有记录地点'); P.nav.setState('collected'); }, 300); },
  });

  // ---------- My city collection ----------
  const DISTRICTS = ['全部', '黄浦', '静安', '徐汇', '长宁', '虹口'];
  P.page({
    id: 'sc-collection', title: '我的城市收藏', area: '收藏品 · 玩家', route: null,
    states: ['normal', 'district', 'empty', 'loading', 'error', 'signed-out'],
    nav: { title: '我的城市收藏', right: [{ icon: 'info', label: '收藏品是什么', on: { sheet: 'scp-about' } }] },
    render: ({ state, ui }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看你在城市里找到的收藏品' });
      if (state === 'error') return ui.error({ detail: '收藏没有加载出来，检查网络后重试' });
      if (state === 'loading') return `<div class="scc-grid">${'<div class="sk" style="height:120px;border-radius:20px"></div>'.repeat(9)}</div>`;
      const found = ITEMS.filter((x) => x.found);
      const empty = state === 'empty';
      const sel = state === 'district' ? 1 : 0;
      const head = `<div class="scc-hd"><button class="scc-city"${at({ asheet: { title: '选择城市', items: [{ t: '上海', toast: '已在上海' }, { t: '杭州', toast: '杭州 · 已找到 0 / 6' }, { t: '纽约', toast: '纽约 · 已找到 0 / 9' }] } })}>上海${I('chev', 14)}</button><span class="scc-n">已找到 <b>${empty ? 0 : found.length}</b> / ${ITEMS.length}</span></div>
        <div class="scc-bar"><b style="width:${empty ? 0 : Math.round(found.length / ITEMS.length * 100)}%"></b></div>
        <div class="scc-chips" role="tablist">${DISTRICTS.map((d, i) => `<button class="${i === sel ? 'sel' : ''}" role="tab" aria-selected="${i === sel}" data-scc="${d}">${d}</button>`).join('')}</div>`;
      const cells = ITEMS.map((x) => {
        const got = !empty && x.found;
        const show = sel === 0 || x.d === DISTRICTS[sel];
        return `<button class="scc-it${got ? '' : ' sil'}" data-d="${x.d}"${show ? '' : ' hidden'} aria-label="${got ? esc(x.name) + '，' + esc(x.shop) : '还没找到，' + esc(x.shop)}"${at({ push: 'sc-item', params: { id: x.id }, pstate: got ? (x.rar === 'hidden' ? 'hidden' : 'normal') : (x.rar === 'hidden' ? 'locked-hidden' : 'locked') })}>
          <span class="tg">${sticker(x.art, 84, { sil: !got })}${x.rar !== 'common' ? `<span class="sc-rar ${SC.RAR[x.rar][1]}">${SC.RAR[x.rar][0]}</span>` : ''}</span>
          <span class="nm">${got ? esc(x.name) : '？？？'}</span><span class="sh">${x.rar === 'hidden' && !got ? '藏在某家店里' : esc(x.shop)}</span></button>`;
      }).join('');
      return `${head}${empty ? `<p class="sc-foot" style="margin:14px 22px 0;text-align:center">还没有收藏。去附近的店里找找看，到店就能收下</p>` : ''}<div class="scc-grid">${cells}</div>
        <p class="sc-foot" style="margin:0 22px 40px;text-align:center">收藏品不能买卖或转让，只能到店收下</p>`;
    },
    bind: (root) => {
      root.querySelectorAll('[data-scc]').forEach((b) => b.addEventListener('click', () => {
        const d = b.dataset.scc; P.haptic && P.haptic('selection');
        root.querySelectorAll('[data-scc]').forEach((x) => { x.classList.toggle('sel', x === b); x.setAttribute('aria-selected', x === b); });
        root.querySelectorAll('.scc-it').forEach((x) => { x.hidden = d !== '全部' && x.dataset.d !== d; });
      }));
    },
  });
  P.sheets['scp-about'] = () => `<h4>收藏品是什么</h4><div class="sc-sh" style="padding:0 18px 8px"><div class="sc-grp" style="background:#2C2C2E">
    <div class="sc-row"><span class="ic">${I('pin', 18)}</span><span class="tx"><b>店家扫的真东西</b><span class="s">每一件都是店里真实存在的招牌，到店才能在 AR 里找到</span></span></div>
    <div class="sc-row"><span class="ic">${I('lock', 18)}</span><span class="tx"><b>不能买卖，不能转让</b><span class="s">不是数字藏品，没有区块链，也不能花钱得到</span></span></div>
    <div class="sc-row"><span class="ic">${I('sparkle', 18)}</span><span class="tx"><b>限时和隐藏款</b><span class="s">限时的只在某些日子出现；隐藏款满足条件才出现，不靠抽奖</span></span></div></div>
    <button class="btn primary" style="margin-top:14px" data-close>知道了</button></div>`;

  // ---------- item detail ----------
  const ITEM_STATES = { normal: 'c1', hidden: 'c9', limited: 'c2', locked: 'c8', 'locked-hidden': 'c9' };
  P.page({
    id: 'sc-item', title: '收藏品', area: '收藏品 · 玩家', route: null,
    states: Object.keys(ITEM_STATES),
    nav: { title: '', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '删除找到记录', destructive: true, dialog: { title: '删除这条找到记录？', msg: '收藏品还在，只是不再显示你是哪天、在哪找到的', ok: '删除', danger: true, alert: true, then: { toast: '已删除找到记录' } } }, { t: '举报问题', push: 'report' }] } } }] },
    render: ({ state, params }) => {
      const locked = state === 'locked' || state === 'locked-hidden';
      const it = item(params.id || ITEM_STATES[state]);
      const isHidden = it.rar === 'hidden';
      const found = state === 'hidden' ? { found: '12月18日 20:31', n: 4 } : it;
      const gold = isHidden && !locked;
      const pills = locked ? '' : `<div class="pills"><button${at({ push: 'sc-find', params: { id: it.id }, pstate: 'already' })}>${I('camera', 15)}在 AR 里看看</button><button${at({ push: 'sc-find', params: { id: it.id }, pstate: 'object' })}>${I('sparkle', 15)}转一转</button></div>`;
      const tags = `${rarChip(it.rar, it.win)}${!locked ? '<span class="sc-rar" style="background:rgba(48,209,88,.16);color:#5BE584">已收下</span>' : ''}`;
      const story = locked ? (isHidden ? `<p class="sci-story lock">${esc(it.hint)}</p><p class="sci-story lock" style="margin-top:4px">找到后才能看到它的故事</p>` : '<p class="sci-story lock">找到后才能看到它的故事</p>') : `<p class="sci-story">${esc(it.story)}</p>`;
      const where = locked && isHidden ? '' : `<div class="sc-lbl"><span>${locked ? '在哪能找到' : '在哪找到的'}</span></div><div class="sc-grp">
          ${it.shop === SC.SHOP.name ? `<button class="sc-row"${at({ push: 'poi-detail', params: { id: SC.SHOP.id } })}><span class="sci-shop" style="background-image:url(${SC.SHOP.img})"></span><span class="tx"><b>${esc(it.shop)}</b><span class="s">${esc(it.addr)}</span></span><span class="chev">${I('chev', 14)}</span></button>` : `<div class="sc-row"><span class="ic">${I('pin', 18)}</span><span class="tx"><b>${esc(it.shop)}</b><span class="s">${esc(it.addr)}</span></span></div>`}
          <button class="sc-row"${at({ asheet: SC.mapsSheet(it.shop) })}><span class="ic">${I('map', 18)}</span><span class="tx"><b>导航过去</b></span><span class="chev">${I('chev', 14)}</span></button>
        </div>`;
      const when = locked ? '' : `<div class="sc-lbl"><span>哪天找到的</span></div><div class="sc-grp">
          <div class="sc-row"><span class="ic">${I('calendar', 18)}</span><span class="tx"><b>${esc(found.found)}</b><span class="s">收藏编号 #${found.n}</span></span></div></div>
          <p class="sc-foot">只有你自己看得到。可以在右上角「…」里删掉这条找到记录</p>`;
      return `<div class="sci"><div class="sc-hero"><span class="sc-glow${gold ? ' gold' : ''}">${sticker(it.art, 190, { sil: locked, cls: locked ? '' : 'sc-sway' })}</span>${pills}</div>
        <div class="sci-body"><h1>${locked ? '？？？' : esc(it.name)}</h1><div class="sci-tags">${tags}</div>${story}${where}${when}
        <p class="sc-foot" style="margin-top:20px">收藏品不能买卖或转让</p></div></div>
        ${locked ? '' : `<div class="sc-dock"><button class="btn primary"${at({ push: 'sc-clip', params: { id: it.id }, pstate: 'making' })}>做一段回顾片</button></div>`}`;
    },
  });
})(window.Proto);
