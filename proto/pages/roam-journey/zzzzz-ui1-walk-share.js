/* ui-1 · lane walk-share (design/ui1-1222 `ui1-play/index.html`, phone B1) — 分享这次漫游.
   Share a finished walk by link, copying the mini-program's rules:
   - 隐藏起点和终点路段: trim both ends by 10–40 % of the walked length (default 10, never less). The trim is done on the
     phone BEFORE upload; a place inside a trimmed end loses its coordinates too (its pin disappears here). The server
     makes the points coarser again.
   - 可见范围: 获得链接的人 → 分享链接 · 仅自己 → 存成图片 (never creates a link). No 朋友 choice: the route takes no
     audience and the app cannot limit a link to Moments (owner review on #700).
   - 停止分享我的全部足迹: system confirmation first, then `POST api/roam/share/revoke` (empty body, ALL of the member's
     shared walks). A failed revoke is remembered per account; the next share retries it first and makes no new link
     until it worked.
   - Signed out / no saved session id / expired track: 存成图片 only, with one short reason.
   - Opening a link: roam-record read-only (state `shared-view`); a stopped link: 这条足迹已不再公开 (state `gone`).
   Opened from roam-record (CTA and nav share) as `roam-record-share`, a measured-height sheet with its own close at the
   leading edge. Map © OpenStreetMap contributors (the design's bwmap.jpg, resized). Scoped classes: .ws-*. */
