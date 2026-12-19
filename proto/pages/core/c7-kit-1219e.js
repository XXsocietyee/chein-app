/* core · §7 component kit (12-19 owner-1219e, handoff/DESIGN-STANDARD-1219.md §7).
   The owner: "refer to the components on these sites; do not design them from scratch". Every shared part below is
   rebuilt from the source component named in the §7 table and adapted to iOS (SF type, system materials, A–F
   presentation, system controls where iOS has one). Only patterns are reproduced — no code or assets were copied (the
   sites could not be opened from the cloud environment; see the report § owner-1219e).

   P.c7.stat(items)        affectui · Stat Card / KPI          value + unit + label grid, optional delta and meter
   P.c7.roll(n)            bencho · Rolling counter, transitions.dev · Number pop-in / Spinning counter
   P.c7.ring(v, max, o)    bencho · Arc ring, boardui · Playful widgets (activity ring)
   P.c7.ticks(done, n, o)  bencho · Progress ticks (segmented progress; current tick breathes)
   P.c7.badge(c, word)     kobra · Badge (dot + word), boardui · Agent progress pill badges
   P.c7.avatars(srcs, o)   bencho · Avatar group, transitions.dev · Avatar group hover (spreads on press)
   P.c7.timeline(steps)    affectui · Workflow Run Timeline, bencho · Progress tracker (rail, state nodes, fold-out body)
   P.c7.steps(steps)       bencho · Progress tracker (horizontal) / Step player
   P.c7.ticket(o)          bencho · Ticket (notches + perforation + stub), kobra · QR Code (dot ripple)
   P.c7.qr(seed, o)        kobra · QR Code (dot ripple reveal)
   P.c7.item(o)            kobra · Item (leading media, title, one-line subtitle, trailing badge / value, chevron)
   P.c7.field(o)           kobra · Form / Input / Textarea, affectui · Form Field (label above, helper, counter)
   P.c7.otp(n, o)          kobra · Input OTP, affectui · OTP Input
   P.c7.hold(o)            bencho · Hold to delete (fill grows while held, check on complete)
   P.c7.expandFrom(el, fn) transitions.dev · Card resize (card → full-screen E cover)
   toast                   beui · Animated Toast Stack, transitions.dev · Toast open/close, Success check, Error shake
   empty / skeleton        affectui · Empty State, Skeleton; transitions.dev · Skeleton loader and reveal
   modal                   transitions.dev · Modal open/close (.c7-pop: scale + blur in) */
