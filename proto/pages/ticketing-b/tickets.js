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
        ${t.completed ? `<div class="ticketing-b-qrbox done">已通关<br><small style="font-weight:400;color:rgba(17,17,17,.55)">通关后不再出示入场码</small></div>` : `<div class="ticketing-b-qrbox" data-qr></div>`}
        ${t.expiry ? `<span class="exp">${esc(t.expiry)}</span>` : ''}
        ${t.completed ? '' : `<button class="full"${A({ push: 'ticket-detail', params: { id: t.id } })}>${I('qr', 14)}全屏出示</button>`}</div>`;
    return `<div class="ticketing-b-wc" data-i="${i}" role="button" tabindex="0" aria-label="${esc(t.title)}"><div class="ticketing-b-flip">${front}${back}</div></div>`;
  }

  P.page({
    id: 'ticket-wallet', title: '票夹', area: '票夹与券', route: '/subpackageMember/signup/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'flipped', 'qr-error', 'locked', 'focus-missing'],
    refs: { normal: 'A39-signup-tickets', empty: 'A40-signup-empty', loading: 'A61-signup-loading', flipped: 'A41-signup-expired' },
    nav: {
      title: '', clear: true,
      right: [
        { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '我的订单', push: 'order-list' }, { t: '优惠券', push: 'coupon-wallet' }, { t: '我的发票', push: 'invoice-list' }, { t: '刷新票夹', toast: '票夹已是最新' }] } } },
      ],
    },
    render: ({ state }) => {
      const list = tickets();
      const head = `<div class="ticketing-b-wl-t">票夹</div>`;
      const shell = (inner, bg) => `<div class="ticketing-b-wl">${bg || ''}<div class="ticketing-b-wmask"></div>${head}${inner}</div>`;
      if (state === 'loading') return shell(`<div class="ticketing-b-wl-sk"><div class="sk ticketing-b-sk-card"></div><span>正在加载我的票</span></div>`);
      if (state === 'error') return shell(ui.error({ title: '票夹没能打开', detail: '网络异常，请重试。' }));
      if (state === 'focus-missing') return shell(ui.error({ title: '未定位到原报名凭证', detail: '这张票可能已退款，或已转给同伴', label: '重试' }));
      if (state === 'signed-out') return shell(ui.signedOut({ title: '登录后查看票夹', detail: '登录城瘾，票会自动放进票夹' }));
      if (state === 'empty') return shell(ui.empty({ icon: 'ticket', title: '还没有票', detail: '报名活动或购买主题后，票会出现在这里', action: { label: '去探索', on: { push: 'activity-list' } } }));
      if (state === 'locked') { W.cur = list.findIndex((t) => t.locked); W.flipped = false; }
      if (state === 'flipped' || state === 'qr-error') { W.cur = 0; W.flipped = true; W.qr = state === 'qr-error' ? 'error' : 'ready'; }
      if (state === 'normal' && W.qr === 'error') { W.flipped = false; W.qr = 'idle'; }
      const bg = list.map((t, i) => `<div class="ticketing-b-wbg" data-bg="${i}" style="background-image:url(${t.img || 'assets/home-bg.jpg'})"></div>`).join('');
      return shell(`
        <button class="ticketing-b-team gone" data-tb="wl-team" aria-label="打开我的队伍"><span class="k">我的队伍</span><b class="v"></b><span class="n"></span>${I('chev', 13)}</button>
        <div class="ticketing-b-deck" data-deck>${list.map(cardHtml).join('')}
          <div class="ticketing-b-strip l" aria-hidden="true"></div><div class="ticketing-b-strip r" aria-hidden="true"></div></div>
        <div class="ticketing-b-count" data-count></div>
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
        root.querySelector('[data-count]').textContent = list.length > 1 ? `${W.cur + 1} / ${list.length}` : '';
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
        if (t.locked) { P.toast(t.tag === '退款中' ? '退款处理中，这张票暂不能使用' : `${t.tag}，开始后才能出示入场码`); return; }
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
        if (t.completed) { P.nav.push('order-detail', { id: t.order }, 'done'); return; }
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
    return `<div class="ticketing-b-cp${usable ? ' usable' : ' dim'} ticketing-b-ins" data-cp="${c.id}" data-status="${c.status}"${A({ push: 'coupon-detail', params: { id: c.id, name: c.name }, pstate })}>
      <div class="hd"><b>${esc(c.name)}</b><span class="ticketing-b-pill ${tone}">${c.notStarted ? '未开始' : B.couponStatus[c.status]}</span></div>
      ${c.desc ? `<div class="desc">${esc(c.desc)}</div>` : ''}
      ${c.shop ? `<div class="shop"><span class="addr"${A({ asheet: B.mapSheet(c.shop) })}>${I('tb-shop', 12)} ${esc(c.shop)}</span><button class="nv"${A({ asheet: B.mapSheet(c.shop) })}>${I('pin', 12)}导航</button></div>` : ''}
      <div class="ft"><span>${esc(c.date)}</span>${usable ? `<span class="go">${c.notStarted ? '查看可用时间' : '出示核销码'}${I('chev', 12)}</span>` : `<span>${c.status === 1 ? esc(c.used || '已核销') : '查看详情'}</span>`}</div>
    </div>`;
  }
  P.page({
    id: 'coupon-wallet', title: '优惠券', area: '票夹与券', route: '/subpackageMember/coupon-wallet/index',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'no-permission'],
    nav: { title: '', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '营销消息与优惠券偏好', push: 'settings' }, { t: '优惠券使用说明', sheet: 'rules' }] } } }] },
    sheets: { rules: () => `<h4>优惠券使用说明</h4><div class="pad gap12 small muted"><p style="margin:0">· 到店后在本页点「出示核销码」，由店员扫码核销。</p><p style="margin:0">· 核销码每 60 秒刷新，截图无效。</p><p style="margin:0">· 已使用、已过期和已失效的券保留 90 天后自动清理。</p><button class="btn primary" data-close>知道了</button></div>` },
    render: ({ state }) => {
      const tabs = ui.seg(['全部', '待使用', '已使用', '已过期'], state === 'normal' ? CW.tab : 0);
      const head = `<div class="ticketing-b-lt">优惠券</div>`;
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看我的优惠券', detail: '领取的商家优惠券都会收进这里' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能查看这些优惠券', detail: '切换到玩家身份后再试', action: { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      if (state === 'loading') return head + tabs + '<div style="height:14px"></div>' + ui.skeleton('cards');
      if (state === 'error') return head + tabs + ui.error({ title: '优惠券暂时没能打开', detail: '网络异常，请重试。' });
      if (state === 'empty') return head + tabs + ui.empty({ icon: 'gift', title: '这里还没有优惠券', detail: '完成城市路线、参加俱乐部活动都可能获得商家优惠券', action: { label: '去看看活动', on: { push: 'activity-list' } } });
      return `${head}${tabs}<div style="height:14px"></div><div data-cplist>${B.coupons.map(couponCard).join('')}</div>
        <div data-cpempty hidden>${ui.empty({ icon: 'gift', title: '当前筛选暂无优惠券', action: { label: '看全部', primary: false, on: { tb: 'cw-all' } } })}</div>`;
    },
    bind: (root, ctx) => {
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

  /* ======================= 优惠券核销码 coupon-detail (coupon-qr) ======================= */
  P.page({
    id: 'coupon-detail', title: '出示核销码', area: '票夹与券', route: '/subpackageMember/coupon-qr/index',
    states: ['normal', 'loading', 'error', 'poll-error', 'used', 'expired', 'unavailable', 'not-started', 'not-mine', 'missing-param', 'landscape'],
    nav: { title: '出示核销码', right: [{ icon: 'info', label: '使用说明', on: { sheet: 'rules' } }] },
    sheets: {
      rules: (ctx) => { const c = B.coupons.find((x) => x.id === ctx.params.id) || B.coupons[0]; return `<h4>${esc(c.name)}</h4><div class="pad gap12"><div class="ticketing-b-rows" style="margin:0"><div class="ticketing-b-row"><span>适用门店</span><span>${esc(c.merchant)}</span></div><div class="ticketing-b-row"><span>使用条件</span><span>${esc(c.desc)}</span></div><div class="ticketing-b-row"><span>有效期</span><span>${esc(c.date)}</span></div></div><button class="btn secondary"${A({ asheet: B.mapSheet(c.shop || c.merchant) })}>${I('pin', 16)}导航到门店</button><button class="btn primary" data-close>知道了</button></div>`; },
    },
    render: ({ state, params }) => {
      const c = B.coupons.find((x) => x.id === params.id) || B.coupons[0];
      const card = (extra) => `<div class="ticketing-b-card" style="cursor:default"><b style="font:600 17px var(--sysd)">${esc(c.name)}</b>${c.desc ? `<div class="small muted" style="margin-top:4px">${esc(c.desc)}</div>` : ''}${extra || ''}</div>`;
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: '缺少券信息', detail: '链接不完整，请从优惠券包重新打开', action: { label: '返回', on: { back: '' } } });
      if (state === 'not-mine') return ui.empty({ icon: 'lock', title: '这张券不在你的券包里', detail: '优惠券仅限领取人本人使用', action: { label: '返回', on: { back: '' } } });
      if (state === 'not-started') return ui.empty({ icon: 'clock', title: '还没到可用时间', detail: '12月15日 10:00 起可用', action: { label: '重新获取', on: { busy: '', 'busy-then': { toast: '还没到可用时间' } } } });
      if (state === 'loading') return `<div class="ticketing-b-present"><div class="sk" style="width:310px;height:400px;border-radius:28px"></div></div>`;
      if (state === 'used') return card() + `<div class="ticketing-b-result"><span class="ring">${I('check', 44)}</span><b>已核销</b><p>${esc(c.used || '12月11日 15:02 已核销')} · ${esc(c.merchant)}</p></div><div class="pad"><button class="btn secondary" data-back>返回优惠券</button></div>`;
      if (state === 'expired') return card(`<div class="small faint" style="margin-top:8px">${esc(c.date)}</div>`) + `<div class="ticketing-b-result"><span class="ring mute">${I('clock', 40)}</span><b>该券已过期</b></div><div class="pad"><button class="btn secondary" data-back>返回优惠券</button></div>`;
      if (state === 'unavailable') return card() + `<div class="ticketing-b-result"><span class="ring err">${I('xmark', 36)}</span><b>该券已失效</b><p>该券已被平台手动失效，如有疑问请联系客服</p></div><div class="pad gap12"><button class="btn secondary" data-sheet="cs">联系客服</button><button class="btn secondary" data-back>返回优惠券</button></div>`;
      if (state === 'landscape') PR.land = true; else if (PR.last === 'landscape') PR.land = false; PR.last = state;
      const land = PR.land;
      const qr = state === 'error'
        ? `<div class="qr dim">${B.qr('e', 210)}<div class="over">二维码未加载<button data-tb="cq-retry">点此重试</button></div></div>`
        : `<div class="qr" data-tb="cq-refresh" role="button" aria-label="刷新二维码">${B.qr(c.id + PR.seed, 210)}<i class="ticketing-b-scan" aria-hidden="true"></i></div>`;
      return `${state === 'poll-error' ? `<div class="banner err">${I('wifioff', 16)}核销状态暂未更新 · 网络异常<button class="link" style="margin-left:auto" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>` : ''}
        <div class="ticketing-b-present${PR.bright ? ' bright' : ''}${land ? ' land' : ''}"><div class="ticketing-b-qrcard plain">
          <h2>${esc(c.name)}</h2><div class="sub">${esc(c.merchant)} · ${esc(c.date)}</div>${qr}
          <div class="cd">${state === 'error' ? '' : '二维码 <b data-cd>60</b>s 后自动刷新'}<button data-tb="cq-refresh">${I('tb-refresh', 13)}刷新二维码</button></div>
        </div>${presentTools(PR.bright, land)}
        <div class="ticketing-b-note">请向店员出示，店员扫码后自动核销</div>
        <button class="ticketing-b-dev" data-state="used">模拟：店员扫码核销</button></div>`;
    },
    bind: (root, ctx) => {
      const id = ctx.params.id || 'q1';
      const draw = () => { const q = root.querySelector('.qr[data-tb]'); if (q) q.innerHTML = B.qr(id + PR.seed, 210) + '<i class="ticketing-b-scan" aria-hidden="true"></i>'; };
      const reset = countdown(root, 60, () => { PR.seed++; draw(); });
      B.act('cq-refresh', () => { PR.seed++; draw(); reset(); P.toast('二维码已刷新'); });
      B.act('cq-retry', (el) => { el.textContent = '加载中…'; setTimeout(() => { if (B.alive(root)) P.nav.setState('normal'); }, 700); });
    },
  });
  P.pages['coupon-detail'].sheets.cs = B.csSheet;
})(window.Proto);