(function (P) {
  'use strict';
  const rec = P.pages['roam-record']; if (!rec) return;
  const esc = P.esc; const T = (s) => (P.t ? P.t(s) : s);
  const EACH = () => (P.lang && P.lang() === 'en' ? 'each ' : '各 '); // a lone 各 is never auto-translated
  const ID = 'roam-record-share';
  const IMG = 'assets/roam-journey/walk-share/bwmap.jpg';

  /* ---------------- design route (B1: A + B + C legs of the sample walk, map space 1752×1678) ---------------- */
  const A = [[1347.8, 316.3], [1252.5, 349.8], [1170.5, 379.3], [972.3, 454.5], [845, 494.8], [662.7, 551.7], [646.5, 561.3], [478, 678.1], [347.8, 766.6]];
  const B = [[347.8, 766.6], [478, 678.1], [646.5, 561.3], [662.7, 551.7], [666.4, 709.2], [673.9, 908], [686.4, 1206.2], [695.7, 1423.3]];
  const C = [[695.7, 1423.9], [911.4, 1340.9], [1099.8, 1257.8], [1267.6, 1180.3], [1424.2, 1105.1]];
  const ROUTE = [...A, ...B.slice(1), ...C.slice(1)];
  const D = 'M' + ROUTE.map((p) => p.join(' ')).join('L');
  const cum = [0]; for (let i = 1; i < ROUTE.length; i++) cum.push(cum[i - 1] + Math.hypot(ROUTE[i][0] - ROUTE[i - 1][0], ROUTE[i][1] - ROUTE[i - 1][1]));
  const LEN = cum[cum.length - 1];
  const at = (f) => { const d = f * LEN; let i = 1; while (i < cum.length - 1 && cum[i] < d) i++; const t = (d - cum[i - 1]) / (cum[i] - cum[i - 1] || 1); return [ROUTE[i - 1][0] + (ROUTE[i][0] - ROUTE[i - 1][0]) * t, ROUTE[i - 1][1] + (ROUTE[i][1] - ROUTE[i - 1][1]) * t]; };
  /* places passed on the walk, by fraction of the walked length (sample content) */
  const PLACES = [['永嘉路红砖街角', 0.04], ['慎成里', 0.16], ['嘉澜庭', 0.47], ['步高里牌楼', 0.81], ['陕西南路口', 0.96]].map(([n, f]) => ({ n, f, xy: at(f) }));

  /* ---------------- rules (mirrors the native Core rules) ---------------- */
  const MIN = 10; const MAX = 40;
  const clamp = (v) => Math.max(MIN, Math.min(MAX, Math.round(v)));
  const AUD = [
    { k: 'with-link', l: '获得链接的人', note: '获得链接的人可查看这段路线、距离和途经地点。', btn: '分享链接', link: true },
    { k: 'only-me', l: '仅自己', note: '不生成链接，仅可存成图片。', btn: '存成图片', link: false },
  ];
  const BLOCK = { 'signed-out': '登录后可分享链接。', 'no-session': '本次漫游未保存到账号，仅可存成图片。', expired: '轨迹已过期，仅可存成图片。' };
  /* per-account "revoke still pending" mark (prototype: this page only) */
  const W = (P.walkShare = P.walkShare || { pending: false });

  Object.assign(P.stateNames, {
    'only-me': '可见范围 · 仅自己', 'no-session': '未保存到账号 · 仅可存图', expired: '轨迹已过期 · 仅可存图',
    'revoke-pending': '停用旧链接中', 'revoke-fail': '旧链接停用失败', 'link-fail': '链接生成失败', 'shared-view': '通过链接打开',
  });
  Object.assign(window.__EN = window.__EN || {}, {
    分享这次漫游: 'Share this walk', 隐藏起点和终点路段: 'Hide the start and the end', 获得链接的人: 'Anyone with the link', 仅自己: 'Only me',
    '获得链接的人可查看这段路线、距离和途经地点。': 'Anyone with the link can see this part of the route, the distance and the places on it.',
    '不生成链接，仅可存成图片。': 'No link. You can only save a picture.',
    分享链接: 'Share link', 存成图片: 'Save as picture', 停止分享我的全部足迹: 'Stop sharing all my walks',
    '停止分享全部足迹？': 'Stop sharing all walks?', '你发出的所有足迹链接都会失效，再次打开时显示「这条足迹已不再公开」。': 'Every walk link you sent stops working. People who open one see "This walk is no longer public".',
    停止分享: 'Stop sharing', 取消: 'Cancel', 关闭: 'Close', 已停止分享全部足迹: 'Stopped sharing all walks',
    '停止分享失败，下次分享前会自动重试': "Couldn't stop sharing. It's retried before your next share",
    '登录后可分享链接。': 'Sign in to share a link.', '本次漫游未保存到账号，仅可存成图片。': "This walk isn't saved to your account. You can only save a picture.",
    '轨迹已过期，仅可存成图片。': 'This track has expired. You can only save a picture.',
    '旧链接尚未停用，暂不能生成新链接。': "Old links aren't stopped yet, so no new link can be made.", 重试: 'Retry',
    '链接生成失败，请重试': "Couldn't create the link. Try again", 正在生成链接: 'Making the link', 链接已生成: 'The link is ready',
    朋友分享的足迹: 'A friend shared this walk', '各 ': 'each ', 路线地图: 'Route map', '隐藏的部分不会上传': 'The hidden parts are not uploaded',
  });

  /* ---------------- CSS (copied from ui1-play/index.html · B1; black / white / grey only) ---------------- */
  if (!document.getElementById('ws-style')) {
    const st = document.createElement('style'); st.id = 'ws-style';
    st.textContent = `
.sheet:has(> .ws){left:0;right:0;bottom:0;background:#161618;backdrop-filter:none;-webkit-backdrop-filter:none;border:0;border-radius:30px 30px 0 0;padding:8px 0 30px;box-shadow:none}
.sheet:has(> .ws) > .grab::before{display:none}
.sheet:has(> .ws) > .grab::after{background:#48484a}
.ws{color:#fff;font-family:var(--sys)}
.ws *{box-sizing:border-box}
.ws-i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.ws-mp{position:relative;margin:0 0 6px;height:300px;overflow:hidden;background:#0c0c0c;border-radius:22px 22px 0 0}
.ws-mp .ly{position:absolute;left:0;top:0;width:1752px;height:1678px;transform-origin:0 0;background:url(${IMG}) 0 0/1752px 1678px}
.ws-mp svg{position:absolute;inset:0;width:1752px;height:1678px;overflow:visible}
.ws-mp .osm{position:absolute;right:10px;bottom:6px;font-size:8.5px;color:#8a8a8e;z-index:2}
.ws-mp .pin{transition:opacity .25s}
.ws-mp .pin.off{opacity:0}
.ws-h{display:flex;align-items:center;gap:8px;padding:8px 14px 0}
.ws-h b{flex:1;text-align:center;font-size:17px;font-weight:600}
.ws-h span{width:44px;flex:0 0 auto}
.ws-x{width:44px;height:44px;margin:-5px;border:0;background:none;display:grid;place-items:center;cursor:pointer;color:#fff;flex:0 0 auto;padding:0}
.ws-x i{width:34px;height:34px;border-radius:50%;background:#1c1c1e;display:grid;place-items:center;transition:transform .22s var(--spring)}
.ws-x:active i{transform:scale(.92)}
.ws-trm{padding:14px 16px 0}.ws-trm .l{display:flex;justify-content:space-between;gap:10px;font-size:15px}.ws-trm .l em{font-style:normal;color:#fff;font-weight:600;font-variant-numeric:tabular-nums;white-space:nowrap}
.ws-trk{height:44px;position:relative;margin-top:1px;touch-action:none;cursor:pointer;outline:none}
.ws-trk:before{content:"";position:absolute;left:0;right:0;top:20px;height:4px;border-radius:2px;background:#3a3a3c}
.ws-trk i{position:absolute;left:0;top:20px;height:4px;border-radius:2px;background:#fff}
.ws-trk u{position:absolute;top:8px;width:28px;height:28px;margin-left:-14px;border-radius:50%;background:#fff;box-shadow:0 2px 8px rgba(0,0,0,.5)}
.ws-trk:focus-visible u{box-shadow:0 0 0 3px #161618,0 0 0 5px #fff}
.ws-trk[aria-disabled="true"]{opacity:.4;pointer-events:none}
.ws-seg{display:flex;margin:14px 16px 0;background:#232326;border-radius:12px;padding:3px;position:relative;font-size:14px;font-weight:600}
.ws-seg button{flex:1;text-align:center;padding:8px 0;min-height:38px;z-index:1;position:relative;color:#98989d;cursor:pointer;transition:color .2s;background:none;border:0;font:inherit}
.ws-seg button.on{color:#000}
/* tap areas: 44 pt without changing the look (the shared sheet rule sets every close button to 40) */
.ws-seg button::after{content:'';position:absolute;inset:-3px 0}
.ws-x{position:relative}.ws-x::after{content:'';position:absolute;inset:-2px}
.ws-seg i{position:absolute;top:3px;bottom:3px;left:3px;width:calc((100% - 6px)/2);border-radius:9px;background:#fff;transition:transform .3s cubic-bezier(.2,.9,.25,1.05)}
.ws-nt{font-size:12.5px;color:#98989d;padding:8px 18px 0;line-height:1.45;min-height:26px}
.ws-nt.err{color:#ff453a}
.ws-cta{padding:14px 16px 0}
.ws-wb{width:100%;height:52px;border-radius:26px;background:#fff;color:#000;font:600 16px var(--sys);display:flex;align-items:center;justify-content:center;gap:6px;border:0;cursor:pointer;transition:transform .22s var(--spring)}
.ws-wb:active{transform:scale(.96)}
.ws-wb[aria-busy="true"]{opacity:.6;pointer-events:none}
.ws-tb{width:100%;min-height:44px;color:#8e8e93;font:15px var(--sys);display:flex;align-items:center;justify-content:center;margin-top:4px;background:none;border:0;cursor:pointer}
.ws-ro{margin:0 20px 6px;font-size:13px;color:#98989d;display:flex;gap:6px;align-items:center}
.reduce-motion .ws-seg i,.reduce-motion .ws-mp .pin{transition:none}
@media (prefers-reduced-motion:reduce){.ws-seg i,.ws-mp .pin{transition:none}}
`;
    document.head.appendChild(st);
  }

  const map = (v) => {
    const pins = PLACES.map((p, i) => `<g class="pin" data-ws-pin="${i}" transform="translate(${p.xy[0]} ${p.xy[1]})"><circle r="26" fill="#fff"/><circle r="15" fill="#000"/></g>`).join('');
    return `<div class="ws-mp" role="img" aria-label="${esc(T('路线地图'))} · ${esc(T('隐藏的部分不会上传'))}"><div class="ly"><svg viewBox="0 0 1752 1678" aria-hidden="true"><path d="${D}" fill="none" stroke="#7c7c80" stroke-width="12" stroke-dasharray="2 26" stroke-linecap="round" stroke-linejoin="round"/><path data-ws-kept d="${D}" fill="none" stroke="#fff" stroke-width="17" stroke-linejoin="round"/>${pins}</svg></div><span class="osm">© OpenStreetMap</span></div>`;
  };

  const render = (ctx) => {
    const st = ctx.state;
    const block = BLOCK[st];
    const aud = block || st === 'only-me' ? 1 : 0;
    const a = AUD[aud];
    let note = block ? T(block) : T(a.note); let err = false;
    if (st === 'revoke-fail') { note = T('旧链接尚未停用，暂不能生成新链接。'); err = true; }
    if (st === 'link-fail') { note = T('链接生成失败，请重试'); err = true; }
    const btn = st === 'revoke-fail' || st === 'link-fail' ? T('重试') : T(a.btn);
    const seg = block ? '' : `<div class="ws-seg" role="radiogroup" aria-label="可见范围"><i style="transform:translateX(${aud * 100}%)"></i>${AUD.map((x, i) => `<button type="button" role="radio" data-ws-aud="${i}" class="${i === aud ? 'on' : ''}" aria-checked="${i === aud}">${esc(T(x.l))}</button>`).join('')}</div>`;
    return `<div class="ws" data-close-own data-ws-state="${esc(st)}">
      ${map(MIN)}
      <div class="ws-h"><button type="button" class="ws-x" data-close aria-label="${esc(T('关闭'))}"><i><svg class="ws-i" viewBox="0 0 24 24"><path d="M6 6l12 12M18 6L6 18"/></svg></i></button><b>${esc(T('分享这次漫游'))}</b><span></span></div>
      <div class="ws-trm"><div class="l"><span id="ws-lbl">${esc(T('隐藏起点和终点路段'))}</span><em data-ws-val>${EACH()}${MIN}%</em></div>
        <div class="ws-trk" data-ws-trk role="slider" tabindex="0" aria-labelledby="ws-lbl" aria-valuemin="${MIN}" aria-valuemax="${MAX}" aria-valuenow="${MIN}" aria-valuetext="${EACH()}${MIN}%"${block ? ' aria-disabled="true"' : ''}><i></i><u></u></div></div>
      ${seg}
      <div class="ws-nt${err ? ' err' : ''}" data-ws-note role="status">${esc(note)}</div>
      <div class="ws-cta"><button type="button" class="ws-wb" data-ws-go>${esc(btn)}</button></div>
      ${block === BLOCK['signed-out'] ? '' : `<button type="button" class="ws-tb" data-ws-stop>${esc(T('停止分享我的全部足迹'))}</button>`}
    </div>`;
  };

  const bind = (root, ctx) => {
    const box = root.querySelector('.ws'); if (!box) return;
    const st = ctx.state; const block = BLOCK[st];
    let v = MIN; let aud = block || st === 'only-me' ? 1 : 0;
    const mp = box.querySelector('.ws-mp'); const ly = mp.querySelector('.ly'); const kept = mp.querySelector('[data-ws-kept]');
    const s = Math.max(0.24, (mp.clientWidth + 24) / 1752); const cx = 872; const cy = 870;
    ly.style.transform = `translate(${mp.clientWidth * 0.5 - cx * s}px,${mp.clientHeight * 0.5 - cy * s}px) scale(${s})`;
    const total = kept.getTotalLength();
    const trk = box.querySelector('[data-ws-trk]'); const val = box.querySelector('[data-ws-val]');
    const haptic = (k) => { if (P.haptic) P.haptic(k); };
    function trim(n, fromUser) {
      const next = clamp(n); const changed = next !== v; v = next;
      const f = (v - MIN) / (MAX - MIN);
      kept.style.strokeDasharray = `0 ${total * v / 100} ${total * (1 - v / 50)} ${total}`;
      trk.querySelector('i').style.width = f * 100 + '%';
      trk.querySelector('u').style.left = `calc(14px + (100% - 28px)*${f})`;
      val.textContent = EACH() + v + '%';
      trk.setAttribute('aria-valuenow', String(v)); trk.setAttribute('aria-valuetext', EACH() + v + '%');
      PLACES.forEach((p, i) => { const g = mp.querySelector(`[data-ws-pin="${i}"]`); g.classList.toggle('off', p.f * 100 < v || p.f * 100 > 100 - v); });
      if (changed && fromUser && v % 5 === 0) haptic('selection');
    }
    let dn = false;
    const mv = (e) => { const r = trk.getBoundingClientRect(); trim(MIN + (MAX - MIN) * (e.clientX - r.left - 14) / (r.width - 28), true); };
    trk.addEventListener('pointerdown', (e) => { dn = true; trk.setPointerCapture(e.pointerId); mv(e); });
    trk.addEventListener('pointermove', (e) => { if (dn) mv(e); });
    ['pointerup', 'pointercancel'].forEach((k) => trk.addEventListener(k, () => { dn = false; }));
    trk.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowRight' || e.key === 'ArrowUp') { trim(v + 1, true); e.preventDefault(); }
      if (e.key === 'ArrowLeft' || e.key === 'ArrowDown') { trim(v - 1, true); e.preventDefault(); }
    });
    trim(MIN);

    const note = box.querySelector('[data-ws-note]'); const go = box.querySelector('[data-ws-go]');
    const segs = [...box.querySelectorAll('[data-ws-aud]')];
    segs.forEach((b, i) => b.addEventListener('click', () => {
      aud = i; segs.forEach((x) => { x.classList.toggle('on', x === b); x.setAttribute('aria-checked', String(x === b)); });
      box.querySelector('.ws-seg i').style.transform = `translateX(${i * 100}%)`;
      note.classList.remove('err'); note.textContent = T(AUD[i].note); go.textContent = T(AUD[i].btn); haptic('selection');
    }));

    /* one submit at a time; revoke first when a previous revoke failed; no new link until it worked */
    if (st === 'revoke-pending' || st === 'revoke-fail') W.pending = true;
    go.addEventListener('click', () => {
      if (block || !AUD[aud].link) { P.closeOverlays && P.closeOverlays(); setTimeout(() => P.openSheet('sharecard'), 260); return; }
      go.setAttribute('aria-busy', 'true');
      const finish = () => {
        go.removeAttribute('aria-busy');
        if (st === 'link-fail') { note.classList.add('err'); note.textContent = T('链接生成失败，请重试'); go.textContent = T('重试'); haptic('error'); return; }
        haptic('success'); P.toast(T('链接已生成'));
        P.openSheet('share');
      };
      if (W.pending) {
        note.classList.remove('err'); note.textContent = T(AUD[aud].note);
        setTimeout(() => {
          if (st === 'revoke-fail') { go.removeAttribute('aria-busy'); note.classList.add('err'); note.textContent = T('旧链接尚未停用，暂不能生成新链接。'); go.textContent = T('重试'); haptic('error'); return; }
          W.pending = false; note.textContent = T(AUD[aud].note); setTimeout(finish, 500);
        }, 700);
      } else setTimeout(finish, 600);
    });
    const stop = box.querySelector('[data-ws-stop]');
    if (stop) stop.addEventListener('click', () => P.openDialog({
      title: '停止分享全部足迹？', msg: '你发出的所有足迹链接都会失效，再次打开时显示「这条足迹已不再公开」。', ok: '停止分享', danger: true, cancel: '取消',
      then: st === 'revoke-fail' ? { toast: '停止分享失败，下次分享前会自动重试' } : { toast: '已停止分享全部足迹' },
    }));
  };

  P.page({
    id: ID, title: '分享这次漫游', area: '漫游', route: null, tabbar: false,
    states: ['normal', 'only-me', 'signed-out', 'no-session', 'expired', 'revoke-pending', 'revoke-fail', 'link-fail'],
    present: 'sheet', sheetOpts: { fit: true, title: '' },
    render, bind,
  });
  if (P.parents && !P.parents[ID]) P.parents[ID] = 'roam-record';

  /* ---------------- roam-record: open the new sheet; read-only view for a link ---------------- */
  const prevRender = rec.render; const prevNav = rec.nav;
  if (rec.states.indexOf('shared-view') < 0) rec.states = rec.states.concat(['shared-view']);
  const open = (ts) => `data-push="${ID}" data-params='{"ts":"${esc(ts || 's1')}"}'`;
  rec.render = (ctx) => {
    const ro = ctx.state === 'shared-view';
    const out = prevRender(Object.assign({}, ctx, { state: ro ? 'normal' : ctx.state }));
    let html = typeof out === 'string' ? out : (out && out.html) || '';
    if (ro) html = `<div class="ws-ro">${esc(T('朋友分享的足迹'))}</div>` + html.replace(/<div class="r4-cta">[\s\S]*?<\/div>\s*$/, '').replace(/<div class="r4-cta">[\s\S]*?<\/button><\/div>/, '');
    else html = html.replace(/data-sheet="sharecard">[^<]*</g, `${open(ctx.params && ctx.params.ts)}>${esc(T('分享这次漫游'))}<`);
    return typeof out === 'string' ? html : Object.assign({}, out, { html });
  };
  rec.nav = (ctx) => {
    const base = typeof prevNav === 'function' ? prevNav(ctx) : prevNav;
    if (ctx && (ctx.state === 'shared-view' || ctx.state === 'gone' || ctx.state === 'shared-loading' || ctx.state === 'share-open-error')) return { title: (base && base.title) || '本次漫游' };
    return Object.assign({}, base, { right: [{ icon: 'share', label: '分享', on: { push: ID, params: { ts: (ctx && ctx.params && ctx.params.ts) || 's1' } } }] });
  };
})(window.Proto);
