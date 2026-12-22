/* ui-1 1222 · st-support — 客服记录 (page id `support-requests`), phones C1 + C2 of design/ui1-1222 `ui1-settings/index.html`.
   Read-only: the member's own text and the steps that happened (backend #438 `tickets/list`, `tickets/detail`). The server has
   no staff answers, so there is no chat and no promised answer time. Opened from 设置 (lane st-update links it).
   With `params.no` the page is one request (C2). 写新的反馈 opens the existing feedback form (`complaint`). */
(function (P) {
  const { ui } = P;
  const M = P.member;
  const I = P.icon;
  const esc = P.esc;
  const A = ui.attrs;
  const L = (zh, en) => (P.lang && P.lang() === 'en' && en ? en : zh); // the app language, as on the other new settings pages

  if (!document.getElementById('st-support-css')) {
    const st = document.createElement('style'); st.id = 'st-support-css';
    st.textContent = `
#phone .st-sup{color:var(--ink);min-height:100%;padding-bottom:120px}
#phone .st-sup>.lt{margin-top:8px;margin-bottom:24px}
#phone .st-sup .tk{display:block;width:calc(100% - 32px);text-align:left;margin:12px 16px 0;background:var(--card);border-radius:20px;padding:14px 16px 15px;color:var(--ink);border:0;font:inherit;cursor:pointer;transition:transform .15s,filter .15s}
#phone .st-sup .tk:active{transform:scale(.97);filter:brightness(1.12)}
#phone .st-sup .tk .t{display:flex;align-items:center;justify-content:space-between;gap:8px;font-size:13px;color:var(--ink2);font-variant-numeric:tabular-nums}
#phone .st-sup .tk p{font-size:17px;font-weight:600;line-height:1.38;margin:8px 0 0;padding:0;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
#phone .st-sup .tk.old p{color:var(--ink2);font-weight:500}
#phone .st-sup .chp,#phone .st-chp{min-height:26px;padding:0 10px;border-radius:13px;font-size:12.5px;font-weight:600;display:inline-flex;align-items:center;background:#FFF7EE;color:#1F1A15;white-space:nowrap}
#phone .st-sup .chp.g,#phone .st-chp.g{background:var(--raised);color:var(--ink)}
#phone .st-sup .foot{position:sticky;bottom:0;padding:28px 16px 30px;background:linear-gradient(180deg,transparent,var(--paper) 32%);margin-top:-8px;z-index:8}
#phone .st-sup .wbtn{width:100%;min-height:52px;border-radius:26px;background:#FFF7EE;color:#1F1A15;font-weight:600;font-size:16px;border:0;cursor:pointer}
#phone .st-sup .say{font-size:23px;line-height:1.45;font-weight:600;letter-spacing:-.005em;padding:16px 20px 0;user-select:text}
#phone .st-sup .say + .say{padding-top:12px}
#phone .st-sup .st{margin:30px 20px 0}
#phone .st-sup .st div{display:flex;gap:14px;position:relative;padding-bottom:24px;font-size:17px;font-weight:600;color:var(--ink)}
#phone .st-sup .st div:last-child{padding:0}
#phone .st-sup .st div small{display:block;font-weight:400;font-size:13px;color:var(--ink2);margin-top:1px;font-variant-numeric:tabular-nums}
#phone .st-sup .st i{width:24px;height:24px;border-radius:50%;background:var(--ink);flex:0 0 auto;display:flex;align-items:center;justify-content:center;z-index:1}
#phone .st-sup .st i svg{width:13px;height:13px;stroke:#1F1A15;stroke-width:3.2;fill:none}
#phone .st-sup .st div:not(:last-child):before{content:"";position:absolute;left:11px;top:24px;bottom:0;width:2px;background:var(--ink)}
#phone .st-sup .gl{margin:28px 16px 0;background:var(--card);border-radius:18px;overflow:hidden}
#phone .st-sup .gl .r{display:flex;align-items:center;gap:12px;padding:11px 14px;border-top:1px solid var(--line);font-size:15.5px;min-height:52px;width:100%;background:none;color:var(--ink);border-left:0;border-right:0;border-bottom:0;font-family:inherit;text-align:left}
#phone .st-sup .gl .r:first-child{border-top:0}
#phone .st-sup .gl .r .v{margin-left:auto;color:var(--ink2);font-variant-numeric:tabular-nums}
#phone .st-sup .gl button.r{cursor:pointer}
#phone .st-sup .gl .r svg{width:17px;height:17px;color:var(--ink2);stroke:currentColor;fill:none;stroke-width:1.7}
#phone .st-sup .sk{margin:12px 16px 0;height:88px;border-radius:20px;background:var(--card);animation:st-sup-pulse 1.2s ease-in-out infinite}
@keyframes st-sup-pulse{50%{opacity:.55}}
@media (prefers-reduced-motion:reduce){#phone .st-sup .sk{animation:none}#phone .st-sup .tk{transition:none}}
`;
    document.head.appendChild(st);
  }
  Object.assign(window.__EN = window.__EN || {}, {
    '客服记录': 'Support requests', '写新的反馈': 'New feedback', '类型': 'Type', '编号': 'Number', '已复制': 'Copied',
    '已复制编号': 'Number copied', '复制编号': 'Copy number', '还没有客服记录': 'No support requests yet',
    '客服记录没有加载出来': 'Couldn’t load your support requests', '这条记录没有加载出来': 'Couldn’t load this request',
    '没有找到这条记录': 'This request wasn’t found', '客服记录暂不可用': 'Support requests aren’t available',
  });

  const STATUS = {
    OPEN: [L('已提交', 'Submitted'), false], PENDING_MEMBER: [L('待补充', 'More info needed'), false],
    PENDING_AGENT: [L('处理中', 'In progress'), false], REOPENED: [L('重新打开', 'Reopened'), false],
    RESOLVED: [L('已解决', 'Resolved'), true], CLOSED: [L('已关闭', 'Closed'), true],
  };
  const CATEGORY = { ACTIVITY: L('活动与玩法', 'Events and games'), REFUND: L('退款', 'Refund'), CONTENT: L('内容', 'Content'), ACCOUNT: L('账号', 'Account') };
  // Sample rows (prototype only). Numbers start with CK (backend #438); older ones keep CS.
  const ROWS = [
    { no: 'CK20261222001', when: L('今天 14:20', 'Today 14:20'), at: L('12月22日 14:20', 'Dec 22 14:20'), status: 'PENDING_AGENT', cat: 'ACTIVITY', text: L('在步高里站扫码一直没反应，换了位置也不行', 'The code at the Bugaoli stop doesn’t scan, even from another spot') },
    { no: 'CK20261218004', when: L('12月18日', 'Dec 18'), at: L('12月18日 09:12', 'Dec 18 09:12'), status: 'PENDING_MEMBER', cat: 'REFUND', text: L('周六的城市定向退款还没有到账', 'The refund for Saturday’s city orienteering hasn’t arrived') },
    { no: 'CS20261203017', when: L('12月3日', 'Dec 3'), at: L('12月3日 20:41', 'Dec 3 20:41'), status: 'RESOLVED', cat: 'CONTENT', text: L('印章册里少了一枚外滩的章', 'A Bund stamp is missing from my stamp book') },
    { no: 'CS20261121002', when: L('11月21日', 'Nov 21'), at: L('11月21日 11:05', 'Nov 21 11:05'), status: 'CLOSED', cat: 'ACCOUNT', text: L('想把昵称改回来', 'I’d like my old nickname back') },
  ];
  const chip = (s) => `<span class="${STATUS[s][1] ? 'chp g' : 'chp'}">${esc(STATUS[s][0])}</span>`;
  const check = '<svg viewBox="0 0 24 24"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>';
  const copyIcon = '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="8.5" y="8.5" width="11" height="11" rx="2.5"/><path d="M15.5 5.5a2 2 0 00-2-2h-7a3 3 0 00-3 3v7a2 2 0 002 2"/></svg>';
  const valid = (no) => typeof no === 'string' && /^(CS|CK)[A-Za-z0-9_-]{1,22}$/.test(no);

  const list = (state) => {
    const head = `<div class="lt">${L('客服记录', 'Support requests')}</div>`;
    const foot = `<div class="foot"><button class="wbtn" data-push="complaint">${L('写新的反馈', 'New feedback')}</button></div>`;
    if (state === 'signed-out') return head + ui.signedOut({ title: L('登录后查看', 'Sign in to view'), detail: ' ' });
    if (state === 'off') return head + ui.empty({ title: L('客服记录暂不可用', 'Support requests aren’t available'), detail: ' ' });
    if (state === 'loading') return head + '<div class="sk"></div><div class="sk"></div><div class="sk"></div><div class="sk"></div>' + foot;
    if (state === 'error') return head + ui.error({ title: L('客服记录没有加载出来', 'Couldn’t load your support requests'), detail: L('网络开小差了，请稍后重试', 'Connection hiccup. Try again in a moment.') }) + foot;
    if (state === 'empty') return head + ui.empty({ title: L('还没有客服记录', 'No support requests yet'), detail: ' ' }) + foot;
    const rows = ROWS.map((r) => {
      const done = STATUS[r.status][1];
      const label = `${r.text}，${STATUS[r.status][0]}，${r.when}`;
      return `<button type="button" class="tk${done ? ' old' : ''}" data-push="support-requests"${A({ params: { no: r.no } })} aria-label="${esc(label)}"><span class="t">${esc(r.when)}${chip(r.status)}</span><p>${esc(r.text)}</p></button>`;
    }).join('');
    return head + rows + foot;
  };

  const one = (no, state) => {
    if (state === 'loading') return '<div class="sk" style="height:120px"></div><div class="sk" style="height:60px"></div><div class="sk" style="height:104px"></div>';
    if (state === 'error') return ui.error({ title: L('这条记录没有加载出来', 'Couldn’t load this request'), detail: L('网络开小差了，请稍后重试', 'Connection hiccup. Try again in a moment.') });
    if (state === 'signed-out') return ui.signedOut({ title: L('登录后查看', 'Sign in to view'), detail: ' ' });
    const r = ROWS.find((x) => x.no === no);
    if (!r || state === 'missing') return ui.empty({ title: L('没有找到这条记录', 'This request wasn’t found'), detail: ' ' });
    // Only steps that happened. Staff replies are not shown (none on #438), and nothing says when an answer comes.
    const steps = [[L('已提交', 'Submitted'), r.at]];
    if (r.status === 'PENDING_AGENT' && state === 'steps') steps.push([L('处理中', 'In progress'), L('12月22日 15:02', 'Dec 22 15:02')]);
    if (r.status === 'RESOLVED') steps.push([L('已解决', 'Resolved'), L('12月4日 10:30', 'Dec 4 10:30')]);
    if (r.status === 'CLOSED') steps.push([L('已关闭', 'Closed'), L('11月28日 11:05', 'Nov 28 11:05')]);
    const cat = CATEGORY[r.cat];
    return `<div class="say">${esc(r.text)}</div>
      <div class="st">${steps.map(([t, at]) => `<div aria-label="${esc(t + '，' + at)}"><i aria-hidden="true">${check}</i><span>${esc(t)}<small>${esc(at)}</small></span></div>`).join('')}</div>
      <div class="gl">${cat ? `<div class="r">${L('类型', 'Type')}<span class="v">${esc(cat)}</span></div>` : ''}<button type="button" class="r" data-mact="supCopy" data-no="${esc(r.no)}" aria-label="${esc(L('编号', 'Number') + ' ' + r.no)}" aria-describedby="st-sup-hint">${L('编号', 'Number')}<span class="v" data-no-text>${esc(r.no)}</span>${copyIcon}</button></div>
      ${r.status === 'PENDING_MEMBER' ? `<div class="foot"><button class="wbtn" data-push="complaint">${L('写新的反馈', 'New feedback')}</button></div>` : ''}
      <span id="st-sup-hint" hidden>${L('复制编号', 'Copy number')}</span><span class="sr-only" aria-live="polite" id="st-sup-live" style="position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)"></span>`;
  };

  P.page({
    id: 'support-requests', title: '客服记录', area: '我的', route: null,
    bind: (root) => { (root.closest('.screen') || root).classList.add('r5a'); }, // the same paper look as the other settings pages
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'off', 'missing', 'steps'],
    nav: { title: '' },
    render: ({ state, params }) => {
      const no = params && params.no;
      if (valid(no)) {
        const r = ROWS.find((x) => x.no === no);
        const right = r && !['loading', 'error', 'signed-out', 'missing'].includes(state) ? `<div style="display:flex;justify-content:flex-end;padding:0 16px">${chip(r.status)}</div>` : '';
        return `<div class="st-sup">${right}${one(no, state)}</div>`;
      }
      return `<div class="st-sup">${list(state)}</div>`;
    },
  });

  M.act.supCopy = (el) => {
    const no = el.dataset.no; const v = el.querySelector('[data-no-text]');
    try { navigator.clipboard && navigator.clipboard.writeText(no); } catch (e) { /* prototype: clipboard may be blocked */ }
    if (P.haptic) P.haptic('light');
    const live = document.getElementById('st-sup-live'); if (live) live.textContent = L('已复制编号', 'Number copied');
    if (v) { v.textContent = L('已复制', 'Copied'); setTimeout(() => { if (v.isConnected) v.textContent = no; }, 1200); }
  };
})(window.Proto);
