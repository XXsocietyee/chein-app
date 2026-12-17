/* gameplay · shared Apple-Maps turn-by-turn layer.
   One component (GP.turnNav) for the story leg, the orienteering course,
   and the play-nav page the other destination cards push. It floats as a dark
   sheet over the game (the game stays visible). Dark map, no sounds. */
(function (P) {
  'use strict';
  const GP = P.gp;
  const esc = P.esc;

  const ARROW = {
    straight: 'M36 58 V18 M24 30 L36 16 L48 30',
    depart: 'M36 58 V18 M24 30 L36 16 L48 30',
    right: 'M26 58 V36 C26 22 34 16 50 16 M40 8 L52 16 L40 24',
    left: 'M46 58 V36 C46 22 38 16 22 16 M32 8 L20 16 L32 24',
    'slight-right': 'M28 58 L50 18 M38 20 L52 16 L46 30',
    'slight-left': 'M44 58 L22 18 M34 20 L20 16 L26 30',
    uturn: 'M50 58 V40 C50 22 24 20 24 38 V50 M14 40 L24 54 L34 40',
    arrive: 'M36 62 C36 62 18 40 18 30 a18 18 0 1 1 36 0 C54 40 36 62 36 62',
  };
  const VERB = { depart: '直行', straight: '直行', right: '右转', left: '左转', 'slight-right': '稍向右转', 'slight-left': '稍向左转', uturn: '掉头', arrive: '到达' };
  const GLYPH = { depart: '↑', straight: '↑', right: '↱', left: '↰', 'slight-right': '↗', 'slight-left': '↖', uturn: '⤵', arrive: '●' };
  const T0 = { go: 0.04, arrive: 1, reroute: 0.36, weak: 0.22, paused: 0.5 };

  function phaseOf(state) {
    const s = String(state || '');
    if (s === 'arrive' || s === 'nav-arrive') return 'arrive';
    if (s === 'reroute' || s === 'nav-reroute') return 'reroute';
    if (s === 'weak' || s === 'nav-weak' || s === 'nav-gps') return 'weak';
    if (s === 'paused' || s === 'nav-paused') return 'paused';
    return 'go';
  }
  function reduced() {
    return (GP.reduced && GP.reduced()) || (document.querySelector('.phone') && document.querySelector('.phone').classList.contains('reduce-motion'));
  }
  function spring(opts) {
    if (reduced() || !P.spring) { opts.onUpdate && opts.onUpdate(opts.to, 0); opts.onDone && opts.onDone(); return { stop() {}, value: opts.to }; }
    return P.spring(opts);
  }
  function wrap(d) { while (d > Math.PI) d -= Math.PI * 2; while (d < -Math.PI) d += Math.PI * 2; return d; }
  function kindAt(prev, cur, next) {
    if (!prev) return 'depart';
    if (!next) return 'arrive';
    const a1 = Math.atan2(cur.y - prev.y, cur.x - prev.x);
    const a2 = Math.atan2(next.y - cur.y, next.x - cur.x);
    const deg = wrap(a2 - a1) * 180 / Math.PI;
    if (Math.abs(deg) < 22) return 'straight';
    if (Math.abs(deg) > 150) return 'uturn';
    if (deg > 0) return deg < 48 ? 'slight-right' : 'right';
    return deg > -48 ? 'slight-left' : 'left';
  }
  function withKinds(raw, names) {
    const pts = raw.map((p, i) => ({ x: p[0], y: p[1], street: names[Math.min(i, names.length - 1)] || '' }));
    pts.forEach((p, i) => { p.kind = kindAt(pts[i - 1], p, pts[i + 1]); });
    pts[pts.length - 1].kind = 'arrive';
    return pts;
  }
  function geomOf(pts, meters) {
    const seg = []; let pix = 0;
    for (let i = 1; i < pts.length; i++) { const len = Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y) || 0.001; seg.push(len); pix += len; }
    const cum = [0];
    for (let i = 0; i < seg.length; i++) cum.push(cum[i] + (seg[i] / pix) * meters);
    return { pts, cum, total: meters };
  }
  function poseAt(g, t) {
    const m = Math.max(0, Math.min(g.total, t * g.total));
    let i = 0;
    while (i < g.cum.length - 2 && g.cum[i + 1] <= m + 0.01) i++;
    const a = g.cum[i], b = g.cum[i + 1] || a + 1;
    const f = Math.max(0, Math.min(1, (m - a) / (b - a)));
    const p0 = g.pts[i], p1 = g.pts[Math.min(i + 1, g.pts.length - 1)];
    return { i, f, x: p0.x + (p1.x - p0.x) * f, y: p0.y + (p1.y - p0.y) * f, alpha: Math.atan2(p1.y - p0.y, p1.x - p0.x), m };
  }
  function maneuver(g, pose) {
    const i = pose.i;
    const nxt = g.pts[Math.min(i + 1, g.pts.length - 1)];
    const after = g.pts[i + 2] || null;
    const dist = Math.max(0, (g.cum[i + 1] || g.total) - pose.m);
    return { kind: nxt.kind || 'straight', street: nxt.street || '', dist, then: after ? { kind: after.kind, street: after.street } : null };
  }
  function fmtM(m) {
    m = Math.max(0, Math.round(m));
    if (m >= 1000) { const k = m / 1000; return (k >= 10 ? k.toFixed(0) : k.toFixed(1)) + ' 公里'; }
    return m + ' 米';
  }
  function fmtMin(mins) {
    mins = Math.max(1, Math.round(mins));
    if (mins < 60) return mins + ' 分钟';
    const h = Math.floor(mins / 60), r = mins % 60;
    return r ? h + ' 小时 ' + r + ' 分钟' : h + ' 小时';
  }
  function fmtClock(mins) {
    const d = new Date(Date.now() + mins * 60000);
    return String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0');
  }
  function hashState() {
    const m = (location.hash || '').match(/state=([\w-]+)/);
    return m ? m[1] : 'normal';
  }

  function storyPreset() {
    let dest = '永嘉路红砖街角', stopId = null, chapter = '下一站';
    try {
      const stops = GP.stops(GP.theme());
      const undone = stops.find((s) => !(GP.S && GP.S.done && GP.S.done[s.id])) || stops[0];
      if (undone) { dest = undone.name; stopId = undone.id; chapter = '第 ' + undone.num + ' 站'; }
    } catch (_) { /* theme not ready */ }
    const patch = GP.turnNav.patch;
    if (patch && (!patch.key || patch.key === 'story')) {
      if (patch.dest) dest = patch.dest;
      if (patch.stopId) stopId = patch.stopId;
      if (patch.chapter) chapter = patch.chapter;
    }
    const pts = withKinds(
      [[62, 30], [54, 34], [48, 46], [44, 58], [56, 68], [66, 60]],
      ['永嘉路', '陕西南路', '陕西南路', '襄阳南路', '建国西路', dest]
    );
    pts[pts.length - 1].street = dest;
    return { key: 'story', dest, stopId, chapter, cp: null, meters: 480, minutes: 6, vb: { w: 100, h: 100 }, off: 4, stroke: 1.15, bg: 'photo', pts };
  }
  function orientPreset() {
    let dest = '永嘉路路牌', chapter = '检查点 A', cp = 'A';
    const patch = GP.turnNav.patch;
    if (patch && (!patch.key || patch.key === 'orient')) {
      if (patch.dest) dest = patch.dest;
      if (patch.chapter) chapter = patch.chapter;
      if (patch.cp) cp = patch.cp;
    }
    const pts = withKinds([[58, 42], [64, 36], [68, 32]], ['永嘉路', '永嘉路', dest]);
    pts[pts.length - 1].street = dest;
    return { key: 'orient', dest, stopId: null, chapter, cp, meters: 180, minutes: 3, vb: { w: 100, h: 100 }, off: 4, stroke: 1.15, bg: 'photo', pts };
  }
  function photoTrip(key, dest, chapter, meters, minutes, raw, names) {
    const patch = GP.turnNav.patch;
    let d = dest;
    if (patch && patch.key === key && patch.dest) d = patch.dest;
    const nm = names.slice(); nm[nm.length - 1] = d;
    const pts = withKinds(raw, nm);
    pts[pts.length - 1].street = d;
    return { key, dest: d, stopId: null, chapter, cp: null, meters, minutes, vb: { w: 100, h: 100 }, off: 4, stroke: 1.15, bg: 'photo', pts };
  }
  function roamPreset() {
    const RJ = P.rj;
    let raw = [[40, 620], [120, 600], [180, 520], [240, 500], [300, 440], [280, 380]];
    let vb = { w: 100, h: 100 }, off = 4, stroke = 1.15, bg = 'photo';
    if (RJ && RJ.geo && RJ.geo.ROUTES && RJ.geo.ROUTES.live) {
      const live = RJ.geo.ROUTES.live;
      const at = RJ.poi('p2').at;
      let bi = 0, bd = 1e9;
      live.forEach((p, i) => { const d = Math.hypot(p[0] - at[0], p[1] - at[1]); if (d < bd) { bd = d; bi = i; } });
      const slice = live.slice(0, Math.max(bi, 2) + 1);
      raw = slice.map((p) => [p[0], p[1]]);
      if (Math.hypot(raw[raw.length - 1][0] - at[0], raw[raw.length - 1][1] - at[1]) > 2) raw.push([at[0], at[1]]);
      vb = { w: 400, h: 800 }; off = 18; stroke = 5; bg = 'roam';
    }
    const dest = '外滩源';
    const pts = withKinds(raw, ['中山东一路', '圆明园路', '北京东路', '四川中路', '南苏州路', '福州路', '外白渡桥', dest]);
    pts[pts.length - 1].street = dest;
    pts[pts.length - 1].kind = 'arrive';
    return { key: 'roam', dest, stopId: null, chapter: '外滩源', cp: null, meters: 860, minutes: 14, vb, off, stroke, bg, pts };
  }
  function presetBy(key) {
    if (key === 'orient') return orientPreset();
    if (key === 'roam') return roamPreset();
    if (key === 'poi') return photoTrip('poi', '步高里牌楼', '步高里牌楼', 320, 5, [[58, 48], [62, 44], [66, 40]], ['建国西路', '建国西路', '步高里牌楼']);
    if (key === 'shop') return photoTrip('shop', '这家店', '走到店门口', 400, 6, [[40, 62], [48, 54], [56, 46], [62, 40]], ['衡山路', '衡山路', '天平路', '这家店']);
    if (key === 'fog') return photoTrip('fog', '上海图书馆', '上海图书馆', 540, 8, [[42, 64], [48, 54], [54, 46], [58, 40]], ['湖南路', '湖南路', '淮海中路', '上海图书馆']);
    if (key === 'meet') return photoTrip('meet', '外滩源', '外滩源 · 圆明园路口', 700, 11, [[40, 62], [48, 52], [56, 44], [64, 38], [68, 34]], ['中山东一路', '圆明园路', '北京东路', '四川中路', '外滩源']);
    if (key === 'station' || key === 'team') return photoTrip(key, '老码头', key === 'team' ? '外滩夜行小队' : '老码头', 620, 9, [[40, 66], [48, 56], [56, 48], [60, 42]], ['中山南路', '中山南路', '中山南路', '老码头']);
    return storyPreset();
  }

  function bgHtml(pr) {
    if (pr.bg === 'roam' && P.rj && P.rj.map) {
      let html = P.rj.map({ lit: P.rj.litBy(['live']), pins: ['p1', 'p2', 'p3', 'p4'], labels: false });
      if (P.rj.X) html = P.rj.X(html);
      return `<div class="tn-rj">${html}</div>`;
    }
    return `<div class="tn-photo" style="background-image:url(assets/gameplay/map-9914601-dark.jpg)"></div>`;
  }
  function arrowSvg(cls) {
    return `<svg class="${cls}" viewBox="0 0 72 72" aria-hidden="true"><path fill="none" stroke="#fff" stroke-width="6.5" stroke-linecap="round" stroke-linejoin="round" d="${ARROW.straight}"/></svg>`;
  }

  let seq = 0;

  GP.turnNav = {
    key: 'story',
    patch: null,
    _armed: null,
    _keep: false,
    live: null,
    _sess: null,
    view(key, state) {
      const pr = presetBy(key || this.key || 'story');
      const ph = phaseOf(state);
      const g = geomOf(pr.pts, pr.meters);
      const casing = pr.pts.map((p) => p.x + ',' + p.y).join(' ');
      const sw = pr.stroke, cw = (sw * 1.65).toFixed(2);
      return `<div class="tn-pop"><button type="button" class="tn-scrim" data-gp="tn-end" aria-label="结束导航"></button><div class="tn" data-phase="${ph}" data-bg="${pr.bg}">
        <div class="tn-map"><div class="tn-world">${bgHtml(pr)}
          <svg class="tn-svg" viewBox="0 0 ${pr.vb.w} ${pr.vb.h}" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
            <polyline data-tn-case points="${casing}" fill="none" stroke="#08315c" stroke-width="${cw}" stroke-linejoin="round" stroke-linecap="round"/>
            <polyline data-tn-walk points="" fill="none" stroke="rgba(10,132,255,.35)" stroke-width="${sw}" stroke-linejoin="round" stroke-linecap="round"/>
            <polyline data-tn-rest points="${casing}" fill="none" stroke="#0A84FF" stroke-width="${sw}" stroke-linejoin="round" stroke-linecap="round"/>
            <g data-tn-pin></g>
            <g data-tn-puck></g>
          </svg>
        </div></div>
        <div class="tn-ban" data-tn-ban>
          <div class="tn-man" data-tn-man>${arrowSvg('tn-arrow')}<div><b data-tn-dist> </b><div class="tn-street" data-tn-street> </div></div></div>
          <div class="tn-then" data-tn-then>${arrowSvg('tn-then-arrow')}<span data-tn-then-tx> </span></div>
          <div class="tn-status" data-tn-status hidden><b data-tn-st> </b><span data-tn-ss> </span></div>
        </div>
        <div class="tn-side">
          <button type="button" class="glass-btn" data-gp="tn-overview" aria-label="全览路线"><svg viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" d="M4 8.5 12 4l8 4.5v7L12 20l-8-4.5z"/><path fill="none" stroke="currentColor" stroke-width="1.8" d="M12 4v16M4 8.5l8 4 8-4"/></svg></button>
          <button type="button" class="glass-btn" data-gp="tn-compass" aria-label="朝向"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="1.6"/><g data-tn-needle><path d="M12 3.8 14.1 12 12 10.6 9.9 12Z" fill="#FF453A"/><path d="M12 20.2 9.9 12 12 13.4 14.1 12Z" fill="currentColor" opacity=".55"/></g></svg></button>
          <button type="button" class="glass-btn tn-on" data-gp="tn-recenter" aria-label="回到当前位置"><svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="12" cy="12" r="3.2" fill="none" stroke="currentColor" stroke-width="1.8"/><path fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" d="M12 3v3.2M12 17.8V21M3 12h3.2M17.8 12H21"/></svg></button>
        </div>
        <div class="tn-card" data-tn-card>
          <div class="tn-metrics">
            <div><b data-tn-eta>--:--</b><span>预计到达</span></div>
            <div><b data-tn-rem> </b><span>剩余时间</span></div>
            <div><b data-tn-rdist> </b><span>剩余距离</span></div>
          </div>
          <button type="button" class="tn-resume" data-gp="tn-resume" data-tn-resume hidden>继续导航</button>
          <button type="button" class="tn-end" data-gp="tn-end">结束导航</button>
        </div>
        <div class="tn-arrived" data-tn-arrived hidden>
          <div class="k">到达</div>
          <h3 data-tn-dest>${esc(pr.dest)}</h3>
          <p>步行结束，就在这里</p>
          <button type="button" class="tn-go" data-gp="tn-begin">开始这一关</button>
          <button type="button" class="tn-end" data-gp="tn-end">结束导航</button>
        </div>
      </div></div>`;
    },
    mount(root, key, state) {
      const my = ++seq;
      const pr = presetBy(key || this.key || 'story');
      this.key = pr.key;
      const g = geomOf(pr.pts, pr.meters);
      const el = root.querySelector('.tn');
      if (!el) return;
      let phase = phaseOf(state);
      let t = T0[phase];
      if (this._keep && this.live && typeof this.live.t === 'number') t = this.live.t;
      this._keep = false;
      const armed = this._armed;
      this._armed = null;
      const top = GP.top();
      const back = armed || { page: top && top.dataset.page, state: 'normal', pop: (top && top.dataset.page) === 'play-nav' };
      const map = el.querySelector('.tn-map');
      const world = el.querySelector('.tn-world');
      const walk = el.querySelector('[data-tn-walk]');
      const rest = el.querySelector('[data-tn-rest]');
      const puck = el.querySelector('[data-tn-puck]');
      const pin = el.querySelector('[data-tn-pin]');
      const ban = el.querySelector('[data-tn-ban]');
      const manEl = el.querySelector('[data-tn-man]');
      const thenEl = el.querySelector('[data-tn-then]');
      const thenTx = el.querySelector('[data-tn-then-tx]');
      const statusEl = el.querySelector('[data-tn-status]');
      const distEl = el.querySelector('[data-tn-dist]');
      const streetEl = el.querySelector('[data-tn-street]');
      const arrow = el.querySelector('.tn-arrow path');
      const thenArrow = el.querySelector('.tn-then-arrow path');
      const stT = el.querySelector('[data-tn-st]');
      const stS = el.querySelector('[data-tn-ss]');
      const etaEl = el.querySelector('[data-tn-eta]');
      const remEl = el.querySelector('[data-tn-rem]');
      const rdEl = el.querySelector('[data-tn-rdist]');
      const card = el.querySelector('[data-tn-card]');
      const arrived = el.querySelector('[data-tn-arrived]');
      const destEl = el.querySelector('[data-tn-dest]');
      const resumeBtn = el.querySelector('[data-tn-resume]');
      const overviewBtn = el.querySelector('[data-gp="tn-overview"]');
      const recenterBtn = el.querySelector('[data-gp="tn-recenter"]');
      const needle = el.querySelector('[data-tn-needle]');
      const last = g.pts[g.pts.length - 1];
      const pk = pr.vb.w / 100;
      pin.innerHTML = `<g transform="translate(${last.x} ${last.y}) scale(${pk})"><path d="M0 2.2 C0 2.2 -3.3 -1.6 -3.3 -3.6 a3.3 3.3 0 1 1 6.6 0 C3.3 -1.6 0 2.2 0 2.2Z" fill="#FF453A" stroke="#fff" stroke-width="1.1"/><circle cy="-3.6" r="1.15" fill="#fff"/></g>`;
      destEl.textContent = pr.dest;
      let mode = 'follow';
      let off = phase === 'reroute' ? 1 : 0;
      let cam = { tx: 0, ty: 0, theta: 0, s: 1 };
      let camSpring = null;
      let camReady = false;
      let lastSeg = -1;
      let rerouteUntil = phase === 'reroute' ? performance.now() + 7000 : 0;
      let rejoining = false;
      let stepAt = performance.now();
      let lastNow = performance.now();
      let banSpring = null;
      const sess = { phase, back, preset: pr, _mode: 'follow' };
      this._sess = sess;
      const alive = () => my === seq && root.isConnected;
      const size = () => ({ vw: map.clientWidth || root.clientWidth || 402, vh: map.clientHeight || root.clientHeight || 874 });
      function toLocal(x, y, vw, vh) {
        const s0 = Math.max(vw / pr.vb.w, vh / pr.vb.h);
        const ox = (vw - pr.vb.w * s0) / 2, oy = (vh - pr.vb.h * s0) / 2;
        return { px: ox + x * s0, py: oy + y * s0 };
      }
      function camFrom(theta, s, local, vw, vh, focus) {
        const c = Math.cos(theta), sn = Math.sin(theta);
        const rx = s * (local.px * c - local.py * sn);
        const ry = s * (local.px * sn + local.py * c);
        return { tx: (focus ? focus.x : vw * 0.5) - rx, ty: (focus ? focus.y : vh * 0.6) - ry, theta, s };
      }
      function overviewTarget(vw, vh) {
        let minX = 1e9, minY = 1e9, maxX = -1e9, maxY = -1e9;
        g.pts.forEach((p) => { const q = toLocal(p.x, p.y, vw, vh); minX = Math.min(minX, q.px); minY = Math.min(minY, q.py); maxX = Math.max(maxX, q.px); maxY = Math.max(maxY, q.py); });
        const bw = Math.max(8, maxX - minX), bh = Math.max(8, maxY - minY);
        const s = Math.min((vw * 0.72) / bw, (vh * 0.55) / bh);
        const cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
        return { tx: vw / 2 - s * cx, ty: vh * 0.46 - s * cy, theta: 0, s };
      }
      function desired(vw, vh, puckXY) {
        const local = toLocal(puckXY.x, puckXY.y, vw, vh);
        if (mode === 'overview') return overviewTarget(vw, vh);
        const theta = mode === 'north' ? 0 : (-Math.PI / 2 - puckXY.alpha);
        const s = 2.15;
        return camFrom(theta, s, local, vw, vh, null);
      }
      function imageBounds(vw, vh) {
        const s0 = Math.max(vw / pr.vb.w, vh / pr.vb.h);
        const W = pr.vb.w * s0, H = pr.vb.h * s0;
        const ox = (vw - W) / 2, oy = (vh - H) / 2;
        return { minX: ox, minY: oy, maxX: ox + W, maxY: oy + H };
      }
      function clampCam(box) {
        if (mode === 'overview' || pr.bg !== 'photo') return cam;
        const b = imageBounds(box.vw, box.vh);
        const c = Math.cos(cam.theta), sn = Math.sin(cam.theta), s = cam.s || 1;
        const loc = [[0, 0], [box.vw, 0], [0, box.vh], [box.vw, box.vh]].map(([sx, sy]) => {
          const dx = sx - cam.tx, dy = sy - cam.ty;
          return { x: (dx * c + dy * sn) / s, y: (-dx * sn + dy * c) / s };
        });
        const minX = Math.min.apply(null, loc.map((p) => p.x)), maxX = Math.max.apply(null, loc.map((p) => p.x));
        const minY = Math.min.apply(null, loc.map((p) => p.y)), maxY = Math.max.apply(null, loc.map((p) => p.y));
        const spanX = maxX - minX, spanY = maxY - minY, bw = b.maxX - b.minX, bh = b.maxY - b.minY;
        let shiftX = 0, shiftY = 0;
        if (spanX >= bw) shiftX = ((b.minX + b.maxX) - (minX + maxX)) / 2;
        else if (minX < b.minX) shiftX = b.minX - minX;
        else if (maxX > b.maxX) shiftX = b.maxX - maxX;
        if (spanY >= bh) shiftY = ((b.minY + b.maxY) - (minY + maxY)) / 2;
        else if (minY < b.minY) shiftY = b.minY - minY;
        else if (maxY > b.maxY) shiftY = b.maxY - maxY;
        if (!shiftX && !shiftY) return cam;
        return {
          tx: cam.tx + s * (-shiftX * c + shiftY * sn),
          ty: cam.ty + s * (-shiftX * sn - shiftY * c),
          theta: cam.theta, s: cam.s,
        };
      }
      function apply() {
        const box = size();
        const adj = clampCam(box);
        world.style.transform = `translate(${adj.tx.toFixed(1)}px,${adj.ty.toFixed(1)}px) rotate(${(adj.theta * 180 / Math.PI).toFixed(2)}deg) scale(${adj.s.toFixed(4)})`;
        if (needle) needle.setAttribute('transform', `rotate(${(-cam.theta * 180 / Math.PI).toFixed(1)} 12 12)`);
      }
      function settle(target) {
        if (camSpring) camSpring.stop();
        const from = { tx: cam.tx, ty: cam.ty, theta: cam.theta, s: cam.s };
        const toTh = from.theta + wrap(target.theta - from.theta);
        camSpring = spring({
          from: 0, to: 100, response: 0.45, damping: 0.86,
          onUpdate(v) {
            if (!alive()) return;
            const u = v / 100;
            cam.tx = from.tx + (target.tx - from.tx) * u;
            cam.ty = from.ty + (target.ty - from.ty) * u;
            cam.s = from.s + (target.s - from.s) * u;
            cam.theta = from.theta + (toTh - from.theta) * u;
            apply();
          },
          onDone() { camSpring = null; },
        });
      }
      function buttons() {
        overviewBtn.classList.toggle('on', mode === 'overview');
        recenterBtn.classList.toggle('tn-on', mode === 'follow');
      }
      function popBanner() {
        if (banSpring) banSpring.stop();
        banSpring = spring({
          from: 0, to: 100, response: 0.38, damping: 0.78,
          onUpdate(v) {
            const u = v / 100;
            ban.style.transform = `translateY(${(-10 * (1 - u)).toFixed(2)}px) scale(${(0.94 + 0.06 * u).toFixed(4)})`;
          },
        });
      }
      function showStatus(title, sub, warn) {
        manEl.hidden = true; thenEl.hidden = true; statusEl.hidden = false;
        statusEl.classList.toggle('warn', !!warn);
        stT.textContent = title; stS.textContent = sub || ''; stS.hidden = !sub;
      }
      function showMan(man) {
        statusEl.hidden = true; manEl.hidden = false;
        arrow.setAttribute('d', ARROW[man.kind] || ARROW.straight);
        distEl.textContent = fmtM(man.dist);
        streetEl.textContent = man.street;
        if (man.then && man.kind !== 'arrive') {
          thenEl.hidden = false;
          thenArrow.setAttribute('d', ARROW[man.then.kind] || ARROW.straight);
          thenTx.textContent = '然后' + (VERB[man.then.kind] || '直行') + ' · ' + man.then.street;
        } else thenEl.hidden = true;
      }
      function publish(man, remain) {
        const glyph = phase === 'reroute' || phase === 'weak' ? '!' : phase === 'paused' ? 'Ⅱ' : (GLYPH[man.kind] || '↑');
        const distLabel = Math.max(0, Math.round(phase === 'arrive' ? 0 : man.dist)) + ' m';
        const street = man.street || pr.dest;
        const verb = VERB[man.kind] || '直行';
        const statusSub = phase === 'reroute' ? '已偏离路线，正在重新规划' : phase === 'weak' ? 'GPS 信号弱' : phase === 'paused' ? '导航已暂停' : '';
        GP.turnNav.live = GP.turnNav.live || {};
        const live = GP.turnNav.live;
        live.glyph = glyph; live.distLabel = distLabel; live.street = street;
        live.title = pr.dest; live.progress = Math.max(0, Math.min(1, t));
        live.phase = phase; live.t = t; live.hint = statusSub || ('沿' + street);
        live.sub = statusSub || (verb + ' · ' + street + ' · 剩余 ' + fmtM(remain));
        const a = P.play && P.play.active;
        if (a) { a.dist = Math.max(0, Math.round(remain)); a.next = pr.dest; }
      }
      function paint(pose, man) {
        const pts = g.pts;
        const walked = pts.slice(0, pose.i + 1).concat([{ x: pose.x, y: pose.y }]);
        const ahead = [{ x: pose.x, y: pose.y }].concat(pts.slice(pose.i + 1));
        walk.setAttribute('points', walked.map((p) => p.x.toFixed(1) + ',' + p.y.toFixed(1)).join(' '));
        rest.setAttribute('points', ahead.map((p) => p.x.toFixed(1) + ',' + p.y.toFixed(1)).join(' '));
        const perp = off * pr.off;
        const ox = pose.x + Math.cos(pose.alpha + Math.PI / 2) * perp;
        const oy = pose.y + Math.sin(pose.alpha + Math.PI / 2) * perp;
        const deg = (pose.alpha * 180 / Math.PI) + 90;
        const boxNow = size();
        const s0 = Math.max((boxNow.vw || 402) / pr.vb.w, (boxNow.vh || 874) / pr.vb.h);
        const zoom = cam.s > 0.2 ? cam.s : (phase === 'arrive' ? 1.8 : 2.15);
        const ms = 9.2 / Math.max(0.4, s0 * zoom);
        const sw = (11 / Math.max(0.4, s0 * zoom)).toFixed(2);
        walk.setAttribute('stroke-width', sw);
        rest.setAttribute('stroke-width', sw);
        const casing = el.querySelector('[data-tn-case]');
        if (casing) casing.setAttribute('stroke-width', (sw * 1.65).toFixed(2));
        const pinG = pin.querySelector('g');
        if (pinG) pinG.setAttribute('transform', `translate(${last.x} ${last.y}) scale(${ms.toFixed(3)})`);
        puck.innerHTML = `<g transform="translate(${ox.toFixed(2)} ${oy.toFixed(2)}) rotate(${deg.toFixed(1)}) scale(${ms.toFixed(3)})"><path class="tn-cone" d="M0 0 L-3.2 -8 L3.2 -8 Z"/><circle r="2.35" fill="#0A84FF" stroke="#fff" stroke-width="1.05"/><path d="M0 -1.7 L1.35 1.15 H-1.35 Z" fill="#fff"/></g>`;
        const remain = Math.max(0, pr.meters - pose.m);
        const mins = phase === 'arrive' ? 0 : pr.minutes * (remain / pr.meters);
        etaEl.textContent = fmtClock(mins);
        remEl.textContent = phase === 'arrive' ? '0 分钟' : fmtMin(Math.max(1, mins));
        rdEl.textContent = fmtM(remain);
        resumeBtn.hidden = phase !== 'paused';
        const showArr = phase === 'arrive';
        card.hidden = showArr; arrived.hidden = !showArr;
        if (phase === 'arrive') ban.hidden = true;
        else {
          ban.hidden = false;
          if (phase === 'reroute') showStatus('已偏离路线，正在重新规划', '', false);
          else if (phase === 'weak') showStatus('GPS 信号弱', '到开阔处等几秒', true);
          else if (phase === 'paused') showStatus('导航已暂停', '', false);
          else showMan(man);
        }
        const dock = showArr ? arrived : card;
        const side = el.querySelector('.tn-side');
        if (side && dock && !dock.hidden) {
          const lift = dock.offsetHeight + 26;
          if (side._lift !== lift) { side._lift = lift; side.style.bottom = lift + 'px'; }
        }
        publish(man, remain);
        buttons();
        if (!sess.told) { sess.told = true; if (P.island) P.island.refresh(); }
        return { x: ox, y: oy, alpha: pose.alpha };
      }
      sess.togglePause = () => {
        if (!alive()) return;
        if (phase === 'paused') phase = sess._resume || 'go';
        else { sess._resume = phase === 'arrive' || phase === 'weak' || phase === 'reroute' ? phase : 'go'; phase = 'paused'; }
        sess.phase = phase;
        const pose = poseAt(g, t);
        paint(pose, maneuver(g, pose));
        if (P.island) P.island.refresh();
      };
      sess.modeTo = (next) => {
        if (!alive()) return;
        mode = next;
        const pose = poseAt(g, t);
        const man = maneuver(g, pose);
        const puckXY = paint(pose, man);
        const box = size();
        settle(desired(box.vw, box.vh, puckXY));
      };
      if (phase === 'reroute') { try { P.haptic('warning'); } catch (_) { /* no haptic */ } }
      if (phase === 'arrive') arrived.hidden = false;
      popBanner();
      const loop = (now) => {
        if (!alive()) return;
        const dt = Math.min(0.05, (now - lastNow) / 1000); lastNow = now;
        if (phase === 'reroute' && !rejoining && rerouteUntil && now >= rerouteUntil) {
          rejoining = true;
          spring({
            from: 100, to: 0, response: 0.5, damping: 0.85,
            onUpdate(v) { off = v / 100; },
            onDone() {
              if (!alive()) return;
              off = 0; phase = 'go'; sess.phase = 'go'; rejoining = false;
              try { P.haptic('success'); } catch (_) { /* no haptic */ }
              showMan(maneuver(g, poseAt(g, t)));
            },
          });
        }
        if (phase === 'go') {
          if (reduced()) {
            if (now - stepAt > 2400) {
              const pose0 = poseAt(g, t);
              const boundary = (g.cum[Math.min(pose0.i + 1, g.cum.length - 1)] || g.total) / g.total;
              t = Math.min(1, boundary + 0.0001);
              stepAt = now;
            }
          } else t = Math.min(1, t + dt / 26);
          if (t >= 0.998) {
            t = 1; phase = 'arrive'; sess.phase = 'arrive';
            try { P.haptic('success'); } catch (_) { /* no haptic */ }
            arrived.hidden = false; card.hidden = true;
            arrived.style.transform = 'translateY(48px)';
            spring({ from: 48, to: 0, response: 0.42, damping: 0.8, onUpdate(v) { if (alive()) arrived.style.transform = `translateY(${v}px)`; } });
          }
        }
        const pose = poseAt(g, t);
        const man = maneuver(g, pose);
        if (lastSeg < 0) lastSeg = pose.i;
        else if (pose.i !== lastSeg) {
          lastSeg = pose.i;
          if (phase === 'go') { try { P.haptic('medium'); } catch (_) { /* no haptic */ } popBanner(); }
        }
        const puckXY = paint(pose, man);
        const box = size();
        if (box.vw < 20) { requestAnimationFrame(loop); return; }
        if (!camReady) {
          cam = desired(box.vw, box.vh, puckXY); apply(); camReady = true;
        } else if (!camSpring && (mode === 'follow' || mode === 'north')) {
          const want = desired(box.vw, box.vh, puckXY);
          const th = cam.theta + wrap(want.theta - cam.theta) * (reduced() ? 1 : Math.min(1, dt * 8));
          const local = toLocal(puckXY.x, puckXY.y, box.vw, box.vh);
          cam = camFrom(th, want.s, local, box.vw, box.vh, null);
          apply();
        } else if (!camSpring && mode === 'overview') {
          /* hold the settled overview */
        }
        requestAnimationFrame(loop);
      };
      requestAnimationFrame(() => requestAnimationFrame(() => { if (alive()) loop(performance.now()); }));
    },
    pause() {
      if (this._sess && this._sess.togglePause) this._sess.togglePause();
      else if (this._iframePause) this._iframePause();
    },
    open() {
      const top = GP.top();
      if (top && top.querySelector('.tn')) return;
      if (this._iframeOpen) return;
      const key = this.key || 'story';
      const paused = this.live && this.live.phase === 'paused';
      this._keep = true;
      const hosts = { story: 'play-session', orient: 'orienteering', roam: 'roam-session' };
      const host = hosts[key];
      if (host) {
        const st = paused ? 'nav-paused' : 'nav';
        if (top && top.dataset.page === host) P.nav.setState(st);
        else P.nav.push(host, {}, st);
      } else P.nav.push('play-nav', {}, paused ? 'paused' : 'navigating');
    },
  };

  function endNav() {
    const s = GP.turnNav._sess;
    try { P.haptic('light'); } catch (_) { /* no haptic */ }
    GP.turnNav.live = null;
    seq++;
    GP.turnNav._sess = null;
    if (P.island) P.island.refresh();
    P.toast('导航已结束');
    if (!s) return;
    const back = s.back || {};
    if (back.pop) { P.nav.pop(); return; }
    const top = GP.top();
    if (back.page && top && top.dataset.page === back.page) P.nav.setState(back.state || 'normal');
    else if (back.page) P.nav.push(back.page, {}, back.state || 'normal');
    else P.nav.pop();
  }
  function beginNav() {
    const s = GP.turnNav._sess;
    const pr = (s && s.preset) || presetBy(GP.turnNav.key || 'story');
    try { P.haptic('success'); } catch (_) { /* no haptic */ }
    GP.turnNav.live = null;
    seq++;
    GP.turnNav._sess = null;
    if (P.island) P.island.refresh();
    const page = GP.top() && GP.top().dataset.page;
    if (pr.key === 'story') {
      if (GP.S) { GP.S.cur = pr.stopId; GP.S.arrived = pr.stopId; }
      if (page === 'play-session') { P.nav.setState('normal'); setTimeout(() => P.openSheet('stop'), 320); }
      else { P.nav.push('play-session'); setTimeout(() => P.openSheet('stop'), 500); }
      return;
    }
    if (pr.key === 'orient') {
      const punch = () => {
        const b = document.createElement('button');
        b.dataset.gp = 'cp-punch'; b.dataset.cp = pr.cp || 'A'; b.hidden = true;
        document.getElementById('phone').appendChild(b); b.click(); b.remove();
      };
      if (page !== 'orienteering') { P.nav.push('orienteering', {}, 'running'); setTimeout(punch, 400); }
      else { P.nav.setState('running'); setTimeout(punch, 350); }
      return;
    }
    if (pr.key === 'roam') {
      const RJ = P.rj;
      if (RJ && RJ.live) {
        RJ.live.wait = 'p2';
        if (!RJ.live.arrived || !RJ.live.arrived.add) RJ.live.arrived = new Set();
        RJ.live.arrived.add('p2');
        RJ.live.paused = true;
      }
      if (page === 'roam-session') P.nav.setState('arrived');
      else P.nav.push('roam-session', {}, 'arrived');
      return;
    }
    if (pr.key === 'poi') { P.nav.push('poi-challenge', {}, 'photo'); return; }
    if (pr.key === 'shop') { P.nav.push('monopoly', {}, 'place'); return; }
    if (pr.key === 'fog') { P.nav.push('city-fog', {}, 'place'); return; }
    if (pr.key === 'station' || pr.key === 'team') { P.nav.push('play-arrive', {}, 'in-range'); return; }
    if (pr.key === 'meet') { P.toast('已到达集合点 · 外滩源'); P.nav.push('journey-seats'); return; }
    P.toast('已到达 ' + pr.dest);
    endNav();
  }

  GP.on('tn-open', (el) => {
    const key = el.dataset.tn || 'story';
    GP.turnNav.key = key;
    const patch = { key };
    if (el.dataset.dest) patch.dest = el.dataset.dest;
    if (el.dataset.id && GP.theme) {
      const n = (GP.theme().nodes || {})[el.dataset.id];
      if (n) { patch.dest = n.name; patch.stopId = el.dataset.id; patch.chapter = '第 ' + n.num + ' 站'; if (GP.S) GP.S.cur = el.dataset.id; }
    }
    GP.turnNav.patch = patch;
    P.closeOverlays && P.closeOverlays();
    const top = GP.top();
    const page = top && top.dataset.page;
    const def = page && P.pages[page];
    const states = (def && def.states) || [];
    const cur = hashState();
    if (states.indexOf('nav') >= 0 && page !== 'play-nav') {
      GP.turnNav._armed = { page, state: cur.indexOf('nav') === 0 ? 'normal' : cur, pop: false };
      P.nav.setState('nav');
    } else {
      GP.turnNav._armed = { pop: true };
      P.nav.push('play-nav', {}, 'navigating');
    }
  });
  GP.on('tn-end', () => endNav());
  GP.on('tn-begin', () => beginNav());
  GP.on('tn-overview', () => { const s = GP.turnNav._sess; if (!s || !s.modeTo) return; s.modeTo(s._mode === 'overview' ? 'follow' : 'overview'); s._mode = s._mode === 'overview' ? 'follow' : 'overview'; });
  GP.on('tn-compass', () => { const s = GP.turnNav._sess; if (!s || !s.modeTo) return; const next = s._mode === 'north' ? 'follow' : 'north'; s._mode = next; s.modeTo(next); });
  GP.on('tn-recenter', () => { const s = GP.turnNav._sess; if (!s || !s.modeTo) return; s._mode = 'follow'; s.modeTo('follow'); });
  GP.on('tn-resume', () => { const s = GP.turnNav._sess; if (s && s.phase === 'paused' && s.togglePause) s.togglePause(); });

  P.page({
    id: 'play-nav', title: '导航', area: '玩法', route: null, nav: false,
    states: ['navigating', 'arrive', 'reroute', 'weak', 'paused'],
    render: ({ state }) => `<div class="tn-stage" aria-hidden="true"></div>` + GP.turnNav.view(GP.turnNav.key || 'story', state),
    bind: (root, { state }) => GP.turnNav.mount(root, GP.turnNav.key || 'story', state),
  });

  if (!document.getElementById('tn-css')) {
    const st = document.createElement('style'); st.id = 'tn-css';
    st.textContent = `
.screen:has(.tn){overflow:hidden}
.phone:has(.tn) .tabbar{opacity:0;pointer-events:none;transform:translateY(16px)}
.tn-stage{position:absolute;inset:0;background:#0e1218 url(assets/gameplay/map-9914601-dark.jpg) center/cover}
.tn-pop{position:absolute;inset:0;z-index:40;pointer-events:none}
.tn-scrim{position:absolute;inset:0;border:0;padding:0;background:rgba(0,0,0,.28);pointer-events:auto;cursor:pointer}
.tn{position:absolute;left:8px;right:8px;bottom:8px;top:100px;border-radius:34px;overflow:hidden;background:#1C1C1E;color:#fff;pointer-events:auto;box-shadow:0 30px 80px rgba(0,0,0,.5)}
.tn-map{position:absolute;inset:0;overflow:hidden;background:#0c1014;container-type:size}
.tn-map::after{content:"";position:absolute;inset:0;pointer-events:none;background:radial-gradient(ellipse at 50% 46%,transparent 42%,rgba(0,0,0,.38))}
.tn-world{position:absolute;inset:0;transform-origin:0 0;will-change:transform;overflow:visible}
.tn-photo,.tn-rj,.tn-svg{position:absolute;inset:0;width:100%;height:100%}
.tn[data-bg="photo"] .tn-photo,.tn[data-bg="photo"] .tn-svg{inset:auto;width:max(100cqw,100cqh);height:max(100cqw,100cqh);left:50%;top:50%;transform:translate(-50%,-50%)}
.tn-photo{background:center/cover no-repeat #0c1014}
.tn-rj svg{width:100%;height:100%;display:block}
.tn-cone{fill:rgba(10,132,255,.38)}
.tn-ban{position:absolute;left:12px;right:12px;top:12px;z-index:4;border-radius:26px;overflow:hidden;background:rgba(12,18,28,.78);backdrop-filter:blur(28px) saturate(180%);-webkit-backdrop-filter:blur(28px) saturate(180%);border:.5px solid rgba(255,255,255,.16);box-shadow:0 12px 32px rgba(0,0,0,.38);transform-origin:50% 0}
.tn-man{display:flex;align-items:center;gap:6px;padding:8px 16px 8px 8px}
.tn-arrow{width:64px;height:64px;flex:0 0 auto}
.tn-man b{display:block;font:700 32px/1 var(--sys);font-variant-numeric:tabular-nums;letter-spacing:-.4px}
.tn-street{font:600 15px/1.25 var(--sys);margin-top:3px}
.tn-then{display:flex;align-items:center;gap:8px;margin:0 10px 10px;padding:7px 10px;border-radius:14px;background:rgba(255,255,255,.08);font:600 13px/1.2 var(--sys);color:rgba(255,255,255,.88)}
.tn-then-arrow{width:18px;height:18px;flex:0 0 auto}
.tn-status{padding:16px 18px 16px}
.tn-status b{display:block;font:700 18px/1.3 var(--sys)}
.tn-status span{display:block;margin-top:4px;font:500 13px/1.35 var(--sys);color:rgba(255,255,255,.74)}
.tn-status.warn b{color:#FFB340}
.tn-side{position:absolute;right:12px;bottom:172px;z-index:4;display:flex;flex-direction:column;gap:10px}
.tn-side .glass-btn{width:44px;min-width:44px;padding:0}
.tn-side .glass-btn.tn-on{background:#0A84FF;color:#fff;border-color:transparent}
.tn-side .glass-btn.on{box-shadow:0 0 0 2px #0A84FF}
.tn-card,.tn-arrived{position:absolute;left:12px;right:12px;bottom:14px;z-index:4;border-radius:28px;padding:14px 14px 12px;background:rgba(16,20,28,.78);backdrop-filter:blur(28px) saturate(180%);-webkit-backdrop-filter:blur(28px) saturate(180%);border:.5px solid rgba(255,255,255,.16);box-shadow:0 16px 40px rgba(0,0,0,.42)}
.tn-metrics{display:flex;gap:8px;margin-bottom:12px}
.tn-metrics div{flex:1;min-width:0}
.tn-metrics b{display:block;font:700 20px/1.15 var(--sys);font-variant-numeric:tabular-nums;white-space:nowrap}
.tn-metrics span{font:500 11px/1.3 var(--sys);color:rgba(255,255,255,.62)}
.tn-end{width:100%;height:48px;border:0;border-radius:24px;cursor:pointer;background:rgba(255,69,58,.2);color:#FF6961;font:700 17px var(--sys)}
.tn-end:active,.tn-go:active,.tn-resume:active{transform:scale(.98)}
.tn-resume{width:100%;height:48px;border:0;border-radius:24px;cursor:pointer;margin-bottom:8px;background:#0A84FF;color:#fff;font:700 17px var(--sys)}
.tn-arrived .k{font:700 13px var(--sys);letter-spacing:.08em;color:#30D158}
.tn-arrived h3{margin:4px 0 2px;font:800 28px/1.15 var(--sys)}
.tn-arrived p{margin:0 0 14px;font:500 15px/1.35 var(--sys);color:rgba(255,255,255,.78)}
.tn-go{width:100%;height:50px;border:0;border-radius:25px;background:#fff;color:#000;font:700 17px var(--sys);cursor:pointer;margin-bottom:8px}
@media (prefers-reduced-motion:reduce){.tn-cone{animation:none}}
`;
    document.head.appendChild(st);
  }
})(window.Proto);
