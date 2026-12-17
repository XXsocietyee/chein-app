/* NRC language for the roam lane, plus the five owner addenda:
   walking isochrone, storefront card, City Fog toggle, liquid headers, mail tabs.
   Gestures write transforms directly while the finger is down and finish with P.spring.
   Loaded after zzz-fix; attaches at P.start, after earlier starters have wrapped binds. */
(function (P) {
  'use strict';
  const RJ = P.rj;
  const PX = 6.2; // px of map radius per walking minute

  const css = `
.nrc-giant{font:900 italic 92px/0.84 var(--sysd);letter-spacing:-4px;font-variant-numeric:tabular-nums;color:#fff}
.nrc-unit{font:600 13px var(--sys);letter-spacing:.16em;color:rgba(255,255,255,.62);text-transform:uppercase}
.nrc-stage{position:relative;height:calc(100dvh - 390px);min-height:360px;--r:124px}
.nrc-shade{position:absolute;inset:0;pointer-events:none;background:radial-gradient(circle at 50% 48%, transparent var(--r), rgba(0,0,0,.62) calc(var(--r) + 36px))}
.nrc-glow{position:absolute;left:50%;top:48%;width:calc(var(--r) * 2);height:calc(var(--r) * 1.5);transform:translate(-50%,-50%);border-radius:50%;pointer-events:none;background:radial-gradient(ellipse at center, rgba(255,214,10,.32), rgba(255,214,10,0) 68%)}
.nrc-read{position:absolute;left:0;right:0;top:6px;text-align:center;z-index:4;pointer-events:none;text-shadow:0 2px 16px rgba(0,0,0,.85)}
.nrc-read .nrc-rule{width:46px;height:1px;margin:6px auto;background:rgba(255,255,255,.45)}
.nrc-help{margin-top:8px;font:500 12px/1.4 var(--sys);color:rgba(255,255,255,.78);padding:0 28px}
.nrc-dot{position:absolute;left:50%;top:48%;z-index:6;width:28px;height:28px;margin:0;padding:0;border-radius:50%;border:3px solid #fff;background:#0A84FF;box-shadow:0 0 0 10px rgba(10,132,255,.28);transform:translate(-50%,-50%);touch-action:none;cursor:grab}
.nrc-cluster{position:absolute;left:0;right:0;bottom:6px;z-index:5;display:flex;align-items:flex-end;justify-content:center;gap:22px}
.nrc-go{width:112px;height:112px;border-radius:50%;border:0;background:#F8F8F8;color:#0A0A0A;font:800 17px/1.15 var(--sys);cursor:pointer;box-shadow:0 10px 28px rgba(0,0,0,.35)}
.nrc-gostack{display:flex;flex-direction:column;align-items:center;gap:8px}
.nrc-side{width:56px;height:56px;margin-bottom:22px;border-radius:50%;border:0;background:rgba(44,44,46,.88);color:#fff;display:grid;place-items:center;cursor:pointer}
.nrc-chip{border:0;background:rgba(0,0,0,.55);color:#fff;border-radius:100px;padding:6px 12px;font:600 13px var(--sys);cursor:pointer}
.nrc-mail{display:flex;gap:8px;justify-content:center;padding:14px 16px 4px}
.nrc-mail button{height:44px;border:0;border-radius:22px;background:rgba(255,255,255,.12);color:#fff;display:flex;align-items:center;justify-content:center;gap:6px;overflow:hidden;padding:0 10px;font:600 15px var(--sys);flex:0 0 auto;cursor:pointer}
.nrc-mail button .lb{white-space:nowrap}
.nrc-mail button:not(.on) .lb{display:none}
.nrc-mail button.on{background:#F8F8F8;color:#0A0A0A}
.nrc-mail[data-all="1"] button .lb{display:none}
.nrc-mail[data-all="1"] button.on{background:rgba(255,255,255,.12);color:#fff}
.nrc-reach{text-align:center;font:600 13px var(--sys);color:rgba(255,255,255,.7);margin:8px 16px 12px}
.nrc-below{position:relative;z-index:2;background:#0A0A0B;border-radius:28px 28px 0 0;padding-top:4px;min-height:180px}
.nrc-sec{margin:8px 16px 4px;font:700 15px var(--sysd)}
.nrc-row{display:flex;align-items:center;gap:12px;margin:0 16px 8px;padding:12px 14px;border-radius:16px;background:rgba(255,255,255,.06);cursor:pointer}
.nrc-rowt{flex:1;min-width:0}
.nrc-rowt b{display:block;font:600 16px var(--sys)}
.nrc-rowt span{display:block;font:400 12px var(--sys);color:var(--ink3)}
.nrc-row em{font:700 italic 14px var(--sysd);font-style:italic;color:#FFD60A}
.nrc-end{height:150px}
.nrc-pad{padding-top:12px}
.nrc-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:8px 16px 16px}
.nrc-grid>div{padding:12px 10px;border-radius:16px;background:rgba(255,255,255,.06)}
.nrc-grid b{display:block;font:800 italic 22px/1.1 var(--sysd);letter-spacing:-.4px;font-variant-numeric:tabular-nums}
.nrc-grid span{font:500 12px var(--sys);color:var(--ink3)}
.nrc-sumhd{padding:8px 20px 0}
.nrc-sumhd .nrc-title{font:800 22px var(--sysd)}
.nrc-sumhd .nrc-giant{font-size:84px}
.nrc-sumhd .nrc-giant span{font:700 28px var(--sysd);letter-spacing:-1px;margin-left:4px;color:var(--ink2)}
.nrc-prekm{padding:4px 20px 0}
.nrc-prekm b{font:900 italic 72px/0.9 var(--sysd);letter-spacing:-2px}
.nrc-prekm span{display:block;color:var(--ink3);font-size:13px}
.nrc-mapnum{position:absolute;left:16px;top:108px;z-index:21;border:0;background:transparent;color:#fff;text-align:left;cursor:pointer;text-shadow:0 2px 12px rgba(0,0,0,.7);padding:0}
.nrc-mapnum b{font:900 italic 64px/0.85 var(--sysd);letter-spacing:-2px}
.nrc-mapnum small{font:800 italic 22px var(--sysd)}
.nrc-mapnum span{display:block;font:600 12px var(--sys);color:rgba(255,255,255,.75)}
.nrc-passkm{padding:4px 24px 0}
.nrc-passkm b{font:900 italic 64px/0.9 var(--sysd);letter-spacing:-2px}
.nrc-passkm span{display:block;font:500 13px var(--sys);color:var(--ink3)}
.nrc-recapkm{padding:0 16px 8px}
.nrc-recapkm b{font:900 italic 56px/0.9 var(--sysd);letter-spacing:-2px}
.nrc-recapkm span{margin-left:6px;color:var(--ink3);font:600 15px var(--sys)}
.roam-journey-hud:has(.nrc-livedist){display:block;pointer-events:none;left:0;right:0;top:0;bottom:0;background:none;border:0;padding:0}
.nrc-livedist{position:absolute;left:0;right:72px;top:96px;text-align:center;text-shadow:0 8px 24px rgba(0,0,0,.55)}
.nrc-livedist b{font:900 italic 76px/0.85 var(--sysd);letter-spacing:-3px}
.nrc-livedist span{display:block;font:600 13px var(--sys);letter-spacing:.14em;color:rgba(255,255,255,.7)}
.nrc-livemet{position:absolute;left:16px;right:16px;top:186px;display:flex;justify-content:space-around;text-align:center}
.nrc-livemet b{display:block;font:800 italic 26px/1 var(--sysd);font-variant-numeric:tabular-nums}
.nrc-livemet span{font:500 12px var(--sys);color:rgba(255,255,255,.7)}
.screen[data-page="roam-session"] .ro-chips{top:248px}
.screen[data-page="roam-session"] .roam-journey-side{top:312px}
.screen:has(.nrc-store) .nrc-livedist{top:88px}
.screen:has(.nrc-store) .nrc-livedist b{font-size:64px}
.screen:has(.nrc-store) [data-slot="arrive"]{display:none}
.nrc-store{position:absolute;left:10px;right:10px;bottom:168px;z-index:30;border-radius:28px;background:rgba(28,28,30,.94);border:.5px solid rgba(255,255,255,.12);padding:6px 14px 14px;box-shadow:0 16px 40px rgba(0,0,0,.45);touch-action:none}
.nrc-grab{width:36px;height:5px;border-radius:3px;background:rgba(255,255,255,.28);margin:6px auto 8px;cursor:grab}
.nrc-store h3{margin:0;font:800 20px var(--sysd)}
.nrc-stabs{display:flex;gap:6px;margin:10px 0}
.nrc-stabs button{border:0;background:rgba(255,255,255,.08);color:#fff;border-radius:100px;padding:6px 12px;font:600 13px var(--sys);cursor:pointer}
.nrc-stabs button.on{background:#F8F8F8;color:#0A0A0A}
.nrc-sku{display:flex;justify-content:space-between;gap:8px;padding:8px 0;border-top:.5px solid rgba(255,255,255,.08);font-size:14px}
.nrc-sku span{color:var(--ink3);font-size:12px}
.screen.nrc-fogoff .roam-journey-mapwrap>canvas,.screen.nrc-fogoff .roam-journey-fog{opacity:0!important}
.nrc-fogbtn{font:700 14px var(--sys)}
.nrc-liquid{transform-origin:left center;will-change:transform,opacity}
.nrc-period{display:flex;gap:6px;padding:0 16px 8px}
.nrc-period button,.nrc-wheel button{border:0;background:rgba(255,255,255,.08);color:#fff;border-radius:100px;height:36px;padding:0 14px;font:600 14px var(--sys);cursor:pointer}
.nrc-period button.on,.nrc-wheel button.on{background:#F8F8F8;color:#0A0A0A}
.nrc-perlabel{border:0;background:none;color:var(--ink2);font:600 15px var(--sys);cursor:pointer;padding:0 16px 8px}
.nrc-wheel{display:flex;flex-direction:column;gap:8px;margin:8px 0}
.nrc-wheel button{text-align:left;border-radius:14px;height:48px}
.nrc-preview{font:900 italic 72px/0.9 var(--sysd);letter-spacing:-2px;text-align:center}
.nrc-preview small{font:600 18px var(--sys);letter-spacing:0;color:var(--ink3)}
.nrc-acard:active{opacity:.72}
.nrc-sum .roam-journey-rt-walk{stroke:transparent}
.nrc-sum .roam-journey-rt-walk.anim{stroke:#FFD60A}
.nrc-splits{display:flex;align-items:flex-end;gap:8px;height:140px;margin:16px 0 8px}
.nrc-split{flex:1;display:flex;flex-direction:column;align-items:center;justify-content:flex-end;gap:4px;height:100%}
.nrc-split i{display:block;width:100%;border-radius:8px 8px 3px 3px;background:linear-gradient(#30D158,#FFD60A);min-height:8px}
.nrc-split b{font:700 11px var(--sysd);font-variant-numeric:tabular-nums}
.nrc-split span{font-size:11px;color:var(--ink3)}
.nrc-memcard{display:flex;gap:12px;align-items:center;padding:10px 14px;cursor:pointer}
.nrc-memcard img{width:64px;height:64px;border-radius:12px;object-fit:cover;background:#222}
.nrc-memcard .tx{flex:1;min-width:0}
.nrc-memcard .tx b{display:block;font:600 16px var(--sys)}
.nrc-memcard .tx span{font-size:12px;color:var(--ink3)}
.nrc-memcard .yr{font:800 italic 20px var(--sysd);color:#FFD60A}
.imp-num{font-style:italic;font-weight:900}
[data-nrc-liquid],[data-nrc-stage],[data-nrc-stage] *,.nrc-mail button,.nrc-store{transition:none}
`;
  const st = document.createElement('style');
  st.id = 'nrc-style';
  st.textContent = css;
  document.head.appendChild(st);

  const paceFmt = (mins) => {
    if (!isFinite(mins) || mins <= 0) return '—';
    let m = Math.floor(mins);
    let s = Math.round((mins - m) * 60);
    if (s === 60) { m += 1; s = 0; }
    return m + "'" + String(s).padStart(2, '0') + '"';
  };
  const paceOf = (time, km) => {
    const bits = String(time || '0:0').split(':').map(Number);
    const mins = (bits[0] || 0) * 60 + (bits[1] || 0);
    const k = parseFloat(km);
    if (!k) return '—';
    return paceFmt(mins / k);
  };

  RJ.nrcPaceExtra = function (key, kmLen) {
    kmLen = kmLen || 3.2;
    const cols = ['#30D158', '#A8E05A', '#FFD60A', '#FF9F0A', '#FF6B4A', '#FF453A'];
    const steps = 18;
    let paths = '';
    for (let i = 0; i < steps; i++) {
      const a = RJ.pointAt(key, i / steps);
      const b = RJ.pointAt(key, (i + 1) / steps);
      const wave = Math.abs(Math.sin(i * 0.85 + 0.4));
      const col = cols[Math.min(cols.length - 1, Math.floor(wave * cols.length))];
      paths += '<path d="M' + a[0].toFixed(1) + ' ' + a[1].toFixed(1) + ' L' + b[0].toFixed(1) + ' ' + b[1].toFixed(1) + '" stroke="' + col + '" stroke-width="8" fill="none" stroke-linecap="round"/>';
    }
    const marks = [];
    const n = Math.floor(kmLen);
    for (let k = 1; k <= n; k++) {
      const p = RJ.pointAt(key, Math.min(0.98, k / kmLen));
      marks.push('<g transform="translate(' + p[0].toFixed(1) + ',' + p[1].toFixed(1) + ')"><circle r="9" fill="#111" stroke="#fff" stroke-width="1.5"/><text y="3.2" text-anchor="middle" fill="#fff" font-size="9" font-weight="700">' + k + '</text></g>');
    }
    const s = RJ.pointAt(key, 0);
    const e = RJ.pointAt(key, 1);
    return paths + marks.join('') + '<circle cx="' + s[0].toFixed(1) + '" cy="' + s[1].toFixed(1) + '" r="7" fill="#30D158" stroke="#fff" stroke-width="2"/><circle cx="' + e[0].toFixed(1) + '" cy="' + e[1].toFixed(1) + '" r="7" fill="#FF453A" stroke="#fff" stroke-width="2"/>';
  };

  RJ.nrcSplitHtml = function (km, time) {
    km = +km || 3.2;
    const bits = String(time || '1:12').split(':').map(Number);
    const total = (bits[0] || 0) * 60 + (bits[1] || 0);
    let parts;
    if (Math.abs(km - 3.2) < 0.05 && String(time) === '1:12') {
      parts = [
        { lab: '1', dist: 1, mins: 21 + 40 / 60, elev: 6 },
        { lab: '2', dist: 1, mins: 24 + 10 / 60, elev: 18 },
        { lab: '3', dist: 1, mins: 19 + 55 / 60, elev: 4 },
        { lab: '3.2', dist: 0.2, mins: 4.5, elev: 2 },
      ];
    } else {
      const whole = Math.max(1, Math.floor(km));
      const n = km - whole > 0.15 ? whole + 1 : whole;
      const elevs = [6, 18, 4, 11, 2, 8];
      parts = [];
      for (let i = 0; i < n; i++) {
        const dist = (i === n - 1 && km - whole > 0.15) ? +(km - whole).toFixed(1) : 1;
        parts.push({ lab: dist < 1 ? km.toFixed(1) : String(i + 1), dist: dist, mins: total * (dist / km), elev: elevs[i % elevs.length] });
      }
    }
    const per = parts.map((p) => p.mins / p.dist);
    const max = Math.max.apply(null, per);
    const min = Math.min.apply(null, per);
    const elev = parts.reduce((s, p) => s + p.elev, 0);
    const bars = parts.map((p) => {
      const v = p.mins / p.dist;
      const h = 28 + ((v - min) / (max - min || 1)) * 78;
      return '<div class="nrc-split"><i style="height:' + h.toFixed(0) + 'px"></i><b>' + paceFmt(v) + '</b><span>' + p.lab + ' km</span></div>';
    }).join('');
    return '<h4>路线详情</h4><div class="pad"><div class="chips" style="padding-left:0"><span class="chip green">配速 ' + paceFmt(total / km) + '</span><span class="chip">爬升 ' + elev + ' m</span><span class="chip">步频 108</span></div><div class="nrc-splits">' + bars + '</div><div class="between tiny muted"><span>最快 ' + paceFmt(min) + '</span><span>最慢 ' + paceFmt(max) + '</span></div></div>';
  };

  const PRESETS = { W: ['2026-12-07', '2026-12-13'], M: ['2026-12-01', '2026-12-31'], Y: ['2026-01-01', '2026-12-31'], A: ['0000-01-01', '9999-12-31'] };

  function applyRange(root, from, to) {
    const cards = root.querySelectorAll('[data-nrc-card]');
    let km = 0, n = 0, mins = 0;
    cards.forEach((c) => {
      const d = c.dataset.date || '';
      const show = d >= from && d <= to;
      c.hidden = !show;
      if (show) { n += 1; km += parseFloat(c.dataset.km) || 0; mins += parseFloat(c.dataset.mins) || 0; }
    });
    root.querySelectorAll('[data-nrc-mgroup]').forEach((g) => {
      g.hidden = ![...g.querySelectorAll('[data-nrc-card]')].some((c) => !c.hidden);
    });
    const big = root.querySelector('[data-nrc-total]');
    if (big) big.textContent = km.toFixed(1);
    const sub = root.querySelector('[data-nrc-sub]');
    if (sub) sub.textContent = n + ' 次漫游 · ' + paceFmt(mins / (km || 1)) + '/km';
    root.dataset.nrcFrom = from;
    root.dataset.nrcTo = to;
  }

  function countReach(root) {
    const min = +(root.dataset.nrcMin || 20);
    root.querySelectorAll('[data-min]').forEach((el) => { el.hidden = +el.dataset.min > min; });
    const pane = root.querySelector('[data-nrc-pane]:not([hidden])');
    const n = pane ? [...pane.querySelectorAll('[data-min]')].filter((el) => !el.hidden).length : 0;
    const lab = root.querySelector('[data-nrc-reach]');
    if (lab) lab.textContent = min + ' 分钟 · ' + n + ' 处来得及走到';
    const chip = root.querySelector('[data-nrc-chip]');
    if (chip) chip.textContent = min + ' 分钟';
    const num = root.querySelector('[data-nrc-min]');
    if (num && !root.dataset.nrcDragging) num.textContent = String(min);
  }

  function showPanes(root) {
    const mail = root.querySelector('[data-nrc-mail]');
    if (!mail) return;
    const all = mail.dataset.all === '1';
    const on = mail.querySelector('button.on');
    const key = all ? 'all' : (on ? on.dataset.k : 'free');
    root.querySelectorAll('[data-nrc-pane]').forEach((p) => { p.hidden = p.dataset.nrcPane !== key; });
  }

  function springWidth(btn, to) {
    const from = btn.getBoundingClientRect().width || to;
    if (Math.abs(from - to) < 1) { btn.style.width = to + 'px'; return; }
    P.spring({ from: from, to: to, response: 0.32, damping: 0.86, onUpdate: (w) => { btn.style.width = w + 'px'; } });
  }

  function layoutMail(root) {
    const mail = root.querySelector('[data-nrc-mail]');
    if (!mail) return;
    const all = mail.dataset.all === '1';
    mail.querySelectorAll('button').forEach((b) => {
      const on = !all && b.classList.contains('on');
      springWidth(b, on ? 156 : 44);
    });
  }

  function bindIsochrone(root) {
    const stage = root.querySelector('[data-nrc-stage]');
    const dot = root.querySelector('[data-nrc-dot]');
    if (!stage || !dot || dot.dataset.nrcOn) return;
    dot.dataset.nrcOn = '1';
    root.dataset.nrcMin = root.dataset.nrcMin || '20';
    let drag = null;
    let radSpring = null;
    const setR = (px) => {
      const clamped = Math.max(5 * PX, Math.min(60 * PX, px));
      stage.style.setProperty('--r', clamped + 'px');
      const m = Math.max(5, Math.min(60, Math.round(clamped / PX)));
      const num = root.querySelector('[data-nrc-min]');
      if (num) num.textContent = String(m);
      return m;
    };
    dot.addEventListener('pointerdown', (e) => {
      e.preventDefault();
      dot.setPointerCapture(e.pointerId);
      dot.style.transform = 'translate(-50%,-50%) scale(0.9)';
      if (P.haptic) P.haptic('light');
      if (radSpring) radSpring.stop();
      root.dataset.nrcDragging = '1';
      const box = dot.getBoundingClientRect();
      drag = { x: box.left + box.width / 2, y: box.top + box.height / 2, lr: parseFloat(stage.style.getPropertyValue('--r')) || 124, last: e.clientY, lt: performance.now(), v: 0, px: 0, pt: performance.now() };
    });
    dot.addEventListener('pointermove', (e) => {
      if (!drag) return;
      e.preventDefault();
      const st = stage.getBoundingClientRect();
      const scale = st.width / (stage.offsetWidth || st.width) || 1;
      const dist = Math.hypot(e.clientX - drag.x, e.clientY - drag.y) / scale;
      const now = performance.now();
      const dt = Math.max(8, now - drag.pt) / 1000;
      drag.v = (dist - drag.lr) / dt;
      drag.lr = dist;
      drag.pt = now;
      setR(dist);
    });
    const release = () => {
      if (!drag) return;
      const from = drag.lr;
      const v0 = drag.v || 0;
      drag = null;
      dot.style.transform = 'translate(-50%,-50%)';
      const snappedMin = Math.max(5, Math.min(60, Math.round(from / PX)));
      const to = snappedMin * PX;
      radSpring = P.spring({
        from: from, to: to, v0: v0, response: 0.42, damping: 0.78,
        onUpdate: (r) => setR(r),
        onDone: () => {
          delete root.dataset.nrcDragging;
          root.dataset.nrcMin = String(snappedMin);
          const num = root.querySelector('[data-nrc-min]');
          if (num) num.textContent = String(snappedMin);
          stage.style.setProperty('--r', to + 'px');
          countReach(root);
          if (P.haptic) P.haptic('selection');
          P.toast(snappedMin + ' 分钟 · 只看来得及走到的地方');
        },
      });
    };
    dot.addEventListener('pointerup', release);
    dot.addEventListener('pointercancel', release);
    const chip = root.querySelector('[data-nrc-chip]');
    if (chip) chip.addEventListener('click', () => {
      const seq = [10, 20, 30, 45, 60];
      const cur = +(root.dataset.nrcMin || 20);
      const next = seq[(seq.indexOf(cur) + 1) % seq.length] || 20;
      const from = parseFloat(stage.style.getPropertyValue('--r')) || cur * PX;
      if (radSpring) radSpring.stop();
      root.dataset.nrcMin = String(next);
      radSpring = P.spring({
        from: from, to: next * PX, response: 0.4, damping: 0.82,
        onUpdate: (r) => setR(r),
        onDone: () => { countReach(root); if (P.haptic) P.haptic('selection'); },
      });
    });
    countReach(root);
  }

  function bindMail(root) {
    const mail = root.querySelector('[data-nrc-mail]');
    if (!mail || mail.dataset.nrcOn) return;
    mail.dataset.nrcOn = '1';
    mail.addEventListener('click', (e) => {
      const b = e.target.closest('button');
      if (!b) return;
      if (P.haptic) P.haptic('selection');
      if (mail.dataset.all !== '1' && b.classList.contains('on')) {
        mail.dataset.all = '1';
        mail.querySelectorAll('button').forEach((x) => { x.classList.remove('on'); x.setAttribute('aria-pressed', 'false'); });
      } else {
        mail.dataset.all = '0';
        mail.querySelectorAll('button').forEach((x) => {
          const on = x === b;
          x.classList.toggle('on', on);
          x.setAttribute('aria-pressed', on ? 'true' : 'false');
        });
      }
      showPanes(root);
      layoutMail(root);
      countReach(root);
    });
  }

  function bindLiquid(root) {
    const block = root.querySelector('[data-nrc-liquid]');
    if (!block || block.dataset.nrcOn) return;
    block.dataset.nrcOn = '1';
    const paint = () => {
      if (block.dataset.pulling) return;
      const p = Math.max(0, Math.min(1, root.scrollTop / 120));
      block.style.transform = 'scale(' + (1 - p * 0.62) + ')';
      block.style.opacity = String(1 - p * 0.92);
    };
    root.addEventListener('scroll', paint, { passive: true });
    let down = null;
    let sp = null;
    root.addEventListener('pointerdown', (e) => {
      if (root.scrollTop > 1) return;
      if (e.target.closest('button,a,input,textarea,[data-push],[data-sheet]')) return;
      if (sp) { sp.stop(); sp = null; }
      down = { y: e.clientY, id: e.pointerId, v: 0, last: e.clientY, lt: performance.now(), dy: 0 };
    });
    root.addEventListener('pointermove', (e) => {
      if (!down || e.pointerId !== down.id) return;
      const now = performance.now();
      const dt = Math.max(8, now - down.lt) / 1000;
      down.v = (e.clientY - down.last) / dt;
      down.last = e.clientY;
      down.lt = now;
      const dy = e.clientY - down.y;
      if (dy > 8 && root.scrollTop <= 1) {
        down.dy = dy;
        block.dataset.pulling = '1';
        const stretch = Math.min(64, dy * 0.45);
        block.style.transform = 'translateY(' + stretch + 'px) scale(' + (1 + Math.min(0.06, dy / 900)) + ')';
        block.style.opacity = '1';
      }
    });
    const up = (e) => {
      if (!down || (e && e.pointerId !== down.id)) return;
      const v = down.v || 0;
      const was = !!block.dataset.pulling;
      const from = was ? Math.min(64, down.dy * 0.45) : 0;
      down = null;
      delete block.dataset.pulling;
      if (!was) return;
      sp = P.spring({
        from: from, to: 0, v0: v * 0.45, response: 0.42, damping: 0.72,
        onUpdate: (y) => { block.style.transform = 'translateY(' + y + 'px) scale(' + (1 + Math.max(0, y) / 900) + ')'; },
        onDone: () => { sp = null; paint(); },
      });
    };
    root.addEventListener('pointerup', up);
    root.addEventListener('pointercancel', up);
  }

  function bindStore(root) {
    const card = root.querySelector('[data-nrc-store]');
    if (!card || card.dataset.nrcOn) return;
    card.dataset.nrcOn = '1';
    card.style.transform = 'translateY(110%)';
    P.spring({ from: 110, to: 0, response: 0.5, damping: 0.86, onUpdate: (y) => { card.style.transform = 'translateY(' + y + '%)'; } });
    const grab = card.querySelector('[data-nrc-grab]');
    let d = null;
    if (grab) {
      grab.addEventListener('pointerdown', (e) => {
        d = { y: e.clientY, py: 0, v: 0, last: e.clientY, lt: performance.now() };
        grab.setPointerCapture(e.pointerId);
        if (P.haptic) P.haptic('light');
      });
      grab.addEventListener('pointermove', (e) => {
        if (!d) return;
        const now = performance.now();
        const dt = Math.max(8, now - d.lt) / 1000;
        d.v = (e.clientY - d.last) / dt;
        d.last = e.clientY;
        d.lt = now;
        d.py = Math.max(0, e.clientY - d.y);
        card.style.transform = 'translateY(' + d.py + 'px)';
      });
      grab.addEventListener('pointerup', () => {
        if (!d) return;
        const dy = d.py;
        const v = d.v;
        const h = card.offsetHeight || 280;
        d = null;
        if (dy > h * 0.38 || v > 900) {
          P.spring({ from: dy, to: h + 48, v0: Math.max(v, 0), response: 0.32, damping: 0.92, onUpdate: (y) => { card.style.transform = 'translateY(' + y + 'px)'; }, onDone: () => { card.hidden = true; } });
        } else {
          P.spring({ from: dy, to: 0, v0: v, response: 0.34, damping: 0.8, onUpdate: (y) => { card.style.transform = 'translateY(' + Math.max(0, y) + 'px)'; } });
        }
      });
    }
    card.addEventListener('click', (e) => {
      const tab = e.target.closest('[data-nrc-stab]');
      if (!tab) return;
      card.querySelectorAll('[data-nrc-stab]').forEach((b) => b.classList.toggle('on', b === tab));
      card.querySelectorAll('[data-nrc-spane]').forEach((p) => { p.hidden = p.dataset.nrcSpane !== tab.dataset.nrcStab; });
      if (P.haptic) P.haptic('selection');
    });
  }

  function bindFog(root) {
    const btn = root.querySelector('[data-nrc-fog]');
    if (!btn || btn.dataset.nrcOn) return;
    btn.dataset.nrcOn = '1';
    btn.addEventListener('click', () => {
      const off = root.classList.toggle('nrc-fogoff');
      btn.setAttribute('aria-pressed', off ? 'false' : 'true');
      btn.setAttribute('aria-label', off ? '打开迷雾' : '关闭迷雾');
      if (P.haptic) P.haptic('selection');
      P.toast(off ? '迷雾已关闭' : '迷雾已开启');
    });
  }

  function bindPress(root) {
    if (root.dataset.nrcPress) return;
    root.dataset.nrcPress = '1';
    root.addEventListener('pointerdown', (e) => {
      const b = e.target.closest('.nrc-go,.nrc-side,.nrc-chip,.nrc-mail button,.nrc-acard,.nrc-mapnum');
      if (!b || b === root.querySelector('[data-nrc-dot]')) return;
      b.dataset.nrcScale = '1';
      b.style.transform = 'scale(0.94)';
      if (P.haptic) P.haptic('light');
    }, true);
    const clear = () => {
      root.querySelectorAll('[data-nrc-scale]').forEach((b) => { b.style.transform = ''; delete b.dataset.nrcScale; });
    };
    root.addEventListener('pointerup', clear, true);
    root.addEventListener('pointercancel', clear, true);
  }

  function bindPeriod(root) {
    if (!root.querySelector('[data-nrc-period]') || root.dataset.nrcPeriodOn) return;
    root.dataset.nrcPeriodOn = '1';
    root.dataset.nrcPeriod = root.dataset.nrcPeriod || 'M';
    root.addEventListener('click', (e) => {
      const b = e.target.closest('[data-nrc-period] button');
      if (!b || !root.contains(b)) return;
      b.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('on', x === b));
      root.dataset.nrcPeriod = b.dataset.k;
      const range = PRESETS[b.dataset.k] || PRESETS.M;
      applyRange(root, range[0], range[1]);
      const lab = root.querySelector('[data-nrc-perlabel]');
      if (lab) lab.textContent = { W: '本周', M: '12月', Y: '今年', A: '全部' }[b.dataset.k] || '12月';
      if (P.haptic) P.haptic('selection');
    });
  }

  const WHEEL = {
    W: [{ t: '本周 · 12月7日–13日', from: '2026-12-07', to: '2026-12-13', km: '3.2' }, { t: '上周 · 11月30日–12月6日', from: '2026-11-30', to: '2026-12-06', km: '4.6' }],
    M: [{ t: '2026年12月', from: '2026-12-01', to: '2026-12-31', km: '7.8' }, { t: '2026年11月', from: '2026-11-01', to: '2026-11-30', km: '5.8' }],
    Y: [{ t: '2026 年', from: '2026-01-01', to: '2026-12-31', km: '13.6' }],
    A: [{ t: '全部记录', from: '0000-01-01', to: '9999-12-31', km: '13.6' }],
  };

  function fillWheel(sheet, key) {
    const box = sheet.querySelector('[data-nrc-wheel]');
    const prev = sheet.querySelector('[data-nrc-preview]');
    if (!box) return;
    const rows = WHEEL[key] || WHEEL.M;
    box.innerHTML = rows.map((r, i) => '<button type="button" class="' + (i ? '' : 'on') + '" data-from="' + r.from + '" data-to="' + r.to + '" data-km="' + r.km + '" data-t="' + r.t + '">' + r.t + '</button>').join('');
    if (prev) prev.innerHTML = rows[0].km + '<small> km</small>';
  }

  document.addEventListener('click', (e) => {
    const sheet = e.target.closest('#sheet, .sheet');
    if (!sheet) return;
    const segBtn = e.target.closest('[data-nrc-period] button');
    if (segBtn && sheet.contains(segBtn)) {
      segBtn.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('on', x === segBtn));
      fillWheel(sheet, segBtn.dataset.k);
      if (P.haptic) P.haptic('selection');
      return;
    }
    const row = e.target.closest('[data-nrc-wheel] button');
    if (row && sheet.contains(row)) {
      row.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('on', x === row));
      const prev = sheet.querySelector('[data-nrc-preview]');
      if (prev) prev.innerHTML = row.dataset.km + '<small> km</small>';
      if (P.haptic) P.haptic('selection');
      return;
    }
    const pick = e.target.closest('[data-nrc-pick]');
    if (!pick) return;
    const onSeg = sheet.querySelector('[data-nrc-period] button.on');
    const onRow = sheet.querySelector('[data-nrc-wheel] button.on');
    const screen = document.querySelector('#stack > .screen:last-child');
    if (screen && onRow) {
      applyRange(screen, onRow.dataset.from, onRow.dataset.to);
      screen.dataset.nrcPeriod = (onSeg && onSeg.dataset.k) || 'M';
      const lab = screen.querySelector('[data-nrc-perlabel]');
      if (lab) lab.textContent = onRow.dataset.t;
      const pageSeg = screen.querySelector('[data-nrc-period]');
      if (pageSeg && onSeg) pageSeg.querySelectorAll('button').forEach((b) => b.classList.toggle('on', b.dataset.k === onSeg.dataset.k));
    }
    if (P.haptic) P.haptic('selection');
    P.closeOverlays();
  });

  function bindPage(id, extra) {
    const d = P.pages[id];
    if (!d || d.__nrc) return;
    d.__nrc = 1;
    const b0 = d.bind;
    d.bind = function (root, ctx) {
      if (b0) b0(root, ctx);
      bindPress(root);
      if (extra) extra(root, ctx);
    };
  }

  function applyNrc() {
    bindPage('roam', (root) => { bindIsochrone(root); bindMail(root); showPanes(root); });
    bindPage('roam-session', (root) => { bindFog(root); bindStore(root); });
    bindPage('roam-history', (root) => { bindLiquid(root); bindPeriod(root); });
    bindPage('impact-memory', (root) => { bindLiquid(root); });
    if (RJ.acts && RJ.acts.moreRuns && !RJ.acts.moreRuns.__nrc) {
      const prev = RJ.acts.moreRuns;
      const wrapped = function (t) {
        prev(t);
        setTimeout(() => {
          const s = document.querySelector('#stack > .screen:last-child');
          if (s && s.dataset.page === 'roam-history' && s.dataset.nrcFrom) applyRange(s, s.dataset.nrcFrom, s.dataset.nrcTo);
        }, 760);
      };
      wrapped.__nrc = 1;
      RJ.acts.moreRuns = wrapped;
    }
    Object.assign(P.stateNames, {
      'at-store': '到店了',
      'pending-review': '待确认',
      confirmed: '已确认',
      disputed: '有争议',
      'passport-error': '护照读取失败',
    });
  }

  const prevStart = P.start;
  P.start = function () {
    const r = prevStart.apply(this, arguments);
    try { applyNrc(); } catch (e) { console.error(e); }
    return r;
  };
})(window.Proto);
