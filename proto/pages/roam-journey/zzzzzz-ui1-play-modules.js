/* ui-1 · lane play-modules (design/ui1-1222 section C, modules C1 + C2) on 本局战报 (journey-report).
   Loads after zzzzz-ui1-run-report.js and wraps its render; the page file is not edited.
   C1 你走过的路: rows from the server's decision log (PlayBranchHistoryLog), the player's own choices only, with time.
      No log → no module (state no-branches).
   C2 附近还有一条: one route that can still be joined, nearest to the last stop, distance in metres, only when the
      server feature finishNearbyRoute is on (state nearby-off). No position → measured from the last completed stop
      (state nearby-from-stop). Nothing found → no module. Not shown while the run is in progress.
   Sample values below are the design's; live values come from the server only. */
(function (P) {
  'use strict';
  const def = P.pages['journey-report']; if (!def || def.__playModules) return;
  def.__playModules = true;
  const esc = P.esc; const at = P.ui.attrs;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh); // sentences other pages also show stay out of the shared dictionary

  const CHOICES = [['永嘉路红砖街角', '14:02'], ['跟着喂猫的人', '14:26'], ['步高里牌楼', '15:16']];
  const NEARBY = { title: '外滩夜行', cover: 'assets/fe-night.jpg', metres: 600 };

  const css = `
.jr1-wy{margin:10px 16px 0;background:#141416;border-radius:16px;padding:4px 14px}
.jr1-wy div{display:flex;gap:12px;align-items:center;padding:11px 0;font-size:15px;position:relative;min-height:44px;box-sizing:border-box}
.jr1-wy i{width:10px;height:10px;border-radius:50%;background:#fff;flex:0 0 auto}
.jr1-wy div+div i:before{content:"";position:absolute;left:4px;top:-13px;width:2px;height:28px;background:#48484a}
.jr1-wy em{margin-left:auto;font-style:normal;color:#98989d;font-size:13px;font-variant-numeric:tabular-nums}
.jr1-nx{display:block;width:calc(100% - 32px);margin:10px 16px 0;min-height:150px;border:0;padding:0;border-radius:18px;position:relative;overflow:hidden;background:#141416 center/cover;color:#fff;text-align:left;font-family:inherit;cursor:pointer}
.jr1-nx.ph:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 30%,rgba(0,0,0,.85))}
.jr1-nx.np{min-height:64px}
.jr1-nx span{position:absolute;left:14px;right:14px;bottom:12px;z-index:2}
.jr1-nx b{font-size:18px;font-weight:700;display:block}.jr1-nx small{font-size:13px;color:#d1d1d6;font-variant-numeric:tabular-nums}
`;
  const st = document.createElement('style'); st.id = 'jr1-mods-css'; st.textContent = css; document.head.appendChild(st);

  Object.assign(window.__EN = window.__EN || {}, {
    // only sentences new to the shared dictionary (window.__EN is global)
    '附近还有一条': 'Another route nearby', '外滩夜行': 'Bund Night Walk',
    '跟着喂猫的人': 'Follow the cat feeder', '离你 600 米': '600 m from you', '离最后一站 600 米': '600 m from your last stop',
  });
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { 'no-branches': '无岔路 · 不显示你走过的路', 'nearby-off': '附近推荐关闭', 'nearby-from-stop': '无定位 · 从最后一站量' });
  ['no-branches', 'nearby-off', 'nearby-from-stop'].forEach((s) => { if (!def.states.includes(s)) def.states.splice(def.states.indexOf('loading'), 0, s); });

  const c1 = (state) => (state === 'no-branches' ? '' : `<div class="jr1-gh">${L('你走过的路', 'The way you went')}</div><div class="jr1-wy">${(state === 'in-progress' ? CHOICES.slice(0, 2) : CHOICES).map(([n, t]) => `<div><i aria-hidden="true"></i>${esc(n)}<em>${esc(t)}</em></div>`).join('')}</div>`);
  const c2 = (state) => {
    if (state === 'in-progress' || state === 'nearby-off') return '';
    const dist = state === 'nearby-from-stop' ? `离最后一站 ${NEARBY.metres} 米` : `离你 ${NEARBY.metres} 米`;
    const cover = NEARBY.cover ? ` style="background-image:url(${NEARBY.cover})"` : '';
    return `<div class="jr1-gh">附近还有一条</div><button type="button" class="jr1-nx${NEARBY.cover ? ' ph' : ' np'}"${cover}${at({ push: 'activity-detail' })} aria-label="${esc(NEARBY.title + '，' + dist)}"><span><b>${esc(NEARBY.title || L('附近路线', 'Nearby route'))}</b><small>${esc(dist)}</small></span></button>`;
  };

  const MARK = '<div style="height:40px"></div><div class="cta">';
  const base = def.render;
  def.render = (ctx) => {
    const html = base(ctx);
    if (typeof html !== 'string' || !html.includes(MARK)) return html; // loading / error / signed out / missing: no modules
    return html.replace(MARK, c1(ctx.state) + c2(ctx.state) + MARK);
  };
})(window.Proto);
