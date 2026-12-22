/* club-calendar (ui2-1222 round 5, spec handoff/ui2-1222/r5-phones.html #cd, brief briefs/club-calendar.md).
   The dates are the pictures: every coming event is one big day number with the event's photo inside the digits.
   Black and white until I am going; then the colour runs in from the left. Tap a number: it grows until its photo
   fills the screen (the event). The calendar button opens 加到日历 (ticked events go to the system calendar; there is
   no feed, so nothing here says 订阅). Past events follow with smaller numbers; colour only when the server says 去过.
   Replaces the older club-calendar in event.js (same page id; the old state id `subscribed` shows the normal page).
   No member route exists for 有新活动告诉我, so that row is left out.
   Photos: proto/assets (fe-night, club_apply_hero, shanghai-slice, flavor-tour); xintiandi, moneyshops and lapie are read by
   path from proto/games/world/assets/xmas/img (as meetup-album does). xm-sh-rockbund from the spec is not on this branch. */
(function (P) {
  'use strict';
  const esc = P.esc || ((s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])));
  const XM = (n) => `games/world/assets/xmas/img/${n}.jpg`;
  const CLUB = { id: 'c1', name: '外滩夜行俱乐部', img: 'assets/club_apply_hero.jpg' };
  /* sample upcoming events. r: 1 我去, 2 感兴趣, 0 nothing. time:null = 时间还没定. im:null = no photo (plain grey digits) */
  const UP0 = [
    { id: 'e1', y: 2026, mo: 12, d: 25, wd: '周五', time: '19:30', t: '外滩夜行', p: '外白渡桥北堍', im: 'assets/fe-night.jpg', pos: '34% 50%', r: 1 },
    { id: 'e2', y: 2026, mo: 12, d: 27, wd: '周日', time: '14:00', t: '苏州河胶片散步', p: '四行仓库', im: XM('sh-moneyshops'), pos: '50% 42%', r: 2 },
    { id: 'e3', y: 2027, mo: 1, d: 9, wd: '周六', time: '08:30', t: '弄堂里吃早饭', p: '建国西路', im: 'assets/shanghai-slice.jpg', pos: '50% 60%', r: 0 },
    { id: 'e4', y: 2027, mo: 1, d: 16, wd: '周六', time: null, t: '老城厢灯会', p: '豫园九曲桥', im: null, pos: '', r: 0 },
    { id: 'e5', y: 2027, mo: 1, d: 23, wd: '周六', time: '19:00', t: '北外滩夜跑', p: '北外滩滨江', im: XM('sh-lapie'), pos: '50% 50%', r: 2, cancelled: true },
  ];
  /* went: true 去过 (server says so), false not there, null unknown → grey without a word */
  const PAST = [
    { id: 'p1', mo: 12, d: 18, wd: '周五', t: '霓虹拾光', im: 'assets/club_apply_hero.jpg', pos: '50% 60%', went: true },
    { id: 'p2', mo: 12, d: 12, wd: '周六', t: '新天地夜走', im: XM('sh-xintiandi'), pos: '50% 50%', went: true },
    { id: 'p3', mo: 12, d: 5, wd: '周六', t: '第一碗汤包', im: 'assets/flavor-tour.jpg', pos: '40% 45%', went: null },
    { id: 'p4', mo: 11, d: 28, wd: '周六', t: '老仓库夜游', im: XM('sh-moneyshops'), pos: '30% 40%', went: true },
    { id: 'p5', mo: 11, d: 20, wd: '周五', t: '第一次见面', im: 'assets/fe-night.jpg', pos: '60% 50%', went: true },
  ];
  const NOW = { y: 2026, mo: 12 };
  const PATHS = {
    back: 'M15 5l-7 7 7 7', x: 'M6 6l12 12M18 6L6 18', check: 'M5 12.5l4.5 4.5L19 7',
    cal: 'M4 8.5a3 3 0 013-3h10a3 3 0 013 3V17a3 3 0 01-3 3H7a3 3 0 01-3-3zM4 10h16M8.5 3.5v4M15.5 3.5v4',
    share: 'M12 15V4M8 7.5L12 3.5l4 4M6.5 11H6a1.5 1.5 0 00-1.5 1.5V18A1.5 1.5 0 006 19.5h12a1.5 1.5 0 001.5-1.5v-5.5A1.5 1.5 0 0018 11h-.5',
    pin: 'M12 21s-6.5-5.6-6.5-11a6.5 6.5 0 0113 0c0 5.4-6.5 11-6.5 11zM12 12.3a2.3 2.3 0 100-4.6 2.3 2.3 0 000 4.6z',
  };
  const ic = (n) => `<svg class="cc-i" viewBox="0 0 24 24" aria-hidden="true"><path d="${PATHS[n]}"/></svg>`;
  const RM = () => !!document.querySelector('#phone.reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);

  /* ---------- rules (the native page has the same rules with unit tests) ---------- */
  const two = (n) => String(n).padStart(2, '0');
  // month heading; the year is added only when the same month a year later could be mistaken for this one
  const monthHead = (e) => ((e.y - NOW.y) * 12 + e.mo - NOW.mo >= 12 ? `${e.y}年${e.mo}月` : `${e.mo}月`);
  const answer = (e) => (e.cancelled ? '取消了' : e.r === 1 ? '我去' : e.r === 2 ? '感兴趣' : '');
  const going = (e) => e.r === 1 && !e.cancelled;
  const when = (e) => `${e.wd} ${e.time || '时间还没定'}`;
  const tickable = (e) => !e.cancelled && !!e.time;
  const label = (e) => [`${e.mo}月${e.d}日`, e.t, when(e), e.p, answer(e)].filter(Boolean).join('，');
  const pastLabel = (e) => [`${e.mo}月${e.d}日 ${e.wd}`, e.t, e.went === true ? '去过' : ''].filter(Boolean).join('，');

  /* ---------- drawing ---------- */
  const digits = (e) => {
    const n = two(e.d);
    if (!e.im) return `<span class="cc-num" aria-hidden="true"><span class="cc-plain">${n}</span></span>`;
    const st = `style="background-image:url(${e.im});--p:${e.pos}"`;
    return `<span class="cc-num" aria-hidden="true"><span class="cc-g" ${st}>${n}</span><span class="cc-c" ${st}>${n}</span></span>`;
  };
  const st = (e) => (e.cancelled ? '取消了' : e.r === 1 ? ic('check') + '我去' : e.r === 2 ? '感兴趣' : '');
  const day = (e, i) => `<button type="button" class="cc-day${going(e) ? ' on' : ''}${e.cancelled ? ' x' : ''}" data-e="${i}" aria-label="${esc(label(e))}">${digits(e)}
    <span class="cc-inf"><span class="cc-tx"><b>${esc(e.t)}</b><small>${esc(when(e))} · ${esc(e.p)}</small></span><em class="cc-st">${st(e)}</em></span></button>`;
  const past = (e) => `<button type="button" class="cc-pst${e.went === true ? ' on' : ''}" data-p="${e.id}" aria-label="${esc(pastLabel(e))}">
    <span class="cc-num" aria-hidden="true"><span style="background-image:url(${e.im});--p:${e.pos}">${two(e.d)}</span></span>
    <span class="cc-tx"><b>${esc(e.t)}</b><small>${e.mo}月${e.d}日 ${e.wd}${e.went === true ? ' · 去过' : ''}</small></span></button>`;
  const top = (withAdd) => `<div class="cc-hdx"></div>
    <div class="cc-top"><button type="button" class="cc-xb" data-back aria-label="返回">${ic('back')}</button>${withAdd ? `<button type="button" class="cc-xb" data-cc="add" aria-label="加到日历">${ic('cal')}</button>` : '<i></i>'}</div>
    <button type="button" class="cc-club" data-cc="club" aria-label="打开${CLUB.name}"><i style="background-image:url(${CLUB.img})"></i>${CLUB.name}</button>`;
  const list = (s) => {
    let m = '';
    const up = s.up.map((e, i) => { const h = monthHead(e); const head = h !== m ? `<h3 class="cc-mon">${m = h, h}</h3>` : ''; return head + day(e, i); }).join('');
    return `<div class="cc-dys">${up}<h3 class="cc-mon cc-pasth" data-past>过去的</h3>${PAST.map(past).join('')}</div>`;
  };
  const plain = (title, btn) => `<div class="club-calendar cc-plainpage">${top(false)}<div class="cc-box"><b>${title}</b>${btn}</div></div>`;
  const html = (state) => {
    if (state === 'loading') {
      return `<div class="club-calendar">${top(false)}<div class="cc-dys" aria-busy="true" aria-label="正在加载"><div class="cc-sk cc-sk-m"></div>${[0, 1].map(() => '<div class="cc-sk cc-sk-n"></div><div class="cc-sk cc-sk-t"></div><div class="cc-sk cc-sk-s"></div>').join('')}</div></div>`;
    }
    if (state === 'error') return plain('日历没能加载', '<button type="button" class="cc-wb" data-cc="reload">重试</button>');
    if (state === 'signed-out') return plain('登录后看俱乐部日历', `<button type="button" class="cc-wb" data-push="login">登录</button>`);
    if (state === 'gone') return plain('这个俱乐部不在了', '<button type="button" class="cc-wb" data-back>返回</button>');
    if (state === 'members-only') return plain('只对成员开放', `<button type="button" class="cc-wb" data-cc="club">看看俱乐部</button>`);
    if (state === 'empty') {
      return `<div class="club-calendar">${top(false)}<div class="cc-dys"><div class="cc-frame" aria-hidden="true"></div><p class="cc-none">还没有排期</p></div></div>`;
    }
    return `<div class="club-calendar">${top(true)}<div class="cc-list"></div>
      <div class="cc-zm" role="dialog" aria-modal="true" aria-label="活动"><div class="cc-bg"></div><div class="cc-bgf"></div>
        <div class="cc-top"><button type="button" class="cc-xb" data-cc="close" aria-label="关闭">${ic('x')}</button><button type="button" class="cc-xb" data-cc="share" aria-label="分享">${ic('share')}</button></div>
        <div class="cc-evb"></div></div>
      <div class="cc-shd" data-cc="shut"></div><div class="cc-sht" role="dialog" aria-modal="true" aria-label="加到日历"></div></div>`;
  };

  P.page({
    id: 'club-calendar', title: '俱乐部日历', area: '俱乐部 · 聚会（新）', route: null,
    nav: false, large: false, dockHide: true,
    states: ['normal', 'subscribed', 'add', 'past', 'empty', 'loading', 'error', 'signed-out', 'gone', 'members-only'],
    render: ({ state }) => html(state),
    bind: (screen, ctx) => {
      const root = screen.querySelector('.club-calendar'); if (!root) return;
      const $ = (q) => root.querySelector(q); const $$ = (q) => [...root.querySelectorAll(q)];
      const tb = document.getElementById('tabbar'); if (tb) requestAnimationFrame(() => { if (root.isConnected) tb.classList.add('hide'); });
      const openClub = () => P.nav.push('club-detail', { id: CLUB.id });
      root.addEventListener('click', (e) => {
        const a = e.target.closest('[data-cc]'); if (!a) return;
        if (a.dataset.cc === 'club') openClub();
        if (a.dataset.cc === 'reload') { a.textContent = '正在加载'; a.disabled = true; setTimeout(() => { if (root.isConnected) P.nav.setState('loading'); }, 300); }
      });
      if (ctx.state === 'loading') { setTimeout(() => { if (root.isConnected && P.nav.setState) P.nav.setState('normal'); }, 1400); return; }
      if (!$('.cc-list')) return;

      const s = { up: UP0.map((e) => Object.assign({}, e)), cur: null, picks: null };
      const paint = () => { const y = $('.cc-dys') ? $('.cc-dys').scrollTop : 0; $('.cc-list').innerHTML = list(s); $('.cc-dys').scrollTop = y; };
      paint();

      /* ----- tap a number: it grows until its photo fills the screen ----- */
      const z = $('.cc-zm');
      const paintEvent = () => {
        const e = s.up[s.cur]; const on = going(e);
        z.classList.toggle('on', on);
        z.style.setProperty('--im', e.im ? `url(${e.im})` : 'none'); z.style.setProperty('--p', e.pos || '50% 50%');
        const act = e.cancelled ? '<p class="cc-off">取消了</p>'
          : on ? `<div class="cc-two"><button type="button" class="cc-wb g" data-cc="add1"${e.time ? '' : ' disabled'}>${ic('cal')}加到日历</button><button type="button" class="cc-wb g" data-cc="share">${ic('share')}叫朋友</button></div><button type="button" class="cc-tb" data-r="0">不去了</button>`
            : `<button type="button" class="cc-wb" data-r="1">我去</button><p class="cc-legal">回复即同意《用户协议》《隐私政策》</p>`;
        z.querySelector('.cc-evb').innerHTML = `<div class="cc-hst">${CLUB.name}</div><h2 style="font-size:${e.t.length > 5 ? 34 : 46}px">${esc(e.t)}</h2>
          <div class="cc-wn">${e.wd} ${e.mo}月${e.d}日 ${e.time || '时间还没定'}</div><button type="button" class="cc-wr" data-cc="place">${ic('pin')}${esc(e.p)}</button><div class="cc-act">${act}</div>`;
      };
      const open = (b) => {
        s.cur = +b.dataset.e; paintEvent();
        if (!RM()) {
          const n = b.querySelector('.cc-num'); const r = n.getBoundingClientRect(); const q = root.getBoundingClientRect(); const k = q.width / root.offsetWidth || 1;
          const w = document.createElement('div'); w.className = 'cc-day cc-flyw' + (going(s.up[s.cur]) ? ' on' : '') + (s.up[s.cur].cancelled ? ' x' : '');
          const fly = n.cloneNode(true); fly.classList.add('cc-fly');
          fly.style.cssText = `left:${(r.left - q.left) / k}px;top:${(r.top - q.top) / k}px;width:${r.width / k}px`;
          w.appendChild(fly); root.appendChild(w); void fly.offsetWidth; fly.style.transform = 'scale(7)'; b.style.visibility = 'hidden';
          setTimeout(() => { w.remove(); b.style.visibility = ''; }, 520);
        }
        z.classList.add('in'); root.classList.add('zmd'); setTimeout(() => { const c = z.querySelector('[data-cc="close"]'); if (c && root.isConnected) c.focus(); }, 80);
      };
      const close = () => {
        const i = s.cur; z.classList.remove('in'); root.classList.remove('zmd');
        const b = $(`[data-e="${i}"]`); if (b) { setTimeout(() => { if (root.isConnected) paint(); const b2 = $(`[data-e="${i}"]`); if (b2) b2.focus({ preventScroll: true }); }, RM() ? 0 : 260); }
      };
      $('.cc-list').addEventListener('click', (e) => {
        const b = e.target.closest('[data-e]'); if (b) return open(b);
        const p = e.target.closest('[data-p]');
        if (p) P.nav.push('topic-detail', { via: 'session', id: p.dataset.p, clubId: CLUB.id }, 'club-ended');
      });
      z.addEventListener('click', (e) => {
        const r = e.target.closest('[data-r]');
        if (r) { s.up[s.cur].r = +r.dataset.r; paintEvent(); P.haptic && P.haptic('selection'); return; }
        const a = e.target.closest('[data-cc]'); if (!a) return;
        const ev = s.up[s.cur];
        if (a.dataset.cc === 'close') close();
        else if (a.dataset.cc === 'share') P.openSheet ? openShare(ev) : P.toast('已打开分享');
        else if (a.dataset.cc === 'place') P.toast(ev.p);
        else if (a.dataset.cc === 'add1') sheet(s.cur);
      });
      const openShare = (ev) => { const t = document.createElement('button'); t.setAttribute('data-bcshare', JSON.stringify({ title: ev.t, sub: `${ev.mo}月${ev.d}日 ${ev.wd} · ${ev.p}`, img: ev.im || CLUB.img })); t.hidden = true; root.appendChild(t); t.click(); t.remove(); };

      /* ----- 加到日历: ticked events go to the system calendar ----- */
      const sh = $('.cc-sht');
      const paintSheet = () => {
        const rows = s.up.map((e, i) => (e.cancelled ? '' : tickable(e)
          ? `<button type="button" class="cc-ck" role="checkbox" aria-checked="${s.picks.has(i)}" data-k="${i}"><u aria-hidden="true">${two(e.d)}</u><span class="cc-tx"><b>${esc(e.t)}</b><small>${e.mo}月 ${esc(when(e))}</small></span><i aria-hidden="true">${ic('check')}</i></button>`
          : `<div class="cc-ck no" role="checkbox" aria-checked="false" aria-disabled="true" aria-label="${esc(e.t)}，${e.mo}月${e.d}日，时间还没定，不能加"><u aria-hidden="true">${two(e.d)}</u><span class="cc-tx"><b>${esc(e.t)}</b><small>${e.mo}月 ${e.wd} 时间还没定</small></span></div>`)).join('');
        const n = s.picks.size;
        sh.innerHTML = `<h4>加到日历</h4><div class="cc-rows">${rows}</div><button type="button" class="cc-wb${n ? '' : ' off'}" data-cc="go"${n ? '' : ' aria-disabled="true"'}>${n ? `加 ${n} 场` : '选一场'}</button>`;
      };
      const sheet = (only) => {
        s.picks = new Set(s.up.map((e, i) => i).filter((i) => tickable(s.up[i]) && (only == null || only === i)));
        paintSheet(); root.classList.add('op'); setTimeout(() => { const f = sh.querySelector('button'); if (f && root.isConnected) f.focus({ preventScroll: true }); }, 60);
      };
      const shut = () => root.classList.remove('op');
      $('[data-cc="add"]').addEventListener('click', () => sheet(null));
      $('.cc-shd').addEventListener('click', shut);
      sh.addEventListener('click', (e) => {
        const c = e.target.closest('[data-k]');
        if (c) { const i = +c.dataset.k; if (s.picks.has(i)) s.picks.delete(i); else s.picks.add(i); paintSheet(); const f = sh.querySelector(`[data-k="${i}"]`); if (f) f.focus(); P.haptic && P.haptic('selection'); return; }
        const g = e.target.closest('[data-cc="go"]'); if (!g || !s.picks.size) return;
        shut(); P.toast(`已交给系统日历 · ${s.picks.size} 场`);
      });
      root.addEventListener('keydown', (e) => { if (e.key !== 'Escape') return; if (root.classList.contains('op')) shut(); else if (z.classList.contains('in')) close(); });

      if (ctx.state === 'add') sheet(null);
      if (ctx.state === 'past') requestAnimationFrame(() => { const d = $('.cc-dys'); const h = $('[data-past]'); if (d && h) d.scrollTop = h.offsetTop - 112; });
    },
  });

  const css = document.createElement('style');
  css.textContent = `
.club-calendar{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;overflow:clip;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif}
.club-calendar button{font:inherit;color:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.club-calendar button:active{transform:scale(.97)}
.club-calendar :focus-visible{outline:2px solid #fff;outline-offset:2px}
.club-calendar .cc-i{width:19px;height:19px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.club-calendar .cc-hdx{position:absolute;left:0;right:0;top:0;height:112px;background:linear-gradient(180deg,#000 74%,rgba(0,0,0,0));z-index:6;pointer-events:none}
.club-calendar .cc-top{position:absolute;left:14px;right:14px;top:52px;z-index:7;display:flex;justify-content:space-between}
.club-calendar .cc-top>i{width:44px}
.club-calendar .cc-xb{width:44px;height:44px;border-radius:50%;background:rgba(44,44,46,.8);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0}
.club-calendar .cc-club{position:absolute;left:66px;right:66px;top:52px;height:44px;z-index:7;border:0;background:none;color:#fff;display:flex;align-items:center;justify-content:center;gap:8px;font-size:16px;font-weight:650;cursor:pointer;white-space:nowrap;overflow:hidden}
.club-calendar .cc-club i{width:26px;height:26px;border-radius:50%;background:center/cover;flex:0 0 auto}
.club-calendar .cc-dys{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none;padding:108px 18px 60px}
.club-calendar .cc-dys::-webkit-scrollbar{display:none}
.club-calendar .cc-mon{font-size:21px;font-weight:700;padding:2px 0 0;margin:0}
.club-calendar .cc-pasth{margin:8px 0 12px}
/* the big number: the photo is clipped by the digits */
.club-calendar .cc-day{display:block;width:100%;border:0;background:none;color:#fff;text-align:left;padding:0;cursor:pointer;margin-bottom:26px}
.club-calendar .cc-day .cc-num{display:block;position:relative;height:222px;overflow:hidden;margin:0 -4px}
.club-calendar .cc-day .cc-num span{position:absolute;left:0;top:0;right:0;text-align:center;font:700 318px/1 "DIN Condensed","Avenir Next Condensed",sans-serif;letter-spacing:-.012em;color:transparent;-webkit-background-clip:text;background-clip:text;background-size:cover;background-position:var(--p,50% 50%);height:318px;line-height:300px}
.club-calendar .cc-day .cc-num .cc-plain{color:#3a3a3c;background:none}
.club-calendar .cc-day .cc-g{filter:grayscale(1) contrast(1.05) brightness(.86)}
.club-calendar .cc-day .cc-c{clip-path:inset(0 100% 0 0);transition:clip-path .9s cubic-bezier(.3,.7,.2,1)}
.club-calendar .cc-day.on .cc-c{clip-path:inset(0)}
.club-calendar .cc-day.x .cc-g{filter:grayscale(1) brightness(.5)}
.club-calendar .cc-day .cc-inf{display:flex;align-items:center;gap:10px;margin-top:8px}
.club-calendar .cc-tx{display:block;flex:1;min-width:0}
.club-calendar .cc-day b{display:block;font-size:20px;font-weight:700;letter-spacing:-.01em}
.club-calendar .cc-day small{display:block;font-size:14px;color:#a1a1a6;margin-top:2px;font-variant-numeric:tabular-nums}
.club-calendar .cc-day.x b{color:#8e8e93}
.club-calendar .cc-st{font-style:normal;font-size:14px;font-weight:600;display:flex;align-items:center;gap:4px;flex:0 0 auto;color:#d6d6da}
.club-calendar .cc-st .cc-i{width:16px;height:16px;stroke-width:2.4}
.club-calendar .cc-day.on .cc-st{color:#fff}
.club-calendar .cc-day.x .cc-st{color:#8e8e93}
/* past: smaller numbers, colour only when the server says 去过 */
.club-calendar .cc-pst{display:flex;align-items:center;gap:16px;width:100%;border:0;background:none;color:#fff;text-align:left;padding:0;margin-bottom:12px;cursor:pointer;min-height:44px}
.club-calendar .cc-pst .cc-num{position:relative;display:block;width:104px;height:92px;overflow:hidden;flex:0 0 auto}
.club-calendar .cc-pst .cc-num span{position:absolute;left:0;top:0;font:700 128px/1 "DIN Condensed","Avenir Next Condensed",sans-serif;line-height:122px;letter-spacing:-.01em;color:transparent;-webkit-background-clip:text;background-clip:text;background-size:cover;background-position:var(--p,50% 50%);width:104px;height:128px;filter:grayscale(1) brightness(.62)}
.club-calendar .cc-pst.on .cc-num span{filter:none}
.club-calendar .cc-pst b{display:block;font-size:17px;font-weight:650}
.club-calendar .cc-pst small{display:block;font-size:14px;color:#a1a1a6;margin-top:2px;font-variant-numeric:tabular-nums}
/* empty, loading, plain states */
.club-calendar .cc-frame{height:222px;border:2px dashed #3a3a3c;border-radius:28px;margin-top:12px}
.club-calendar .cc-none{font-size:20px;font-weight:700;margin:14px 0 0}
.club-calendar .cc-sk{background:#1c1c1e;border-radius:14px;position:relative;overflow:hidden}
.club-calendar .cc-sk:after{content:"";position:absolute;inset:0;background:linear-gradient(90deg,transparent,rgba(255,255,255,.06),transparent);animation:cc-sh 1.4s infinite}
@keyframes cc-sh{from{transform:translateX(-100%)}to{transform:translateX(100%)}}
.club-calendar .cc-sk-m{width:64px;height:26px;margin-top:4px}
.club-calendar .cc-sk-n{height:206px;margin-top:16px;border-radius:28px}
.club-calendar .cc-sk-t{width:46%;height:22px;margin-top:12px}
.club-calendar .cc-sk-s{width:68%;height:16px;margin:8px 0 26px}
.club-calendar .cc-box{position:absolute;left:18px;right:18px;top:50%;transform:translateY(-50%);text-align:center}
.club-calendar .cc-box b{display:block;font-size:22px;font-weight:700;margin-bottom:22px}
.club-calendar .cc-wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.club-calendar .cc-wb.g{background:rgba(60,60,64,.72);color:#fff}
.club-calendar .cc-wb.off,.club-calendar .cc-wb:disabled{background:#2c2c2e;color:#a1a1a6;cursor:default}
.club-calendar .cc-tb{border:0;background:none;color:#a1a1a6;font-size:15px;height:44px;width:100%;cursor:pointer;margin-top:4px;margin-bottom:-8px}
/* the number grows into the event */
.club-calendar .cc-flyw{position:static;margin:0}
.club-calendar .cc-fly{position:absolute;z-index:19;margin:0;pointer-events:none;transform-origin:34% 50%;transition:transform .46s cubic-bezier(.5,0,.3,1)}
.club-calendar .cc-zm{position:absolute;inset:0;z-index:20;opacity:0;pointer-events:none;visibility:hidden;background:#000;transition:opacity .34s .08s,visibility 0s .42s}
.club-calendar .cc-zm.in{opacity:1;pointer-events:auto;visibility:visible;transition:opacity .34s .08s}
.club-calendar.zmd>.cc-top,.club-calendar.zmd>.cc-club{visibility:hidden}
.club-calendar .cc-bg{position:absolute;left:0;right:0;top:0;height:600px;-webkit-mask:linear-gradient(180deg,#000 52%,transparent 97%);mask:linear-gradient(180deg,#000 52%,transparent 97%);background:var(--im) var(--p,50% 50%)/cover #1c1c1e;filter:grayscale(1) contrast(1.06) brightness(.78);transition:filter 1.1s cubic-bezier(.3,.7,.2,1),transform 1.6s cubic-bezier(.2,.8,.2,1);transform:scale(1.05)}
.club-calendar .cc-zm.on .cc-bg{filter:none;transform:none}
.club-calendar .cc-bgf{position:absolute;left:0;right:0;top:0;height:584px;background:linear-gradient(180deg,rgba(0,0,0,.42),rgba(0,0,0,0) 24%,rgba(0,0,0,0) 50%,rgba(0,0,0,.5) 84%,rgba(0,0,0,0))}
.club-calendar .cc-evb{position:absolute;left:18px;right:18px;bottom:22px;z-index:5;transform:translateY(16px);opacity:0;transition:transform .5s .2s cubic-bezier(.2,.9,.25,1),opacity .4s .2s}
.club-calendar .cc-zm.in .cc-evb{transform:none;opacity:1}
.club-calendar .cc-hst{font-size:14px;color:#d6d6da}
.club-calendar .cc-evb h2{font-weight:800;letter-spacing:-.03em;line-height:1.06;margin:3px 0 10px}
.club-calendar .cc-wn{font-size:18px;font-weight:600;font-variant-numeric:tabular-nums}
.club-calendar .cc-wr{display:inline-flex;align-items:center;gap:5px;font-size:15px;color:#c9c9ce;margin-top:3px;background:none;border:0;padding:0;min-height:44px;cursor:pointer}
.club-calendar .cc-wr .cc-i{width:17px;height:17px}
.club-calendar .cc-act{margin-top:22px}
.club-calendar .cc-two{display:flex;gap:10px}
.club-calendar .cc-legal{color:#8e8e93;font-size:12.5px;text-align:center;margin:10px 0 0}
.club-calendar .cc-off{color:#a1a1a6;font-size:17px;font-weight:600;text-align:center;margin:0 0 8px}
/* 加到日历 sheet */
.club-calendar .cc-shd{position:absolute;inset:0;background:rgba(0,0,0,.62);z-index:12;opacity:0;pointer-events:none;transition:opacity .3s}
.club-calendar .cc-sht{position:absolute;left:0;right:0;bottom:0;background:#1c1c1e;border-radius:34px 34px 52px 52px;z-index:13;padding:20px 18px 22px;transform:translateY(105%);transition:transform .46s cubic-bezier(.2,.9,.25,1);visibility:hidden}
.club-calendar.op .cc-shd{opacity:1;pointer-events:auto}
.club-calendar.op .cc-sht{transform:none;visibility:visible}
.club-calendar .cc-sht h4{font-size:22px;font-weight:750;letter-spacing:-.01em;margin:0 2px 8px}
.club-calendar .cc-rows{margin-bottom:14px}
.club-calendar .cc-ck{display:flex;align-items:center;gap:13px;width:100%;min-height:60px;border:0;background:none;color:#fff;text-align:left;padding:0 2px;cursor:pointer}
.club-calendar .cc-ck.no{cursor:default;color:#8e8e93}
.club-calendar .cc-ck u{text-decoration:none;font:700 34px/1 "DIN Condensed","Avenir Next Condensed",sans-serif;width:36px;text-align:center;padding-top:7px;font-variant-numeric:tabular-nums}
.club-calendar .cc-ck b{display:block;font-size:16px;font-weight:600}
.club-calendar .cc-ck small{color:#a1a1a6;font-size:13.5px;font-variant-numeric:tabular-nums}
.club-calendar .cc-ck i{width:26px;height:26px;border-radius:50%;border:2px solid #6b6b70;display:flex;align-items:center;justify-content:center;color:transparent;flex:0 0 auto;margin-right:8px}
.club-calendar .cc-ck i .cc-i{width:16px;height:16px;stroke-width:2.8}
.club-calendar .cc-ck[aria-checked=true] i{background:#fff;border-color:#fff;color:#000}
@media(prefers-reduced-motion:reduce){.club-calendar *{animation:none!important;transition-duration:.01ms!important}}
.reduce-motion .club-calendar *{animation:none!important;transition-duration:.01ms!important}
`;
  document.head.appendChild(css);
})(window.Proto);
