/* Studio H9 kit (wave-1224) — shared parts for the theme-studio pages owned by lane H9:
   vault · personal memory · weekly site challenge · completion credential · read-only links · adaptation licences.
   Player side, dark, one palette: every studio-* screen takes the A tokens (.r5a, pages/bets-passport/00-r5a-kit.js)
   and reuses the passport / wallet parts (P.r5.list, kv, badge, stats, tl, sec, cta, empty). Sample content is
   invented and neutral; nothing here comes from story files. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const at = (o) => (o ? P.ui.attrs(o) : '');
  const H = (P.h9 = P.h9 || {});
  H.AREA = '主题工作室 · 保管与授权';
  H.at = at;

  Object.assign(P.icons, {
    'st-archive': '<path fill="currentColor" d="M3 4.5h18v4H3zm1.5 5.5h15v9.5a1.5 1.5 0 0 1-1.5 1.5H6a1.5 1.5 0 0 1-1.5-1.5zm5 2.5v1.8h5v-1.8z"/>',
    'st-link': '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1"/>',
    'st-branch': '<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" d="M6 3.5v17M6 9c0 4 12 2 12 7v4.5"/><circle cx="18" cy="5" r="2.4" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="2.2" d="M18 7.4V11"/>',
    'st-cloud': '<path fill="currentColor" d="M7.5 19A5 5 0 0 1 7 9.03 6.5 6.5 0 0 1 19.3 10.5 4.25 4.25 0 0 1 18.25 19z"/>',
    'st-eye': '<path fill="currentColor" d="M12 5c5 0 8.6 4.1 9.8 6.4a1.3 1.3 0 0 1 0 1.2C20.6 14.9 17 19 12 19s-8.6-4.1-9.8-6.4a1.3 1.3 0 0 1 0-1.2C3.4 9.1 7 5 12 5m0 3.5a3.5 3.5 0 1 0 0 7 3.5 3.5 0 0 0 0-7"/>',
    'st-copy': '<path fill="currentColor" d="M8 3.5h9.5A2.5 2.5 0 0 1 20 6v11h-2V6a.5.5 0 0 0-.5-.5H8zM5.5 7.5h9A1.5 1.5 0 0 1 16 9v10.5a1.5 1.5 0 0 1-1.5 1.5h-9A1.5 1.5 0 0 1 4 19.5V9a1.5 1.5 0 0 1 1.5-1.5"/>',
    'st-snow': '<path fill="currentColor" d="M6.5 2.5h11v3h-11zm0 16h11v3h-11zM8 6.5h8v11H8zm2 2v2h4v-2z"/>',
    'st-memory': '<path fill="currentColor" d="M12 2.8a9.2 9.2 0 1 0 9.2 9.2A9.2 9.2 0 0 0 12 2.8m0 3.4 1.5 4.1 4.3.2-3.4 2.7 1.2 4.2L12 15l-3.6 2.4 1.2-4.2-3.4-2.7 4.3-.2z"/>',
    'st-trophy': '<path fill="currentColor" d="M7 3h10v2h3v3a4 4 0 0 1-3.7 4A5 5 0 0 1 13 15.4V18h3v3H8v-3h3v-2.6A5 5 0 0 1 7.7 12 4 4 0 0 1 4 8V5h3zm-1 4v1a2 2 0 0 0 1 1.7V7zm12 0v2.7A2 2 0 0 0 19 8V7z"/>',
    'st-scale': '<path fill="currentColor" d="M11 3h2v2.2l5.4 1.3-.5 2L13 7.3V19h4v2H7v-2h4V7.3L6.1 8.5l-.5-2L11 5.2zM6 10l3 6H3zm12 0 3 6h-6z"/>',
    'st-grant': '<path fill="currentColor" d="M4 4.5h10v4H4zm0 5.5h10v4H4zm0 5.5h6v4H4zM16 9l4.5 4.5L16 18v-3h-3.5v-3H16z"/>',
    'st-badge': '<path fill="currentColor" d="M12 2.2 4.5 5v6.1c0 4.7 3.2 9 7.5 10.7 4.3-1.7 7.5-6 7.5-10.7V5z"/>',
  });

  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    'account-changed': '账号已变化', quota: '额度已满', conflict: '版本已变化', unconfirmed: '结果未确认',
    unsubmitted: '未送审', approved: '审核通过', withdrawn: '已撤回', 'save-offer': '局后 · 可保存', cleared: '已清除',
    'claimed-first': '取得本周优先', 'claimed-not': '未取得本周优先', 'appeal-pending': '异议复核中', 'appeal-upheld': '异议成立',
    'appeal-dismissed': '异议未成立', 'week-ended': '本周已结束', saved: '已保存', 'already-saved': '本局已保存', shared: '链接有效',
    'link-expired': '链接已过期', deleted: '已删除', revoked: '已撤回/撤销', invalid: '链接无效', 'licence-off': '许可已关闭',
    adopted: '已采用', 'adapted-work': '改编作品', 'no-grant': '无发布资格', none: '尚未申请', active: '资格生效', unregistered: '未登记身份',
  });

  // every studio-* screen: A tokens + iOS segmented control (same mechanism as pages/member/zzz-r5a-apply.js)
  const tag = (el) => {
    if (!el.classList || !el.classList.contains('screen') || !/^studio-/.test(el.dataset.page || '') || el.classList.contains('r5a')) return;
    el.classList.add('r5a', 'h9');
    if (P.r5segify) P.r5segify(el);
  };
  const stackEl = document.getElementById('stack');
  if (stackEl && window.MutationObserver) {
    new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach(tag))).observe(stackEl, { childList: true });
  }

  // radio groups in sheets and pages (.h9-opt inside [data-h9-radio])
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-h9-radio] .h9-opt'); if (!b) return;
    b.parentElement.querySelectorAll('.h9-opt').forEach((x) => { const on = x === b; x.classList.toggle('on', on); x.setAttribute('aria-checked', String(on)); });
    if (P.haptic) P.haptic('selection');
  });

  /* ---- parts ---- */
  // status line under a hero: dot + word badges
  H.badge = (tone, word) => P.r5.badge(P.r5.tone[tone] || tone, word);
  // quota meter (vault): label, used / max, bar
  H.meter = (label, used, max, unit) => {
    const pct = Math.min(100, Math.round((used / max) * 100));
    return `<div class="h9-meter${pct >= 100 ? ' full' : pct >= 80 ? ' warn' : ''}"><div><span>${esc(label)}</span><b>${esc(used)}<small> / ${esc(max)}${unit ? ' ' + esc(unit) : ''}</small></b></div><i role="progressbar" aria-label="${esc(label)}" aria-valuenow="${pct}" aria-valuemin="0" aria-valuemax="100"><em style="width:${pct}%"></em></i></div>`;
  };
  // compact countdown chip
  H.chip = (icon, t, tone) => `<span class="h9-chip${tone ? ' ' + tone : ''}">${P.icon(icon, 13)}${esc(t)}</span>`;
  // banner inside the page (offline / unconfirmed / conflict) with an optional action
  H.note = (o) => `<div class="h9-note ${o.tone || ''}" role="status">${P.icon(o.icon || 'info', 18)}<span><b>${esc(o.t)}</b>${o.sub ? `<small>${esc(o.sub)}</small>` : ''}</span>${o.act ? `<button type="button" class="h9-note-btn"${at(o.act.on)}>${esc(o.act.t)}</button>` : ''}</div>`;
  H.offline = () => H.note({ tone: 'off', icon: 'wifioff', t: '离线', sub: '显示上次核对的内容 · 操作已暂停' });
  H.unconfirmed = (on) => H.note({ tone: 'warn', icon: 'warn', t: '结果未确认', sub: '不会自动重发', act: { t: '核对并重试', on: on || { busy: '', 'busy-then': { state: 'normal', toast: '已回读确认' } } } });
  H.conflict = () => H.note({ tone: 'warn', icon: 'warn', t: '版本已变化', sub: '已载入最新列表', act: { t: '刷新', on: { busy: '', 'busy-then': { state: 'normal', toast: '已核对云端版本' } } } });
  // big centered result card used by credential / preview viewer (stats only)
  H.statCard = (c, o) => `<div class="h9-cred${o && o.dim ? ' dim' : ''}"${o && o.on ? at(o.on) + ' role="button"' : ''}>
    <div class="h9-cred-top"><span>${esc((o && o.kicker) || '通关凭证')}</span>${o && o.badge ? o.badge : ''}</div>
    <div class="h9-cred-stats">
      <div><b>${c.stages}</b><span>完成场数</span></div>
      <div><b>${c.partners}</b><span>合作题</span></div>
      <div><b>${c.decisions}</b><span>分支</span></div>
    </div>
    <div class="h9-cred-foot"><span>${esc(c.saved)}</span>${o && o.foot ? `<span>${o.foot}</span>` : ''}</div>
  </div>`;
  // bottom destructive action (same dock as P.r5.cta, tinted)
  H.dangerCta = (label, on, foot) => `<div class="r5-cta"><button type="button" class="btn danger"${at(on)}>${esc(label)}</button>${foot ? `<small>${foot}</small>` : ''}</div>`;
  H.skel = (n) => `<div class="h9-sk">${'<i class="sk"></i>'.repeat(n || 4)}</div>`;

  const CSS = `
#phone .h9{--h9g:16px}
#phone .h9 .r5-list,#phone .h9 .r5-kv,#phone .h9 .r5-tl,#phone .h9 .r5-card{margin-left:var(--h9g);margin-right:var(--h9g)}
#phone .h9 .r5-sec{margin-left:var(--h9g);margin-right:var(--h9g)}
#phone .h9 .r5-gt,#phone .h9 .r5-gf{margin-left:32px;margin-right:32px}
#phone .h9 .r5-cta{padding-left:var(--h9g);padding-right:var(--h9g)}
.h9-head{margin:4px 16px 0;display:flex;flex-direction:column;gap:10px}
.h9.has-lt .h9-head h2{display:none}
.h9-head h2{margin:0;font:700 28px/1.15 var(--sysd);color:var(--ink)}
.h9-head .row{display:flex;flex-wrap:wrap;gap:8px;align-items:center}
.h9-chip{display:inline-flex;align-items:center;gap:5px;height:28px;padding:0 11px;border-radius:14px;background:rgba(242,235,223,.08);color:var(--ink2);font:500 13px var(--sys);white-space:nowrap}
.h9-chip svg{width:13px;height:13px}
.h9-chip.warn{background:rgba(217,181,74,.16);color:#E8CB73}.h9-chip.bad{background:rgba(255,105,97,.16);color:#FF8A7F}.h9-chip.ok{background:rgba(95,194,164,.16);color:#7FD6BB}
.h9-meters{margin:16px 16px 0;padding:16px 18px;background:var(--card);border-radius:22px;display:flex;flex-direction:column;gap:14px}
.h9-meter>div{display:flex;justify-content:space-between;align-items:baseline;font-size:14px;color:var(--ink2)}
.h9-meter b{font:600 15px var(--sys);color:var(--ink);font-variant-numeric:tabular-nums}.h9-meter b small{color:var(--ink3);font-weight:500}
.h9-meter i{display:block;height:6px;margin-top:8px;border-radius:3px;background:rgba(242,235,223,.10);overflow:hidden}
.h9-meter em{display:block;height:100%;border-radius:3px;background:var(--jade);transition:width .6s var(--spring)}
.h9-meter.warn em{background:var(--gold)}.h9-meter.full em{background:#FF6961}
.h9-note{margin:14px 16px 0;display:flex;gap:12px;align-items:center;padding:12px 14px;border-radius:18px;background:var(--card2);color:var(--ink)}
.h9-note>svg{flex:0 0 auto;color:var(--ink2)}
.h9-note span{flex:1;display:flex;flex-direction:column;gap:2px;min-width:0}.h9-note b{font:600 15px var(--sys)}.h9-note small{font-size:13px;color:var(--ink2)}
.h9-note.warn>svg{color:#E8CB73}.h9-note.off>svg{color:var(--ink3)}.h9-note.bad>svg{color:#FF8A7F}.h9-note.ok>svg{color:var(--jade)}
.h9-note-btn{all:unset;cursor:pointer;flex:0 0 auto;height:32px;padding:0 14px;border-radius:16px;background:rgba(242,235,223,.12);font:600 14px var(--sys);color:var(--ink)}
.h9-note-btn:active{transform:scale(.96)}
.h9-work{margin:0 16px 12px;background:var(--card);border-radius:24px;overflow:hidden}
.h9-work-h{display:flex;align-items:center;gap:12px;padding:16px 18px 10px}
.h9-work-h b{flex:1;font:600 18px var(--sys);color:var(--ink);min-width:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.h9-work-h button{all:unset;cursor:pointer;width:32px;height:32px;border-radius:16px;display:grid;place-items:center;background:rgba(242,235,223,.08);color:var(--ink)}
.h9-work-meta{display:flex;flex-wrap:wrap;gap:6px;padding:0 18px 10px}
.h9-ver{all:unset;box-sizing:border-box;cursor:pointer;display:flex;align-items:center;gap:12px;width:100%;min-height:54px;padding:10px 18px;position:relative;color:var(--ink)}
.h9-ver::before{content:"";position:absolute;top:0;left:18px;right:0;border-top:.5px solid var(--line)}
.h9-ver:active{background:rgba(242,235,223,.06)}
.h9-ver .n{width:34px;height:34px;border-radius:10px;display:grid;place-items:center;background:rgba(242,235,223,.08);font:700 15px var(--sys);font-variant-numeric:tabular-nums}
.h9-ver.cur .n{background:var(--ink);color:#1F1A15}
.h9-ver .t{flex:1;display:flex;flex-direction:column;gap:2px;min-width:0}.h9-ver .t b{font:600 16px var(--sys)}.h9-ver .t span{font-size:13px;color:var(--ink2)}
.h9-ver .lk{color:var(--ink3)}
.h9-add{all:unset;box-sizing:border-box;cursor:pointer;display:flex;align-items:center;gap:10px;width:100%;min-height:50px;padding:10px 18px;position:relative;color:var(--accent);font:600 15px var(--sys)}
.h9-add::before{content:"";position:absolute;top:0;left:18px;right:0;border-top:.5px solid var(--line)}
.h9-add[aria-disabled="true"]{color:var(--ink3)}
.h9-cred{margin:0 16px;padding:20px;border-radius:26px;background:linear-gradient(160deg,#2E261F,#231D17 60%);box-shadow:inset 0 0 0 .5px rgba(242,235,223,.12);display:flex;flex-direction:column;gap:18px;cursor:default}
.h9-cred[role="button"]{cursor:pointer}.h9-cred[role="button"]:active{transform:scale(.98);transition:transform .3s var(--spring)}
.h9-cred.dim{opacity:.5}
.h9-cred-top{display:flex;justify-content:space-between;align-items:center;font:600 13px var(--sys);color:var(--ink2);letter-spacing:.3px}
.h9-cred-stats{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
.h9-cred-stats div{display:flex;flex-direction:column;gap:2px}
.h9-cred-stats b{font:700 40px/1 var(--sysd);color:var(--ink);font-variant-numeric:tabular-nums}
.h9-cred-stats span{font-size:13px;color:var(--ink2)}
.h9-cred-foot{display:flex;justify-content:space-between;gap:8px;font-size:13px;color:var(--ink3)}
.h9-creds{display:flex;flex-direction:column;gap:12px}
.h9-sk{display:flex;flex-direction:column;gap:12px;padding:8px 16px}.h9-sk i{display:block;height:84px;border-radius:22px}.h9-sk i:first-child{height:120px}
.h9-site{all:unset;box-sizing:border-box;display:flex;align-items:center;gap:14px;width:100%;min-height:72px;padding:12px 18px;position:relative;color:var(--ink)}
.h9-site+.h9-site::before{content:"";position:absolute;top:0;left:74px;right:0;border-top:.5px solid var(--line)}
.h9-site .sc{width:44px;height:44px;border-radius:12px;display:grid;place-items:center;background:var(--card2);font:700 16px var(--sys);color:var(--ink2)}
.h9-site .t{flex:1;display:flex;flex-direction:column;gap:3px;min-width:0}.h9-site .t b{font:600 17px var(--sys)}.h9-site .t span{font-size:13px;color:var(--ink2)}
.h9-site .btn{width:auto;height:34px;padding:0 16px;font-size:14px}
.h9-site.mine .sc{background:var(--ink);color:#1F1A15}
.h9-result{margin:0 16px;padding:18px;border-radius:24px;background:var(--card);display:flex;flex-direction:column;gap:14px}
.h9-result-h{display:flex;align-items:center;gap:14px}
.h9-result-h .ic{width:52px;height:52px;border-radius:16px;display:grid;place-items:center;background:rgba(217,181,74,.18);color:var(--gold)}
.h9-result-h .ic.no{background:rgba(242,235,223,.08);color:var(--ink3)}
.h9-result-h b{display:block;font:700 20px var(--sysd);color:var(--ink)}.h9-result-h span{font-size:13px;color:var(--ink2)}
.h9-result .btn{height:44px}
.h9-opts{display:flex;flex-direction:column;gap:10px}
.h9-opt{all:unset;box-sizing:border-box;cursor:pointer;display:flex;align-items:center;gap:12px;padding:14px 16px;border-radius:18px;background:var(--card2);color:var(--ink)}
.h9-opt b{flex:1;font:600 16px var(--sys)}
.h9-opt .rd{width:22px;height:22px;border-radius:50%;box-shadow:inset 0 0 0 2px rgba(242,235,223,.3);transition:box-shadow .3s var(--spring)}
.h9-opt.on .rd{box-shadow:inset 0 0 0 7px var(--ink)}
.h9-search{margin:4px 16px 0;display:flex;align-items:center;gap:8px;height:40px;padding:0 12px;border-radius:20px;background:var(--fk-sys,rgba(118,104,88,.24));color:var(--ink2)}
.h9-search input{all:unset;flex:1;font:400 16px var(--sys);color:var(--ink)}
.h9-search input::placeholder{color:var(--ink3)}
.h9-struct{margin:0 16px;display:flex;flex-direction:column;gap:8px}
.h9-struct li{list-style:none;display:flex;align-items:center;gap:12px;padding:12px 16px;border-radius:18px;background:var(--card)}
.h9-struct li .n{width:28px;height:28px;border-radius:8px;display:grid;place-items:center;background:rgba(242,235,223,.08);font:700 13px var(--sys);color:var(--ink2)}
.h9-struct li b{flex:0 1 auto;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font:500 15px var(--sys);color:var(--ink)}.h9-struct li span{white-space:nowrap;font-size:13px;color:var(--ink3)}
.h9-struct li .blank{flex:1;min-width:28px;height:10px;border-radius:5px;background:repeating-linear-gradient(90deg,rgba(242,235,223,.14) 0 10px,transparent 10px 16px)}
.h9-viewer{min-height:100%;display:flex;flex-direction:column;gap:20px;padding:24px 0 40px}
.h9-viewer .brand{margin:0 16px;display:flex;align-items:center;gap:10px;font:600 15px var(--sys);color:var(--ink2)}
.h9-viewer .brand i{width:28px;height:28px;border-radius:8px;background:var(--seal);display:grid;place-items:center;color:var(--on-seal);font:900 15px var(--serif);font-style:normal}
.h9-pick .h9-tick{width:26px;height:26px;border-radius:50%;display:grid;place-items:center;box-shadow:inset 0 0 0 2px rgba(242,235,223,.3);color:transparent;transition:all .3s var(--spring)}
.h9-pick.on .h9-tick{background:var(--ink);color:#1F1A15;box-shadow:none}
#phone .h9 .toggle[disabled],#phone .h9 button[disabled],#phone .h9 .h9-add[aria-disabled="true"]{opacity:.45;pointer-events:none}
.h9-pop{animation:h9pop .5s var(--spring) both}
@keyframes h9pop{0%{transform:scale(.92);opacity:0}100%{transform:none;opacity:1}}
.h9-gone{animation:h9gone .36s ease-in both}
@keyframes h9gone{to{transform:translateX(-24px);opacity:0;height:0;min-height:0;padding:0;margin:0}}
@media (prefers-reduced-motion:reduce){.h9-pop,.h9-gone{animation:none}}
#phone.reduce-motion .h9-pop,#phone.reduce-motion .h9-gone{animation:none}
`;
  const st = document.createElement('style');
  st.id = 'h9-kit';
  st.textContent = CSS;
  document.head.appendChild(st);
})(window.Proto);
