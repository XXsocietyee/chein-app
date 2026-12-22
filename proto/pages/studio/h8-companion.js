/* studio · H8 · studio-companion — 本局搭档.
   Source: App/StudioCompanionRoute.swift (StudioCompanionCell: row/column grid ≈ 556 m across, built from a map
   cursor — never device location; three features AGAIN 再搭档 · ROLE 互认本局角色 · AREA 临时分享区域, each
   NONE → SENT / RECEIVED → MUTUAL | CLOSED; actions OFFER · ACCEPT · DECLINE · WITHDRAW · MARK; secondsLeft 0…120),
   App/StudioCompanionView.swift (per-seat panel; "双方同意后，才能手动选择并发送一个约 500 米的区域。两分钟内自动
   失效"; mine vs partner colours; 确认发送所选区域 / 取消选择 / 查看搭档选区; decline or withdraw closes it for this
   round; unconfirmed → 重新核对). The map below is a drawn placeholder; no location is read. */
(function (P) {
  'use strict';
  const H = P.studioH8; const esc = P.esc; const I = P.icon;

  const STATES = ['normal', 'offer-sent', 'offer-received', 'picking', 'picked', 'sharing', 'consent-expired', 'stopped', 'declined',
    'role-mutual', 'partner-offline', 'loading', 'error', 'offline', 'permission-denied'];
  const F = { again: '再搭档', role: '互认角色', area: '临时分享区域' };
  const init = (st) => {
    const s = { again: 'none', role: 'none', area: 'none', mine: null, mate: null, left: 120, draft: null };
    if (st === 'offer-sent') s.area = 'sent';
    if (st === 'offer-received') s.area = 'received';
    if (st === 'picking') { s.area = 'mutual'; s.left = 104; }
    if (st === 'picked') { s.area = 'mutual'; s.left = 96; s.draft = { x: 58, y: 44 }; }
    if (st === 'sharing') { s.area = 'mutual'; s.left = 83; s.mine = { x: 58, y: 44 }; s.mate = { x: 34, y: 62 }; s.role = 'mutual'; }
    if (st === 'consent-expired' || st === 'stopped' || st === 'declined') s.area = 'closed';
    if (st === 'role-mutual') { s.role = 'mutual'; s.again = 'sent'; }
    if (st === 'partner-offline') { s.again = 'sent'; }
    return s;
  };

  P.page({
    id: 'studio-companion', title: '本局搭档', area: '主题工作室', route: null, parent: 'studio-crew',
    states: STATES,
    nav: ({ state }) => ({ title: '本局搭档', right: ['loading', 'error', 'permission-denied'].indexOf(state) >= 0 ? [] : [{ icon: 'h8shield', label: '同意记录', on: { push: 'studio-consent', pstate: state === 'sharing' ? 'granted' : 'normal' } }] }),
    sheets: { h8Offer: () => offerCard() },
    render: ({ state }) => {
      const S = H.store('studio-companion', state, init);
      if (state === 'loading') return H.skel();
      if (state === 'error') return P.ui.error({ title: '搭档状态未确认', detail: '未确认的撤回也需要重新核对', label: '重新核对' });
      if (state === 'permission-denied') return H.denied('无法查看搭档', '只对本局的 2 个席位有效');
      const off = state === 'partner-offline'; const net = state === 'offline';
      const mate = `<div class="h8-card"><div class="h8-ci" style="cursor:default">${H.av(H.MATE, 44, off ? { off: true } : { on: true })}<span class="tx"><b>小满</b><span>2 号席 · ${S.role === 'mutual' ? '已互认 · 角色 B' : '角色未互认'}</span></span>${H.pill(off ? '离线' : '在线', off ? 'mute' : 'jade')}</div></div>`;
      const ban = net ? H.banner('offline') : off ? H.banner('partner-offline') : '';
      const exp = state === 'consent-expired' ? `<div class="h8-ban err" role="status">${I('h8timer', 16)}<span><b>区域分享已失效</b> · 2 分钟已到，双方选区已清除</span></div>`
        : state === 'stopped' ? `<div class="h8-ban" role="status">${I('check', 16)}<span><b>已停止分享</b> · 本局不再分享区域</span></div>`
          : state === 'declined' ? `<div class="h8-ban" role="status">${I('xmark', 16)}<span><b>小满 拒绝了区域分享</b> · 本局已关闭此项</span></div>` : '';
      return `${ban}${exp}${mate}${S.area === 'mutual' ? '' : '<div class="h8-gt">三项分别确认 · 仅本局有效</div>'}
        ${S.area === 'mutual' ? mapBlock(S, state) + '<div class="h8-gt">其他两项</div>' : ''}${offer('again', S, off || net)}${offer('role', S, off || net)}${S.area === 'mutual' ? '' : offer('area', S, off || net, state)}
        ${S.area === 'mutual' ? '<div class="h8-cta"><button type="button" class="btn danger"' + H.cb('cmpAct', ['area', 'withdraw']) + '>停止分享</button></div>' : ''}<div class="spacer"></div>`;
    },
    bind: (root, { state }) => {
      const S = H.store('studio-companion', state, init);
      if (state === 'offer-received') setTimeout(() => { if (H.live(root)) P.openSheet('h8Offer'); }, 500);
      const map = root.querySelector('[data-h8-map]');
      if (map && !S.mine) {
        map.addEventListener('click', (e) => {
          if (e.target.closest('button')) return;
          const r = map.getBoundingClientRect();
          S.draft = { x: Math.round(((e.clientX - r.left) / r.width) * 100), y: Math.round(((e.clientY - r.top) / r.height) * 100) };
          H.hap('selection'); H.go('picked');
        });
      }
      if (S.area === 'mutual') {
        const t = setInterval(() => {
          if (!H.live(root)) { clearInterval(t); return; }
          S.left -= 1;
          root.querySelectorAll('[data-h8-left]').forEach((el) => { el.textContent = mmss(S.left); });
          const ring = root.querySelector('[data-h8-ring]'); if (ring) { ring.style.setProperty('--p', String(S.left / 120)); ring.classList.toggle('warn', S.left <= 30); }
          if (S.left <= 0) { clearInterval(t); S.area = 'closed'; S.mine = null; S.mate = null; S.draft = null; H.hap('warning'); H.go('consent-expired'); }
        }, 1000);
      }
    },
  });
  const mmss = (n) => `${Math.floor(Math.max(0, n) / 60)}:${String(Math.max(0, n) % 60).padStart(2, '0')}`;

  function offer(f, S, dim, state) {
    const st = S[f];
    const ic = { again: 'h8swap', role: 'people', area: 'h8area' }[f];
    const label = F[f];
    const chips = f === 'area' ? `<div class="h8-who2">${H.pill('约 500 米', '', 'h8area')}${H.pill('2 分钟失效', '', 'clock')}${H.pill('不读取定位', 'jade', 'h8nogps')}</div>` : '';
    const who = st === 'sent' ? `<div class="h8-who2"><span><i class="y"></i>你已同意</span><span><i class="w"></i>小满 待回应</span></div>`
      : st === 'received' ? `<div class="h8-who2"><span><i class="w"></i>你 待回应</span><span><i class="y"></i>小满 已同意</span></div>`
        : st === 'mutual' ? `<div class="h8-who2"><span><i class="y"></i>你已同意</span><span><i class="y"></i>小满 已同意</span></div>` : '';
    let acts;
    if (st === 'none') acts = `<button type="button" class="btn secondary"${dim ? ' disabled' : H.cb('cmpAct', [f, 'offer'])}>邀请${label}</button>`;
    else if (st === 'sent') acts = `<button type="button" class="btn secondary"${H.cb('cmpAct', [f, 'withdraw'])}>撤回邀请</button>`;
    else if (st === 'received') acts = `<button type="button" class="btn secondary"${H.cb('cmpAct', [f, 'decline'])}>拒绝</button><button type="button" class="btn primary"${H.cb('cmpAct', [f, 'accept'])}>同意</button>`;
    else if (st === 'mutual') acts = f === 'area' ? `<button type="button" class="btn danger"${H.cb('cmpAct', [f, 'withdraw'])}>停止分享</button>` : `<button type="button" class="btn secondary"${H.cb('cmpAct', [f, 'withdraw'])}>撤回</button>`;
    else acts = '<button type="button" class="btn secondary" disabled>本局已关闭</button>';
    const pill = { none: ['未开启', 'mute'], sent: ['待对方同意', 'gold'], received: ['待你同意', 'gold'], mutual: ['双方已同意', 'jade'], closed: ['本局已关闭', 'mute'] }[st];
    return `<div class="h8-offer${st === 'received' ? ' hl' : ''}"><div class="hd"><span class="ic">${I(ic, 18)}</span><b>${label}</b>${H.pill(pill[0], pill[1])}</div>${chips}${who}<div class="acts">${acts}</div></div>`;
  }
  H.fn.cmpAct = (a) => {
    const f = a[0]; const act = a[1];
    const S = H.store('studio-companion', H.top().state, init);
    const label = F[f];
    if (act === 'offer') { S[f] = 'sent'; H.hap('light'); H.go(f === 'area' ? 'offer-sent' : undefined); P.toast(`已邀请${label} · 等小满同意`); return; }
    if (act === 'accept') {
      if (f === 'area') { P.closeOverlays(); P.nav.push('studio-consent', { from: 'companion' }, 'normal'); return; }
      S[f] = 'mutual'; H.hap('success'); H.go(f === 'role' ? 'role-mutual' : undefined); P.toast(`双方已同意${label}`); return;
    }
    if (act === 'decline') { H.confirm({ title: `拒绝${label}？`, msg: '本局不能再发起这一项', ok: '拒绝', danger: true, fn: 'cmpClose', arg: [f, '已拒绝'] }); return; }
    if (act === 'withdraw') {
      H.confirm(f === 'area' && S.area === 'mutual'
        ? { title: '停止分享区域？', msg: '双方选区立即清除，本局不能再开启', ok: '停止分享', danger: true, fn: 'cmpClose', arg: [f, 'stopped'] }
        : { title: `撤回${label}？`, msg: '本局不能再发起这一项', ok: '撤回', danger: true, fn: 'cmpClose', arg: [f, '已撤回'] });
    }
  };
  H.fn.cmpClose = (a) => {
    const S = H.store('studio-companion', H.top().state, init);
    S[a[0]] = 'closed';
    if (a[0] === 'area') { S.mine = null; S.mate = null; S.draft = null; }
    H.go(a[1] === 'stopped' ? 'stopped' : a[0] === 'area' ? 'declined' : undefined);
    P.toast(a[1] === 'stopped' ? '已停止分享' : `${F[a[0]]}${a[1]}`);
  };
  // called by studio-consent after both agreed: back to the companion page, picking an area
  H.companionAgree = () => { const S = H.peek('studio-companion', init); S.area = 'mutual'; S.left = 120; S.draft = null; S.mine = null; P.nav.pop(); setTimeout(() => { if (H.top().id === 'studio-companion') H.go('picking'); }, 460); };

  function mapBlock(S, state) {
    const zone = (p, cls, lab) => p ? `<span class="h8-zone ${cls}" style="left:${p.x}%;top:${p.y}%"><em>${lab}</em></span>` : '';
    const locked = !!S.mine;
    const foot = S.mine
      ? `<div class="h8-row2" style="padding:12px 16px 0"><button type="button" class="btn secondary"${H.cb('cmpFocus', 'mate')}>看搭档选区</button><button type="button" class="btn secondary"${H.cb('cmpFocus', 'mine')}>看我的选区</button></div>`
      : S.draft
        ? `<div class="h8-cta" style="padding-top:12px"><button type="button" class="btn primary"${H.cb('cmpSend')}>发送给 2 号席</button><button type="button" class="btn secondary"${H.cb('cmpClear')}>取消选择</button></div>`
        : '<div class="h8-gf" style="text-align:center">放大地图，点选一个区域</div>';
    return `<div class="h8-gt">区域 <span class="row" style="gap:8px"><span class="h8-ring" data-h8-ring style="--p:${S.left / 120};width:34px;height:34px"><i data-h8-left style="width:28px;height:28px;font-size:10px">${mmss(S.left)}</i></span></span></div>
      <div class="h8-map${locked ? ' locked' : ''}${state === 'partner-offline' ? ' off' : ''}" data-h8-map role="application" aria-label="手动点选区域的地图">
        ${MAP}
        <div class="h8-mapchips">${H.pill('手动点选', '', 'h8area')}${H.pill('勿选住址等私密地点', 'gold', 'warn')}</div>
        ${zone(S.mine || S.draft, 'me' + (S.mine ? '' : ' draft'), S.mine ? '我 · 约 500 米' : '待发送')}${zone(S.mate, 'mate', '小满')}
        <div class="h8-zoom"><button type="button" aria-label="放大" data-toast="已放大">${I('plus', 16)}</button><button type="button" aria-label="缩小" data-toast="已缩小"><svg width="16" height="16" viewBox="0 0 24 24"><path stroke="currentColor" stroke-width="2.4" stroke-linecap="round" d="M6 12h12"/></svg></button></div>
      </div>
      <div class="h8-who2" style="padding:10px 16px 0;justify-content:center"><span><i class="y"></i>我的选区</span><span><i class="w"></i>搭档选区</span><span><i></i><b data-h8-left style="font-weight:600">${mmss(S.left)}</b> 后自动清除</span></div>
      ${foot}`;
  }
  H.fn.cmpSend = () => H.confirm({ title: '发送这个区域给 2 号席？', msg: '约 500 米范围 · 2 分钟后自动清除', ok: '发送', fn: 'cmpSent' });
  H.fn.cmpSent = () => { const S = H.store('studio-companion', H.top().state, init); S.mine = S.draft; S.draft = null; S.mate = S.mate || { x: 34, y: 62 }; H.hap('success'); H.go('sharing'); P.toast('已发送 · 小满也分享了区域'); };
  H.fn.cmpClear = () => { const S = H.store('studio-companion', H.top().state, init); S.draft = null; H.go('picking'); };
  H.fn.cmpFocus = (w) => { const z = document.querySelector(`#stack .screen:last-child .h8-zone.${w === 'mine' ? 'me' : 'mate'}`); if (z && z.animate) z.animate([{ transform: 'scale(1)' }, { transform: 'scale(1.25)' }, { transform: 'scale(1)' }], { duration: 520, easing: 'cubic-bezier(.32,1.28,.52,1)' }); P.toast(w === 'mine' ? '我的选区' : '小满的选区'); };

  /* received offer — modal card (C) */
  function offerCard() {
    return { medium: true, html: `<div class="h8-sheet"><div class="h8-inv">${H.av(H.MATE, 60, { on: true })}<b>小满 想和你临时分享区域</b><p>2 号席 · 本局</p></div>
      <div class="h8-tick-card"><div class="h8-meta" style="margin-top:0">${H.pill('各自手动点选', '', 'h8area')}${H.pill('约 500 米', '')}${H.pill('2 分钟后清除', '', 'clock')}${H.pill('不读取定位', 'jade', 'h8nogps')}</div></div>
      <div class="h8-cta"><div class="h8-row2"><button type="button" class="btn secondary" data-close${H.cb('cmpAct', ['area', 'decline'])}>拒绝</button><button type="button" class="btn primary" data-close${H.cb('cmpAct', ['area', 'accept'])}>同意</button></div></div></div>` };
  }

  // a drawn neutral street grid (no real place)
  const MAP = `<svg class="base" viewBox="0 0 400 250" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
    <rect width="400" height="250" fill="#1d1914"/>
    <path d="M250 0c-10 60 30 110 10 170s-40 60-30 80h70V0z" fill="#1b2a2c"/>
    <rect x="40" y="30" width="70" height="46" rx="8" fill="#22301f"/><rect x="150" y="160" width="60" height="50" rx="8" fill="#22301f"/>
    <g stroke="#3a3128" stroke-width="10" stroke-linecap="round" fill="none"><path d="M0 100H400M0 190H260M130 0V250M210 0V250M30 0l40 250"/></g>
    <g stroke="#2e2620" stroke-width="4" fill="none"><path d="M0 50H240M0 145H250M80 0V250M170 0V250M0 225H250M60 120l80 -60"/></g>
    <g fill="#9C9081" font-size="9" font-family="-apple-system,PingFang SC,sans-serif"><text x="138" y="96">北街</text><text x="214" y="186">河滨路</text><text x="52" y="58">小公园</text></g>
  </svg>`;
})(window.Proto);
