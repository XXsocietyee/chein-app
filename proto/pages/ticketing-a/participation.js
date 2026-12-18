/* ticketing-a: 我的参与 (mycanyu) and 参与详情 (mycanyuinfo → scene-member-participation-detail). */
(function (P) {
  'use strict';
  const A = P.ticketingA;
  const { ui, esc } = P;
  const I = P.icon;
  const on = A.on;

  const XMAS = '路线：静安嘉里中心北二门 → Assemble → 静安寺久光步行街 → 愚园路 → CP 静安东门 起点：JAKC 静安嘉里中心店北二门出来 沿路寻找并拍下 5 棵神秘圣诞树（不透露具体位置），集齐全部 5 棵即可兑换千元礼品。';
  const records = [
    { id: 'c96', name: '圣诞颂歌', state: '已完成', tab: 3, date: '01.03', type: '城市定向', addr: 'JAKC 静安嘉里中心店北二门（静安区南京西路1515号）', img: 'gameplay/cover-9914601.jpg', voucher: true, desc: XMAS, links: true },
    { id: 'c-peak', name: '南京路上的四座高峰', state: '已完成', tab: 3, date: '', type: '城市定向', addr: '上海市黄浦区南京东路—南京西路', img: 'gameplay/xm-sh-peninsula.jpg', voucher: true, desc: '', links: false },
    { id: 'c-ark', name: '海上方舟', state: '已完成', tab: 3, date: '', type: '城市定向', addr: '上海市虹口区提篮桥', img: 'gameplay/xm-sh.jpg', voucher: true, desc: '', links: false },
  ];
  A.records = records;
  let openId = 'c96';

  if (typeof document !== 'undefined' && !document.getElementById('xm-cy')) {
    const st = document.createElement('style');
    st.id = 'xm-cy';
    st.textContent = `
.xm-cy-ref{position:sticky;top:8px;z-index:2;margin:0 auto 8px;width:fit-content;padding:6px 12px;border-radius:100px;background:#2A2A2C;font-size:12px;color:#F8F8F8}
.xm-cy{position:relative;display:flex;justify-content:flex-end;min-height:168px;margin:0 16px 24px;border-radius:16px;background:#1C1C1E;overflow:hidden;cursor:pointer}
.xm-cy img{position:absolute;left:0;top:0;width:216px;height:100%;object-fit:cover}
.xm-cy .tx{position:relative;width:168px;margin:16px 18px 16px 0;padding:12px;box-sizing:border-box}
.xm-cy .st{display:inline-flex;align-items:center;min-height:20px;margin-bottom:4px;padding:0 8px;border-radius:6px;background:#2A2A2C;font:700 12px var(--sys)}
.xm-cy b{display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;font:700 18px/1.25 var(--sysd)}
.xm-cy .m{display:flex;align-items:center;gap:4px;margin-top:6px;color:#C7C7C7;font-size:12px}
.xm-cy .m span{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;min-width:0}
.xm-cy .gh{display:flex;align-items:center;justify-content:center;width:100%;margin-top:10px;height:32px;padding:0 10px;border-radius:8px;border:0;background:#2C2C2E;color:#F8F8F8;font:600 12px var(--sys);cursor:pointer}
.xm-pd-top{margin:8px 16px 12px}
.xm-pd-top b{display:block;font:700 28px/1.15 var(--sysd)}
.xm-pd-badge{display:inline-flex;min-height:24px;margin-bottom:8px;padding:4px 8px;border-radius:8px;background:#D58300;color:#0A0A0A;font:700 12px/1.4 var(--sys)}
.xm-pd-card{margin:0 16px 12px;padding:12px;border-radius:16px;background:#1C1C1E}
.xm-pd-card .row{display:flex;gap:12px;align-items:flex-start}
.xm-pd-card img.cv{width:91px;height:85px;object-fit:cover;border-radius:8px;flex:none;background:#111}
.xm-pd-card .tags{display:flex;flex-wrap:wrap;gap:6px}
.xm-pd-card .tag{display:inline-flex;align-items:center;gap:3px;min-height:22px;padding:0 8px;border-radius:100px;background:#3A3A3C;font:600 12px var(--sys)}
.xm-pd-card .tag.mode{background:#0A84FF;color:#fff}
.xm-pd-card .ds{margin-top:8px;color:#C7C7C7;font-size:13px;line-height:1.45}
.xm-pd-link{display:block;width:calc(100% - 32px);margin:0 16px 10px;padding:16px;border:0;border-radius:16px;background:#1C1C1E;color:#F8F8F8;text-align:left;font:600 16px var(--sys);cursor:pointer}
.xm-pd-rule{display:flex;gap:10px;margin:0 16px 16px;color:#C7C7C7;font-size:14px;line-height:1.5}
.screen[data-page="participation-detail"]{display:flex;flex-direction:column}
.xm-pd-bar{position:sticky;bottom:0;display:flex;flex-direction:column;gap:8px;margin-top:auto;padding:8px 16px 28px;background:#000}
.xm-pd-pair{display:flex;gap:8px}
.xm-pd-play,.xm-pd-contact,.xm-pd-cancel{height:44px;border-radius:10px;font:600 15px var(--sys);cursor:pointer}
.xm-pd-play{flex:1.35;border:0;background:#F8F8F8;color:#0A0A0A}
.xm-pd-contact{flex:1;border:0;background:#3A3A3C;color:#F8F8F8}
.xm-pd-cancel{flex:1;border:1px solid #E5484D;background:transparent;color:#E5484D}
.xm-pd-scan{height:44px;border:0;border-radius:10px;background:#F8F8F8;color:#0A0A0A;font:600 15px var(--sys);cursor:pointer}
#sheet:has(.xm-pd-sheet){background:#1C1C1E!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
#sheet:has(.xm-pd-sheet) .grab{display:none}
.xm-pd-sh{display:flex;align-items:center;justify-content:space-between;height:44px;padding:0 6px 4px}
.xm-pd-sh b{font:600 17px/1 var(--sys)}
.xm-pd-sh button{width:36px;height:36px;border:0;background:none;color:#F8F8F8;display:flex;align-items:center;justify-content:center;cursor:pointer}
.xm-pd-sheet .xm-pd-bar{position:static;background:transparent}
`;
    document.head.appendChild(st);
  }

  function card(r) {
    return `<div class="xm-cy" data-cy="${esc(r.id)}" data-sheet="detail">
      <img src="assets/${r.img}" alt="">
      <div class="tx"><span class="st">${esc(r.state)}</span><b>${esc(r.name)}</b>
        ${r.date ? `<span class="m">${I('calendar', 12)}<span>${esc(r.date)}</span></span>` : ''}
        <span class="m">${I('pin', 12)}<span>${esc(r.type)} · ${esc(r.addr)}</span></span>
        ${r.voucher ? `<button type="button" class="gh"${on({ push: 'ticket-wallet', params: { focusId: r.id } })}>查看报名凭证</button>` : ''}
      </div></div>`;
  }

  function findRec(id) { return records.find((x) => x.id === id) || records[0]; }

  P.page({
    id: 'participation-list', title: '我的参与', area: '票务 · 参与', route: '/subpackageMember/mycanyu/mycanyu',
    states: ['normal', 'detail', 'loading', 'empty', 'filter-empty', 'refreshing', 'error', 'signed-out'],
    nav: { title: '我的参与' },
    sheets: {
      detail: () => ({ html: `<div class="xm-pd-sheet" data-close-own><div class="xm-pd-sh"><button type="button" data-close aria-label="返回">${I('back', 20)}</button><b>参与详情</b><button type="button" data-close aria-label="关闭">${I('xmark', 16)}</button></div>${detailBody(findRec(openId), 'completed')}</div>`, fit: true }),
    },
    render: ({ state }) => {
      const tabs = ui.seg(['全部', '未开始', '进行中', '已完成'], state === 'filter-empty' ? 1 : 0, 'cy');
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看', detail: ' ' });
      if (state === 'loading') return tabs + ui.skeleton('list');
      if (state === 'error') return tabs + ui.error({ title: '参与记录没能打开', detail: ' ', label: '重试' });
      if (state === 'empty') return tabs + ui.artEmpty({ title: '暂无参与记录', fill: true, lg: true });
      if (state === 'filter-empty') return tabs + ui.artEmpty({ title: '当前筛选暂无参与记录', fill: true, lg: true });
      const banner = state === 'refreshing' ? '<div class="xm-cy-ref" role="status">正在更新参与记录…</div>' : '';
      const list = (tab) => {
        const rows = records.filter((r) => !tab || r.tab === tab);
        return rows.length ? rows.map(card).join('') : ui.artEmpty({ title: '当前筛选暂无参与记录', fill: true, lg: true });
      };
      return `${banner}${tabs}<div style="height:12px"></div>${[0, 1, 2, 3].map((t) => ui.pane('cy', t, list(t))).join('')}`;
    },
    bind: (root, ctx) => {
      root.addEventListener('click', (e) => {
        const cardEl = e.target.closest('[data-cy]');
        if (!cardEl || e.target.closest('[data-push]')) return;
        openId = cardEl.dataset.cy;
      });
      if (ctx.state === 'detail') {
        openId = 'c96';
        setTimeout(() => { if (root.isConnected) P.openSheet('detail'); }, 60);
      }
    },
  });

  const cancelDlg = {
    title: '取消报名？',
    msg: '取消后报名资格失效，现金退款和积分返还按本单实际支付记录处理。名额释放，错过后需要重新报名。此操作不可撤销，取消后这张票作废。',
    ok: '取消并退款', cancel: '取消', danger: true,
    then: { toast: '取消请求已受理，请刷新订单查看结果' },
  };

  function detailBody(r, state) {
    const soon = state === 'soon';
    const status = soon || state === 'cancel' ? '未开始' : (state === 'modify' ? '需修改' : r.state);
    const showDesc = r.desc && (state === 'normal' || state === 'completed' || state === 'links' || state === 'entry-error' || state === 'host');
    const showLinks = r.links && (state === 'normal' || state === 'completed' || state === 'links' || state === 'entry-error');
    const extraLink = state === 'links' ? `<button type="button" class="xm-pd-link"${on({ push: 'free-explore' })}>自由探索权益</button>` : '';
    const links = showLinks
      ? `${extraLink}<button type="button" class="xm-pd-link"${on({ push: 'character' })}>我的角色卡</button><button type="button" class="xm-pd-link"${on({ push: 'orient-score' })}>定向成绩</button>`
      : '';
    const entryErr = state === 'entry-error' ? ui.error({ title: '角色卡与成绩入口暂不可用', detail: ' ', label: '重新加载' }) : '';
    const rules = (soon || state === 'cancel')
      ? `<div class="xm-pd-rule">${I('info', 18)}<span>退出与暂停规则：场次开始前 3 天可申请退出，开始后不能退出或暂停，紧急情况请联系客服。</span></div>`
      : '';
    const badge = soon ? '<span class="xm-pd-badge">距离路线开始还剩2天</span>' : '';
    const scan = state === 'host' ? '<button type="button" class="xm-pd-scan" data-toast="正在打开扫码">核验扫码</button>' : '';
    const play = `<button type="button" class="xm-pd-play"${on({ push: 'play-session', params: { id: r.id } })}>开始游戏</button>`;
    const side = state === 'cancel'
      ? `<button type="button" class="xm-pd-cancel"${on({ dialog: cancelDlg })}>取消参与</button>`
      : state === 'modify'
        ? `<button type="button" class="xm-pd-play"${on({ push: 'topic-merchant-apply', params: { id: r.id, mode: '1' } })}>去修改</button>`
        : '<button type="button" class="xm-pd-contact" data-toast="正在打开客服">联系客服</button>';
    return `<div class="xm-pd-top">${badge}<b>${esc(r.name)}</b></div>
      <div class="xm-pd-card"><div class="row"><img class="cv" src="assets/${esc(r.img)}" alt=""><div><div class="tags"><span class="tag mode">${I('pin', 12)}${esc(r.type)}</span><span class="tag">${esc(status)}</span></div>${showDesc ? `<div class="ds">${esc(r.desc)}</div>` : ''}</div></div></div>
      ${links}${entryErr}${rules}<div class="xm-pd-bar">${scan}<div class="xm-pd-pair">${play}${side}</div></div>`;
  }

  P.page({
    id: 'participation-detail', title: '参与详情', area: '票务 · 参与', route: '/subpackageMember/mycanyuinfo/mycanyuinfo',
    states: ['normal', 'completed', 'soon', 'cancel', 'modify', 'host', 'links', 'entry-error', 'loading', 'error', 'missing-param'],
    nav: { title: '参与详情' },
    render: ({ state, params }) => {
      if (state === 'missing-param') return ui.empty({ icon: 'info', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'loading') return '<div class="state-box"><b>参与详情加载中</b></div>';
      if (state === 'error') return ui.error({ title: '参与详情没能打开', detail: ' ', label: '重试' });
      const r = findRec(params && params.id);
      return detailBody(r, state === 'normal' ? 'completed' : state);
    },
  });
})(window.Proto);
