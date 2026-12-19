/* owner-1219f · lane R4 (gameplay · roam-journey · scan-collectible) — full restyle to direction A 朱印.
   This file is the lane's shared layer; it loads after every gameplay page and before roam-journey / scan-collectible
   (their own zzzz-r4-1219f.js files add per-page rebuilds on top of P.r4).

   What it does, for every page and every state in the three folders:
   1. Appearance by role (OWNER-DECISIONS #12): player pages are direction A dark (paper #15110D, card #231D17, ink
      #F2EBDF, cinnabar #FF6F61); the two merchant pages (sc-merchant-home, sc-make) are direction A light.
      Tokens are set on the page (.screen.r4s / .r4l) and on the phone while one of our pages is on top, so sheets,
      dialogs and toasts opened from it match. Native: CheinDesign colour sets (DESIGN-DIRECTION §3 table A).
   2. Warm neutral ramp: the lanes' own stylesheets and inline styles used iOS greys (#000 / #1C1C1E / #2C2C2E /
      rgba(255,255,255,a)); every neutral is mapped onto A's paper → ink ramp (light pages: inverted, cards white).
      Saturated colours (status, map, art) are kept. Class-C game boards (monopoly, mist, the owner's games/) are not
      touched — they keep their own looks inside native chrome.
   3. Native parts (NATIVE-RULES §2): inset-grouped lists 26 pt corners / 20 pt margins / ≥ 52 pt rows, underline tabs →
      segmented control, chips → button toggles, one white prominent button, glass only on bars / buttons / sheets,
      sheet Close leading, 28–32 pt section spacing, ≤ 2 text sizes per card.
   4. Signature (A): the cinnabar seal kit P.r4.seal / sealRow / stamp moment, used by the per-page rebuilds. */
