/* City switch (owner 12-12): a small bottom sheet, not a full page. Current location, recent, hot cities;
   "全部城市" still opens the full A–Z list for anything else. */
(function (P) {
  const hs = P.data.hs || {}; const short = (c) => c.replace(/市$/, '');
  P.sheets = P.sheets || {};
  P.sheets.citySheet = () => {
    const cur = hs.city || '上海市'; const rec = (hs.recent || ['杭州市', '苏州市']).filter((c) => c !== cur).slice(0, 3);
    const chip = (c) => `<button class="cs-chip${c === cur ? ' on' : ''}" data-cs="${c}">${short(c)}</button>`;
    return { fit: true, html: `<h4>切换城市</h4><div class="pad cs">
      <button class="cs-loc" data-cs="上海市">${P.icon('gps', 18)}<span><b>上海市</b><small>当前定位</small></span>${cur === '上海市' ? P.icon('check', 18) : ''}</button>
      ${rec.length ? `<div class="cs-h">最近访问</div><div class="cs-row">${rec.map(chip).join('')}</div>` : ''}
      <div class="cs-h">热门城市</div><div class="cs-row">${(hs.hotCities || ['上海市', '北京市', '杭州市', '成都市', '广州市', '深圳市']).map(chip).join('')}</div>
      <button class="rv-btn" style="margin-top:18px" data-cs-all>全部城市</button></div>` };
  };
  const st = document.createElement('style');
  st.textContent = `.cs{padding-bottom:22px}.cs-loc{width:100%;display:flex;align-items:center;gap:12px;padding:14px 16px;border:0;border-radius:18px;background:rgba(255,255,255,.08);color:#fff;text-align:left;cursor:pointer}.cs-loc span{flex:1}.cs-loc b{display:block;font:600 16px var(--sys)}.cs-loc small{font-size:13px;color:var(--ink3)}
.cs-h{font:600 13px var(--sys);color:var(--ink3);margin:18px 2px 10px}.cs-row{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.cs-chip{height:44px;border-radius:22px;border:0;background:rgba(255,255,255,.08);color:#fff;font:600 15px var(--sys);cursor:pointer}.cs-chip.on{background:#F8F8F8;color:#000}`;
  document.head.appendChild(st);
  document.addEventListener('click', (e) => {
    if (e.target.closest('[data-cs-all]')) { P.closeOverlays(); setTimeout(() => P.nav.push('city-picker'), 280); return; }
    const b = e.target.closest('[data-cs]'); if (!b) return;
    const c = b.dataset.cs; hs.recent = [c].concat((hs.recent || []).filter((x) => x !== c)).slice(0, 4); hs.city = c; P.data.me.city = short(c);
    document.querySelectorAll('[data-push="city-picker"], [data-sheet="citySheet"]').forEach((x) => { const t = [...x.childNodes].find((n) => n.nodeType === 3 && n.textContent.trim()); if (t) t.textContent = short(c) + ' '; });
    P.closeOverlays(); P.toast('已切换到' + short(c));
  });
  // every city button opens the small sheet instead of pushing the full page
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-push="city-picker"]'); if (!b || b.closest('#sheet')) return;
    e.stopPropagation(); e.preventDefault(); P.openSheet('citySheet');
  }, true);
})(window.Proto);
