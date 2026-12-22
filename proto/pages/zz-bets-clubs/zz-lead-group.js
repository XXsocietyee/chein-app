/* lead-group (ui2-1222, spec handoff/ui2-1222/r3-phones.html #rn): 带队, the page for the person who leads a group through the evening.
   One hand, dark, many people, roads to cross: the numbers are the largest thing and one screen does one thing.
   1 roll call: three separate counts (集合 · 第 3 站 · 散场). People who checked in themselves (到场签到) are marked and can be corrected,
     the rest is tapped by hand. The missing names in one line. The button turns white only when everybody is there; ⋯ lets the
     leader go on with someone missing, with a reason (有人先走了 / 继续等).
   2 the evening: the next thing and the minutes left on top, the whole evening below; tap a line to check it off, again to undo.
   3 stop first: hold the circle 0.8 s and everybody gets 原地等我; 继续走 ends it. The phone numbers are always there (by region).
   R3 rules over the drawing: the page never says that a message was read or that help is coming; "11 个人看到了" and
   "大家都安全到家" from the drawing are left out. Calls only show which number would open in the phone app (a reviewer must not dial 110).
   Names are samples. Offline: counts and checks stay on the device and are sent later, once and in order. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const X = P.bcc || {};
  const RM = () => !!document.querySelector('#phone.reduce-motion, .phone.reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
  const hap = (n) => { if (P.haptic) P.haptic(n); };

  /* ---------- sample evening ---------- */
  const NAMES = ['林然', '乔乔', '周也', '小满', '阿宁', '老陈', '一一', '木子', '可可', '大山', '思远', '云朵'];
  const SELF = [0, 1, 4, 5, 6, 7, 8, 9]; // checked in themselves before the start (到场签到); only the first count uses it
  const COUNTS = [{ t: '集合', go: '都到了，出发' }, { t: '第 3 站', go: '都在，继续走' }, { t: '散场', go: '都走了，结束' }];
  const PLAN = [
    { at: '19:00', b: '集合点名', s: '外白渡桥南侧', count: 0 },
    { at: '19:20', b: '讲安全', s: '跟紧，过马路一起走' },
    { at: '19:30', b: '出发', s: '12 人，周屿走最后' },
    { at: '20:10', b: '第 3 站', s: '街角酒馆，先进店再点名', count: 1 },
    { at: '21:10', b: '散场点名', s: '地铁口，看着大家进站', count: 2 },
  ];
  const DUTY = '周屿';

  /* ---------- rules (the native page has the same rules with unit tests) ---------- */
  const mins = (hhmm) => { const [h, m] = hhmm.split(':').map(Number); return h * 60 + m; };
  const hhmm = (m) => `${String(Math.floor(m / 60) % 24).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
  // minutes from now until a clock time; a time up to 12 hours behind counts as now (0), so 23:50 → 00:10 is 20 minutes
  const left = (now, at) => { const d = (mins(at) - now + 1440) % 1440; return d > 720 ? 0 : d; };
  // emergency numbers by region: one small table, never guessed. Unknown region: 112 only where it is valid, else only the duty phone.
  const EMERGENCY = {
    CN: [['120', '急救'], ['110', '报警']],
    US: [['911', '急救 · 报警']],
    HK: [['999', '急救 · 报警']], MO: [['999', '急救 · 报警']], TW: [['119', '急救'], ['110', '报警']],
    JP: [['119', '急救'], ['110', '报警']], KR: [['119', '急救'], ['112', '报警']], GB: [['999', '急救 · 报警']],
  };
  const EU112 = ['AT', 'BE', 'BG', 'CH', 'CY', 'CZ', 'DE', 'DK', 'EE', 'ES', 'FI', 'FR', 'GR', 'HR', 'HU', 'IE', 'IS', 'IT', 'LI', 'LT', 'LU', 'LV', 'MT', 'NL', 'NO', 'PL', 'PT', 'RO', 'SE', 'SI', 'SK'];
  const numbers = (region) => EMERGENCY[region] || (EU112.includes(region) ? [['112', '急救 · 报警']] : []);
  // the event's region (the review panel's region switch stands in for it), never the phone's own setting
  const eventRegion = () => ((X.region && X.region()) || 'cn').toUpperCase();

  /* ---------- one model per state (the review panel shows the canonical state; flows then change it in place) ---------- */
  function seed(state) {
    const here = [new Set(SELF.concat([10, 11])), new Set(), new Set()];
    const s = { region: eventRegion(), view: 'roll', c: 0, here, self: new Set(SELF), done: 1, now: mins('19:24'), stop: 'idle', at: '', net: true, queue: [], duty: true, sheet: null, from: 'plan', k: 0 };
    const all = () => new Set(NAMES.keys());
    switch (state) {
      case 'all-here': here[0] = all(); break;
      case 'last-count': s.c = 2; here[0] = all(); here[1] = all(); here[2] = all(); s.done = 4; s.now = mins('21:12'); break;
      case 'plan': s.view = 'plan'; here[0] = all(); s.done = 2; break;
      case 'plan-done': s.view = 'plan'; here[0] = all(); here[1] = all(); here[2] = all(); s.done = PLAN.length; s.now = mins('21:20'); break;
      case 'before-start': s.view = 'plan'; s.done = 0; s.now = mins('18:40'); here[0] = new Set(SELF); break;
      case 'stop': s.view = 'stop'; here[0] = all(); s.done = 2; break;
      case 'holding': s.view = 'stop'; s.stop = 'hold'; s.k = 0.55; here[0] = all(); s.done = 2; break;
      case 'stopped': s.view = 'stop'; s.stop = 'on'; s.at = '19:52'; here[0] = all(); s.done = 3; s.now = mins('19:52'); break;
      case 'stop-failed': s.view = 'stop'; s.stop = 'fail'; s.net = false; here[0] = all(); s.done = 3; s.now = mins('19:52'); break;
      case 'no-duty-phone': s.view = 'stop'; s.duty = false; here[0] = all(); s.done = 2; break;
      case 'no-region': s.view = 'stop'; s.region = null; here[0] = all(); s.done = 2; break;
      case 'offline': s.net = false; here[0].delete(11); s.queue = [{ c: 0, i: 10 }]; break;
      default: break;
    }
    return s;
  }
  const missing = (s, c) => NAMES.map((_, i) => i).filter((i) => !s.here[c].has(i));
  const missLine = (m) => (m.length === NAMES.length ? '一个个点' : m.length ? `没到：${m.slice(0, 3).map((i) => NAMES[i]).join('、')}${m.length > 3 ? ` 等 ${m.length} 人` : ''}` : '人齐了');
  // the roll call the 点名 button opens: the next step that has a count, else the last count
  const nextCount = (s) => { const p = PLAN.slice(s.done).find((x) => x.count != null); return p ? p.count : 2; };

  /* ---------- icons ---------- */
  const PATHS = {
    back: 'M15 5l-7 7 7 7', x: 'M6 6l12 12M18 6L6 18', check: 'M5 12.5l4.5 4.5L19 7',
    tel: 'M6.5 4h3l1.5 4-2 1.5a11 11 0 005.5 5.5l1.5-2 4 1.5v3a1.5 1.5 0 01-1.6 1.5A15 15 0 015 5.6 1.5 1.5 0 016.5 4z',
    off: 'M3 3l18 18M8.5 16.5a5 5 0 017 0M5 12.5a10 10 0 015-2.7M19 12.5a10 10 0 00-3-2.1M2 8.8a15 15 0 015.5-3.2M22 8.8A15 15 0 0012 5c-.6 0-1.2 0-1.8.1M12 20h.01',
  };
  const ic = (n) => n === 'dots'
    ? '<svg class="lg-i" viewBox="0 0 24 24" aria-hidden="true"><path d="M5.5 12h.01M12 12h.01M18.5 12h.01" stroke-width="3"/></svg>'
    : `<svg class="lg-i" viewBox="0 0 24 24" aria-hidden="true"><path d="${PATHS[n]}"/></svg>`;

  /* ---------- pieces ---------- */
  const pill = (s) => (s.net ? '' : `<button type="button" class="lg-pill" data-lg="net">${ic('off')}<span>没网${s.queue.length ? ` · ${s.queue.length} 项待发` : ''}</span></button>`);
  const seg = (s) => `<div class="lg-sgm" role="group" aria-label="哪一次点名"><i aria-hidden="true"></i>${COUNTS.map((x, i) => `<button type="button" data-c="${i}" class="${i === s.c ? 'on' : ''}" aria-pressed="${i === s.c}">${x.t}</button>`).join('')}</div>`;
  const faces = (s) => NAMES.map((n, i) => {
    const on = s.here[s.c].has(i); const self = s.c === 0 && s.self.has(i);
    return `<button type="button" data-i="${i}" class="${self ? 'self' : ''}" aria-pressed="${on}" aria-label="${esc(n)}，${on ? '到了' : '没到'}${self ? '，自己签到过' : ''}"><i>${esc(n[0])}</i>${esc(n)}</button>`;
  }).join('');
  const goBtn = (s) => { const m = missing(s, s.c); return m.length ? `<button type="button" class="lg-wb off" data-lg="go" aria-disabled="true">还差 ${m.length} 个人</button>` : `<button type="button" class="lg-wb" data-lg="go">${COUNTS[s.c].go}</button>`; };
  const roll = (s) => {
    const m = missing(s, s.c);
    return `<div class="lg-roll">
      <div class="lg-hd"><button type="button" class="lg-xb" data-lg="to-plan" aria-label="返回">${ic('back')}</button>${seg(s)}<button type="button" class="lg-xb" data-lg="menu" aria-label="更多">${ic('dots')}</button></div>
      ${pill(s)}
      <div class="lg-cnt" aria-live="polite" aria-label="${COUNTS[s.c].t}，到了 ${NAMES.length - m.length} 个，一共 ${NAMES.length} 个"><span class="n" aria-hidden="true">${NAMES.length - m.length}</span><span class="o" aria-hidden="true">/ ${NAMES.length}</span></div>
      <div class="lg-miss">${esc(missLine(m))}</div>
      <div class="lg-fcs">${faces(s)}</div>
      <div class="lg-bt">${goBtn(s)}</div></div>`;
  };
  const nxt = (s) => {
    if (s.done >= PLAN.length) return '<div class="lg-big3">结束了</div><p>今晚的安排都走完了</p>';
    const p = PLAN[s.done]; const l = left(s.now, p.at);
    return `<div class="lg-big3">${l ? `${l}<small>分钟后</small>` : '现在'}</div><p>${esc(p.b)}</p>`;
  };
  const rail = (s) => PLAN.map((p, i) => `<button type="button" data-p="${i}" class="${i < s.done ? 'd' : i === s.done ? 'c' : ''}"${i === s.done ? ' aria-current="step"' : ''} aria-pressed="${i < s.done}" aria-label="${p.at} ${esc(p.b)}，${esc(p.s)}，${i < s.done ? '做完了' : '没做'}"><time>${p.at}</time><i></i><span><b>${esc(p.b)}</b><small>${esc(p.s)}</small></span></button>`).join('');
  const plan = (s) => `<div class="lg-plan"><div class="lg-scroll">
      <div class="lg-hd"><button type="button" class="lg-xb" data-back aria-label="返回">${ic('back')}</button></div>
      ${pill(s)}<div class="lg-nxt" aria-live="polite">${nxt(s)}</div><div class="lg-rail" role="list" aria-label="今晚的安排">${rail(s)}</div></div>
      <div class="lg-dock2"><button type="button" class="lg-wb g" data-lg="to-stop">${s.stop === 'on' ? '大家在等' : '先停下'}</button><button type="button" class="lg-wb" data-lg="to-roll">点名</button></div></div>`;
  const calls = (s) => {
    const rows = numbers(s.region || '').map(([n, w]) => `<button type="button" class="lg-row" data-tel="${n}" aria-label="打 ${n}，${w}">${ic('tel')}${n}<em>${w}</em></button>`);
    if (!rows.length) rows.push('<div class="lg-row lg-nd lg-local">拨当地的急救电话</div>');
    rows.push(s.duty ? `<button type="button" class="lg-row" data-tel="duty" aria-label="打给${DUTY}，俱乐部值班">${ic('tel')}${DUTY}<em>俱乐部值班</em></button>` : '<div class="lg-row lg-nd">没有值班电话<em>俱乐部没留</em></div>');
    return `<div class="lg-cl3">${rows.join('')}</div>`;
  };
  const ring = (s) => {
    const T = { idle: ['按住', '全队停下'], hold: ['按住', '松开就取消'], on: ['停下了', s.at], fail: ['没发出去', '再按住一次'] }[s.stop];
    return `<button type="button" class="lg-rg" data-lg="ring" aria-label="按住 0.8 秒，全队停下"><svg class="o" viewBox="0 0 216 216" aria-hidden="true"><circle cx="108" cy="108" r="104" stroke="#3a3a3c"/><circle class="p" cx="108" cy="108" r="104" stroke="#fff" stroke-dasharray="654" stroke-dashoffset="${654 * (1 - (s.stop === 'hold' ? s.k : s.stop === 'on' ? 1 : 0))}" stroke-linecap="round"/></svg><b>${T[0]}</b><small>${esc(T[1])}</small></button>`;
  };
  const msg = (s) => ({
    idle: `${NAMES.length} 个人都会收到「原地等我」`, hold: `${NAMES.length} 个人都会收到「原地等我」`,
    on: `「原地等我」已发给 ${NAMES.length} 个人`, fail: '没网，消息没发出去<br>先大声喊大家停下',
  }[s.stop]);
  const stop = (s) => `<div class="lg-stp${s.stop === 'on' ? ' on' : ''}">
      <div class="lg-hd"><button type="button" class="lg-xb" data-lg="close-stop" aria-label="关闭">${ic('x')}</button></div>
      ${ring(s)}<button type="button" class="lg-sr" data-lg="ask-stop">全队停下，需要确认</button>
      <div class="lg-ms" aria-live="assertive">${msg(s)}</div>
      <div class="lg-go2">${s.stop === 'on' ? '<button type="button" class="lg-kb" data-lg="resume">继续走</button>' : s.stop === 'fail' ? '<button type="button" class="lg-wb" data-lg="retry">再发一次</button>' : ''}</div>
      ${calls(s)}</div>`;
  const sheetBody = (s) => {
    if (s.sheet === 'menu') {
      const m = missing(s, s.c);
      return `<h4 id="lg-sh-t">${COUNTS[s.c].t}</h4>${m.length ? `<p class="lg-p">还差 ${m.length} 个人：${esc(m.map((i) => NAMES[i]).join('、'))}</p>
        <button type="button" class="lg-wb" data-lg="left-early">有人先走了</button><button type="button" class="lg-wb g" data-lg="shut">继续等</button>`
        : '<p class="lg-p">人齐了。</p><button type="button" class="lg-wb g" data-lg="shut">知道了</button>'}
        <button type="button" class="lg-tx" data-lg="recount">重新点这一次</button>`;
    }
    if (s.sheet === 'recount') return `<h4 id="lg-sh-t">重新点这一次？</h4><p class="lg-p">已点的 ${s.here[s.c].size} 个人会清空。</p><button type="button" class="lg-wb" data-lg="recount-yes">重新点</button><button type="button" class="lg-wb g" data-lg="shut">取消</button>`;
    if (s.sheet === 'confirm') return `<h4 id="lg-sh-t">让全队停下？</h4><p class="lg-p">${NAMES.length} 个人都会收到「原地等我」。</p><button type="button" class="lg-wb" data-lg="send-stop">全队停下</button><button type="button" class="lg-wb g" data-lg="shut">取消</button>`;
    return '';
  };
  const sheet = (s) => `<button type="button" class="lg-dim${s.sheet ? ' on' : ''}" data-lg="shut" aria-label="关闭" tabindex="-1"></button>
    <div class="lg-shx${s.sheet ? ' on' : ''}" role="dialog" aria-modal="true" aria-labelledby="lg-sh-t"${s.sheet ? '' : ' aria-hidden="true"'}>${sheetBody(s)}</div>`;
  const view = (s) => (s.view === 'roll' ? roll(s) : s.view === 'plan' ? plan(s) : stop(s));

  const plain = (inner) => `<div class="lg-hd"><button type="button" class="lg-xb" data-back aria-label="返回">${ic('back')}</button></div><div class="lg-plain">${inner}</div>`;
  function html(state) {
    if (state === 'loading') {
      return `<div class="lg-hd"><button type="button" class="lg-xb" data-back aria-label="返回">${ic('back')}</button><span class="lg-sk lg-sks"></span></div>
        <div aria-busy="true" aria-label="正在加载"><span class="lg-sk lg-skn"></span><span class="lg-sk lg-skl"></span><div class="lg-fcs">${'<span><span class="lg-sk lg-ska"></span></span>'.repeat(12)}</div></div>`;
    }
    if (state === 'error') return plain('<b>没加载出来</b><small>名单和安排都还在服务器上</small><button type="button" class="lg-wb" data-lg="reload">重试</button>');
    if (state === 'no-permission') return plain('<b>只有带队的人能用</b><small>请主理人把你设为带队</small><button type="button" class="lg-wb" data-back>返回</button>');
    if (state === 'signed-out') return plain('<b>登录后才能带队</b><small>名单只给带队的人看</small><button type="button" class="lg-wb" data-push="login">登录</button>');
    if (state === 'not-open') return plain('<b>带队还没开放</b><small>这个功能还在准备</small><button type="button" class="lg-wb" data-back>返回</button>');
    const s = seed(state);
    return `<div class="lg-v">${view(s)}</div>${sheet(s)}`;
  }

  P.page({
    id: 'lead-group', title: '带队', area: '俱乐部 · 聚会（新）', route: null, parent: 'club-event-ops',
    nav: false, large: false, dockHide: true,
    states: ['normal', 'all-here', 'last-count', 'plan', 'plan-done', 'before-start', 'stop', 'holding', 'stopped', 'stop-failed', 'no-duty-phone', 'no-region', 'offline', 'no-permission', 'signed-out', 'loading', 'error', 'not-open'],
    render: ({ state }) => `<div class="lead-group" tabindex="-1">${html(state)}</div>`,
    bind: (screen, ctx) => {
      const root = screen.querySelector('.lead-group'); if (!root) return;
      const tb = document.getElementById('tabbar'); if (tb) requestAnimationFrame(() => { if (root.isConnected) tb.classList.add('hide'); });
      const $ = (q) => root.querySelector(q);
      if (ctx.state === 'error') {
        root.addEventListener('click', (e) => { const b = e.target.closest('[data-lg="reload"]'); if (!b) return; b.textContent = '正在加载'; b.disabled = true; setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 700); });
        return;
      }
      if (['loading', 'no-permission', 'signed-out', 'not-open'].includes(ctx.state)) return;
      const s = seed(ctx.state);
      let last = NAMES.length - missing(s, s.c).length;

      /* changes go out once and in order; without network they wait on the device */
      const send = (item) => { if (!s.net) { s.queue.push(item); return false; } return true; };
      const paint = (focus) => {
        $('.lg-v').innerHTML = view(s);
        if (s.view === 'roll') placeSeg(false);
        if (s.view === 'stop') bindHold();
        if (focus) { const f = $(focus); if (f) f.focus({ preventScroll: true }); }
      };
      const paintRoll = (anim) => {
        if (s.view !== 'roll') return;
        const m = missing(s, s.c); const k = NAMES.length - m.length; const n = $('.lg-cnt .n');
        if (k !== last) { n.textContent = k; if (anim && !RM()) n.animate([{ transform: `translateY(${k > last ? 46 : -46}px)`, opacity: 0 }, { transform: 'none', opacity: 1 }], { duration: 260, easing: 'cubic-bezier(.2,.9,.25,1.1)' }); }
        last = k;
        $('.lg-cnt').setAttribute('aria-label', `${COUNTS[s.c].t}，到了 ${k} 个，一共 ${NAMES.length} 个`);
        $('.lg-miss').textContent = missLine(m);
        $('.lg-fcs').innerHTML = faces(s);
        $('.lg-bt').innerHTML = goBtn(s);
        const p = $('.lg-pill'); if (p) p.outerHTML = pill(s); else if (!s.net) $('.lg-hd').insertAdjacentHTML('afterend', pill(s));
      };
      const placeSeg = (animate) => {
        const g = $('.lg-sgm'); if (!g) return; const i = g.querySelector('i'); const b = g.querySelector('button.on');
        if (!animate || RM()) i.style.transition = 'none';
        i.style.width = b.offsetWidth + 'px'; i.style.transform = `translateX(${b.offsetLeft}px)`;
        if (!animate || RM()) { void i.offsetWidth; i.style.transition = ''; }
      };
      const openSheet = (k) => { s.sheet = k; root.querySelector('.lg-dim').classList.add('on'); const sh = $('.lg-shx'); sh.innerHTML = sheetBody(s); sh.classList.add('on'); sh.removeAttribute('aria-hidden'); setTimeout(() => { const b = sh.querySelector('button'); if (b) b.focus({ preventScroll: true }); }, 60); };
      const shut = () => { s.sheet = null; root.querySelector('.lg-dim').classList.remove('on'); const sh = $('.lg-shx'); sh.classList.remove('on'); sh.setAttribute('aria-hidden', 'true'); };

      /* a count is finished: record it, check the step off the evening, go back to the evening */
      const finish = (why) => {
        const c = s.c; const n = NAMES.length - missing(s, c).length;
        const sent = send({ c, count: n, why });
        const i = PLAN.findIndex((p) => p.count === c); if (i >= s.done) s.done = i + 1;
        hap('success'); s.view = 'plan'; paint('.lg-nxt');
        P.toast(`${COUNTS[c].t}：${n} / ${NAMES.length}${why ? ' · 有人先走了' : ''}${sent ? '' : ' · 联网后发'}`);
      };

      /* ---------- the hold (0.8 s), keyboard too; Reduce Motion and screen readers confirm instead ---------- */
      const sendStop = () => {
        if (!s.net) { s.stop = 'fail'; hap('error'); paint(); return; }
        const d = new Date(); s.stop = 'on'; s.at = hhmm(d.getHours() * 60 + d.getMinutes()); hap('heavy'); paint();
      };
      let raf = 0;
      const bindHold = () => {
        const b = $('.lg-rg'); if (!b) return; const p = b.querySelector('.p'); const sm = b.querySelector('small');
        let t0 = 0, on = false, held = false;
        const D = 800;
        const run = (t) => { const k = Math.min(1, (t - t0) / D); p.style.strokeDashoffset = 654 * (1 - k); if (k < 1) raf = requestAnimationFrame(run); else { on = false; held = true; sendStop(); } };
        const down = () => { if (on || s.stop === 'on') return; if (RM()) return; on = true; sm.textContent = '松开就取消'; t0 = performance.now(); raf = requestAnimationFrame(run); };
        const up = () => { if (!on) return; on = false; cancelAnimationFrame(raf); p.style.strokeDashoffset = 654; sm.textContent = s.stop === 'fail' ? '再按住一次' : '全队停下'; };
        b.addEventListener('pointerdown', down);
        ['pointerup', 'pointerleave', 'pointercancel'].forEach((n) => b.addEventListener(n, up));
        b.addEventListener('keydown', (e) => { if ((e.key === ' ' || e.key === 'Enter') && !e.repeat) { e.preventDefault(); down(); } });
        b.addEventListener('keyup', up);
        b.addEventListener('contextmenu', (e) => e.preventDefault());
        b.addEventListener('click', (e) => { e.stopPropagation(); if (held) { held = false; return; } if (RM() && s.stop !== 'on') openSheet('confirm'); });
      };

      root.addEventListener('click', (e) => {
        const face = e.target.closest('.lg-fcs button');
        if (face) { const i = +face.dataset.i; const h = s.here[s.c]; if (h.has(i)) h.delete(i); else h.add(i); send({ c: s.c, i, here: h.has(i) }); hap('selection'); paintRoll(true); const f = root.querySelector(`.lg-fcs [data-i="${i}"]`); if (f) f.focus({ preventScroll: true }); return; }
        const sg = e.target.closest('.lg-sgm button');
        if (sg) { s.c = +sg.dataset.c; root.querySelectorAll('.lg-sgm button').forEach((x) => { const on = x === sg; x.classList.toggle('on', on); x.setAttribute('aria-pressed', String(on)); }); placeSeg(true); paintRoll(true); return; }
        const row = e.target.closest('.lg-rail button');
        if (row) { const i = +row.dataset.p; s.done = i < s.done ? i : i + 1; send({ step: i, done: i < s.done }); hap('selection'); $('.lg-nxt').innerHTML = nxt(s); $('.lg-rail').innerHTML = rail(s); const p = $('.lg-pill'); if (p) p.outerHTML = pill(s); const f = root.querySelector(`.lg-rail [data-p="${i}"]`); if (f) f.focus({ preventScroll: true }); return; }
        const tel = e.target.closest('[data-tel]');
        if (tel) { P.toast(tel.dataset.tel === 'duty' ? `打开电话 · ${DUTY}` : `打开电话 · ${tel.dataset.tel}`); return; }
        const a = e.target.closest('[data-lg]'); if (!a) return;
        switch (a.dataset.lg) {
          case 'to-plan': s.view = 'plan'; paint('.lg-plan .lg-xb'); break;
          case 'to-roll': s.c = nextCount(s); last = NAMES.length - missing(s, s.c).length; s.view = 'roll'; paint('.lg-roll .lg-xb'); break;
          case 'to-stop': s.from = s.view; s.view = 'stop'; if (s.stop !== 'on') s.stop = 'idle'; paint('.lg-rg'); break;
          case 'close-stop': s.view = s.from === 'roll' ? 'roll' : 'plan'; paint(); break;
          case 'go': if (missing(s, s.c).length) { P.toast(`还差 ${missing(s, s.c).length} 个人`); break; } finish(''); break;
          case 'menu': openSheet('menu'); break;
          case 'left-early': shut(); finish('left'); break;
          case 'recount': if (s.here[s.c].size) { openSheet('recount'); break; } shut(); s.here[s.c] = new Set(s.c === 0 ? s.self : []); send({ c: s.c, reset: true }); paintRoll(true); break;
          case 'recount-yes': shut(); s.here[s.c] = new Set(s.c === 0 ? s.self : []); send({ c: s.c, reset: true }); paintRoll(true); break;
          case 'shut': shut(); break;
          case 'ask-stop': if (s.stop !== 'on') openSheet('confirm'); break;
          case 'send-stop': shut(); sendStop(); break;
          case 'retry': sendStop(); break;
          case 'resume': s.stop = 'idle'; send({ resume: true }); paint('.lg-rg'); P.toast('已发「继续走」'); break;
          case 'net': {
            s.net = true; const n = s.queue.length; s.queue = [];
            if (s.view === 'roll') paintRoll(false); else paint();
            P.toast(n ? `连上了 · ${n} 项已按顺序发出` : '连上了'); break;
          }
          default: break;
        }
      });
      root.addEventListener('keydown', (e) => { if (e.key === 'Escape' && s.sheet) shut(); });
      if (s.view === 'roll') requestAnimationFrame(() => placeSeg(false));
      if (s.view === 'stop') bindHold();
    },
  });

  /* review panel names for the states this page adds */
  P.stateNames = P.stateNames || {};
  Object.entries({ 'all-here': '人齐了', 'last-count': '最后一次点名', plan: '今晚的安排', 'plan-done': '都做完了', 'before-start': '还没开始', stop: '先停下 · 准备', holding: '按住中', stopped: '已停下', 'stop-failed': '停下没发出去', 'no-duty-phone': '没有值班电话', 'no-region': '活动没有地区', offline: '没网', 'not-open': '还没开放' })
    .forEach(([k, v]) => { if (!P.stateNames[k]) P.stateNames[k] = v; });
  P.lgRules = { left, numbers, missLine }; // read by nothing else; lets a reviewer try the rules in the console

  /* ---------- styles (ported from the spec, every rule under .lead-group) ---------- */
  const st = document.createElement('style');
  st.textContent = `
