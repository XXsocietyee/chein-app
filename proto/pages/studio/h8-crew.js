/* studio · H8 · studio-crew — 双人小队 (two-seat crew).
   Source: App/StudioCrewRoute.swift (create(requestId) / join(code) / status / leave; code = 10 chars of
   23456789A–Z minus I, O; expires ≤ 2 h; only the leader response carries the code), App/StudioCrewView.swift
   (create · join by code · private code hidden after 30 s · leader 解散 / member 退出 confirm · exit-only when the crew
   chat is missing · 到期 · 404/409 → 不可用、已满或已加入其他队). Hand-over and the invite cards follow the team-invite
   precedent (clubs-b/zz-invite-1219d.js): invites start from the toolbar + and arrive as a modal card. */
(function (P) {
  'use strict';
  const H = P.studioH8; const esc = P.esc; const I = P.icon;

  const STATES = ['normal', 'seat-open', 'member', 'empty', 'creating', 'code', 'join-error', 'joining',
    'invite-received', 'invite-expired', 'handover', 'handed-over', 'partner-offline', 'exit-only', 'expired', 'left',
    'loading', 'error', 'offline', 'permission-denied', 'signed-out'];
  const init = (state) => ({ input: state === 'join-error' ? 'K7Q2M9XH4Q' : '', codeLeft: 30, mute: false, invited: {}, joinedAnim: false });

  const HAS_CREW = (s) => ['normal', 'seat-open', 'member', 'code', 'handover', 'handed-over', 'partner-offline', 'exit-only', 'offline'].indexOf(s) >= 0;
  const isLeader = (s) => ['member', 'handed-over'].indexOf(s) < 0;

  P.page({
    id: 'studio-crew', title: '双人小队', area: '主题工作室', route: null, parent: 'studio-home',
    states: STATES,
    nav: ({ state }) => ({
      title: '双人小队',
      right: HAS_CREW(state) && state !== 'exit-only' ? [
        isLeader(state) ? { icon: 'plus', label: '邀请', on: { sheet: 'h8Invite' } } : null,
        { icon: 'ellipsis', label: '更多', on: { asheet: { items: moreItems(state) } } },
      ].filter(Boolean) : [],
    }),
    sheets: {
      h8Invite: () => inviteSend(),
      h8Received: () => inviteReceived(H.top().state === 'invite-expired' ? 'expired' : 'pending'),
      h8Handover: () => handoverSheet(),
      h8Code: () => codeSheet(),
    },
    render: ({ state }) => {
      const S = H.store('studio-crew', state, init);
      if (state === 'loading') return H.skel();
      if (state === 'error') return P.ui.error({ title: '暂时无法核对小队', detail: '不会自动重发操作', on: { busy: '', 'busy-then': { state: 'normal' } } });
      if (state === 'permission-denied') return H.denied('无法打开小队', '登录会话已变化，请重新打开');
      if (state === 'signed-out') return P.ui.signedOut({ detail: '登录后创建或加入双人小队' });
      if (state === 'expired') return P.ui.empty({ icon: 'h8timer', title: '小队已到期', detail: '创建 2 小时后自动关闭', action: { label: '重新创建', on: { state: 'empty' } } });
      if (state === 'empty' || state === 'creating' || state === 'join-error' || state === 'joining' || state === 'invite-received' || state === 'invite-expired' || state === 'left') return emptyView(state, S);
      return crewView(state, S);
    },
    bind: (root, { state }) => {
      const S = H.store('studio-crew', state, init);
      if (state === 'invite-received' || state === 'invite-expired') setTimeout(() => { if (H.live(root)) P.openSheet('h8Received'); }, 500);
      if (state === 'handover') setTimeout(() => { if (H.live(root)) P.openSheet('h8Handover'); }, 450);
      if (state === 'creating') setTimeout(() => { if (H.live(root)) { S.joinedAnim = false; H.go('seat-open'); P.toast('已创建 · 2 小时后到期'); } }, 1100);
      if (state === 'joining') setTimeout(() => { if (H.live(root)) { S.joinedAnim = true; H.go('member'); H.hap('success'); } }, 1000);
      const inp = root.querySelector('[data-h8-code]');
      if (inp) {
        const btn = root.querySelector('[data-h8-join]'); const fld = inp.closest('.h8-field'); const hint = root.querySelector('[data-h8-hint]');
        const sync = () => {
          S.input = inp.value; const ok = !!H.normCode(inp.value);
          btn.disabled = !ok; fld.classList.toggle('ok', ok); fld.classList.remove('err');
          const n = inp.value.replace(/[\s-]/g, '').length;
          hint.className = 'h8-hint'; hint.textContent = n ? (ok ? '短码格式正确' : `${n} / 10 位`) : '';
        };
        inp.addEventListener('input', sync);
        if (state !== 'join-error') sync();
      }
      if (state === 'code') {
        const el = root.querySelector('[data-h8-left]'); const ring = root.querySelector('.h8-ring');
        const t = setInterval(() => {
          if (!H.live(root)) { clearInterval(t); return; }
          S.codeLeft -= 1; if (el) el.textContent = String(S.codeLeft); if (ring) ring.style.setProperty('--p', String(S.codeLeft / 30));
          if (S.codeLeft <= 0) { clearInterval(t); S.codeLeft = 30; H.go('normal'); P.toast('短码已隐藏'); }
        }, 1000);
      }
    },
  });

  function moreItems(state) {
    const lead = isLeader(state);
    const items = [];
    if (lead && state !== 'seat-open') items.push({ t: '交出队长', sheet: 'h8Handover' });
    if (lead) items.push({ t: '查看私密短码', state: 'code' });
    items.push({ t: '刷新小队', busy: '', 'busy-then': { toast: '已核对 · 小队未变化' } });
    items.push({ t: '举报', push: 'report' });
    items.push(lead
      ? { t: '解散小队', destructive: true, dialog: { title: '解散小队并关闭试玩房？', msg: '2 号席会一起离开', ok: '解散', danger: true, then: { state: 'left' } } }
      : { t: '退出小队', destructive: true, dialog: { title: '退出小队？', msg: '退出后不能凭原短码重新加入', ok: '退出', danger: true, then: { state: 'left' } } });
    return items;
  }

  /* ---------- crew exists ---------- */
  function crewView(state, S) {
    const lead = isLeader(state);
    const open = state === 'seat-open';
    const mateOff = state === 'partner-offline';
    const mySeat = state === 'member' ? 2 : 1;
    const leadSeat = state === 'handed-over' ? 2 : 1;
    const seats = H.seats({
      mate: open ? false : undefined, mateOff, mySeat, lead: leadSeat,
      empty: ' data-sheet="h8Invite" aria-label="邀请 2 号席"',
      tap: (n, who) => who === H.ME ? ' data-push="studio-role" aria-label="我的角色页"' : ` data-push="friend-profile" data-params='{"name":"${esc(who.n)}"}' aria-label="${esc(who.n)}"`,
    }).replace(S.joinedAnim && state === 'member' ? 'class="h8-seat mine"' : '@@', 'class="h8-seat mine pop"');
    S.joinedAnim = false;
    const banner = state === 'offline' ? H.banner('offline') : mateOff ? H.banner('partner-offline') : '';
    const hero = `<div class="h8-hero">
        <div class="between"><h2>${lead ? '我的双人小队' : '小满的双人小队'}</h2>${H.pill(open ? '1 / 2' : '2 / 2', open ? 'gold' : 'jade', 'people')}</div>
        <div class="sub">${H.pill('免费试玩', 'jade')}${H.pill('1 小时 52 分后到期', '', 'clock')}${state === 'handed-over' ? H.pill('队长已交给小满', 'gold', 'h8crown') : ''}</div>
        ${seats}
      </div>`;
    if (state === 'exit-only') {
      return `${hero}<div class="h8-ban warn" style="margin-top:14px">${I('warn', 16)}<span><b>试玩房未出现在消息列表</b> · 已核对你仍在本队</span></div>
        <div class="h8-card">${H.ci({ ic: 'back', t: '刷新核对', s: '找回试玩房后恢复全部功能', on: { busy: '', 'busy-then': { state: 'normal' } }, chev: false })}</div>
        <div class="h8-cta"><button type="button" class="btn danger" data-dialog='${esc(JSON.stringify(leaveDialog(lead)))}'>${lead ? '解散小队' : '退出小队'}</button></div>`;
    }
    const code = state === 'code'
      ? `<div class="h8-gt">私密短码 ${H.lockTag('仅队长可见')}</div><div class="h8-card" style="padding:4px 16px 14px">
          <div class="h8-code num" aria-label="短码">${H.fmtCode(H.CODE)}</div>
          <div class="between" style="margin-top:6px"><div class="row" style="gap:10px"><span class="h8-ring" style="--p:${S.codeLeft / 30}"><i data-h8-left>${S.codeLeft}</i></span><span class="small muted">秒后隐藏</span></div>
          <button type="button" class="btn secondary small" data-state="normal">隐藏</button></div></div>`
      : lead && state !== 'handed-over' ? `<div class="h8-card" style="margin-top:14px">${H.ci({ ic: 'lock', t: '私密短码', s: '30 秒后自动隐藏', v: '查看', on: { state: 'code' } })}</div>` : '';
    const play = `<div class="h8-gt">本队</div><div class="h8-card">
        ${H.ci({ ic: 'h8door', t: '免费试玩房', s: open ? '等 2 号席加入后开局' : H.STORY, v: open ? '' : '2 人在线'.replace('2 人', mateOff ? '1 人' : '2 人'), on: { push: 'studio-crew-room', pstate: mateOff ? 'partner-offline' : open ? 'empty' : 'normal' } })}
        ${H.ci({ ic: 'h8doc', t: '我的角色页', s: `${mySeat} 号席 · 角色 ${mySeat === 1 ? 'A' : 'B'}`, on: { push: 'studio-role', pstate: mySeat === 1 ? 'normal' : 'seat-b' } })}
        ${H.ci({ ic: 'h8bubble', t: '本队短句', on: { push: 'studio-crew-phrases' } })}
        ${H.ci({ ic: 'star', t: '候选讨论 · 感谢星', on: { push: 'studio-discuss', pstate: mateOff ? 'partner-offline' : 'normal' }, disabled: open })}
        ${H.ci({ ic: 'h8area', t: '本局搭档', s: '再搭档 · 互认角色 · 区域分享', on: { push: 'studio-companion', pstate: mateOff ? 'partner-offline' : 'normal' }, disabled: open })}
      </div>
      <div class="h8-gt">隐私</div><div class="h8-card">
        ${H.ci({ ic: 'h8shield', t: '分享与记录的同意', on: { push: 'studio-consent' } })}
        ${H.ci({ ic: 'h8moon', t: '本队免打扰', tg: S.mute, cb: H.cb('crewMute') })}
      </div>`;
    const leave = `<div class="h8-cta" style="padding-top:28px">${lead && !open
      ? `<button type="button" class="btn danger" data-asheet='${esc(JSON.stringify({ items: [{ t: '交出队长后退出', sheet: 'h8Handover' }, Object.assign({ t: '解散小队', destructive: true }, { dialog: leaveDialog(true) })] }))}'>离开小队</button>`
      : `<button type="button" class="btn danger" data-dialog='${esc(JSON.stringify(leaveDialog(lead)))}'>${lead ? '解散小队' : '退出小队'}</button>`}</div><div class="spacer"></div>`;
    return banner + hero + code + play + leave;
  }
  const leaveDialog = (lead) => lead
    ? { title: '解散小队并关闭试玩房？', msg: '2 号席会一起离开', ok: '解散', danger: true, then: { state: 'left' } }
    : { title: '退出小队？', msg: '退出后不能凭原短码重新加入', ok: '退出', danger: true, then: { state: 'left' } };
  H.fn.crewMute = () => { const S = H.store('studio-crew', H.top().state, init); S.mute = !S.mute; H.go(); P.toast(S.mute ? '本队免打扰已开启' : '本队免打扰已关闭'); };

  /* ---------- no crew: create or join ---------- */
  function emptyView(state, S) {
    const busy = state === 'creating';
    const joining = state === 'joining';
    const err = state === 'join-error';
    const left = state === 'left' ? `<div class="h8-ban" role="status">${I('check', 16)}<span><b>已离开小队</b> · 已核对小队和试玩房状态</span></div>` : '';
    return `${left}<div class="h8-hero" style="text-align:center">
        <div class="h8-seats" style="margin-top:4px"><span class="h8-seat empty" style="cursor:default"><span class="h8-ghost">${I('h8seat', 22)}</span><b>1 号席</b><span>角色 A</span></span><span class="h8-link"></span><span class="h8-seat empty" style="cursor:default"><span class="h8-ghost">${I('h8seat', 22)}</span><b>2 号席</b><span>角色 B</span></span></div>
        <h2 style="margin-top:12px">两人一队，免费试玩</h2>
        <div class="sub" style="justify-content:center;margin-top:8px">${H.pill('2 个席位', '', 'people')}${H.pill('2 小时有效', '', 'clock')}${H.pill('不占付费场次', 'jade')}</div>
      </div>
      <div class="h8-cta"><button type="button" class="btn primary${busy ? ' busy' : ''}"${busy ? ' disabled' : ' data-state="creating"'}>${busy ? '' : '创建双人小队'}</button></div>
      <div class="h8-gt">凭短码加入</div>
      <label class="h8-field${err ? ' err' : ''}">${I('lock', 16)}<input class="mono" data-h8-code maxlength="14" autocomplete="off" autocapitalize="characters" spellcheck="false" placeholder="队长给的 10 位短码" value="${esc(S.input)}" aria-label="10 位短码"${joining ? ' disabled' : ''}></label>
      <div class="h8-hint${err ? ' err' : ''}" data-h8-hint>${err ? '短码不可用、已满或已加入其他队' : ''}</div>
      <div class="h8-cta" style="padding-top:8px"><button type="button" class="btn secondary${joining ? ' busy' : ''}" data-h8-join${H.cb('crewJoin')}${joining || !H.normCode(S.input) ? ' disabled' : ''}>${joining ? '' : '加入'}</button></div>
      <div class="h8-gt">收到的邀请</div>
      <div class="h8-card">${H.ci({ ic: 'people', t: '小满 邀请你加入', s: state === 'invite-expired' ? '邀请已失效' : '10 分钟前 · 1 小时 50 分后失效', on: { sheet: 'h8Received' } })}</div>
      <div class="spacer"></div>`;
  }
  H.fn.crewJoin = () => {
    const S = H.store('studio-crew', H.top().state, init);
    const c = H.normCode(S.input);
    if (!c) return;
    if (c !== H.CODE) { H.hap('error'); H.go('join-error'); return; }
    H.go('joining');
  };

  /* ---------- invite (sent) — modal card from the toolbar + ---------- */
  function inviteSend() {
    const S = H.store('studio-crew', H.top().state, init);
    const rows = H.FRIENDS.map((f) => `<div class="h8-ci" style="cursor:default">${H.av(f, 36)}<span class="tx"><b>${esc(f.n)}</b><span>${esc(f.sub)}</span></span>${S.invited[f.id]
      ? `<button type="button" class="btn secondary small"${H.cb('crewUninvite', f.id)}>撤回</button>`
      : `<button type="button" class="btn primary small" style="width:auto"${H.cb('crewInvite', f.id)}>邀请</button>`}</div>`).join('');
    return { medium: true, html: `<div class="h8-sheet"><h4>邀请搭档</h4>
      <div class="h8-tick-card">${H.seats({ mate: false, empty: ' tabindex="-1"' })}<div class="h8-meta">${H.pill('2 号席 · 角色 B', 'gold')}${H.pill('1 小时 52 分后到期', '', 'clock')}</div></div>
      <div class="h8-gt">好友</div><div class="h8-card">${rows}</div>
      <div class="h8-card" style="margin-top:10px">${H.ci({ ic: 'lock', t: '出示私密短码', s: '30 秒后自动隐藏', on: { state: 'code' } })}${H.ci({ ic: 'share', t: '分享邀请卡', on: { sheet: 'share' } })}</div></div>` };
  }
  H.fn.crewInvite = (id) => { const S = H.store('studio-crew', H.top().state, init); S.invited[id] = true; H.hap('light'); refreshSheet(inviteSend); P.toast('已发出邀请'); };
  H.fn.crewUninvite = (id) => { const S = H.store('studio-crew', H.top().state, init); delete S.invited[id]; refreshSheet(inviteSend); P.toast('已撤回邀请'); };
  function refreshSheet(fn) { const sh = document.querySelector('#phone .sheet.on'); if (!sh) return; const body = sh.querySelector('.h8-sheet'); if (!body) return; const r = fn(); const tmp = document.createElement('div'); tmp.innerHTML = typeof r === 'string' ? r : r.html; body.replaceWith(tmp.firstElementChild); }

  /* ---------- invite (received) — modal card ---------- */
  function inviteReceived(st) {
    const dead = st === 'expired';
    return { medium: true, html: `<div class="h8-sheet" data-close-own><div class="between" style="padding:0 16px"><button type="button" class="h8-round" data-close aria-label="关闭">${I('xmark', 16)}</button><b style="font:600 17px var(--sysd)">小队邀请</b>
      <button type="button" class="h8-round" aria-label="更多" data-asheet='${esc(JSON.stringify({ items: [{ t: '不再接收她的邀请', toast: '已静音' }, { t: '举报', destructive: true, push: 'report' }] }))}'>${I('ellipsis', 18)}</button></div>
      <div class="h8-inv" style="margin-top:10px">${H.av(H.MATE, 64)}<b>小满 邀请你加入双人小队</b><p>${dead ? '邀请已失效' : '10 分钟前'}</p></div>
      <div class="h8-tick-card" style="${dead ? 'opacity:.55' : ''}">${H.seats({ mySeat: 2, lead: 1, mate: undefined }).replace(/class="h8-seat mine"/, 'class="h8-seat mine" style="opacity:.6"')}
        <div class="h8-meta">${H.pill('你将坐 2 号席 · 角色 B', 'gold')}${H.pill('免费试玩', 'jade')}${H.pill(dead ? '已过期' : '1 小时 50 分后失效', dead ? 'red' : '', 'clock')}</div></div>
      <div class="h8-cta">${dead
        ? '<button type="button" class="btn secondary" disabled aria-disabled="true">邀请已失效</button>'
        : `<div class="h8-row2"><button type="button" class="btn secondary" data-close data-toast="已婉拒">婉拒</button><button type="button" class="btn primary" data-state="joining">加入</button></div>`}</div></div>` };
  }

  /* ---------- hand over leader ---------- */
  function handoverSheet() {
    return { medium: true, html: `<div class="h8-sheet"><h4>交出队长</h4>
      <div class="h8-card" style="margin-top:10px"><div class="h8-ci" style="cursor:default">${H.av(H.MATE, 40, { on: true })}<span class="tx"><b>小满</b><span>2 号席 · 角色 B · 在线</span></span>${I('h8crown', 18).replace('<svg', '<svg style="color:var(--gold,#D9B54A)"')}</div></div>
      <div class="h8-gf">席位和角色不变 · 短码改由小满查看</div>
      <div class="h8-cta"><button type="button" class="btn primary" data-dialog='${esc(JSON.stringify({ title: '把队长交给小满？', msg: '之后由小满邀请和解散', ok: '交出', then: { state: 'handed-over' } }))}'>交给小满</button>
      <button type="button" class="btn secondary" data-dialog='${esc(JSON.stringify({ title: '交出队长并退出？', msg: '退出后不能凭原短码重新加入', ok: '交出并退出', danger: true, then: { state: 'left' } }))}'>交出后退出</button></div></div>` };
  }
  function codeSheet() { return `<h4>私密短码</h4><div class="h8-code">${H.fmtCode(H.CODE)}</div>`; }
})(window.Proto);
