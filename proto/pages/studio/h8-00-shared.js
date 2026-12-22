/* studio · H8 (wave-1224) — 主题工作室 · 双人小队 shared kit.
   Pages: studio-crew, studio-crew-room, studio-crew-phrases, studio-companion, studio-discuss, studio-role, studio-consent.
   Function / flow sources (fields, states, actions only — no story text, codes or user data):
     App/StudioCrewRoute.swift, App/StudioCrewView.swift (create / join by 10-char code / status / leave, 2 h expiry,
     private code hidden after 30 s, leader dissolves, exit-only when the crew chat is missing);
     App/StudioCompanionRoute.swift, App/StudioCompanionView.swift (StudioCompanionCell ≈ 556 m cell, three offers
     AGAIN / ROLE / AREA with NONE · SENT · RECEIVED · MUTUAL · CLOSED, 120 s area window, manual pick, never reads GPS);
     App/StudioCrewPhraseRoute.swift, App/StudioCrewPhrasePanel.swift (6 built-in phrases, custom ≤ 40 chars reviewed
     first: PENDING / APPROVED / REJECTED, confirm before send, receipt vs verified, 429 rate limit);
     App/StudioRemotePreviewChannel.swift (signals 准备好 / 求助 / 请提示 / 感谢星, candidate discussion, mute per seat,
     report reasons 刷屏 / 骚扰 / 不当互动, private clue per role, 等待另一角色作答);
     App/StudioPersonalMemoryPanel.swift, App/StudioDirectorObservation.swift (consent: memory 24 h, camera sign check).
   All sample content below is invented and neutral. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const H = (P.studioH8 = P.studioH8 || {});
  H.fn = H.fn || {};

  /* ---------- icons this lane needs ---------- */
  Object.assign(P.icons, {
    h8seat: '<path fill="currentColor" d="M7 4h10a2 2 0 0 1 2 2v7H5V6a2 2 0 0 1 2-2m-3 11h16v2h-2v3h-2v-3H8v3H6v-3H4z"/>',
    h8crown: '<path fill="currentColor" d="m3 8 4.5 3.5L12 5l4.5 6.5L21 8l-2 10H5z"/>',
    h8swap: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M7 4 3 8l4 4M3 8h14M17 20l4-4-4-4M21 16H7"/>',
    h8moon: '<path fill="currentColor" d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5"/>',
    h8eyeoff: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M3 3l18 18M10.6 6.1A9.8 9.8 0 0 1 12 6c5 0 9 6 9 6a16 16 0 0 1-3.2 3.6M6.4 7.9C4.2 9.5 3 12 3 12s4 6 9 6c1.4 0 2.6-.4 3.7-1"/>',
    h8shield: '<path fill="currentColor" d="M12 2.5 4.5 5.5v5.7c0 4.6 3.2 8.9 7.5 10.3 4.3-1.4 7.5-5.7 7.5-10.3V5.5z"/>',
    h8area: '<circle cx="12" cy="12" r="8.5" fill="none" stroke="currentColor" stroke-width="2" stroke-dasharray="3 3"/><circle cx="12" cy="12" r="2.5" fill="currentColor"/>',
    h8nogps: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M3 3l18 18"/><path fill="currentColor" d="M12 2.5a7 7 0 0 1 7 7c0 1.6-.7 3.4-1.7 5.1L9 6.3a7 7 0 0 1 3-3.8M6.1 8.2l8.9 8.9C13.3 19.4 12 21 12 21s-7-7-7-12c0-.3 0-.5.1-.8"/>',
    h8cam: '<path fill="currentColor" d="M9 4h6l1.5 2H20a1.5 1.5 0 0 1 1.5 1.5v10A1.5 1.5 0 0 1 20 19H4a1.5 1.5 0 0 1-1.5-1.5v-10A1.5 1.5 0 0 1 4 6h3.5zm3 4a4.5 4.5 0 1 0 0 9 4.5 4.5 0 0 0 0-9"/>',
    h8rec: '<circle cx="12" cy="12" r="9" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="12" cy="12" r="4.5" fill="currentColor"/>',
    h8hand: '<path fill="currentColor" d="M8 11V5.5a1.5 1.5 0 0 1 3 0V10h.5V4a1.5 1.5 0 0 1 3 0v6h.5V5.5a1.5 1.5 0 0 1 3 0V14a7 7 0 0 1-7 7h-.4a6 6 0 0 1-4.8-2.4L3.3 15a1.5 1.5 0 0 1 2.3-1.9L8 15z"/>',
    h8bubble: '<path fill="currentColor" d="M4 4h16a1.5 1.5 0 0 1 1.5 1.5v10A1.5 1.5 0 0 1 20 17H10l-5 4v-4H4a1.5 1.5 0 0 1-1.5-1.5v-10A1.5 1.5 0 0 1 4 4"/>',
    h8doc: '<path fill="currentColor" d="M6 2.5h8l5 5V20a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 5 20V4a1.5 1.5 0 0 1 1-1.5m7.5 1V8H18M8 12h8v1.6H8zm0 3.5h8v1.6H8z"/>',
    h8timer: '<circle cx="12" cy="13" r="8" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M12 9v4l2.5 1.5M9.5 2.5h5"/>',
    h8door: '<path fill="currentColor" d="M5 3h10a1 1 0 0 1 1 1v16H5zm7 8.5a1 1 0 1 0 0 2 1 1 0 0 0 0-2M17 7h2.5v13H22v1.5H2V20h2V7h-.01z" opacity=".95"/>',
  });

  /* ---------- people & crew (invented) ---------- */
  const AV = (n) => 'assets/clubs-b/' + n;
  H.ME = { n: '我', full: '探索者', av: 'assets/avatar.jpg' };
  H.MATE = { n: '小满', av: AV('memoji-2.webp') };
  H.FRIENDS = [
    { id: 'f1', n: '小满', av: AV('memoji-2.webp'), sub: '一起玩过 3 次' },
    { id: 'f2', n: '周一一', av: AV('memoji-3.webp'), sub: '同一俱乐部' },
    { id: 'f3', n: '阿柚', av: AV('memoji-1.webp'), sub: '一起玩过 1 次' },
  ];
  H.CODE = 'K7Q2M9XH4P'; // invented sample, shaped like a crew code (10 chars, 23456789A–Z without I/O)
  H.STORY = '雨后街角 · 试玩版';
  H.PHRASES = [
    { id: 'compare-clues', t: '对一下线索', st: 'builtin' },
    { id: 'check-order', t: '核对顺序', st: 'builtin' },
    { id: 'need-hint', t: '需要提示', st: 'builtin' },
    { id: 'wait-for-me', t: '等我一下', st: 'builtin' },
    { id: 'my-turn', t: '轮到我了', st: 'builtin' },
    { id: 'ready-next', t: '准备去下一站', st: 'builtin' },
  ];
  H.CUSTOM0 = () => [
    { id: 'c1', t: '这边看完了', st: 'approved' },
    { id: 'c2', t: '我在路口等你', st: 'pending' },
    { id: 'c3', t: '加我微信细聊', st: 'rejected', why: '含联系方式' },
  ];
  H.CANDIDATES = ['红色门牌', '第三根灯柱', '褪色的海报', '邮筒旁的台阶'];
  H.normCode = (s) => { const c = String(s || '').trim().toUpperCase().replace(/[\s-]/g, ''); return /^[23456789ABCDEFGHJKLMNPQRSTUVWXYZ]{10}$/.test(c) ? c : null; };
  H.fmtCode = (c) => c.slice(0, 4) + ' ' + c.slice(4, 8) + ' ' + c.slice(8);
  // phrase rule (StudioCrewPhrase.normalized): 1–40 chars, Han / latin / digits / common punctuation, no contact info
  H.checkPhrase = (s) => {
    const t = String(s || '').trim();
    if (!t) return { ok: false, why: '' };
    if ([...t].length > 40) return { ok: false, why: '最多 40 字' };
    if (!/^[\u4e00-\u9fffA-Za-z0-9 ，。！？、；：,.!?;:‘’“”《》（）()…-]+$/.test(t)) return { ok: false, why: '仅限中英文、数字和常用标点' };
    if (/[a-z0-9]+\.[a-z]{2,}|[0-9]{7}|微信|手机号|身份证|银行卡|私信/i.test(t.replace(/[\s-]/g, ''))) return { ok: false, why: '不能含联系方式或个人信息' };
    if (t.toUpperCase().indexOf(H.CODE) >= 0) return { ok: false, why: '不能含队伍短码' };
    return { ok: true, t };
  };

  /* ---------- per-page store: reset when the review panel picks a state, kept across our own transitions ---------- */
  const STORES = {}; const LAST = {}; let keep = false;
  H.store = (id, state, init) => {
    if (!STORES[id] || (!keep && LAST[id] !== state)) STORES[id] = init(state);
    LAST[id] = state; keep = false;
    return STORES[id];
  };
  // read a page's store without resetting it (another page shares it)
  H.peek = (id, init) => { if (!STORES[id]) STORES[id] = init('normal'); return STORES[id]; };
  H.top = () => { const s = P.nav.stack(); return s[s.length - 1] || { state: 'normal' }; };
  // re-render the top page, keeping its store (and scroll)
  H.go = (state) => {
    const screens = document.querySelectorAll('#stack > .screen'); const cur = screens[screens.length - 1];
    const y = cur ? cur.scrollTop : 0;
    keep = true; P.nav.setState(state || H.top().state);
    requestAnimationFrame(() => { const s = document.querySelectorAll('#stack > .screen'); const n = s[s.length - 1]; if (n) n.scrollTop = y; });
  };
  H.live = (root) => !!root && root.isConnected && [...document.querySelectorAll('#stack > .screen')].pop() === root;
  H.cb = (name, arg) => ` data-h8="${name}"${arg !== undefined ? ` data-h8a='${esc(JSON.stringify(arg))}'` : ''}`;
  H.hap = (n) => { if (P.haptic) P.haptic(n); };
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-h8]');
    const phone = document.getElementById('phone');
    if (!t || !phone || !phone.contains(t)) return;
    const fn = H.fn[t.dataset.h8]; if (!fn) return;
    let arg; try { arg = t.dataset.h8a ? JSON.parse(t.dataset.h8a) : undefined; } catch (_) { arg = t.dataset.h8a; }
    if (t.closest('.dialog,.asheet')) P.closeOverlays();
    fn(arg, t);
  });
  // a confirm whose OK runs an H8 function (dialog buttons take attrs → data-h8 / data-h8a)
  H.confirm = (o) => P.openDialog({ title: o.title, msg: o.msg, ok: o.ok, danger: !!o.danger, then: o.fn ? { h8: o.fn, h8a: o.arg === undefined ? 'null' : JSON.stringify(o.arg) } : { toast: o.toast || o.ok } });

  /* ---------- shared pieces ---------- */
  H.av = (p, size, o) => { const x = o || {}; return `<span class="h8-av${x.off ? ' off' : ''}${x.on ? ' on' : ''}" style="--z:${size || 40}px"><img src="${p.av}" alt=""></span>`; };
  H.pill = (text, tone, ic) => `<span class="h8-pill ${tone || ''}">${ic ? I(ic, 12) : ''}${esc(text)}</span>`;
  H.banner = (kind) => {
    if (kind === 'offline') return P.ui.offline();
    if (kind === 'partner-offline') return `<div class="h8-ban warn" role="status">${H.av(H.MATE, 22, { off: true })}<span><b>小满 离线</b> · 5 分钟前在线</span><button type="button" class="h8-ban-b" data-toast="上线后会收到提醒">提醒我</button></div>`;
    if (kind === 'expired') return `<div class="h8-ban err" role="status">${I('h8timer', 16)}<span><b>小队已到期</b> · 试玩房已关闭</span><button type="button" class="h8-ban-b" data-push="studio-crew" data-pstate="expired">查看</button></div>`;
    return '';
  };
  // the two seats strip (seat 1 = role A, seat 2 = role B)
  H.seats = (o) => {
    const x = o || {};
    const mate = x.mate === false ? null : H.MATE;
    const seat = (n, role, who, lead, off, mine) => who
      ? `<button type="button" class="h8-seat${mine ? ' mine' : ''}"${x.tap ? x.tap(n, who) : ''}>${H.av(who, 52, { off, on: !off })}${lead ? `<i class="h8-crown" aria-label="队长">${I('h8crown', 12)}</i>` : ''}<b>${esc(who.n)}</b><span>${n} 号席 · 角色 ${role}</span></button>`
      : `<button type="button" class="h8-seat empty"${x.empty || ''}><span class="h8-ghost">${I('plus', 20)}</span><b>空席</b><span>${n} 号席 · 角色 ${role}</span></button>`;
    const meFirst = x.mySeat !== 2;
    const s1 = meFirst ? seat(1, 'A', H.ME, x.lead !== 2, false, true) : seat(1, 'A', mate, x.lead !== 2, !!x.mateOff, false);
    const s2 = meFirst ? seat(2, 'B', mate, x.lead === 2, !!x.mateOff, false) : seat(2, 'B', H.ME, x.lead === 2, false, true);
    return `<div class="h8-seats">${s1}<span class="h8-link" aria-hidden="true"></span>${s2}</div>`;
  };
  H.lockTag = (t) => `<span class="h8-lock">${I('lock', 12)}${esc(t || '仅你可见')}</span>`;
  H.skel = () => `<div class="pad gap12" style="margin-top:8px"><div class="sk" style="height:150px;border-radius:22px"></div><div class="sk" style="height:56px"></div><div class="sk" style="height:56px"></div><div class="sk" style="height:56px"></div></div>`;
  H.denied = (title, detail) => P.ui.noPermission({ title: title || '无法查看', detail: detail || '登录会话已变化，请重新打开', action: { label: '返回', on: { back: '' } } });

  /* ---------- review tracker ---------- */
  if (P.reviewBets && !P.reviewBets.studio) {
    P.reviewBets.studio = { zh: '主题工作室 · 双人小队（H8）', en: 'Theme studio · two-seat crew (H8)', lane: 'proto/studio-h8-1224', report: 'pages/studio/h8-00-shared.js' };
    if (P.reviewBetOrder && P.reviewBetOrder.indexOf('studio') < 0) P.reviewBetOrder.unshift('studio');
  }
  P.review = P.review || {};
  const R = (id, note) => { P.review[id] = { kind: 'new', status: 'pending', date: '12-22', bet: 'studio', note }; };
  R('studio-crew', '双人小队：创建 / 凭 10 位短码加入 / 两个席位与角色 / 私密短码 30 秒后隐藏 / 交出队长 / 退出或解散 / 2 小时到期 / 免费试玩房；邀请为弹层卡片');
  R('studio-crew-room', '免费试玩房：本队消息只发短句；发送前确认，回执未核实单独标出；举报一条短句；免打扰');
  R('studio-crew-phrases', '本队短句：6 句内置 + 自定义短句先审核后发送（待审核 / 已通过 / 未通过），本队免打扰，举报');
  R('studio-companion', '本局搭档：再搭档 / 互认角色 / 临时分享区域，各自双方同意；手动点选约 500 米区域，2 分钟失效，不读取定位，可随时停止');
  R('studio-discuss', '候选讨论与感谢星：选候选项发给搭档（我倾向 / 有疑问 / 请核对），准备好 / 求助 / 请提示，结束后只能送感谢星');
  R('studio-role', '私密角色页：每个席位只看到自己的线索页，另一席位打不开；等待另一角色作答；切到后台隐藏');
  R('studio-consent', '同意页：区域分享 / 本局记忆 / 相机对照，双方同意、待同意、已过期、已拒绝、已撤回');

  /* ---------- styles (dark player tokens; 16 pt margins) ---------- */
  if (!document.getElementById('h8-css')) {
    const st = document.createElement('style'); st.id = 'h8-css';
    st.textContent = `
.h8-pad{padding:0 16px}
.h8-hero{margin:4px 16px 0;padding:18px 16px 16px;border-radius:24px;background:var(--elev);border:.5px solid var(--line);position:relative;overflow:hidden}
.h8-hero::before{content:"";position:absolute;inset:-40% -20% auto;height:180px;background:radial-gradient(50% 60% at 50% 50%,color-mix(in srgb,var(--jade,#5FC2A4) 22%,transparent),transparent);pointer-events:none}
.h8-hero>*{position:relative}
.h8-hero h2{margin:0;font:700 22px/1.2 var(--sysd)}
.h8-hero .sub{margin-top:4px;color:var(--ink2);font-size:13px;display:flex;flex-wrap:wrap;gap:6px}
.h8-pill{display:inline-flex;align-items:center;gap:4px;height:24px;padding:0 9px;border-radius:12px;background:var(--r3-fill,rgba(255,255,255,.08));color:var(--ink2);font:600 12px var(--sys);white-space:nowrap}
.h8-pill.jade{color:var(--jade,#5FC2A4);background:color-mix(in srgb,var(--jade,#5FC2A4) 16%,transparent)}
.h8-pill.gold{color:var(--gold,#D9B54A);background:color-mix(in srgb,var(--gold,#D9B54A) 16%,transparent)}
.h8-pill.red{color:var(--red);background:color-mix(in srgb,var(--red) 15%,transparent)}
.h8-pill.mute{color:var(--ink3)}
.h8-seats{display:flex;align-items:center;justify-content:center;gap:0;margin-top:16px}
.h8-seat{flex:1;display:flex;flex-direction:column;align-items:center;gap:4px;background:none;border:0;padding:8px 4px;border-radius:18px;cursor:pointer;position:relative;transition:transform .3s var(--spring)}
.h8-seat:active{transform:scale(.96)}
.h8-seat b{font:600 15px var(--sys)}
.h8-seat span{font-size:12px;color:var(--ink3)}
.h8-seat.mine b::after{content:"（我）";color:var(--ink3);font-weight:400;font-size:12px}
.h8-seat .h8-crown{position:absolute;top:4px;left:calc(50% + 14px);width:22px;height:22px;border-radius:11px;background:var(--gold,#D9B54A);color:#15110D;display:grid;place-items:center;font-style:normal}
.h8-ghost{width:52px;height:52px;border-radius:50%;display:grid;place-items:center;border:1.5px dashed color-mix(in srgb,var(--ink3) 70%,transparent);color:var(--ink3)}
.h8-seat.empty b{color:var(--ink2)}
.h8-seat.pop{animation:h8pop .62s var(--spring)}
.h8-link{width:36px;height:2px;border-radius:1px;background:repeating-linear-gradient(90deg,var(--ink3) 0 4px,transparent 4px 8px);margin-top:-30px;opacity:.6}
.h8-av{width:var(--z);height:var(--z);border-radius:50%;position:relative;display:inline-block;flex:0 0 auto}
.h8-av img{width:100%;height:100%;border-radius:50%;object-fit:cover;display:block;background:var(--raised)}
.h8-av.on::after,.h8-av.off::after{content:"";position:absolute;right:0;bottom:0;width:calc(var(--z) * .26);height:calc(var(--z) * .26);min-width:8px;min-height:8px;border-radius:50%;background:var(--jade,#5FC2A4);box-shadow:0 0 0 2px var(--elev)}
.h8-av.off::after{background:var(--ink3)}
.h8-av.off img{filter:grayscale(.7) brightness(.8)}
.h8-ban{display:flex;align-items:center;gap:10px;margin:4px 16px 12px;padding:10px 12px;border-radius:16px;background:var(--elev);border:.5px solid var(--line);font-size:13px;color:var(--ink2)}
.h8-ban b{color:var(--ink)}
.h8-ban>span:not(.h8-av):not(.h8-pill){flex:1;min-width:0}
.h8-ban.warn{border-color:color-mix(in srgb,var(--gold,#D9B54A) 35%,transparent)}
.h8-ban.err{border-color:color-mix(in srgb,var(--red) 40%,transparent);color:var(--ink2)}
.h8-ban.err>svg{color:var(--red)}
.h8-ban-b{border:0;background:var(--r3-fill,rgba(255,255,255,.08));color:var(--ink);font:600 13px var(--sys);height:30px;padding:0 12px;border-radius:15px;cursor:pointer}
.h8-lock{display:inline-flex;align-items:center;gap:4px;font:600 12px var(--sys);color:var(--jade,#5FC2A4)}
.h8-cta{padding:20px 16px 8px;display:flex;flex-direction:column;gap:10px}
.h8-row2{display:flex;gap:10px}.h8-row2>*{flex:1}
.h8-card{margin:0 16px;background:var(--elev);border-radius:20px;border:.5px solid var(--line);overflow:hidden}
.h8-card+.h8-card{margin-top:10px}
.h8-ci{display:flex;align-items:center;gap:12px;padding:12px 16px;min-height:52px;width:100%;background:none;border:0;text-align:left;cursor:pointer;color:var(--ink)}
.h8-ci+.h8-ci{box-shadow:inset 0 .5px 0 var(--line)}
.h8-ci:active{background:var(--r3-press,rgba(255,255,255,.05))}
.h8-ci .ic{width:30px;height:30px;border-radius:8px;display:grid;place-items:center;background:var(--raised);color:var(--ink);flex:0 0 auto}
.h8-ci .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:1px}
.h8-ci .tx b{font:500 16px var(--sys)}
.h8-ci .tx span{font-size:12.5px;color:var(--ink3)}
.h8-ci .v{color:var(--ink3);font-size:14px;white-space:nowrap}
.h8-ci .chev{color:var(--ink3);width:14px;height:14px}
.h8-ci.danger b{color:var(--red)}
.h8-ci[disabled]{opacity:.45;pointer-events:none}
.h8-gt{margin:22px 32px 7px;font-size:13px;color:var(--ink3);display:flex;justify-content:space-between;align-items:center}
.h8-gf{margin:7px 32px 0;font-size:12.5px;color:var(--ink3)}
.h8-tg{width:51px;height:31px;border-radius:16px;background:rgba(120,120,128,.32);position:relative;border:0;cursor:pointer;transition:background .25s;flex:0 0 auto}
.h8-tg::after{content:"";position:absolute;top:2px;left:2px;width:27px;height:27px;border-radius:50%;background:#fff;box-shadow:0 2px 6px rgba(0,0,0,.25);transition:transform .34s var(--spring)}
.h8-tg.on{background:var(--jade,#5FC2A4)}.h8-tg.on::after{transform:translateX(20px)}
.h8-code{font:700 30px/1 var(--mono);letter-spacing:3px;text-align:center;padding:18px 0 6px}
.h8-ring{--p:1;width:44px;height:44px;border-radius:50%;background:conic-gradient(var(--jade,#5FC2A4) calc(var(--p) * 360deg),var(--r3-fill,rgba(255,255,255,.08)) 0);display:grid;place-items:center;flex:0 0 auto;transition:--p .9s linear}
.h8-ring i{width:36px;height:36px;border-radius:50%;background:var(--elev);display:grid;place-items:center;font:700 12px var(--mono);font-style:normal;color:var(--ink)}
.h8-ring.warn{background:conic-gradient(var(--gold,#D9B54A) calc(var(--p) * 360deg),var(--r3-fill,rgba(255,255,255,.08)) 0)}
.h8-field{display:flex;align-items:center;gap:8px;margin:0 16px;min-height:52px;padding:0 14px;border-radius:16px;background:var(--elev);border:1px solid var(--line);transition:border-color .2s}
.h8-field:focus-within{border-color:color-mix(in srgb,var(--ink) 45%,transparent)}
.h8-field.err{border-color:var(--red)}
.h8-field.ok{border-color:color-mix(in srgb,var(--jade,#5FC2A4) 70%,transparent)}
.h8-field input{flex:1;min-width:0;background:none;border:0;outline:none;color:var(--ink);font:500 17px var(--sys)}
.h8-field input.mono{font:600 18px var(--mono);letter-spacing:2px;text-transform:uppercase}
.h8-field input.mono::placeholder{font:500 16px var(--sys);letter-spacing:0;text-transform:none}
.h8-field .cnt{font:12px var(--mono);color:var(--ink3)}
.h8-hint{margin:6px 32px 0;font-size:12.5px;color:var(--ink3);min-height:17px}
.h8-hint.err{color:var(--red)}
.h8-msgs{display:flex;flex-direction:column;gap:10px;padding:4px 16px 24px;min-height:560px}
.h8-sys{align-self:center;font-size:12px;color:var(--ink3);padding:2px 10px;border-radius:10px;background:var(--r3-fill,rgba(255,255,255,.06))}
.h8-m{display:flex;gap:8px;align-items:flex-end;max-width:86%}
.h8-m.me{align-self:flex-end;flex-direction:row-reverse}
.h8-m .bd{display:flex;flex-direction:column;gap:3px}
.h8-m.me .bd{align-items:flex-end}
.h8-m .who{font-size:11.5px;color:var(--ink3);padding:0 4px}
.h8-bub{padding:9px 13px;border-radius:18px;background:var(--elev);border:.5px solid var(--line);font-size:15.5px;cursor:pointer;text-align:left;color:var(--ink)}
.h8-m.me .h8-bub{background:var(--r3-pri-bg,#F2EBDF);color:var(--r3-pri-fg,#15110D);border:0}
.h8-m.new,.h8-new{animation:h8in .5s var(--spring)}
.h8-tick{font-size:11px;color:var(--ink3);display:inline-flex;gap:3px;align-items:center;padding:0 4px}
.h8-tick.warn{color:var(--gold,#D9B54A)}
.h8-tick .sp{width:10px;height:10px;border-radius:50%;border:1.5px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.h8-kind{display:inline-flex;align-items:center;gap:4px;font:600 11.5px var(--sys);color:var(--ink3);margin-bottom:2px}
.h8-dock{position:sticky;bottom:0;z-index:5;padding:10px 16px 30px;background:linear-gradient(transparent,var(--bg) 30%);display:flex;gap:8px;align-items:center}
.h8-dock .h8-cmp{flex:1;height:44px;border-radius:22px;border:.5px solid var(--glass-edge);background:var(--glass);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:var(--ink2);font:500 15px var(--sys);text-align:left;padding:0 16px;display:flex;align-items:center;gap:8px;cursor:pointer}
.h8-dock .h8-cmp:active{transform:scale(.98)}
.h8-round{width:44px;height:44px;border-radius:22px;border:.5px solid var(--glass-edge);background:var(--glass);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:var(--ink);display:grid;place-items:center;cursor:pointer;flex:0 0 auto;transition:transform .25s var(--spring)}
.h8-round:active{transform:scale(.9)}
.h8-grid{display:grid;grid-template-columns:1fr 1fr;gap:8px;padding:0 16px}
.h8-ph{min-height:52px;border-radius:16px;border:.5px solid var(--line);background:var(--elev);color:var(--ink);font:500 15px var(--sys);padding:8px 12px;text-align:left;cursor:pointer;display:flex;align-items:center;gap:8px;transition:transform .25s var(--spring)}
.h8-ph:active{transform:scale(.96)}
.h8-ph[disabled]{opacity:.45;pointer-events:none}
.h8-ph small{color:var(--ink3);font-size:11px;margin-left:auto}
.h8-sheet{padding:4px 0 8px}
.h8-sheet h4{margin:0 16px 4px;font:700 20px var(--sysd)}
.h8-inv{display:flex;flex-direction:column;align-items:center;text-align:center;gap:6px;padding:4px 16px 0}
.h8-inv b{font:700 19px var(--sysd)}
.h8-inv p{margin:0;color:var(--ink2);font-size:14px}
.h8-tick-card{margin:14px 16px 0;padding:14px 16px;border-radius:20px;background:var(--elev);border:.5px solid var(--line)}
.h8-tick-card .h8-seats{margin-top:4px}
.h8-meta{display:flex;flex-wrap:wrap;gap:6px;justify-content:center;margin-top:10px}
.h8-map{position:relative;margin:0 16px;height:250px;border-radius:20px;overflow:hidden;border:.5px solid var(--line);background:#1d1914;cursor:crosshair;touch-action:manipulation}
.h8-map svg.base{position:absolute;inset:0;width:100%;height:100%}
.h8-map.locked{cursor:default}
.h8-zone{position:absolute;width:84px;height:84px;margin:-42px 0 0 -42px;border-radius:50%;display:grid;place-items:center;pointer-events:none;animation:h8zone .55s var(--spring)}
.h8-zone.me{background:color-mix(in srgb,var(--jade,#5FC2A4) 30%,transparent);border:2px solid var(--jade,#5FC2A4)}
.h8-zone.mate{background:color-mix(in srgb,var(--gold,#D9B54A) 30%,transparent);border:2px solid var(--gold,#D9B54A)}
.h8-zone.draft{border-style:dashed}
.h8-zone em{font:700 11px var(--sys);font-style:normal;padding:2px 6px;border-radius:8px;background:rgba(0,0,0,.55);color:#fff}
.h8-map .h8-mapchips{position:absolute;left:10px;top:10px;display:flex;gap:6px;flex-wrap:wrap;pointer-events:none}
.h8-map .h8-mapchips .h8-pill{background:rgba(21,17,13,.72);backdrop-filter:blur(10px)}
.h8-map .h8-zoom{position:absolute;right:10px;bottom:10px;display:flex;flex-direction:column;gap:6px}
.h8-map .h8-zoom button{width:34px;height:34px;border-radius:17px;border:.5px solid var(--glass-edge);background:rgba(21,17,13,.72);color:var(--ink);display:grid;place-items:center;cursor:pointer}
.h8-map.off{filter:grayscale(.6) brightness(.6)}
.h8-offer{margin:0 16px;padding:14px 16px;border-radius:20px;background:var(--elev);border:.5px solid var(--line);display:flex;flex-direction:column;gap:10px}
.h8-offer+.h8-offer{margin-top:10px}
.h8-offer .hd{display:flex;align-items:center;gap:10px}
.h8-offer .hd .ic{width:34px;height:34px;border-radius:10px;display:grid;place-items:center;background:var(--raised);flex:0 0 auto}
.h8-offer .hd b{font:600 16px var(--sys);flex:1}
.h8-offer .acts{display:flex;gap:8px}
.h8-offer .acts .btn{height:40px;font-size:15px;flex:1}
.h8-offer.hl{border-color:color-mix(in srgb,var(--jade,#5FC2A4) 55%,transparent);animation:h8glow 1.6s ease 2}
.h8-who2{display:flex;gap:8px;flex-wrap:wrap}
.h8-who2 span{display:inline-flex;align-items:center;gap:6px;font-size:12.5px;color:var(--ink2)}
.h8-who2 i{width:8px;height:8px;border-radius:4px;background:var(--ink3)}
.h8-who2 i.y{background:var(--jade,#5FC2A4)}.h8-who2 i.w{background:var(--gold,#D9B54A)}.h8-who2 i.n{background:var(--red)}
.h8-clue{margin:0 16px;padding:20px 18px;border-radius:22px;background:linear-gradient(160deg,#2b241c,#1f1a14);border:.5px solid color-mix(in srgb,var(--gold,#D9B54A) 30%,transparent);position:relative;overflow:hidden}
.h8-clue::after{content:"";position:absolute;right:-30px;top:-30px;width:120px;height:120px;border-radius:50%;border:10px solid color-mix(in srgb,var(--gold,#D9B54A) 10%,transparent)}
.h8-clue .lbl{display:flex;justify-content:space-between;align-items:center;font-size:12px;color:var(--ink3)}
.h8-clue p{margin:12px 0 0;font:500 18px/1.55 var(--sys);color:var(--ink)}
.h8-clue.blur p{filter:blur(9px);user-select:none}
.h8-role{display:flex;align-items:center;gap:12px;margin:4px 16px 14px}
.h8-role .badge{width:56px;height:56px;border-radius:18px;display:grid;place-items:center;font:800 26px var(--sysd);background:var(--jade,#5FC2A4);color:#15110D}
.h8-role .badge.b{background:var(--gold,#D9B54A)}
.h8-role b{font:700 22px var(--sysd);display:block}
.h8-cand{display:flex;align-items:center;gap:12px;padding:12px 16px;width:100%;border:0;background:none;color:var(--ink);text-align:left;cursor:pointer}
.h8-cand+.h8-cand{box-shadow:inset 0 .5px 0 var(--line)}
.h8-cand .n{width:28px;height:28px;border-radius:9px;background:var(--raised);display:grid;place-items:center;font:700 13px var(--sys);flex:0 0 auto}
.h8-cand .tx{flex:1;font:500 16px var(--sys)}
.h8-cand .tag{font-size:12px}
.h8-sig{display:flex;gap:8px;padding:0 16px}
.h8-sig button{flex:1;height:64px;border-radius:18px;border:.5px solid var(--line);background:var(--elev);color:var(--ink);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font:600 13px var(--sys);cursor:pointer;transition:transform .25s var(--spring)}
.h8-sig button:active{transform:scale(.94)}
.h8-sig button[disabled]{opacity:.4;pointer-events:none}
.h8-star{width:132px;height:132px;margin:18px auto 6px;border-radius:50%;border:0;display:grid;place-items:center;cursor:pointer;background:radial-gradient(circle,color-mix(in srgb,var(--gold,#D9B54A) 30%,transparent),transparent 70%);color:var(--gold,#D9B54A);position:relative;transition:transform .3s var(--spring)}
.h8-star:active{transform:scale(.9)}
.h8-star svg{width:84px;height:84px;filter:drop-shadow(0 6px 18px color-mix(in srgb,var(--gold,#D9B54A) 45%,transparent))}
.h8-star.sent svg{animation:h8star .8s var(--spring)}
.h8-star[disabled]{cursor:default}
.h8-burst{position:absolute;inset:0;pointer-events:none}
.h8-burst i{position:absolute;left:50%;top:50%;width:10px;height:10px;margin:-5px;color:var(--gold,#D9B54A);animation:h8burst .9s var(--ease) forwards}
.h8-cons{display:flex;flex-direction:column;align-items:center;text-align:center;padding:8px 24px 0;gap:8px}
.h8-cons .big{width:76px;height:76px;border-radius:24px;display:grid;place-items:center;background:color-mix(in srgb,var(--jade,#5FC2A4) 18%,transparent);color:var(--jade,#5FC2A4)}
.h8-cons .big svg{width:38px;height:38px}
.h8-cons h2{margin:6px 0 0;font:700 24px/1.25 var(--sysd)}
.h8-li{display:flex;gap:12px;align-items:center;padding:11px 16px}
.h8-li+.h8-li{box-shadow:inset 0 .5px 0 var(--line)}
.h8-li .k{width:26px;height:26px;border-radius:13px;display:grid;place-items:center;flex:0 0 auto}
.h8-li .k.y{background:color-mix(in srgb,var(--jade,#5FC2A4) 18%,transparent);color:var(--jade,#5FC2A4)}
.h8-li .k.n{background:color-mix(in srgb,var(--red) 16%,transparent);color:var(--red)}
.h8-li span{font-size:15px}
.h8-cover{position:absolute;inset:0;z-index:30;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px;background:rgba(21,17,13,.6);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);color:var(--ink2)}
.h8-cover svg{width:40px;height:40px;color:var(--ink)}
@keyframes h8pop{0%{transform:scale(.6);opacity:0}60%{transform:scale(1.08);opacity:1}100%{transform:none}}
@keyframes h8in{0%{transform:translateY(14px) scale(.96);opacity:0}100%{transform:none;opacity:1}}
@keyframes h8zone{0%{transform:scale(.3);opacity:0}70%{transform:scale(1.08);opacity:1}100%{transform:none}}
@keyframes h8glow{50%{box-shadow:0 0 0 4px color-mix(in srgb,var(--jade,#5FC2A4) 25%,transparent)}}
@keyframes h8star{0%{transform:scale(.7) rotate(-14deg)}55%{transform:scale(1.18) rotate(6deg)}100%{transform:none}}
@keyframes h8burst{0%{transform:translate(0,0) scale(.4);opacity:1}100%{transform:translate(var(--dx),var(--dy)) scale(1);opacity:0}}
@media (prefers-reduced-motion: reduce){.h8-seat.pop,.h8-m.new,.h8-zone,.h8-offer.hl,.h8-star.sent svg,.h8-burst i{animation:none!important}}
.reduce-motion .h8-seat.pop,.reduce-motion .h8-m.new,.reduce-motion .h8-zone,.reduce-motion .h8-star.sent svg,.reduce-motion .h8-burst i{animation:none!important}
`;
    document.head.appendChild(st);
  }
  // a cell row: {ic, t, s, v, on (declarative attrs object) | cb (string attrs), danger, chev}
  H.ci = (o) => `<button type="button" class="h8-ci${o.danger ? ' danger' : ''}"${o.on ? P.ui.attrs(o.on) : ''}${o.cb || ''}${o.disabled ? ' disabled' : ''}>${o.ic ? `<span class="ic"${o.tint ? ` style="background:${o.tint};color:#15110D"` : ''}>${I(o.ic, 17)}</span>` : ''}<span class="tx"><b>${esc(o.t)}</b>${o.s ? `<span>${esc(o.s)}</span>` : ''}</span>${o.v != null ? `<span class="v">${o.v}</span>` : ''}${o.tg != null ? `<span class="h8-tg${o.tg ? ' on' : ''}" role="switch" aria-checked="${o.tg ? 'true' : 'false'}"></span>` : ''}${o.chev === false || o.tg != null ? '' : I('chev', 14).replace('<svg', '<svg class="chev"')}</button>`;
  H.burst = (host) => {
    if (!host) return; const b = document.createElement('span'); b.className = 'h8-burst';
    for (let i = 0; i < 10; i++) { const a = (i / 10) * Math.PI * 2; const e = document.createElement('i'); e.style.setProperty('--dx', Math.round(Math.cos(a) * 80) + 'px'); e.style.setProperty('--dy', Math.round(Math.sin(a) * 80) + 'px'); e.innerHTML = I('star', 10); b.appendChild(e); }
    host.appendChild(b); setTimeout(() => b.remove(), 1000);
  };
})(window.Proto);
