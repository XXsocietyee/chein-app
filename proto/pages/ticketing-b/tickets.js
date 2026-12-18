/* ticketing-b · 票夹 (subpackageMember/signup), 入场码全屏出示, 优惠券包 (coupon-wallet), 优惠券核销码 (coupon-qr). */
(function (P) {
  const B = P.ticketingB;
  const { ui } = P;
  const I = P.icon;
  const A = ui.attrs;
  const esc = P.esc;

  /* ======================= 票夹 ticket-wallet ======================= */
  const W = { cur: 0, flipped: false, qr: 'idle', seed: 1 };
  const tickets = () => B.tickets;

  function cardHtml(t, i) {
    const front = `<div class="ticketing-b-face ticketing-b-front${t.locked ? ' locked' : ''}">
        <span class="ticketing-b-go" style="background:${t.color}">${I('tb-go', 15)}</span>
        <div class="ticketing-b-wt"><b>${esc(t.title)}</b><span>${esc(t.sub)}</span>${t.tag ? `<em>${esc(t.tag)}</em>` : ''}</div>
        ${t.img ? `<div class="ticketing-b-wim" style="background-image:url(${t.img})"></div>` : `<div class="ticketing-b-wim illus">${I('route', 96)}</div>`}
        <i class="ticketing-b-spec"></i></div>`;
    const back = t.locked ? '' : `<div class="ticketing-b-face ticketing-b-back">
        <b class="bn">${esc(t.title)}</b>
        ${t.completed ? '' : `<div class="ticketing-b-qrbox" data-qr></div>`}
        ${t.expiry ? `<span class="exp">${esc(t.expiry)}</span>` : ''}</div>`;
    return `<div class="ticketing-b-wc" data-i="${i}" role="button" tabindex="0" aria-label="${esc(t.title)}"><div class="ticketing-b-flip">${front}${back}</div></div>`;
  }

  P.page({
    id: 'ticket-wallet', title: '票夹', area: '票夹与券', route: '/subpackageMember/signup/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'flipped', 'qr-error', 'locked', 'focus-loading', 'focus-missing'],
    refs: { normal: 'A39-signup-tickets', empty: 'A40-signup-empty', loading: 'A61-signup-loading', flipped: 'A41-signup-expired' },
    nav: { title: '', clear: true },
    render: ({ state }) => {
      const list = tickets();
      const head = `<div class="ticketing-b-wl-t">票夹</div>`;
      const shell = (inner, bg) => `<div class="ticketing-b-wl">${bg || ''}<div class="ticketing-b-wmask"></div>${head}${inner}</div>`;
      if (state === 'loading') return shell(`<div class="ticketing-b-wl-sk"><div class="sk ticketing-b-sk-card"></div><span>正在加载我的票</span></div>`);
      if (state === 'focus-loading') return shell(`<div class="ticketing-b-wl-sk"><div class="sk ticketing-b-sk-card"></div><span>正在定位原报名凭证</span></div>`);
      if (state === 'error') return shell(ui.error({ title: '票夹没能打开', detail: ' ', label: '重试' }));
      if (state === 'focus-missing') return shell(ui.error({ title: '未定位到原报名凭证', detail: '未定位到原报名凭证，请返回参与记录确认或重试', label: '重试' }));
      if (state === 'signed-out') return shell(ui.signedOut({ title: '登录后查看票夹', detail: ' ' }));
      if (state === 'empty') return shell(ui.empty({ icon: 'ticket', title: '还没有票', action: { label: '去探索', on: { tab: 'home' } } }));
      if (state === 'locked') { W.cur = list.findIndex((t) => t.locked); W.flipped = false; }
      if (state === 'flipped' || state === 'qr-error') { W.cur = 0; W.flipped = true; W.qr = state === 'qr-error' ? 'error' : 'ready'; }
      if (state === 'normal' && W.qr === 'error') { W.flipped = false; W.qr = 'idle'; }
      const bg = list.map((t, i) => `<div class="ticketing-b-wbg" data-bg="${i}" style="background-image:url(${t.img || 'assets/home-bg.jpg'})"></div>`).join('');
      return shell(`
        <button class="ticketing-b-team gone" data-tb="wl-team" aria-label="打开我的队伍"><span class="k">我的队伍</span><b class="v"></b><span class="n"></span>${I('chev', 13)}</button>
        <div class="ticketing-b-deck" data-deck>${list.map(cardHtml).join('')}
          <div class="ticketing-b-strip l" aria-hidden="true"></div><div class="ticketing-b-strip r" aria-hidden="true"></div></div>
        <button class="ticketing-b-start" data-tb="wl-start"><span class="fill"></span><span class="shine"></span><span class="lbl">${I('play', 13)}<span data-lbl>开始游戏</span></span></button>
        <div class="ticketing-b-burst"></div>`, bg);
    },
    bind: (root, ctx) => {
      const wl = root.querySelector('.ticketing-b-wl');
      const deck = root.querySelector('[data-deck]');
      if (!deck) return;
      const list = tickets();
      const cards = [...deck.querySelectorAll('.ticketing-b-wc')];
      const start = root.querySelector('.ticketing-b-start');
      const team = root.querySelector('.ticketing-b-team');
      W.cur = Math.max(0, Math.min(W.cur, list.length - 1));

      function drawQr() {
        const t = list[W.cur];
        const box = cards[W.cur] && cards[W.cur].querySelector('[data-qr]');
        if (!box) return;
        if (W.qr === 'loading') box.innerHTML = '<span class="tip">生成中…</span>';
        else if (W.qr === 'error') box.innerHTML = '<button class="tip" data-tb="wl-qr-retry" aria-label="重新生成入场码">重新生成</button>';
        else if (W.qr === 'ready') box.innerHTML = B.qr(t.id + W.seed, 196);
        else box.innerHTML = '';
      }
      function layout() {
        const t = list[W.cur];
        cards.forEach((c, i) => {
          const d = i - W.cur;
          c.className = 'ticketing-b-wc ' + (d === 0 ? 'c' : d === -1 ? 'p' : d === 1 ? 'n' : d < 0 ? 'pp' : 'nn') + (d === 0 && W.flipped ? ' flipped' : '');
          c.setAttribute('aria-label', d === 0 ? ((t.locked ? t.tag : (W.flipped ? '翻回正面' : '出示入场码')) + '，' + t.title) : ((d > 0 ? '下一张票：' : '上一张票：') + list[i].title));
          c.setAttribute('aria-hidden', String(Math.abs(d) > 1 || (W.flipped && d !== 0)));
        });
        deck.classList.toggle('flipped', W.flipped);
        root.querySelectorAll('[data-bg]').forEach((b) => b.classList.toggle('vis', Number(b.dataset.bg) === W.cur));
        const showStart = !t.locked && !t.noGame;
        start.classList.toggle('gone', !showStart);
        start.querySelector('[data-lbl]').textContent = t.completed ? '查看记录' : '开始游戏';
        start.setAttribute('aria-label', (t.completed ? '查看记录' : '开始游戏') + '：' + t.title);
        team.classList.toggle('gone', !t.team || W.flipped);
        if (t.team) { team.querySelector('.v').textContent = t.team.title; team.querySelector('.n').textContent = t.team.n; }
        drawQr();
      }
      function go(i) {
        if (i < 0 || i >= list.length || i === W.cur) return;
        W.cur = i; W.flipped = false; W.qr = 'idle'; layout();
      }
      function flip() {
        const t = list[W.cur];
        if (t.locked) return;
        W.flipped = !W.flipped;
        if (W.flipped && !t.completed) {
          W.qr = 'loading'; layout();
          clearTimeout(W.qt); W.qt = setTimeout(() => { if (B.alive(root) && W.flipped && W.qr === 'loading') { W.qr = 'ready'; drawQr(); } }, 650);
        } else { W.qr = W.flipped ? W.qr : 'idle'; layout(); }
      }
      /* drag / swipe (pointer) with the specular band; tap = flip or bring the side card in */
      let x0 = null; let dx = 0; let dragged = false;
      deck.addEventListener('pointerdown', (e) => { if (W.flipped) return; x0 = e.clientX; dx = 0; dragged = false; });
      deck.addEventListener('pointermove', (e) => {
        if (x0 == null) return;
        dx = e.clientX - x0;
        if (Math.abs(dx) > 6) { dragged = true; deck.classList.add('drag'); deck.style.setProperty('--dx', dx + 'px'); }
      });
      const end = () => {
        if (x0 == null) return;
        deck.classList.remove('drag'); deck.style.removeProperty('--dx');
        if (dragged && Math.abs(dx) > 60) go(W.cur + (dx < 0 ? 1 : -1));
        x0 = null;
      };
      deck.addEventListener('pointerup', end); deck.addEventListener('pointercancel', end); deck.addEventListener('pointerleave', end);
      deck.addEventListener('click', (e) => {
        if (dragged) { dragged = false; return; }
        if (e.target.closest('[data-push],[data-tb]')) return;
        const c = e.target.closest('.ticketing-b-wc'); if (!c) return;
        const i = Number(c.dataset.i);
        if (i === W.cur) flip(); else go(i);
      });
      deck.addEventListener('keydown', (e) => {
        if (e.key === 'ArrowRight') go(W.cur + 1);
        else if (e.key === 'ArrowLeft') go(W.cur - 1);
        else if ((e.key === 'Enter' || e.key === ' ') && e.target.classList.contains('c')) { e.preventDefault(); flip(); }
      });
      B.act('wl-qr-retry', () => { W.qr = 'loading'; drawQr(); setTimeout(() => { if (B.alive(root)) { W.qr = 'ready'; W.seed++; drawQr(); } }, 700); });
      B.act('wl-team', () => { const t = list[W.cur]; if (t.team) P.nav.push('team-detail', { title: t.team.title }); });
      B.act('wl-start', () => {
        const t = list[W.cur];
        if (t.completed) { P.nav.push('roam-history', { id: t.id }); return; }
        if (wl.classList.contains('go')) return;
        wl.classList.add('go');
        setTimeout(() => { if (!B.alive(root)) return; P.nav.push('play-session', { id: t.id, title: t.title }); setTimeout(() => wl.classList.remove('go'), 500); }, 1000);
      });
      layout();
      requestAnimationFrame(() => setTimeout(() => start.classList.add('lit'), 120));
    },
  });

  /* ======================= 入场码全屏 ticket-detail ======================= */
  function presentTools(bright, land) {
    return `<div class="ticketing-b-tools">
      <button class="glass-btn${bright ? ' on' : ''}" data-tb="pr-bright" aria-pressed="${bright}">${I('tb-sun', 17)}调亮</button>
      <button class="glass-btn${land ? ' on' : ''}" data-tb="pr-rotate" aria-pressed="${land}">${I('tb-rotate', 17)}横屏出示</button>
      <button class="glass-btn" data-tb="pr-wallet">${I('tb-wallet', 17)}钱包</button></div>`;
  }
  /* shared timer: every present screen refreshes its code every N seconds and stops when it leaves */
  /* the countdown is one whole sentence per language, so it never mixes scripts (AUDIT-2 P1 #21) */
  function cdText(n) { return P.lang && P.lang() === 'en' ? `QR code refreshes in ${n} s` : `二维码 ${n} 秒后自动刷新`; }
  function countdown(root, secs, onTick) {
    let left = secs;
    const el = root.querySelector('[data-cd]');
    const tick = () => {
      if (!B.alive(root)) { clearInterval(h); return; }
      left -= 1;
      if (left <= 0) { left = secs; onTick(); }
      if (el) el.textContent = el.dataset.cdTpl ? cdText(left) : String(left);
    };
    const h = setInterval(tick, 1000);
    if (el) el.textContent = String(left);
    return () => { left = secs; if (el) el.textContent = String(left); };
  }
  B.present = { tools: presentTools, countdown };
  const PR = { bright: true, land: false, seed: 0 };
  B.act('pr-bright', (el) => {
    PR.bright = !PR.bright;
    const pr = B.top().querySelector('.ticketing-b-present'); if (pr) pr.classList.toggle('bright', PR.bright);
    el.classList.toggle('on', PR.bright); el.setAttribute('aria-pressed', String(PR.bright));
    P.toast(PR.bright ? '已调至最高亮度，离开后恢复' : '已恢复原亮度');
  });
  B.act('pr-rotate', (el) => {
    PR.land = !PR.land;
    const pr = B.top().querySelector('.ticketing-b-present'); if (pr) pr.classList.toggle('land', PR.land);
    el.classList.toggle('on', PR.land); el.setAttribute('aria-pressed', String(PR.land));
  });
  B.act('pr-wallet', () => P.openActionSheet({ title: '添加到钱包后，到场时锁屏也能出示', items: [{ t: '添加到 Apple 钱包', toast: '已添加到 Apple 钱包' }, { t: '保存到相册（截图码不可用）', toast: '动态码截图无效，请现场出示' }] }));

  if (P.stateNames) Object.assign(P.stateNames, { void: '已作废' });
  P.page({
    id: 'ticket-detail', title: '入场码', area: '票夹与券', route: null,
    states: ['normal', 'loading', 'error', 'offline', 'used', 'expired', 'landscape', 'void', 'signed-out'],
    nav: (ctx) => ({ title: '入场码', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '查看订单', push: 'order-detail', params: { id: (B.tickets.find((t) => t.id === ctx.params.id) || B.tickets[0]).order } }, { t: '申请退票', push: 'refund', params: { id: (B.tickets.find((t) => t.id === ctx.params.id) || B.tickets[0]).order } }, { t: '联系客服', sheet: 'cs' }] } } }] }),
    sheets: { cs: B.csSheet },
    render: ({ state, params }) => {
      const t = B.tickets.find((x) => x.id === params.id) || B.tickets[0];
      const o = B.order(t.order);
      if (state === 'loading') return `<div class="ticketing-b-present"><div class="sk" style="width:310px;height:430px;border-radius:28px"></div></div>`;
      if (state === 'used') {
        return `<div class="ticketing-b-result"><span class="ring">${I('check', 44)}</span><b>已核销</b><p>12月12日 19:31 · 外滩老码头 入口 A<br>${esc(t.title)} · ${esc(o.ticket)} × ${o.qty}</p></div>
          <div class="pad gap12"><button class="btn primary"${A({ push: 'play-session', params: { id: t.id, title: t.title } })}>${I('play', 15)}开始游戏</button><button class="btn secondary" data-back>返回票夹</button></div>`;
      }
      /* State gaps (account area): the order was refunded or cancelled after the ticket was saved (widget, push, recent page);
         the session expired while the ticket stayed on screen. */
      if (state === 'void') {
        return `<div class="ticketing-b-result"><span class="ring mute">${I('xmark', 36)}</span><b>这张票已作废</b><p>订单已退款或取消，入场码不再有效</p></div>
          <div class="pad gap12"><button class="btn primary"${A({ push: 'order-detail', params: { id: t.order } })}>查看订单</button></div>`;
      }
      if (state === 'signed-out') return ui.signedOut({ title: '入场码暂不可出示', detail: '登录购票的账号后出示入场码' });
      if (state === 'expired') {
        return `<div class="ticketing-b-result"><span class="ring mute">${I('clock', 40)}</span><b>这张票已过期</b><p>过期的票不再出现在票夹里，订单记录仍可在「我的订单」查看</p></div>
          <div class="pad gap12"><button class="btn primary" data-push="activity-list">看看其他场次</button><button class="btn secondary"${A({ push: 'order-detail', params: { id: t.order } })}>查看订单</button></div>`;
      }
      if (state === 'landscape') PR.land = true; else if (PR.last === 'landscape') PR.land = false; PR.last = state;
      const land = PR.land;
      const qr = state === 'error'
        ? `<div class="qr dim">${B.qr('x', 210)}<div class="over">出码失败<button data-tb="pr-retry">点此重试</button></div></div>`
        : `<div class="qr" data-tb="pr-tapqr" role="button" aria-label="点击刷新二维码">${B.qr(t.id + PR.seed, 210)}${state === 'offline' ? '' : '<i class="ticketing-b-scan" aria-hidden="true"></i>'}</div>`;
      return `${state === 'offline' ? ui.offline() : ''}<div class="ticketing-b-present${PR.bright ? ' bright' : ''}${land ? ' land' : ''}">
        <div class="ticketing-b-qrcard">
          <h2>${esc(t.title)}</h2><div class="sub">${esc(t.sub)}</div>
          ${qr}
          <div class="cd">${state === 'offline' ? '离线码 · 10 分钟内有效' : state === 'error' ? '二维码未加载' : `<span data-cd data-cd-tpl="1">${cdText(30)}</span>`}${state === 'error' ? '' : `<button data-tb="pr-refresh">${I('tb-refresh', 13)}刷新</button>`}</div>
          <div class="meta"><span>票种</span><span>${esc(o.ticket)} × ${o.qty}</span><span>有效期</span><span>${esc(t.expiry || '—')}</span><span>订单号</span><span data-tb="copy" data-text="${o.no}" role="button">${o.no.slice(0, 6)}…${o.no.slice(-4)} ${I('tb-copy', 12)}</span></div>
        </div>
        ${presentTools(PR.bright, land)}
        <div class="ticketing-b-note">动态码每 30 秒刷新一次，截图无效。请向工作人员出示，核销后自动跳转。</div>
        <button class="ticketing-b-dev" data-state="used">模拟：工作人员扫码核销</button>
      </div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'landscape') PR.land = true;
      const reset = countdown(root, 30, () => { PR.seed++; const q = root.querySelector('.qr[data-tb]'); if (q) q.innerHTML = B.qr((ctx.params.id || 'w1') + PR.seed, 210) + '<i class="ticketing-b-scan" aria-hidden="true"></i>'; });
      const refresh = () => { PR.seed++; reset(); const q = root.querySelector('.qr[data-tb]'); if (q) { q.innerHTML = B.qr((ctx.params.id || 'w1') + PR.seed, 210) + '<i class="ticketing-b-scan" aria-hidden="true"></i>'; } P.toast('二维码已刷新'); };
      B.act('pr-refresh', refresh);
      B.act('pr-tapqr', refresh);
      B.act('pr-retry', (el) => { el.textContent = '生成中…'; setTimeout(() => { if (B.alive(root)) P.nav.setState('normal'); }, 700); });
      if (PR.bright && ctx.state === 'normal' && Date.now() - (PR.told || 0) > 8000) { PR.told = Date.now(); P.toast('已调至最高亮度，离开后恢复'); }
    },
  });
  B.act('copy', (el) => B.copy(el.dataset.text, el.dataset.label || '已复制'));

  /* ======================= 优惠券包 coupon-wallet ======================= */
  const CW = { tab: 0 };
  const tabMatch = (c, tab) => tab === 0 || (tab === 1 && c.status === 0) || (tab === 2 && c.status === 1) || (tab === 3 && (c.status === 2 || c.status === 3));
  function couponCard(c) {
    const usable = c.status === 0;
    const tone = c.status === 0 ? (c.notStarted ? 'info' : 'ok') : c.status === 1 ? '' : 'err';
    const pstate = c.status === 0 ? (c.notStarted ? 'not-started' : 'normal') : c.status === 1 ? 'used' : c.status === 2 ? 'expired' : 'unavailable';
    const open = usable ? A({ push: 'coupon-detail', params: { id: c.id, name: c.name }, pstate }) : '';
    return `<div class="ticketing-b-cp${usable ? ' usable' : ' dim'} ticketing-b-ins" data-cp="${c.id}" data-status="${c.status}"${open}>
      <div class="hd"><b>${esc(c.name)}</b><span class="ticketing-b-pill ${tone}">${c.notStarted ? '未开始' : B.couponStatus[c.status]}</span></div>
      ${c.desc ? `<div class="desc">${esc(c.desc)}</div>` : ''}
      ${c.shop ? `<div class="shop"><span class="addr" data-tb="cw-map" role="button">${I('tb-shop', 12)} ${esc(c.shop)}</span><button class="nv" data-tb="cw-map">${I('pin', 12)}导航</button></div>` : ''}
      <div class="ft"><span>${esc(c.date)}</span>${usable ? `<span class="go">${c.notStarted ? '查看可用时间' : '出示核销码'}${I('chev', 12)}</span>` : ''}</div>
    </div>`;
  }
  P.page({
    id: 'coupon-wallet', title: '优惠券', area: '票夹与券', route: '/subpackageMember/coupon-wallet/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'no-permission'],
    large: false,
    nav: { title: '优惠券' },
    render: ({ state }) => {
      const tabs = ui.seg(['全部', '待使用', '已使用', '已过期'], state === 'normal' ? CW.tab : 0);
      if (state === 'signed-out') return tabs + ui.signedOut({ title: '登录后查看我的优惠券', detail: ' ' });
      if (state === 'no-permission') return tabs + ui.noPermission({ title: '当前身份不能查看这些优惠券', detail: ' ', action: { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      if (state === 'loading') return tabs + ui.skeleton('cards');
      if (state === 'error') return tabs + ui.error({ title: '优惠券暂时没能打开', detail: ' ', label: '重试' });
      if (state === 'empty') return tabs + ui.empty({ icon: 'gift', title: '这里还没有优惠券' });
      return `${tabs}<div style="height:8px"></div><div data-cplist>${B.coupons.map(couponCard).join('')}</div>
        <div data-cpempty hidden>${ui.empty({ icon: 'gift', title: '当前筛选暂无优惠券' })}</div>`;
    },
    bind: (root, ctx) => {
      B.act('cw-map', () => P.toast('正在打开地图'));
      if (ctx.state !== 'normal') return;
      const apply = (tab) => {
        CW.tab = tab; let n = 0;
        root.querySelectorAll('[data-cp]').forEach((c) => { const on = tabMatch(B.coupons.find((x) => x.id === c.dataset.cp), tab); c.hidden = !on; if (on) { n++; c.classList.remove('ticketing-b-ins'); void c.offsetWidth; c.classList.add('ticketing-b-ins'); } });
        root.querySelector('[data-cpempty]').hidden = n > 0;
      };
      root.querySelectorAll('[data-seg] button').forEach((b) => b.addEventListener('click', () => apply(Number(b.dataset.p))));
      B.act('cw-all', () => root.querySelector('[data-seg] button[data-p="0"]').click());
      apply(CW.tab);
    },
  });

  /* ======================= 优惠券出示 coupon-detail (coupon-qr) ======================= */
  /* subpackageMember/coupon-qr: back-only nav except while useStatus==0 (sheet covers it).
     Bright code is cy-qr-voucher inside a player full scene-sheet. No rules, brightness, landscape, or wallet. */
  const CQ = { seed: 1, hop: false };
  const CQ_NAV_OFF = { normal: 1, loading: 1, error: 1, 'poll-error': 1, 'not-started': 1, disabled: 1 };
  const CQ_ERR = {
    error: '二维码未加载',
    disabled: '优惠券出示码暂不可用，请联系管理员',
    'login-pending': '登录状态待确认，请登录后重试',
    revoked: '优惠券已撤销或不存在',
  };
  if (typeof document !== 'undefined' && !document.getElementById('xm-cq')) {
    const st = document.createElement('style');
    st.id = 'xm-cq';
    st.textContent = `
.xm-cq-sheet{position:absolute;inset:0;z-index:5;display:flex;align-items:flex-end;padding:0 12px 12px;box-sizing:border-box}
.xm-cq-mask{position:absolute;inset:0;background:rgba(0,0,0,.5)}
.xm-cq-panel{position:relative;z-index:1;width:100%;height:80%;max-height:calc(100% - 62px);background:rgba(44,44,46,.98);border-radius:24px;display:flex;flex-direction:column;overflow:hidden;color:#fff}
.xm-cq-head{display:flex;align-items:center;gap:8px;padding:8px 16px 4px;flex:none}
.xm-cq-head b{flex:1;min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font:700 18px/1.3 var(--sysd)}
.xm-cq-x{width:44px;height:44px;border:0;background:transparent;color:#fff;display:grid;place-items:center;padding:0;cursor:pointer;flex:none}
.xm-cq-body{flex:1;min-height:0;overflow:auto;display:flex;flex-direction:column;align-items:center;padding:0 16px 24px}
.xm-cq-card{width:100%;max-width:300px;box-sizing:border-box;margin-top:8px;padding:24px;border-radius:16px;background:#fff;display:flex;flex-direction:column;align-items:center}
.xm-cq-code{position:relative;width:220px;height:220px;display:grid;place-items:center}
.xm-cq-code .ticketing-b-qrsvg{width:220px;height:220px}
.xm-cq-corner{position:absolute;width:20px;height:20px;border:3px solid #0A0A0A;border-radius:2px}
.xm-cq-corner.tl{top:-6px;left:-6px;border-right:0;border-bottom:0}
.xm-cq-corner.tr{top:-6px;right:-6px;border-left:0;border-bottom:0}
.xm-cq-corner.bl{bottom:-6px;left:-6px;border-right:0;border-top:0}
.xm-cq-corner.br{bottom:-6px;right:-6px;border-left:0;border-top:0}
.xm-cq-ph{width:220px;height:220px;border-radius:8px;background:#F1F4F7;display:grid;place-items:center}
.xm-cq-spin{width:28px;height:28px;border:3px solid #E8ECF1;border-top-color:#0A0A0A;border-radius:50%;animation:xm-cq-spin .8s linear infinite}
@keyframes xm-cq-spin{to{transform:rotate(360deg)}}
.xm-cq-count{margin-top:12px;color:#64748B;font-size:12px;font-variant-numeric:tabular-nums}
.xm-cq-sec{margin-top:24px;min-height:36px;padding:0 16px;border-radius:100px;border:1px solid rgba(255,255,255,.24);background:transparent;color:#F6F7FA;font:600 12px var(--sys);cursor:pointer}
.xm-cq-err{width:100%;max-width:300px;min-height:220px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;padding:24px;box-sizing:border-box}
.xm-cq-err b{color:#F6F7FA;font:600 18px/1.4 var(--sysd);text-align:center;word-break:break-all}
.xm-cq-retry{min-height:44px;padding:0 24px;border:0;border-radius:100px;background:#F8F8F8;color:#0A0A0A;font:600 12px var(--sys);cursor:pointer}
.xm-cq-poll{position:absolute;left:16px;right:16px;bottom:24px;z-index:6;pointer-events:none;display:flex;align-items:flex-start;gap:12px;padding:8px 12px;border-radius:12px;background:rgba(213,131,0,.18);color:#F8F8F8}
.xm-cq-poll .ic{color:#D58300;flex:none;margin-top:1px}
.xm-cq-poll b{display:block;font:600 14px/1.2 var(--sys)}
.xm-cq-poll span{display:block;margin-top:4px;color:#C7C7C7;font-size:12px;line-height:1.4}
.xm-cq-page{padding:24px 16px;display:flex;flex-direction:column;align-items:center;box-sizing:border-box}
.xm-cq-rcard{width:100%;box-sizing:border-box;margin-bottom:24px;padding:16px;border-radius:16px;background:#1C1C1E;box-shadow:inset 0 1px 0 rgba(255,255,255,.08)}
.xm-cq-rcard .nm{font:600 16px var(--sysd);color:#F8F8F8}
.xm-cq-rcard .ds{margin-top:8px;color:#C7C7C7;font-size:12px;line-height:1.4}
.xm-cq-rcard .vd{margin-top:12px;color:#A8A8A8;font-size:12px}
.xm-cq-result{margin-top:32px;display:flex;flex-direction:column;align-items:center}
.xm-cq-badge{width:60px;height:60px;border-radius:50%;background:#22C55E;color:#0A0A0A;display:grid;place-items:center}
.xm-cq-result .tx{margin-top:16px;font:600 18px var(--sysd);color:#F8F8F8}
.xm-cq-result.exp .tx{color:#C7C7C7;margin-top:0}
.xm-cq-result .sub{margin-top:8px;color:#A8A8A8;font-size:12px}
.xm-cq-shell{min-height:70%;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:24px 16px;text-align:center;box-sizing:border-box}
.xm-cq-shell.bare{min-height:100%;padding-top:78px}
.xm-cq-shell .g{color:#F8F8F8;margin-bottom:12px}
.xm-cq-shell b{font:600 18px var(--sysd);color:#F8F8F8}
.xm-cq-shell p{margin:8px 0 0;max-width:28ch;color:#C7C7C7;font-size:14px;line-height:1.4}
.xm-cq-cta{margin-top:12px;height:44px;padding:0 16px;border:0;border-radius:100px;background:#F8F8F8;color:#0A0A0A;font:600 12px var(--sys);cursor:pointer}
`;
    document.head.appendChild(st);
  }
  const cqCorners = '<i class="xm-cq-corner tl"></i><i class="xm-cq-corner tr"></i><i class="xm-cq-corner bl"></i><i class="xm-cq-corner br"></i>';
  function cqCoupon(state, params) {
    if (state === 'not-started') return B.coupons[1];
    if (state === 'used') return B.coupons[2];
    if (state === 'expired') return B.coupons[3];
    if (state === 'unavailable') return B.coupons[4];
    if (state === 'login-pending' || state === 'revoked') return { id: 'q0', name: '优惠券', desc: '' };
    return B.coupons.find((x) => x.id === (params && params.id)) || B.coupons[0];
  }
  function cqShell(o) {
    return `<div class="xm-cq-shell${o.bare ? ' bare' : ''}">${o.glyph ? `<span class="g">${I(o.glyph, 32)}</span>` : ''}<b>${esc(o.title)}</b>${o.sub ? `<p>${esc(o.sub)}</p>` : ''}${o.cta ? `<button class="xm-cq-cta"${A(o.on)}>${esc(o.cta)}</button>` : ''}</div>`;
  }
  function cqSheet(title, body, poll) {
    return `<div class="xm-cq-sheet"><div class="xm-cq-mask"></div><div class="xm-cq-panel"><div class="xm-cq-head"><b>${esc(title)}</b><button class="xm-cq-x" data-back aria-label="关闭">${I('xmark', 18)}</button></div><div class="xm-cq-body">${body}</div></div>${poll || ''}</div>`;
  }
  P.page({
    id: 'coupon-detail', title: '优惠券出示', area: '票夹与券', route: '/subpackageMember/coupon-qr/index',
    states: ['normal', 'loading', 'error', 'poll-error', 'used', 'expired', 'unavailable', 'not-started', 'not-mine', 'missing-param', 'login-pending', 'revoked', 'disabled'],
    large: false,
    nav: ({ state }) => (CQ_NAV_OFF[state] ? false : { title: '' }),
    render: ({ state, params }) => {
      const c = cqCoupon(state, params);
      if (state === 'not-mine') return cqShell({ title: '这张券不在你的券包里', cta: '返回', on: { back: '' } });
      if (state === 'missing-param') return cqShell({ glyph: 'info', title: '链接已失效', cta: '返回', on: { back: '' } });
      if (state === 'not-started') return cqShell({ bare: true, glyph: 'clock', title: '还没到可用时间', sub: '2026.12.15 起可用', cta: '重新获取', on: { busy: '', 'busy-then': { state: 'not-started' } } });
      if (state === 'used' || state === 'expired' || state === 'unavailable') {
        const valid = state === 'expired' ? '<div class="vd">有效期至 2026.12.01</div>' : '';
        const desc = c.desc ? `<div class="ds">${esc(c.desc)}</div>` : '';
        const result = state === 'used'
          ? `<div class="xm-cq-result"><span class="xm-cq-badge">${I('check', 28)}</span><div class="tx">已核销</div><div class="sub">2026.12.09 20:41</div></div>`
          : `<div class="xm-cq-result exp"><div class="tx">${state === 'expired' ? '该券已过期' : '该券已失效'}</div></div>`;
        return `<div class="xm-cq-page"><div class="xm-cq-rcard"><div class="nm">${esc(c.name)}</div>${desc}${valid}</div>${result}</div>`;
      }
      const err = CQ_ERR[state];
      const body = err
        ? `<div class="xm-cq-err" role="alert"><b>${esc(err)}</b><button class="xm-cq-retry" data-tb="cq-retry">重试</button></div>`
        : `<div class="xm-cq-card">${state === 'loading'
          ? `<div class="xm-cq-ph" role="status" aria-label="二维码加载中"><i class="xm-cq-spin"></i></div>`
          : `<div class="xm-cq-code" data-cq-code>${B.qr(c.id + CQ.seed, 220)}${cqCorners}</div><div class="xm-cq-count" data-cd>二维码 60s 后自动刷新</div>`}</div><button class="xm-cq-sec" data-tb="cq-refresh">刷新二维码</button>`;
      const poll = state === 'poll-error'
        ? `<div class="xm-cq-poll" role="alert"><span class="ic">${I('warn', 18)}</span><div><b>核销状态暂未更新</b><span>核销状态暂不可用，请稍后重试</span></div></div>`
        : '';
      return cqSheet(c.name || '优惠券', body, poll);
    },
    bind: (root, ctx) => {
      const c = cqCoupon(ctx.state, ctx.params);
      const draw = () => {
        const box = root.querySelector('[data-cq-code]');
        if (box) box.innerHTML = B.qr(c.id + CQ.seed, 220) + cqCorners;
      };
      let left = 60;
      const cd = root.querySelector('[data-cd]');
      const paint = () => { if (cd) cd.textContent = `二维码 ${left}s 后自动刷新`; };
      if (cd) {
        const h = setInterval(() => {
          if (!B.alive(root)) { clearInterval(h); return; }
          left -= 1;
          if (left <= 0) { CQ.seed++; draw(); left = 60; }
          paint();
        }, 1000);
      }
      const refetch = () => { CQ.hop = true; P.nav.setState('loading'); };
      B.act('cq-refresh', () => {
        if (!root.querySelector('[data-cq-code]')) { refetch(); return; }
        CQ.seed++; draw(); left = 60; paint();
      });
      B.act('cq-retry', refetch);
      if (ctx.state === 'loading' && CQ.hop) {
        CQ.hop = false;
        setTimeout(() => { if (B.alive(root)) P.nav.setState('normal'); }, 700);
      }
    },
  });
})(window.Proto);