(function (P) {
  'use strict';
  const esc = P.esc;
  const c7 = (P.c7 = P.c7 || {});
  const RM = () => (typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches) || (document.getElementById('phone') && document.getElementById('phone').classList.contains('reduce-motion'));
  const ic = (n, s) => (P.icon ? P.icon(n, s) : '');

  /* ---------- numbers ---------- */
  c7.roll = (n) => `<span class="c7-roll" data-to="${esc(n)}">${esc(n)}</span>`;
  function mountRoll(el) {
    if (el.dataset.on) return; el.dataset.on = '1';
    const to = String(el.dataset.to || el.textContent);
    if (RM() || !/\d/.test(to)) return;
    el.innerHTML = to.split('').map((ch, i) => (/\d/.test(ch)
      ? `<span class="c7-dg" aria-hidden="true"><span style="--d:${+ch};--i:${i}">${'0123456789'.split('').map((d) => `<i>${d}</i>`).join('')}</span></span>`
      : `<span class="c7-ch" aria-hidden="true">${esc(ch)}</span>`)).join('') + `<span class="c7-sr">${esc(to)}</span>`;
    requestAnimationFrame(() => requestAnimationFrame(() => el.classList.add('go')));
  }

  c7.stat = (items, o) => {
    const opt = o || {};
    return `<div class="c7-stats${opt.cls ? ' ' + opt.cls : ''}" style="--cols:${opt.cols || items.length}">${items.map((s) => `<div class="c7-stat"${s.on ? P.ui.attrs(s.on) : ''}>
      <b class="c7-sv">${s.raw ? s.v : c7.roll(s.v)}${s.unit ? `<small>${esc(s.unit)}</small>` : ''}</b>
      <span class="c7-sl">${s.dot ? `<i style="background:${s.dot}"></i>` : ''}${esc(s.l)}</span>
      ${s.delta ? `<span class="c7-sd ${s.delta[0] === '-' ? 'dn' : 'up'}">${esc(s.delta)}</span>` : ''}
      ${s.meter != null ? `<span class="c7-meter"><span style="--w:${Math.max(0, Math.min(1, s.meter)) * 100}%"></span></span>` : ''}
    </div>`).join('')}</div>`;
  };

  c7.ring = (v, max, o) => {
    const opt = o || {}; const r = opt.r || 26; const sw = opt.sw || 7; const sz = (r + sw) * 2;
    const C = 2 * Math.PI * r; const arc = C * 0.75; const f = Math.max(0, Math.min(1, v / max));
    return `<span class="c7-ring" style="--sz:${sz}px"><svg viewBox="0 0 ${sz} ${sz}" width="${sz}" height="${sz}" aria-hidden="true"><g transform="rotate(135 ${sz / 2} ${sz / 2})"><circle cx="${sz / 2}" cy="${sz / 2}" r="${r}" stroke="rgba(255,255,255,.12)" stroke-width="${sw}" fill="none" stroke-linecap="round" stroke-dasharray="${arc} ${C}"/><circle class="c7-arc" cx="${sz / 2}" cy="${sz / 2}" r="${r}" stroke="${opt.color || '#30D158'}" stroke-width="${sw}" fill="none" stroke-linecap="round" stroke-dasharray="${arc * f} ${C}" style="--len:${arc * f}"/></g></svg><span class="c7-ring-v">${opt.label != null ? opt.label : `${v}<small>/${max}</small>`}</span></span>`;
  };

  c7.ticks = (done, n, o) => {
    const opt = o || {}; const cur = opt.cur;
    return `<span class="c7-ticks" role="img" aria-label="${esc(opt.label || `${done}/${n}`)}">${Array.from({ length: n }, (_, i) => `<i class="${i < done ? 'on' : i === cur ? 'cur' : ''}" style="--i:${i}"></i>`).join('')}</span>`;
  };

  /* ---------- status ---------- */
  c7.badge = (color, word, o) => `<span class="c7-badge${o && o.pill ? ' pill' : ''}${o && o.live ? ' live' : ''}" style="--c:${color}"><i></i>${esc(word)}</span>`;

  c7.avatars = (srcs, o) => {
    const opt = o || {}; const max = opt.max || 4; const size = opt.size || 28; const more = (opt.total || srcs.length) - Math.min(max, srcs.length);
    const empty = Math.max(0, opt.empty || 0);
    return `<span class="c7-avs${opt.spread === false ? '' : ' spread'}" style="--s:${size}px;--rim:${opt.rim || '#1C1C1E'}">${srcs.slice(0, max).map((s, i) => `<img src="${esc(s)}" alt="" style="--i:${i}">`).join('')}${more > 0 ? `<i style="--i:${max}">+${more}</i>` : ''}${Array.from({ length: empty }, (_, k) => `<u style="--i:${max + k + 1}"></u>`).join('')}</span>`;
  };

  /* ---------- timelines ---------- */
  // steps: [{ st: 'done'|'run'|'todo'|'fail'|'warn', t, meta, sub, body, open, on }]
  c7.timeline = (steps, o) => {
    const opt = o || {};
    const node = (s, i) => (s.st === 'done' ? ic('check', 12) : s.st === 'fail' ? ic('xmark', 11) : s.st === 'warn' ? '!' : s.st === 'run' ? '' : (opt.numbers ? i + 1 : ''));
    return `<div class="c7-tl${opt.card === false ? '' : ' card'}">${steps.map((s, i) => {
      const head = `<span class="c7-tn ${s.st || 'todo'}">${node(s, i)}</span><span class="c7-tt"><b>${s.t}</b>${s.sub ? `<span>${s.sub}</span>` : ''}</span>${s.meta ? `<span class="c7-tm">${s.meta}</span>` : ''}`;
      const last = i === steps.length - 1 ? ' last' : '';
      const nx = steps[i + 1] ? ` nx-${steps[i + 1].st || 'todo'}` : '';
      if (s.body) return `<details class="c7-ts ${s.st || 'todo'}${last}${nx}"${s.open ? ' open' : ''}><summary>${head}${ic('chev', 13)}</summary><div class="c7-tb">${s.body}</div></details>`;
      return `<div class="c7-ts ${s.st || 'todo'}${last}${nx}"${s.on ? P.ui.attrs(s.on) : ''}><div class="sm">${head}${s.on ? ic('chev', 13) : ''}</div></div>`;
    }).join('')}</div>`;
  };
  c7.steps = (steps, cur, o) => `<div class="c7-steps" style="--n:${steps.length};--cur:${cur}${o && o.tone ? `;--tone:${o.tone}` : ''}">${steps.map((t, i) => `<div class="${i < cur ? 'done' : i === cur ? 'cur' : ''}"><i>${i < cur ? ic('check', 11) : ''}</i><span>${esc(t)}</span></div>`).join('')}<span class="c7-steps-rail"><span></span></span></div>`;

  /* ---------- tickets / codes ---------- */
  function rng(seed) { let s = 0; for (const ch of String(seed)) s = (s * 31 + ch.charCodeAt(0)) >>> 0; return () => ((s = (s * 1664525 + 1013904223) >>> 0) / 4294967296); }
  c7.qr = (seed, o) => {
    const opt = o || {}; const N = 25; const r = rng(seed || 'chein'); const px = opt.size || 180; const cell = px / N;
    const finder = (x, y) => [[0, 0], [N - 7, 0], [0, N - 7]].some(([fx, fy]) => x >= fx && x < fx + 7 && y >= fy && y < fy + 7);
    let dots = '';
    for (let y = 0; y < N; y++) for (let x = 0; x < N; x++) {
      if (finder(x, y)) continue;
      if (r() < 0.47) { const d = Math.hypot(x - N / 2, y - N / 2); dots += `<circle cx="${(x + 0.5) * cell}" cy="${(y + 0.5) * cell}" r="${cell * 0.42}" style="--d:${(d * 22) | 0}ms"/>`; }
    }
    const eye = (fx, fy) => `<rect x="${fx * cell + cell * 0.5}" y="${fy * cell + cell * 0.5}" width="${cell * 6}" height="${cell * 6}" rx="${cell * 1.8}" fill="none" stroke="#000" stroke-width="${cell}"/><rect x="${fx * cell + cell * 2}" y="${fy * cell + cell * 2}" width="${cell * 3}" height="${cell * 3}" rx="${cell}" fill="#000"/>`;
    return `<svg class="c7-qr${opt.cls ? ' ' + opt.cls : ''}" viewBox="${opt.bg ? -cell : 0} ${opt.bg ? -cell : 0} ${opt.bg ? px + cell * 2 : px} ${opt.bg ? px + cell * 2 : px}" width="${px}" height="${px}" role="img" aria-label="${esc(opt.label || '二维码')}">${opt.bg ? `<rect x="${-cell}" y="${-cell}" width="${px + cell * 2}" height="${px + cell * 2}" fill="${opt.bg}"/>` : ''}<g fill="#000">${dots}</g>${eye(0, 0)}${eye(N - 7, 0)}${eye(0, N - 7)}</svg>`;
  };
  // o: { kicker, title, sub, rows: [[k, v]], stub: html | { code, caption }, tone, on }
  c7.ticket = (o) => {
    const stub = o.stub == null ? '' : typeof o.stub === 'string' ? o.stub : `<div class="c7-tk-code"><span class="c7-qr-wrap">${c7.qr(o.stub.code, { size: o.stub.size || 168, label: o.stub.label })}</span>${o.stub.caption ? `<b>${esc(o.stub.caption)}</b>` : ''}${o.stub.sub ? `<span>${esc(o.stub.sub)}</span>` : ''}</div>`;
    return `<div class="c7-tk${o.cls ? ' ' + o.cls : ''}"${o.on ? P.ui.attrs(o.on) : ''}>
      <div class="c7-tk-main">${o.kicker ? `<span class="c7-tk-k">${o.kicker}</span>` : ''}<b class="c7-tk-t">${esc(o.title)}</b>${o.sub ? `<span class="c7-tk-s">${o.sub}</span>` : ''}
        ${o.rows && o.rows.length ? `<div class="c7-tk-rows">${o.rows.map(([k, v]) => `<div><span>${esc(k)}</span><b>${v}</b></div>`).join('')}</div>` : ''}</div>
      ${stub ? `<div class="c7-tk-perf" aria-hidden="true"></div><div class="c7-tk-stub">${stub}</div>` : ''}
    </div>`;
  };

  /* ---------- lists ---------- */
  // o: { media (img src) | icon, title, sub, badge: [color, word], value, on, chev, more, cls }
  c7.item = (o) => {
    const media = o.media ? `<img class="c7-im" src="${esc(o.media)}" alt="">` : o.icon ? `<span class="c7-im ic"${o.tint ? ` style="background:${o.tint}"` : ''}>${ic(o.icon, 20)}</span>` : '';
    const tag = o.on ? 'button type="button"' : 'div';
    return `<${tag} class="c7-item${o.cls ? ' ' + o.cls : ''}"${o.on ? P.ui.attrs(o.on) : ''}${o.data || ''}>${media}<span class="c7-it"><b>${esc(o.title)}</b>${o.sub || o.badge ? `<span>${o.badge ? c7.badge(o.badge[0], o.badge[1]) : ''}${o.badge && o.sub ? '<em>·</em>' : ''}${o.sub ? `<span class="c7-isub">${esc(o.sub)}</span>` : ''}</span>` : ''}</span>${o.value != null ? `<span class="c7-iv">${o.value}</span>` : ''}${o.trail || ''}${o.chev === false ? '' : ic('chev', 13).replace('<svg', '<svg class="c7-chev"')}</${o.on ? 'button' : 'div'}>`;
  };
  c7.list = (items, o) => `<div class="c7-list${o && o.cls ? ' ' + o.cls : ''}">${items.map(c7.item).join('')}</div>`;

  /* ---------- forms ---------- */
  // o: { label, ph, value, help, max, area, req, type, name, error }
  c7.field = (o) => {
    const id = 'c7f-' + Math.random().toString(36).slice(2, 8);
    const ctl = o.area
      ? `<textarea id="${id}" class="c7-in" rows="${o.rows || 4}" placeholder="${esc(o.ph || '')}"${o.max ? ` maxlength="${o.max}"` : ''}${o.name ? ` name="${esc(o.name)}"` : ''}>${esc(o.value || '')}</textarea>`
      : `<input id="${id}" class="c7-in" type="${o.type || 'text'}" placeholder="${esc(o.ph || '')}" value="${esc(o.value || '')}"${o.max ? ` maxlength="${o.max}"` : ''}${o.name ? ` name="${esc(o.name)}"` : ''}${o.mode ? ` inputmode="${o.mode}"` : ''}>`;
    return `<div class="c7-field${o.error ? ' err' : ''}"><label for="${id}">${esc(o.label)}${o.req ? '<i>*</i>' : ''}</label><div class="c7-box">${o.prefix ? `<span class="c7-pre">${esc(o.prefix)}</span>` : ''}${ctl}</div><div class="c7-help"><span>${esc(o.error || o.help || '')}</span>${o.max ? `<span class="c7-cnt">${String(o.value || '').length}/${o.max}</span>` : ''}</div></div>`;
  };
  c7.otp = (n, o) => {
    const opt = o || {};
    return `<div class="c7-otp${opt.error ? ' err' : ''}" data-c7-otp="${n}" role="group" aria-label="${esc(opt.label || '验证码')}">${Array.from({ length: n }, (_, i) => `<span class="c7-oc${i === 0 ? ' cur' : ''}">${esc((opt.value || '')[i] || '')}</span>`).join('')}<input class="c7-oin" inputmode="${opt.mode || 'numeric'}" maxlength="${n}" value="${esc(opt.value || '')}" aria-label="${esc(opt.label || '验证码')}" autocomplete="one-time-code"></div>`;
  };

  /* ---------- hold to confirm ---------- */
  c7.hold = (o) => `<button type="button" class="c7-hold${o.danger === false ? '' : ' danger'}" data-c7-hold="${o.ms || 1500}"${o.then ? ` data-c7-then='${esc(JSON.stringify(o.then))}'` : ''} aria-label="${esc(o.label)}"><span class="c7-hold-fill"></span><span class="c7-hold-t">${esc(o.label)}</span><span class="c7-hold-done">${ic('check', 16)}</span></button>`;

  /* ---------- card resize (card → E cover) ---------- */
  c7.expandFrom = (el, open) => {
    const phone = document.getElementById('phone');
    if (!el || !phone || RM()) { open(); return; }
    const pr = phone.getBoundingClientRect(); const r = el.getBoundingClientRect();
    const sc = pr.width / phone.offsetWidth || 1;
    const ghost = document.createElement('div'); ghost.className = 'c7-ghost';
    const bg = getComputedStyle(el).backgroundColor;
    Object.assign(ghost.style, { left: (r.left - pr.left) / sc + 'px', top: (r.top - pr.top) / sc + 'px', width: r.width / sc + 'px', height: r.height / sc + 'px', background: bg && bg !== 'rgba(0, 0, 0, 0)' ? bg : '#1C1C1E' });
    phone.appendChild(ghost);
    el.classList.add('c7-lift');
    requestAnimationFrame(() => requestAnimationFrame(() => { ghost.classList.add('go'); }));
    setTimeout(() => { open(); el.classList.remove('c7-lift'); ghost.classList.add('out'); setTimeout(() => ghost.remove(), 260); }, 300);
  };

  /* ---------- toast stack ---------- */
  const ERR = /失败|无法|不能|错误|不对|不正确|已满|已过期|已失效|已结束|未通过|不可|请先|先给|先选|先填|超出|太短|太长|最多|至少|未完成|页面未完成|未定义|网络已断开|\bfailed\b|can’t|can't|couldn|\binvalid\b|\bexpired\b|\bis full\b|\bfirst\b/i;
  const OK = /^已|成功|完成|已发送|已保存|^done|^sent|^saved|^joined|^updated|^copied|^added|^declined|^withdrawn|^removed|^submitted|^checked in|^paused|^opening|^appeal submitted|invitations? sent/i;
  function stackEl() {
    const phone = document.getElementById('phone'); if (!phone) return null;
    let s = phone.querySelector(':scope > .c7-toasts');
    if (!s) { s = document.createElement('div'); s.className = 'c7-toasts'; s.setAttribute('role', 'status'); s.setAttribute('aria-live', 'polite'); phone.appendChild(s); }
    return s;
  }
  c7.toast = (text) => {
    const s = stackEl(); if (!s) return;
    const kind = ERR.test(text) ? 'err' : OK.test(text) ? 'ok' : 'info';
    const el = document.createElement('div'); el.className = 'c7-toast ' + kind;
    el.innerHTML = `${kind === 'ok' ? '<svg class="c7-tick" viewBox="0 0 20 20" width="20" height="20" aria-hidden="true"><circle cx="10" cy="10" r="9" fill="#30D158"/><path d="M5.8 10.4l2.8 2.8 5.6-6" fill="none" stroke="#000" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>' : kind === 'err' ? '<svg class="c7-bang" viewBox="0 0 20 20" width="20" height="20" aria-hidden="true"><circle cx="10" cy="10" r="9" fill="#FF453A"/><path d="M10 5.5v5.6" stroke="#fff" stroke-width="2.2" stroke-linecap="round"/><circle cx="10" cy="14.3" r="1.3" fill="#fff"/></svg>' : ''}<span></span>`;
    el.querySelector('span').textContent = text;
    s.prepend(el);
    const all = [...s.children]; all.slice(3).forEach((x) => x.remove());
    try { el.setAttribute('aria-live', kind === 'err' ? 'assertive' : 'polite'); } catch (_) { /* ignore */ }
    layout(s);
    requestAnimationFrame(() => el.classList.add('in'));
    if (kind === 'err' && P.haptic) P.haptic('error');
    setTimeout(() => { el.classList.add('gone'); el.classList.remove('in'); setTimeout(() => { el.remove(); layout(s); }, 320); }, 4000); // NATIVE-RULES §2 Toasts: auto-hide ≥ 4 s
  };
  function layout(s) { [...s.children].filter((x) => !x.classList.contains('gone')).forEach((x, i) => { x.style.setProperty('--k', i); x.style.zIndex = 10 - i; }); }

  /* ---------- mount: rolling numbers, OTP, hold, textarea counters ---------- */
  function mount(root) {
    if (!root || !root.querySelectorAll) return;
    root.querySelectorAll('.c7-roll:not([data-on])').forEach(mountRoll);
  }
  if (typeof document !== 'undefined') {
    const go = () => {
      const phone = document.getElementById('phone'); if (!phone) return;
      new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach((x) => { if (x.nodeType === 1) { if (x.classList && x.classList.contains('c7-roll')) mountRoll(x); else mount(x); } }))).observe(phone, { subtree: true, childList: true });
      mount(phone);
      phone.addEventListener('input', (e) => {
        const t = e.target;
        if (t.classList.contains('c7-oin')) {
          const box = t.closest('.c7-otp'); const n = +box.dataset.c7Otp; const v = t.value.replace(/\s/g, '').slice(0, n).toUpperCase(); t.value = v;
          box.classList.remove('err');
          box.querySelectorAll('.c7-oc').forEach((c, i) => { c.textContent = v[i] || ''; c.classList.toggle('cur', i === Math.min(v.length, n - 1) && document.activeElement === t); c.classList.toggle('fill', !!v[i]); });
          box.classList.toggle('full', v.length === n);
          box.dispatchEvent(new CustomEvent('c7-otp', { bubbles: true, detail: v }));
        }
        if (t.classList.contains('c7-in') && t.maxLength > 0) { const c = t.closest('.c7-field'); const k = c && c.querySelector('.c7-cnt'); if (k) k.textContent = `${t.value.length}/${t.maxLength}`; if (c) c.classList.remove('err'); }
      });
      phone.addEventListener('focusin', (e) => { if (e.target.classList.contains('c7-oin')) { const box = e.target.closest('.c7-otp'); box.classList.add('focus'); const v = e.target.value; box.querySelectorAll('.c7-oc').forEach((c, i) => c.classList.toggle('cur', i === Math.min(v.length, +box.dataset.c7Otp - 1))); } });
      phone.addEventListener('focusout', (e) => { if (e.target.classList.contains('c7-oin')) e.target.closest('.c7-otp').classList.remove('focus'); });
      phone.addEventListener('click', (e) => { const b = e.target.closest('.c7-otp'); if (b) b.querySelector('.c7-oin').focus(); });
      // hold to confirm
      let ht = null; let hb = null;
      const start = (e) => { const b = e.target.closest('[data-c7-hold]'); if (!b || b.classList.contains('done')) return; hb = b; const ms = +b.dataset.c7Hold; b.style.setProperty('--ms', ms + 'ms'); b.classList.add('holding'); P.haptic && P.haptic('light'); ht = setTimeout(() => { b.classList.remove('holding'); b.classList.add('done'); P.haptic && P.haptic('success'); const then = b.dataset.c7Then ? JSON.parse(b.dataset.c7Then) : null; b.dispatchEvent(new CustomEvent('c7-hold', { bubbles: true })); if (then && P.run) setTimeout(() => P.run(then), 420); }, ms); };
      const stop = () => { if (!hb) return; clearTimeout(ht); if (!hb.classList.contains('done')) { hb.classList.remove('holding'); } hb = null; };
      phone.addEventListener('pointerdown', start); ['pointerup', 'pointerleave', 'pointercancel'].forEach((ev) => phone.addEventListener(ev, stop));
    };
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', go); else go();
  }

  const css = `
/* numbers — Rolling counter / Number pop-in */
.c7-roll{display:inline-flex;align-items:baseline;font-variant-numeric:tabular-nums;position:relative}
.c7-dg{display:inline-block;height:1em;overflow:hidden;line-height:1;vertical-align:baseline}
.c7-dg>span{display:flex;flex-direction:column;transform:translateY(0);transition:transform .9s cubic-bezier(.2,.9,.25,1.08) calc(var(--i)*60ms)}
.c7-dg i{font-style:normal;height:1em;line-height:1;display:block}
.c7-roll.go .c7-dg>span{transform:translateY(calc(var(--d)*-1em))}
.c7-ch{line-height:1}
.c7-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)}
/* Stat Card */
.c7-stats{display:grid;grid-template-columns:repeat(var(--cols),minmax(0,1fr));gap:12px;margin:0 0 28px}
.c7-stat{display:flex;flex-direction:column;gap:6px;min-width:0}
.c7-sv{display:flex;align-items:baseline;font:700 34px/1 var(--sysd);letter-spacing:-.6px;color:var(--ink);white-space:nowrap}
.c7-sv small{font:600 17px/1 var(--sysd);color:var(--ink3);margin-left:2px;letter-spacing:0}
.c7-sl{display:flex;align-items:center;gap:6px;font-size:13px;color:var(--ink3)}
.c7-sl i{width:7px;height:7px;border-radius:50%}
.c7-sd{font:600 12px var(--sys)}.c7-sd.up{color:#30D158}.c7-sd.dn{color:#FF453A}
.c7-meter{height:4px;border-radius:2px;background:rgba(255,255,255,.1);overflow:hidden}
.c7-meter span{display:block;height:100%;width:var(--w);border-radius:2px;background:#30D158;animation:c7-grow .9s cubic-bezier(.2,.9,.25,1) both}
.c7-stats.tiles .c7-stat{padding:16px;border-radius:20px;background:#1C1C1E}
.c7-stats.tiles .c7-sv{font-size:28px}
@keyframes c7-grow{from{width:0}}
/* Arc ring */
.c7-ring{position:relative;display:inline-grid;place-items:center;width:var(--sz);height:var(--sz);flex:0 0 auto}
.c7-ring svg{position:absolute;inset:0}
.c7-arc{animation:c7-arc 1s cubic-bezier(.2,.9,.25,1) both}
@keyframes c7-arc{from{stroke-dasharray:0 999}}
.c7-ring-v{font:700 15px var(--sysd);font-variant-numeric:tabular-nums;color:var(--ink)}
.c7-ring-v small{font-size:11px;color:var(--ink3);font-weight:600}
/* Progress ticks */
.c7-ticks{display:flex;gap:4px;flex:1;min-width:0}
.c7-ticks i{flex:1;height:6px;border-radius:3px;background:#3A3A3C;transform-origin:left;transition:background .3s}
.c7-ticks i.on{background:#30D158;animation:c7-tick .5s cubic-bezier(.2,.9,.25,1.2) both;animation-delay:calc(var(--i)*45ms)}
.c7-ticks i.cur{background:linear-gradient(90deg,#30D158 0 40%,#3A3A3C 40%);background-size:250% 100%;animation:c7-cur 1.6s ease-in-out infinite}
@keyframes c7-tick{from{transform:scaleX(.2);opacity:.2}}
@keyframes c7-cur{0%,100%{background-position:100% 0}50%{background-position:60% 0}}
/* Badge */
.c7-badge{display:inline-flex;align-items:center;gap:6px;white-space:nowrap;color:var(--ink2);font:500 14px var(--sys)}
.c7-badge i{width:7px;height:7px;border-radius:50%;background:var(--c);flex:0 0 auto}
.c7-badge.pill{height:24px;padding:0 10px 0 8px;border-radius:12px;background:color-mix(in srgb,var(--c) 16%,transparent);color:var(--c);font:600 12.5px var(--sys)}
.c7-badge.live i{animation:c7-live 1.8s infinite}
@keyframes c7-live{0%{box-shadow:0 0 0 0 color-mix(in srgb,var(--c) 60%,transparent)}70%{box-shadow:0 0 0 6px transparent}100%{box-shadow:0 0 0 0 transparent}}
/* Avatar group */
.c7-avs{display:inline-flex;align-items:center;flex:0 0 auto}
.c7-avs img,.c7-avs i,.c7-avs u{width:var(--s);height:var(--s);border-radius:50%;object-fit:cover;box-shadow:0 0 0 2px var(--rim);margin-left:calc(var(--s)*-.3);background:#2C2C2E;transition:margin .35s var(--spring),transform .35s var(--spring)}
.c7-avs>:first-child{margin-left:0}
.c7-avs i{display:grid;place-items:center;font:600 11px var(--sys);font-style:normal;color:var(--ink2)}
.c7-avs u{background:none;box-shadow:none;border:1.5px dashed rgba(255,255,255,.3);box-sizing:border-box}
.c7-avs.spread:hover>*,:active>.c7-avs.spread>*,.c7-avs.spread:active>*{margin-left:calc(var(--s)*.08)}
.c7-avs.spread:hover>:first-child,:active>.c7-avs.spread>:first-child{margin-left:0}
/* Workflow Run Timeline */
.c7-tl{display:flex;flex-direction:column}
.c7-tl.card{border-radius:20px;background:#1C1C1E;padding:4px 0}
.c7-ts{position:relative}
.c7-ts>summary,.c7-ts>.sm{position:relative;display:flex;align-items:center;gap:14px;min-height:60px;padding:10px 16px;list-style:none;cursor:pointer;box-sizing:border-box}
.c7-ts>.sm{cursor:default}.c7-ts[data-push]>.sm,.c7-ts[data-sheet]>.sm{cursor:pointer}
.c7-ts>summary::-webkit-details-marker{display:none}
.c7-ts::before{content:"";position:absolute;left:31px;top:calc(50% - 0px);height:100%;width:2px;background:#3A3A3C;z-index:0}
.c7-ts[open]::before{height:calc(100% - 30px);top:30px}
.c7-ts.done:not(.nx-todo):not(.nx-fail)::before{background:#30D158}
.c7-ts.done.nx-run::before{background:linear-gradient(#30D158,#0A84FF)}
.c7-ts.last::before{display:none}
.c7-tn{position:relative;z-index:1;flex:0 0 auto;width:32px;height:32px;margin-left:0;border-radius:50%;display:grid;place-items:center;font:600 13px var(--sys);background:#2C2C2E;color:var(--ink3);box-shadow:0 0 0 4px #1C1C1E}
.c7-tl:not(.card) .c7-tn{box-shadow:0 0 0 4px var(--bg,#000)}
.c7-tn.done{background:#30D158;color:#000}
.c7-tn.fail{background:#FF453A;color:#fff}
.c7-tn.warn{background:#FF9F0A;color:#000;font-weight:800}
.c7-tn.run{background:#0A84FF}
.c7-tn.run::after{content:"";width:12px;height:12px;border-radius:50%;border:2px solid rgba(255,255,255,.35);border-top-color:#fff;animation:c7-spin .9s linear infinite}
@keyframes c7-spin{to{transform:rotate(360deg)}}
.c7-tt{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.c7-tt b{font:600 16px var(--sys);color:var(--ink)}
.c7-ts.todo .c7-tt b{color:var(--ink2);font-weight:500}
.c7-tt>span{font-size:14px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.c7-tm{flex:0 0 auto;font:500 13px var(--sys);font-variant-numeric:tabular-nums;color:var(--ink3)}
.c7-ts>summary>svg,.c7-ts>.sm>svg{flex:0 0 auto;color:#636366;transition:transform .25s var(--spring)}
.c7-ts[open]>summary>svg{transform:rotate(90deg)}
.c7-tb{position:relative;padding:0 16px 14px 62px;animation:c7-fold .35s cubic-bezier(.2,.9,.25,1) both}
@keyframes c7-fold{from{opacity:0;transform:translateY(-6px)}}
/* horizontal tracker */
.c7-steps{position:relative;display:grid;grid-template-columns:repeat(var(--n),1fr);margin:0 0 24px}
.c7-steps>div,.c7-steps>button{position:relative;z-index:1;display:flex;flex-direction:column;align-items:center;gap:8px;font-size:13px;color:var(--ink3);text-align:center}
.c7-steps>button.cur,.c7-steps>button.done{color:var(--ink)!important}
.c7-steps>button:not(.cur):not(.done){color:var(--ink3)!important}
.c7-steps>div i,.c7-steps>button i{width:22px;height:22px;border-radius:50%;background:#2C2C2E;display:grid;place-items:center;color:#000;box-shadow:0 0 0 4px var(--bg,#000)}
.c7-steps>.done i{background:#30D158}
.c7-steps>.cur i{background:var(--tone,#0A84FF);box-shadow:0 0 0 4px var(--bg,#000),0 0 0 7px color-mix(in srgb,var(--tone,#0A84FF) 30%,transparent)}
.c7-steps>.cur,.c7-steps>.done{color:var(--ink)}
.c7-steps>.cur span{font-weight:600}
.c7-steps-rail{position:absolute;left:calc(50%/var(--n));right:calc(50%/var(--n));top:10px;height:2px;background:#3A3A3C}
.c7-steps-rail span{display:block;height:100%;width:calc(var(--cur)/(var(--n) - 1)*100%);background:#30D158;animation:c7-grow .8s cubic-bezier(.2,.9,.25,1) both}
/* Ticket */
.c7-tk{--notch:12px;position:relative;display:flex;flex-direction:column;border-radius:22px;background:#1C1C1E;color:var(--ink);text-align:left;overflow:hidden;
  -webkit-mask:radial-gradient(circle var(--notch) at 0 var(--cut,62%),#0000 98%,#000) left/51% 100% no-repeat,radial-gradient(circle var(--notch) at 100% var(--cut,62%),#0000 98%,#000) right/51% 100% no-repeat;
  mask:radial-gradient(circle var(--notch) at 0 var(--cut,62%),#0000 98%,#000) left/51% 100% no-repeat,radial-gradient(circle var(--notch) at 100% var(--cut,62%),#0000 98%,#000) right/51% 100% no-repeat}
.c7-tk-main{padding:22px 22px 18px;display:flex;flex-direction:column;gap:6px}
.c7-tk-k{font:600 12px var(--sys);letter-spacing:.4px;color:var(--ink3);text-transform:uppercase}
.c7-tk-t{font:700 22px/1.2 var(--sysd)}
.c7-tk-s{font-size:14px;color:var(--ink2)}
.c7-tk-rows{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:14px 12px;margin-top:12px}
.c7-tk-rows div{display:flex;flex-direction:column;gap:3px;min-width:0}
.c7-tk-rows span{font-size:12px;color:var(--ink3)}
.c7-tk-rows b{font:600 16px var(--sysd);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.c7-tk-perf{height:0;margin:0 18px;border-top:2px dashed rgba(255,255,255,.14)}
.c7-tk-stub{padding:18px 22px 22px}
.c7-tk-code{display:flex;flex-direction:column;align-items:center;gap:8px;text-align:center}
.c7-tk-code b{font:700 20px var(--sysd);letter-spacing:.5px}
.c7-tk-code>span:not(.c7-qr-wrap){font-size:13px;color:var(--ink3);font-variant-numeric:tabular-nums}
.c7-qr-wrap{display:inline-block;padding:14px;border-radius:18px;background:#fff}
.c7-qr{display:block}
.c7-qr circle{transform-box:fill-box;transform-origin:center;animation:c7-dot .5s cubic-bezier(.2,.9,.25,1.3) both;animation-delay:var(--d)}
@keyframes c7-dot{from{transform:scale(0);opacity:0}}
/* Item */
.c7-list{border-radius:20px;background:#1C1C1E;overflow:hidden}
.c7-item{display:flex;align-items:center;gap:14px;width:100%;min-height:72px;padding:12px 16px;border:0;background:none;color:inherit;font:inherit;text-align:left;box-sizing:border-box;position:relative;cursor:pointer;transition:background .2s}
.c7-item:active{background:rgba(255,255,255,.05)}
div.c7-item{cursor:default}
.c7-item[hidden]{display:none!important}
.c7-list>.c7-item+.c7-item::before{content:"";position:absolute;top:0;right:0;left:74px;height:.5px;background:rgba(255,255,255,.1)}
.c7-list>.c7-item:not(:has(.c7-im))+.c7-item::before{left:16px}
.c7-im{width:44px;height:44px;border-radius:12px;object-fit:cover;flex:0 0 auto;background:#2C2C2E}
.c7-im.ic{display:grid;place-items:center;color:var(--ink)}
.c7-it{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.c7-it>b{font:600 16px var(--sys);color:var(--ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.c7-it>span{display:flex;align-items:center;gap:6px;font-size:14px;color:var(--ink3);min-width:0;white-space:nowrap}
.c7-it>span .c7-badge{font-size:14px;color:var(--ink2)}
.c7-it>span em{font-style:normal;color:#636366}
.c7-isub{overflow:hidden;text-overflow:ellipsis;min-width:0}
.c7-iv{flex:0 0 auto;font:600 15px var(--sys);font-variant-numeric:tabular-nums;color:var(--ink)}
.c7-chev{flex:0 0 auto;color:#636366}
/* Form field */
.c7-field{display:flex;flex-direction:column;gap:8px;margin:0 0 18px;text-align:left}
.c7-field{gap:7px!important}
.c7-field>label{padding:0 16px;font:400 13px var(--sys);color:var(--ink3)}
.c7-field>label i{font-style:normal;color:#FF453A;margin-left:2px}
/* NATIVE-RULES §2 Forms: an inset-grouped row (Form › Section), no border or focus ring; validation in the footer */
.c7-box{display:flex;align-items:center;gap:8px;border-radius:12px;background:#1C1C1E}
.c7-in{caret-color:#0A84FF}
.c7-field.err .c7-box{animation:c7-shake .4s}
.c7-pre{padding-left:16px;color:var(--ink3);font-size:16px}
.c7-in{flex:1;min-width:0;min-height:50px;padding:14px 16px;border:0;background:none;color:var(--ink);font:400 16px var(--sys);outline:none;resize:none;box-sizing:border-box}
.c7-in::placeholder{color:var(--ph)}
.c7-help{display:flex;justify-content:space-between;gap:12px;min-height:16px;padding:0 16px;font-size:13px;color:var(--ink3)}
.c7-field.err .c7-help>span:first-child{color:#FF453A}
.c7-cnt{font-variant-numeric:tabular-nums}
/* OTP */
.c7-otp{position:relative;display:grid;grid-template-columns:repeat(auto-fit,minmax(0,1fr));grid-auto-flow:column;gap:8px;cursor:text}
.c7-oc{height:58px;border-radius:12px;background:#1C1C1E;box-shadow:none;display:grid;place-items:center;font:600 24px var(--sysd);color:var(--ink);transition:box-shadow .2s,transform .25s var(--spring)}
.c7-oc.fill{animation:c7-pop .28s var(--spring)}
.c7-otp.focus .c7-oc.cur{background:#2C2C2E}
.c7-otp.focus .c7-oc.cur:empty::after{content:"";width:2px;height:26px;background:#0A84FF;animation:c7-caret 1s steps(1) infinite}
.c7-otp.full .c7-oc{box-shadow:inset 0 0 0 1.5px rgba(48,209,88,.7)}
.c7-otp.err .c7-oc{box-shadow:inset 0 0 0 1.5px #FF453A}
.c7-otp.err{animation:c7-shake .4s}
.c7-oin{position:absolute;inset:0;opacity:0;border:0;width:100%;font-size:16px;caret-color:transparent}
@keyframes c7-caret{50%{opacity:0}}
@keyframes c7-pop{0%{transform:scale(.9)}60%{transform:scale(1.06)}}

.c7-shake{animation:c7-shake .4s}
@keyframes c7-shake{0%,100%{transform:none}20%{transform:translateX(-7px)}40%{transform:translateX(6px)}60%{transform:translateX(-4px)}80%{transform:translateX(2px)}}
/* Hold to confirm */
.c7-hold{position:relative;display:flex;align-items:center;justify-content:center;width:100%;height:54px;border:0;border-radius:27px;background:#1C1C1E;color:var(--ink);font:600 17px var(--sys);overflow:hidden;cursor:pointer;-webkit-user-select:none;user-select:none;touch-action:none;transition:transform .3s var(--spring)}
.c7-hold.danger{color:#FF453A;background:rgba(255,69,58,.14)}
.c7-hold-fill{position:absolute;inset:0;transform:scaleX(0);transform-origin:left;background:rgba(255,69,58,.35);transition:transform .35s cubic-bezier(.2,.9,.25,1)}
.c7-hold.holding{transform:scale(.97)}
.c7-hold.holding .c7-hold-fill{transform:scaleX(1);transition:transform var(--ms,1500ms) linear}
.c7-hold-t{position:relative}
.c7-hold-done{position:absolute;inset:0;display:grid;place-items:center;opacity:0;transform:scale(.6);transition:all .35s var(--spring)}
.c7-hold.done{background:#FF453A;color:#fff}.c7-hold.done .c7-hold-t{opacity:0}.c7-hold.done .c7-hold-done{opacity:1;transform:none}
/* Card resize */
.c7-ghost{position:absolute;z-index:88;border-radius:22px;pointer-events:none;transition:left .32s cubic-bezier(.3,1.1,.4,1),top .32s cubic-bezier(.3,1.1,.4,1),width .32s cubic-bezier(.3,1.1,.4,1),height .32s cubic-bezier(.3,1.1,.4,1),border-radius .32s,opacity .25s}
.c7-ghost.go{left:0!important;top:0!important;width:100%!important;height:100%!important;border-radius:var(--screen-r,48px)}
.c7-ghost.out{opacity:0}
.c7-lift{transform:scale(.98)!important}
/* Toast stack */
.c7-toasts{position:absolute;left:50%;bottom:168px;width:0;z-index:96;pointer-events:none}
.c7-toast{position:absolute;bottom:0;left:0;display:flex;align-items:center;gap:10px;max-width:340px;min-height:44px;padding:0 18px 0 14px;border-radius:22px;background:rgba(44,44,46,.62);-webkit-backdrop-filter:blur(24px) saturate(180%);backdrop-filter:blur(24px) saturate(180%);box-shadow:0 10px 30px rgba(0,0,0,.4),inset 0 1px 0 rgba(255,255,255,.14),inset 0 0 0 .5px rgba(255,255,255,.16);color:#fff;font:500 14px var(--sys);white-space:nowrap;transform:translate(-50%,40px) scale(.9);opacity:0;transition:transform .45s cubic-bezier(.3,1.25,.45,1),opacity .25s}
.c7-toast.info{padding-left:18px}
.c7-toast>span{overflow:hidden;text-overflow:ellipsis}
.c7-toast.in{opacity:calc(1 - var(--k,0)*.3);transform:translate(-50%,calc(var(--k,0)*-10px)) scale(calc(1 - var(--k,0)*.06))}
.c7-toast.gone{opacity:0;transform:translate(-50%,16px) scale(.92)}
.c7-toast.err.in{animation:c7-tshake .42s .12s}
@keyframes c7-tshake{0%,100%{translate:0}20%{translate:-6px}40%{translate:5px}60%{translate:-3px}80%{translate:2px}}
.c7-tick circle,.c7-bang circle{transform-box:fill-box;transform-origin:center;animation:c7-pop .4s var(--spring)}
.c7-tick path{stroke-dasharray:14;stroke-dashoffset:14;animation:c7-draw .35s .15s ease-out forwards}
@keyframes c7-draw{to{stroke-dashoffset:0}}
#toast{display:none!important}
/* Empty State (affectui) — icon tile on soft rings, title, one line, action */
.state-box{border:0!important;background:none;padding:28px 20px!important;gap:8px!important}
.state-box .ico{position:relative;width:64px!important;height:64px!important;border-radius:20px!important;background:linear-gradient(160deg,#2C2C2E,#1C1C1E)!important;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14),0 8px 24px rgba(0,0,0,.4);margin-bottom:10px;animation:c7-rise .5s cubic-bezier(.2,.9,.25,1.15) both}
.state-box .ico::before,.state-box .ico::after{content:"";position:absolute;inset:-20px;border-radius:50%;border:1px solid rgba(255,255,255,.07);pointer-events:none}
.state-box .ico::after{inset:-42px;border-radius:50%;border-color:rgba(255,255,255,.035)}
.state-box b{animation:c7-rise .5s .06s cubic-bezier(.2,.9,.25,1) both}
.state-box p{animation:c7-rise .5s .1s cubic-bezier(.2,.9,.25,1) both}
.state-box .btn{animation:c7-rise .5s .14s cubic-bezier(.2,.9,.25,1) both;margin-top:14px!important}
@keyframes c7-rise{from{opacity:0;transform:translateY(8px)}}
/* Skeleton loader and reveal (transitions.dev) */
.sk{background:#1A1A1C!important;position:relative;overflow:hidden;animation:none!important}
.sk::after{content:"";position:absolute;inset:0;transform:translateX(-100%);background:linear-gradient(90deg,transparent,rgba(255,255,255,.07) 50%,transparent);animation:c7-shim 1.3s ease-in-out infinite}
@keyframes c7-shim{to{transform:translateX(100%)}}
.c7-reveal>*{animation:c7-rev .5s cubic-bezier(.2,.9,.25,1) both}
.c7-reveal>*:nth-child(2){animation-delay:.04s}.c7-reveal>*:nth-child(3){animation-delay:.08s}.c7-reveal>*:nth-child(4){animation-delay:.12s}.c7-reveal>*:nth-child(n+5){animation-delay:.16s}
@keyframes c7-rev{from{opacity:0;filter:blur(6px);transform:translateY(6px)}}
/* Modal open (transitions.dev) */
.c7-pop{animation:c7-popin .42s cubic-bezier(.3,1.2,.45,1) both}
@keyframes c7-popin{from{opacity:0;transform:scale(.94);filter:blur(8px)}}
@media (prefers-reduced-motion:reduce){.c7-roll .c7-dg>span,.c7-ticks i,.c7-arc,.c7-qr circle,.c7-meter span,.c7-pop,.c7-reveal>*,.state-box *,.c7-toast,.c7-tb{animation:none!important;transition:none!important}}
.phone.reduce-motion .c7-qr circle,.phone.reduce-motion .c7-ticks i,.phone.reduce-motion .c7-pop,.phone.reduce-motion .c7-reveal>*{animation:none!important}
`;
  if (typeof document !== 'undefined' && !document.getElementById('c7-kit')) {
    const st = document.createElement('style'); st.id = 'c7-kit'; st.textContent = css; document.head.appendChild(st);
  }
})(window.Proto);
