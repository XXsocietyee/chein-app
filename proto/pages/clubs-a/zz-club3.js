/* Join-request queue and owner-transfer pages. Club detail is the mini-program page and is not patched here. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const J = (o) => esc(JSON.stringify(o));

  const jpx = (r) => Math.round(r * 402 / 750);
  const jrCss = document.createElement('style');
  jrCss.textContent = `
.screen[data-page="club-join-requests"]{background:#F3F4F4;color:#000}
.screen[data-page="club-join-requests"]>.amb{display:none}
.screen[data-page="club-join-requests"]>.nav{color:#000;background:#F3F4F4}
.screen[data-page="club-join-requests"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-join-requests"]>.nav::before,.screen[data-page="club-join-requests"].scrolled>.nav::before{background:#F3F4F4!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important;bottom:0!important}
.screen[data-page="club-join-requests"].scrolled>.nav::after{display:none!important}
.phone:has(#stack>.screen:last-child[data-page="club-join-requests"]) .status{color:#000}
.screen[data-page="club-join-requests"] .lt{margin:${jpx(48)}px ${jpx(32)}px ${jpx(16)}px;color:#000;font:${jpx(58)}px/1.22 var(--sysd);font-weight:800;letter-spacing:0}
.screen[data-page="club-join-requests"] .jr-intro{margin:0 ${jpx(32)}px ${jpx(24)}px;color:#404040;font-size:${jpx(24)}px}
.screen[data-page="club-join-requests"] .jr-list{padding:0 ${jpx(32)}px}
.screen[data-page="club-join-requests"] .jr-row{margin-bottom:${jpx(16)}px;padding:${jpx(24)}px;border-radius:${jpx(32)}px;background:#fff}
.screen[data-page="club-join-requests"] .jr-top{display:flex;align-items:center;gap:${jpx(20)}px}
.screen[data-page="club-join-requests"] .jr-ava{flex:none;width:${jpx(88)}px;height:${jpx(88)}px;border-radius:999px;object-fit:cover;background:#EAEBEE}
.screen[data-page="club-join-requests"] .jr-main{flex:1;min-width:0}
.screen[data-page="club-join-requests"] .jr-main b{display:block;font-size:${jpx(28)}px;font-weight:600}
.screen[data-page="club-join-requests"] .jr-main span{display:block;margin-top:${jpx(8)}px;color:#404040;font-size:${jpx(22)}px}
.screen[data-page="club-join-requests"] .jr-msg{display:block;margin-top:${jpx(16)}px;font-size:${jpx(28)}px;line-height:1.4}
.screen[data-page="club-join-requests"] .jr-body{position:relative}
.screen[data-page="club-join-requests"] .jr-refresh{position:absolute;left:50%;top:0;z-index:2;transform:translateX(-50%);padding:${jpx(8)}px ${jpx(24)}px;border-radius:999px;background:#fff;white-space:nowrap;color:#404040;font-size:${jpx(22)}px}
.screen[data-page="club-join-requests"] .jr-acts{display:flex;flex-direction:row;align-items:center;gap:${jpx(12)}px;flex:none}
.screen[data-page="club-join-requests"] .jr-acts button{min-height:${jpx(88)}px;padding:0 ${jpx(32)}px;border-radius:${jpx(24)}px;font-size:${jpx(24)}px;font-weight:400;white-space:nowrap;cursor:pointer}
.screen[data-page="club-join-requests"] .jr-no{border:${Math.max(1, jpx(2))}px solid #DBDBDB;background:#fff;color:#000}
.screen[data-page="club-join-requests"] .jr-ok{border:0;background:#000;color:#fff}
.screen[data-page="club-join-requests"] .jr-sk{padding:${jpx(24)}px ${jpx(32)}px}
.screen[data-page="club-join-requests"] .jr-sk i{display:block;height:${jpx(120)}px;margin-bottom:${jpx(16)}px;border-radius:${jpx(32)}px;background:#ECEFF3}
.screen[data-page="club-join-requests"] .state-box,.screen[data-page="club-join-requests"] .state-box b{color:#000}
.screen[data-page="club-join-requests"] .btn.primary{background:#000;color:#fff}
.screen[data-page="club-join-requests"] .jr-stale{margin:0 ${jpx(32)}px ${jpx(24)}px}
.screen[data-page="club-join-requests"] .jr-card-err{margin-top:${jpx(16)}px}
.screen[data-page="club-join-requests"] .jr-inline{display:flex;flex-wrap:wrap;align-items:center;gap:${jpx(24)}px;min-height:${jpx(88)}px;padding:${jpx(16)}px ${jpx(24)}px;box-sizing:border-box;border-radius:${jpx(24)}px;background:rgba(37,99,235,.10);color:#000}
.screen[data-page="club-join-requests"] .jr-inline.net{background:rgba(150,97,10,.12)}
.screen[data-page="club-join-requests"] .jr-inline-ico{flex:none;width:${jpx(48)}px;height:${jpx(48)}px;display:flex;align-items:center;justify-content:center;color:#2563EB}
.screen[data-page="club-join-requests"] .jr-inline.net .jr-inline-ico{color:#96610A}
.screen[data-page="club-join-requests"] .jr-inline-tx{flex:1 1 auto;min-width:${jpx(240)}px}
.screen[data-page="club-join-requests"] .jr-inline-tx b{display:block;font-size:${jpx(28)}px;font-weight:600;line-height:1.25}
.screen[data-page="club-join-requests"] .jr-inline-tx span{display:block;margin-top:${jpx(8)}px;color:#404040;font-size:${jpx(22)}px;font-weight:400;line-height:1.4}
.screen[data-page="club-join-requests"] .jr-inline-act{flex:none;min-width:${jpx(144)}px;height:${jpx(88)}px;padding:0 ${jpx(24)}px;border:0;border-radius:999px;background:transparent;color:#000;font-size:${jpx(24)}px;font-weight:600;cursor:pointer}
.screen[data-page="club-join-requests"] .jr-row.gone{opacity:0;pointer-events:none}
`;
  document.head.appendChild(jrCss);
  const REQS = [
    { n: '小满', a: 'assets/member/memoji-2.webp', note: '想拍外滩夜景，周五晚上都有空', when: '2026-12-17 18:20' },
    { n: 'Kiki', a: 'assets/member/memoji-1.webp', note: '苏州河摄影社的，想一起走夜行线', when: '2026-12-17 16:02' },
    { n: '阿北', a: 'assets/avatar.jpg', note: '', when: '2026-12-16 21:40' },
  ];
  P.page({
    id: 'club-join-requests', title: '入会申请', area: '俱乐部', route: '/pages/club/join-requests/index',
    states: ['normal', 'empty', 'loading', 'error', 'network-error', 'action-failed', 'stale', 'refreshing', 'missing-param'],
    nav: { title: '', left: `<button class="glass-btn plain" aria-label="返回" data-back>${P.icon('back', 21)}</button>` },
    large: false,
    render: ({ state }) => {
      const head = `<div class="lt">入会申请</div>`;
      if (state === 'loading') return head + `<div class="jr-sk" role="status" aria-label="正在加载入会申请">${'<i></i>'.repeat(3)}</div>`;
      if (state === 'missing-param') return head + ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'error') return head + ui.error({ title: '入会申请加载失败', detail: '入会申请暂时不可用', label: '重新加载' });
      if (state === 'network-error') return head + ui.error({ icon: 'wifioff', title: '网络连接失败', detail: '网络没有连上', label: '重新加载' });
      const list = state === 'empty' ? [] : REQS;
      if (!list.length) return head + ui.empty({ icon: 'people', title: '暂无待审申请' });
      const inline = (kind, title, sub, action) => `<div class="jr-inline${kind === 'network' ? ' net' : ''}" role="alert"><span class="jr-inline-ico" aria-hidden="true">${I(kind === 'network' ? 'warn' : 'info', jpx(36))}</span><div class="jr-inline-tx"><b>${esc(title)}</b><span>${esc(sub)}</span></div><button type="button" class="jr-inline-act" data-state="normal">${esc(action)}</button></div>`;
      const stale = state === 'stale' ? `<div class="jr-stale">${inline('network', '入会申请暂未更新', '入会申请更新失败，请检查网络后重试', '重试更新')}</div>` : '';
      const float = state === 'refreshing' ? `<div class="jr-refresh" role="status">正在更新入会申请…</div>` : '';
      return `${head}<div class="jr-body">${float}<div class="jr-intro" data-jr-n>${list.length} 条待审</div>${stale}
        <div class="jr-list">${list.map((r, i) => `<div class="jr-row" data-name="${esc(r.n)}" data-when="${esc(r.when)}" role="group" aria-label="${esc(r.n)} 的入会申请"><div class="jr-top"><img class="jr-ava" src="${r.a}" alt=""><div class="jr-main"><b>${esc(r.n)}</b><span>申请于 ${esc(r.when)}</span></div><div class="jr-acts"><button class="jr-no" data-jr-no aria-label="拒绝 ${esc(r.n)} 的入会申请">拒绝</button><button class="jr-ok" data-jr-ok aria-label="通过 ${esc(r.n)} 的入会申请">通过</button></div></div>${r.note ? `<span class="jr-msg">${esc(r.note)}</span>` : ''}${state === 'action-failed' && i === 0 ? `<div class="jr-card-err">${inline('data', '这次处理没有完成', '这次处理没有完成，请重试', '重试')}</div>` : ''}</div>`).join('')}</div></div>`;
    },
    bind: (root) => {
      const left = () => root.querySelectorAll('.jr-row:not(.gone)').length;
      const done = (row, ok) => { row.classList.add('gone', ok ? 'ok' : 'no'); setTimeout(() => { row.remove(); const n = left(); const el = root.querySelector('[data-jr-n]'); if (el) el.textContent = n + ' 条待审'; if (!n) { if (el) el.remove(); P.nav.setState('empty'); } }, 360); };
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

  const css = `.screen[data-page="club-join-requests"] .jr-row{transition:opacity .2s var(--ease)}`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
})(window.Proto);
