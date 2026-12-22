/* ui-1 lane st-privacy (design/ui1-1222, ui1-settings phones A1 + A4).
   A1: 隐私与定位 keeps its order and rows (icons drawn black and white) and gets the group 你的数据 between the location
       rows and 我的待审媒体: 使用数据 switch, 我的资料副本 (→ my-data-copy, lane st-data-copy), 我同意过的 (→ consent-record).
   A4: new page consent-record — grouped by month, loads more while scrolling, only SOURCE_AVAILABLE rows open the text.
   Server contract (backend draft, not live): /api/privacy/analytics/state|set, /api/compliance/usage-records(?beforeId=),
   /api/compliance/usage-records/request?requestId=, /api/config/features personalDataCopy. The prototype calls nothing. */
(function (P) {
  'use strict';
  const M = P.member;
  if (!M || !P.pages.privacy) return;
  const { ui } = P;
  const I = P.icon;
  const esc = P.esc;
  const L = (zh, en) => M.L(zh, en);
  const S = M.store;

  Object.assign(window.__EN = window.__EN || {}, {
    '你的数据': 'Your data', '使用数据': 'Usage data', '正在发送': 'Sending', '已停止': 'Stopped', '保存在本机，登录后同步': 'Kept on this phone until you sign in',
    '我的资料副本': 'Copy of my data', '我同意过的': 'What I agreed to', '原文未保存': 'Original not kept', '使用数据没有改成，请重试': 'Usage data was not changed. Try again.',
    '重试': 'Try again', '还没有同意记录': 'No agreements yet', '同意记录没有取回': 'Could not load your agreements', '登录后查看同意记录': 'Sign in to see your agreements',
    '没有更早的记录了': 'No earlier records', '正在加载更早的记录': 'Loading earlier records', '原文': 'Original text',
  });

  // stroke icons from the approved phone (ui1-settings A1)
  Object.assign(P.icons, {
    'stp-usage': '<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" d="M5 20v-6M12 20V5M19 20v-9"/>',
    'stp-copy': '<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" d="M12 4v11M7.5 11l4.5 4.5 4.5-4.5M5 20h14"/>',
    'stp-agreed': '<path fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" d="M7 3.5h7l4 4V20.5H7zM10 12.5l2 2 3.5-4"/>',
  });

  if (!document.getElementById('stp-css')) {
    const st = document.createElement('style'); st.id = 'stp-css';
    st.textContent = `
#phone .screen[data-page="privacy"] .cell .ic{background:transparent!important;color:#d1d1d6!important;box-shadow:none!important}
#phone .screen[data-page="privacy"] .toggle.on,#phone .screen[data-page="consent-record"] .toggle.on{background:#fff}
#phone .screen[data-page="privacy"] .toggle.on::after{background:#000}
#phone .stp-saving{opacity:.5;pointer-events:none}
#phone .stp-cs{padding:6px 20px 0}
#phone .stp-cs .m{font-size:13px;color:#98989d;font-weight:600;padding:16px 0 6px}
#phone .stp-cs .e{display:grid;grid-template-columns:46px 1fr 16px;gap:12px;align-items:center;padding:9px 0;min-height:44px;width:100%;background:none;border:0;color:inherit;text-align:left;font:inherit}
#phone .stp-cs button.e{cursor:pointer}#phone .stp-cs button.e:active{transform:scale(.98)}
#phone .stp-cs .pg{width:46px;height:60px;border-radius:7px;background:#e9e9ea;padding:9px 7px 0}
#phone .stp-cs .pg:before{content:"";display:block;height:4px;width:60%;background:#1c1c1e;border-radius:1px;margin-bottom:5px}
#phone .stp-cs .pg i{display:block;height:2px;border-radius:1px;background:#a9a9ad;margin-top:4px}#phone .stp-cs .pg i:last-child{width:62%}
#phone .stp-cs .na .pg{opacity:.35}
#phone .stp-cs b{font-size:16.5px;font-weight:600;display:block}#phone .stp-cs small{color:#98989d;font-size:13px}
#phone .stp-cs .e svg{color:#636366}
#phone .stp-more{text-align:center;color:#98989d;font-size:13px;padding:18px 0 40px}
@media (prefers-reduced-motion:reduce){#phone .stp-cs button.e:active{transform:none}}`;
    document.head.appendChild(st);
  }

  /* ---- state shared by the two pages (prototype only; the app reads the server) ---- */
  const D = (M.stp = M.stp || { usageOn: true, failed: false });

  const usageCell = (state) => {
    const signedOut = state === 'signed-out';
    const on = state === 'usage-off' ? false : D.usageOn;
    const sub = signedOut ? L('保存在本机，登录后同步', 'Kept on this phone until you sign in') : on ? L('正在发送', 'Sending') : L('已停止', 'Stopped');
    return `<div class="cell icon${state === 'usage-saving' ? ' stp-saving' : ''}" id="stp-usage-row"><span class="ic">${I('stp-usage', 18)}</span><div class="tx"><b>${L('使用数据', 'Usage data')}</b><span id="stp-usage-sub">${esc(sub)}</span></div><button class="toggle${on ? ' on' : ''}" id="stp-usage" role="switch" aria-checked="${on}" aria-label="${L('使用数据', 'Usage data')}"></button></div>`;
  };

  // which rows the server offers, per review state
  const dataGroup = (state) => {
    if (state === 'data-server-off') return '';
    const signedOut = state === 'signed-out';
    const rows = [usageCell(state)];
    if (!signedOut && state !== 'copy-off') rows.push(M.rcell({ icon: 'stp-copy', title: L('我的资料副本', 'Copy of my data'), on: { push: 'my-data-copy' } }));
    if (!signedOut && state !== 'consent-off') rows.push(M.rcell({ icon: 'stp-agreed', title: L('我同意过的', 'What I agreed to'), on: { push: 'consent-record' } }));
    const fail = state === 'usage-failed' ? `<div class="pad" style="margin-top:10px"><div class="banner err" style="margin:0">${I('warn', 16)}${L('使用数据没有改成，请重试', 'Usage data was not changed. Try again.')}<button class="link" id="stp-retry" style="margin-left:auto">${L('重试', 'Try again')}</button></div></div>` : '';
    return `<div class="group-title">${L('你的数据', 'Your data')}</div><div class="group">${rows.join('')}</div>${fail}`;
  };

  const base = P.pages.privacy;
  const baseRender = base.render;
  const extra = ['usage-off', 'usage-saving', 'usage-failed', 'copy-off', 'consent-off', 'data-server-off'];
  P.page(Object.assign({}, base, {
    states: base.states.concat(extra),
    render: (ctx) => {
      const st = ctx.state;
      const baseState = extra.includes(st) ? 'normal' : st;
      // the approved phone titles the page like the settings row: 隐私与定位
      const html = baseRender(Object.assign({}, ctx, { state: baseState })).replace('<div class="lt">隐私保护</div>', `<div class="lt">${L('隐私与定位', 'Privacy & location')}</div>`);
      if (st === 'signed-out') return html + `<div style="margin-top:-24px">${dataGroup(st)}</div><div style="height:40px"></div>`;
      const anchor = '<div class="group-title">我的待审媒体</div>';
      if (html.indexOf(anchor) < 0) return html;
      return html.replace(anchor, dataGroup(st) + anchor);
    },
    bind: (root, ctx) => {
      if (base.bind) base.bind(root, ctx);
      const sw = root.querySelector('#stp-usage');
      if (!sw) return;
      const row = root.querySelector('#stp-usage-row');
      const sub = root.querySelector('#stp-usage-sub');
      const signedOut = ctx.state === 'signed-out';
      const apply = (on) => { sw.classList.toggle('on', on); sw.setAttribute('aria-checked', String(on)); if (!signedOut) sub.textContent = on ? L('正在发送', 'Sending') : L('已停止', 'Stopped'); };
      const flip = () => {
        const want = !sw.classList.contains('on');
        apply(want);
        if (signedOut) { D.usageOn = want; return; } // kept on the phone, sent with /set right after sign-in
        row.classList.add('stp-saving');
        setTimeout(() => {
          if (!root.isConnected) return;
          row.classList.remove('stp-saving');
          if (ctx.state === 'usage-failed' || ctx.state === 'usage-saving') { apply(!want); P.toast(L('使用数据没有改成，请重试', 'Usage data was not changed. Try again.')); return; }
          D.usageOn = want;
        }, 700);
      };
      sw.addEventListener('click', (e) => { e.stopPropagation(); flip(); });
      row.addEventListener('click', (e) => { if (e.target === sw) return; flip(); });
      const retry = root.querySelector('#stp-retry');
      if (retry) retry.addEventListener('click', () => P.nav.setState('normal'));
    },
  }));

  /* ============ consent-record · 我同意过的 (app only) ============ */
  P.parents['consent-record'] = 'privacy';
  const RECORDS = [
    { m: '12月', items: [{ t: '漫游定位', v: 2, d: '12月18日', ok: true }, { t: '俱乐部报名须知', v: 1, d: '12月6日', ok: true }] },
    { m: '11月', items: [{ t: '隐私政策', v: 3, d: '11月2日', ok: true }, { t: '用户协议', v: 3, d: '11月2日', ok: true }] },
    { m: '8月', items: [{ t: '隐私政策', v: 2, d: '8月9日', ok: false }] },
  ];
  const OLDER = [{ m: '6月', items: [{ t: '用户协议', v: 2, d: '6月1日', ok: true }, { t: '隐私政策', v: 1, d: '6月1日', ok: false }] }];
  const page = () => `<div class="pg"><i></i><i></i><i></i><i></i></div>`;
  const entry = (r) => {
    const meta = `第 ${r.v} 版 · ${r.d}${r.ok ? '' : ' · 原文未保存'}`;
    if (!r.ok) return `<div class="e na" aria-label="${esc(r.t + '，' + meta)}">${page()}<div><b>${esc(r.t)}</b><small>${esc(meta)}</small></div><span></span></div>`;
    return `<button class="e" data-sheet="stpDoc" data-stp-t="${esc(r.t)}" data-stp-v="${r.v}" aria-label="${esc(r.t + '，' + meta)}">${page()}<div><b>${esc(r.t)}</b><small>${esc(meta)}</small></div>${I('chev', 15)}</button>`;
  };
  const months = (list) => list.map((g) => `<div class="m" role="heading" aria-level="2">${esc(g.m)}</div>${g.items.map(entry).join('')}`).join('');

  P.page({
    id: 'consent-record', title: '我同意过的', area: '我的', route: null,
    states: ['normal', 'loading', 'loading-more', 'end', 'empty', 'error', 'signed-out'],
    nav: { title: '' },
    render: ({ state }) => {
      const head = `<div class="lt">${L('我同意过的', 'What I agreed to')}</div>`;
      if (state === 'signed-out') return head + ui.signedOut({ title: L('登录后查看同意记录', 'Sign in to see your agreements') });
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'error') return head + ui.error({ title: L('同意记录没有取回', 'Could not load your agreements') });
      if (state === 'empty') return head + ui.empty({ icon: 'm-doc', title: L('还没有同意记录', 'No agreements yet') });
      const list = state === 'end' ? RECORDS.concat(OLDER) : RECORDS;
      const foot = state === 'end' ? L('没有更早的记录了', 'No earlier records') : `<span class="spin" aria-hidden="true"></span> ${L('正在加载更早的记录', 'Loading earlier records')}`;
      return `${head}<div class="stp-cs" id="stp-cs">${months(list)}</div><div class="stp-more" id="stp-more" role="status">${foot}</div>`;
    },
    sheets: {
      stpDoc: () => `<h4>${esc(D.docT || '')}</h4><div class="pad gap12"><div class="tiny faint">${esc(L('原文', 'Original text'))} · 第 ${esc(String(D.docV || ''))} 版</div><div class="small" style="line-height:1.6">（服务端 /api/compliance/usage-records/request 返回的当时原文。原型里不放正文。）</div><button class="btn secondary" data-close>关闭</button></div>`,
    },
    bind: (root, { state }) => {
      root.querySelectorAll('button.e[data-stp-t]').forEach((b) => b.addEventListener('click', () => { D.docT = b.dataset.stpT; D.docV = b.dataset.stpV; }, true));
      // load more while scrolling: the first page ends → next page appended once
      if (state !== 'normal' && state !== 'loading-more') return;
      const more = root.querySelector('#stp-more');
      if (!more || !window.IntersectionObserver) return;
      const io = new IntersectionObserver((es) => {
        if (!es.some((e) => e.isIntersecting)) return;
        io.disconnect();
        if (state === 'loading-more') return; // review state: keeps the spinner
        setTimeout(() => { if (root.isConnected) P.nav.setState('end'); }, 800);
      });
      io.observe(more);
    },
  });

  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    'usage-off': '使用数据已关', 'usage-saving': '使用数据保存中', 'usage-failed': '使用数据没改成', 'copy-off': '无资料副本',
    'consent-off': '无同意记录(403)', 'data-server-off': '服务端都没有', 'loading-more': '加载更多', end: '到底了',
  });
})(window.Proto);
