/* Member lane — settings pages: settings (shezhi), about, marketing, privacy, legal (agreement), deregister. */
(function (P) {
  const { ui } = P;
  const M = P.member;
  const I = P.icon;
  const esc = P.esc;
  const A = ui.attrs;
  const S = M.store;
  const L = (zh, en) => M.L(zh, en);

  /* ============ settings · /pages/shezhi/shezhi ============
     xcx parity: shezhi.wxml — cy-nav-bar + cy-page-title 设置; one flat cy-cell menu (mono icons, arrow-right,
     hairlines, 8px gaps) in the mini-program's order; 发票 only when the userInvoice feature is on; a club leader
     (isClubView) does not see 成为俱乐部主理人 / 成为商家; secondary 退出账号 with icon (hidden for guests).
     隐私与定位 = privacy-sheet (half), AI 对话记录 = option sheet, 帖文处置与申诉 = post-governance sheet,
     用户服务协议 = full agreement sheet, 账号注销 = deregister scene. */
  if (!document.getElementById('xp-set-css')) {
    const st = document.createElement('style'); st.id = 'xp-set-css';
    st.textContent = `
    .screen[data-page="settings"] .xp-menu{padding-bottom:0}
    .xp-logout{margin:16px 16px 48px}
    .xp-logout img{width:17px;height:17px;filter:brightness(0) invert(.9)}
    .xp-pvs{display:flex;flex-direction:column;gap:10px;padding:0 16px 8px}
    .xp-pvs p{margin:0;font-size:14px;line-height:1.6;color:#C7C7C7}
    .xp-pvs .lk{align-self:flex-start;border:0;background:none;padding:0;color:#F8F8F8;font:14px var(--sys);text-decoration:underline;cursor:pointer}
    .xp-pvs b{margin-top:8px;font:700 16px var(--sys);color:#F8F8F8}
    .xp-pvs .sb{margin-top:-6px;font-size:12px;color:#C7C7C7}
    .xp-pvs .er{font-size:12px;color:#E5484D}
    .xp-pg{padding:0 16px 8px}
    .xp-pg .pg-in{display:block;font-size:12px;color:#C7C7C7;margin-bottom:12px}
    .xp-pg .pg-it{padding:12px 0;border-top:.5px solid rgba(255,255,255,.08)}
    .xp-pg .pg-hd{display:flex;justify-content:space-between;align-items:center;gap:8px}
    .xp-pg .pg-hd b{font-size:14px;color:#F8F8F8}
    .xp-pg .pg-hd span{font-size:12px}.xp-pg .pg-hd span.red{color:#E5484D}.xp-pg .pg-hd span.orange{color:#F5A524}.xp-pg .pg-hd span.green{color:#22C55E}.xp-pg .pg-hd span.grey{color:#A8A8A8}
    .xp-pg .pg-mt{display:block;margin-top:4px;font-size:12px;color:#A8A8A8;line-height:1.5}
    .xp-pg .pg-ac{display:inline-flex;margin-top:8px;border:0;background:none;padding:0;color:#F8F8F8;font:600 14px var(--sys);text-decoration:underline;cursor:pointer}
    .xp-pg .pg-fm{margin-top:8px}.xp-pg textarea{width:100%;min-height:96px;box-sizing:border-box;border:0;border-radius:12px;background:#1C1C1E;color:#F8F8F8;font:14px/1.5 var(--sys);padding:10px;resize:none;outline:none}
    .xp-pg .cnt{display:block;text-align:right;font-size:11px;color:#A8A8A8}
    .xp-pg .pg-fa{display:flex;justify-content:flex-end;gap:16px}
    .xp-pg .pg-st{text-align:center;color:#C7C7C7;font-size:14px;margin:24px 0}
    `;
    document.head.appendChild(st);
  }
  P.page({
    id: 'settings', title: '设置', area: '我的', route: '/pages/shezhi/shezhi',
    // shezhi.js: settingsAuthRequired (guest) / settingsAccessDenied (403) on the first row; isClubView; invoiceOn;
    // logout three-step confirm (+ failure); pickClub /api/club/my failure toast; privacy-sheet write failure;
    // post-governance states loading / login / error / empty.
    states: ['normal', 'club', 'invoice-on', 'signed-out', 'no-permission', 'logout-failed', 'club-load-error', 'privacy-error', 'gov-loading', 'gov-error', 'gov-empty', 'gov-signed-out'],
    refs: { normal: 'A59-shezhi-club' },
    nav: { title: '' },
    sheets: {
      // cy-privacy-sheet (half): 隐私与定位
      privacy: ({ state }) => {
        const err = state === 'privacy-error';
        return `<h4>隐私与定位</h4><div class="xp-pvs"><p>定位只在你漫游、游玩或开启首页城市定位时使用；照片、文字和录音只在你单独同意后才会交给第三方模型处理。</p>
          <button class="lk" data-toast="已打开《用户隐私保护指引》">查看《用户隐私保护指引》</button>
          <b>更多隐私设置</b><button class="xp-btn alt" data-push="privacy">城市定位与更多隐私设置</button>
          <b>附近的人位置分享</b><span class="sb">关闭后他人看不到你的位置</span><button class="xp-btn alt" data-mact="pvAct" data-v="presence"${err ? ' data-err="1"' : ''}>关闭附近的人位置分享</button><span class="er" id="g5-pv-presence"></span>
          <b>漫游定位</b><span class="sb">撤回后停止记录轨迹</span><button class="xp-btn alt" id="g5-pv-roam" data-mact="pvAct" data-v="roam"${err ? ' data-err="1"' : ''}>撤回漫游定位同意</button><span class="sb" id="g5-pv-roam-h" style="margin-top:0"></span></div>`;
      },
      // cy-sheet 帖文处置与申诉 > cy-post-governance
      governance: ({ state }) => {
        const head = '<h4>帖文处置与申诉</h4><div class="xp-pg"><span class="pg-in">复核前的处置不是最终结论</span>';
        if (state === 'gov-loading') return head + '<div class="pg-st">正在加载…</div></div>';
        if (state === 'gov-signed-out') return head + '<div class="pg-st">登录后查看处置记录</div></div>';
        if (state === 'gov-error') return head + M.xpErr('处置记录暂未取回', '网络异常，请重试', '重试', { mact: 'govRetry' }) + '</div>';
        if (state === 'gov-empty') return head + '<div class="pg-st">暂无处置记录。</div></div>';
        return head + M.govRows.map((r) => `<div class="pg-it"><div class="pg-hd"><b>${esc(r.type)}</b><span class="${r.tone}">${esc(r.label)}</span></div><span class="pg-mt">${esc(r.meta)}</span>${r.note ? `<span class="pg-mt">${esc(r.note)}</span>` : ''}${r.reason ? `<span class="pg-mt">复核说明：${esc(r.reason)}</span>` : ''}${r.canAppeal ? `<div class="g5-gov-form"><button class="pg-ac" data-mact="govStart" data-id="${r.id}">提交申诉</button></div>` : ''}</div>`).join('') + '</div>';
      },
      // cy-agreement-sheet type=service (full)
      agreement: () => ({ full: true, html: `<h4>${esc(M.docs.service.title)}</h4>${M.docHtml(M.docs.service)}` }),
    },
    render: ({ state }) => {
      const first = state === 'signed-out' ? { title: '登录后查看账号信息', on: { push: 'login' } }
        : state === 'no-permission' ? { title: '当前身份不能查看账号信息', desc: '点击刷新并确认当前账号权限', on: { busy: '', 'busy-then': { state: 'normal' } } }
        : { title: '个人资料', on: { push: 'profile-edit' } };
      const cells = [
        Object.assign({ icon: 'icon_qa_person.svg' }, first),
        state === 'club' ? null : { icon: 'icon_flag_blue.svg', title: '成为俱乐部主理人', on: state === 'club-load-error' ? { busy: '', 'busy-then': { toast: '俱乐部信息加载失败' } } : { busy: '', 'busy-then': { push: 'club-apply' } } },
        state === 'club' ? null : { icon: 'icon_shop.svg', title: '成为商家', on: { push: 'merchant-intro' } },
        { icon: 'icon_lc_compass.svg', title: '城瘾玩法', on: { push: 'info-guide' } },
        { icon: 'icon_heart.svg', title: '我的收藏', on: { push: 'my-likes' } },
        { icon: 'icon_lc_gift.svg', title: '邀请与收益', on: { push: 'journey-promo' } },
        { icon: 'icon_lc_lock-keyhole.svg', title: '隐私与定位', on: { sheet: 'privacy' } },
        { icon: 'icon_lc_message-square-text.svg', title: 'AI 对话记录', on: { asheet: { title: 'AI 对话记录', items: [{ t: '导出对话记录', toast: '内容已复制' }, { t: '清除对话记录', destructive: true, mact: 'askClearAi' }] } } },
        { icon: 'icon_lc_ticket.svg', title: '营销消息与优惠券', on: { push: 'marketing' } },
        { icon: 'icon_lc_shield-alert.svg', title: '帖文处置与申诉', on: { sheet: 'governance' } },
        { icon: 'icon_lc_megaphone.svg', title: '投诉建议', on: { push: 'complaint' } },
        { icon: 'icon_privacy.svg', title: '我的申诉', on: { push: 'appeal' } },
        state === 'invoice-on' ? { icon: 'icon_agreement.svg', title: '发票', on: { push: 'invoice-list' } } : null,
        { icon: 'icon_lc_scroll-text.svg', title: '用户服务协议', on: { sheet: 'agreement', full: '' } },
        { icon: 'icon_lc_user-round-x.svg', title: '账号注销', on: { push: 'deregister' } },
        { icon: 'icon_lc_info.svg', title: '关于', on: { push: 'about' } },
      ].filter(Boolean);
      const logout = state === 'signed-out' ? '<div style="height:48px"></div>' : `<div class="xp-logout"><button class="xp-btn alt" data-mact="askLogout"${state === 'logout-failed' ? ' data-fail="退出没有完成，请重试"' : ''}><img src="assets/xcx/member/icon_logout.svg" alt=""><span>退出账号</span></button></div>`;
      return `<div class="lt xp-lt">设置</div><div class="xp-menu">${cells.map(M.xpCell).join('')}</div>${logout}`;
    },
  });
  Object.assign(M.act, {
    askClearAi: () => { P.closeOverlays(); setTimeout(() => M.danger('ai.npc.chatData.delete', { run: () => { S.aiRecords = []; } }), 280); },
    askLogout: (el) => M.danger('account.logout', { fail: el.dataset.fail || null, run: () => P.nav.switchTab('me', { state: 'signed-out' }) }),
    govRetry: () => { P.closeOverlays(); P.nav.setState('normal'); setTimeout(() => P.openSheet('governance'), 360); },
    pvAct: (el) => { const btn = el; btn.classList.add('busy'); setTimeout(() => {
      btn.classList.remove('busy');
      const presence = btn.dataset.v === 'presence';
      if (!btn.dataset.err) { P.toast(presence ? '已关闭附近的人位置分享' : '已撤回漫游定位同意'); return; }
      if (presence) { const h = document.getElementById('g5-pv-presence'); if (h) h.textContent = '附近的人位置分享未能关闭，请重试'; return; }
      btn.textContent = '重试撤回漫游定位同意'; delete btn.dataset.err; const h = document.getElementById('g5-pv-roam-h'); if (h) h.textContent = '系统停止定位及撤回记录尚未确认，请重试';
    }, 800); },
    govStart: (el) => {
      const box = el.parentElement;
      box.innerHTML = `<div class="pg-fm"><textarea id="g5-gov-r" maxlength="500" placeholder="写下申诉理由（仅文字）" data-mcount="g5-gov-c"></textarea><span class="er" id="g5-gov-h" style="display:block;font-size:12px;color:#E5484D"></span><span class="cnt" id="g5-gov-c">0/500</span><div class="pg-fa"><button class="pg-ac" style="font-weight:400;text-decoration:none;color:#C7C7C7" data-mact="govCancel" data-id="${el.dataset.id}">取消</button><button class="pg-ac" data-mact="govSubmit" data-id="${el.dataset.id}">提交</button></div></div>`;
    },
    govCancel: (el) => { el.closest('.g5-gov-form').innerHTML = `<button class="pg-ac" data-mact="govStart" data-id="${el.dataset.id}">提交申诉</button>`; },
    govSubmit: (el) => {
      const r = document.getElementById('g5-gov-r'); const h = document.getElementById('g5-gov-h');
      if (!r.value.trim()) { h.textContent = '请写下申诉理由'; return; }
      el.textContent = '提交中…'; el.disabled = true;
      setTimeout(() => {
        const row = M.govRows.find((x) => x.id === el.dataset.id); if (row) Object.assign(row, { label: '申诉处理中', tone: 'orange', note: '复核完成前不是最终结论', canAppeal: false });
        P.closeOverlays(); P.toast('申诉已提交'); setTimeout(() => P.openSheet('governance'), 320);
      }, 900);
    },
  });
  // post-governance/view-model.js labels: 处置生效中 / 申诉处理中 / 维持处置 / 已撤销处置 / 处置已到期
  M.govRows = [
    { id: 'g1', type: '降低推荐', label: '处置生效中', tone: 'red', meta: '帖文处置 · 12月3日 21:40 · 至 12月10日 21:40', note: '尚未经过申诉复核，不是最终结论', canAppeal: true },
    { id: 'g2', type: '隐藏待复核', label: '申诉处理中', tone: 'orange', meta: '帖文处置 · 11月28日 19:02', note: '复核完成前不是最终结论' },
    { id: 'g3', type: '暂停评论', label: '维持处置', tone: 'red', meta: '账号处置 · 11月20日 10:15 · 至 11月27日 10:15', note: '申诉复核后维持原处置', reason: '评论中含有针对其他玩家的辱骂内容' },
    { id: 'g4', type: '移除内容', label: '已撤销处置', tone: 'green', meta: '帖文处置 · 11月12日 08:30', note: '申诉复核后原处置已撤销' },
    { id: 'g5', type: '内容加标注', label: '处置已到期', tone: 'grey', meta: '帖文处置 · 10月30日 18:20 · 至 11月6日 18:20' },
  ];
  // agreement body (pages/agreement + cy-agreement-sheet share utils/agreement-docs.js)
  M.docHtml = (d) => `<div class="xp-agr"><p class="intro">${esc(d.intro)}</p>${d.sections.map((s) => `<div class="ag-s"><b>${esc(s.h)}</b><p>${esc(s.p)}</p></div>`).join('')}<span class="meta">版本 ${esc(d.version)} · 生效日期：${esc(d.updatedAt)}</span></div>`;

  /* ============ about · /pages/shezhi/about/index ============ */
  P.page({
    id: 'about', title: '关于', area: '我的', route: '/pages/shezhi/about/index',
    states: ['normal', 'update'],
    nav: { title: '' },
    render: ({ state }) => `<div class="lt">关于</div>
      <div class="member-about"><img src="${M.img('logo.webp')}" alt="城瘾" data-mact="aboutTap"><b style="font:700 20px var(--sysd)">城瘾</b><span class="small muted">版本 1.0.0 (1209)</span><span class="tiny faint">网信算备 610113000000000000001 号</span></div>
      ${state === 'update' ? `<div class="banner info">${I('info', 16)}发现新版本 1.0.1 <button class="link" data-busy data-busy-then='{"state":"normal","toast":"已更新到最新版本"}' style="margin-left:auto">更新</button></div>` : ''}
      <div class="group">${ui.cell({ icon: 'm-doc', title: '用户服务协议', on: { push: 'legal', params: { type: 'service' } } })}${ui.cell({ icon: 'm-doc', title: '隐私保护指引', on: { dialog: { title: '隐私保护指引', msg: '将以系统网页打开《城瘾隐私保护指引》', ok: '打开', then: { toast: '已在浏览器中打开' } } } })}${ui.cell({ icon: 'm-headset', title: '联系我们', on: { asheet: { title: '客服时间 9:00–21:00', items: [{ t: '在线客服', push: 'im-chat', params: { name: '城瘾客服' } }, { t: '拨打 152 2902 0419', toast: '正在呼叫…' }, { t: '复制客服邮箱', toast: '已复制' }] } } })}${ui.cell({ icon: 'm-refresh', title: '检查更新', value: '已是最新', on: { busy: '', 'busy-then': { toast: '已是最新版本' } } })}${ui.cell({ icon: 'star', title: '去 App Store 评分', on: { toast: '打开 App Store' } })}</div>
      <div class="member-attr"><span style="font:600 13px var(--sys);color:var(--ink2)">素材署名</span>
        <b>game-icons.net 游戏图标 · Creative Commons BY 3.0（要求署名）</b>作者：Delapouite、Lorc、Skoll、Sbed、Quoting、Lord Berandas<br><button data-toast="已复制 https://game-icons.net/">复制来源地址 · game-icons.net</button>
        <b>像素城市场景 · Luis Zuno（ansimuz）· CC0 1.0</b>底图：Synth Cities、Warped City、Warped Miami Synth<br><button data-toast="已复制 https://ansimuz.itch.io/">复制来源地址 · ansimuz.itch.io</button>
        <b>Lucide 图标 · ISC License</b>Lucide Contributors；部分图形源自 Feather · Cole Bemis · MIT License。完整版权与许可声明随图标文件保留。<br>来源：lucide.dev · 许可：lucide.dev/license
        <b>龙藏体 Long Cang · SIL Open Font License 1.1</b>Copyright 2018 The LongCang Project Authors · 设计：ZhongQi。故事正文所用字体。</div><div style="height:40px"></div>`,
  });
  let taps = 0;
  M.act.aboutTap = (el) => { taps++; el.style.transform = 'rotate(' + taps * 30 + 'deg)'; el.style.transition = 'transform .4s var(--spring)'; if (taps >= 5) { taps = 0; P.toast('西安吾令文化传媒有限公司 · 城瘾'); } };

  /* ============ marketing · /pages/shezhi/marketing/index ============ */
  const merchants = [['外滩老码头咖啡', '咖'], ['寻味弄堂小馆', '寻'], ['苏州河胶片冲印', '胶']];
  P.page({
    id: 'marketing', title: '营销消息与优惠券', area: '我的', route: '/pages/shezhi/marketing/index',
    states: ['normal', 'loading', 'empty', 'error', 'failed', 'signed-out'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt" style="font-size:28px">营销消息与优惠券</div><div class="subtitle">按商家选择是否接收活动消息与优惠券</div>';
      if (state === 'signed-out') return head + ui.signedOut();
      if (state === 'loading') return head + `<div class="pad muted small" style="text-align:center;margin:30px 0">正在加载…</div>${ui.skeleton('list')}`;
      if (state === 'error') return head + ui.error({ title: '营销同意状态加载失败' });
      if (state === 'empty') return head + ui.empty({ icon: 'm-store', title: '还没有商家消息', detail: '去过的商家可以在这里管理消息偏好' });
      return head + (state === 'failed' ? `<div class="banner err">${I('warn', 16)}营销同意状态未更新：网络超时，开关已还原</div>` : '') + merchants.map(([n, a], i) => `<div class="group-title" style="display:flex;gap:8px;align-items:center"><span style="width:24px;height:24px;border-radius:8px;background:var(--raised);display:grid;place-items:center;color:var(--ink);font-weight:700">${a}</span>${n}</div><div class="group">${M.tcell({ title: '站内活动消息', on: i !== 1, onText: '已接收 ' + n + ' 的活动消息', offText: '不再接收 ' + n + ' 的活动消息' })}${M.tcell({ title: '商家优惠券', on: i === 0, onText: '已接收 ' + n + ' 的优惠券', offText: '不再接收 ' + n + ' 的优惠券' })}</div>`).join('') + '<div class="group-foot">关闭后，商家不能再给你发券或推送活动；已领取的券不受影响</div><div style="height:40px"></div>';
    },
  });

  /* ============ privacy · /pages/privacy/index ============
     xcx parity: privacy/index.wxml — the route is a black page with one inset cy-sheet 「隐私保护」 always shown.
     pendingAuthorization: lead line, 「我已阅读并同意《用户服务协议》《隐私保护指引》」 checkbox, 暂不同意 / 同意并继续
     (disabled until checked; no close ×). Otherwise (revoked / settings): 查看《隐私保护指引》 link and one grouped list —
     首页城市自动定位 开启·关闭, 附近的人位置分享 关闭, 漫游定位 (+ collection status) 撤回, 我的待审媒体 查看/收起. */
  if (!document.getElementById('xp-pv-css')) {
    const st = document.createElement('style'); st.id = 'xp-pv-css';
    st.textContent = `
    .xp-pvpage{position:absolute;inset:0;background:#000}
    .xp-pvsheet{position:absolute;left:8px;right:8px;bottom:42px;max-height:calc(100% - 110px);overflow-y:auto;border-radius:24px;background:rgba(44,44,46,.98);box-shadow:inset 0 1px 0 rgba(255,255,255,.18),0 -12px 40px rgba(0,0,0,.55);animation:xp-pv-in .42s var(--spring) both}
    @keyframes xp-pv-in{from{transform:translateY(40px);opacity:0}}
    .xp-pvsheet .hd{display:flex;align-items:center;justify-content:space-between;padding:12px 16px 4px}
    .xp-pvsheet .hd b{font:700 18px/1.3 var(--sysd);color:#F8F8F8}
    .xp-pvsheet .hd button{width:44px;height:44px;margin:-10px -12px -10px 0;border:0;background:none;color:#C7C7C7;font-size:20px;cursor:pointer;display:grid;place-items:center}
    .xp-pvsheet .bd{padding:4px 16px 20px;color:#F8F8F8}
    .xp-pvsheet .lead{margin:0;font-size:14px;line-height:1.75;color:#C7C7C7}
    .xp-pvck{display:flex;align-items:center;white-space:nowrap;margin-top:12px;font-size:11px;color:#C7C7C7;cursor:pointer}
    .xp-pvck i{width:18px;height:18px;border-radius:3px;background:#F8F8F8;margin-right:8px;flex:none;display:grid;place-items:center;color:#0A0A0A}
    .xp-pvck.on i::after{content:"✓";font:700 13px var(--sys)}
    .xp-pvck .doc{border:0;background:none;padding:0;color:#F8F8F8;font:inherit;text-decoration:underline;cursor:pointer}
    .xp-pvacts{display:flex;align-items:center;gap:10px;margin-top:16px}
    .xp-pvacts .xp-btn{flex:1;width:auto;min-width:0;border-radius:12px;font-size:16px}
    .xp-pvacts .agree:disabled{background:#EDEDED;color:#B5B5B5}
    .xp-pvacts .agree{flex:1.4;border-radius:999px;font-size:14px}
    .xp-pvacts .xp-btn.alt{background:#1C1C1E}
    .xp-pvlink{display:inline-block;margin-top:14px;border:0;background:none;padding:0;color:#F8F8F8;font:14px var(--sys);text-decoration:underline;cursor:pointer}
    .xp-pvlist{margin-top:16px;padding:0 16px;border-radius:16px;background:#3A3A3C}
    .xp-pvrow{display:flex;align-items:center;justify-content:space-between;gap:12px;min-height:56px}
    .xp-pvrow+.xp-pvrow{border-top:.5px solid rgba(255,255,255,.08)}
    .xp-pvrow .t{flex:1;min-width:0;font-size:14px;color:#F8F8F8}
    .xp-pvrow .m{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px;padding:8px 0}
    .xp-pvrow .s{font-size:12px;color:#C7C7C7}.xp-pvrow .e{font-size:12px;color:#E5484D}
    .xp-pvrow .pa{display:flex;gap:8px;flex:none}.xp-pvrow .xp-btn{width:auto;flex:none}
    .xp-pvrow .xp-btn.sm{min-height:44px;background:#1C1C1E}
    .xp-pvrow .mo{font-size:12px;color:#C7C7C7}
    .xp-pvrow.tap{cursor:pointer}
    .xp-pvmedia{display:flex;flex-direction:column;gap:12px;margin-top:12px}
    .xp-pvmedia .body{font-size:12px;line-height:1.6;color:#C7C7C7}
    .xp-pvcard{padding:12px 14px;border-radius:16px;background:#1C1C1E;display:flex;flex-direction:column;gap:8px;font-size:14px}
    .xp-pvcard .row{display:flex;gap:10px}.xp-pvcard .row .xp-btn{flex:1}.xp-pvcard .xp-btn.alt{background:rgba(255,255,255,.06)}
    .xp-pvmedia>.xp-ierr,.xp-pvsheet .bd>.xp-ierr{margin-top:12px}
    `;
    document.head.appendChild(st);
  }
  const MEDIA = [
    { k: 'IMAGE', t: '图片', d: '12-10 21:02', st: 'HOLD' },
    { k: 'MODEL3D', t: '3D 模型', d: '12-08 16:44', st: 'UNAVAILABLE' },
    { k: 'IMAGE', t: '图片', d: '12-06 13:40', st: 'REJECTED', why: '图片中含有他人清晰面部，请打码后重新提审' },
    { k: 'AUDIO', t: '音频', d: '11-30 19:22', st: 'APPROVED' },
  ];
  const MLABEL = { HOLD: '待审核', APPROVED: '已通过', REJECTED: '未通过', UNAVAILABLE: '审核暂不可用' };
  P.page({
    id: 'privacy', title: '隐私保护', area: '我的', route: '/pages/privacy/index',
    // privacy/index.js: pendingAuthorization (gate) + submitting + submitError; settings mode: homeCityError,
    // presenceError, roam submitError; media panel: open / empty / error / access denied / login required
    states: ['normal', 'pending', 'submitting', 'agree-error', 'home-city-error', 'presence-error', 'roam-error', 'media-open', 'media-empty', 'media-error', 'media-denied', 'media-login'],
    refs: { normal: 'A58-privacy-revoked', pending: 'A58b-privacy-pending' },
    nav: false,
    sheets: { agreement: () => ({ full: true, html: `<h4>${esc(M.docs.service.title)}</h4>${M.docHtml(M.docs.service)}` }) },
    render: ({ state }) => {
      const gate = ['pending', 'submitting', 'agree-error'].includes(state);
      const contract = `data-toast="已打开《隐私保护指引》"`;
      let body;
      if (gate) {
        body = `<p class="lead">我们只在你使用相关功能时处理必要信息。</p>
          <div class="xp-pvck" role="checkbox" aria-checked="false" data-mact="cbox" id="m-pv-ck"><i></i><span>我已阅读并同意</span><button class="doc" data-sheet="agreement" data-full aria-label="阅读用户服务协议">《用户服务协议》</button><button class="doc" ${contract} aria-label="查看用户隐私保护指引">《隐私保护指引》</button></div>
          ${state === 'agree-error' ? M.xpErr('同意记录失败，请检查网络后重试', '保存失败，请重试', '重试', { mact: 'privacyAgree' }) : ''}
          <div class="xp-pvacts"><button class="xp-btn alt" data-back${state === 'submitting' ? ' disabled' : ''}>暂不同意</button><button class="xp-btn pri agree${state === 'submitting' ? ' busy' : ''}" id="m-pv-ok" disabled data-mact="privacyAgree">${state === 'submitting' ? '<span class="member-spin" style="width:16px;height:16px;border-width:2px"></span>' : ''}同意并继续</button></div>`;
      } else {
        const open = state.indexOf('media-') === 0 || S.pvMediaOpen;
        const roamText = '本机未在为漫游采集位置';
        const err = { 'home-city-error': '首页城市定位设置未保存，请重试' }[state];
        const media = !open ? '' : `<div class="xp-pvmedia">${state === 'media-denied' ? '<span class="body">当前账号暂不能读取本人媒体，请刷新重试</span>' : ''}
          ${state === 'media-login' ? '<button class="xp-btn alt" data-push="login">登录查看本人媒体</button>' : '<button class="xp-btn alt" data-mact="pvRefresh">刷新媒体状态</button>'}
          ${state === 'media-error' ? M.xpErr('媒体列表加载失败，请重试', '', '刷新', { state: 'media-open' }) : ''}
          ${state === 'media-empty' ? '<span class="body">暂无已上传媒体</span>' : ''}
          ${['media-open', 'normal', 'home-city-error', 'presence-error', 'roam-error'].includes(state) ? MEDIA.map((m) => `<div class="xp-pvcard"><span>${m.t} · ${m.d} · ${MLABEL[m.st]}</span>${m.why ? `<span class="body">${m.why}</span>` : ''}<div class="row"><button class="xp-btn alt sm" data-toast="${m.k === 'IMAGE' ? '已打开本人预览' : m.k === 'AUDIO' ? '正在播放本人预览' : '已打开 3D 模型预览'}">本人预览</button><button class="xp-btn alt sm" data-busy data-busy-then='${esc(JSON.stringify({ toast: MLABEL[m.st] }))}'>查询状态</button></div>${m.st === 'REJECTED' || m.st === 'UNAVAILABLE' ? '<button class="xp-btn alt" data-busy data-busy-then=\'{"toast":"已重新提审"}\'>重新提审</button>' : ''}${m.st === 'APPROVED' ? '<button class="xp-btn alt" data-toast="内容已复制">复制已审链接</button>' : ''}</div>`).join('') + '<button class="xp-btn alt" data-busy data-busy-then=\'{"toast":"没有更早的媒体了"}\'>加载更早媒体</button>' : ''}</div>`;
        body = `<button class="xp-pvlink" ${contract} aria-label="查看用户隐私保护指引">查看《隐私保护指引》</button>
          ${state === 'roam-error' ? M.xpErr('系统停止定位尚未确认，请重试停止', '保存失败，请重试', '重试', { busy: '', 'busy-then': { state: 'normal' } }) : ''}
          <div class="xp-pvlist">
            <div class="xp-pvrow"><span class="t">首页城市自动定位</span><span class="pa"><button class="xp-btn alt sm" data-mact="hcOn">开启</button><button class="xp-btn alt sm" data-mact="hcOff">关闭</button></span></div>
            <div class="xp-pvrow"><span class="m"><span class="t">附近的人位置分享</span>${state === 'presence-error' ? '<span class="e">附近的人位置分享未能关闭，请重试</span>' : ''}</span><button class="xp-btn alt sm" data-busy data-busy-then='{"toast":"已关闭附近的人位置分享"}'>关闭</button></div>
            <div class="xp-pvrow"><span class="m"><span class="t">漫游定位</span><span class="s" role="status">${roamText}</span></span><button class="xp-btn alt sm" data-busy data-busy-then='{"toast":"已撤回漫游定位同意"}'>撤回</button></div>
            <div class="xp-pvrow tap" role="button" data-mact="pvMedia" aria-label="${open ? '收起我的待审媒体' : '查看我的待审媒体'}"><span class="t">我的待审媒体</span><span class="mo">${open ? '收起' : '查看'}</span></div>
          </div>${err ? `<div style="margin-top:12px">${M.xpErr(err)}</div>` : ''}${media}`;
      }
      return `<div class="xp-pvpage"><div class="xp-pvsheet" role="dialog" aria-label="隐私保护"><div class="hd"><b>隐私保护</b>${gate ? '' : '<button data-back aria-label="关闭">✕</button>'}</div><div class="bd">${body}</div></div></div>`;
    },
    bind: (root, { state }) => {
      const ck = root.querySelector('#m-pv-ck'); const ok = root.querySelector('#m-pv-ok');
      if (ck && ok && state !== 'submitting') ck.addEventListener('member-change', () => { ok.disabled = !ck.classList.contains('on'); });
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) P.nav.pop(); }, 1100);
    },
  });
  Object.assign(M.act, {
    privacyAgree: () => P.nav.setState('submitting'),
    pvMedia: () => { if (M.curState().indexOf('media-') === 0) { S.pvMediaOpen = false; M.rerender('normal'); return; } S.pvMediaOpen = !S.pvMediaOpen; M.rerender(); },
    pvRefresh: (el) => M.busy(el, 700, () => M.rerender()),
    hcOff: (el) => M.busy(el, 600, () => P.toast('已关闭首页城市自动定位')),
    hcOn: () => P.openDialog({ title: '首页城市定位', msg: '精确位置会发送给城瘾以确定首页城市，之后自动定位，不用于附近排序。', ok: '同意定位', cancel: '暂不定位', then: { toast: '已开启首页城市自动定位' } }),
  });

  /* ============ legal · /pages/agreement/index ============
     xcx parity: agreement/index.wxml — cy-nav-bar + cy-page-title = doc.title; flat card: intro, sections (16/600 head,
     14/1.75 body), footer 「版本 … · 生效日期：…」. ?type= picks 用户服务协议 or 账号注销须知. */
  if (!document.getElementById('xp-agr-css')) {
    const st = document.createElement('style'); st.id = 'xp-agr-css';
    st.textContent = `
    .xp-agr{padding:0 16px 40px;color:#F8F8F8}
    .xp-agr .intro,.xp-agr .ag-s p{margin:0;font-size:14px;line-height:1.75;color:#C7C7C7;white-space:pre-line}
    .xp-agr .ag-s{margin-top:24px}
    .xp-agr .ag-s b{display:block;font:600 16px var(--sys);color:#F8F8F8}
    .xp-agr .ag-s p{margin-top:8px}
    .xp-agr .meta{display:block;margin-top:32px;font-size:12px;color:#C7C7C7}
    `;
    document.head.appendChild(st);
  }
  P.page({
    id: 'legal', title: '用户服务协议', area: '我的', route: '/pages/agreement/index',
    states: ['normal', 'deregister'],
    refs: { normal: 'A56-agreement-service', deregister: 'A57-agreement-deregister' },
    nav: { title: '' },
    render: ({ state, params }) => {
      const d = M.docs[state === 'deregister' || params.type === 'deregister' ? 'deregister' : 'service'];
      return `<div class="lt xp-lt">${esc(d.title)}</div>${M.docHtml(d)}`;
    },
  });

  /* ============ deregister · /pages/deregister/index ============ */
  P.page({
    id: 'deregister', title: '账号注销', area: '我的', route: '/pages/deregister/index',
    // G5 audit adds (scene-settings-deregister + deregister-flow.js): verify-unavailable, sms-error, apply-error, cancel-error, unknown
    states: ['normal', 'wechat', 'submitting', 'pending', 'cooling-ended', 'blocked', 'loading', 'error', 'signed-out', 'no-permission', 'verify-unavailable', 'sms-error', 'apply-error', 'cancel-error', 'unknown'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = '<div class="lt">账号注销</div>';
      if (state === 'loading') return head + `<div class="state-box"><span class="member-spin"></span><b>正在核验注销条件</b></div>`;
      if (state === 'error') return head + ui.error({ title: '注销条件核验失败', detail: '网络异常，注销条件没有核验成功' });
      if (state === 'unknown') return head + ui.error({ title: '账号状态待确认', detail: ' ' });
      const errBox = (t, sub) => `<div class="banner err" style="margin:0 0 14px">${I('warn', 16)}<span>${t}<br><span class="tiny" style="opacity:.8">${sub}</span></span><button class="link" data-busy data-busy-then='{"state":"${state === 'cancel-error' ? 'pending' : 'normal'}"}' style="margin-left:auto">重试</button></div>`;
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看账号注销条件', detail: ' ' });
      if (state === 'no-permission') return head + ui.noPermission({ title: '当前身份不能查看注销条件', detail: '请切换到本人账号', action: { label: '刷新', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      if (state === 'pending' || state === 'cooling-ended' || state === 'cancel-error') {
        const ended = state === 'cooling-ended';
        return `${head}<div class="member-card"><h4>注销申请已提交</h4><p>${ended ? '冷静期已结束，账号将在随后的凌晨批次中完成注销；完成前仍可撤销。' : '账号功能已暂停，冷静期结束前可撤销申请'}</p><div class="member-kv"><span class="muted">${ended ? '冷静期结束时间' : '预计执行时间'}</span><span>${ended ? '2026-12-11 00:00' : '2026-12-18 03:00'}</span></div>${ended ? '' : '<div class="member-meter"><i style="width:14%"></i></div><div class="tiny faint">七日冷静期 · 第 1 天</div>'}<div style="height:16px"></div>${state === 'cancel-error' ? errBox('撤销没有完成', '网络异常，撤销申请没有完成') : ''}<button class="btn secondary" data-mact="deregCancel">撤销注销申请</button></div>`;
      }
      if (state === 'blocked') return `${head}<div class="member-card"><h4 class="danger">暂时无法注销</h4><p>请先处理以下事项：</p><div class="group" style="margin:0 -16px 14px;background:none">${ui.cell({ title: '账户还有 ¥36.50 余额', sub: '提现后再申请', on: { push: 'withdraw-history' } })}${ui.cell({ title: '1 张未核销的报名', sub: '外滩夜行 · 12月12日', on: { push: 'ticket-wallet' } })}${ui.cell({ title: '你仍是「外滩夜行俱乐部」主理人', sub: '先转让或解散俱乐部', on: { push: 'club-detail', params: { id: 'c1' } } })}</div><button class="btn secondary" data-busy data-busy-then='{"state":"normal","toast":"已无阻断事项"}'>我已处理，重新检查</button></div>`;
      const wechat = state === 'wechat';
      const unavailable = state === 'verify-unavailable';
      return `${head}<div class="member-card"><p>注销后账号无法恢复；公开内容将匿名化，依法需要留存的交易记录将停止用于其他目的。</p><button class="link" data-push="legal"${A({ params: { type: 'deregister' } })}>查看《账号注销须知》</button></div>
        <div class="group">${ui.cell({ icon: 'check', title: '账户余额已结清', on: { push: 'withdraw-history' } })}${ui.cell({ icon: 'check', title: '没有进行中的订单或退款', on: { push: 'order-list' } })}${ui.cell({ icon: 'check', title: '不持有商家或俱乐部身份', on: { push: 'my-teams' } })}</div><div class="group-foot">提交后进入七日冷静期，冷静期内可以撤销</div>
        <div class="member-cbox" role="checkbox" aria-checked="false" data-mact="cbox" id="m-dr-ck"><i></i><span>我已阅读并理解注销后果</span></div>
        ${unavailable ? '<div class="pad small muted">身份验证暂不可用，请重新核验注销条件。</div>' : wechat ? '<div class="pad small muted">此账号未绑定手机号，提交时将通过微信重新确认本人。</div>' : `<div class="pad">${state === 'sms-error' ? errBox('验证码没有发送', '网络异常，验证码没有发送') : ''}<div class="member-codes"><input class="member-in" id="m-dr-code" placeholder="短信验证码" inputmode="numeric" maxlength="6" aria-label="短信验证码" data-minput="drCode" style="flex:1"><button class="btn secondary small" style="height:50px" data-mact="sendSms">获取验证码</button></div><div class="member-hint" id="m-dr-h"></div></div>`}
        ${state === 'apply-error' ? `<div class="pad">${errBox('注销申请没有提交', '网络异常，验证码和确认状态已保留，请重试')}</div>` : ''}
        <div style="height:100px"></div><div class="cta"><button class="btn danger${state === 'submitting' ? ' busy' : ''}" id="m-dr-ok" disabled data-dialog='${esc(JSON.stringify({ title: '确认注销账号？', msg: '提交后进入七日冷静期，账号功能将暂停。冷静期结束后账号无法恢复。', danger: true, ok: '确认注销', then: { state: 'submitting' } }))}'>${state === 'submitting' ? '' : wechat ? '微信确认并申请注销' : '确认申请注销'}</button></div>`;
    },
    bind: (root, { state }) => {
      const ck = root.querySelector('#m-dr-ck'); const ok = root.querySelector('#m-dr-ok'); const code = root.querySelector('#m-dr-code');
      const upd = () => { if (ok) ok.disabled = state === 'verify-unavailable' || !(ck && ck.classList.contains('on') && (!code || /^\d{6}$/.test(code.value))); };
      if (ck) ck.addEventListener('member-change', upd); M.drUpd = upd;
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) { P.nav.setState('pending'); P.toast('注销申请已提交'); } }, 1200);
    },
  });
  M.inp.drCode = () => { if (M.drUpd) M.drUpd(); };
  M.act.sendSms = (el) => {
    if (el.disabled) return;
    M.busy(el, 700, () => {
      const h = document.getElementById('m-dr-h'); if (h) { h.className = 'member-hint ok'; h.textContent = '验证码已发送至尾号 8001 的手机号（演示：123456）'; }
      let n = 60; el.disabled = true; el.textContent = n + 's';
      const t = setInterval(() => { n--; if (!el.isConnected || n <= 0) { clearInterval(t); el.disabled = false; el.textContent = '重新获取'; return; } el.textContent = n + 's'; }, 1000);
    });
  };
  // deregister-flow.js cancel(): modal.show({ dangerKey: 'account.deregister.cancel' }) — the three-step confirm
  M.act.deregCancel = () => M.danger('account.deregister.cancel', { run: () => P.nav.setState('normal') });
})(window.Proto);
