/* studio-branch · 剧情路线图 — the story's scenes as a node graph: lanes 路线一 · 共同 · 路线二, edges from the two
   enumerated paths, split (分叉) and merge (汇合) nodes, zoom / pan, add / connect (re-route) / delete, undo of the last
   re-route, path filter, whole-graph diagnostics and per-path reports.
   Based on App/StudioBranchMap.swift (Links incoming / outgoing / endsHere, isSplit / isMerge, Estimate, 查看路径,
   全图诊断, 场景改线 共同 / 路线一 / 路线二, 撤回第 N 场的本次改线, edit errors) and App/LocalStoryStudio.swift
   (routeIssue). The Swift screen is a list; the owner asked for a spatial map, the list stays as 路径明细. */
(function (P) {
  'use strict';
  const ST = P.studio; const esc = P.esc; const I = P.icon; const ui = P.ui;
  const NW = 104, NH = 58, GX = 120, GY = 86, PADX = 8, PADY = 14;
  const V = { s: 1, x: 0, y: 0, sel: null, path: 'all', connect: false, undo: null, fresh: true };

  const storyFor = (state) => {
    if (state === 'empty') return { title: ST.story.title, style: 'paper', scenes: [] };
    if (state !== 'issues') return ST.story;
    const st = JSON.parse(JSON.stringify(ST.story));
    if (st.scenes[1]) st.scenes[1].route = 'second'; // before any fork → unreachable
    const f = st.scenes.findIndex((s) => s.game === 'fork'); if (f >= 0 && st.scenes[f + 1]) st.scenes[f + 1].route = 'second'; // segment loses its 路线一 scene
    return st;
  };
  const paths = (st) => ['first', 'second'].map((r) => {
    const seen = []; let forked = false;
    st.scenes.forEach((s, i) => { if (s.game === 'fork') forked = true; if (s.route === 'both' || (forked && s.route === r)) seen.push(i); });
    return { r, t: ST.routeT(r), seq: seen };
  });
  const layout = (st) => {
    let cb = 0, c1 = 0, c2 = 0, forked = false; const pos = [];
    st.scenes.forEach((s, i) => {
      if (s.game === 'fork') forked = true;
      if (s.route === 'both' || !forked) { const c = Math.max(cb, c1, c2); pos[i] = { lane: s.route === 'both' ? 1 : s.route === 'first' ? 0 : 2, row: c }; cb = c1 = c2 = c + 1; }
      else if (s.route === 'first') { pos[i] = { lane: 0, row: c1 }; c1++; }
      else { pos[i] = { lane: 2, row: c2 }; c2++; }
    });
    return pos.map((p) => ({ x: PADX + p.lane * GX, y: PADY + p.row * GY }));
  };
  const links = (st, ps) => {
    const L = st.scenes.map(() => ({ inc: new Set(), out: new Set(), reach: false }));
    const edges = new Map();
    ps.forEach((p) => p.seq.forEach((i, k) => {
      L[i].reach = true;
      if (k > 0) { const a = p.seq[k - 1]; L[i].inc.add(a); L[a].out.add(i); const key = a + '-' + i; const e = edges.get(key) || { a, b: i, rs: new Set() }; e.rs.add(p.r); edges.set(key, e); }
    }));
    return { L, edges: [...edges.values()] };
  };
  const diag = (st, lk) => {
    const out = ST.storyIssues(st).map((x) => Object.assign({}, x));
    st.scenes.forEach((s, i) => { if (!lk.L[i].reach) out.unshift({ n: i + 1, m: '不可达 · 所有路径都不经过这一场', id: s.id }); });
    if (st.scenes.some((s) => s.game === 'partners' && (!s.clueA || !s.clueB))) out.push({ n: 0, m: '漏证风险，双线线索尚未填全' });
    if (st.scenes.length && st.scenes.every((_, i) => !lk.L[i].reach)) out.unshift({ n: 0, m: '所有路径均不可达' });
    return out;
  };
  const est = (st, seq) => {
    const chars = seq.reduce((a, i) => a + st.scenes[i].prompt.length + st.scenes[i].payoff.length, 0);
    const tasks = seq.filter((i) => st.scenes[i].game !== 'fork').length;
    let run = 0, best = 0; seq.forEach((i) => { if (['kit', 'field', 'partners', 'shake'].includes(st.scenes[i].game)) { run++; best = Math.max(best, run); } else run = 0; });
    return { chars, tasks, density: chars ? Math.round(tasks / chars * 1000) : 0, longest: best, skipped: st.scenes.map((_, i) => i).filter((i) => !seq.includes(i)) };
  };

  const graph = (st, state) => {
    const ps = paths(st); const lk = links(st, ps); const pos = layout(st);
    const sel = V.sel != null && V.sel < st.scenes.length ? V.sel : null;
    const onPath = (i) => V.path === 'all' || ps.find((p) => p.r === V.path).seq.includes(i);
    const W = PADX * 2 + GX * 2 + NW; const H = PADY * 2 + (Math.max(0, ...pos.map((p) => p.y)) - PADY) + NH;
    const edges = lk.edges.map((e) => {
      const a = pos[e.a], b = pos[e.b]; const x1 = a.x + NW / 2, y1 = a.y + NH, x2 = b.x + NW / 2, y2 = b.y; const my = (y1 + y2) / 2;
      const cls = e.rs.size === 2 ? 'both' : [...e.rs][0];
      const dim = V.path !== 'all' && !e.rs.has(V.path);
      return `<path class="e-${cls}${dim ? ' dim' : ''}" d="M${x1} ${y1} C ${x1} ${my}, ${x2} ${my}, ${x2} ${y2}"/>`;
    }).join('');
    const nodes = st.scenes.map((s, i) => {
      const p = pos[i]; const l = lk.L[i]; const bad = ST.sceneIssues(s, st).length > 0;
      const tag = l.out.size > 1 ? '分叉' : l.inc.size > 1 ? '汇合' : i === 0 ? '起点' : !l.out.size && l.reach ? '终点' : '';
      return `<button class="studio-node rt-${s.route}${sel === i ? ' sel' : ''}${!onPath(i) ? ' dim' : ''}${bad ? ' bad' : ''}${!l.reach ? ' unreach' : ''}${V.connect && sel === i ? ' src' : ''}" style="left:${p.x}px;top:${p.y}px;width:${NW}px;animation-delay:${i * 24}ms" data-sta="node" data-i="${i}" aria-label="第 ${i + 1} 场"><b>${i + 1}${tag ? ` <em style="font-style:normal;font-weight:500;color:var(--ink3);font-size:11px">${tag}</em>` : ''}</b><span>${esc(ST.game(s.game).t)}</span></button>`;
    }).join('');
    return { html: `<div class="cv" data-cv style="width:${W}px;height:${H}px"><svg width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${edges}</svg>${nodes}</div>`, ps, lk, W, H };
  };

  P.page({
    id: 'studio-branch', title: '剧情路线图', area: '主题工作室', route: null,
    states: ['normal', 'selected', 'connect', 'issues', 'undo-conflict', 'empty', 'loading', 'error', 'offline'],
    nav: (ctx) => ({ title: '', right: ['loading', 'error'].includes(ctx.state) ? [] : [{ icon: 'plus', label: '添加场景', on: { sheet: 'addNode' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '适应屏幕', sta: 'mapFit' }, { t: '重新检查草稿', sta: 'recheck' }, { t: '回到故事编辑', push: 'studio-story' }] } } }] }),
    sheets: {
      addNode: () => `${ui.sheetHead('添加场景', false)}<div class="studio-kgrid">${ST.GAMES.map((g) => `<button data-sta="addNode" data-g="${g.k}">${ST.gameIc(g.k, 16)}${esc(g.t)}</button>`).join('')}</div><div class="studio-cap" style="margin:12px 16px 16px">新场景放在最后，路线为共同</div>`,
      diag: (ctx) => { const st = storyFor(ctx.state); const list = diag(st, links(st, paths(st))); return { html: ui.sheetHead('全图诊断 · ' + (list.length || '无') + (list.length ? ' 项' : ''), false) + (list.length ? `<div class="group">${list.map((x) => `<div class="cell" ${x.n ? `data-sta="goNode" data-i="${x.n - 1}"` : 'data-close'}><span class="ic" style="color:var(--orange)">${I('warn', 18)}</span><div class="tx"><b>${x.n ? '第 ' + x.n + ' 场' : '全图'}</b><span>${esc(x.m)}</span></div></div>`).join('')}</div><div style="height:24px"></div>` : ui.empty({ icon: 'check', title: '未发现结构冲突' })) }; },
    },
    render: ({ state }) => {
      const head = '<div class="lt">剧情路线图</div>';
      if (state === 'loading') return head + `<div class="pad"><div class="sk" style="height:420px;border-radius:24px"></div></div>${ui.skeleton('list')}`;
      if (state === 'error') return head + ui.error({ title: '路线图生成失败', detail: '草稿暂时无法检查' });
      const st = storyFor(state);
      if (!st.scenes.length) return `<div class="studio">${head}${ui.empty({ icon: 'st-branch', title: '请添加一个场景', detail: '放置分支选择后，这里会出现两条路线', action: { label: '添加场景', on: { sheet: 'addNode' } } })}</div>`;
      if (state === 'selected' && V.sel == null) V.sel = 2;
      if (state === 'connect') { if (V.sel == null) V.sel = 3; V.connect = true; }
      if (state === 'undo-conflict' && !V.undo) V.undo = { id: st.scenes[3] && st.scenes[3].id, from: 'first', conflict: true };
      const g = graph(st, state); const dg = diag(st, g.lk);
      const sel = V.sel != null && V.sel < st.scenes.length ? V.sel : null; const s = sel != null ? st.scenes[sel] : null;
      const num = (set) => [...set].sort((a, b) => a - b).map((i) => i + 1).join('、');
      const earlierFork = s && st.scenes.slice(0, sel).some((x) => x.game === 'fork');
      const insp = s ? `<div class="studio-insp">
          <div class="hd">${ST.gameIc(s.game)}<div class="tx"><b>第 ${sel + 1} 场 · ${esc(ST.game(s.game).t)}</b><span>${g.lk.L[sel].reach ? `入边 ${g.lk.L[sel].inc.size ? num(g.lk.L[sel].inc) : '起点'} · 出边 ${g.lk.L[sel].out.size ? num(g.lk.L[sel].out) : '终点'}` : '不可达'}</span></div>${ST.routePill(s.route)}</div>
          ${V.connect ? `<div class="studio-banner warn" style="margin:12px 0 0;width:100%">${I('st-link', 18)}<div class="tx"><b>选择要连到「${esc(ST.routeT(s.route))}」的场景</b><span>点地图上分叉之后的场景</span></div></div><div class="acts"><button class="btn secondary small" data-sta="connectOff">取消</button></div>` : `
          <div class="studio-rseg">${ST.ROUTES.map((r) => `<button class="${r.k === s.route ? 'sel' : ''}" data-sta="reroute" data-r="${r.k}"${r.k === s.route || (s.game === 'fork' && r.k !== 'both') || (r.k !== 'both' && !earlierFork) || state === 'issues' ? ' disabled' : ''}>${r.t}</button>`).join('')}</div>
          <div class="acts"><button class="btn secondary small" data-push="studio-scene" data-params='${JSON.stringify({ id: s.id })}'>${I('pencil', 15)}编辑场景</button><button class="btn secondary small" data-sta="connectOn"${s.route === 'both' || state === 'issues' ? ' disabled' : ''}>${I('st-link', 15)}连接</button><button class="btn danger small" data-sta="delNode">${I('trash', 15)}删除</button></div>`}
          ${V.undo && !V.connect ? `<div class="acts"><button class="btn secondary small" data-sta="undoRoute" style="flex:1">${I('st-undo', 15)}撤回第 ${ST.indexOf(V.undo.id) + 1} 场的本次改线</button></div>` : ''}
          ${state === 'undo-conflict' ? `<div class="studio-cap bad" style="margin:8px 0 0">草稿已发生其他修改，无法安全撤回</div>` : ''}
        </div>` : `<div class="studio-cap">点一个场景查看连线、改线或删除</div>`;
      const pathCards = g.ps.map((p) => { const e = est(st, p.seq); return `<div class="studio-sec">${esc(p.t)}</div><div class="group"><div class="cell" data-sta="pathPick" data-r="${p.r}"><div class="tx"><b class="studio-path">${p.seq.map((i) => i + 1).join(' → ') || '—'}</b><span>约 ${e.chars} 字 · ${e.tasks} 项任务 · 每千字 ${e.density} 项</span></div></div>${ui.cell({ title: '最长连续高负荷段', value: e.longest + ' 场', chev: false, on: { toast: '连续的玩法库 / 场景互动 / 合作场' } })}${ui.cell({ title: '漏证复核', value: e.skipped.length ? '跳过第 ' + e.skipped.map((i) => i + 1).join('、') + ' 场' : '无', chev: false, on: { toast: '这条路径不会经过的场景' } })}</div>`; }).join('');
      return `<div class="studio">${head}
        ${state === 'offline' ? ST.offline() : ''}
        <div class="studio-rseg" role="tablist" data-studio-path style="margin-bottom:12px">${[['all', '全部路径'], ['first', '路线一'], ['second', '路线二']].map((x) => `<button class="${V.path === x[0] ? 'sel' : ''}" data-sta="pathPick" data-r="${x[0]}">${x[1]}</button>`).join('')}</div>
        <div class="studio-map" data-map>${g.html}<div class="studio-zoom" data-zl>${Math.round(V.s * 100)}%</div></div>
        <div class="studio-mapbar"><div class="studio-legend"><span><i style="background:#FF6F61"></i>路线一</span><span><i style="background:rgba(242,235,223,.5)"></i>共同</span><span><i style="background:#5FC2A4"></i>路线二</span></div><div class="studio-mapctl"><button data-sta="zoom" data-d="0.83" aria-label="缩小">${I('st-zout', 18)}</button><button data-sta="zoom" data-d="1.2" aria-label="放大">${I('st-zin', 18)}</button><button data-sta="mapFit" aria-label="适应屏幕">${I('st-fit', 18)}</button></div></div>
        ${insp}
        <button class="studio-banner ${dg.length ? 'warn' : 'ok'}" data-sheet="diag" style="margin-top:16px">${I(dg.length ? 'warn' : 'check', 18)}<div class="tx"><b>${dg.length ? '全图诊断 ' + dg.length + ' 项' : '未发现结构冲突'}</b>${dg.length ? `<span>${esc((dg[0].n ? '第 ' + dg[0].n + ' 场 · ' : '') + dg[0].m)}</span>` : ''}</div>${I('chev', 14)}</button>
        <div class="studio-met" style="margin-top:12px"><div><b>${st.scenes.length}</b><span>场景</span></div><div><b>${st.scenes.filter((x) => x.game === 'fork').length}/4</b><span>分支</span></div><div><b>${g.ps.filter((p) => p.seq.length).length}</b><span>路径</span></div></div>
        ${pathCards}
      </div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'selected' && ctx.state !== 'connect' && ctx.state !== 'undo-conflict' && V.fresh) { V.sel = null; V.connect = false; V.undo = null; }
      V.fresh = false;
      const map = root.querySelector('[data-map]'); if (!map) return;
      const cv = map.querySelector('[data-cv]'); const zl = map.querySelector('[data-zl]');
      const apply = (anim) => { cv.style.transition = anim === false ? 'none' : ''; cv.style.transform = `translate(${V.x}px,${V.y}px) scale(${V.s})`; zl.textContent = Math.round(V.s * 100) + '%'; };
      V.fit = () => { const w = map.clientWidth, h = map.clientHeight; const cw = parseFloat(cv.style.width), ch = parseFloat(cv.style.height); V.s = Math.max(0.5, Math.min(1.2, (w - 8) / cw)); V.x = (w - cw * V.s) / 2; V.y = ch * V.s < h ? (h - ch * V.s) / 2 : 8; apply(); void h; };
      V.zoomBy = (f, cx, cy) => { const ns = Math.max(0.4, Math.min(2.2, V.s * f)); const px = cx == null ? map.clientWidth / 2 : cx, py = cy == null ? map.clientHeight / 2 : cy; V.x = px - (px - V.x) * (ns / V.s); V.y = py - (py - V.y) * (ns / V.s); V.s = ns; apply(); };
      if (!V.placed) { V.placed = true; requestAnimationFrame(V.fit); } else apply(false);
      const pts = new Map(); let last = null, pinch = null, moved = 0;
      map.addEventListener('pointerdown', (e) => { pts.set(e.pointerId, { x: e.clientX, y: e.clientY }); last = { x: e.clientX, y: e.clientY }; moved = 0; if (pts.size === 2) { const [a, b] = [...pts.values()]; pinch = { d: Math.hypot(a.x - b.x, a.y - b.y), s: V.s }; } });
      map.addEventListener('pointermove', (e) => {
        if (!pts.has(e.pointerId)) return; pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (pts.size === 2 && pinch) { const [a, b] = [...pts.values()]; const d = Math.hypot(a.x - b.x, a.y - b.y); const r = map.getBoundingClientRect(); V.zoomBy((pinch.s * d / pinch.d) / V.s, (a.x + b.x) / 2 - r.left, (a.y + b.y) / 2 - r.top); return; }
        const dx = e.clientX - last.x, dy = e.clientY - last.y; moved += Math.abs(dx) + Math.abs(dy); last = { x: e.clientX, y: e.clientY };
        if (moved > 6) { map.classList.add('grab'); V.x += dx; V.y += dy; apply(false); }
      });
      const up = (e) => { pts.delete(e.pointerId); if (pts.size < 2) pinch = null; if (!pts.size) { setTimeout(() => map.classList.remove('grab'), 0); } };
      map.addEventListener('pointerup', up); map.addEventListener('pointercancel', up);
      // a drag must not count as a tap on the node under the finger
      map.addEventListener('click', (e) => { if (moved > 6) { e.stopPropagation(); e.preventDefault(); moved = 0; } }, true);
      map.addEventListener('wheel', (e) => { e.preventDefault(); const r = map.getBoundingClientRect(); if (e.ctrlKey || e.metaKey) V.zoomBy(e.deltaY < 0 ? 1.08 : 0.93, e.clientX - r.left, e.clientY - r.top); else { V.x -= e.deltaX; V.y -= e.deltaY; apply(false); } }, { passive: false });
    },
  });

  const curState = () => { const st = P.nav.stack(); return (st[st.length - 1] || {}).state || 'normal'; };
  const live = () => curState() !== 'issues' && curState() !== 'empty';
  Object.assign(ST.act, {
    node: (el) => {
      const i = +el.dataset.i;
      if (V.connect && V.sel != null && i !== V.sel) {
        const st = ST.story; const src = st.scenes[V.sel]; const dst = st.scenes[i];
        if (!live()) { P.toast('示例状态 · 只能查看'); return; }
        if (dst.game === 'fork') { P.toast('错支，分支选择必须设为共同'); return; }
        if (!st.scenes.slice(0, i).some((x) => x.game === 'fork')) { P.toast('缺少前置的共同分支选择'); return; }
        if (dst.route === src.route) { P.toast('该场景已经属于所选路线'); return; }
        V.undo = { id: dst.id, from: dst.route }; dst.route = src.route; V.connect = false; V.sel = i;
        P.toast(`第 ${i + 1} 场已连到${ST.routeT(src.route)}`); if (P.haptic) P.haptic('success'); P.nav.setState('normal'); return;
      }
      V.sel = V.sel === i ? null : i; V.connect = false; ST.rerender(); if (P.haptic) P.haptic('selection');
    },
    goNode: (el) => { V.sel = +el.dataset.i; P.closeOverlays(); setTimeout(ST.rerender, 220); },
    reroute: (el) => {
      if (!live()) { P.toast('示例状态 · 只能查看'); return; }
      const s = ST.story.scenes[V.sel]; if (!s || el.disabled) return; V.undo = { id: s.id, from: s.route }; s.route = el.dataset.r; if (s.route !== 'both') s.echo = null; ST.rerender();
    },
    undoRoute: () => {
      const u = V.undo; if (!u) return; const s = ST.byId(u.id);
      if (u.conflict || !s) { P.nav.setState('undo-conflict'); P.toast('草稿已发生其他修改，无法安全撤回'); return; }
      s.route = u.from; V.undo = null; P.toast('已撤回第 ' + (ST.indexOf(u.id) + 1) + ' 场的本次改线'); if (curState() === 'undo-conflict') P.nav.setState('normal'); else ST.rerender();
    },
    connectOn: (el) => { if (el.disabled) return; V.connect = true; ST.rerender(); },
    connectOff: () => { V.connect = false; if (curState() === 'connect') P.nav.setState('selected'); else ST.rerender(); },
    delNode: () => { const s = ST.story.scenes[V.sel]; if (!s) return; P.openDialog({ title: `删除第 ${V.sel + 1} 场？`, msg: '连到它的路线会接到下一场', ok: '删除', danger: true, then: { sta: 'doDelNode' } }); },
    doDelNode: () => { P.closeOverlays(); if (!live()) { P.toast('示例状态 · 只能查看'); return; } const n = V.sel + 1; ST.story.scenes.splice(V.sel, 1); V.sel = null; V.undo = null; P.toast('已删除第 ' + n + ' 场'); setTimeout(() => P.nav.setState('normal'), 200); },
    addNode: (el) => { P.closeOverlays(); if (ST.story.scenes.length >= 128) { P.toast('最多 128 场'); return; } const s = ST.mk(el.dataset.g); ST.story.scenes.push(s); V.sel = ST.story.scenes.length - 1; P.toast('已添加第 ' + ST.story.scenes.length + ' 场'); setTimeout(() => P.nav.setState('selected'), 220); },
    pathPick: (el) => { V.path = el.dataset.r; ST.rerender(); },
    zoom: (el) => { if (V.zoomBy) V.zoomBy(+el.dataset.d); },
    mapFit: () => { P.closeOverlays(); if (V.fit) V.fit(); },
    recheck: (el) => { P.closeOverlays(); P.toast('已重新检查草稿'); ST.rerender(); void el; },
  });
})(window.Proto);