.lead-group{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;overflow:clip;outline:0}
.lead-group button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.lead-group button:active{transform:scale(.97)}
.lead-group :focus-visible{outline:2px solid #fff;outline-offset:2px}
.lead-group .lg-i{width:19px;height:19px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.lead-group .lg-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap;border:0;padding:0}
.lead-group .lg-v,.lead-group .lg-roll,.lead-group .lg-plan,.lead-group .lg-stp{position:absolute;inset:0}
.lead-group .lg-hd{padding:54px 14px 0;display:flex;justify-content:space-between;align-items:center;gap:8px;position:relative;z-index:5}
.lead-group .lg-xb{width:38px;height:38px;border-radius:50%;background:rgba(30,30,32,.62);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;flex:0 0 auto;padding:0}
.lead-group .lg-wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.lead-group .lg-wb.off{background:#2c2c2e;color:#a1a1a6}
.lead-group .lg-wb.g{background:#2c2c2e;color:#fff}
.lead-group .lg-kb{height:52px;border-radius:26px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;border:0;width:100%;cursor:pointer}
.lead-group .lg-tx{display:block;width:100%;height:44px;border:0;background:none;color:#a1a1a6;font-size:15px;cursor:pointer;margin-top:4px}
.lead-group .lg-sgm{display:flex;background:#1c1c1e;border-radius:19px;padding:3px;height:38px;position:relative;box-sizing:border-box;margin-left:auto}
.lead-group .lg-sgm button{border:0;background:none;color:#a1a1a6;font-size:13.5px;font-weight:600;padding:0 13px;border-radius:16px;position:relative;z-index:1;cursor:pointer;white-space:nowrap}
.lead-group .lg-sgm button.on{color:#000}
.lead-group .lg-sgm button:active{transform:none}
.lead-group .lg-sgm i{position:absolute;top:3px;bottom:3px;left:0;border-radius:16px;background:#fff;box-shadow:0 1px 3px rgba(0,0,0,.12);transition:transform .34s cubic-bezier(.2,.9,.25,1.08),width .34s cubic-bezier(.2,.9,.25,1.08)}
.lead-group .lg-pill{display:flex;align-items:center;gap:6px;margin:12px auto 0;height:32px;padding:0 14px;border:0;border-radius:16px;background:#1c1c1e;color:#d0d0d4;font-size:13.5px;cursor:pointer}
.lead-group .lg-pill .lg-i{width:16px;height:16px}
.lead-group .lg-cnt{display:flex;align-items:baseline;justify-content:center;font-variant-numeric:tabular-nums;font-weight:800;letter-spacing:-.05em;margin-top:18px;height:132px;overflow:hidden}
.lead-group .lg-cnt .n{font-size:136px;line-height:132px;display:inline-block}
.lead-group .lg-cnt .o{font-size:40px;color:#8e8e93;letter-spacing:-.02em;margin-left:8px}
.lead-group .lg-miss{text-align:center;font-size:16px;color:#d0d0d4;min-height:24px;margin:2px 18px 0;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.lead-group .lg-fcs{display:grid;grid-template-columns:repeat(4,1fr);gap:14px 0;margin:20px 12px 0;text-align:center}
.lead-group .lg-fcs button{border:0;background:none;color:#fff;font-size:13px;cursor:pointer;padding:0;position:relative}
.lead-group .lg-fcs button i{font-style:normal;width:58px;height:58px;border-radius:50%;margin:0 auto 5px;display:flex;align-items:center;justify-content:center;font-size:20px;font-weight:600;background:#fff;color:#000;position:relative;transition:transform .3s cubic-bezier(.2,.9,.25,1.3),background-color .2s,color .2s,box-shadow .2s}
.lead-group .lg-fcs button.self i:after{content:"";position:absolute;right:-2px;bottom:-2px;width:18px;height:18px;border-radius:50%;background:#fff url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 24 24'%3E%3Cpath d='M5 12.5l4.5 4.5L19 7' fill='none' stroke='%23000' stroke-width='3' stroke-linecap='round' stroke-linejoin='round'/%3E%3C/svg%3E") center/12px no-repeat;box-shadow:0 0 0 2.5px #000,inset 0 0 0 1.5px #000}
.lead-group .lg-fcs button[aria-pressed=false]{color:#8e8e93}
.lead-group .lg-fcs button[aria-pressed=false] i{background-color:transparent;color:#8e8e93;box-shadow:inset 0 0 0 1.5px #48484a;transform:scale(.88)}
.lead-group .lg-fcs button[aria-pressed=false] i:after{display:none}
.lead-group .lg-bt{position:absolute;left:14px;right:14px;bottom:24px;z-index:6}
.lead-group .lg-scroll{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none;padding-bottom:130px;box-sizing:border-box}
.lead-group .lg-scroll::-webkit-scrollbar{display:none}
.lead-group .lg-plan .lg-hd{justify-content:flex-start}
.lead-group .lg-nxt{padding:16px 18px 0}
.lead-group .lg-big3{font-size:62px;font-weight:800;letter-spacing:-.04em;line-height:1.02;font-variant-numeric:tabular-nums}
.lead-group .lg-big3 small{font-size:24px;letter-spacing:-.01em;margin-left:5px}
.lead-group .lg-nxt p{font-size:18px;color:#d0d0d4;margin:4px 0 0}
.lead-group .lg-rail{margin:20px 14px 0;position:relative}
.lead-group .lg-rail:before{content:"";position:absolute;left:70px;top:22px;bottom:30px;width:2px;background:#2c2c2e}
.lead-group .lg-rail button{display:grid;grid-template-columns:48px 14px 1fr;gap:16px;align-items:center;width:100%;min-height:60px;border:0;background:none;color:#fff;text-align:left;padding:0;cursor:pointer;position:relative}
.lead-group .lg-rail time{font-size:15px;font-variant-numeric:tabular-nums;color:#d0d0d4}
.lead-group .lg-rail i{width:14px;height:14px;border-radius:50%;background:#000;box-shadow:inset 0 0 0 2px #8e8e93,0 0 0 4px #000;transition:background .2s}
.lead-group .lg-rail button.d i{background:#fff;box-shadow:0 0 0 4px #000}
.lead-group .lg-rail button.d,.lead-group .lg-rail button.d time{color:#8e8e93}
.lead-group .lg-rail button.c i{background:#fff;box-shadow:0 0 0 4px #000,0 0 0 7px #fff}
.lead-group .lg-rail button.c b{font-size:19px;font-weight:700}
.lead-group .lg-rail b{display:block;font-size:16.5px;font-weight:600}
.lead-group .lg-rail small{font-size:13px;color:#a1a1a6}
.lead-group .lg-dock2{position:absolute;left:0;right:0;bottom:0;padding:44px 14px 24px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 46%);display:grid;grid-template-columns:1fr 1fr;gap:8px;z-index:6}
.lead-group .lg-stp{transition:background .35s,color .35s;background:#000;color:#fff}
.lead-group .lg-stp.on{background:#fff;color:#000}
.lead-group .lg-stp.on .lg-xb{background:rgba(0,0,0,.08);color:#000}
.lead-group .lg-rg{position:relative;width:216px;height:216px;margin:54px auto 0;border:0;border-radius:50%;background:#1c1c1e;color:#fff;cursor:pointer;touch-action:none;user-select:none;-webkit-user-select:none;display:block;transition:transform .25s,background .3s,color .3s;padding:0}
.lead-group .lg-rg:active{transform:scale(.96)}
.lead-group .lg-rg svg.o{position:absolute;inset:0;width:216px;height:216px;transform:rotate(-90deg)}
.lead-group .lg-rg svg.o circle{fill:none;stroke-width:8}
.lead-group .lg-rg b{font-size:30px;font-weight:800;letter-spacing:-.02em;display:block}
.lead-group .lg-rg small{font-size:14px;color:#a1a1a6;font-variant-numeric:tabular-nums}
.lead-group .lg-stp.on .lg-rg{background:#111;color:#fff}
.lead-group .lg-ms{text-align:center;min-height:50px;margin:22px 18px 0;font-size:16.5px;line-height:1.5;color:#d0d0d4}
.lead-group .lg-stp.on .lg-ms{color:#111}
.lead-group .lg-cl3{position:absolute;left:14px;right:14px;bottom:24px;border-radius:26px;background:#1c1c1e;padding:0 16px;transition:background .3s}
.lead-group .lg-cl3 .lg-row{display:flex;align-items:center;gap:13px;width:100%;height:58px;border:0;background:none;color:inherit;font-size:16.5px;font-weight:600;padding:0;cursor:pointer;text-align:left;box-sizing:border-box}
.lead-group .lg-cl3 .lg-nd{color:#8e8e93;cursor:default;font-weight:400}
.lead-group .lg-cl3 .lg-row+.lg-row{border-top:1px solid #2c2c2e}
.lead-group .lg-cl3 em{margin-left:auto;font-style:normal;font-weight:400;font-size:14.5px;color:#a1a1a6}
.lead-group .lg-stp.on .lg-cl3{background:#f0f0f0}
.lead-group .lg-stp.on .lg-cl3 .lg-row+.lg-row{border-color:#dcdcdc}
.lead-group .lg-stp.on .lg-cl3 em{color:#6b6b6b}
.lead-group .lg-cl3 .lg-nd.lg-local{color:#d0d0d4}
.lead-group .lg-stp.on .lg-cl3 .lg-nd.lg-local{color:#3a3a3c}
.lead-group .lg-go2{position:absolute;left:14px;right:14px;bottom:216px}
.lead-group .lg-go2:empty{display:none}
.lead-group .lg-dim{position:absolute;inset:0;border:0;padding:0;background:rgba(0,0,0,.5);opacity:0;pointer-events:none;transition:opacity .3s;z-index:20;cursor:default}
.lead-group .lg-dim.on{opacity:1;pointer-events:auto}
.lead-group .lg-dim:active{transform:none}
.lead-group .lg-shx{position:absolute;left:8px;right:8px;bottom:8px;z-index:21;background:#1c1c1e;color:#fff;border-radius:32px;padding:22px 18px 14px;transform:translateY(calc(100% + 16px));visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1.05),visibility 0s .42s}
.lead-group .lg-shx.on{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1.05),visibility 0s}
.lead-group .lg-shx h4{margin:0;font-size:20px;font-weight:700}
.lead-group .lg-shx .lg-wb+.lg-wb{margin-top:8px}
.lead-group .lg-p{color:#b0b0b5;font-size:15px;line-height:1.5;margin:8px 0 16px}
.lead-group .lg-plain{position:absolute;left:24px;right:24px;top:50%;transform:translateY(-50%);display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px}
.lead-group .lg-plain b{font-size:22px;font-weight:700}
.lead-group .lg-plain small{color:#a1a1a6;font-size:14.5px;margin-bottom:16px}
.lead-group .lg-sk{display:block;background:#1c1c1e;position:relative;overflow:hidden;border-radius:12px}
.lead-group .lg-sk:after{content:"";position:absolute;inset:0;background:linear-gradient(90deg,rgba(255,255,255,0),rgba(255,255,255,.06),rgba(255,255,255,0));transform:translateX(-100%);animation:lead-group-sh 1.3s infinite}
.lead-group .lg-sks{width:220px;height:38px;border-radius:19px}
.lead-group .lg-skn{width:200px;height:120px;margin:24px auto 0;border-radius:24px}
.lead-group .lg-skl{width:140px;height:20px;margin:12px auto 0}
.lead-group .lg-ska{width:58px;height:58px;border-radius:50%;margin:0 auto 24px}
/* stopped: the screen turns white, so the status bar turns black while this page shows it */
.phone:has(.lead-group .lg-stp.on) .status{color:#000}.phone:has(.lead-group .lg-stp.on) .status svg{filter:invert(1)}
@keyframes lead-group-sh{to{transform:translateX(100%)}}
.reduce-motion .lead-group .lg-shx,.reduce-motion .lead-group .lg-dim{transition:visibility 0s!important}
.reduce-motion .lead-group .lg-sk:after{animation:none}
.reduce-motion .lead-group .lg-sgm i,.reduce-motion .lead-group .lg-stp,.reduce-motion .lead-group .lg-fcs button i{transition:none}
@media (prefers-reduced-motion:reduce){.lead-group .lg-shx,.lead-group .lg-dim{transition:visibility 0s!important}.lead-group .lg-sk:after{animation:none}.lead-group .lg-sgm i,.lead-group .lg-stp,.lead-group .lg-fcs button i{transition:none}}
`;
  document.head.appendChild(st);
})(window.Proto);