(function (P) {
  'use strict';
  const R4 = (P.r4 = P.r4 || {});
  const esc = P.esc;

  /* ---------------- page sets ---------------- */
  R4.LIGHT = ['sc-merchant-home', 'sc-make'];
  /* class per NATIVE-RULES §0 (S system · H hybrid · C creative/game) — used by the report and by the palette pass */
  R4.CLASS = {
    'city-fog': 'C', monopoly: 'C', orienteering: 'C', 'play-session': 'H', 'play-nav': 'H', 'play-kit': 'C', 'play-sensor': 'C',
    'xmas-hunt': 'C', 'xmas-intro': 'C', 'journey-xmas': 'C', 'journey-xmas-city': 'C', 'roam-session': 'C', 'p3-badge-3d': 'C',
    'p3-stamp-camera': 'C', 'sc-find': 'C', 'theme-editor': 'C', 'theme-picker': 'H', 'poi-challenge': 'H',
    'free-explore': 'S', 'play-arrive': 'H', 'play-proof': 'H', 'play-scan': 'S', 'play-lead': 'H', 'play-circle': 'H', 'play-merchant': 'H',
    'playkit-holder': 'S', 'fe-play': 'H', 'play-hub': 'H', 'play-recap': 'H',
    'journey-landing': 'H', 'journey-promo': 'S', 'journey-report': 'H', 'journey-seats': 'H', 'journey-settle': 'H',
    'p3-badge-wall': 'H', 'p3-object-cards': 'H', 'p3-stamp-album': 'H', 'city-stamp': 'H', 'citynode-code': 'S',
    'official-route': 'H', 'official-routes': 'S', 'poi-detail': 'H', 'roam-history': 'S', 'roam-map': 'H', 'roam-nearby': 'H',
    'roam-passport': 'H', 'roam-record': 'H', 'roam-start': 'H', 'tools-anniversary': 'H', 'tools-export': 'S', 'tools-goals': 'S',
    'tools-monthly-recap': 'H', 'sc-make': 'H', 'sc-merchant-home': 'S', 'sc-collection': 'H', 'sc-item': 'H', roam: 'H',
  };
  R4.IDS = Object.keys(R4.CLASS);
  const SET = new Set(R4.IDS);
  const LIGHT = new Set(R4.LIGHT);
  /* game renderers that keep their own colours (class C content layer) */
  const KEEP_PALETTE = new Set(['monopoly', 'city-fog', 'orienteering', 'play-kit', 'play-sensor', 'xmas-hunt', 'xmas-intro', 'journey-xmas', 'journey-xmas-city', 'theme-editor', 'p3-badge-3d', 'sc-find', 'p3-stamp-camera']);

  /* ---------------- A tokens ---------------- */
  R4.A = {
    dark: { paper: '#15110D', card: '#231D17', raised: '#2E261F', strong: '#3D342B', ink: '#F2EBDF', ink2: '#B3A797', ink3: '#958979', accent: '#FF6F61', seal: '#B8281F', onSeal: '#FFF3EA', jade: '#5FC2A4', gold: '#D9B54A', line: 'rgba(242,235,223,.12)' },
    light: { paper: '#F5F0E6', card: '#FFFDF8', raised: '#EDE6DA', strong: '#DDD3C4', ink: '#1F1A15', ink2: '#6A5F53', ink3: '#8C8174', accent: '#B3202C', seal: '#B3202C', onSeal: '#FFF7EE', jade: '#1F6E5A', gold: '#7A5E0E', line: 'rgba(31,26,21,.12)' },
  };

  /* ---------------- warm neutral ramp (palette pass) ---------------- */
  const clamp = (v) => Math.max(0, Math.min(255, Math.round(v)));
  const hex2 = (n) => clamp(n).toString(16).padStart(2, '0');
  const toHex = (r, g, b) => '#' + hex2(r) + hex2(g) + hex2(b);
  function warmDark(r, g, b) {
    const v = (r + g + b) / 3;
    if (v <= 14) return [21, 17, 13]; // page black → paper
    if (v >= 246) return [r, g, b]; // white stays white (primary button, glyphs)
    const t = v / 255; const w = 5 + 9 * Math.sin(Math.PI * Math.min(1, t * 1.6)); // warmth peaks in the darks/mids
    return [v + w * 0.9, v - w * 0.05, v - w * 1.05];
  }
  function warmLight(r, g, b) {
    const v = (r + g + b) / 3;
    if (v <= 14) return [245, 240, 230]; // page black → paper
    if (v <= 52) return [255, 253, 248]; // dark cards → white card
    if (v <= 70) return [237, 230, 218]; // raised → raised (light)
    if (v >= 246) return [31, 26, 21]; // white ink → ink
    const t = 1 - v / 255; // inverse ramp between ink and paper
    const lo = [31, 26, 21]; const hi = [245, 240, 230];
    return [lo[0] + (hi[0] - lo[0]) * t, lo[1] + (hi[1] - lo[1]) * t, lo[2] + (hi[2] - lo[2]) * t];
  }
  const isNeutral = (r, g, b) => Math.max(r, g, b) - Math.min(r, g, b) <= 10;
  function mapColor(m, r, g, b, a, light) {
    if (!isNeutral(r, g, b)) return m;
    if (a != null && a < 1) {
      if (r < 40) return m; // black scrims and shadows stay
      if (light) return `rgba(31,26,21,${a})`;
      return `rgba(242,235,223,${a})`;
    }
    const o = (light ? warmLight : warmDark)(r, g, b);
    return a != null ? `rgba(${clamp(o[0])},${clamp(o[1])},${clamp(o[2])},${a})` : toHex(o[0], o[1], o[2]);
  }
  R4.warm = function (css, light) {
    if (!css || typeof css !== 'string') return css;
    return css
      .replace(/#([0-9a-fA-F]{6}|[0-9a-fA-F]{3})(?![0-9a-zA-Z_-])/g, (m, h) => {
        const f = h.length === 3 ? h.split('').map((c) => c + c).join('') : h;
        return mapColor(m, parseInt(f.slice(0, 2), 16), parseInt(f.slice(2, 4), 16), parseInt(f.slice(4, 6), 16), null, light);
      })
      .replace(/rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)\s*(?:,\s*([\d.]+)\s*)?\)/g, (m, r, g, b, a) => mapColor(m, +r, +g, +b, a == null ? null : +a, light));
  };
  /* only colours inside style="…" attributes and <style> blocks of rendered HTML (never SVG fill= on art / codes) */
  R4.warmHTML = function (html, light) {
    if (!html || typeof html !== 'string') return html;
    return html
      .replace(/style="([^"]*)"/g, (m, s) => `style="${R4.warm(s, light)}"`)
      .replace(/style='([^']*)'/g, (m, s) => `style='${R4.warm(s, light)}'`)
      .replace(/<style>([\s\S]*?)<\/style>/g, (m, s) => `<style>${R4.warm(s, light)}</style>`);
  };
  /* lane stylesheets: rewritten once, in place (their classes only exist on our pages) */
  R4.warmSheet = function (id, light, skip) {
    const st = document.getElementById(id); if (!st || st.dataset.r4) return;
    st.dataset.r4 = '1'; st.__orig = st.textContent;
    if (!skip) { st.textContent = R4.warm(st.textContent, light); return; }
    st.textContent = st.textContent.replace(/([^{}]+)\{([^{}]*)\}/g, (m, sel, body) => (skip.test(sel) ? m : `${sel}{${R4.warm(body, light)}}`));
  };

  /* wrap a page: palette pass on render + sheets (unless the page is a game board). later patches by other lanes wrap on top of it. */
  function hold(def, compose) {
    const base = def.render; def.render = compose(() => base);
    return (c) => { def.render = c(() => base); };
  }
  R4.wrap = function (id) {
    const def = P.pages[id]; if (!def || def.__r4) return;
    def.__r4 = true;
    if (KEEP_PALETTE.has(id)) return;
    const light = LIGHT.has(id);
    def.__r4set = hold(def, (b) => (ctx) => R4.warmHTML(b()(ctx), light));
    if (def.sheets) Object.keys(def.sheets).forEach((k) => {
      const f = def.sheets[k];
      def.sheets[k] = (ctx) => { const v = f(ctx); return typeof v === 'string' ? R4.warmHTML(v, light) : (v && v.html ? Object.assign({}, v, { html: R4.warmHTML(v.html, light) }) : v); };
    });
  };
  /* replace selected states with a rebuilt render; other states keep the (palette-passed) original */
  R4.rebuild = function (id, states, fn) {
    const def = P.pages[id]; if (!def) return;
    R4.wrap(id);
    const light = LIGHT.has(id); const keep = KEEP_PALETTE.has(id);
    const set = states === '*' ? null : new Set(states);
    const pass = (b) => (ctx) => (keep ? b()(ctx) : R4.warmHTML(b()(ctx), light));
    const prevs = def.__r4rb || []; prevs.push([set, fn]); def.__r4rb = prevs;
    const compose = (b) => (ctx) => {
      for (let i = prevs.length - 1; i >= 0; i--) { const [s, f] = prevs[i]; if (!s || s.has(ctx.state)) return f(ctx, pass(b)); }
      return pass(b)(ctx);
    };
    if (def.__r4set) def.__r4set(compose); else def.__r4set = hold(def, compose);
  };
  R4.sheet = function (id, name, fn) { const def = P.pages[id]; if (!def) return; def.sheets = def.sheets || {}; def.sheets[name] = fn; };

  /* ---------------- mark screens + phone (scope for tokens) ---------------- */
  function mark() {
    const phone = document.getElementById('phone'); const stack = document.getElementById('stack'); if (!phone || !stack) return;
    const scr = [...stack.children].filter((s) => s.classList.contains('screen'));
    scr.forEach((s) => { const id = s.dataset.page; if (SET.has(id) && !s.classList.contains('r4m')) s.classList.add('r4m', LIGHT.has(id) ? 'r4l' : 'r4s', 'r4-' + (R4.CLASS[id] || 'H').toLowerCase()); });
    const live = scr.filter((s) => !s.classList.contains('leave') && !s.classList.contains('out'));
    const top = live[live.length - 1];
    const id = top && top.dataset.page;
    const a = !!id && SET.has(id) && !LIGHT.has(id); const b = !!id && LIGHT.has(id);
    if (phone.classList.contains('r4') !== a) phone.classList.toggle('r4', a);
    if (phone.classList.contains('r4lt') !== b) phone.classList.toggle('r4lt', b);
  }
  function boot() {
    const stack = document.getElementById('stack'); if (!stack) return;
    new MutationObserver(mark).observe(stack, { childList: true, subtree: false, attributes: false });
    new MutationObserver(mark).observe(stack, { attributes: true, attributeFilter: ['class'], subtree: true, childList: false });
    mark();
    R4.sheets();
  }
  /* lane stylesheets → A ramp; game boards (mono9-css, mist, tn-css nav) are skipped. Called again by the later
     folders' r4 files, because their stylesheets are created when their scripts load. */
  R4.SHEETS = { 'gameplay-style': 0, 'xm-playkit': 0, 'roam-journey-css': 0, 'bw-xcx-css': 0, 'rpp-css': 0, 'xcx-art-css': 0, 'xcx-nearby-css': 0, 'gl-xcx-css': 0, 'xcx-roam-css': 0, 'roam-opt-css': 0, 'sc-css': 0, 'scp-css': 0, 'scm-css': 1 };
  /* light copy of a shared dark stylesheet for the merchant pages: every rule re-scoped under .phone.r4lt with the
     light ramp (keyframes and @-blocks are left to the original) */
  R4.lightCopy = function (id, skip) {
    const src = document.getElementById(id); const nid = id + '-r4lt';
    if (!src || document.getElementById(nid)) return;
    let txt = (src.__orig || src.textContent).replace(/@keyframes[^{]+\{(?:[^{}]*\{[^{}]*\})*[^{}]*\}/g, '').replace(/@media[^{]+\{((?:[^{}]*\{[^{}]*\})*)[^{}]*\}/g, '');
    const out = []; txt.replace(/([^{}]+)\{([^{}]*)\}/g, (m, sel, body) => {
      sel = sel.trim(); if (!sel || sel[0] === '@' || (skip && skip.test(sel))) return m;
      const b = R4.warm(body, true); if (b === body) return m;
      out.push(sel.split(',').map((x) => '.phone.r4lt ' + x.trim()).join(',') + '{' + b + '}'); return m;
    });
    const st = document.createElement('style'); st.id = nid; st.textContent = out.join('\n'); document.head.appendChild(st);
  };
  R4.sheets = () => Object.keys(R4.SHEETS).forEach((id) => R4.warmSheet(id, !!R4.SHEETS[id], R4.SHEETS[id] ? /cam|cap|coach|dial|scanv|flip|ar-|-ar\b|viewer|stage|ring/i : null));
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot); else setTimeout(boot, 0);

  /* ---------------- seal kit (direction A signature) ---------------- */
  /* seal(glyph, { size, state: 'on'|'next'|'todo'|'gold', label }) — cinnabar square seal, glyph in the display face */
  R4.seal = (g, o) => {
    const opt = o || {}; const s = opt.size || 44; const st = opt.state || 'on';
    return `<span class="r4-seal ${st}" style="--s:${s}px"${opt.label ? ` role="img" aria-label="${esc(opt.label)}"` : ' aria-hidden="true"'}><i class="r4s">${esc(g)}</i></span>`;
  };
  /* row of stop seals with names under (team / route progress) */
  R4.sealRow = (stops, done, o) => {
    const opt = o || {};
    return `<div class="r4-sealrow${opt.small ? ' sm' : ''}" style="--n:${stops.length}" role="img" aria-label="${esc((opt.label || '进度') + ' ' + done + '/' + stops.length)}">${stops.map((x, i) => { const t = Array.isArray(x) ? x[1] : x; const g = Array.isArray(x) ? x[0] : String(t).replace(/^第.站\s*·\s*/, '').slice(0, 1); return `<span class="r4-sr" style="--i:${i}">${R4.seal(g, { size: opt.size || 30, state: i < done ? 'on' : i === done ? 'next' : 'todo' })}${opt.names === false ? '' : `<em>${esc(t)}</em>`}</span>`; }).join('')}</div>`;
  };
  /* NRC stat grid: big value, unit, label (2–3 columns) */
  R4.stats = (items, o) => `<div class="r4-stats${o && o.cls ? ' ' + o.cls : ''}" style="--c:${(o && o.cols) || Math.min(3, items.length)}">${items.map((s) => `<div class="r4-st"${s.on ? P.ui.attrs(s.on) : ''}><b>${esc(s.v)}${s.u ? `<small>${esc(s.u)}</small>` : ''}</b><span>${esc(s.l)}</span></div>`).join('')}</div>`;
  /* inset-grouped list (Form/List .insetGrouped): rows {t, s, v, ic, tint, on, img, seal, chev, dot} */
  R4.list = (rows, o) => `${o && o.h ? `<div class="r4-gh">${esc(o.h)}</div>` : ''}<div class="r4-list${o && o.cls ? ' ' + o.cls : ''}">${rows.map((r) => {
    const lead = r.img ? `<span class="r4-li img" style="background-image:url(${esc(r.img)})"></span>` : r.seal ? R4.seal(r.seal, { size: 36, state: r.sealState || 'on' }) : r.ic ? `<span class="r4-li ic"${r.tint ? ` style="background:${r.tint}"` : ''}>${P.icon(r.ic, 18)}</span>` : '';
    const tag = r.on ? 'button type="button"' : 'div';
    return `<${tag} class="r4-row${r.tall ? ' tall' : ''}"${r.on ? P.ui.attrs(r.on) : ''}>${lead}<span class="r4-rt"><b>${esc(r.t)}</b>${r.s || r.dot ? `<span>${r.dot ? `<i class="r4-dot" style="--c:${r.dot[0]}"></i>${esc(r.dot[1])}${r.s ? ' · ' : ''}` : ''}${r.s ? esc(r.s) : ''}</span>` : ''}</span>${r.v != null ? `<span class="r4-rv">${esc(r.v)}</span>` : ''}${r.on && r.chev !== false ? P.icon('chev', 13).replace('<svg', '<svg class="r4-chev"') : ''}</${r.on ? 'button' : 'div'}>`;
  }).join('')}</div>${o && o.f ? `<div class="r4-gf">${esc(o.f)}</div>` : ''}`;
  /* section header (title2 22 bold) + optional trailing link */
  R4.sec = (t, link) => `<div class="r4-sec"><h3>${esc(t)}</h3>${link ? `<button class="r4-more"${P.ui.attrs(link.on)}>${esc(link.t || '全部')}${P.icon('chev', 12)}</button>` : ''}</div>`;
  /* moment title in the A display face */
  R4.moment = (t, kicker, sub) => `<div class="r4-moment">${kicker ? `<span class="r4-kick">${esc(kicker)}</span>` : ''}<h1 class="r4s">${esc(t)}</h1>${sub ? `<p>${esc(sub)}</p>` : ''}</div>`;
  /* status dot + word */
  R4.dot = (c, w) => `<span class="r4-dw"><i class="r4-dot" style="--c:${c}"></i>${esc(w)}</span>`;
  /* stamp moment: seals drop in sequence (stamp spring, 60 ms apart); Reduce Motion → no motion */
  R4.stampIn = (root) => {
    const rm = document.getElementById('phone').classList.contains('reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
    const seals = root.querySelectorAll('.r4-stamp .r4-seal.on, .r4-stamp-one');
    if (rm) return;
    seals.forEach((s, i) => { s.style.animation = 'none'; void s.offsetWidth; s.style.animation = ''; s.style.animationDelay = (0.18 + i * 0.06) + 's'; s.classList.add('r4-drop'); });
    if (seals.length) setTimeout(() => P.haptic && P.haptic('success'), 200 + seals.length * 60);
  };

  /* ---------------- CSS ---------------- */
  const D = R4.A.dark; const L = R4.A.light;
  const tokDark = `--bg:${D.paper};--surface:${D.paper};--surface2:#1C1712;--elev:${D.card};--raised:${D.raised};--strong:${D.strong};--ink:${D.ink};--ink2:${D.ink2};--ink3:${D.ink3};--ph:#8A7E70;--line:${D.line};--link:${D.accent};--green:${D.jade};--glass:rgba(48,40,32,.55);--glass-strong:rgba(35,29,23,.88);--glass-edge:rgba(255,240,222,.16);--r4-paper:${D.paper};--r4-card:${D.card};--r4-raised:${D.raised};--r4-ink:${D.ink};--r4-ink2:${D.ink2};--r4-ink3:${D.ink3};--r4-accent:${D.accent};--r4-seal:${D.seal};--r4-on-seal:${D.onSeal};--r4-jade:${D.jade};--r4-gold:${D.gold};--r4-line:${D.line};--r4-pbg:#FFF8EE;--r4-pink:#15110D;--r4-fill:rgba(242,235,223,.10);--r4-seg:rgba(118,104,90,.32);--r4-thumb:#5A4E42`;
  const tokLight = `--bg:${L.paper};--surface:${L.paper};--surface2:#EFE9DE;--elev:${L.card};--raised:${L.raised};--strong:${L.strong};--ink:${L.ink};--ink2:${L.ink2};--ink3:${L.ink3};--ph:#9A8F82;--line:${L.line};--link:${L.accent};--green:${L.jade};--glass:rgba(255,253,248,.62);--glass-strong:rgba(255,253,248,.9);--glass-edge:rgba(255,255,255,.95);--r4-paper:${L.paper};--r4-card:${L.card};--r4-raised:${L.raised};--r4-ink:${L.ink};--r4-ink2:${L.ink2};--r4-ink3:${L.ink3};--r4-accent:${L.accent};--r4-seal:${L.seal};--r4-on-seal:${L.onSeal};--r4-jade:${L.jade};--r4-gold:${L.gold};--r4-line:${L.line};--r4-pbg:#1F1A15;--r4-pink:#FFF7EE;--r4-fill:rgba(31,26,21,.06);--r4-seg:rgba(118,104,90,.14);--r4-thumb:#FFFDF8;color-scheme:light`;
  const S = '.screen:is(.r4s,.r4l)'; // our pages
  const O = '.phone:is(.r4,.r4lt)'; // overlays while our page is on top
  const css = `
@font-face{font-family:"R4 Serif";src:url(assets/r4-1219f/r4-serif.woff2) format("woff2");font-weight:900;font-display:swap}
.screen.r4s,.phone.r4{${tokDark}}
.screen.r4l,.phone.r4lt{${tokLight}}
${S}{background:var(--r4-paper);color:var(--r4-ink)}
.screen.r4l>.amb{display:none}
.phone.r4lt>.status{color:#1F1A15!important}.phone.r4lt>.status svg{color:#1F1A15;fill:currentColor}
.phone.r4lt .island{background:#000}
.r4s{}.r4-serif,.r4s-face,${S} .r4s,${O} .r4s{font-family:"R4 Serif","DD Serif","Noto Serif SC","Songti SC","STSong",serif;font-weight:900;letter-spacing:.01em}

/* -- layout rhythm (NRC / Strava): 20 pt margins, 28–32 pt sections -- */
${S} .pad{padding-left:20px;padding-right:20px}
${S} .lt{margin-left:20px;margin-right:20px}
${S} .subtitle{margin-left:20px;margin-right:20px;color:var(--r4-ink2)}
${S} .sec{margin:30px 20px 12px}
${S} .sec h3{font:700 22px/1.2 var(--sysd);color:var(--r4-ink)}
${S} .group-title,${O} .sheet .group-title{margin:30px 36px 8px;font-size:13px;color:var(--r4-ink3);text-transform:none}
${S} .group,${O} .sheet .group{margin-left:20px;margin-right:20px;background:var(--r4-card);border-radius:26px}
${S} .group-foot{margin:8px 36px 0;color:var(--r4-ink3)}
${S} .cell,${O} .sheet .cell{min-height:56px;padding:12px 18px}
${S} .cell+.cell::before,${O} .sheet .cell+.cell::before{left:18px}
${S} .cell .ic{border-radius:8px;background:var(--r4-raised);color:var(--r4-ink)}
${S} .cell .tx span{color:var(--r4-ink2)}
${S} .card{background:var(--r4-card);border-radius:22px;padding:18px}
${S} .pcard{border-radius:22px}
${S} .lrow{padding:12px 20px}
${S} .lrow .tx{border-bottom-color:var(--r4-line)}
${S} .stat b{font:700 26px var(--sysd);font-variant-numeric:tabular-nums}
${S} .stat span{color:var(--r4-ink2);font-size:13px}
${S} .stat>div+div{border-left:0}
${S} .spacer{height:32px}

/* -- buttons: one prominent (white in dark, ink in light), secondary = tinted fill, no borders -- */
${S} .btn.primary,${O} .sheet .btn.primary,${O} .dialog .btn.primary{background:var(--r4-pbg);color:var(--r4-pink)}
${S} .btn.secondary,${O} .sheet .btn.secondary,${O} .asheet .btn.secondary{background:var(--r4-fill);border:0;color:var(--r4-ink)}
${S} .btn.line{border-color:var(--r4-line);color:var(--r4-ink)}
${S} .btn.danger{background:rgba(255,69,58,.14)}

/* -- underline tabs / mp tabs → system segmented control (Picker .segmented) -- */
${S} .seg,${O} .sheet .seg{background:var(--r4-seg);border-radius:10px;padding:2px;height:34px;margin-left:20px;margin-right:20px;border:0}
${S} .seg:not(.cyt-plain):not(.cyt-icon) .thumb,${O} .sheet .seg:not(.cyt-plain):not(.cyt-icon) .thumb{top:2px!important;bottom:2px!important;height:auto!important;border-radius:8px!important;background:var(--r4-thumb)!important;box-shadow:0 3px 8px rgba(0,0,0,.18),0 .5px 0 rgba(255,255,255,.06)!important;transition:left .32s cubic-bezier(.3,1.25,.5,1),width .32s cubic-bezier(.3,1.25,.5,1)!important}
${S} .seg button,${O} .sheet .seg button{height:30px;border-radius:8px;color:var(--r4-ink);font:500 14px var(--sys);position:relative;z-index:1;flex:1;background:none;border:0}
${S} .seg button.sel,${O} .sheet .seg button.sel{font-weight:600;color:var(--r4-ink)}
${S} .cyt-fill,${S} .cyt-wide{border-bottom:0}

/* -- chips → button-style toggles (Toggle .button): same height, aligned -- */
${S} .chips{padding:4px 20px;gap:8px}
${S} .chips button,${O} .sheet .chips button{height:34px;padding:0 14px;border:0;background:var(--r4-fill);color:var(--r4-ink);font:500 14px var(--sys)}
${S} .chips button.sel,${O} .sheet .chips button.sel{background:var(--r4-ink);color:var(--r4-paper)}

/* -- states (ContentUnavailableView): no bordered box -- */
${S} .state-box{border:0!important;background:none}
${S} .state-box .ico{background:var(--r4-raised)}
${S} .state-box p{color:var(--r4-ink2)}
${S} .banner{margin-left:20px;margin-right:20px}

/* -- sheets / dialogs while our page is on top: warm system material -- */
${O} .sheet{background:rgba(35,29,23,.78)}
${O} .sheet.tall,${O} .sheet.full{background:${D.card}!important}
${O} .sheet.cover{background:rgba(21,17,13,.9)}
${O} .sheet.tall .tall-hd .sh-x,${O} .sheet.tall .tall-hd .tall-lead{background:${D.raised}!important}
${O} .sheet.tall.collapsed>.tall-hd{background:rgba(35,29,23,.92)}
${O} .sheet.tall:not(.has-dock)>.dock-legal{background:linear-gradient(rgba(35,29,23,0),rgba(35,29,23,.96) 22px)}
${O} .dialog{background:${D.card}!important;border-color:rgba(255,240,222,.1)!important}
.phone.r4lt .sheet{background:rgba(255,253,248,.86);color:${L.ink};box-shadow:0 -10px 40px rgba(0,0,0,.12)}
.phone.r4lt .sheet.tall,.phone.r4lt .sheet.full{background:${L.card}!important}
.phone.r4lt .sheet.tall .tall-hd .sh-x,.phone.r4lt .sheet.tall .tall-hd .tall-lead,.phone.r4lt .sh-x{background:${L.raised}!important;color:${L.ink}}
.phone.r4lt .dialog{background:${L.card}!important;color:${L.ink};border-color:rgba(31,26,21,.08)!important}
.phone.r4lt .tabbar{color:${L.ink}}

/* -- bottom dock (safeAreaInset bottom): page colour, soft edge -- */
.screen.r4s .dock-legal{background:${D.paper};box-shadow:0 -28px 28px rgba(21,17,13,.92)}
.screen.r4l .dock-legal{background:${L.paper};box-shadow:0 -28px 28px rgba(245,240,230,.92)}
.phone.r4 .sheet.tall:not(.has-dock)>.dock-legal{background:linear-gradient(rgba(35,29,23,0),rgba(35,29,23,.96) 22px)}
.phone.r4lt .sheet.tall:not(.has-dock)>.dock-legal{background:linear-gradient(rgba(255,253,248,0),rgba(255,253,248,.96) 22px)}
/* -- light (merchant) page chrome -- */
.screen.r4l .nav .glass-btn{background:rgba(255,253,248,.7);border-color:rgba(31,26,21,.08);color:${L.ink}}
.screen.r4l .nav .t{color:${L.ink}}
.screen.r4l .lt{color:${L.ink}}

/* ---------------- seal kit ---------------- */
.r4-seal{--s:44px;width:var(--s);height:var(--s);flex:0 0 auto;display:inline-grid;place-items:center;border-radius:calc(var(--s)*.14);position:relative;color:var(--r4-on-seal);background:var(--r4-seal);box-shadow:inset 0 0 0 calc(var(--s)*.06) rgba(255,255,255,.0);transform:rotate(-2deg)}
.r4-seal::after{content:"";position:absolute;inset:calc(var(--s)*.07);border:calc(var(--s)*.035) solid rgba(255,243,234,.55);border-radius:calc(var(--s)*.08);pointer-events:none}
.r4-seal i{font-style:normal;font-size:calc(var(--s)*.56);line-height:1;transform:translateY(-.02em)}
.r4-seal.todo{background:transparent;color:var(--r4-ink3);transform:none;box-shadow:inset 0 0 0 1.5px var(--r4-line)}
.r4-seal.todo::after{display:none}
.r4-seal.next{background:transparent;color:var(--r4-accent);transform:none;box-shadow:none;outline:1.5px dashed var(--r4-accent);outline-offset:-1.5px}
.r4-seal.next::after{display:none}
.r4-seal.next::before{content:"";position:absolute;inset:-5px;border-radius:calc(var(--s)*.2);border:1.5px solid var(--r4-accent);opacity:0;animation:r4pulse 1.6s ease-out 3}
.r4-seal.gold{background:linear-gradient(135deg,#E9C766,#B8902C);color:#3A2A06}
.r4-seal.gold::after{border-color:rgba(58,42,6,.35)}
@keyframes r4pulse{0%{opacity:.9;transform:scale(.92)}100%{opacity:0;transform:scale(1.18)}}
.r4-drop{animation:r4drop .52s cubic-bezier(.32,1.5,.5,1) both}
@keyframes r4drop{0%{opacity:0;transform:scale(1.6) rotate(-8deg)}55%{opacity:1;transform:scale(.94) rotate(-2deg)}100%{opacity:1;transform:scale(1) rotate(-2deg)}}
.r4-sealrow{display:grid;grid-template-columns:repeat(var(--n),minmax(0,1fr));gap:6px;align-items:start}
.r4-sr{display:flex;flex-direction:column;align-items:center;gap:6px;min-width:0}
.r4-sr em{font-style:normal;font-size:11px;line-height:1.2;color:var(--r4-ink2);text-align:center;max-width:100%;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.r4-sealrow.sm .r4-sr em{display:none}

/* NRC stats */
.r4-stats{display:grid;grid-template-columns:repeat(var(--c),minmax(0,1fr));gap:18px 12px;margin:0 20px}
.r4-st{display:flex;flex-direction:column;gap:2px;min-width:0}
.r4-st[data-push],.r4-st[data-sheet]{cursor:pointer}
.r4-st b{font:700 30px/1.08 var(--sysd);font-variant-numeric:tabular-nums;letter-spacing:-.4px;color:var(--r4-ink);white-space:nowrap}
.r4-st b small{font:600 15px var(--sysd);color:var(--r4-ink2);margin-left:3px;letter-spacing:0}
.r4-st span{font-size:13px;color:var(--r4-ink2)}
.r4-stats.big .r4-st b{font-size:40px}

/* inset-grouped list */
.r4-gh{margin:30px 36px 8px;font-size:13px;color:var(--r4-ink3)}
.r4-gf{margin:8px 36px 0;font-size:13px;color:var(--r4-ink3)}
.r4-list{margin:0 20px;background:var(--r4-card);border-radius:26px;overflow:hidden}
.r4-row{display:flex;align-items:center;gap:14px;width:100%;min-height:60px;padding:10px 18px;border:0;background:none;color:inherit;text-align:left;font:inherit;position:relative;cursor:default}
button.r4-row{cursor:pointer}
button.r4-row:active{background:var(--r4-fill)}
.r4-row.tall{min-height:72px}
.r4-row+.r4-row::before{content:"";position:absolute;top:0;left:18px;right:0;height:.5px;background:var(--r4-line)}
.r4-row:has(.r4-li,.r4-seal)+.r4-row::before{left:68px}
.r4-li{width:36px;height:36px;border-radius:10px;flex:0 0 auto;display:grid;place-items:center;background:var(--r4-raised);color:var(--r4-ink)}
.r4-li.img{background:center/cover var(--r4-raised);width:44px;height:44px;border-radius:12px}
.r4-row.tall .r4-li.img{width:52px;height:52px}
.r4-rt{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.r4-rt b{font:500 17px/1.25 var(--sys);color:var(--r4-ink);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.r4-rt>span{font-size:14px;color:var(--r4-ink2);overflow:hidden;text-overflow:ellipsis;white-space:nowrap;display:flex;align-items:center;gap:6px}
.r4-rv{color:var(--r4-ink2);font-size:15px;white-space:nowrap;font-variant-numeric:tabular-nums}
.r4-chev{width:13px;height:13px;opacity:.38;flex:0 0 auto}
.r4-dot{--c:var(--r4-jade);width:8px;height:8px;border-radius:50%;background:var(--c);display:inline-block;flex:0 0 auto}
.r4-dw{display:inline-flex;align-items:center;gap:6px;font-size:14px;color:var(--r4-ink2)}
.r4-sec{display:flex;align-items:baseline;justify-content:space-between;margin:32px 20px 12px}
.r4-sec h3{margin:0;font:700 22px/1.2 var(--sysd);color:var(--r4-ink)}
.r4-more{border:0;background:none;color:var(--r4-ink2);font:500 15px var(--sys);display:inline-flex;align-items:center;gap:3px;cursor:pointer;padding:6px 0;min-height:32px}
.r4-moment{margin:6px 20px 0}
.r4-moment h1{margin:4px 0 0;font-size:32px;line-height:1.16;color:var(--r4-ink)}
.r4-moment p{margin:8px 0 0;color:var(--r4-ink2);font-size:15px}
.r4-kick{font:600 13px var(--sys);color:var(--r4-accent);letter-spacing:.2px}
.r4-cta{position:sticky;bottom:0;padding:14px 20px calc(var(--safe-b,20px) + 10px);background:linear-gradient(rgba(21,17,13,0),var(--r4-paper) 26px);z-index:5}
.r4-cta .btn{height:52px}
/* perforated stamp frame (topic / route covers) */
.r4-stamp-frame{position:relative;padding:7px;background:#F2EBDF;border-radius:4px;-webkit-mask:radial-gradient(circle 4px at 4px 4px,transparent 98%,#000) -4px -4px/12px 12px;mask:radial-gradient(circle 4px at 4px 4px,transparent 98%,#000) -4px -4px/12px 12px}
.r4-stamp-frame>div{width:100%;height:100%;background:center/cover #2E261F;border-radius:1px}
`;
  const st = document.createElement('style'); st.id = 'r4-1219f'; st.textContent = css; document.head.appendChild(st);

  /* ---------------- English for new strings ---------------- */
  R4.en = (o) => { window.__EN = Object.assign(window.__EN || {}, o); };
  R4.en({ '全部': 'All', '进度': 'Progress' });

  /* ---------------- gameplay folder: wrap every page (palette pass) ---------------- */
  R4.IDS.forEach((id) => { if (P.pages[id] && /^(city-fog|free-explore|monopoly|play-|orienteering|playkit|poi-challenge|theme-|xmas-|fe-play)/.test(id)) R4.wrap(id); });

  /* ======================= play-hub (开始漫游 · three games) ======================= */
  const I = P.icon; const at = P.ui.attrs;
  const GAMES = [
    { mode: 'orient', g: '定', title: '城市定向', img: 'assets/gameplay/cover-9913601.jpg', tag: '主题路线 · 按顺序', line: '跟着故事，一站一站解锁' },
    { mode: 'explore', g: '探', title: '自由探索', img: 'assets/gameplay/ch-9914611.jpg', tag: '主题卡包 · 不分先后', line: '几家好店，想去哪家先去哪家' },
    { mode: 'monopoly', g: '店', title: '城市大富翁', img: 'assets/gameplay/cover-9914601.jpg', tag: '仅 App', line: '到店打卡，占下整条街' },
  ];
  const MODE = { orient: ['城市定向', '定'], score: ['计分定向', '分'], explore: ['自由探索', '探'], monopoly: ['城市大富翁', '店'], roam: ['城市漫游', '游'] };
  R4.rebuild('play-hub', ['normal', 'active', 'no-active'], ({ state }) => {
    const S = P.data.play || { history: [] };
    const a = state === 'no-active' ? null : (S.active || (state === 'active' ? { mode: 'orient', title: '外滩夜行计划', chapter: '第 3 章' } : null));
    const last = (mode) => (S.history || []).find((h) => h.mode === mode || (mode === 'orient' && h.mode === 'score'));
    const card = (g) => {
      const isAct = a && (a.mode === g.mode || (g.mode === 'orient' && a.mode === 'score'));
      const l = last(g.mode);
      return `<div class="r4-game" data-pf="game" data-mode="${g.mode}" role="button" tabindex="0" aria-label="${esc(g.title)}">
        <span class="r4-gimg" style="background-image:url(${g.img})"></span>
        <button class="r4-ginfo" type="button" data-pf="rules" data-mode="${g.mode}" aria-label="${esc(g.title)} · 规则">${I('info', 18)}</button>
        <div class="r4-gbody"><div class="r4-ghd">${R4.seal(g.g, { size: 34, state: l ? 'on' : 'todo' })}<div style="min-width:0"><span class="r4-kick">${esc(g.tag)}</span><h2 class="r4s">${esc(g.title)}</h2></div></div>
          <p>${esc(g.line)}</p>
          <div class="r4-grow"><button type="button" class="r4-go${isAct ? ' on' : ''}" data-pf="game" data-mode="${g.mode}">${isAct ? I('play', 14) + '继续' : '开始'}</button>${l ? `<span>上次 · ${esc(l.title)}</span>` : ''}</div></div></div>`;
    };
    return `<div class="lt">开始漫游</div>
      ${a ? `<button type="button" class="r4-live" data-pf="open-active"><span class="r4-livedot"></span><span class="r4-rt"><b>${a.paused ? '已暂停' : '进行中'} · ${esc(MODE[a.mode] ? MODE[a.mode][0] : '')}</b><span>${esc(a.title)}${a.chapter ? ' · ' + esc(a.chapter) : ''}</span></span><span class="r4-go on">${I('play', 14)}继续</span></button>` : ''}
      <div class="r4-games">${GAMES.map(card).join('')}</div>
      ${R4.list([
        { t: '城市漫游 · 迷雾', ic: 'compass', s: '走过的街会被点亮', on: { push: 'roam-start' } },
        { t: '漫游护照', ic: 'ticket', on: { push: 'roam-passport' } },
        { t: '全部主题', ic: 'map', on: { push: 'theme-picker' } },
      ], { h: '更多' })}
      ${R4.sec('最近', { t: '全部', on: { push: 'roam-history' } })}
      ${R4.list((S.history || []).slice(0, 4).map((h) => ({ t: h.title, seal: (MODE[h.mode] || MODE.orient)[1], s: (MODE[h.mode] || MODE.orient)[0] + ' · ' + h.when, v: h.km + ' km', tall: true, on: { push: 'play-recap', params: { i: S.history.indexOf(h) } } })))}
      <div style="height:40px"></div>`;
  });

  /* ======================= play-recap (本局回顾 · run finished) ======================= */
  const FE_NODES = [['猫', '一只猫咖啡'], ['面', '慎成里面包房'], ['花', '嘉澜庭花店'], ['照', '永嘉路照相馆'], ['茶', '老洋房茶室'], ['书', '步高里书店']];
  const OR_STOPS = [['码', '老码头'], ['源', '外滩源'], ['门', '老门柱'], ['咖', '河畔咖啡'], ['豆', '巷口豆浆'], ['铺', '十六铺']];
  const SC_PTS = [['一', '检查点 1'], ['二', '检查点 2'], ['三', '检查点 3'], ['四', '检查点 4'], ['五', '检查点 5']];
  R4.rebuild('play-recap', '*', ({ state, params }) => {
    const S = P.data.play || { history: [] };
    const pick = state !== 'normal' ? (S.last && S.last.mode === state ? S.last : S.history.find((h) => h.mode === state)) : null;
    const rec = pick || S.history[(params && params.i) || 0] || S.last || { mode: 'orient', title: '外滩夜行计划', km: 3.2, mins: 96 };
    const m = MODE[rec.mode] || MODE.orient;
    const n = rec.stamps || 4;
    const row = rec.mode === 'explore' ? R4.sealRow(FE_NODES, n, { size: 38, label: '印章' })
      : rec.mode === 'score' ? R4.sealRow(SC_PTS, 5, { size: 40, label: '检查点' })
        : rec.mode === 'monopoly' ? `<div class="r4-one">${R4.seal('店', { size: 72, state: 'on' })}<span class="r4-rt"><b>新占 · 永康路 39 号</b><span>徐汇梧桐区 · 第 7 格</span></span></div>`
          : R4.sealRow(OR_STOPS, 6, { size: 38, label: '站点' });
    const big = rec.mode === 'explore' ? [{ v: String(n), l: '枚印章' }, { v: n + '/6', l: '家已体验' }, { v: (+rec.km || 0).toFixed(1), u: 'km', l: '距离' }]
      : rec.mode === 'monopoly' ? [{ v: '+64', l: '城币' }, { v: '+3', l: '声望' }, { v: '1', l: '新占店铺' }]
        : rec.mode === 'score' ? [{ v: '120', l: '总分' }, { v: '5/5', l: '检查点' }, { v: '2', u: '名', l: '全场' }] : [{ v: '6/6', l: '站点' }, { v: '3', l: '章节' }, { v: '1', l: '新邮票' }];
    return `${R4.moment(rec.title, m[0] + ' · ' + (rec.when || '刚刚'), (+rec.km || 0).toFixed(1) + ' km · ' + (rec.mins || 0) + ' 分钟')}
      <div class="r4-card r4-stamp" style="margin-top:22px">${row}</div>
      <div style="height:26px"></div>
      ${R4.stats(big, { cols: 3, cls: 'big' })}
      ${R4.list([{ t: rec.line || '', ic: 'flag' }].filter((x) => x.t), { h: '本局' })}
      <div style="height:110px"></div>
      <div class="r4-cta"><div class="row" style="gap:12px"><button class="btn secondary" style="flex:1"${at({ push: 'roam-history' })}>漫游记录</button><button class="btn primary" style="flex:1"${at({ push: 'play-hub' })}>再玩一局</button></div></div>`;
  });
  const prb = P.pages['play-recap'] && P.pages['play-recap'].bind;
  if (P.pages['play-recap']) {
    P.pages['play-recap'].bind = (root, ctx) => { if (prb) prb(root, ctx); R4.stampIn(root); };
    P.pages['play-recap'].nav = { title: '本局回顾', right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }] };
  }

  /* gameplay CSS for the rebuilt parts */
  const gcss = `
.r4-games{display:flex;flex-direction:column;gap:16px;margin:8px 20px 0}
.r4-game{position:relative;border-radius:26px;overflow:hidden;background:var(--r4-card);cursor:pointer}
.r4-gimg{display:block;height:150px;background:center/cover #2A231C}
.r4-ginfo{position:absolute;right:10px;top:10px;width:36px;height:36px;border-radius:18px;border:.5px solid var(--glass-edge);background:var(--glass);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:#fff;display:grid;place-items:center;cursor:pointer}
.r4-gbody{padding:16px 18px 18px}
.r4-ghd{display:flex;align-items:center;gap:12px}
.r4-ghd h2{margin:2px 0 0;font-size:24px;line-height:1.15;color:var(--r4-ink)}
.r4-gbody p{margin:10px 0 0;font-size:15px;color:var(--r4-ink2)}
.r4-grow{display:flex;align-items:center;gap:12px;margin-top:14px;min-width:0}
.r4-grow>span{font-size:13px;color:var(--r4-ink3);overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.r4-go{flex:0 0 auto;height:36px;padding:0 18px;border:0;border-radius:18px;background:var(--r4-fill);color:var(--r4-ink);font:600 15px var(--sys);display:inline-flex;align-items:center;gap:6px;cursor:pointer}
.r4-go.on{background:var(--r4-pbg);color:var(--r4-pink)}
.r4-live{display:flex;align-items:center;gap:14px;width:calc(100% - 40px);margin:4px 20px 12px;padding:14px 16px;border:0;border-radius:22px;background:var(--r4-card);color:var(--r4-ink);text-align:left;cursor:pointer}
.r4-livedot{width:10px;height:10px;border-radius:50%;background:var(--r4-accent);box-shadow:0 0 0 4px rgba(255,111,97,.18);flex:0 0 auto}
.r4-one{display:flex;align-items:center;gap:16px}
.r4-one .r4-rt b{font-size:17px}
`;
  const gst = document.createElement('style'); gst.id = 'r4-1219f-gp'; gst.textContent = gcss; document.head.appendChild(gst);
  R4.en({ '开始': 'Start', '继续': 'Resume', '上次 · ': 'Last · ', '城市漫游 · 迷雾': 'City roam · fog', '走过的街会被点亮': 'Streets light up as you walk', '更多': 'More', '最近': 'Recent', '全部主题': 'All themes', '漫游护照': 'Roam passport', '进行中 · ': 'In progress · ', '已暂停 · ': 'Paused · ', '新占 · 永康路 39 号': 'New · 39 Yongkang Rd', '徐汇梧桐区 · 第 7 格': 'Xuhui plane-tree district · square 7', '枚印章': 'seals', '家已体验': 'shops done', '城币': 'city coins', '声望': 'reputation', '新占店铺': 'new shops', '总分': 'score', '检查点': 'checkpoints', '全场': 'overall', '站点': 'stops', '章节': 'chapters', '新邮票': 'new stamps', '再玩一局': 'Play again', '漫游记录': 'Roam history', '本局回顾': 'Run recap' });
})(window.Proto);
