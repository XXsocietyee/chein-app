/* Bet 3 · 常客 (Local Legend): the player with the most visits to a station or merchant in a rolling 90 days.
   Rule copied from Strava Local Legend: most efforts in the last 90 days regardless of speed, older visits drop out,
   only public check-ins count, opt-out from the board or from privacy settings, a new place shows "fewer than 90
   days of data". Ours counts at most one visit per day. A merchant can attach a perk.
   Also adds the 常客 row to the existing station card (poi-detail), without changing anything else on it. */
(function (P) {
  'use strict';
  const X = P.bcc; const { esc, I, at } = X;
  const ui = P.ui;
  P.icons['bc-laurel'] = '<path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" d="M7 20c-3-3-4-8-2-13M17 20c3-3 4-8 2-13M5 15c1.6.2 2.8-.4 3.4-1.6M4.3 11c1.5.4 2.8 0 3.6-1M5 7c1.2.6 2.4.5 3.3-.3M19 15c-1.6.2-2.8-.4-3.4-1.6M19.7 11c-1.5.4-2.8 0-3.6-1M19 7c-1.2.6-2.4.5-3.3-.3"/><path fill="currentColor" d="m12 7 1.5 3 3.3.5-2.4 2.3.6 3.2-3-1.6-3 1.6.6-3.2-2.4-2.3 3.3-.5z"/>';

  const ST = { name: '老建筑咖啡', sub: '营业中 · 10:00–22:00', no: '城市据点 · 第 12 号', img: 'assets/flavor-tour.jpg' };
  const BOARD = [['小鹿', 9], ['阿柚', 7], ['Momo', 6], ['探索者', 4], ['老周', 3]];
  const pre = {
    normal: { me: 4, top: 9, legend: '小鹿' }, legend: { me: 10, top: 10, legend: '探索者', second: 8 }, merchant: { me: 0, top: 9, legend: '小鹿' },
    new: { me: 2, top: 3, legend: 'Momo', days: 34 }, none: { me: 0, top: 0, legend: '' }, 'opted-out': { me: 4, top: 9, legend: '小鹿', out: true }, place: { me: 4, top: 9, legend: '小鹿', place: true },
  };
  const weeks = (n, seed) => { const w = Array.from({ length: 13 }, (_, i) => (Math.sin(i * 1.7 + seed) + 1.1)); const sum = w.reduce((a, b) => a + b, 0); return w.map((v) => (n ? (v / sum) * n : 0)); };

  P.page({
    id: 'station-legend', title: '常客', area: '俱乐部 · 聚会（新）', route: null,
    states: ['normal', 'legend', 'merchant', 'place', 'new', 'none', 'opted-out'],
    nav: ({ state }) => ({ title: '', clear: true, right: state === 'merchant' ? [] : [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '退出常客榜', destructive: true, dialog: { title: '退出常客榜？', msg: '退出后你的到访不再计入任何地点的常客榜。之后重新加入，只从加入那天开始算。', ok: '退出', danger: true, alert: true, then: X.then({ state: 'opted-out', toast: '已退出常客榜' }) } }, { t: '常客怎么算', sheet: 'lg-rule' }, { t: '隐私设置', push: 'privacy' }] } } }] }),
    render: ({ state }) => {
      const d = pre[state] || pre.normal;
      const place = d.place;
      const name = place ? '外白渡桥' : ST.name;
      const head = `<div class="bc-lg-cover" style="background-image:url(${place ? 'assets/fe-night.jpg' : ST.img})"></div>
        <div class="bc-lg-id"><b>${name}</b><span class="g">${place ? '全天开放' : ST.sub}</span><small>${place ? '城市据点 · 第 3 号' : ST.no}</small></div>`;
      if (state === 'none') return head + `<div class="bc-lg-card"><div class="bc-lg-t"><span class="lau">${I('bc-laurel', 26)}</span><b>还没有常客</b></div><p class="bc-p0">近 90 天还没有人在这里签到。来一次，你就是第一位常客。</p></div>${X.note('info', '每天最多算一次到访，快慢不影响。')}`;
      if (state === 'merchant') {
        return head + `<div class="bc-lg-card"><div class="bc-lg-t"><span class="lau">${I('bc-laurel', 26)}</span><b>本店常客 · ${d.legend}</b><span class="n">${d.top} 次</span></div><p class="bc-p0">近 90 天到店次数最多的玩家。你可以给常客一份福利，让熟客更愿意再来。</p></div>
          <div class="group-title">常客福利</div><div class="group">${ui.cell({ icon: 'gift', title: '每月一杯手冲', sub: '到店出示常客卡 · 本月已兑换 1 次', on: { sheet: 'lg-perk' } })}${ui.cell({ title: '只给本店常客', toggle: true })}</div>
          <div class="group-foot">福利由你提供，城瘾不收费。常客换人时，福利自动给新常客。</div>
          <div class="bc-hd"><b>近 90 天到店</b><span>42 人</span></div>${board(d, false)}<div class="spacer"></div>`;
      }
      const isMe = d.legend === '探索者';
      const pct = (n) => (d.top ? Math.round((n / d.top) * 100) : 0);
      const wl = weeks(isMe ? d.second : d.top, 1), wm = weeks(d.me, 3); const hmax = Math.max.apply(null, wl.concat(wm)) || 1;
      const card = d.out
        ? `<div class="bc-lg-card"><div class="bc-lg-t"><span class="lau">${I('bc-laurel', 26)}</span><b>常客 · ${d.legend}</b><span class="n">${d.top} 次</span></div><p class="bc-p0">你已退出常客榜，你的到访不计入。</p><button class="btn secondary"${at({ state: 'normal' })}>重新加入</button></div>`
        : `<div class="bc-lg-card${isMe ? ' me' : ''}"><div class="bc-lg-t"><span class="lau">${I('bc-laurel', 26)}</span><b>${isMe ? '你是这里的常客' : `常客 · ${d.legend}`}</b><span class="n">${d.top} 次</span></div>
          <div class="bc-lg-bars"><div><span>${isMe ? '第二名' : esc(d.legend)}</span><i style="--w:${pct(isMe ? d.second : d.top)}%"></i><b>${isMe ? d.second : d.top}</b></div><div class="me"><span>你自己</span><i style="--w:${pct(d.me)}%"></i><b>${d.me}</b></div></div>
          <p class="bc-p0">${isMe ? '保持领先就一直是常客。90 天前的到访会自动移出。' : `再来 ${d.top - d.me + 1} 次，你就是这里的常客。`}</p>
          <div class="bc-lg-chart" aria-label="近 13 周到访">${wl.map((v, i) => `<div><i class="l" style="--h:${Math.round((v / hmax) * 80)}px"></i><i class="m" style="--h:${Math.round((wm[i] / hmax) * 80)}px"></i></div>`).join('')}</div>
          <div class="bc-lg-leg"><span><i class="l"></i>${isMe ? '第二名' : '常客'}</span><span><i class="m"></i>你自己</span><span class="r">近 13 周</span></div></div>`;
      const perk = place ? '' : `<div class="bc-perk"${at({ sheet: 'lg-card' })} role="button"><span class="ic">${I('gift', 20)}</span><div><b>常客福利 · 每月一杯手冲</b><span>由「${ST.name}」提供 · ${isMe ? '出示常客卡领取' : '成为常客后可领'}</span></div>${I('chev', 14)}</div>`;
      return `${head}${d.days ? `<div class="bc-banner">${I('info', 18)}<div><b>这个据点开放 ${d.days} 天</b><span>数据不足 90 天，只算开放以来的到访。</span></div></div>` : ''}${card}${perk}
        <div class="bc-hd"><b>近 90 天到访</b><button class="link small"${at({ sheet: 'lg-rule' })}>怎么算</button></div>${board(d, !d.out)}
        ${X.note('lock', '只算公开的签到。不想上榜，可以在 … 里退出常客榜。')}<div class="spacer"></div>`;
    },
    sheets: {
      'lg-rule': () => `<h4>常客怎么算</h4><div class="bc-rules">${[['clock', '近 90 天到访次数最多的人是常客，90 天前的到访会自动移出。'], ['check', '每天最多算一次，快慢、停留多久都不影响。'], ['pin', '到访 = 在据点 50 米内签到或完成这里的任务。'], ['lock', '只算公开的签到。退出常客榜后你的到访不计入。'], ['gift', '商家可以给常客一份福利，由商家提供。']].map(([ic, t]) => `<div>${I(ic, 18)}<span>${t}</span></div>`).join('')}</div><div class="pad"><button class="btn primary" data-close>知道了</button></div>`,
      'lg-card': () => `<h4>常客卡</h4><div class="bc-lgc"><span class="lau">${I('bc-laurel', 34)}</span><b>${ST.name} · 常客</b><span>探索者 · 有效到被超过为止</span><div class="qr">${I('qr', 110)}</div><small>到店出示给店员 · 每月一杯手冲</small></div><div class="pad"><button class="btn primary" data-close>知道了</button></div>`,
      'lg-perk': () => ({ tall: true, title: '常客福利', sub: ST.name, html: `<div class="bc-pad gap12"><div class="field"><label>福利内容</label><textarea maxlength="40">每月一杯手冲</textarea></div>
        <div class="bc-f"><label>每月可领</label>${ui.seg(['1 次', '2 次', '不限'], 0)}</div>
        <p class="legal-pin">福利由商家自行提供和兑现，城瘾不参与结算。不能设置成「分享后才能领」。</p><button class="btn primary"${at({ toast: '福利已保存' })}>保存</button></div>` }),
    },
  });
  function board(d, me) {
    const rows = d.legend === '探索者' ? [['探索者', 10], ['小鹿', 8], ['阿柚', 7], ['Momo', 6], ['老周', 3]] : d.days ? [['Momo', 3], ['探索者', 2], ['阿柚', 1]] : BOARD;
    return `<div class="group bc-gl">${rows.filter((r) => !(d.out && r[0] === '探索者')).map(([n, v], i) => `<div class="cell${me && n === '探索者' ? ' bc-me' : ''}"><b class="bc-rk">${i + 1}</b><img class="avatar" src="${n === '探索者' ? 'assets/avatar.jpg' : X.AV[i % 3]}" width="34" height="34" alt=""><div class="tx"><b>${esc(n)}${i === 0 ? ` <span class="bc-lau-s">${I('bc-laurel', 14)}</span>` : ''}</b></div><span class="val">${v} 次</span></div>`).join('')}</div>`;
  }

  /* the 常客 row on the existing station card (poi-detail) */
  const poi = P.pages['poi-detail'];
  if (poi && !poi.__bcLegend) {
    poi.__bcLegend = true;
    const base = poi.render;
    poi.render = (ctx) => {
      const html = base(ctx);
      const hook = '<div style="margin:0 16px 22px"><div style="font:700 17px var(--sysd);margin-bottom:10px">店铺相册';
      if (typeof html !== 'string' || html.indexOf(hook) < 0) return html;
      const rowHtml = `<div class="bc-poi-lg"${at({ push: 'station-legend' })} role="button" aria-label="常客：小鹿 9 次，你 4 次"><span class="lau">${I('bc-laurel', 22)}</span><div><b>常客 · 小鹿</b><span>你：4 次 · 常客：9 次 · 近 90 天</span></div>${I('chev', 14)}</div>`;
      return html.replace(hook, rowHtml + hook);
    };
  }

  const st = document.createElement('style');
  st.textContent = `
.bc-lg-cover{height:220px;background:center/cover;-webkit-mask:linear-gradient(#000 60%,transparent);mask:linear-gradient(#000 60%,transparent)}
.bc-lg-id{margin:-40px 20px 0;position:relative;display:flex;flex-direction:column;gap:2px}
.bc-lg-id b{font:700 26px var(--sysd)}.bc-lg-id .g{color:#5BE584;font-size:14px}.bc-lg-id small{color:#8E8E93;font-size:12px}
.bc-lg-card{margin:16px;padding:16px;border-radius:22px;background:#1C1C1E;display:flex;flex-direction:column;gap:12px}
.bc-lg-card.me{background:linear-gradient(160deg,#3A2E10,#1C1C1E 60%)}
.bc-lg-t{display:flex;align-items:center;gap:10px}.bc-lg-t b{flex:1;font:700 18px var(--sysd)}.bc-lg-t .n{color:var(--ink2);font:600 15px var(--sys)}
.lau{color:#FFD60A;display:inline-grid;place-items:center}
.bc-p0{margin:0;color:var(--ink2);font-size:14px;line-height:1.5}
.bc-lg-bars{display:flex;flex-direction:column;gap:8px}
.bc-lg-bars>div{display:grid;grid-template-columns:64px 1fr 28px;align-items:center;gap:10px;font-size:13px;color:var(--ink3)}
.bc-lg-bars i{height:10px;border-radius:5px;background:#3A3A3C;position:relative;overflow:hidden}
.bc-lg-bars i::after{content:"";position:absolute;inset:0 auto 0 0;width:var(--w);background:#8E8E93;border-radius:5px;animation:bc-grow .8s var(--ease) both}
.bc-lg-bars .me i::after{background:#fff}.bc-lg-bars b{color:var(--ink);text-align:right}
@keyframes bc-grow{from{width:0}}
.bc-lg-chart{display:grid;grid-template-columns:repeat(13,1fr);gap:4px;align-items:end;height:90px}
.bc-lg-chart div{display:flex;gap:1px;align-items:end;justify-content:center;height:100%}
.bc-lg-chart i{width:45%;height:max(3px,var(--h));border-radius:2px}.bc-lg-chart i.l{background:#636366}.bc-lg-chart i.m{background:#fff}
.bc-lg-leg{display:flex;gap:14px;font-size:12px;color:#8E8E93}.bc-lg-leg i{display:inline-block;width:8px;height:8px;border-radius:2px;margin-right:5px}.bc-lg-leg i.l{background:#636366}.bc-lg-leg i.m{background:#fff}.bc-lg-leg .r{margin-left:auto}
.bc-perk,.bc-poi-lg{display:flex;align-items:center;gap:12px;margin:0 16px;padding:14px;border-radius:20px;background:#1C1C1E;cursor:pointer}
.bc-perk .ic{width:36px;height:36px;border-radius:18px;background:rgba(255,214,10,.16);color:#FFD60A;display:grid;place-items:center;flex:0 0 auto}
.bc-perk div,.bc-poi-lg div{flex:1;display:flex;flex-direction:column;gap:2px}.bc-perk b,.bc-poi-lg b{font-size:15px}.bc-perk span:not(.ic),.bc-poi-lg span:not(.lau){font-size:12.5px;color:#8E8E93}
.bc-perk>svg,.bc-poi-lg>svg{color:#636366}
.bc-poi-lg{margin:0 16px 22px}
.bc-rk{width:18px;text-align:center;font:700 15px var(--sysd);color:var(--ink3)}
.bc-me{background:rgba(255,255,255,.06)}
.bc-lau-s{color:#FFD60A;vertical-align:-2px;display:inline!important}
.bc-rules{display:flex;flex-direction:column;gap:12px;padding:0 20px 16px}.bc-rules div{display:flex;gap:10px;font-size:14.5px;line-height:1.45;color:var(--ink2)}.bc-rules svg{flex:0 0 auto;margin-top:2px;color:var(--ink3)}
.bc-lgc{margin:0 20px 16px;padding:22px 16px;border-radius:24px;background:linear-gradient(160deg,#3A2E10,#1C1C1E);display:flex;flex-direction:column;align-items:center;gap:6px;text-align:center}
.bc-lgc b{font:700 19px var(--sysd)}.bc-lgc>span:not(.lau){color:var(--ink3);font-size:13px}.bc-lgc small{color:#8E8E93;font-size:12px}
.bc-lgc .qr{margin:10px 0 4px;width:140px;height:140px;border-radius:18px;background:#fff;color:#000;display:grid;place-items:center}
.phone.reduce-motion .bc-lg-bars i::after{animation:none}
@media (prefers-reduced-motion: reduce){.bc-lg-bars i::after{animation:none}}
`;
  document.head.appendChild(st);
})(window.Proto);
