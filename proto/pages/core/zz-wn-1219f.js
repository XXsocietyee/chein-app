/* core · whats-new state owner-1219f (owner round 4, handoff/PROTO-FULL-PASS-1219.md). Cooperative: any lane adds its
   rows from its own folder with P.wn1219f.add('R1', [[zh title, en title, zh detail, en detail, [[id, state], …]], …]);
   at boot the 12-18 index (#/whats-new-1218) gains the state owner-1219f listing every lane's section. */
(function (P) {
  'use strict';
  const esc = P.esc;
  // an array, so lanes that push plain rows ([title, detail, [[id, state], …]]) work too; lanes with a report section use .add
  const W = (P.wn1219f = P.wn1219f || []);
  W.lanes = W.lanes || {}; W.order = W.order || [];
  W.add = W.add || function (lane, rows, report) {
    if (!W.lanes[lane]) { W.lanes[lane] = { rows: [], report: report || '' }; W.order.push(lane); }
    W.lanes[lane].rows.push(...rows); if (report) W.lanes[lane].report = report;
  };
  W.html = () => {
    const en = P.lang && P.lang() === 'en'; const T = (z, e) => (en ? e : z);
    const plain = W.length ? `<div class="wn-sec"><b translate="no">${esc(T('12-19 第四轮 · 其他 lane', '12-19 round 4 · other lanes'))}</b><small translate="no">handoff/PROTO-INTEGRATED-1218-REPORT.md</small></div>${[...W].map(([h, d, links]) => `<div class="wn-row"><div class="wn-h"><b translate="no">${esc(h)}</b></div><p class="wn-fb" translate="no">${esc(d)}</p>${links && links.length ? `<div class="wn-sts">${links.map(([id, st]) => `<button class="wn-st"${P.ui.attrs({ push: id, pstate: st || 'normal' })} translate="no">#/${esc(id)}${st && st !== 'normal' ? '?state=' + esc(st) : ''}</button>`).join('')}</div>` : ''}</div>`).join('')}` : '';
    return plain + W.order.map((k) => { const L = W.lanes[k];
      return `<div class="wn-sec"><b translate="no">${esc(T(`12-19 第四轮 · ${k}`, `12-19 round 4 · ${k}`))}</b><small translate="no">handoff/PROTO-INTEGRATED-1218-REPORT.md § owner-1219f-${esc(k)}</small></div>${L.rows.map(([hz, he, dz, de, links]) => `<div class="wn-row"><div class="wn-h"><b translate="no">${esc(T(hz, he))}</b></div><p class="wn-fb" translate="no">${esc(T(dz, de))}</p>${links && links.length ? `<div class="wn-sts">${links.map(([id, st]) => `<button class="wn-st"${P.ui.attrs({ push: id, pstate: st || 'normal' })} translate="no">#/${esc(id)}${st && st !== 'normal' ? '?state=' + esc(st) : ''}</button>`).join('')}</div>` : ''}</div>`).join('')}`; }).join('');
  };
  const start0 = P.start;
  P.start = function () {
    const d = P.pages['whats-new-1218'];
    if (d && !d._wn1219f) {
      d._wn1219f = true;
      if (!d.states.includes('owner-1219f')) d.states.splice(1, 0, 'owner-1219f');
      const r = d.render;
      d.render = (ctx) => {
        if (ctx.state === 'owner-1219f') return `${W.html()}<div style="height:60px"></div>`;
        const h = r(ctx);
        return ctx.state === 'normal' && (W.order.length || W.length) ? h.replace(/(<p class="wn-intro"[\s\S]*?<\/p>)/, `$1${W.html()}`) : h;
      };
      if (P.stateNames && !P.stateNames['owner-1219f']) P.stateNames['owner-1219f'] = '第四轮 12-19';
    }
    return start0.apply(this, arguments);
  };
})(window.Proto);
