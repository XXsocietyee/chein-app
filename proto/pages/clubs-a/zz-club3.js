/* Join-request queue and owner-transfer pages. Club detail is the mini-program page and is not patched here. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const J = (o) => esc(JSON.stringify(o));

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

  const css = `.jr-row{align-items:flex-start;transition:transform .35s var(--ease),opacity .3s}
.jr-row .tx span{white-space:normal}
.jr-acts{display:flex;flex-direction:column;gap:6px}
.jr-row.gone.ok{transform:translateX(40px);opacity:0}.jr-row.gone.no{transform:translateX(-40px);opacity:0}`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
})(window.Proto);
