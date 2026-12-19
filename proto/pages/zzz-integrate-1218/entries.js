/* 12-18 integration: entry points from existing pages into the new (pending) pages, where each would live in the app.
   Every entry added here carries class rv-entry; any existing-page element that pushes to a new pending page (these
   entries plus the ones the lanes added: stamp album card, monthly recap rows, play-recap button, poi-detail Local
   Legend row) gets an orange dashed outline in review mode only (body.rv-mode — off in ?phone clean shots unless
   &review=1). Remove this file to drop all added entries.
   Added here:
   - roam (漫游护照 tab)   → passport-sets   first tile in the passport row
   - collection-book       → sc-collection   row on top of 收集册 (moved off 我的 on 12-19 so 我的 keeps its pre-12-18 layout)
   - club-detail           → next meetup (topic-detail via=session, member 新增 block), club-calendar, club-event invite  rows above the tabs
   - template (发布 tab)    → merchant view only (?state=merchant…) → sc-merchant-home; the default 发布 tab is untouched
   12-19 owner feedback: the creators feature (mini-template, walk-record, template-fork, creator-page) was removed, with its
   rows on 发布 / 我的 / 主题详情; those three pages are back to their pre-12-18 layout.
   - template-editor       → station-reveal  扫码 · 显形 section under 参与方式
   - scan-entry            → ar-reveal       fourth button next to 模拟扫码 / 相册 / 输入编号 */
