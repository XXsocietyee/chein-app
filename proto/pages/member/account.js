/* Member lane — account pages: profile-edit (gerenziliao), crop, user-profile (userinfo), follow-list,
   address-list (address), address-edit (addressinfo). */
(function (P) {
  const { ui } = P;
  const M = P.member;
  const I = P.icon;
  const esc = P.esc;
  const A = ui.attrs;
  const S = M.store;
  /* ============ xcx parity (12-17): shared look of the member pages rebuilt from the mini-program ============
     Sizes are the mini-program's rpx / 2. cy-cell (icon 22 · body 14 · arrow-right 16 · hairline), cy-page-title
     (29/800), cy-btn (44 high; primary #F8F8F8 / secondary #1C1C1E), cy-footer-bar (fixed, page bg, pill button),
     cy-empty (glyph + 18/600 title), page bg #000. */
  const XP_CSS = `
  .screen[data-page="settings"],.screen[data-page="user-profile"],.screen[data-page="profile-edit"],.screen[data-page="crop"],.screen[data-page="address-list"],.screen[data-page="legal"],.screen[data-page="privacy"]{background:#000!important}
  .screen[data-page="settings"]>.amb,.screen[data-page="user-profile"]>.amb,.screen[data-page="profile-edit"]>.amb,.screen[data-page="crop"]>.amb,.screen[data-page="address-list"]>.amb,.screen[data-page="legal"]>.amb,.screen[data-page="privacy"]>.amb{display:none}
  .xp-body{min-height:calc(100% - 202px)}
  .xp-lt{font:800 29px/1.22 var(--sysd)!important;margin:12px 16px 8px!important;letter-spacing:0!important}
  .xp-menu{display:flex;flex-direction:column;gap:8px}
  .xp-cell{position:relative;display:flex;align-items:center;gap:12px;min-height:56px;padding:0 16px;cursor:pointer;-webkit-tap-highlight-color:transparent}
  .xp-cell:active{background:rgba(255,255,255,.06)}
  .xp-cell::after{content:"";position:absolute;left:16px;right:16px;bottom:0;height:1px;background:rgba(255,255,255,.08)}
  .xp-cell .ic{width:22px;height:22px;flex:0 0 auto;filter:brightness(0) invert(1)}
  .xp-cell .bd{flex:1;min-width:0}
  .xp-cell .tt{font-size:14px;line-height:1.3;color:#F8F8F8}
  .xp-cell .ds{margin-top:4px;font-size:12px;line-height:1.3;color:#A8A8A8}
  .xp-cell .ar{flex:0 0 auto;width:16px;height:16px;margin-right:2px;color:#A8A8A8}
  .xp-btn{display:flex;align-items:center;justify-content:center;gap:6px;width:100%;min-height:44px;padding:8px 20px;border:0;border-radius:12px;font:700 14px/1.6 var(--sys);cursor:pointer;transition:transform .18s var(--spring),opacity .2s}
  .xp-btn:active{transform:scale(.97)}
  .xp-btn.pri{background:#F8F8F8;color:#0A0A0A}
  .xp-btn.alt{background:#1C1C1E;color:#F8F8F8;font-weight:600}
  .xp-btn.pill{border-radius:999px}
  .xp-btn.sm{width:auto;padding:0 16px;font-size:12px}
  .xp-btn:disabled,.xp-btn.dis{background:rgba(255,255,255,.04);color:#9E9E9E;cursor:default;transform:none}
  .xp-btn.busy{opacity:.72;pointer-events:none}
  .xp-foot{position:sticky;bottom:0;z-index:15;padding:12px 16px 46px;background:#000}
  .xp-foot .xp-btn{border-radius:999px}
  .xp-empty{display:flex;flex-direction:column;align-items:center;justify-content:center;padding:24px 16px;text-align:center}
  .xp-empty .gl{width:120px;height:90px;display:grid;place-items:center;color:#C7C7C7;margin-bottom:12px}
  .xp-empty .spin{width:24px;height:24px;margin-bottom:12px;border:2px solid #C7C7C7;border-top-color:transparent;border-radius:50%;animation:spin .8s linear infinite}
  .xp-empty b{font:600 18px/1.3 var(--sys);color:#F8F8F8}
  .xp-empty p{margin:8px 0 0;font-size:14px;line-height:1.6;color:#C7C7C7}
  .xp-empty .ecta{margin-top:12px;padding:0 16px;height:44px;border-radius:999px;border:0;background:#F8F8F8;color:#0A0A0A;font:600 12px var(--sys);cursor:pointer}
  .xp-empty.sm b{font-size:14px}
  .xp-refresh{display:flex;justify-content:center;margin:0 16px 16px}
  .xp-refresh span{padding:4px 12px;border-radius:999px;background:#1C1C1E;color:#C7C7C7;font-size:12px;white-space:nowrap}
  .xp-ierr{display:flex;gap:10px;align-items:flex-start;padding:12px 14px;border-radius:12px;background:rgba(229,72,77,.12);color:#F8F8F8;font-size:14px;line-height:1.4}
  .xp-ierr .tx{flex:1;min-width:0}.xp-ierr .tx span{display:block;margin-top:2px;font-size:12px;color:#C7C7C7}
  .xp-ierr button{flex:0 0 auto;background:none;border:0;color:#F8F8F8;font:600 14px var(--sys);text-decoration:underline;cursor:pointer;padding:0}
  @media (prefers-reduced-motion:reduce){.xp-empty .spin{animation:none}}
  `;
  if (!document.getElementById('xp-member-css')) { const st = document.createElement('style'); st.id = 'xp-member-css'; st.textContent = XP_CSS; document.head.appendChild(st); }
  const XA = 'assets/xcx/member/';
  // the sample avatar stands in for the mini-program's default /images/d_profile.png
  M.xpAvatar = () => (S.profile.avatar === 'assets/avatar.jpg' ? XA + 'd_profile.png' : S.profile.avatar);
  M.xpArrow = '<svg class="ar" viewBox="0 0 24 24" fill="none" aria-hidden="true"><path d="M5 12H19M13 18L19 12L13 6" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>';
  M.xpChev = (cls) => `<svg class="${cls || 'cv'}" viewBox="0 0 24 24" width="16" height="16" fill="none" aria-hidden="true"><path d="M9 6l6 6-6 6" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
  // cy-cell: icon (mono-tinted svg from the mini-program), title, optional description, arrow-right, hairline
  M.xpCell = (o) => `<div class="xp-cell" role="button" tabindex="0" aria-label="${esc(o.title)}${o.desc ? '，' + esc(o.desc) : ''}"${A(o.on)}>${o.icon ? `<img class="ic" src="${XA + o.icon}" alt="">` : ''}<div class="bd"><div class="tt">${esc(o.title)}</div>${o.desc ? `<div class="ds">${esc(o.desc)}</div>` : ''}</div>${o.arrow === false ? '' : M.xpArrow}</div>`;
  // cy-empty (glyph | loading spinner) + title + sub + cta
  const GLYPH = {
    info: '<svg width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"><circle cx="12" cy="12" r="9.5"/><path d="M12 11v5.5M12 7.6v.1"/></svg>',
    wifi: '<svg width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"><path d="M2 8.5a15 15 0 0 1 20 0M5 12a10 10 0 0 1 14 0M8.5 15.5a5 5 0 0 1 7 0"/><circle cx="12" cy="19" r=".8" fill="currentColor"/></svg>',
    lock: '<svg width="32" height="32" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round"><rect x="4.5" y="10.5" width="15" height="10" rx="2"/><path d="M8 10.5V7.5a4 4 0 0 1 8 0v3"/></svg>',
  };
  M.xpEmpty = (o) => `<div class="xp-empty${o.sm ? ' sm' : ''}" role="status">${o.loading ? '<span class="spin" aria-hidden="true"></span>' : o.glyph ? `<span class="gl" aria-hidden="true">${GLYPH[o.glyph] || ''}</span>` : ''}<b>${esc(o.title)}</b>${o.sub ? `<p>${esc(o.sub)}</p>` : ''}${o.cta ? `<button class="ecta"${A(o.on)}>${esc(o.cta)}</button>` : ''}</div>`;
  // cy-inline-error: title + sub + optional action
  M.xpErr = (title, sub, action, on) => `<div class="xp-ierr" role="alert"><div class="tx">${esc(title)}${sub ? `<span>${esc(sub)}</span>` : ''}</div>${action ? `<button${A(on)}>${esc(action)}</button>` : ''}</div>`;

  /* ============ G5 audit · three-step danger confirm (utils/danger-actions.js + components/cy/danger-confirm) ============
     1 confirm card: question title, optional line, consequence list, 取消 / red confirm pill;
     2 the confirm pill spins in place while the request runs;
     3 success → bottom result card (green tick, title, one line) that closes itself;
       failure → 「没能完成」 card with 重试 / 先不弄了, staying on the page. Copy verbatim from danger-actions.js. */
  M.DANGER = {
    'address.delete': { irreversible: true, title: '删除这条参与人信息？', content: '姓名和手机号只用于报名联系与到场核验，删除只影响之后报名时选用。', consequences: ['此操作不可撤销，删除后需要重新填写参与人资料', '已经产生的报名不会因此取消，历史报名记录仍然有效'], confirmText: '删除参与人信息', done: { title: '参与人信息已删除', text: '历史报名记录不受影响。' } },
    'account.logout': { irreversible: false, title: '退出当前账号？', content: '', consequences: ['本机登录态清除，下次进入需要重新登录', '已购通行证、订单和券都保留在账号里，不会丢'], confirmText: '退出登录', done: { title: '已退出', text: '' } },
    'account.deregister.cancel': { irreversible: false, title: '撤销注销申请？', content: '撤销后账号立即恢复正常使用。', consequences: ['账号恢复正常，登录与购买不受影响', '之后需要注销可以再次申请'], confirmText: '撤销申请', done: { title: '已撤销注销申请', text: '账号已恢复正常使用。' } },
    'ai.npc.chatData.delete': { irreversible: true, title: '清除我的对话记录？', content: '会删除你与 AI 向导、店铺形象的全部对话记录，立即生效。', consequences: ['范围是你账号下所有 AI 对话(漫游向导和店铺形象)，不只是当前这一段', '不影响你的漫游足迹、邮票、订单等其他数据', '此操作不可撤销，删除后无法恢复这些对话'], confirmText: '清除对话记录', done: { title: '对话记录已清除', text: 'AI 对话记录已从你的账号删除，当前对话也已清空。' } },
  };
  if (!document.getElementById('g5-danger-css')) { const st = document.createElement('style'); st.id = 'g5-danger-css'; st.textContent = '.g5-cons{list-style:none;margin:-8px 4px 20px;padding:0;text-align:left;display:flex;flex-direction:column;gap:8px}.g5-cons li{position:relative;padding-left:16px;color:var(--ink2);font-size:14px;line-height:1.45}.g5-cons li::before{content:"";position:absolute;left:2px;top:8px;width:6px;height:6px;border-radius:50%;background:currentColor;opacity:.7}.g5-cons li.warn{color:#FF8A80}'; document.head.appendChild(st); }
  // key: a DANGER key; o.run: what happens on success; o.fail: an error line to show once (failure path for review)
  M.danger = (key, o) => {
    const d = M.DANGER[key]; if (!d) return;
    M._dg = Object.assign({ key }, o || {});
    P.openDialog({ title: d.title, msg: d.content || '', danger: d.irreversible !== false, icon: d.irreversible !== false ? 'warn' : '', ok: d.confirmText, then: { mact: 'dangerGo', keep: '' } });
    const dl = document.getElementById('dialog'); if (!dl) return;
    const at = dl.querySelector('p') || dl.querySelector('b');
    if (at) at.insertAdjacentHTML('afterend', `<ul class="g5-cons">${d.consequences.map((t) => `<li${/不可撤销/.test(t) ? ' class="warn"' : ''}>${esc(t)}</li>`).join('')}</ul>`);
  };
  M.act.dangerGo = (el) => {
    const g = M._dg; if (!g) return; const d = M.DANGER[g.key];
    const btn = el.closest('button') || el; if (btn.classList.contains('busy')) return;
    btn.classList.add('busy'); btn.disabled = true; btn.textContent = '处理中…';
    setTimeout(() => {
      P.closeOverlays();
      if (g.fail) {
        const msg = g.fail; g.fail = null;
        if (P.haptic) P.haptic('error');
        setTimeout(() => P.openDialog({ icon: 'error', title: '没能完成', msg, ok: '重试', cancel: '先不弄了', then: { mact: 'dangerGo', keep: '' } }), 260);
        return;
      }
      M._dg = null;
      if (g.run) g.run();
      setTimeout(() => {
        if (P.haptic) P.haptic('success');
        P.openActionSheet({ icon: 'ok', title: d.done.title, msg: d.done.text, items: [] });
        setTimeout(() => { const as = document.getElementById('asheet'); if (as && as.classList.contains('on') && as.textContent.indexOf(d.done.title) > -1) P.closeOverlays(); }, 1800);
      }, 260);
    }, 900);
  };

  /* ============ profile-edit · /pages/gerenziliao/gerenziliao ============
     xcx parity: gerenziliao.wxml — overlay nav (back only), blurred hero + centred 104px avatar with the edit dot under it,
     name, 「更换背景」 pill; three rv-groups (昵称 · 个人介绍 | 手机号 | 探索作品 · 联系二维码 · 路线偏好); save state
     (cy-progress-status / cy-inline-error); cy-footer-bar 保存 (disabled until a nickname exists). Sheets: 个人介绍,
     探索作品, 联系二维码, 昵称 (cy-field + check / suggestions), 路线偏好 (cy-category-sheet). */
  if (!document.getElementById('xp-pe-css')) {
    const st = document.createElement('style'); st.id = 'xp-pe-css';
    st.textContent = `
    .xp-rvbg{position:absolute;left:0;right:0;top:0;height:320px;overflow:hidden;z-index:0;pointer-events:none}
    .xp-rvbg img{width:110%;height:110%;margin:-5%;object-fit:cover;filter:blur(20px);transform:scale(1.06)}
    .xp-rvbg i{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.35) 0%,rgba(0,0,0,.45) 55%,#000 100%)}
    .xp-rvhead{position:relative;z-index:1;display:flex;flex-direction:column;align-items:center;padding-top:0}
    .xp-rvava{position:relative;width:104px;height:104px;border-radius:50%;border:0;padding:0;background:none;cursor:pointer}
    .xp-rvava img{width:104px;height:104px;border-radius:50%;object-fit:cover;display:block;background:#F5D9A8}
    .xp-rvava .ring{position:absolute;inset:-5px;border-radius:50%;border:3px solid #F8F8F8;opacity:0;transition:opacity .2s}
    .xp-rvava.up .ring{opacity:.9;border-right-color:transparent;animation:spin 1s linear infinite}
    .xp-rvedit{margin-top:-22px;z-index:2;width:44px;height:44px;display:flex;align-items:center;justify-content:center;border:0;background:none;padding:0;cursor:pointer}
    .xp-rvedit span{width:28px;height:28px;border-radius:50%;display:flex;align-items:center;justify-content:center;background:#F8F8F8;color:#0A0A0A;border:2px solid #000;box-sizing:border-box}
    .xp-rvname{margin-top:12px;font:700 18px var(--sysd);color:#F8F8F8}
    .xp-rvreview{margin-top:8px;padding:0 16px;text-align:center;font-size:12px;color:#E5484D}
    .xp-rvbgbtn{margin-top:4px;min-height:44px;display:flex;align-items:center;justify-content:center;border:0;background:none;cursor:pointer;padding:0}
    .xp-rvbgbtn span{height:28px;padding:0 12px;border-radius:999px;display:flex;align-items:center;gap:6px;font-size:11px;color:#fff;background:rgba(0,0,0,.38)}
    .xp-rvgroup{position:relative;z-index:1;margin:16px 16px 0;border-radius:16px;background:#0A0A0B;overflow:hidden}
    .xp-rvrow{position:relative;display:flex;align-items:center;gap:8px;min-height:52px;padding:0 12px 0 16px;box-sizing:border-box;cursor:pointer;width:100%;border:0;background:none;color:inherit;font:inherit;text-align:left}
    .xp-rvrow:active{background:rgba(255,255,255,.05)}
    .xp-rvrow+.xp-rvrow::before{content:"";position:absolute;left:16px;right:0;top:0;height:.5px;background:rgba(255,255,255,.16)}
    .xp-rvrow .k{flex:none;font-size:14px;color:#F8F8F8}
    .xp-rvrow .v{flex:1;min-width:0;text-align:right;font-size:14px;color:#C7C7C7;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    .xp-rvrow .v.empty{color:#A8A8A8}
    .xp-rvrow .cv{flex:none;color:#A8A8A8}
    .xp-rvrow.stk{flex-direction:column;align-items:stretch;gap:4px;padding-top:12px;padding-bottom:12px}
    .xp-rvrow .line{display:flex;align-items:center;justify-content:space-between}
    .xp-rvrow .intro{font-size:12px;line-height:1.6;color:#C7C7C7;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:3;overflow:hidden}
    .xp-rvthumbs{flex:1;display:flex;justify-content:flex-end;gap:6px}.xp-rvthumbs img{width:32px;height:32px;border-radius:8px;object-fit:cover}
    .xp-rvchips{flex:1;min-width:0;display:flex;justify-content:flex-end;flex-wrap:wrap;gap:6px}
    .xp-rvchips span{padding:2px 8px;border-radius:999px;background:rgba(255,255,255,.04);font-size:11px;color:#C7C7C7}
    .xp-pesave{position:relative;z-index:1;margin:16px 16px 16px}
    .xp-prog{display:flex;align-items:center;gap:10px;padding:12px 14px;border-radius:12px;background:#1C1C1E;font-size:14px;color:#F8F8F8}
    .xp-prog .tx span{display:block;font-size:12px;color:#C7C7C7;margin-top:2px}
    .xp-prog .sp{width:16px;height:16px;border:2px solid #C7C7C7;border-top-color:transparent;border-radius:50%;animation:spin .8s linear infinite;flex:none}
    .xp-prog .ok{width:18px;height:18px;border-radius:50%;background:#22C55E;color:#000;display:grid;place-items:center;flex:none}
    .xp-ta{display:block;width:100%;height:180px;box-sizing:border-box;margin-top:10px;padding:10px;border:0;border-radius:12px;background:#1C1C1E;color:#F8F8F8;font:14px/1.6 var(--sys);resize:none;outline:none}
    .xp-ta.filled,.xp-in.filled{background:#3B3B3D}
    .xp-count{display:block;text-align:right;margin-top:6px;font-size:11px;color:#A8A8A8;font-variant-numeric:tabular-nums}
    .xp-in{display:block;width:100%;height:48px;box-sizing:border-box;margin-top:10px;padding:0 14px;border:0;border-radius:12px;background:#1C1C1E;color:#F8F8F8;font:14px var(--sys);outline:none}
    .xp-in.err{box-shadow:inset 0 0 0 1px #E5484D}
    .xp-help{margin:6px 2px 0;font-size:12px;color:#A8A8A8}.xp-help.err{color:#E5484D}.xp-help.ok{color:#22C55E}
    .xp-nlink{display:inline-flex;align-items:center;justify-content:center;min-height:44px;min-width:44px;border:0;background:none;color:#F8F8F8;font:14px var(--sys);cursor:pointer;padding:0}
    .xp-nsug{display:flex;flex-direction:column;gap:8px;margin-top:12px}
    .xp-nsug .hd{display:flex;align-items:center;justify-content:space-between;font-size:11px;color:#C7C7C7}
    .xp-nsug .hd .xp-nlink{font-size:12px;margin:-12px 0}
    .xp-nchips{display:flex;flex-wrap:wrap;gap:8px}.xp-nchips button{min-height:44px;padding:0 16px;border-radius:999px;border:0;background:#1C1C1E;color:#F8F8F8;font:14px var(--sys);cursor:pointer}
    .xp-pgrid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px;margin-top:8px}
    .xp-pgrid.one{grid-template-columns:minmax(0,1fr);width:50%;margin-left:auto;margin-right:auto}
    .xp-ptile{position:relative;aspect-ratio:1;border-radius:16px;overflow:hidden}
    .xp-ptile img.p{width:100%;height:100%;object-fit:cover;display:block}
    .xp-ptile .xb{position:absolute;right:6px;top:6px;width:20px;height:20px;border:0;padding:0;background:none;cursor:pointer}
    .xp-ptile .xb img{width:20px;height:20px}
    .xp-padd{aspect-ratio:1;border-radius:16px;border:1px dashed rgba(255,255,255,.16);background:#0A0A0B;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;color:#F8F8F8;font:500 14px var(--sys);cursor:pointer}
    .xp-padd img{width:30px;height:30px}
    .xp-cats{display:flex;flex-wrap:wrap;gap:8px;padding:4px 16px 0}
    .xp-cats button{min-height:36px;padding:0 14px;border-radius:999px;border:1px solid rgba(255,255,255,.16);background:none;color:#C7C7C7;font:14px var(--sys);cursor:pointer}
    .xp-cats button.on{background:#F8F8F8;color:#0A0A0A;border-color:#F8F8F8}
    .xp-sheetfoot{padding:16px 16px 0}
    `;
    document.head.appendChild(st);
  }
  const TAKEN = ['城瘾玩家', '探索者', '城市漫游者', 'admin'];
  const suggest = (base) => { const b = (base || '城瘾玩家').slice(0, 8); return [b + '_沪', b + '2026', '夜行' + b, b + '·漫游'].sort(() => Math.random() - 0.5).slice(0, 3); };
  // the nickname row reads 「未填写」 until the player saves one (the header falls back to 城瘾玩家, as in the shot)
  const nickOf = () => (S.profile.nickSet ? S.profile.name : '');
  const editIc = '<svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M4 20h4L19 9l-4-4L4 16z"/></svg>';
  const imgIc = '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="4" width="18" height="16" rx="2"/><circle cx="9" cy="10" r="1.8"/><path d="m21 16-5-5-9 9"/></svg>';
  P.page({
    id: 'profile-edit', title: '个人资料', area: '我的', route: '/pages/gerenziliao/gerenziliao',
    // gerenziliao.js: loading → load error (data / network) → ready (+ refreshing); save: saving → saved / save error
    // (retryable network vs refused nickname); avatar upload ring + rejected review line; nickname check states.
    states: ['normal', 'editing', 'filled', 'loading', 'error', 'offline', 'refreshing', 'avatar-uploading', 'avatar-rejected', 'submitting', 'success', 'failed', 'save-taken', 'nick-checking', 'nick-error', 'signed-out'],
    refs: { normal: 'A52-gerenziliao-default', editing: 'A53-gerenziliao-editing' },
    nav: { title: '', clear: true },
    large: false,
    sheets: {
      intro: () => `<h4>个人介绍</h4><div class="pad"><textarea class="xp-ta${S.profile.intro ? ' filled' : ''}" id="m-intro" maxlength="140" placeholder="介绍一下你自己" data-mcount="m-intro-c" data-minput="taFill">${esc(S.profile.intro)}</textarea><span class="xp-count" id="m-intro-c">${S.profile.intro.length}/140</span></div><div class="xp-sheetfoot"><button class="xp-btn pri pill" data-mact="saveIntro">完成</button></div>`,
      name: () => `<h4>昵称</h4><div class="pad"><input class="xp-in${nickOf() ? ' filled' : ''}" id="m-name" maxlength="24" value="${esc(nickOf())}" placeholder="请输入昵称" data-minput="nick" autocomplete="off"><div class="xp-help" id="m-name-h"></div><div id="m-name-s"></div></div><div class="xp-sheetfoot"><button class="xp-btn pri pill" id="m-name-ok" data-mact="saveName">完成</button></div>`,
      pics: () => `<h4>探索作品</h4><div class="pad"><div class="xp-pgrid" id="m-pics">${picTiles()}</div></div><div class="xp-sheetfoot"><button class="xp-btn pri pill" data-mact="savePics">完成</button></div>`,
      wechat: () => `<h4>联系二维码</h4><div class="pad"><div class="xp-pgrid one" id="m-wx">${wxTile()}</div></div><div class="xp-sheetfoot"><button class="xp-btn pri pill" data-close data-mact="saveWx">完成</button></div>`,
      // cy-category-sheet type=1 (路线偏好): pick tags, 确定
      prefs: () => `<h4>路线偏好</h4><div class="xp-cats" id="m-prefs">${M.prefOptions.map((t) => `<button class="${S.profile.prefs.includes(t) ? 'on' : ''}" data-mact="pref" data-v="${esc(t)}" aria-pressed="${S.profile.prefs.includes(t)}">${esc(t)}</button>`).join('')}</div><div class="xp-sheetfoot"><button class="xp-btn pri pill" data-mact="savePrefs">确定</button></div>`,
    },
    render: ({ state }) => {
      if (state === 'signed-out') return M.xpEmpty({ glyph: 'lock', title: '登录后查看', sub: '登录后编辑头像、昵称和路线偏好', cta: '登录', on: { push: 'login' } });
      if (state === 'loading') return `<div style="padding:12px 16px 48px">${ui.skeleton('list')}<div class="tiny faint" style="text-align:center;margin-top:12px">正在读取个人资料</div></div>`;
      if (state === 'error') return M.xpEmpty({ glyph: 'info', title: '资料暂时不可用', sub: '请稍后重新加载', cta: '重新加载', on: { state: 'normal' } });
      if (state === 'offline') return M.xpEmpty({ glyph: 'wifi', title: '网络没连上', sub: '检查网络连接后重试', cta: '重新加载', on: { state: 'normal' } });
      const filled = state === 'filled';
      const p = filled ? { name: '夜行城瘾玩家', intro: '喜欢胶片和老街，周末常在苏州河边走。', phone: '13800008001', pics: ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/city-camera.jpg'], wechat: 'assets/member/logo.webp', prefs: ['城市探索', '摄影'] } : Object.assign({}, S.profile, { name: nickOf() });
      const uploading = state === 'avatar-uploading' || S.profile.uploading;
      const canSave = !!p.name && !uploading;
      const review = state === 'avatar-rejected' ? '头像未通过图片安全复核，正在撤下，请换一张' : '';
      const emptyV = '<span class="v empty">未填写</span>';
      const chev = M.xpChev('cv');
      const avaSheet = esc(JSON.stringify({ items: [{ t: '用微信头像', mact: 'wxAvatar' }, { t: '从相册选择', push: 'crop', params: { round: 1, from: 'avatar' } }, { t: '拍照', push: 'crop', params: { round: 1, from: 'avatar' } }] }));
      const saveState = state === 'submitting' ? `<div class="xp-prog" role="status"><span class="sp"></span><div class="tx">正在保存资料<span>请勿离开本页</span></div></div>`
        : state === 'success' ? `<div class="xp-prog" role="status"><span class="ok">${I('check', 12)}</span><div class="tx">资料已保存<span>请勿离开本页</span></div></div>`
        : state === 'failed' ? M.xpErr('资料没有保存', '网络没连上，请检查后重试', '重试保存', { mact: 'saveProfile' })
        : state === 'save-taken' ? M.xpErr('资料没有保存', '昵称已被占用，请换一个') : '';
      return `<div class="xp-body"><div class="xp-rvbg" aria-hidden="true"><img src="${p.hero || S.profile.hero}" alt=""><i></i></div>
        ${state === 'refreshing' ? '<div class="xp-refresh" style="position:relative;z-index:2"><span role="status">正在确认个人资料…</span></div>' : ''}
        <div class="xp-rvhead">
          <button class="xp-rvava${uploading ? ' up' : ''}" aria-label="修改头像" data-asheet='${avaSheet}'><img src="${M.xpAvatar()}" alt=""><span class="ring" aria-hidden="true"></span></button>
          <button class="xp-rvedit" aria-label="修改头像" data-asheet='${avaSheet}'><span>${editIc}</span></button>
          <div class="xp-rvname">${esc(p.name || '城瘾玩家')}</div>
          ${review ? `<div class="xp-rvreview" role="status">${review}</div>` : ''}
          <button class="xp-rvbgbtn" aria-label="更换背景" data-asheet='${esc(JSON.stringify({ items: [{ t: '从相册选择', push: 'crop', params: { from: 'hero' } }, { t: '拍照', push: 'crop', params: { from: 'hero' } }] }))}'><span>${imgIc}更换背景</span></button>
        </div>
        <div class="xp-rvgroup">
          <div class="xp-rvrow" role="button" aria-label="编辑昵称" data-sheet="name"><span class="k">昵称</span>${p.name ? `<span class="v">${esc(p.name)}</span>` : emptyV}${chev}</div>
          ${p.intro ? `<div class="xp-rvrow stk" role="button" aria-label="编辑个人介绍" data-sheet="intro"><div class="line"><span class="k">个人介绍</span>${chev}</div><span class="intro">${esc(p.intro)}</span></div>` : `<div class="xp-rvrow" role="button" aria-label="编辑个人介绍" data-sheet="intro"><span class="k">个人介绍</span>${emptyV}${chev}</div>`}
        </div>
        <div class="xp-rvgroup">
          <button class="xp-rvrow" aria-label="${p.phone ? '更换手机号' : '绑定手机号'}" data-mact="bindPhone"><span class="k">手机号</span>${p.phone ? `<span class="v">${p.phone.replace(/(\d{3})\d{4}(\d{4})/, '$1****$2')}</span>` : '<span class="v empty">未绑定</span>'}<span class="cv" style="display:flex">${editIc.replace(/13/g, '16')}</span></button>
        </div>
        <div class="xp-rvgroup">
          <div class="xp-rvrow" role="button" aria-label="编辑探索作品" data-sheet="pics"><span class="k">探索作品</span>${p.pics.length ? `<span class="xp-rvthumbs">${p.pics.slice(0, 3).map((s) => `<img src="${s}" alt="">`).join('')}</span>` : emptyV}${chev}</div>
          <div class="xp-rvrow" role="button" aria-label="编辑联系二维码" data-sheet="wechat"><span class="k">联系二维码</span>${p.wechat ? `<span class="xp-rvthumbs"><img src="${p.wechat}" alt=""></span>` : emptyV}${chev}</div>
          <div class="xp-rvrow" role="button" aria-label="编辑路线偏好" data-sheet="prefs"><span class="k">路线偏好</span>${p.prefs.length ? `<span class="xp-rvchips">${p.prefs.map((t) => `<span>${esc(t)}</span>`).join('')}</span>` : emptyV}${chev}</div>
        </div>
        <div class="xp-pesave">${saveState}</div></div>
        <div class="xp-foot"><button class="xp-btn pri${state === 'submitting' ? ' busy' : ''}" data-mact="saveProfile" aria-label="${state === 'submitting' ? '正在保存个人资料' : '保存个人资料'}"${canSave && !['submitting', 'success'].includes(state) ? '' : ' disabled'}>${state === 'submitting' ? '保存中…' : '保存'}</button></div>`;
    },
    bind: (root, { state }) => {
      const open = (n, fn) => setTimeout(() => { if (root.isConnected && !root.classList.contains('under')) { P.openSheet(n); if (fn) fn(); } }, 480);
      if (state === 'editing') open('intro');
      if (state === 'refreshing') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1400);
      if (state === 'avatar-uploading') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1600);
      // saveInfo: a refused nickname opens the 昵称 sheet with the reason and suggestions
      if (state === 'save-taken') open('name', () => { const i = document.getElementById('m-name'); if (i) { i.value = '城瘾玩家'; M.inp.nick(i); } });
      if (state === 'nick-checking' || state === 'nick-error') open('name', () => {
        const i = document.getElementById('m-name'); if (i) i.value = '夜行城瘾玩家';
        if (state === 'nick-error') nickError(); else M.act.recheckNick();
      });
    },
  });
  function nickHint(cls, txt) { const h = document.getElementById('m-name-h'); if (h) { h.className = 'xp-help ' + cls; h.textContent = txt; } }
  function nickError() {
    nickHint('', '暂时没查到昵称是否可用，可以重试或直接保存');
    const s2 = document.getElementById('m-name-s'); if (s2) s2.innerHTML = '<div style="display:flex;justify-content:flex-end"><button class="xp-nlink" data-mact="recheckNick">重新检查</button></div>';
  }
  M.act.recheckNick = () => {
    const s2 = document.getElementById('m-name-s'); if (s2) s2.innerHTML = '';
    nickHint('', '正在检查昵称是否可用…');
    setTimeout(() => { if (document.getElementById('m-name-h')) nickHint('ok', '这个昵称可以用'); }, 1000);
  };
  const picPool = ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/city-camera.jpg', 'assets/flavor-tour.jpg', 'assets/treasure-hunter.jpg', 'assets/midlife-day.jpg', 'assets/heat-escape.jpg', 'assets/home-bg.jpg', 'assets/club_apply_hero.jpg'];
  M.tmpPics = null;
  const delBtn = (act, label, i) => `<button class="xb" data-mact="${act}"${i != null ? ` data-i="${i}"` : ''} aria-label="${label}"><img src="${XA}del.png" alt=""></button>`;
  function picTiles() {
    if (!M.tmpPics) M.tmpPics = S.profile.pics.slice();
    return M.tmpPics.map((s, i) => `<div class="xp-ptile"><img class="p" src="${s}" alt="">${delBtn('delPic', '删除这张作品图', i)}</div>`).join('') + (M.tmpPics.length < 9 ? `<button class="xp-padd" data-mact="addPic"><img src="${XA}d_sctb.png" alt="">上传路线照片</button>` : '');
  }
  function wxTile() { return S.profile.wechat ? `<div class="xp-ptile"><img class="p" src="${S.profile.wechat}" alt="" style="object-fit:contain">${delBtn('delWx', '清除微信号')}</div>` : `<button class="xp-padd" data-mact="addWx"><img src="${XA}d_sctb.png" alt="">上传联系二维码</button>`; }
  Object.assign(M.act, {
    saveIntro: () => { const v = document.getElementById('m-intro').value.trim(); S.profile.intro = v; P.closeOverlays(); M.rerender('normal'); },
    saveName: (el) => {
      const i = document.getElementById('m-name'); const v = i.value.trim();
      M.inp.nick(i); if (i.classList.contains('err')) return;
      M.busy(el, 500, () => { S.profile.name = v; S.profile.nickSet = !!v; P.closeOverlays(); M.rerender('normal'); });
    },
    pickNick: (el) => { const i = document.getElementById('m-name'); i.value = el.dataset.v; M.inp.nick(i); },
    moreNick: () => { const i = document.getElementById('m-name'); M.inp.nick(i, true); },
    delPic: (el) => { M.tmpPics.splice(+el.dataset.i, 1); document.getElementById('m-pics').innerHTML = picTiles(); },
    addPic: () => { M.tmpPics.push(picPool[M.tmpPics.length % picPool.length]); document.getElementById('m-pics').innerHTML = picTiles(); },
    savePics: () => { S.profile.pics = M.tmpPics.slice(); M.tmpPics = null; P.closeOverlays(); M.rerender('normal'); },
    delWx: () => { S.profile.wechat = ''; document.getElementById('m-wx').innerHTML = wxTile(); },
    addWx: () => { S.profile.wechat = 'assets/member/logo.webp'; document.getElementById('m-wx').innerHTML = wxTile(); },
    saveWx: () => setTimeout(() => M.rerender('normal'), 320),
    pref: (el) => { el.classList.toggle('on'); el.setAttribute('aria-pressed', String(el.classList.contains('on'))); },
    savePrefs: () => { S.profile.prefs = [...document.querySelectorAll('#m-prefs button.on')].map((b) => b.dataset.v); P.closeOverlays(); M.rerender('normal'); },
    // open-type="chooseAvatar": 用微信头像 / 相册 / 拍照 → crop → upload (ring) → review
    wxAvatar: () => { P.closeOverlays(); S.profile.uploading = true; M.rerender('normal'); setTimeout(() => { S.profile.uploading = false; S.profile.avatar = M.img('memoji-2.webp'); M.rerender('normal'); }, 1300); },
    // open-type="getPhoneNumber": WeChat's own phone-number authorisation sheet, then /api/getwxbindphone
    bindPhone: () => P.openDialog({ title: '申请获取并验证你的手机号', msg: '城瘾 申请使用你微信绑定的手机号 138****8001', ok: '允许', cancel: '不允许', then: { mact: 'bindPhoneOk' } }),
    bindPhoneOk: () => { S.profile.phone = '13800008001'; setTimeout(() => M.rerender(), 60); },
    saveProfile: (el) => { if (el && el.disabled) return; P.nav.setState('submitting'); setTimeout(() => { if (M.curState() === 'submitting') { P.nav.setState('success'); P.toast('资料已保存'); } }, 1300); },
  });
  M.inp.taFill = (el) => el.classList.toggle('filled', !!el.value);
  M.inp.nick = (el, more) => {
    const v = el.value.trim(); const s = document.getElementById('m-name-s'); const ok = document.getElementById('m-name-ok');
    if (!document.getElementById('m-name-h')) return;
    el.classList.toggle('filled', !!el.value);
    let cls = '', txt = '', sug = '';
    if (!v) { cls = ''; txt = ''; }
    else if (Array.from(v).length < 2) { cls = 'err'; txt = '昵称至少 2 个字'; }
    else if (/[<>{}\\@!?]/.test(v)) { cls = 'err'; txt = '昵称只能用文字、数字和 _ # - . · 空格'; }
    else if (TAKEN.includes(v) && v !== nickOf()) { cls = 'err'; txt = '这个昵称已被占用，换一个试试'; sug = suggest(v); }
    else if (v !== nickOf()) { cls = 'ok'; txt = '这个昵称可以用'; }
    if (more) sug = suggest(v);
    nickHint(cls, txt); el.classList.toggle('err', cls === 'err');
    s.innerHTML = sug ? `<div class="xp-nsug"><div class="hd"><span>可以用这些昵称</span><button class="xp-nlink" data-mact="moreNick" aria-label="换一批推荐昵称">换一批</button></div><div class="xp-nchips">${sug.map((t) => `<button data-mact="pickNick" data-v="${esc(t)}" aria-label="使用昵称 ${esc(t)}">${esc(t)}</button>`).join('')}</div></div>` : '';
    if (ok) ok.disabled = false;
  };

  /* ============ crop · /pages/crop/index ============
     xcx parity: crop/index.wxml — centred title bar (裁剪, or 裁剪 i/n for a queue), stage (whole photo, frame with the
     outside darkened, round for avatars / rule-of-thirds grid otherwise) and a 56px bottom bar of small pills
     取消 · 还原 · 选取. No-source / read-error / waiting stages; export error inline (使用原图). */
  if (!document.getElementById('xp-crop-css')) {
    const st = document.createElement('style'); st.id = 'xp-crop-css';
    st.textContent = `
    .xp-crop{position:absolute;inset:0;display:flex;flex-direction:column;background:#000}
    .xp-crop .nv{flex:none;background:#1C1C1E;padding-top:54px}
    .xp-crop .nv b{display:flex;align-items:center;justify-content:center;height:44px;font:600 16px var(--sysd);color:#F8F8F8}
    .xp-crop .stage{position:relative;flex:1;min-height:0;display:flex;align-items:center;justify-content:center;overflow:hidden;background:#000;touch-action:none;cursor:grab}
    .xp-crop .stage.empty{display:block;background:#1C1C1E;padding:32px 16px;cursor:default}
    .xp-crop .stage.wait{display:flex;cursor:default}
    .xp-crop .frame{position:relative;width:300px;height:300px;pointer-events:none}
    .xp-crop .frame.wide{height:169px}
    .xp-crop .frame img{position:absolute;left:50%;top:50%;width:440px;max-width:none;transform-origin:center;user-select:none;-webkit-user-drag:none}
    .xp-crop .stage.settle img{transition:transform .3s var(--spring)}
    .xp-crop .mask{position:absolute;inset:0;border:1px solid rgba(255,255,255,.72);box-shadow:0 0 0 2000px rgba(0,0,0,.6);z-index:1}
    .xp-crop .frame.round .mask{border-radius:50%}
    .xp-crop .grid{position:absolute;inset:0;z-index:1;background:linear-gradient(90deg,transparent calc(33.33% - 1px),rgba(255,255,255,.5) 33.33%,transparent calc(33.33% + 1px),transparent calc(66.66% - 1px),rgba(255,255,255,.5) 66.66%,transparent calc(66.66% + 1px)),linear-gradient(180deg,transparent calc(33.33% - 1px),rgba(255,255,255,.5) 33.33%,transparent calc(33.33% + 1px),transparent calc(66.66% - 1px),rgba(255,255,255,.5) 66.66%,transparent calc(66.66% + 1px))}
    .xp-crop .xerr{position:absolute;left:16px;right:16px;bottom:16px;z-index:2}
    .xp-crop .bar{flex:none;display:flex;align-items:center;justify-content:space-between;gap:8px;height:56px;padding:0 16px 34px;box-sizing:content-box;background:#000;border-top:.5px solid rgba(255,255,255,.16)}
    .xp-crop .bar.missing{justify-content:center}
    .xp-crop .bar button{min-height:44px;display:flex;align-items:center;border:0;background:none;padding:0;cursor:pointer}
    .xp-crop .bar button span{display:flex;align-items:center;height:32px;padding:0 16px;border-radius:999px;font:600 12px var(--sys);background:#0A0A0B;color:#F8F8F8}
    .xp-crop .bar button.ok span,.xp-crop .bar.missing button span{background:#F8F8F8;color:#0A0A0A}
    .xp-crop .bar.missing button{flex:1}.xp-crop .bar.missing button span{flex:1;justify-content:center}
    .xp-crop .bar button.busy span{color:rgba(10,10,10,.4)}
    .xp-crop .bar button:active{opacity:.78}
    `;
    document.head.appendChild(st);
  }
  P.page({
    id: 'crop', title: '裁剪', area: '我的', route: '/pages/crop/index',
    // crop/index.js sourceState: missing | error | waiting | ready; ready + busy (导出中) / exportError; queue title 裁剪 i/n
    states: ['normal', 'queue', 'missing-param', 'loading', 'error', 'submitting', 'failed'],
    refs: { 'missing-param': 'A54-crop-nosource' },
    nav: false,
    render: ({ state, params }) => {
      const round = !!params.round;
      const title = state === 'queue' ? '裁剪 2/3' : '裁剪';
      if (state === 'queue') state = 'normal';
      const src = params.from === 'hero' ? 'assets/home-bg.jpg' : 'assets/avatar.jpg';
      let stage;
      if (state === 'missing-param') stage = `<div class="stage empty">${M.xpEmpty({ glyph: 'info', title: '没有可裁剪的图片' })}</div>`;
      else if (state === 'error') stage = `<div class="stage empty">${M.xpEmpty({ glyph: 'info', title: '图片没能打开', sub: '这张图片暂时无法读取，请重试', cta: '重试', on: { state: 'normal' } })}</div>`;
      else if (state === 'loading') stage = `<div class="stage wait" aria-label="正在准备要裁剪的图片">${M.xpEmpty({ loading: true, title: '正在准备图片' })}</div>`;
      else stage = `<div class="stage" data-crop><div class="frame${round ? ' round' : params.from === 'hero' ? ' wide' : ''}"><img src="${src}" alt="" draggable="false"><span class="mask"></span>${round ? '' : '<span class="grid"></span>'}</div>${state === 'failed' ? `<div class="xerr">${M.xpErr('裁剪没有完成', '裁剪结果没有生成，请重试或使用原图', '使用原图', { mact: 'cropDone', orig: '1' })}</div>` : ''}</div>`;
      const ready = ['normal', 'submitting', 'failed'].includes(state);
      const bar = state === 'missing-param' ? `<div class="bar missing"><button data-back aria-label="返回上一页"><span>返回上一页</span></button></div>`
        : `<div class="bar"><button data-back aria-label="取消"><span>取消</span></button>${ready ? `<button data-mact="cropReset" aria-label="还原"><span>还原</span></button><button class="ok${state === 'submitting' ? ' busy' : ''}" data-mact="cropDone" aria-label="${state === 'submitting' ? '处理中' : state === 'failed' ? '重试裁剪' : '选取'}"><span>${state === 'submitting' ? '处理中' : state === 'failed' ? '重试裁剪' : '选取'}</span></button>` : state === 'error' ? `<button class="ok" data-mact="cropDone" data-orig="1" aria-label="使用未经裁剪的原图"><span>使用原图</span></button>` : ''}</div>`;
      return `<div class="xp-crop"><div class="nv"><b>${title}</b></div>${stage}${bar}</div>`;
    },
    bind: (root, { state }) => {
      const st = root.querySelector('[data-crop]'); if (!st) return;
      const im = st.querySelector('img');
      const pose = (M.crop = { x: 0, y: 0, s: 1 });
      const apply = () => { im.style.transform = `translate(calc(-50% + ${pose.x}px), calc(-50% + ${pose.y}px)) scale(${pose.s})`; };
      M.cropApply = apply; apply();
      let drag = null;
      st.addEventListener('pointerdown', (e) => { if (e.target.closest('button')) return; drag = { x: e.clientX - pose.x, y: e.clientY - pose.y }; st.classList.remove('settle'); st.setPointerCapture(e.pointerId); });
      st.addEventListener('pointermove', (e) => { if (!drag) return; pose.x = e.clientX - drag.x; pose.y = e.clientY - drag.y; apply(); });
      const end = () => { if (!drag) return; drag = null; const lim = 70 * pose.s; st.classList.add('settle'); pose.x = Math.max(-lim, Math.min(lim, pose.x)); pose.y = Math.max(-lim, Math.min(lim, pose.y)); apply(); };
      st.addEventListener('pointerup', end); st.addEventListener('pointercancel', end);
      st.addEventListener('wheel', (e) => { e.preventDefault(); pose.s = Math.max(1, Math.min(3, pose.s - e.deltaY * 0.002)); apply(); }, { passive: false });
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) M.act.cropDone(null, null, true); }, 1000);
    },
  });
  Object.assign(M.act, {
    cropReset: () => { if (!M.crop) return; const st = document.querySelector('.screen:last-child [data-crop]'); if (st) st.classList.add('settle'); Object.assign(M.crop, { x: 0, y: 0, s: 1 }); M.cropApply(); },
    cropDone: (el, e, auto) => {
      const finish = () => { const hero = !!document.querySelector('.screen:last-child .xp-crop .frame.wide'); P.nav.pop(); if (hero) { S.profile.hero = 'assets/home-bg.jpg'; } else { S.profile.avatar = M.img('memoji-1.webp'); } setTimeout(() => { M.rerender(); if (hero) P.toast('背景已更新'); }, 430); };
      if (auto || (el && el.dataset.orig)) return finish();
      P.nav.setState('submitting');
    },
  });

  /* ============ user-profile · /pages/userinfo/userinfo ============
     xcx parity: userinfo.wxml → cy-profile viewer="other" (subpackageMember/components/cy/profile). Nav: back · 主页.
     Fixed blurred cover (mer1.jpg) fading to black; id card (66px ringed avatar + dot, name, Lv line, 📍城市; 关注 | 粉丝);
     actions 关注 (white) + ··· (member-more-menu: 分享主页 / 举报); cy-tabs fill 帖文 · 成就 · 关于.
     Public 成就 = three tiles 发布内容 / 获赞 / 粉丝; 关于 = 个人介绍 card (+ 兴趣标签 / 探索作品 when present).
     No 1v1 发消息 on another player's profile (removed in the mini-program for WeChat review). Missing userId →
     cy-nav-bar + 个人主页 title + cy-empty missing-param 「返回」. */
  if (!document.getElementById('xp-up-css')) {
    const st = document.createElement('style'); st.id = 'xp-up-css';
    st.textContent = `
    .xp-pfbg{position:absolute;left:0;right:0;top:0;height:450px;overflow:hidden;z-index:0;pointer-events:none}
    .xp-pfbg img{width:110%;height:110%;margin:-5%;object-fit:cover;filter:blur(5px);opacity:.92;transform:scale(1.02)}
    .xp-pfbg i{position:absolute;inset:0;background:linear-gradient(180deg,rgba(2,1,4,0) 0%,rgba(2,1,4,0) 56%,rgba(2,1,4,.10) 66%,rgba(2,1,4,.26) 75%,rgba(2,1,4,.46) 82%,rgba(2,1,4,.66) 88%,rgba(2,1,4,.84) 93%,rgba(2,1,4,.95) 97%,#000 100%)}
    .xp-pf{position:relative;z-index:1;padding:0 16px 90px}
    .xp-pf .idc{padding-top:4px;margin-bottom:16px}
    .xp-pf .gm{display:flex;gap:12px;padding:10px 4px 14px;align-items:flex-start}
    .xp-pf .avw{position:relative;flex:none}
    .xp-pf .ring{width:66px;height:66px;border-radius:50%;padding:2px;box-sizing:border-box;background:linear-gradient(135deg,#F8F8F8,rgba(255,255,255,.16))}
    .xp-pf .ring img{width:100%;height:100%;border-radius:50%;border:1.5px solid #000;box-sizing:border-box;display:block;object-fit:cover;background:#141416}
    .xp-pf .dot{position:absolute;right:3px;bottom:3px;width:11px;height:11px;border-radius:50%;background:#F8F8F8;border:2px solid #000}
    .xp-pf .mn{flex:1;min-width:0}
    .xp-pf .nm{font:700 18px/1.2 var(--sysd);color:#F8F8F8}
    .xp-pf .lv{margin-top:4px;font:600 12px var(--sys);color:#C7C7C7}
    .xp-pf .meta{margin-top:5px;display:flex;gap:8px;font-size:11px;color:#F8F8F8}
    .xp-pf .meta span{display:inline-flex;align-items:center;gap:4px}
    .xp-pf .st{display:flex;align-items:center;padding:12px 0}
    .xp-pf .st div{flex:1;display:flex;flex-direction:column;align-items:center;gap:4px;cursor:pointer}
    .xp-pf .st b{font:700 18px var(--sysd);color:#F8F8F8;font-variant-numeric:tabular-nums}
    .xp-pf .st span{font-size:11px;color:#F8F8F8}
    .xp-pf .st i{width:0;height:26px;border-left:1px solid #A8A8A8;flex:none}
    .xp-pf .acts{display:flex;gap:8px;margin:6px 0 10px}
    .xp-pf .acts button{height:44px;border-radius:16px;border:0;font:700 14px var(--sys);display:flex;align-items:center;justify-content:center;gap:4px;cursor:pointer;transition:transform .2s var(--spring),background .25s,color .25s}
    .xp-pf .acts button:active{opacity:.88}
    .xp-pf .acts .fo{flex:1;background:#F8F8F8;color:#000}
    .xp-pf .acts .fo.on{background:#141416;color:#C7C7C7}
    .xp-pf .acts .fo.busy{opacity:.72;transform:scale(.985)}
    .xp-pf .acts .mo{width:44px;flex:none;background:rgba(255,255,255,.8);color:#000}
    .xp-pf .cyt-fill{border-bottom:0;margin-bottom:16px}
    .xp-pf .cyt-fill button{color:rgba(255,255,255,.82);text-shadow:0 1px 6px rgba(0,0,0,.75)}
    .xp-pf .cyt-fill button.sel{color:#F8F8F8}
    .xp-pf .pub{display:flex;gap:8px;padding:12px 0}
    .xp-pf .pub div{flex:1;min-height:80px;border-radius:16px;background:#141416;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px}
    .xp-pf .pub b{font:700 18px var(--sysd);color:#F8F8F8}.xp-pf .pub span{font-size:11px;color:#C7C7C7}
    .xp-pf .sect{font:700 18px var(--sysd);color:#F8F8F8;margin:14px 0 8px}.xp-pf .sect.flush{margin-top:0}
    .xp-pf .icard{background:#141416;border:.5px solid rgba(255,255,255,.08);border-radius:12px;padding:12px 14px;font-size:14px;line-height:1.55;color:#C7C7C7;margin-bottom:4px}
    .xp-pf .tags{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:8px}
    .xp-pf .tags span{font-size:12px;padding:4px 9px;border-radius:999px;background:#0A0A0B;border:1px solid rgba(255,255,255,.08);color:#C7C7C7}
    .xp-pf .works{display:flex;flex-wrap:wrap;gap:8px;margin-bottom:8px}
    .xp-pf .works img{width:75px;height:75px;border-radius:8px;object-fit:cover;background:#141416;cursor:zoom-in}
    .xp-pf .post{display:flex;gap:10px;padding:12px 0;border-bottom:.5px solid rgba(255,255,255,.08);cursor:pointer}
    .xp-pf .post>img{width:36px;height:36px;border-radius:50%;object-fit:cover;flex:none}
    .xp-pf .post .mn b{font-size:14px;color:#F8F8F8}.xp-pf .post .mn small{margin-left:6px;font-size:12px;color:#A8A8A8}
    .xp-pf .post p{margin:4px 0 8px;font-size:14px;line-height:1.5;color:#F8F8F8}
    .xp-pf .post .ph{height:180px;border-radius:12px;background:center/cover #141416}
    .xp-upmiss{display:flex;flex-direction:column;min-height:calc(100% - 160px);padding:0 16px}
    `;
    document.head.appendChild(st);
  }
  const pin = '<svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M3 11 21 3l-8 18-2-8z"/></svg>';
  const moreIc = '<svg width="16" height="16" viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="2"/><circle cx="12" cy="12" r="2"/><circle cx="19" cy="12" r="2"/></svg>';
  P.page({
    id: 'user-profile', title: '主页', area: '我的', route: '/pages/userinfo/userinfo',
    // cy-profile (viewer=other): loading placeholder (cy-profile-loading), posts empty / list / load error,
    // follow submitting → 已关注; userinfo.js missingUser → missing-param.
    states: ['normal', 'posts', 'about', 'achievements', 'followed', 'loading', 'error', 'missing-param'],
    refs: { normal: 'A42-userinfo-other' },
    large: false,
    nav: ({ state }) => (state === 'missing-param' ? { title: '' } : { title: '主页' }),
    sheets: {
      // member-more-menu (cy-scene-sheet): 分享主页 · 举报 — 「屏蔽」 is not offered (no write path yet)
      more: () => `<h4>更多</h4>${M.xpCell({ title: '分享主页', arrow: false, on: { sheet: 'share' } })}${M.xpCell({ title: '举报', arrow: false, on: { push: 'report', params: { target: '用户' } } })}<div style="height:8px"></div>`,
    },
    render: ({ state, params }) => {
      if (state === 'missing-param') return `<div class="lt xp-lt">个人主页</div><div class="xp-upmiss">${M.xpEmpty({ glyph: 'info', title: '链接已失效', cta: '返回', on: { back: '' } })}</div>`;
      const bg = `<div class="xp-pfbg" aria-hidden="true"><img src="${XA}profile-hero.jpg" alt=""><i></i></div>`;
      if (state === 'loading') return `${bg}<div class="xp-pf">${ui.skeleton('profile')}</div>`;
      const u = M.people.find((p) => p.id === params.id) || { id: 'u0', name: '探索者', a: XA + 'd_profile.png' };
      const busyFollow = state === 'followed' ? 1 : 0;
      const on = !!S.following[u.id] || !!busyFollow;
      const tab = state === 'about' ? 2 : state === 'achievements' ? 1 : 0;
      const hasPosts = state === 'posts';
      const posts = state === 'error' ? M.xpEmpty({ glyph: 'info', title: '帖文加载失败', cta: '重试', on: { state: 'normal' } })
        : hasPosts ? P.data.posts.map((p) => `<div class="post" data-push="post-detail" data-params='{"id":"${p.id}"}'><img src="${u.a}" alt=""><div class="mn" style="flex:1;min-width:0"><b>${esc(u.name)}</b><small>${esc(p.when)}</small><p>${esc(p.text)}</p>${p.img ? `<div class="ph" style="background-image:url(${p.img})"></div>` : ''}</div></div>`).join('')
        : M.xpEmpty({ title: '还没有帖文', sm: true });
      const intro = params.id ? '喜欢胶片和老街的人。' : '';
      return `${bg}<div class="xp-pf">
        <div class="idc">
          <div class="gm"><div class="avw"><div class="ring"><img src="${u.a}" alt=""></div><span class="dot" aria-hidden="true"></span></div>
            <div class="mn"><div class="nm">${esc(u.name)}</div><div class="lv">Lv.1 城市探索者</div><div class="meta"><span>${pin}上海</span></div></div></div>
          <div class="st"><div data-push="follow-list"${A({ params: { who: u.name } })}><b>${params.id ? 86 : 0}</b><span>关注</span></div><i></i><div data-push="follow-list"${A({ params: { who: u.name, tab: 1 } })}><b>${(params.id ? 212 : 0) + (on ? 1 : 0)}</b><span>粉丝</span></div></div>
        </div>
        <div class="acts"><button class="fo${on ? ' on' : ''}" data-mact="followBig" data-id="${u.id}" aria-label="${on ? '已关注' : '关注'}">${on ? I('check', 16) : ''}<span>${on ? '已关注' : '关注'}</span></button><button class="mo" data-sheet="more" aria-label="打开更多操作">${moreIc}</button></div>
        ${ui.seg(['帖文', '成就', '关于'], tab, 'ups')}
        ${ui.pane('ups', 0, posts, tab)}
        ${ui.pane('ups', 1, `<div class="pub"><div><b>0</b><span>发布内容</span></div><div><b>0</b><span>获赞</span></div><div><b>${on ? 1 : 0}</b><span>粉丝</span></div></div>`, tab)}
        ${ui.pane('ups', 2, `<div class="sect flush">个人介绍</div><div class="icard">${esc(intro || '还没有个人介绍')}</div>${params.id ? `<div class="sect">兴趣标签</div><div class="tags"><span>摄影</span><span>夜游</span></div><div class="sect">探索作品</div><div class="works">${['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/city-camera.jpg'].map((s) => `<img src="${s}" alt="查看大图" data-toast="查看大图">`).join('')}</div>` : ''}`, tab)}
      </div>`;
    },
  });
  M.act.followBig = (el) => {
    const id = el.dataset.id; if (el.classList.contains('busy')) return;
    el.classList.add('busy'); el.querySelector('span').textContent = '处理中…';
    setTimeout(() => { S.following[id] = !(S.following[id] || el.classList.contains('on')); M.rerender(M.curState() === 'followed' ? 'normal' : undefined); }, 600);
  };

  /* ============ follow-list (app-only: 关注 / 粉丝) ============ */
  P.page({
    id: 'follow-list', title: '关注与粉丝', area: '我的', route: null,
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    nav: ({ params }) => ({ title: params.who || S.profile.name }),
    render: ({ state, params }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看关注和粉丝' });
      const tab = +params.tab || 0;
      const list = (fans) => {
        if (state === 'loading') return ui.skeleton('list');
        if (state === 'error') return ui.error({ title: '列表加载失败' });
        if (state === 'empty') return ui.empty({ icon: 'people', title: fans ? '还没有粉丝' : '还没有关注任何人', detail: fans ? '多发帖文、参加活动，让更多人认识你' : '去俱乐部和广场找找有趣的人', action: { label: '去发现', on: { tab: 'clubs' } } });
        return M.people.map((u) => {
          const on = fans ? !!S.following[u.id] || u.mutual : S.following[u.id] !== false;
          return `<div class="member-urow" data-mact="openUser" data-id="${u.id}" data-name="${esc(u.name)}"><img src="${u.a}" alt=""><div class="tx"><div><b>${esc(u.name)}</b><span>${esc(u.sub)}</span></div><button class="member-fbtn${on ? ' on' : ''}" data-mact="followRow" data-id="${u.id}" data-fans="${fans ? 1 : 0}">${on ? (fans ? '互相关注' : '已关注') : (fans ? '回关' : '关注')}</button></div></div>`;
        }).join('');
      };
      return `${ui.seg(['关注 ' + M.profileStats.following, '粉丝 ' + M.profileStats.fans], tab, 'fl')}<div style="height:10px"></div><div class="searchf" style="margin-bottom:8px">${I('search', 16)}<input placeholder="搜索" aria-label="搜索关注与粉丝" data-minput="followFilter"></div>${ui.pane('fl', 0, list(false), tab)}${ui.pane('fl', 1, list(true), tab)}`;
    },
  });
  M.act.followRow = (el, e) => {
    const id = el.dataset.id; const fans = el.dataset.fans === '1'; const on = el.classList.contains('on');
    const go = () => M.busy(el, 500, () => { el.classList.toggle('on', !on); el.textContent = !on ? (fans ? '互相关注' : '已关注') : (fans ? '回关' : '关注'); S.following[id] = !on; P.toast(!on ? '已关注' : '已取消关注'); });
    if (on) P.openActionSheet({ title: '不再关注？', items: [{ t: '取消关注', destructive: true, mact: 'unfollowConfirm' }] }); else go();
    M.pendingUnfollow = go;
  };
  M.act.unfollowConfirm = () => { P.closeOverlays(); if (M.pendingUnfollow) M.pendingUnfollow(); };
  M.inp.followFilter = (el) => { const q = el.value.trim(); el.closest('.screen').querySelectorAll('.member-urow').forEach((r) => { r.hidden = q && r.dataset.name.indexOf(q) < 0; }); };
  M.act.openUser = (el) => P.nav.push('user-profile', { id: el.dataset.id });

  /* ============ address-list · /pages/address/address ============
     xcx parity: address.wxml — cy-nav-bar + cy-page-title 参与人信息; rows (姓名 · 手机号 bold, underlined 编辑,
     d_close ×) with a hairline under each; cy-empty / cy-error; cy-footer-bar 新增参与人信息. Tapping a row hands
     it back to the opener (报名页) and returns. Delete goes through the three-step danger confirm. */
  if (!document.getElementById('xp-addr-css')) {
    const st = document.createElement('style'); st.id = 'xp-addr-css';
    st.textContent = `
    .xp-dz{margin:0 16px;display:flex;flex-direction:column}.xp-dz.xp-body2{min-height:calc(100% - 252px)}
    .xp-dzli{display:flex;align-items:flex-start;gap:8px;border-bottom:.5px solid rgba(255,255,255,.16);margin-top:12px;padding-bottom:8px;cursor:pointer;transition:opacity .3s,transform .3s}
    .xp-dzli:active{opacity:.92;transform:scale(.99)}
    .xp-dzli.leaving{opacity:0;transform:translateX(-24px)}
    .xp-dzli .l{flex:1;min-width:0;padding-top:4px}
    .xp-dzli .l div{margin-bottom:6px;overflow:hidden}
    .xp-dzli .l span{font:700 14px var(--sys);color:#C7C7C7;margin-right:16px}
    .xp-dzli .ed,.xp-dzli .xb{width:44px;height:44px;flex:none;display:flex;align-items:center;justify-content:center;border:0;background:none;padding:0;cursor:pointer}
    .xp-dzli .ed{font:12px var(--sys);color:#C7C7C7;text-decoration:underline}
    .xp-dzli .xb img{width:24px;height:24px}
    .xp-dz .xp-empty{flex:1}
    `;
    document.head.appendChild(st);
  }
  P.page({
    id: 'address-list', title: '参与人信息', area: '我的', route: '/pages/address/address',
    // address.js loadState: loading | ready (list / empty) | error (cy-error 重试); refreshing over a snapshot;
    // delete: danger confirm → busy → done card | 「没能完成」 (delete-failed)
    states: ['normal', 'loading', 'empty', 'error', 'refreshing', 'delete-failed', 'signed-out'],
    refs: { normal: 'A60-address-list' },
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt xp-lt">参与人信息</div>';
      if (state === 'signed-out') return head + `<div class="xp-dz">${M.xpEmpty({ glyph: 'lock', title: '登录后查看', cta: '登录', on: { push: 'login' } })}</div>`;
      if (state === 'loading') return head + `<div class="xp-dz">${ui.skeleton('list')}</div>`;
      if (state === 'error') return head + `<div class="xp-dz">${M.xpEmpty({ glyph: 'wifi', title: '网络异常，请重试', cta: '重试', on: { state: 'normal' } })}</div>`;
      const list = state === 'empty' ? [] : S.addresses;
      const rows = list.map((a) => `<div class="xp-dzli" role="button" data-mact="pickAddr" data-id="${a.id}"><div class="l"><div><span>${esc(a.name)}</span><span>${esc(a.phone)}</span></div></div><button class="ed" aria-label="编辑${esc(a.name)}" data-push="address-edit"${A({ params: { id: a.id } })}>编辑</button><button class="xb" aria-label="删除${esc(a.name)}" data-mact="askDelAddr" data-id="${a.id}"${state === 'delete-failed' ? ' data-fail="网络错误，请重试"' : ''}><img src="${XA}d_close.png" alt=""></button></div>`).join('');
      return `${head}${state === 'refreshing' ? '<div class="xp-refresh"><span role="status">正在更新参与人信息…</span></div>' : ''}<div class="xp-dz xp-body2">${list.length ? rows : M.xpEmpty({ title: '还没有参与人信息' })}</div><div class="xp-foot"><button class="xp-btn pri" data-push="address-edit">新增参与人信息</button></div>`;
    },
    bind: (root, { state }) => { if (state === 'refreshing') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200); },
  });
  Object.assign(M.act, {
    // address.js selectAddress: emit addressSelected to the opener, then navigateBack
    pickAddr: (el, e) => { if (e.target.closest('button')) return; P.nav.pop(); },
    askDelAddr: (el) => { const id = el.dataset.id; M.danger('address.delete', { fail: el.dataset.fail || null, run: () => M.act.delAddr({ dataset: { id } }) }); },
    delAddr: (el) => { const id = el.dataset.id; const row = document.querySelector(`.screen:last-child [data-mact="pickAddr"][data-id="${id}"]`); if (row) row.classList.add('leaving'); setTimeout(() => { S.addresses = S.addresses.filter((a) => a.id !== id); M.rerender(); }, 300); },
  });

  /* ============ address-edit · /pages/addressinfo/addressinfo ============ */
  P.page({
    id: 'address-edit', title: '参与人信息', area: '我的', route: '/pages/addressinfo/addressinfo',
    states: ['normal', 'edit', 'invalid', 'loading', 'error', 'offline', 'submitting', 'success', 'failed', 'missing-param', 'signed-out', 'bound-phone'],
    nav: ({ params, state }) => ({ title: '', right: (params.id || state === 'edit') && !['missing-param', 'signed-out'].includes(state) ? [{ icon: 'trash', label: '删除', on: { dialog: { title: '删除参与人信息？', danger: true, ok: '删除', then: { mact: 'delAddrEdit', id: params.id || 'a1' } } } }] : [] }),
    render: ({ state, params }) => {
      const head = `<div class="lt">${params.id || state === 'edit' ? '编辑参与人' : '新增参与人'}</div>`;
      if (state === 'loading') return head + `<div class="pad gap12">${'<div class="sk" style="height:76px"></div>'.repeat(2)}</div>`;
      if (state === 'error') return head + ui.error({ title: '参与人信息暂时不可用', detail: '返回内容不完整，请重新加载', label: '重新加载' });
      if (state === 'offline') return head + ui.error({ icon: 'wifioff', title: '网络没连上', detail: ' ', label: '重新加载' });
      /* State gaps (account area): the participant was deleted on another device or the link is stale;
         the session expired while checkout sent the player here. */
      if (state === 'missing-param') return head + ui.empty({ icon: 'search', title: '这位参与人已不存在', detail: '可能已在其他设备删除，可以重新新增', action: { label: '返回参与人列表', on: { back: '' } } });
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看', detail: '登录后管理常用参与人信息' });
      const a = (params.id || state === 'edit') ? (S.addresses.find((x) => x.id === (params.id || 'a1')) || { name: '', phone: '' }) : { name: '', phone: '' };
      const inv = state === 'invalid';
      const name = inv ? '' : a.name, phone = inv ? '1380000' : a.phone;
      // addressinfo.wxml: once the account has a bound WeChat phone, the phone row is read-only and shows that number
      const bound = state === 'bound-phone';
      const status = state === 'submitting' ? `<div class="banner info"><span class="member-spin" style="width:16px;height:16px;border-width:2px"></span>正在保存参与人信息 · 请勿离开本页</div>`
        : state === 'success' ? `<div class="banner" style="background:rgba(48,209,88,.14);color:#5BE584">${I('check', 16)}参与人信息已保存</div>`
        : state === 'failed' ? `<div class="banner err">${I('warn', 16)}<span>参与人信息没有保存<br><span class="tiny" style="opacity:.8">网络没连上，请检查后重试</span></span> <button class="link" data-mact="saveAddr" style="margin-left:auto">重试保存</button></div>` : '';
      return `${head}<div class="field${inv ? ' err' : ''}"><label>姓名 <span style="color:var(--red)">*</span></label><input id="m-an" value="${esc(name)}" placeholder="输入姓名" maxlength="20" data-minput="addr"><div class="hint" id="m-an-h">${inv ? '请输入姓名' : ''}</div></div>
        <div class="field${inv ? ' err' : ''}"><label>手机号 <span style="color:var(--red)">*</span></label><input id="m-ap" value="${esc(bound ? '13800008001' : phone)}" placeholder="输入手机号" inputmode="tel" maxlength="11" data-minput="addr"${bound ? ' disabled aria-readonly="true"' : ''}><div class="hint" id="m-ap-h">${inv ? '请输入正确的手机号' : '仅用于活动当天联系'}</div></div>
        ${bound ? '' : `<div class="group" style="margin-top:6px">${ui.cell({ icon: 'phone', title: '使用本机号码', sub: '138****8001', on: { toast: '已填入本机号码' } })}</div>`}
        <div class="pad" style="margin-top:14px">${status}</div><div style="height:100px"></div>
        <div class="cta"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" id="m-asave" data-mact="saveAddr">${state === 'submitting' ? '' : '保存参与人信息'}</button></div>`;
    },
    bind: (root, { state }) => {
      const use = root.querySelector('.cell'); if (use) use.addEventListener('click', () => { root.querySelector('#m-ap').value = '13800008001'; M.inp.addr(root.querySelector('#m-ap')); });
      const n = root.querySelector('#m-an'); if (n) M.inp.addr(n, true);
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) P.nav.setState('success'); }, 1200);
    },
  });
  M.inp.addr = (el, quiet) => {
    const root = el.closest('.screen'); const n = root.querySelector('#m-an'), p = root.querySelector('#m-ap'), b = root.querySelector('#m-asave');
    const okN = n.value.trim().length >= 1, okP = /^1\d{10}$/.test(p.value.trim());
    if (!quiet) {
      n.parentElement.classList.toggle('err', !okN && n.value !== ''); root.querySelector('#m-an-h').textContent = !okN && document.activeElement === n ? '请输入姓名' : '';
      p.parentElement.classList.toggle('err', !okP && p.value.length >= 11); root.querySelector('#m-ap-h').textContent = !okP && p.value.length >= 11 ? '请输入正确的手机号' : '仅用于活动当天联系';
    }
    if (b && !b.classList.contains('busy')) b.disabled = !(okN && okP);
  };
  Object.assign(M.act, {
    saveAddr: (el) => {
      const root = document.querySelector('.screen:last-child'); const n = root.querySelector('#m-an'), p = root.querySelector('#m-ap');
      if (!n || !/^1\d{10}$/.test(p.value.trim()) || !n.value.trim()) { P.nav.setState('invalid'); return; }
      const btn = root.querySelector('#m-asave'); M.busy(btn, 900, () => {
        const id = root.querySelector('.nav [aria-label="删除"]') ? (M.editingAddr || 'a1') : null;
        if (id) { const a = S.addresses.find((x) => x.id === id); if (a) { a.name = n.value.trim(); a.phone = p.value.trim(); } }
        else S.addresses.push({ id: 'a' + Date.now(), name: n.value.trim(), phone: p.value.trim() });
        P.nav.pop(); setTimeout(() => { M.rerender('normal'); P.toast('参与人信息已保存'); }, 430);
      });
    },
    delAddrEdit: (el) => { const id = el.dataset.id; S.addresses = S.addresses.filter((a) => a.id !== id); P.nav.pop(); setTimeout(() => { M.rerender('normal'); P.toast('已删除'); }, 430); },
  });
  // remember which participant the edit page is for (params are not visible to delegated handlers)
  document.addEventListener('click', (e) => { const t = e.target.closest('[data-push="address-edit"]'); if (t) { try { M.editingAddr = (JSON.parse(t.dataset.params || '{}').id) || null; } catch (_) { M.editingAddr = null; } } }, true);
})(window.Proto);
