/* Bet 3 · 找队友 (pick-up teams) on one game: open teams of 2–4 (backend default max 4), join / leave, the team dissolves when the game
   ends, verified-identity badge, safety copy. Follows Pokémon GO Party Play (host gets a code / QR, others join by
   scan or code, size cap, the party ends on its own, summary at the end) and the existing team pages
   (pages/team/*: seat circles, 队长 badge, 公开招募 / 仅邀请, "退队不会同步退票"). Teams are never larger than 5. */
(function (P) {
  'use strict';
  const X = P.bcc; const { esc, I, at } = X;
  const ui = P.ui;
  const GAME = { title: '外滩夜行档案', sub: '城市定向 · 5 站 · 12月20日 19:30 场', img: 'assets/fe-night.jpg' };
  const TEAMS = [
    { id: 1, name: '慢慢走拍照队', lead: '小鹿', size: 4, have: 2, tags: ['新手友好', '拍照党'], v: true },
    { id: 2, name: '冲榜小分队', lead: 'Leo', size: 4, have: 3, tags: ['想冲排名'], v: true },
    { id: 3, name: '下班顺路组', lead: '豆豆', size: 3, have: 2, tags: ['慢慢走'], v: false },
    { id: 4, name: '老码头集合', lead: 'Momo', size: 4, have: 4, tags: ['已满'], v: true },
  ];
  const vLabel = () => (X.cn() ? '已实名' : '已验证');
  const vBadge = (on) => (on ? `<span class="bc-vb">${I('check', 11)}${vLabel()}</span>` : '');
  const seats = (have, size, me) => `<span class="bc-seats">${Array.from({ length: size }, (_, i) => (i < have ? `<img src="${X.AV[i % X.AV.length]}" alt="">` : i === have && me ? '<img src="assets/avatar.jpg" alt="" class="me">' : '<i></i>')).join('')}</span>`;
  const SAFE = [['people', '第一次见面，约在集合点等人多的公共场所'], ['ticket', '不要转账、代买票或私下交易'], ['warn', '感觉不对就点「举报」，城瘾安全团队 24 小时处理'], ['clock', '队伍只在这一场游戏里有效，结束后自动解散']];

  P.page({
    id: 'pickup-teams', title: '找队友', area: '俱乐部 · 聚会（新）', route: null,
    states: ['normal', 'unverified', 'joined', 'leader', 'all-full', 'ended', 'no-ticket'],
    nav: ({ state }) => ({ title: '找队友', right: ['ended', 'no-ticket'].includes(state) ? [] : [{ icon: 'qr', label: '输入加入码', on: { sheet: 'pk-code' } }] }),
    render: ({ state }) => {
      const game = `<div class="bc-pk-game"><img src="${GAME.img}" alt=""><div><b>${GAME.title}</b><span>${GAME.sub}</span></div></div>`;
      if (state === 'no-ticket') return game + ui.empty({ icon: 'ticket', title: '先报名这一场', detail: '找队友只对持本场票的玩家开放，这样队友都在同一场。', action: { label: '去报名', on: { push: 'topic-detail', params: { via: 'session' } } } });
      if (state === 'ended') {
        return `${game}<div class="state-box" style="padding-top:20px"><span class="ico">${I('people', 26)}</span><b>队伍已解散</b><p>这一场结束了，队伍和队伍群聊已自动关闭。</p></div>
          <div class="bc-sum"><div><b>4/4</b><span>一起完成</span></div><div><b>3.2</b><span>公里</span></div><div><b>1:46</b><span>用时</span></div></div>
          <div class="bc-hd"><b>这次的队友</b></div><div class="group bc-gl">${['小鹿', '阿哲', '林夏'].map((n, i) => `<div class="cell"><img class="avatar" src="${X.AV[i]}" width="36" height="36" alt=""><div class="tx"><b>${n} ${vBadge(true)}</b></div><button class="btn secondary small"${at({ toast: `已向 ${n} 发出好友申请` })}>加好友</button></div>`).join('')}</div>
          <div class="group bc-g">${ui.cell({ icon: 'warn', title: '举报队友', sub: '只有你和安全团队能看到', on: { push: 'report' } })}</div>
          <div class="bc-pad" style="margin-top:14px"><button class="btn primary"${at({ push: 'club-calendar' })}>看下一场</button></div><div class="spacer"></div>`;
      }
      const mineJoined = state === 'joined' || state === 'leader';
      let html = game;
      if (mineJoined) {
        const lead = state === 'leader';
        const t = lead ? { name: '探索者的队', lead: '探索者', size: 4, have: 1, tags: ['新手友好'] } : TEAMS[0];
        html += `<div class="bc-pk-mine"><div class="top"><b>${esc(t.name)}</b><span class="bc-tag green">${lead ? '你是队长' : '已加入'}</span></div>
          ${seats(t.have, t.size, !lead)}<span class="sub">${lead ? `1/${t.size} · 还差 ${t.size - 1} 人 · 公开招募中` : `${t.have + 1}/${t.size} · 队长 ${t.lead}`}</span>
          <div class="acts"><button class="btn secondary small"${at({ push: 'channel-chat', params: { name: t.name } })}>队伍群聊</button><button class="btn secondary small"${at({ sheet: 'pk-share' })}>加入码</button>
          <button class="btn secondary small bc-red"${at({ dialog: lead ? { title: '解散这支队伍？', msg: '队员会收到通知，大家的票都仍然有效。', ok: '解散', danger: true, alert: true, then: X.then({ state: 'normal', toast: '队伍已解散 · 队员已收到通知' }) } : { title: '退出这支队伍？', msg: '退队不会同步退票，你的票仍然有效。', ok: '退出', danger: true, alert: true, then: X.then({ state: 'normal', toast: '已退出队伍' }) } })}>${lead ? '解散' : '退出'}</button></div></div>
          ${X.note('clock', '这一场游戏结束后，队伍自动解散。')}`;
      } else if (state === 'unverified') html += `<div class="bc-banner">${I('lock', 18)}<div><b>${X.cn() ? '实名认证后才能加入陌生人的队伍' : '验证身份后才能加入陌生人的队伍'}</b><span>保护每一位玩家。朋友之间用加入码组队不需要认证。</span></div></div>`;
      const open = state === 'all-full' ? TEAMS.map((t) => Object.assign({}, t, { have: t.size })) : TEAMS;
      html += `<div class="bc-hd"><b>本场公开队伍</b><span>${open.filter((t) => t.have < t.size).length} 支有空位</span></div>`;
      html += open.map((t) => {
        const full = t.have >= t.size; const inIt = state === 'joined' && t.id === 1;
        const joinOn = state === 'unverified' ? { dialog: { title: X.cn() ? '先完成实名认证' : '先验证身份', msg: '加入陌生人的队伍前，需要完成一次认证。', ok: '去认证', alert: true, then: X.then({ sheet: '__glassVerify', cover: 1 }) } }
          : mineJoined ? { toast: '你已经在一支队伍里了' } : X.then({ state: 'joined', toast: '已加入队伍' });
        return `<div class="bc-pk-t${full ? ' full' : ''}"><div class="top"><b>${esc(t.name)}</b><span class="n">${t.have}/${t.size}</span></div>
          <div class="ld"><img src="${X.AV[t.id % 3]}" alt=""><span>队长 ${esc(t.lead)}</span>${vBadge(t.v)}</div>
          <div class="mid">${seats(t.have, t.size)}<div class="tags">${t.tags.map((g) => `<span>${esc(g)}</span>`).join('')}</div></div>
          ${inIt ? '<button class="btn secondary small" disabled>你在这一队</button>' : `<button class="btn ${full ? 'secondary' : 'primary'} small"${full ? ' disabled' : at(joinOn)}>${full ? '已满' : `加入 · 差 ${t.size - t.have} 人`}</button>`}</div>`;
      }).join('');
      if (state === 'all-full') html += X.note('people', '暂时没有空位。自己发起一队，附近持本场票的玩家能看到。');
      if (!mineJoined) html += `<div class="bc-pad" style="margin-top:14px"><button class="btn secondary" data-sheet="pk-create">${I('plus', 18)} 发起一队</button></div>`;
      html += `<div class="bc-hd"><b>安全提示</b></div><div class="bc-rules">${SAFE.map(([ic, t]) => `<div>${I(ic, 18)}<span>${t}</span></div>`).join('')}</div><div class="spacer"></div>`;
      return html;
    },
    sheets: {
      'pk-create': () => `<h4>发起一队</h4><div class="bc-pad gap12">
        <div class="bc-step"><span>队伍人数</span><div class="stepper" data-bcstep data-min="2" data-max="4"><button aria-label="减少">−</button><b>4</b><button aria-label="增加">+</button></div></div>
        <div class="group" style="margin:0">${ui.cell({ title: '只让已认证的人加入', toggle: true })}${ui.cell({ title: '公开招募', sub: '关掉就只能用加入码加入', toggle: true })}</div>
        <div class="chips">${['新手友好', '慢慢走', '拍照党', '想冲排名'].map((t, i) => `<button class="${i === 0 ? 'sel' : ''}">${t}</button>`).join('')}</div>
        <p class="legal-pin">最多 4 人一队。队伍在这一场结束后自动解散。</p>
        <button class="btn primary"${at(X.then({ state: 'leader', toast: '队伍已发起 · 附近持票的玩家能看到' }))}>发起</button></div>`,
      'pk-code': () => `<h4>输入加入码</h4><div class="bc-pad gap12"><div class="field"><input placeholder="队长给你的 6 位加入码" maxlength="6" style="text-align:center;font:600 22px var(--mono);letter-spacing:4px"></div><button class="btn primary"${at(X.then({ state: 'joined', toast: '已加入队伍' }))}>加入</button><button class="btn line"${at({ toast: '打开扫码' })}>扫队长的二维码</button></div>`,
      'pk-share': () => `<h4>加入码</h4><div class="bc-pad gap12" style="align-items:center;text-align:center"><div class="bc-code">7K3Q9M</div><div class="bc-qr">${I('qr', 130)}</div><p class="bc-p0">让队友扫码，或在「找队友」右上角输入加入码。</p><button class="btn primary"${at({ toast: '已复制加入码' })}>复制加入码</button></div>`,
    },
    bind: (root) => {
      if (X.stepBound) return; X.stepBound = true;
      document.addEventListener('click', (e) => {
        const b = e.target.closest('[data-bcstep] button'); if (!b) return;
        const s = b.closest('[data-bcstep]'); const v = s.querySelector('b'); const n = +v.textContent + (b.textContent.trim() === '+' ? 1 : -1);
        if (n < +s.dataset.min || n > +s.dataset.max) { P.toast(n > +s.dataset.max ? '最多 4 人一队' : '至少 2 人'); return; }
        v.textContent = String(n); P.haptic && P.haptic('selection');
      });
    },
  });

  const st = document.createElement('style');
  st.textContent = `
.bc-pk-game{display:flex;gap:12px;align-items:center;margin:4px 16px 0;padding:12px;border-radius:20px;background:#1C1C1E}
.bc-pk-game img{width:52px;height:52px;border-radius:14px;object-fit:cover}.bc-pk-game div{display:flex;flex-direction:column;gap:2px}.bc-pk-game b{font-size:16px}.bc-pk-game span{font-size:12.5px;color:#8E8E93}
.bc-pk-t,.bc-pk-mine{margin:0 16px 10px;padding:14px;border-radius:20px;background:#1C1C1E;display:flex;flex-direction:column;gap:10px}
.bc-pk-t.full{opacity:.55}
.bc-pk-t .top,.bc-pk-mine .top{display:flex;align-items:center;justify-content:space-between;gap:8px}.bc-pk-t .top b,.bc-pk-mine .top b{font:700 16px var(--sysd)}.bc-pk-t .n{color:var(--ink3);font-weight:600}
.bc-pk-t .ld{display:flex;align-items:center;gap:6px;font-size:13px;color:var(--ink3)}.bc-pk-t .ld img{width:20px;height:20px;border-radius:50%;object-fit:cover}
.bc-pk-t .mid{display:flex;align-items:center;gap:10px;flex-wrap:wrap}
.bc-pk-t .tags{display:flex;gap:6px;flex-wrap:wrap}.bc-pk-t .tags span{font-size:12px;color:var(--ink2);background:#2C2C2E;border-radius:10px;padding:3px 9px}
.bc-pk-t .btn{align-self:stretch}
.bc-vb{display:inline-flex;align-items:center;gap:2px;padding:1px 6px;border-radius:8px;background:rgba(48,209,88,.16);color:#5BE584;font:600 11px var(--sys);vertical-align:1px}
.tx .bc-vb{display:inline-flex!important;width:auto!important;margin:0 0 0 4px!important;font-size:11px!important;color:#5BE584!important}
.bc-seats{display:inline-flex;gap:6px}.bc-seats img,.bc-seats i{width:34px;height:34px;border-radius:50%;object-fit:cover}
.bc-seats i{border:1.5px dashed rgba(255,255,255,.3)}.bc-seats img.me{outline:2px solid #fff;outline-offset:1px}
.bc-pk-mine{background:linear-gradient(160deg,#16301E,#1C1C1E 70%);margin-top:14px}
.bc-pk-mine .sub{font-size:13px;color:var(--ink3)}
.bc-pk-mine .acts{display:flex;gap:8px}.bc-pk-mine .acts .btn{flex:1;width:auto}.bc-red{color:#FF6961!important}
.bc-sum{display:grid;grid-template-columns:repeat(3,1fr);margin:0 16px;padding:14px 0;border-radius:20px;background:#1C1C1E;text-align:center}
.bc-sum b{display:block;font:700 22px var(--sysd)}.bc-sum span{font-size:12px;color:#8E8E93}
.bc-step{display:flex;align-items:center;justify-content:space-between;padding:4px 4px 0;font-size:16px}
.bc-step .stepper{display:flex;align-items:center;gap:14px}.bc-step .stepper button{width:40px;height:34px;border-radius:10px;border:0;background:#2C2C2E;color:#fff;font-size:20px;cursor:pointer}.bc-step .stepper b{min-width:18px;text-align:center;font:700 18px var(--sysd)}
.bc-code{font:700 34px var(--mono);letter-spacing:6px}
.bc-qr{width:160px;height:160px;border-radius:20px;background:#fff;color:#000;display:grid;place-items:center}
`;
  document.head.appendChild(st);
})(window.Proto);
