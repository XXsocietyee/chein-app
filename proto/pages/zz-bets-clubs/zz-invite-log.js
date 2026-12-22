/* invite-log (ui2-1222, spec handoff/ui2-1222/r3-phones.html #ml): 商家邀请记录, a panel of the director page.
   Who was asked for every station of one club session and what came of it.
   1 every station (a relay: earlier merchants that did not work out are grey and struck through, the last one is the current one;
     white = 已接受, white ring = 待回复; the status word is always written; the title counts the stations nobody has taken yet;
     an empty station offers 邀请商家 → the existing merchant picker, club-director 'merchant-invite'),
   2 one station (who, when, what happened, newest first; an invitation that expired by itself is an entry too, 系统;
     only a waiting invitation can be withdrawn: first tap → 撤回邀请？, back after 3 s; 再提醒一次 once a day, then 今日已提醒).
   12-22 copy pass: the same words as the native page (InviteLog*.swift): status words, the shop's name as its own element.
   Status words as in the mini-program 导演台: 已邀请 已接受 已拒绝 已撤回 已过期 未邀请.
   Only the host and admins with the director right see this page; a merchant never sees the names of the others (no-permission).
   Round-3 note: a station whose last invitation failed shows that last word (已拒绝 / 已撤回 / 已过期) next to 邀请商家,
   where the drawing showed 未邀请; 未邀请 is kept for a station nobody was asked for. The names are samples. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const PICKER = { push: 'club-director', pstate: 'merchant-invite' };
  const SESSION = '12月25日 周五';
  const TODAY = 22; // all sample times are in December, in the event's time zone
  const WORD = { invited: '已邀请', accepted: '已接受', declined: '已拒绝', withdrawn: '已撤回', expired: '已过期', none: '未邀请' };

  const PATHS = { x: 'M6 6l12 12M18 6L6 18', plus: 'M12 5v14M5 12h14', lock: 'M7 11V8a5 5 0 0110 0v3M6 11h12v9H6z' };
  const ic = (n) => `<svg class="il-i" viewBox="0 0 24 24" aria-hidden="true"><path d="${PATHS[n]}"/></svg>`;
  const RM = () => !!document.querySelector('#phone.reduce-motion, .phone.reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);

  /* ---------- sample data (names are samples) ---------- */
  let seq = 0;
  const ev = (k, d, t, who, reason) => ({ k, d, t, who, reason: reason || '', n: seq++ });
  const inv = (m, st, evs, extra) => Object.assign({ m, st, ev: evs, remind: 0 }, extra || {});
  function base() {
    return [
      [inv('拾光咖啡', 'accepted', [ev('invite', 15, '10:00', '林然'), ev('accept', 15, '18:20', '商家')])],
      [inv('幸福里花店', 'declined', [ev('invite', 14, '09:30', '乔乔'), ev('decline', 14, '20:05', '商家', '那天店里有包场')]),
        inv('苏河面馆', 'accepted', [ev('invite', 15, '11:00', '林然'), ev('accept', 16, '09:40', '商家')])],
      [inv('渡口书店', 'expired', [ev('invite', 16, '10:00', '林然'), ev('expire', 19, '10:00', '系统')]),
        inv('夜泊小馆', 'withdrawn', [ev('invite', 19, '15:20', '林然'), ev('withdraw', 21, '10:30', '林然')]),
        inv('街角酒馆', 'invited', [ev('invite', TODAY, '10:12', '林然')])],
      [],
    ];
  }
  const LONG = ['城隍庙老街手作皮具与精品咖啡生活方式集合店', '苏州河畔二十四小时营业的老上海风味面馆（总店）', '外滩源历史建筑里的独立书店与黑胶唱片铺', '永康路转角那家只在晚上开门的精酿小酒馆'];
  function seed(state) {
    seq = 0;
    const s = { st: base(), open: -1, armed: false };
    const S = s.st;
    switch (state) {
      case 'all-taken':
        S[2][2].st = 'accepted'; S[2][2].ev.push(ev('accept', TODAY, '11:05', '商家'));
        S[3] = [inv('老码头茶室', 'accepted', [ev('invite', 20, '09:00', '林然'), ev('accept', 20, '13:15', '商家')])];
        break;
      case 'none-asked': s.st = [[], [], [], []]; break;
      case 'waiting': s.open = 2; break;
      case 'withdraw-armed': s.open = 2; s.armed = true; break;
      case 'withdrawn': s.open = 2; S[2][2].st = 'withdrawn'; S[2][2].ev.push(ev('withdraw', TODAY, '11:30', '林然')); break;
      case 'reminded': s.open = 2; S[2][2].remind = TODAY; S[2][2].ev.push(ev('remind', TODAY, '11:40', '林然')); break;
      case 'declined':
        S[3] = [inv('老码头茶室', 'declined', [ev('invite', 20, '09:00', '林然'), ev('decline', 21, '16:40', '商家', '那个周末在装修，下次吧')])];
        s.open = 3; break;
      case 'long-names':
        S[0][0].m = LONG[0]; S[1][1].m = LONG[1]; S[2][2].m = LONG[3]; S[2][0].m = LONG[2];
        break;
      case 'many-attempts': {
        const names = ['渡口书店', '夜泊小馆', '弄堂面包房', '梧桐唱片', '半岛茶铺', '老洋房花园'];
        const kinds = ['expire', 'decline', 'withdraw', 'expire', 'decline', 'withdraw'];
        const st = { expire: 'expired', decline: 'declined', withdraw: 'withdrawn' };
        S[2] = names.map((m, i) => inv(m, st[kinds[i]], [ev('invite', 8 + i * 2, '10:00', '林然'),
          ev(kinds[i], 9 + i * 2, kinds[i] === 'expire' ? '10:00' : '16:20', kinds[i] === 'expire' ? '系统' : kinds[i] === 'decline' ? '商家' : '林然', kinds[i] === 'decline' ? '人手不够' : '')]));
        S[2].push(inv('街角酒馆', 'invited', [ev('invite', TODAY, '10:12', '林然')]));
        break;
      }
      default: break;
    }
    return s;
  }

  /* ---------- rules (the native page has the same rules with unit tests) ---------- */
  const live = (i) => i && (i.st === 'invited' || i.st === 'accepted');
  const last = (list) => list[list.length - 1] || null;
  // the current one is the last invitation if it is still alive; everything before it (or everything) is struck through
  const current = (list) => (live(last(list)) ? last(list) : null);
  const earlier = (list) => (current(list) ? list.slice(0, -1) : list.slice());
  const word = (list) => {
    const l = last(list);
    if (!l) return WORD.none;
    return l.st === 'invited' ? '待回复' : WORD[l.st];
  };
  const openCount = (S) => S.filter((list) => !(last(list) && last(list).st === 'accepted')).length;
  const title = (S) => { const n = openCount(S); return n ? `${n} 站待承接` : '全部已承接'; };
  const when = (e) => (e.d === TODAY ? (e.now ? '刚刚' : `今天 ${e.t}`) : e.d === TODAY - 1 ? `昨天 ${e.t}` : `12月${e.d}日 ${e.t}`);
  // a status word per step; the shop's name is its own element next to it
  const what = (k) => ({ invite: '已邀请', accept: '已接受', decline: '已拒绝', withdraw: '已撤回', expire: '已过期', remind: '已提醒' }[k]);
  // every entry of one station, newest first (same minute: the later write first)
  const entries = (list) => list.flatMap((iv) => iv.ev.map((e) => ({ e, iv })))
    .sort((a, b) => (b.e.d - a.e.d) || (b.e.t < a.e.t ? -1 : b.e.t > a.e.t ? 1 : 0) || (b.e.n - a.e.n));
  const canWithdraw = (iv) => iv && iv.st === 'invited';
  const canRemind = (iv) => canWithdraw(iv) && iv.remind !== TODAY;
  const initial = (m) => esc(Array.from(m)[0] || '');

  /* ---------- pieces ---------- */
  const chain = (list) => {
    const h = earlier(list); const c = current(list);
    const shown = h.length > 3 ? h.slice(-2) : h;
    const more = h.length > 3 ? `<i class="x m">+${h.length - 2}</i><u></u>` : '';
    const struck = shown.map((iv) => `<i class="x">${initial(iv.m)}</i><u></u>`).join('');
    const tail = c ? `<i class="${c.st === 'accepted' ? 'y' : 'w'}">${initial(c.m)}</i><b>${esc(c.m)}</b>` : `<i class="n">${ic('plus')}</i><b>邀请商家</b>`;
    return more + struck + tail;
  };
  const rowLabel = (list, i) => {
    const c = current(list); const h = earlier(list).length;
    return `第 ${i + 1} 站，${word(list)}${c ? `，${c.m}` : '，邀请商家'}${h ? `，此前 ${h} 家未成功` : ''}`;
  };
  const rows = (S) => S.map((list, i) => {
    const go = !list.length ? ` data-push="${PICKER.push}" data-pstate="${PICKER.pstate}"` : ` data-il="open" data-i="${i}"`;
    return `<button type="button" class="il-st" data-row="${i}"${go} aria-label="${esc(rowLabel(list, i))}"><span class="t">第 ${i + 1} 站<em>${esc(word(list))}</em></span><span class="ch" aria-hidden="true">${chain(list)}</span></button>`;
  }).join('');

  const sheetBody = (s) => {
    const list = s.st[s.open] || []; const c = current(list); const all = entries(list);
    const tl = all.map(({ e, iv }, k) => {
      const wd = k === 0 && canWithdraw(c) && iv === c
        ? `<button type="button" class="il-wd${s.armed ? ' sure' : ''}" data-il="wd" aria-label="${s.armed ? `撤回邀请？${esc(iv.m)}，再点一次撤回` : `撤回${esc(iv.m)}`}">${s.armed ? '撤回邀请？' : '撤回'}</button>` : '';
      return `<div class="il-e${k ? '' : ' now'}" role="listitem"><i aria-hidden="true">${initial(iv.m)}</i><div><span class="nm"><b>${esc(iv.m)}</b><em>${what(e.k)}</em></span>${e.reason ? `<p>「${esc(e.reason)}」</p>` : ''}<small>${esc(e.who)} · ${esc(when(e))}</small></div>${wd}</div>`;
    }).join('');
    let foot = '';
    if (canWithdraw(c)) foot = canRemind(c) ? '<button type="button" class="il-wb g" data-il="remind">再提醒一次</button>' : '<button type="button" class="il-wb off" disabled>今日已提醒</button>';
    else if (!c) foot = `<button type="button" class="il-wb" data-push="${PICKER.push}" data-pstate="${PICKER.pstate}">${list.length ? '再邀一家' : '邀请商家'}</button>`;
    return `<div class="il-hx"><b id="il-sh-t">第 ${s.open + 1} 站</b><button type="button" class="il-rb" data-il="close" aria-label="关闭">${ic('x')}</button></div>
      <div class="il-tl" role="list" aria-label="第 ${s.open + 1} 站邀请记录，最新在前">${tl || '<p class="il-none">暂无邀请</p>'}</div>${foot ? `<div class="il-ft">${foot}</div>` : ''}`;
  };

  const top = () => `<div class="il-sb" aria-hidden="true"></div><div class="il-top"><button type="button" class="il-xb" data-back aria-label="关闭">${ic('x')}</button></div>`;
  const page = (s) => `<div class="il-scr${s.open >= 0 ? ' op' : ''}"><div class="il-scroll">${top()}
      <h1 class="il-bh" aria-live="polite">${esc(title(s.st))}</h1><div class="il-bs">邀请记录 · ${SESSION}</div>
      <div class="il-sts">${rows(s.st)}</div></div>
      <button type="button" class="il-dim" data-il="close" aria-label="关闭" tabindex="-1"></button>
      <div class="il-shx" role="dialog" aria-modal="true" aria-labelledby="il-sh-t" aria-hidden="${s.open >= 0 ? 'false' : 'true'}">${s.open >= 0 ? sheetBody(s) : ''}</div></div>`;

  const plain = (inner) => `<div class="il-scr"><div class="il-scroll">${top()}<div class="il-plain">${inner}</div></div></div>`;
  function html(state) {
    if (state === 'loading') {
      return `<div class="il-scr"><div class="il-scroll" aria-busy="true" aria-label="加载中">${top()}<div class="il-sk il-skh"></div><div class="il-sk il-sks"></div>
        <div class="il-sts">${'<div class="il-sk il-skr"></div>'.repeat(4)}</div></div></div>`;
    }
    if (state === 'error') return plain(`<b>加载失败</b><button type="button" class="il-wb" data-il="reload">重试</button>`);
    if (state === 'no-permission') return plain(`<span class="il-lk">${ic('lock')}</span><b>无权限</b><button type="button" class="il-wb" data-back>返回</button>`);
    if (state === 'not-open') return plain(`<b>暂未开放</b><button type="button" class="il-wb" data-back>返回</button>`);
    return page(seed(state));
  }

  P.page({
    id: 'invite-log', title: '邀请记录', area: '俱乐部 · 主理人', route: null, parent: 'club-director',
    nav: false, large: false, dockHide: true,
    states: ['normal', 'all-taken', 'none-asked', 'waiting', 'withdraw-armed', 'withdrawn', 'reminded', 'declined', 'no-permission', 'loading', 'error', 'not-open', 'long-names', 'many-attempts'],
    render: ({ state }) => `<div class="invite-log" tabindex="-1">${html(state)}</div>`,
    bind: (screen, ctx) => {
      const root = screen.querySelector('.invite-log'); if (!root) return;
      const tb = document.getElementById('tabbar'); if (tb) requestAnimationFrame(() => { if (root.isConnected) tb.classList.add('hide'); });
      const $ = (q) => root.querySelector(q);
      if (ctx.state === 'error') {
        root.addEventListener('click', (e) => { const b = e.target.closest('[data-il="reload"]'); if (!b) return; b.textContent = '加载中'; b.disabled = true; setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 700); });
        return;
      }
      if (['loading', 'no-permission', 'not-open'].includes(ctx.state)) return;
      const s = seed(ctx.state);
      let tm = 0; let from = null;
      const scr = $('.il-scr'); const sh = $('.il-shx');
      const paintRows = () => { $('.il-bh').textContent = title(s.st); $('.il-sts').innerHTML = rows(s.st); };
      const paintSheet = () => { sh.innerHTML = s.open >= 0 ? sheetBody(s) : ''; };
      const disarm = () => { clearTimeout(tm); tm = 0; s.armed = false; };
      const arm = (quiet) => {
        s.armed = true; paintSheet(); const b = $('.il-wd'); if (b && !quiet) b.focus();
        clearTimeout(tm); tm = setTimeout(() => { if (!root.isConnected) return; s.armed = false; const f = document.activeElement === $('.il-wd'); paintSheet(); if (f && $('.il-wd')) $('.il-wd').focus(); }, 3000);
      };
      const open = (i, btn) => {
        disarm(); s.open = i; from = btn || null; paintSheet();
        scr.classList.add('op'); sh.setAttribute('aria-hidden', 'false');
        setTimeout(() => { const c = $('.il-rb'); if (c && root.isConnected) c.focus(); }, RM() ? 0 : 60);
      };
      const close = () => {
        disarm(); const i = s.open; s.open = -1;
        scr.classList.remove('op'); sh.setAttribute('aria-hidden', 'true');
        const b = from && from.isConnected ? from : $(`.il-st[data-row="${i}"]`); if (b) b.focus();
      };
      if (s.armed) arm(true); // review state: armed on load, the 3 s timer runs
      root.addEventListener('click', (e) => {
        const t = e.target.closest('[data-il]'); if (!t) return;
        const k = t.dataset.il;
        if (k === 'open') open(+t.dataset.i, t);
        else if (k === 'close') close();
        else if (k === 'wd') {
          const c = current(s.st[s.open]); if (!canWithdraw(c)) return;
          if (!s.armed) { arm(); return; }
          disarm();
          c.st = 'withdrawn'; c.ev.push(Object.assign(ev('withdraw', TODAY, '99:99', '林然'), { now: true }));
          paintRows(); paintSheet();
          const f = $('.il-ft .il-wb'); if (f) f.focus();
        } else if (k === 'remind') {
          const c = current(s.st[s.open]); if (!canRemind(c)) return;
          c.remind = TODAY; c.ev.push(Object.assign(ev('remind', TODAY, '99:99', '林然'), { now: true }));
          paintSheet(); const f = $('.il-ft .il-wb'); if (f) f.focus();
        }
      });
      root.addEventListener('keydown', (e) => {
        if (s.open < 0) return;
        if (e.key === 'Escape') { e.preventDefault(); close(); return; }
        if (e.key === 'Tab') { // keep focus inside the open sheet
          const f = Array.from(sh.querySelectorAll('button:not([disabled])')); if (!f.length) return;
          const a = f[0]; const z = f[f.length - 1];
          if (e.shiftKey && document.activeElement === a) { e.preventDefault(); z.focus(); } else if (!e.shiftKey && document.activeElement === z) { e.preventDefault(); a.focus(); }
        }
      });
    },
  });

  Object.entries({ 'all-taken': '全部已承接', 'none-asked': '暂无邀请', waiting: '待回复', 'withdraw-armed': '撤回邀请？', withdrawn: '已撤回', reminded: '今日已提醒',
    declined: '已拒绝 · 含理由', 'not-open': '暂未开放', 'long-names': '商家名较长', 'many-attempts': '多次邀请' })
    .forEach(([k, v]) => { if (!P.stateNames[k]) P.stateNames[k] = v; });

  /* ---------- styles (ported from the spec, every rule under .invite-log) ---------- */
  const st = document.createElement('style');
  st.textContent = `
.invite-log{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;overflow:clip;outline:0}
.invite-log button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.invite-log button:active{transform:scale(.97)}
.invite-log :focus-visible{outline:2px solid #fff;outline-offset:2px}
.invite-log .il-i{width:19px;height:19px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.invite-log .il-scr{position:absolute;inset:0}
.invite-log .il-scroll{position:absolute;inset:0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none}
.invite-log .il-scroll::-webkit-scrollbar{display:none}
.invite-log .il-sb{height:50px}
.invite-log .il-top{padding:4px 14px 0}
.invite-log .il-xb{width:38px;height:38px;border-radius:50%;background:rgba(30,30,32,.62);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;flex:0 0 auto;padding:0}
.invite-log .il-bh{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14;padding:14px 18px 0;margin:0}
.invite-log .il-bs{color:#a1a1a6;font-size:13.5px;padding:4px 18px 0;font-variant-numeric:tabular-nums}
.invite-log .il-sts{padding:16px 14px 30px}
.invite-log .il-st{display:block;width:100%;border:0;background:#1c1c1e;color:#fff;border-radius:26px;margin-top:8px;padding:15px 16px;text-align:left;cursor:pointer}
.invite-log .il-st .t{display:flex;align-items:baseline;gap:8px;font-size:13px;color:#a1a1a6}
.invite-log .il-st .t em{margin-left:auto;font-style:normal;font-size:13.5px;text-align:right}
.invite-log .ch{display:flex;align-items:center;margin-top:11px;min-width:0}
.invite-log .ch i{font-style:normal;width:44px;height:44px;border-radius:50%;background:#2c2c2e;color:#8e8e93;display:flex;align-items:center;justify-content:center;font-size:17px;font-weight:600;position:relative;flex:0 0 auto}
.invite-log .ch u{width:14px;height:2px;background:#3a3a3c;flex:0 0 auto}
.invite-log .ch i.x{opacity:.75}
.invite-log .ch i.x:after{content:"";position:absolute;left:5px;right:5px;top:21px;height:2px;background:#8e8e93;transform:rotate(-45deg)}
.invite-log .ch i.x.m{font-size:14px}
.invite-log .ch i.x.m:after{content:none}
.invite-log .ch i.y{background:#fff;color:#000}
.invite-log .ch i.w{background:#000;color:#fff;box-shadow:inset 0 0 0 2px #fff}
.invite-log .ch i.n{background:none;box-shadow:inset 0 0 0 1.5px #48484a;color:#fff}
.invite-log .ch b{font-size:18px;font-weight:700;margin-left:12px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;min-width:0}
.invite-log .il-wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.invite-log .il-wb.g{background:#2c2c2e;color:#fff}
.invite-log .il-wb.off{background:#2c2c2e;color:#a1a1a6;cursor:default;opacity:1}
.invite-log .il-dim{position:absolute;inset:0;background:rgba(0,0,0,.28);z-index:18;opacity:0;pointer-events:none;transition:opacity .28s;border:0;width:100%;padding:0}
.invite-log .il-dim:active{transform:none}
.invite-log .il-shx{position:absolute;left:8px;right:8px;bottom:8px;max-height:calc(100% - 64px);display:flex;flex-direction:column;border-radius:32px 32px 36px 36px;background:#1c1c1e;color:#fff;z-index:19;padding:16px;box-sizing:border-box;transform:translateY(108%);visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1),visibility 0s .42s}
.invite-log .op>.il-dim{opacity:1;pointer-events:auto}
.invite-log .op>.il-shx{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
.invite-log .il-hx{display:flex;align-items:center;justify-content:space-between;gap:10px;flex:0 0 auto}
.invite-log .il-hx b{font-size:20px;font-weight:700;letter-spacing:-.01em}
.invite-log .il-rb{width:34px;height:34px;border-radius:50%;background:#2c2c2e;color:#fff;border:0;display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer;flex:0 0 auto}
.invite-log .il-rb .il-i{width:18px;height:18px}
.invite-log .il-tl{margin:14px 0 6px;position:relative;overflow-y:auto;min-height:0;scrollbar-width:none}
.invite-log .il-tl::-webkit-scrollbar{display:none}
.invite-log .il-tl:before{content:"";position:absolute;left:21px;top:20px;bottom:34px;width:2px;background:#3a3a3c}
.invite-log .il-e{display:grid;grid-template-columns:44px 1fr auto;gap:12px;align-items:center;min-height:62px;position:relative}
.invite-log .il-e i{font-style:normal;width:44px;height:44px;border-radius:50%;background:#2c2c2e;color:#a1a1a6;display:flex;align-items:center;justify-content:center;font-size:16px;font-weight:600;box-shadow:0 0 0 4px #1c1c1e;position:relative}
.invite-log .il-e.now i{background:#fff;color:#000}
.invite-log .il-e div{min-width:0;padding:6px 0}
.invite-log .il-e .nm{display:flex;flex-wrap:wrap;align-items:baseline;column-gap:8px}
.invite-log .il-e b{display:block;font-size:15.5px;font-weight:600;overflow-wrap:anywhere;min-width:0}
.invite-log .il-e em{font-style:normal;font-size:14px;color:#a1a1a6;white-space:nowrap}
.invite-log .il-e p{margin:2px 0 0;font-size:14px;color:#d0d0d4;overflow-wrap:anywhere}
.invite-log .il-e small{display:block;font-size:12.5px;color:#a1a1a6;font-variant-numeric:tabular-nums}
.invite-log .il-wd{height:36px;min-width:44px;border-radius:18px;border:0;background:#2c2c2e;color:#fff;font-size:14px;font-weight:600;padding:0 14px;cursor:pointer;white-space:nowrap}
.invite-log .il-wd.sure{background:#fff;color:#000}
.invite-log .il-none{color:#a1a1a6;font-size:14px;margin:6px 0 10px}
.invite-log .il-ft{flex:0 0 auto}
.invite-log .il-plain{display:flex;flex-direction:column;align-items:center;text-align:center;padding:150px 28px 0;gap:6px}
.invite-log .il-plain b{font-size:20px;font-weight:700}
.invite-log .il-plain small{color:#a1a1a6;font-size:13.5px}
.invite-log .il-plain .il-wb{margin-top:22px}
.invite-log .il-plain .il-wb{max-width:300px}
.invite-log .il-lk{width:56px;height:56px;border-radius:50%;background:#1c1c1e;display:flex;align-items:center;justify-content:center;margin-bottom:10px}
.invite-log .il-lk .il-i{width:24px;height:24px}
.invite-log .il-sk{background:#1c1c1e;position:relative;overflow:hidden}
.invite-log .il-sk:after{content:"";position:absolute;inset:0;background:linear-gradient(90deg,transparent,rgba(255,255,255,.06),transparent);animation:il-sh 1.3s infinite}
@keyframes il-sh{from{transform:translateX(-100%)}to{transform:translateX(100%)}}
.invite-log .il-skh{height:34px;width:62%;border-radius:12px;margin:18px 18px 0}
.invite-log .il-sks{height:14px;width:44%;border-radius:7px;margin:10px 18px 0}
.invite-log .il-skr{height:104px;border-radius:26px;margin-top:8px}
.reduce-motion .invite-log .il-sk:after{animation:none}
.reduce-motion .invite-log .il-shx,.reduce-motion .invite-log .il-dim{transition:visibility 0s!important}
.reduce-motion .invite-log button:active{transform:none}
@media (prefers-reduced-motion:reduce){.invite-log .il-shx,.invite-log .il-dim{transition:visibility 0s!important}.invite-log .il-sk:after{animation:none}.invite-log button:active{transform:none}}
`;
  document.head.appendChild(st);
})(window.Proto);
