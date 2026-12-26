(function () {
  'use strict';
  const $ = id => document.getElementById(id), stage = $('stage'), canvas = $('gl'), R = Relief;
  const MAXY = 32, MAXP = 20, KEY = 'photo3d-1226', still = matchMedia('(prefers-reduced-motion: reduce)');
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v)), lerp = (a, b, t) => a + (b - a) * t;
  const cone = 9, bandHalf = .06;
  const DEPTH = v => .02 + v / 100 * .88;                    // slider 0-100 -> relief height

  /* ---------- state ---------- */
  const sample = {
    facade: [
      { u: .74, v: .238, d: .66, q: '招牌的第一个字', a: '永', limit: 'none' },
      { u: .927, v: .69, d: .215, q: '门牌号', a: '12', limit: 'angle', yaw: -18, pitch: 4 }],
    door: [{ u: .5, v: .79, d: .9, q: '门环的数量', a: '1', limit: 'none' }]
  };
  const fresh = id => ({ scene: id, depth: 60, pins: (sample[id] || []).map(p => ({ ...p })) });
  let work = fresh('facade');
  try { const s = JSON.parse(localStorage.getItem(KEY)); if (s && Scenes.list[s.scene] && Array.isArray(s.pins)) work = s; } catch (e) { /* storage blocked */ }
  let imported = null;                                       // pictures from the phone stay in memory
  const store = () => { try { if (work.scene !== 'import') localStorage.setItem(KEY, JSON.stringify(work)); } catch (e) { /* storage blocked */ } };

  const pics = {}, meshes = {};
  const pic = id => id === 'import' ? imported : pics[id] || (pics[id] = Scenes.list[id].draw());
  const mesh = id => meshes[id] || (meshes[id] = R.build(pic(id)));
  const nameOf = id => id === 'import' ? '导入照片' : Scenes.list[id].name;

  const gfx = R.Renderer(canvas);
  if (!gfx) { stage.classList.add('no-gl'); $('nogl').hidden = false; }

  /* ---------- haptic moment: one grey tick, plus vibration where the browser has it ---------- */
  function haptic() {
    const t = $('tick'); t.classList.remove('go'); void t.offsetWidth; t.classList.add('go');
    if (navigator.vibrate) try { navigator.vibrate(12); } catch (e) { /* not allowed */ }
  }

  /* ---------- view ---------- */
  let W = 393, H = 852, screen = '', last = 0, drawn = '';
  const view = { yaw: 0, pitch: 0, zoom: 1, ty: 0, tp: 0, tz: 1 };
  const tilt = { on: false, base: null, y: 0, p: 0 };
  const layout = {
    relief: { y: .42, k: .5, scene: () => work.scene }, pins: { y: .36, k: .42, scene: () => work.scene }, save: { y: .33, k: .36, scene: () => work.scene },
    artifact: { y: .45, k: .52, scene: () => work.scene, float: true }, peek: { y: .43, k: .52, scene: () => 'facade' }, slice: { y: .43, k: .46, x: .46, scene: () => 'door' }
  };
  const PLAY = { peek: .74, slice: .62, ghost: .34 };
  function pose() {
    const l = layout[screen], s = PLAY[screen] || DEPTH(work.depth);
    const k = Math.min(W * l.k, H * .27) * view.zoom;
    let fy = 0, fp = 0, lift = 0;
    if (l.float && !still.matches && !busy()) { fy = Math.sin(last / 2300) * 1.6; fp = Math.sin(last / 3100) * .9; lift = Math.sin(last / 1900) * 4; }
    return { cx: W * (l.x || .5), cy: H * l.y + lift, k, s, yaw: clamp(view.yaw + fy, -MAXY, MAXY), pitch: clamp(view.pitch + fp, -MAXP, MAXP) };
  }
  const setView = (y, p, z) => { view.ty = clamp(y, -MAXY, MAXY); view.tp = clamp(p, -MAXP, MAXP); if (z) view.tz = z; };
  const busy = () => !$('ask').hidden || !$('edit').hidden;

  /* ---------- pointers: drag to orbit, pinch to zoom, tap ---------- */
  const pts = new Map(); let moved = 0, gap = 0, multi = false;
  canvas.addEventListener('pointerdown', e => {
    canvas.setPointerCapture(e.pointerId); pts.set(e.pointerId, { x: e.clientX, y: e.clientY });
    if (pts.size === 1) { moved = 0; multi = false; } else { multi = true; gap = spread(); }
  });
  const spread = () => { const [a, b] = [...pts.values()]; return Math.hypot(a.x - b.x, a.y - b.y); };
  canvas.addEventListener('pointermove', e => {
    const p = pts.get(e.pointerId); if (!p) return;
    const dx = e.clientX - p.x, dy = e.clientY - p.y; p.x = e.clientX; p.y = e.clientY;
    if (pts.size === 1) { moved += Math.abs(dx) + Math.abs(dy); drag(dx, dy); }
    else if (pts.size === 2) { const n = spread(); if (gap) zoom(n / gap); gap = n; if (screen === 'ghost') turnGhost(dx / 2, dy / 2); }
  });
  const lift = e => {
    if (!pts.delete(e.pointerId)) return; gap = 0;
    if (e.type === 'pointerup' && !pts.size && !multi && moved < 8) { const r = stage.getBoundingClientRect(); tap(e.clientX - r.left, e.clientY - r.top); }
  };
  canvas.addEventListener('pointerup', lift); canvas.addEventListener('pointercancel', lift);
  canvas.addEventListener('wheel', e => { e.preventDefault(); zoom(Math.exp(-e.deltaY * .0015)); }, { passive: false });
  ['gesturestart', 'gesturechange'].forEach(n => document.addEventListener(n, e => e.preventDefault()));
  function drag(dx, dy) {
    if (screen === 'ghost') { if (ghostMode === 'move') { if (!ghost.done) { ghost.cx += dx; ghost.cy += dy; } } else turnGhost(dx, dy); return; }
    setView(view.ty + dx * .22, view.tp + dy * .2);
  }
  function zoom(f) {
    if (screen === 'ghost') { if (!ghost.done) ghost.k = clamp(ghost.k * f, W * .2, W * .6); return; }
    view.tz = clamp(view.tz * f, .8, 2.6);
  }
  addEventListener('keydown', e => {
    const d = { ArrowLeft: [-1, 0], ArrowRight: [1, 0], ArrowUp: [0, -1], ArrowDown: [0, 1] }[e.key];
    if (!d || busy() || /INPUT/.test(e.target.tagName) || e.target.id === 'scrub' || (!layout[screen] && screen !== 'ghost')) return;
    e.preventDefault(); drag(d[0] * 10, d[1] * 10);
  });

  /* ---------- tilt ---------- */
  function onTilt(e) {
    if (e.gamma === null || e.beta === null) return;
    if (!tilt.base) tilt.base = [e.gamma, e.beta];
    tilt.y = clamp((e.gamma - tilt.base[0]) * 1.1, -MAXY, MAXY); tilt.p = clamp((e.beta - tilt.base[1]) * .9, -MAXP, MAXP);
    if (!pts.size) setView(tilt.y, tilt.p);
  }
  function setTilt(on) {
    tilt.on = on; tilt.base = null; removeEventListener('deviceorientation', onTilt); if (on) addEventListener('deviceorientation', onTilt);
    document.querySelectorAll('.tilt').forEach(b => b.setAttribute('aria-pressed', on));
  }
  document.querySelectorAll('.tilt').forEach(b => {
    if (!('DeviceOrientationEvent' in window)) { b.style.visibility = 'hidden'; return; }
    b.onclick = async () => {
      if (tilt.on) return setTilt(false);
      const D = window.DeviceOrientationEvent; let ok = true;
      if (D.requestPermission) try { ok = await D.requestPermission() !== 'denied'; } catch (e) { ok = false; }
      setTilt(ok);
    };
  });

  /* ---------- pins drawn over the canvas ---------- */
  const pinLayer = $('pins'); let marks = [];
  function mark(html, label, click, cls) {
    const b = document.createElement('button'); b.className = 'pin off ' + (cls || ''); b.innerHTML = `<b>${html}</b>`; b.setAttribute('aria-label', label); b.onclick = click;
    pinLayer.appendChild(b); return b;
  }
  function resetMarks() {
    drawn = '';
    pinLayer.textContent = ''; marks = [];
    if (screen === 'pins' || screen === 'save' || screen === 'artifact') work.pins.forEach((p, i) => {
      const el = mark(i + 1, '线索 ' + (i + 1), () => screen === 'pins' ? openEdit(i) : screen === 'artifact' && ask(p.q, p.a, () => { p.ok = true; el.classList.add('ok'); }));
      if (p.ok && screen === 'artifact') el.classList.add('ok');
      marks.push({ el, p, was: true });
    });
    if (screen === 'peek') { peek.el = mark('', '线索', () => ask('石牌上的年份', '1926', () => { peek.done = true; finish('已找到'); }), 'ring'); }
  }
  const near = (p, q) => Math.abs(p.yaw - q.yaw) <= cone && Math.abs(p.pitch - q.pitch) <= cone;
  function placeMarks(m, q) {
    marks.forEach(k => {
      const a = R.project(q, k.p.u, k.p.v, k.p.d); let on = R.visible(m, q, k.p);
      if (screen === 'artifact') {
        if (k.p.limit === 'angle') on = on && near(k.p, q);
        if (k.p.limit === 'band') on = on && scrub.on && Math.abs(scrub.v - k.p.d) < bandHalf;
        if (on && !k.was && k.p.limit !== 'none') haptic();
      }
      k.was = on; k.el.classList.toggle('off', !on); k.el.style.transform = `translate(${a.x}px,${a.y}px)`;
    });
  }

  /* ---------- sheets ---------- */
  let onRight = null, right = '', lastFocus = null;
  const plain = s => s.trim().toLowerCase().replace(/\s+/g, '').normalize('NFKC');
  function open(id) { lastFocus = document.activeElement; $('veil').hidden = false; $(id).hidden = false; }
  function close() { ['veil', 'ask', 'edit'].forEach(i => { $(i).hidden = true; }); if (document.activeElement) document.activeElement.blur(); if (lastFocus && lastFocus.isConnected && lastFocus.focus) lastFocus.focus({ preventScroll: true }); }
  function ask(q, a, ok) {
    right = a; onRight = ok; $('ask-q').textContent = q; $('ask-a').value = ''; $('ask-err').textContent = ''; $('ask-a').classList.remove('bad');
    $('ask').classList.add('dark'); open('ask'); $('ask-a').focus({ preventScroll: true });
  }
  $('ask').onsubmit = e => {
    e.preventDefault(); haptic();
    if (plain($('ask-a').value) === plain(right)) { const f = onRight; close(); f(); }
    else { $('ask-err').textContent = $('ask-a').value.trim() ? '答案不对' : '请填写答案'; $('ask-a').classList.add('bad'); }
  };
  $('ask-a').oninput = () => { $('ask-err').textContent = ''; $('ask-a').classList.remove('bad'); };
  function finish(text) { $('done').querySelector('span').textContent = text; $('done').hidden = false; }

  let draft = null, draftAt = -1;
  function openEdit(i, p) {
    draftAt = i; draft = { ...(p || work.pins[i]) };
    $('edit-n').textContent = (i < 0 ? work.pins.length : i) + 1; $('edit-q').value = draft.q; $('edit-a').value = draft.a; $('edit-err').textContent = '';
    ['edit-q', 'edit-a'].forEach(n => $(n).classList.remove('bad'));
    $('edit-del').textContent = i < 0 ? '取消' : '删除'; showLimit(); open('edit');
  }
  function showLimit() {
    $('edit-seg').querySelectorAll('button').forEach(b => b.setAttribute('aria-pressed', b.dataset.l === draft.limit));
    $('edit-range').textContent = draft.limit === 'angle' ? `水平 ${Math.round(draft.yaw)}° · 俯仰 ${Math.round(draft.pitch)}° · ±${cone}°`
      : draft.limit === 'band' ? `${Math.round(clamp(draft.d - bandHalf, 0, 1) * 100)}–${Math.round(clamp(draft.d + bandHalf, 0, 1) * 100)}` : '';
  }
  $('edit-seg').onclick = e => {
    const l = e.target.dataset.l; if (!l) return; draft.limit = l;
    if (l === 'angle') { draft.yaw = view.ty; draft.pitch = view.tp; } showLimit();
  };
  $('edit').onsubmit = e => {
    e.preventDefault(); draft.q = $('edit-q').value.trim(); draft.a = $('edit-a').value.trim();
    $('edit-q').classList.toggle('bad', !draft.q); $('edit-a').classList.toggle('bad', !draft.a);
    if (!draft.q || !draft.a) { $('edit-err').textContent = !draft.q ? '请填写提示' : '请填写答案'; haptic(); return; }
    if (draftAt < 0) work.pins.push(draft); else work.pins[draftAt] = draft;
    delete draft.ok; store(); close(); haptic(); showPins();
  };
  $('edit-del').onclick = () => { if (draftAt >= 0) work.pins.splice(draftAt, 1); store(); close(); showPins(); };
  $('veil').onclick = close;
  addEventListener('keydown', e => { if (e.key === 'Escape' && busy()) close(); });

  /* ---------- creator ---------- */
  const seg = $('scene-seg'); let aim = work.scene === 'door' ? 'door' : 'facade';
  Object.keys(Scenes.list).forEach(id => { const b = document.createElement('button'); b.textContent = Scenes.list[id].name; b.dataset.id = id; b.onclick = () => { aim = id; showFinder(); }; seg.appendChild(b); });
  function showFinder() { seg.querySelectorAll('button').forEach(b => b.setAttribute('aria-pressed', b.dataset.id === aim)); $('finder').getContext('2d').drawImage(pic(aim).photo, 0, 0); $('import-err').textContent = ''; }
  function begin(id) { if (work.scene !== id || id === 'import') work = id === 'import' ? { scene: id, depth: 60, pins: [] } : fresh(id); store(); location.hash = 'relief'; }
  $('shutter').onclick = () => { haptic(); const f = document.querySelector('.finder'); f.classList.add('flash'); setTimeout(() => { f.classList.remove('flash'); begin(aim); }, 280); };
  $('import').onclick = () => $('file').click();
  $('file').onchange = e => {
    const f = e.target.files[0]; e.target.value = ''; if (!f) return;
    const url = URL.createObjectURL(f), img = new Image();
    img.onload = () => { if (meshes.import) { if (gfx) gfx.drop(meshes.import); delete meshes.import; } imported = Scenes.fromImage(img); URL.revokeObjectURL(url); begin('import'); };
    img.onerror = () => { URL.revokeObjectURL(url); $('import-err').textContent = '无法打开这张照片'; };
    img.src = url;
  };
  const dep = $('depth');
  function showDepth() { dep.value = work.depth; dep.style.setProperty('--v', work.depth + '%'); $('depth-out').textContent = work.depth; }
  dep.oninput = () => { const v = +dep.value; if ((v === 0 || v === 100) && v !== work.depth) haptic(); work.depth = v; showDepth(); };
  dep.onchange = store;
  function showPins() {
    $('pin-count').textContent = `${work.pins.length} / 3`; const l = $('pin-list'); l.textContent = '';
    work.pins.forEach((p, i) => {
      const b = document.createElement('button'), s = document.createElement('span'), m = document.createElement('em');
      s.textContent = `${i + 1}  ${p.q}`; m.textContent = { none: '不限', angle: '角度', band: '深度' }[p.limit]; b.append(s, m); b.onclick = () => openEdit(i); l.appendChild(b);
    });
    $('pins-next').style.visibility = work.pins.length ? '' : 'hidden'; resetMarks();
  }
  function tap(x, y) {
    if (screen !== 'pins' || work.pins.length >= 3) return;
    const h = R.pick(mesh(work.scene), pose(), x, y); if (!h) return;
    haptic(); openEdit(-1, { ...h, q: '', a: '', limit: 'none', yaw: view.ty, pitch: view.tp });
  }
  function showSave() { $('f-depth').textContent = work.depth; $('f-pins').textContent = work.pins.length; $('save-err').textContent = ''; $('save').disabled = false; $('save').textContent = '保存'; $('preview').hidden = true; }
  $('save').onclick = () => {
    if (!work.pins.length) { $('save-err').textContent = '请先放置线索'; return; }
    store(); haptic(); $('save').textContent = '已保存'; $('save').disabled = true; $('preview').hidden = false;
  };

  /* ---------- depth scrubber ---------- */
  const scrub = { v: 0, on: false }, sc = $('scrub');
  function setScrub(v, quiet) {
    const old = scrub.v; scrub.v = clamp(v, 0, 1); scrub.on = screen === 'slice' || scrub.v > .02;
    sc.querySelector('.knob').style.top = (1 - scrub.v) * 100 + '%'; sc.setAttribute('aria-valuenow', Math.round(scrub.v * 100));
    if (!quiet && screen === 'slice') { const now = Math.abs(scrub.v - SL.d) < SL.half; if (now && !SL.lit) haptic(); SL.lit = now; $('slice-answer').disabled = !now || SL.done; }
    else if (!quiet && Math.floor(old * 5) !== Math.floor(scrub.v * 5)) haptic();
  }
  const scMove = e => { const r = sc.getBoundingClientRect(); setScrub(1 - (e.clientY - r.top) / r.height); };
  sc.onpointerdown = e => { sc.setPointerCapture(e.pointerId); scMove(e); }; sc.onpointermove = e => { if (sc.hasPointerCapture(e.pointerId)) scMove(e); };
  sc.onkeydown = e => { const s = { ArrowUp: .02, ArrowRight: .02, ArrowDown: -.02, ArrowLeft: -.02 }[e.key]; if (s) { e.preventDefault(); setScrub(scrub.v + s); } };

  /* ---------- the three mechanics ---------- */
  const peek = { yaw: -25, tol: 6, rect: { u: .333, v: .47, w: .083, h: .125, d: .235 }, done: false, in: false, blend: 0, el: null };
  const plate = [Scenes.tablet('1926', true), Scenes.tablet('1926', false)];
  $('hint').onclick = () => { $('dial').classList.add('hint'); haptic(); };
  const pct = y => (y + MAXY) / (2 * MAXY) * 100;
  const zone = document.querySelector('.dial .zone'); zone.style.left = pct(peek.yaw - peek.tol) + '%'; zone.style.width = peek.tol * 2 / (2 * MAXY) * 100 + '%';
  function stepPeek(q) {
    const now = Math.abs(q.yaw - peek.yaw) <= peek.tol && Math.abs(q.pitch) <= 14, r = peek.rect;
    if (now && !peek.in) haptic(); peek.in = now;
    peek.blend = lerp(peek.blend, now || peek.done ? 1 : 0, .18);
    const a = R.project(q, r.u, r.v, r.d), b = R.project(q, r.u + r.w, r.v + r.h, r.d);
    peek.el.classList.toggle('off', !now || peek.done);
    peek.el.style.transform = `translate(${(a.x + b.x) / 2}px,${(a.y + b.y) / 2}px)`;
    peek.el.style.setProperty('--w', Math.abs(b.x - a.x) + 10 + 'px'); peek.el.style.setProperty('--h', Math.abs(b.y - a.y) + 10 + 'px');
    $('dial').classList.toggle('in', now); document.querySelector('.dial .dot').style.left = pct(q.yaw) + '%';
  }

  const SL = { d: .62, half: .05, lit: false, done: false };
  $('slice-answer').onclick = () => ask('亮起的数字', '7', () => { SL.done = true; $('slice-answer').disabled = true; finish('已找到'); });

  let ghost = {}, goal = {}, ghostMode = 'move', streetFor = '';
  function setGoal() {
    const k = Math.min(W * .4, H * .2);
    goal = { cx: W * .53, cy: H * .43, k, s: PLAY.ghost, yaw: 17, pitch: 3 };
    if (streetFor === W + 'x' + H) return; streetFor = W + 'x' + H;
    const n = Math.min(3, devicePixelRatio || 1), c = $('street'), p = Scenes.street(W * n, H * n, { x: goal.cx * n, y: (goal.cy + k * .99) * n, w: k * 1.5 * n });
    c.width = p.width; c.height = p.height; c.getContext('2d').drawImage(p, 0, 0);
  }
  function resetGhost() { setGoal(); ghost = { ...goal, cx: goal.cx - W * .16, cy: goal.cy + H * .09, k: goal.k * 1.0, yaw: -15, pitch: -8, held: 0, in: false, done: false }; $('done').hidden = true; $('ghost-label').textContent = '对齐'; }
  function turnGhost(dx, dy) { if (!ghost.done) { ghost.yaw = clamp(ghost.yaw + dx * .22, -MAXY, MAXY); ghost.pitch = clamp(ghost.pitch + dy * .2, -MAXP, MAXP); } }
  $('ghost-reset').onclick = resetGhost;
  $('ghost-seg').onclick = e => { const m = e.target.dataset.m; if (!m) return; ghostMode = m; $('ghost-seg').querySelectorAll('button').forEach(b => b.setAttribute('aria-pressed', b.dataset.m === m)); };
  function stepGhost(dt) {
    const off = Math.hypot(ghost.cx - goal.cx, ghost.cy - goal.cy), ang = Math.hypot(ghost.yaw - goal.yaw, ghost.pitch - goal.pitch), size = Math.abs(Math.log(ghost.k / goal.k));
    const now = off < 13 && ang < 5 && size < .06;
    if (now && !ghost.in && !ghost.done) haptic(); ghost.in = now;
    ghost.held = now ? ghost.held + dt : 0;
    if (ghost.held > 550 && !ghost.done) { ghost.done = true; haptic(); $('ghost-label').textContent = '已对齐'; finish('已对齐'); }
    if (ghost.done) ['cx', 'cy', 'k', 'yaw', 'pitch'].forEach(n => { ghost[n] = lerp(ghost[n], goal[n], .2); });
    const score = ghost.done ? 1 : clamp(1 - off / 260 * .5 - ang / 45 * .4 - size * .5, 0, .99);
    $('ghost-score').textContent = Math.round(score * 100) + '%'; $('ghost-bar').style.transform = `scaleX(${score})`;
  }

  /* ---------- frame ---------- */
  function measure() { const r = stage.getBoundingClientRect(); W = r.width; H = r.height; if (gfx) gfx.size(W, H, Math.min(3, devicePixelRatio || 1)); drawn = ''; if (screen === 'ghost') resetGhost(); }
  addEventListener('resize', measure);
  const fresher = list => { const k = list.map(v => typeof v === 'number' ? v.toFixed(2) : v).join(); if (k === drawn) return false; drawn = k; return true; };
  canvas.addEventListener('webglcontextrestored', () => { drawn = ''; });
  function frame(t) {
    const dt = Math.min(60, t - last); last = t; requestAnimationFrame(frame);
    if (!gfx) return;
    const e = 1 - Math.exp(-dt / 70);
    view.yaw = lerp(view.yaw, view.ty, e); view.pitch = lerp(view.pitch, view.tp, e); view.zoom = lerp(view.zoom, view.tz, e);
    if (screen === 'ghost') {
      stepGhost(dt); const m = mesh('facade');
      if (!fresher([screen, W, H, ghost.cx, ghost.cy, ghost.k, ghost.yaw, ghost.pitch, ghost.in || ghost.done])) return;
      gfx.begin(); gfx.relief(m, goal, { rim: [.3, .27, .24, 1] }); gfx.ghost(m, ghost, ghost.in || ghost.done); return;
    }
    if (!layout[screen]) return;
    const q = pose(), m = mesh(layout[screen].scene()), o = {};
    if (scrub.on && !sc.hidden) { o.slice = scrub.v; o.band = screen === 'slice' ? SL.half : bandHalf; }
    if (screen === 'peek') stepPeek(q);
    if (!fresher([screen, W, H, work.scene, q.cx, q.cy, q.k, q.s * 100, q.yaw, q.pitch, o.slice === undefined ? -1 : o.slice * 1000, peek.blend * 10])) return;
    gfx.begin(); gfx.relief(m, q, o);
    if (screen === 'peek') { gfx.card(q, peek.rect, plate[0], plate[1], peek.blend, .5 + .45 * peek.blend); }
    if (o.slice !== undefined) gfx.plane(q, scrub.v);
    placeMarks(m, q);
  }

  /* ---------- screens ---------- */
  function go() {
    let id = location.hash.slice(1); if (!$('s-' + id)) id = 'index';
    if (work.scene === 'import' && !imported) work = fresh('facade');
    if (busy()) close();
    if (gfx) gfx.begin();
    drawn = ''; screen = id; pts.clear(); $('done').hidden = true;
    document.querySelectorAll('.screen').forEach(s => s.classList.toggle('on', s.id === 's-' + id));
    const el = $('s-' + id); stage.className = (el.classList.contains('dark') ? 'dark ' : '') + 'is-' + id + (gfx ? '' : ' no-gl');
    view.yaw = view.pitch = 0; view.zoom = 1; setView(0, 0, 1); tilt.base = null;
    sc.hidden = !(id === 'slice' || (id === 'artifact' && work.pins.some(p => p.limit === 'band')));
    setScrub(0, true);
    if (id === 'capture') showFinder();
    if (id === 'relief') { showDepth(); view.yaw = -30; setView(-20, 8); }
    if (id === 'save') { showSave(); setView(-16, 6); }
    if (id === 'artifact') { $('place').textContent = nameOf(work.scene); work.pins.forEach(p => { delete p.ok; }); view.yaw = 24; setView(-12, 5); }
    if (id === 'peek') { peek.done = peek.in = false; peek.blend = 0; $('dial').classList.remove('hint'); }
    if (id === 'slice') { SL.done = SL.lit = false; setView(-20, 8); setScrub(.12); }
    if (id === 'ghost') resetGhost();
    if (id === 'pins') { setView(-10, 4); showPins(); } else resetMarks();
    document.title = (el.querySelector('header b,h1') || {}).textContent + ' · 原型';
  }
  addEventListener('hashchange', go);
  measure(); go(); requestAnimationFrame(frame);
  if ('serviceWorker' in navigator && /^http/.test(location.protocol)) navigator.serviceWorker.register('sw.js').catch(() => {});
  window.__proto = { view, setView, scrub, peek, SL, get ghost() { return ghost; }, get goal() { return goal; }, get work() { return work; } };
})();
