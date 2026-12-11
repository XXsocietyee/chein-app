/* opt-play · 自由探索 station detail parity with the mini-program mode-2 station sheet:
   opening hours (per day, today highlighted), live queue, perks list with use rules, redeem-code sheet with a
   rotating code + brightness hint, and a share-poster button (uses P.poster when another lane provides it). */
(function (P) {
  'use strict';
  const { esc } = P;
  const I = P.icon;
  const css = `
.fe-x{margin-top:16px;display:flex;flex-direction:column;gap:12px}
.fe-x .blk{background:rgba(255,255,255,.05);border-radius:16px;padding:14px}
.fe-x .blk h5{margin:0 0 8px;font:600 13px var(--sys);color:var(--ink2);display:flex;align-items:center;gap:6px}
.fe-hours{display:grid;grid-template-columns:repeat(7,1fr);gap:4px;text-align:center;font-size:12px}
.fe-hours div{padding:6px 0;border-radius:10px;color:var(--ink2)}
.fe-hours div.today{background:rgba(48,209,88,.16);color:#5BE584;font-weight:600}
.fe-hours div.off{text-decoration:line-through;opacity:.6}
.fe-queue{display:flex;align-items:center;gap:12px}
.fe-queue .n{font:800 28px var(--sysd);font-variant-numeric:tabular-nums}
.fe-queue .bar{flex:1;height:8px;border-radius:4px;background:rgba(255,255,255,.1);overflow:hidden}
.fe-queue .bar i{display:block;height:100%;background:#FF9F0A;border-radius:4px}
.fe-perk{display:flex;gap:10px;align-items:flex-start;padding:6px 0}
.fe-perk i{width:26px;height:26px;border-radius:8px;background:rgba(200,16,46,.2);color:#FF6B81;display:grid;place-items:center;flex:0 0 auto;font-style:normal}
.fe-perk b{display:block;font-size:14.5px}.fe-perk span{font-size:12.5px;color:var(--ink2)}
.fe-code{display:flex;flex-direction:column;align-items:center;gap:12px;padding:8px 16px 20px;text-align:center}
.fe-code .qr{width:220px;height:220px;border-radius:20px;background:#fff;color:#000;display:grid;place-items:center;position:relative}
.fe-code .num{font:700 30px var(--mono);letter-spacing:4px;font-variant-numeric:tabular-nums}
.fe-code .bar2{width:220px;height:4px;border-radius:2px;background:rgba(255,255,255,.14);overflow:hidden}
.fe-code .bar2 i{display:block;height:100%;background:#30D158;animation:feCd 30s linear infinite}
@keyframes feCd{from{width:100%}to{width:0}}
@media (prefers-reduced-motion:reduce){.fe-code .bar2 i{animation:none;width:60%}}
`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
  const DAYS = ['一', '二', '三', '四', '五', '六', '日'];
  const today = (new Date().getDay() + 6) % 7;
  const detail = () => `<div class="fe-x">
    <div class="blk"><h5>${I('clock', 14)}营业时间 · 今天 10:00–21:00</h5><div class="fe-hours" role="list">${DAYS.map((d, i) => `<div role="listitem" class="${i === today ? 'today' : ''}${i === 0 ? ' off' : ''}" aria-label="周${d}${i === 0 ? '休息' : ' 10:00 到 21:00'}${i === today ? '，今天' : ''}">${d}<br>${i === 0 ? '休' : '10–21'}</div>`).join('')}</div></div>
    <div class="blk"><h5>${I('people', 14)}现在排队</h5><div class="fe-queue"><span class="n">6</span><div style="flex:1"><div class="bar" role="progressbar" aria-label="排队人数 6，较忙" aria-valuenow="6" aria-valuemax="15"><i style="width:40%"></i></div><div class="tiny faint" style="margin-top:6px">约等 12 分钟 · 较忙（不是很挤）</div></div></div></div>
    <div class="blk"><h5>${I('gift', 14)}本站权益</h5>
      ${[['杯', '手冲一杯', '主题卡包持有人限 1 杯 · 不与店内其他优惠同享'], ['猫', '店猫陪坐', '坐满 20 分钟，店猫芋圆会过来'], ['印', '集章 +1', '体验后卡面盖一枚章']].map(([g, t, d]) => `<div class="fe-perk"><i aria-hidden="true">${g}</i><div><b>${t}</b><span>${d}</span></div></div>`).join('')}
      <div class="tiny faint" style="margin-top:6px">有效期至 1 月 10 日 · 每家店限用一次</div></div>
    <div class="row" style="gap:10px"><button class="btn primary" style="flex:1" data-sheet="feCode">${I('qr', 18)}出示核销码</button><button class="btn secondary" style="flex:0 0 52px;padding:0" aria-label="生成分享海报" data-fe-poster>${I('share', 20)}</button></div>
  </div>`;
  const start = P.start;
  P.start = function () {
    const d = P.pages['fe-play'];
    if (d && d.sheets && d.sheets.feStation) {
      const orig = d.sheets.feStation;
      d.sheets.feStation = (c) => { const r = orig(c); const html = typeof r === 'string' ? r : r.html; return html.replace(/(<\/div><\/div>)\s*$/, detail() + '$1'); };
      d.sheets.feCode = () => `<h4>出示给店员扫</h4><div class="fe-code"><div class="qr" role="img" aria-label="核销二维码，每 30 秒刷新">${I('qr', 170)}</div><div class="num" aria-label="核销码 4 8 2 9 1 7">482 917</div><div class="bar2" aria-hidden="true"><i></i></div><div class="tiny faint">每 30 秒刷新 · 已自动调亮屏幕</div><button class="btn secondary" data-toast="已添加到 Apple 钱包">添加到 Apple 钱包</button></div>`;
      const ob = d.bind;
      d.bind = function (root, ctx) { if (ob) ob.call(this, root, ctx); };
    }
    document.addEventListener('click', (e) => {
      const b = e.target.closest('[data-fe-poster]'); if (!b) return;
      e.stopPropagation();
      const opts = { title: '自由探索 · 城市附近发现', sub: '一只猫咖啡 · 第一章', img: 'assets/fe-night.jpg', kind: 'station' };
      if (P.poster) P.poster(opts); else P.toast('海报生成中…');
    });
    return start.apply(this, arguments);
  };
})(window.Proto);
