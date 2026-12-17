/* Club ↔ channel and club lifecycle (gap #22): 进入频道 on club detail, join-request queue, owner transfer, dissolved state,
   club poster. Patches club-detail at boot; new pages club-join-requests / club-transfer. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const J = (o) => esc(JSON.stringify(o));
  const chanFor = (clubId) => { const cv = P.chan && P.chan.convs; if (!cv) return 'c1'; const hit = Object.values(cv).find((c) => c.kind === 'channel' && c.club === clubId); return hit ? hit.id : 'c1'; };

  const REQS = [
    { n: '小满', a: 'assets/member/memoji-2.webp', note: '想拍外滩夜景，周五晚上都有空', when: '10 分钟前', mutual: '阿柚 等 2 位成员是好友' },
    { n: 'Kiki', a: 'assets/member/memoji-1.webp', note: '苏州河摄影社的，想一起走夜行线', when: '1 小时前', mutual: '' },
    { n: '阿北', a: 'assets/avatar.jpg', note: '', when: '昨天', mutual: '杭州 · 第一次来上海' },
  ];
  P.page({
    id: 'club-join-requests', title: '入会申请', area: '俱乐部', route: '/pages/club/join-requests/index',
    // loading … no-permission were lost when this page replaced the ops.js registration; restored (state gap).
    states: ['normal', 'empty', 'all-done', 'loading', 'error', 'offline', 'action-failed', 'no-permission', 'missing-param'],
    render: ({ state }) => {
      if (state === 'loading') return `<div role="status" aria-label="正在加载入会申请">${ui.skeleton('list')}</div>`;
      if (state === 'missing-param') return ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', primary: false, on: { back: '' } } });
      if (state === 'error') return ui.error({ title: '入会申请加载失败', detail: '入会申请暂时不可用', label: '重新加载' });
      if (state === 'offline') return ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '网络没有连上', label: '重新加载' });
      if (state === 'no-permission') return ui.noPermission({ title: '只有主理人和管理员可以审核', detail: '你的管理员身份可能已被调整，回到俱乐部看看', action: { label: '返回俱乐部', on: { back: '' } } });
      const top = state === 'action-failed' ? `<div class="banner err" role="alert">${I('warn', 16)}没能通过「小满」的申请，网络不稳定，请再试一次</div>` : '';
      const list = ['normal', 'action-failed'].includes(state) ? REQS : [];
      if (!list.length) return ui.empty({ icon: 'people', title: state === 'all-done' ? '都处理完了' : '暂无待审申请', detail: state === 'all-done' ? '新的入会申请会出现在这里，也会在频道 #公告 提醒管理员' : '' });
      return `${top}<div class="between" style="margin:0 16px 8px"><span class="small muted" data-jr-n>${list.length} 条待处理</span><button class="link small" data-jr-all>全部通过</button></div>
        <div class="group">${list.map((r, i) => `<div class="cell jr-row" data-jr="${i}" data-name="${esc(r.n)}" data-when="${esc(r.when)}" role="group" aria-label="${esc(r.n)} 的入会申请"><img class="avatar" src="${r.a}" width="44" height="44" alt=""><div class="tx"><b>${esc(r.n)} <span class="tiny faint" style="display:inline">${esc(r.when)}</span></b><span style="white-space:normal">${r.note ? '“' + esc(r.note) + '”' : '没有留言'}</span>${r.mutual ? `<span class="tiny">${esc(r.mutual)}</span>` : ''}</div><div class="jr-acts"><button class="btn secondary small" data-jr-no aria-label="拒绝 ${esc(r.n)} 的入会申请">拒绝</button><button class="btn small" style="background:#0A84FF;color:#fff" data-jr-ok aria-label="通过 ${esc(r.n)} 的入会申请">通过</button></div></div>`).join('')}</div>
        <div class="group-foot">通过后对方会收到通知，并自动加入俱乐部频道。拒绝时可以填写理由，可不填。</div>`;
    },
    bind: (root) => {
      const left = () => root.querySelectorAll('.jr-row:not(.gone)').length;
      const done = (row, ok) => { row.classList.add('gone', ok ? 'ok' : 'no'); setTimeout(() => { row.remove(); const n = left(); const el = root.querySelector('[data-jr-n]'); if (el) el.textContent = n + ' 条待处理'; if (!n) P.nav.setState('all-done'); }, 360); };
      const ask = (title, msg, ok, fn) => {
        P.openDialog({ title, msg, ok, cancel: '取消', then: { close: '' } });
        const btn = document.querySelector('#dialog .acts .rv-btn.pri');
        if (btn) btn.addEventListener('click', () => fn(), { once: true });
      };
      root.addEventListener('click', (e) => {
        if (e.target.closest('[disabled]')) return;
        const row = e.target.closest('.jr-row');
        if (e.target.closest('[data-jr-ok]') && row) {
          const n = row.dataset.name || '城瘾玩家';
          const when = row.dataset.when || '';
          const timeLine = (n === '城瘾玩家' || n === '城瘾用户') && when ? '申请于 ' + when + '。' : '';
          ask('通过「' + n + '」的入会申请', timeLine + '通过后，对方将成为正式成员，可查看成员名单并使用成员功能。', '通过', () => { done(row, true); P.toast('已通过'); });
        }
        if (e.target.closest('[data-jr-no]') && row) {
          const n = row.dataset.name || '城瘾玩家';
          const when = row.dataset.when || '';
          const timeLine = (n === '城瘾玩家' || n === '城瘾用户') && when;
          const label = timeLine ? n + ' · ' + when + ' 申请' : n;
          P.clubsA.openSheet(`<h4>拒绝「${esc(label)}」的入会申请？</h4><div class="field"><textarea data-casf="rr" maxlength="500" placeholder="会随未通过通知告诉对方，可不填" aria-label="拒绝原因"></textarea></div><div class="pad"><button class="btn danger" data-cas="go">确认拒绝</button></div>`, {
            go: () => {
              const v = (document.querySelector('#sheet [data-casf="rr"]') || {}).value || '';
              if (String(v).trim().length > 500) { P.toast('拒绝原因不能超过500字'); return; }
              P.closeOverlays(); done(row, false); P.toast('已拒绝');
            },
          });
        }
        if (e.target.closest('[data-jr-all]')) {
          ask('通过全部入会申请', '通过后，对方将成为正式成员，可查看成员名单并使用成员功能。', '通过', () => { root.querySelectorAll('.jr-row').forEach((r) => done(r, true)); P.toast('已全部通过'); });
        }
      });
    },
  });

  P.page({
    id: 'club-transfer', title: '转让主理人', area: '俱乐部', route: null,
    // loading … no-permission: state gap (owner review pending).
    states: ['normal', 'confirm', 'done', 'loading', 'error', 'empty', 'failed', 'pending', 'no-permission'],
    render: ({ state }) => {
      if (state === 'loading') return `<div role="status" aria-label="正在加载可转让的成员">${ui.skeleton('list')}</div>`;
      if (state === 'error') return ui.error({ title: '成员名单没能加载', label: '重新加载' });
      if (state === 'no-permission') return ui.noPermission({ title: '只有主理人可以转让', detail: '管理员不能转让俱乐部，有需要请联系主理人', action: { label: '返回俱乐部', on: { back: '' } } });
      if (state === 'empty') return ui.empty({ icon: 'people', title: '暂时没有可转让的成员', detail: '只能转让给已加入 30 天以上、完成实名认证的成员', action: { label: '邀请成员', on: { sheet: 'share' } } });
      if (state === 'pending') return `<div class="state-box"><span class="ico">${I('clock', 26)}</span><b>转让等待阿柚确认</b><p>对方确认后生效，48 小时内未确认会自动取消。期间你仍是主理人。</p><button class="btn secondary" data-dialog='${J({ title: '撤回这次转让？', msg: '撤回后阿柚会收到通知，你可以稍后重新发起。', ok: '撤回转让', danger: true, then: { state: 'normal' } })}'>撤回转让</button></div>`;
      if (state === 'done') return `<div class="state-box">${I('check', 26)}<b>已发起转让</b><p>阿柚确认后生效，48 小时内未确认会自动取消。</p><button class="btn primary" data-back>完成</button></div>`;
      const cands = [['阿柚', '管理员 · 带队 34 次', 'assets/member/memoji-2.webp'], ['林野', '领队 · 带队 12 次', 'assets/member/memoji-1.webp'], ['老周', '成员 · 加入 1 年', 'assets/member/memoji-3.webp']];
      return `${state === 'failed' ? `<div class="banner err" role="alert">${I('warn', 16)}<span>转让没有发起：阿柚还没完成实名认证，换一位成员或稍后再试</span></div>` : ''}<div class="banner" role="note">${I('warn', 16)}<span>转让后你会变成管理员，俱乐部收入和结算账户也会交给新主理人。</span></div>
        <div class="group-title">选择新主理人</div><div class="group">${cands.map(([n, d, a], i) => `<label class="cell"><img class="avatar" src="${a}" width="36" height="36" alt=""><div class="tx"><b>${n}</b><span>${d}</span></div><input type="radio" name="ct"${i === 0 ? ' checked' : ''} aria-label="选择 ${n}"></label>`).join('')}</div>
        <div class="group-foot">只能转让给已加入 30 天以上的成员。对方需要完成实名认证。</div>
        <div class="cta"><button class="btn danger" data-dialog='${J({ title: '把俱乐部转让给阿柚？', msg: '对方确认后立即生效，不能撤回。', ok: '确认转让', danger: true, then: { state: 'done' } })}'>转让</button></div>`;
    },
  });

  const start = P.start;
  P.start = function () {
    const cd = P.pages['club-detail'];
    if (cd && !cd._z3) {
      cd._z3 = true;
      if (!cd.states.includes('dissolved')) cd.states.push('dissolved');
      const r0 = cd.render; const b0 = cd.bind;
      cd.render = (ctx) => {
        if (ctx.state === 'dissolved') return `<div class="clubs-a-cover" style="background-image:url(assets/club_apply_hero.jpg);filter:grayscale(1) brightness(.6)" role="img" aria-label="俱乐部封面（已解散）"></div>
          <div class="state-box" style="margin-top:-40px;position:relative">${I('info', 26)}<b data-hero-title>外滩夜行俱乐部 已解散</b><p>主理人在 12 月 8 日解散了这个俱乐部。历史帖文和活动记录仍可查看，频道已变为只读。</p>
          <button class="btn secondary" data-push="channel-chat" data-params='${J({ id: 'c1' })}'>查看只读频道</button><button class="btn secondary" data-tab="clubs" style="margin-top:10px">发现其他俱乐部</button></div>`;
        return r0(ctx);
      };
      cd.bind = (root, ctx) => {
        if (b0) b0(root, ctx);
        if (ctx.state === 'dissolved') return;
        const share = root.querySelector('.clubs-a-id .glass-btn[data-sheet="share"]');
        const clubId = (ctx.params && ctx.params.id) || 'c1';
        const name = (root.querySelector('.clubs-a-name') || {}).textContent || '俱乐部';
        if (share) {
          // audit-2 P0 #5: the 频道 entry lives on the meta row, not the title row, so the club name never wraps mid-word
          const metaRow = root.querySelector('.clubs-a-meta > div:last-child');
          if (metaRow) metaRow.insertAdjacentHTML('beforeend', `<button class="cz-chan" data-push="channel" data-params='${J({ sel: chanFor(clubId), from: 'club' })}' aria-label="进入${esc(name)}频道">${I('bubble', 15)}<span>进入频道</span></button>`);
          // P1 #7: 退出 becomes a destructive item in a ⋯ menu next to share
          const quit = root.querySelector('.clubs-a-quit');
          if (quit) { quit.hidden = true; share.insertAdjacentHTML('afterend', `<button class="glass-btn cz-more" aria-label="更多" data-asheet='${J({ title: name, items: [{ t: '进入频道', push: 'channel', params: { from: 'club', sel: chanFor(clubId) } }, { t: '生成俱乐部海报', czposter: '1' }, { t: '举报', push: 'report', params: { kind: 'club', id: clubId } }, { t: '退出俱乐部', destructive: true, czquit: '1' }] })}'>${I('ellipsis', 18)}</button>`); }
          share.removeAttribute('data-sheet');
          share.addEventListener('click', () => P.poster && P.poster({ kind: 'club', title: name, sub: (root.querySelector('.clubs-a-meta span') || {}).textContent || '', img: (root.querySelector('.clubs-a-cover') || {}).dataset ? root.querySelector('.clubs-a-cover').dataset.img : '', stats: [['26', '成员'], ['4', '近期活动'], ['3', '条路线']] }));
        }
        const st = ctx.state || '';
        const ownerLike = st === 'owner' || st.indexOf('owner-') === 0 || (P.clubsA.manageStates || []).includes(st);
        const manageable = ownerLike || st === 'admin' || (st.indexOf('admin-') === 0 && st !== 'admin-removed');
        if (manageable) {
          const feed = root.querySelector('.clubs-a-feed');
          if (feed) feed.insertAdjacentHTML('beforebegin', `<div class="cz-mgr" role="group" aria-label="管理"><button data-push="club-join-requests">${I('person-plus', 18)}<span>入会申请</span>${ctx.state === 'manage-empty' ? '' : '<em>3</em>'}</button><button data-push="channel" data-params='${J({ sel: chanFor(clubId), from: 'club' })}'>${I('hash', 18)}<span>频道管理</span></button>${ownerLike ? `<button data-push="club-transfer">${I('door', 18)}<span>转让</span></button>` : ''}</div>`);
        }
      };
    }
    return start.apply(this, arguments);
  };
  document.addEventListener('click', (e) => {
    const q = e.target.closest('[data-czquit],[data-czposter]'); if (!q) return;
    const scr = document.querySelector('#stack > .screen:last-child'); P.closeOverlays();
    if (q.dataset.czquit) { const b = scr && scr.querySelector('.clubs-a-quit'); if (b) setTimeout(() => b.click(), 280); }
    else { const sh = scr && scr.querySelector('.clubs-a-id .glass-btn[aria-label="分享"], .clubs-a-id .glass-btn:not(.cz-more)'); if (sh) setTimeout(() => sh.click(), 280); }
  });
  const css = `/* 进入频道: a grey pill button (owner rule: no blue text-only buttons); 36pt visual inside a 44pt hit area */
