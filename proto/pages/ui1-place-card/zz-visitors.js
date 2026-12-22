/* ui-1 · lane play-modules (design/ui1-1222 section C, module C3) — 地点卡 · 谁来过.
   Wraps place-card's render (place-card.js is not edited). POST /api/roam/shop/visitors (sourceType 1 = roam point):
   at most 5 pictures plus the total. 0 people or a read error → no module, the card is unaffected
   (state no-visitors). Only for a place that has a roam source id (param `roam`; state minimal has none).
   The faces here are grey letter discs from the design, not pictures of real people. */
(function (P) {
  'use strict';
  const def = P.pages['place-card']; if (!def || def.__visitors) return;
  def.__visitors = true;
  const esc = P.esc;
  const SAMPLE = { roam: '88', faces: ['柚', '周', '南', '陈'], total: 12 };

  if (!document.getElementById('plc-fcs-style')) {
    const st = document.createElement('style');
    st.id = 'plc-fcs-style';
    st.textContent = `
.plc-fcs{display:flex;align-items:center;padding:12px 16px 0;font-size:14px;min-height:44px}
.plc-fcs i{width:32px;height:32px;border-radius:50%;margin-right:-8px;border:2px solid #161618;background:#3a3a3c;font-style:normal;font-size:13px;font-weight:600;display:flex;align-items:center;justify-content:center;flex:0 0 auto;background-size:cover;background-position:center}
.plc-fcs span{margin-left:18px;color:#d1d1d6;font-variant-numeric:tabular-nums}
`;
    document.head.appendChild(st);
  }
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, { 'no-visitors': '0 人来过或读取失败' });
  if (!def.states.includes('no-visitors')) def.states.push('no-visitors');
  if (window.__EN) Object.assign(window.__EN, { '12 人来过': '12 people were here' });

  const module = (ctx) => {
    const params = ctx.params || {};
    const roam = 'roam' in params ? params.roam : SAMPLE.roam;
    if (ctx.state === 'no-visitors' || ctx.state === 'minimal' || !(+roam > 0)) return '';
    const faces = SAMPLE.faces.slice(0, 5);
    const label = `${SAMPLE.total} 人来过`;
    return `<div class="plc-fcs" role="group" aria-label="${esc(label)}">${faces.map((f) => `<i aria-hidden="true">${esc(f)}</i>`).join('')}<span>${esc(label)}</span></div>`;
  };

  const MARK = '<div class="plc-bs">';
  const base = def.render;
  def.render = (ctx) => {
    const html = base(ctx);
    if (typeof html !== 'string' || !html.includes(MARK)) return html;
    return html.replace(MARK, module(ctx) + MARK);
  };
})(window.Proto);