(function (P) {
  'use strict';
  const at = P.ui.attrs;
  const esc = P.esc;
  const I = P.icon;
  const T = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const NEW = () => `<i class="rv-new-tag" translate="no">${T('新', 'NEW')}</i>`;
  const cell = (o) => `<div class="cell icon rv-entry"${at(Object.assign({ push: o.push }, o.params ? { params: o.params } : {}, o.pstate ? { pstate: o.pstate } : {}))} role="button"><span class="ic" style="background:${o.tint}">${I(o.icon, 18)}</span><div class="tx" translate="no"><b>${esc(o.t)}${NEW()}</b><span>${esc(o.s)}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
  const group = (cells, cls) => `<div class="group rv-entry-group${cls ? ' ' + cls : ''}">${cells.join('')}</div>`;

  function wrap(id, fn) {
    const d = P.pages[id]; if (!d || d.__rv1218) return;
    d.__rv1218 = true;
    const r0 = d.render;
    d.render = function (ctx) {
      const h = r0.call(this, ctx);
      if (typeof h !== 'string') return h;
      try { return fn(h, ctx) || h; } catch (e) { console.error('rv-1218 entry', id, e); return h; }
    };
  }
  const before = (h, needle, add) => { const i = h.indexOf(needle); return i < 0 ? h : h.slice(0, i) + add + h.slice(i); };
  const after = (h, needle, add) => { const i = h.indexOf(needle); return i < 0 ? h : h.slice(0, i + needle.length) + add + h.slice(i + needle.length); };

  // 漫游 · 漫游护照: seasonal stamps tile first in the passport row
  wrap('roam', (h) => after(h, '<div class="xcx-row">', `<button class="xcx-tile rv-entry" aria-label="${esc(T('季节印章 · 新', 'Seasonal stamps · new'))}"${at({ push: 'passport-sets' })}><span class="xcx-box rv-tile-box"><img class="stamp" src="assets/roam-journey/passport/stamp.png" alt="">${NEW()}</span><em translate="no">${esc(T('季节印章', 'Seasonal stamps'))}</em></button>`));

  // 收集册: city collection (open question: 5th deck vs row; kept off 我的 so 我的 stays as before 12-18)
  wrap('collection-book', (h, ctx) => {
    if (ctx.state !== 'normal') return h;
    return group([cell({ push: 'sc-collection', icon: 'star', tint: '#D6B25E', t: T('我的城市收藏', 'My city collection'), s: T('到店在 AR 里找到的招牌收藏品', 'Signature collectibles found in shops in AR') })], 'rv-cb') + h;
  });

  // 俱乐部详情: next meetup + club calendar above the tabs
  wrap('club-detail', (h, ctx) => {
    if (/^(loading|error|gone|signed-out)$/.test(ctx.state)) return h;
    return before(h, '<div class="clubs-a-tabs"', group([
      // members open a meetup in the existing 主题详情 (topic/index, via=session) with the clubs lane's 新增 block
      cell({ push: 'topic-detail', params: { via: 'session' }, pstate: 'club-session', icon: 'calendar', tint: '#FF453A', t: T('下一场聚会 · 外滩夜行', 'Next meetup · Bund night walk'), s: T('周六 19:30 · 老码头东门 · 签到、找队友', 'Sat 19:30 · Old Dock east gate · check in, find teammates') }),
      cell({ push: 'club-calendar', icon: 'calendar', tint: '#0A84FF', t: T('俱乐部日历', 'Club calendar'), s: T('订阅到 iOS 日历', 'Subscribe in iOS Calendar') }),
      cell({ push: 'club-event', icon: 'share', tint: '#5E5CE6', t: T('分享出去的邀请页', 'Shared invite page'), s: T('朋友点链接看到的一屏邀请', 'What a friend sees when opening the link') }),
    ], 'rv-club'));
  });

  // 发布 (template root): merchant view only adds the signature collectible row (default 发布 tab unchanged)
  wrap('template', (h, ctx) => {
    if (!/^merchant/.test(ctx.state)) return h;
    return before(h, '<div class="tgtabs">', group([cell({ push: 'sc-merchant-home', icon: 'star', tint: '#D6B25E', t: T('招牌收藏品', 'Signature collectible'), s: T('把店里的招牌做成 AR 收藏品', 'Turn your shop\'s signature object into an AR collectible') })], 'rv-pub'));
  });

  // 编辑玩法模板: 扫码 · 显形 station settings
  wrap('template-editor', (h) => {
    const add = `<div class="topic-template-pt-sec"><b translate="no">${esc(T('扫码 · 显形', 'Scan · reveal'))}</b>${NEW()}</div><div class="topic-template-pt-box"><div class="topic-template-pt-row rv-entry" role="button"${at({ push: 'station-reveal' })}><div class="tx" translate="no"><b>${esc(T('显形（AR / 3D 模型）', 'Reveal (AR / 3D model)'))}</b></div>${I('chev', 14)}</div></div>`;
    const i = h.indexOf('data-what="join"');
    if (i < 0) return h;
    const j = h.indexOf('</div></div>', i);
    return j < 0 ? h : h.slice(0, j + 12) + add + h.slice(j + 12);
  });

  // 扫一扫: AR reveal
  wrap('scan-entry', (h, ctx) => {
    if (ctx.state === 'no-camera') return h;
    return h.replace(/(<div class="se-row">[\s\S]*?)(<\/div>)/, `$1<button class="glass-btn rv-entry"${at({ push: 'ar-reveal' })} aria-label="${esc(T('显形 AR', 'AR reveal'))}">${I('sparkle', 20)}<span translate="no">${esc(T('显形 AR', 'AR reveal'))}</span></button>$2`);
  });

  // dashed outline on every existing-page element that leads into a new pending page (review mode only)
  const ids = Object.keys(P.review || {}).filter((id) => P.review[id].kind === 'new' && P.review[id].status === 'pending' && P.review[id].date === '12-18');
  const notNew = ids.concat(['whats-new-1218']).map((id) => `[data-page="${id}"]`).join(',');
  const st = document.createElement('style');
  st.textContent = `
${ids.map((id) => `.rv-mode .screen:not(${notNew}) [data-push="${id}"]`).join(',\n')}{outline:2px dashed #FF9F0A!important;outline-offset:-3px}
.rv-new-tag{display:inline-block;margin-left:6px;padding:1px 5px;border-radius:6px;background:#FF9F0A;color:#000;font:700 10px/1.3 var(--sys);font-style:normal;vertical-align:2px}
body:not(.rv-mode) .rv-new-tag{display:none}
.rv-entry-group{margin-top:10px;margin-bottom:12px}
.rv-tile-box{position:relative}.rv-tile-box .rv-new-tag{position:absolute;top:8px;right:8px;margin:0}
`;
  document.head.appendChild(st);
})(window.Proto);