.cz-chan{display:inline-flex;align-items:center;gap:6px;flex:0 0 auto;height:36px;margin-left:10px;padding:0 14px 0 12px;border:.5px solid rgba(255,255,255,.14);border-radius:16px;background:rgba(255,255,255,.12);color:var(--ink);font:600 13px var(--sys);cursor:pointer;position:relative;transition:transform .2s var(--spring)}
.cz-chan::after{content:"";position:absolute;inset:-4px}
.cz-chan:active{transform:scale(.95)}
.clubs-a-id .clubs-a-name{display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;word-break:keep-all;overflow-wrap:anywhere;text-wrap:balance}
.cz-more{margin-left:8px}
.cz-mgr{display:flex;gap:8px;margin:6px 16px 10px}
.cz-mgr button{flex:1;min-height:52px;border:0;border-radius:16px;background:rgba(255,255,255,.08);color:var(--ink);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:3px;font:600 12px var(--sys);cursor:pointer;position:relative}
.cz-mgr em{position:absolute;top:6px;right:12px;min-width:18px;height:18px;border-radius:8px;background:#FF453A;color:#fff;font:600 12px var(--sys);font-style:normal;display:grid;place-items:center;padding:0 5px}
.jr-row{align-items:flex-start;transition:transform .35s var(--ease),opacity .3s}
.jr-row .tx span{white-space:normal}
.jr-acts{display:flex;flex-direction:column;gap:6px}
.jr-row.gone.ok{transform:translateX(40px);opacity:0}.jr-row.gone.no{transform:translateX(-40px);opacity:0}`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
})(window.Proto);
