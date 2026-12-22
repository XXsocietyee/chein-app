/* studio2-invite · 请人试玩: the author asks one to three friends to play a version that is not published yet.
   Spec: handoff/ui2-1222/r2-phones.html §C #iv (1 author · 2 the friend).
   Two page ids:
     studio2-invite       the author: black card with the cover, version and a six-character code; 二维码 turns the card over
                          (Reduce Motion: cross-fade); 收回 strikes the code out and greys the share row, 换一个新码 makes a new one;
                          friends pop into the avatar row as they arrive; 开始试玩 turns black once one friend is there.
     studio2-invite-join  the friend: full-screen cover, who invites, who is already in (three faces and +N), 加入.
   Server contract draft (12-22): a code lasts one day (expiresInDays: 1, the page shows expiresAt); up to 36 testers per
   version; renewing a live code keeps it and extends it, after 收回 or once it has run out it makes a new one; a wrong, expired or withdrawn
   code gets one answer (这个码不能用了); 5 wrong tries block for 15 minutes. The start signal is not in the contract yet.
   The code never contains 0, O, 1, I or L. The QR here is a placeholder pattern drawn from the code; the native page uses Core Image.
   The server cannot create, expire or withdraw such a code yet: the native page shows the not-open state in a real build. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const PG = 'studio2-invite';
  const PJ = 'studio2-invite-join';

  Object.assign(P.stateNames, {
    'iv-wait': '等朋友', 'iv-one': '1 人到了', 'iv-two': '2 人到了', 'iv-qr': '二维码面', 'iv-withdrawn': '码已收回', 'iv-withdrawn-empty': '码已收回 · 没人', 'iv-expired': '码过期了', 'iv-new': '换了新码', 'iv-not-open': '还没开放',
    'iv-many': '12 人到了', 'iv-full': '人满了', 'iv-soon': '今天到期',
    'iv-open': '收到邀请', 'iv-joined': '已加入', 'iv-unusable': '码不能用', 'iv-blocked': '试得太多',
  });
  P.parents[PG] = 'studio2-publish';
  P.parents[PJ] = 'home';

  /* ---------------- logic (ported 1:1 to Studio2InviteModel.swift) ---------------- */
  const IV = (P.s2invite = {});
  IV.ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789'; // no 0, O, 1, I, L
  IV.LENGTH = 6;
  IV.MAX = 36; // testers per version, not counting the author (results need at least 5 groups)
  IV.DAYS = 1; // expiresInDays: a code is valid for one day by default
  IV.FACES = 3; // faces shown before +N
  IV.isValid = (c) => typeof c === 'string' && c.length === IV.LENGTH && [...c].every((x) => IV.ALPHABET.includes(x));
  IV.normalize = (s) => String(s || '').toUpperCase().replace(/[^A-Z0-9]/g, '');
  IV.make = (rnd) => { let s = ''; for (let i = 0; i < IV.LENGTH; i++) s += IV.ALPHABET[Math.floor((rnd || Math.random)() * IV.ALPHABET.length)]; return s; };
  IV.spoken = (c) => [...c].join(' '); // VoiceOver reads it one character at a time
  IV.canStart = (m) => m.friends.length >= 1;
  IV.isFull = (m) => m.friends.length >= IV.MAX;
  IV.seatLine = (m) => IV.isFull(m) ? '人满了' : m.friends.length === 0 ? '等朋友加入' : m.friends.length === 1 ? `${m.friends[0][1]} 到了` : `${m.friends.length} 个人到了`;
  /* faces: the first three people (author first), then +N for the rest */
  IV.faces = (people) => ({ shown: people.slice(0, IV.FACES), more: Math.max(0, people.length - IV.FACES) });
  IV.expiry = (now) => new Date(now.getTime() + IV.DAYS * 864e5);
  /* 今天 / 明天 HH:mm 前有效, from expiresAt; never a fixed 24:00 */
  IV.expiryText = (at, now) => {
    const day = (d) => new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime();
    const diff = Math.round((day(at) - day(now)) / 864e5);
    const hm = `${String(at.getHours()).padStart(2, '0')}:${String(at.getMinutes()).padStart(2, '0')}`;
    const when = diff === 0 ? '今天' : diff === 1 ? '明天' : `${at.getMonth() + 1}月${at.getDate()}日`;
    return `${when} ${hm} 前有效`;
  };
  IV.withdraw = (m) => { m.withdrawn = true; m.flipped = false; };
  /* the code has run out: it looks and acts like a withdrawn one (the friend's page treats both the same) */
  IV.isExpired = (m, now) => !m.withdrawn && m.expiresAt.getTime() <= now.getTime();
  IV.isDead = (m, now) => m.withdrawn || IV.isExpired(m, now);
  /* withdrawn or run out: a new code (contract to confirm for run out); live: the same code, extended */
  IV.renew = (m, now, rnd) => {
    if (IV.isDead(m, now)) { let c; do { c = IV.make(rnd); } while (c === m.code); m.code = c; m.withdrawn = false; }
    m.expiresAt = IV.expiry(now);
  };
  IV.join = (m, f) => { if (IV.isDead(m, new Date()) || IV.isFull(m) || m.friends.some((x) => x[1] === f[1])) return false; m.friends.push(f); return true; };

  /* sample (prototype only; the native sample lives inside #if DEBUG) */
  const COVER = 'assets/fe-night.jpg';
  const AV = 'assets/avatar.jpg';
  const STORY = { name: '雨夜的来信', version: 4, chapters: 4, km: '1.5', author: '林然' };
  const POOL = [['乔', '乔乔'], ['周', '周也'], ['满', '小满']];
  const MORE = '阿北 小鹿 子墨 一禾 安安 春生 青青 大宇 米粒 夏至 远山 南风 若溪 木木 星河 晚晴 知秋 小山 白露 石头 阿杰 糖糖 冬冬 叶子 晓雨 小麦 半夏 西西 乐乐 果果 京京 小舟 嘉禾'.split(' ').map((n) => [n[0], n]);
  const crowd = (n) => POOL.concat(MORE).slice(0, n);

  /* ---------------- icons (spec symbols) ---------------- */
  const SV = {
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7"/>',
    copy: '<rect x="8.5" y="8.5" width="11" height="11" rx="3"/><path d="M15.5 8.5V7a2.5 2.5 0 00-2.5-2.5H7A2.5 2.5 0 004.5 7v6A2.5 2.5 0 007 15.5h1.5"/>',
    qr: '<rect x="4" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="1.5"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="1.5"/><path d="M14 14h2v2M20 14v6M14 20h2.5"/>',
    link: '<path d="M10 14a4 4 0 005.7 0l3-3A4 4 0 0013 5.3l-1 1M14 10a4 4 0 00-5.7 0l-3 3A4 4 0 0011 18.7l1-1"/>',
    chat: '<path d="M5 5h14a1.5 1.5 0 011.5 1.5v8A1.5 1.5 0 0119 16h-8l-4.5 4v-4H5a1.5 1.5 0 01-1.5-1.5v-8A1.5 1.5 0 015 5z"/>',
    share: '<path d="M12 15V4M8 7.5L12 3.5l4 4M6.5 11H6a1.5 1.5 0 00-1.5 1.5V18A1.5 1.5 0 006 19.5h12a1.5 1.5 0 001.5-1.5v-5.5A1.5 1.5 0 0018 11h-.5"/>',
  };
  const ic = (n) => `<svg class="${PG}-i" viewBox="0 0 24 24" aria-hidden="true">${SV[n]}</svg>`;

  /* placeholder QR drawn from the code (29 modules, three finder eyes, quiet zone in the card) */
  const qrSvg = (code) => {
    let s = 0; for (const ch of code) s = (s * 31 + ch.charCodeAt(0)) % 2147483647; s = s || 20261222;
    const R = () => (s = (s * 16807) % 2147483647) / 2147483647;
    let m = '';
    const eye = (x, y) => { m += `<path d="M${x} ${y}h7v7h-7z" fill="#111"/><path d="M${x + 1} ${y + 1}h5v5h-5z" fill="#fff"/><path d="M${x + 2} ${y + 2}h3v3h-3z" fill="#111"/>`; };
    for (let y = 2; y < 27; y++) for (let x = 2; x < 27; x++) { const a = x < 10 && y < 10, b = x > 18 && y < 10, c = x < 10 && y > 18; if (!a && !b && !c && R() > 0.52) m += `<path d="M${x} ${y}h1v1h-1z" fill="#111"/>`; }
    eye(2, 2); eye(20, 2); eye(2, 20);
    return `<svg class="qr" viewBox="0 0 29 29" shape-rendering="crispEdges" role="img" aria-label="邀请二维码">${m}</svg>`;
  };

  /* ---------------- styles (spec .s2p .ivt / .pl8 .jn, scoped) ---------------- */
  const css = `
  .screen.${PG}-scr{background:#f3f4f4;overflow:hidden}
  .phone:has(.${PG}-scr:not(.under):not(.leave):not(.out)) .status{color:#111}
  .phone:has(.${PG}-scr:not(.under):not(.leave):not(.out)) .status svg{filter:invert(1) brightness(.1)}
  .screen.${PJ}-scr{background:#000;overflow:hidden}
  .${PG}-i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
  .${PG}{position:absolute;inset:0;background:#f3f4f4;color:#111;font-family:var(--sys)}
  .${PG} .sc{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none;padding:54px 14px 120px}
  .${PG} .sc::-webkit-scrollbar{display:none}
  .${PG} button,.${PJ} button{font-family:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
  .${PG} button:active,.${PJ} button:active{transform:scale(.97)}
  .${PG} :focus-visible{outline:2px solid #000;outline-offset:2px}
  .${PJ} :focus-visible{outline:2px solid #fff;outline-offset:2px}
  .${PG} .hd1{display:flex;align-items:center;justify-content:space-between;gap:10px;padding:4px 0 0}
  .${PG} .rb{width:44px;height:44px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07);border:0;padding:0;cursor:pointer;flex:0 0 auto}
  .${PG} .rb .${PG}-i{width:19px;height:19px}
  .${PG} .stage{perspective:1100px;margin-top:14px}
  .${PG} .fl{position:relative;height:372px;transform-style:preserve-3d;transition:transform .7s cubic-bezier(.3,.8,.25,1)}
  .${PG} .fl.f{transform:rotateY(180deg)}
  .${PG} .sd{position:absolute;inset:0;border-radius:30px;overflow:hidden;background:#111;color:#fff;backface-visibility:hidden;-webkit-backface-visibility:hidden;box-shadow:0 22px 50px rgba(0,0,0,.22)}
  .${PG} .sd.bk{transform:rotateY(180deg);background:#fff;color:#111;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px}
  .${PG} .fl.rm{transform:none!important;transition:none}
  .${PG} .fl.rm .sd{transition:opacity .3s ease}
  .${PG} .fl.rm .sd.bk{transform:none;opacity:0;visibility:hidden}
  .${PG} .fl.rm.f .sd.bk{opacity:1;visibility:visible}
  .${PG} .fl.rm.f .sd.fr{opacity:0;visibility:hidden}
  .${PG} .sd.bk svg.qr{width:216px;height:216px}
  .${PG} .sd.bk b{font-size:15px;font-weight:600}
  .${PG} .ph{height:222px;background:url(${COVER}) center/cover;position:relative}
  .${PG} .ph:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(17,17,17,0) 40%,#111)}
  .${PG} .ph div{position:absolute;left:18px;bottom:6px;z-index:2}
  .${PG} .ph b{font-size:27px;font-weight:800;letter-spacing:-.015em;display:block}
  .${PG} .ph small{color:rgba(255,255,255,.75);font-size:13px}
  .${PG} .cod{display:flex;align-items:center;justify-content:space-between;margin:20px 16px 0;background:#232325;border-radius:22px;padding:0 8px 0 18px;height:68px;border:0;color:#fff;width:calc(100% - 32px);cursor:pointer;position:relative}
  .${PG} .cod span{font-size:30px;font-weight:700;letter-spacing:.13em;font-variant-numeric:tabular-nums;transition:opacity .25s}
  .${PG} .cod i{width:48px;height:48px;border-radius:50%;display:flex;align-items:center;justify-content:center;font-style:normal}
  .${PG} .exp{display:flex;justify-content:space-between;align-items:center;margin:9px 20px 0;color:#9a9a9f;font-size:13px}
  .${PG} .exp .ac{display:flex;gap:14px}
  .${PG} .exp button{border:0;background:none;color:#fff;font-size:13px;font-weight:600;padding:0 4px;min-height:44px;cursor:pointer}
  .${PG}.rv .cod span{opacity:.32;text-decoration:line-through}
  .${PG}.rv .cod{cursor:default}
  .${PG} .shr{display:flex;justify-content:space-between;padding:18px 12px 0}
  .${PG} .shr button{border:0;background:none;color:#111;font-size:12px;display:flex;flex-direction:column;align-items:center;gap:7px;cursor:pointer;width:62px;padding:0}
  .${PG} .shr span{width:50px;height:50px;border-radius:50%;background:#fff;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07)}
  .${PG} .shr button.on span{background:#111;color:#fff}
  .${PG}.rv .shr{opacity:.3}
  .${PG}.rv .shr button{cursor:default}
  .${PG} .seat{display:flex;align-items:center;gap:12px;padding:18px 6px 0}
  .${PG} .avs{display:flex}
  .${PG} .avs>*{font-style:normal;width:38px;height:38px;border-radius:50%;margin-left:-9px;box-shadow:0 0 0 2.5px #f3f4f4;display:flex;align-items:center;justify-content:center;font-size:14px;font-weight:700;flex:0 0 auto;background:#111;color:#fff}
  .${PG} .avs>*:first-child{margin-left:2px}
  .${PG} .avs .av0{background:url(${AV}) 50% 50%/cover}
  .${PG} .avs .e{background:#e3e4e4;color:#9a9a9a;font-weight:400}
  .${PG} .avs .mo{background:#dcdddd;color:#111;font-size:12.5px;width:auto;min-width:38px;padding:0 8px;border-radius:19px}
  .${PJ} .avs{display:flex;margin:22px 0 20px;align-items:center}
  .${PJ} .avs>i{font-style:normal;width:48px;height:48px;border-radius:50%;margin-left:-10px;box-shadow:0 0 0 3px #000;display:flex;align-items:center;justify-content:center;font-size:17px;font-weight:700;flex:0 0 auto;background:#3a3a3d;color:#fff}
  .${PJ} .avs>i:first-child{margin-left:0}
  .${PJ} .avs .av0{background:url(${AV}) center/cover}
  .${PJ} .avs .you{background:#fff;color:#000;animation:${PG}-pop .55s cubic-bezier(.2,.9,.3,1.35) both}
  .${PJ} .avs .mo{width:auto;min-width:48px;padding:0 10px;border-radius:24px;font-size:14px;background:#2c2c2e;color:#d0d0d4}
  .${PJ} .avs b{margin-left:14px;font-size:15px;font-weight:600;color:#d0d0d4}
  .${PG} .avs .in1{animation:${PG}-pop .5s cubic-bezier(.2,.9,.3,1.35) both}
  @keyframes ${PG}-pop{from{transform:scale(.2) translateY(14px);opacity:0}}
  .${PG} .seat b{font-size:15.5px;font-weight:600}
  .${PG} .btm{position:absolute;left:0;right:0;bottom:0;padding:34px 14px 30px;background:linear-gradient(180deg,rgba(243,244,244,0),#f3f4f4 34%);z-index:9;display:flex;gap:8px}
  .${PG} .kb{height:52px;border-radius:26px;background:#000;color:#fff;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:7px;border:0;width:100%;cursor:pointer}
  .${PG} .kb.off{background:#dcdddd;color:#8a8a8a;cursor:default}
  .${PG} .kb.busy{opacity:.6}
  .${PG} .msg{padding:120px 6px 0}
  .${PG} .msg h3{font-size:33px;font-weight:800;letter-spacing:-.015em;line-height:1.14}
  .${PG} .msg p{color:#7a7a7a;font-size:15px;margin-top:8px}
  .${PG} .skl{margin-top:14px;height:372px;border-radius:30px;background:linear-gradient(90deg,#e6e7e7 0,#eeefef 40%,#e6e7e7 80%) 0 0/300% 100%;animation:${PG}-sh 1.3s linear infinite}
  .${PG} .skl.s2{height:70px;margin-top:18px;border-radius:22px}
  @keyframes ${PG}-sh{to{background-position:-300% 0}}

  .${PJ}{position:absolute;inset:0;background:#000;color:#fff;font-family:var(--sys);overflow:hidden}
  .${PJ} .bg{position:absolute;inset:0;background:url(${COVER}) 58% center/cover;animation:${PJ}-kb 16s ease-in-out infinite alternate}
  @keyframes ${PJ}-kb{to{transform:scale(1.1)}}
  .${PJ} .bg:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.45) 0,rgba(0,0,0,0) 22%,rgba(0,0,0,.1) 40%,rgba(0,0,0,.92) 74%,#000)}
  .${PJ} .xb{position:absolute;left:14px;top:54px;z-index:4;width:44px;height:44px;border-radius:50%;background:rgba(30,30,32,.62);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;padding:0}
  .${PJ} .xb .${PG}-i{width:19px;height:19px}
  .${PJ} .bd{position:absolute;left:20px;right:20px;bottom:34px;z-index:3}
  .${PJ} .who{display:flex;align-items:center;gap:9px;font-size:15px;font-weight:600}
  .${PJ} .who i{width:30px;height:30px;border-radius:50%;background:url(${AV}) center/cover}
  .${PJ} h3{font-size:46px;line-height:1.08;font-weight:800;letter-spacing:-.025em;margin-top:12px}
  .${PJ} p{color:#b8b8bd;font-size:14.5px;margin-top:8px}
  .${PJ} .nt{font-size:15px;font-weight:600;color:#fff;margin:22px 0 20px}
  .${PJ} .wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
  .${PJ} .wb.off{background:#2c2c2e;color:#a1a1a6}
  .${PJ} .wb.busy{opacity:.6}
  .${PJ} .msg{position:absolute;left:20px;right:20px;top:200px}
  .${PJ} .msg h3{font-size:33px}
  .${PJ} .msg p{margin-top:8px}
  .${PJ} .msg .wb{margin-top:26px}
  .${PJ} .skl{position:absolute;left:20px;right:20px;bottom:34px}
  .${PJ} .skl i{display:block;border-radius:14px;background:linear-gradient(90deg,#1c1c1e 0,#2c2c2e 40%,#1c1c1e 80%) 0 0/300% 100%;animation:${PG}-sh 1.3s linear infinite;margin-top:12px}
  .reduce-motion .${PG} .avs .in1,.reduce-motion .${PJ} .avs .you,.reduce-motion .${PJ} .bg,.reduce-motion .${PG} .skl,.reduce-motion .${PJ} .skl i{animation:none}
  .reduce-motion .${PG} .fl{transition:none}
  @media (prefers-reduced-motion:reduce){.${PG} .avs .in1,.${PJ} .avs .you,.${PJ} .bg,.${PG} .skl,.${PJ} .skl i{animation:none}.${PG} .fl{transition:none}}
  .${PG}-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap}
  `;
  { const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st); }

  const reduce = () => { const ph = document.getElementById('phone'); return (ph && ph.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };

  /* ================= author ================= */
  const authorFor = (state) => {
    const now = new Date();
    const m = { phase: 'ready', code: '7K2M9Q', friends: [], withdrawn: false, flipped: false, arrive: false, expiresAt: IV.expiry(now) };
    if (state === 'iv-soon') { m.friends = [POOL[0]]; m.expiresAt = new Date(Math.max(now.getTime() + 36e5, new Date(now.getFullYear(), now.getMonth(), now.getDate(), 21, 30).getTime())); if (m.expiresAt.getDate() !== now.getDate()) m.expiresAt = new Date(now.getTime() + 36e5); }
    if (state === 'iv-many') m.friends = crowd(12);
    if (state === 'iv-full') m.friends = crowd(IV.MAX);
    if (state === 'normal' || state === 'iv-wait') m.arrive = true;
    if (state === 'iv-one') m.friends = [POOL[0]];
    if (state === 'iv-two') m.friends = [POOL[0], POOL[1]];
    if (state === 'iv-qr') { m.flipped = true; m.friends = [POOL[0]]; }
    if (state === 'iv-withdrawn') { m.friends = [POOL[0]]; IV.withdraw(m); }
    if (state === 'iv-withdrawn-empty') IV.withdraw(m); // nobody joined: 开始试玩 stays grey
    if (state === 'iv-expired') { m.friends = [POOL[0]]; m.expiresAt = new Date(now.getTime() - 36e5); }
    if (state === 'iv-new') { m.friends = [POOL[0]]; m.code = '4XT8PN'; }
    if (state === 'loading') m.phase = 'loading';
    if (state === 'error') m.phase = 'error';
    if (state === 'iv-not-open') m.phase = 'notopen';
    return m;
  };
  const authorView = (m) => {
    const close = `<div class="hd1"><button class="rb" data-t="close" aria-label="关闭">${ic('x')}</button></div>`;
    if (m.phase === 'loading') return `<div class="sc" aria-busy="true">${close}<div class="skl" role="progressbar" aria-label="加载中"></div><div class="skl s2"></div></div>`;
    if (m.phase === 'error') return `<div class="sc">${close}<div class="msg"><h3>读取失败</h3><p>网络开小差了</p></div></div><div class="btm"><button class="kb" data-t="retry">重试</button></div>`;
    if (m.phase === 'notopen') return `<div class="sc">${close}<div class="msg"><h3>请人试玩</h3><p>还没开放</p></div></div><div class="btm"><button class="kb" data-t="close">返回</button></div>`;
    const full = IV.isFull(m);
    const people = [['', STORY.author, 'av0']].concat(m.friends.map((f, i) => [f[0], f[1], m.justJoined === i ? 'in1' : '']));
    const fc = IV.faces(people);
    const avs = fc.shown.map((x) => `<i class="${x[2]}" aria-hidden="true">${esc(x[0])}</i>`).join('') + (fc.more ? `<i class="mo${m.justJoined >= IV.FACES - 1 ? ' in1' : ''}" aria-hidden="true">+${fc.more}</i>` : full ? '' : '<i class="e" aria-hidden="true">+</i>');
    const avLabel = `${people.length} 人：${people.slice(0, 4).map((x) => x[1]).join('，')}${people.length > 4 ? ' 等' : ''}`;
    const now = new Date(), dead = IV.isDead(m, now), expired = IV.isExpired(m, now);
    if (dead) m.flipped = false;
    const dis = dead ? ' aria-disabled="true"' : '';
    return `<div class="sc">${close}
      <div class="stage"><div class="fl${m.flipped ? ' f' : ''}${reduce() ? ' rm' : ''}">
        <div class="sd fr" ${m.flipped ? 'aria-hidden="true"' : ''}><div class="ph"><div><b>${esc(STORY.name)}</b><small>第 ${STORY.version} 版 · 没上线</small></div></div>
          <button class="cod" data-t="copy"${dis} aria-label="${m.withdrawn ? '邀请码已收回' : expired ? '邀请码已过期' : '邀请码 ' + IV.spoken(m.code) + '，拷贝'}"><span>${esc(m.code)}</span><i>${ic(m.copied ? 'check' : 'copy')}</i></button>
          <div class="exp"><span>${m.withdrawn ? '这个码不能用了' : expired ? '已过期' : IV.expiryText(m.expiresAt, now)}</span><span class="ac">${dead ? '' : '<button data-t="extend">延长</button>'}<button data-t="${dead ? 'renew' : 'withdraw'}">${dead ? '换一个新码' : '收回'}</button></span></div></div>
        <div class="sd bk" ${m.flipped ? '' : 'aria-hidden="true"'}>${qrSvg(m.code)}<b>用微信或相机扫一扫</b></div>
      </div></div>
      <div class="shr" role="group" aria-label="分享">
        <button data-t="wx"${dis}><span>${ic('chat')}</span>微信</button>
        <button data-t="qr"${dis} class="${m.flipped ? 'on' : ''}" aria-pressed="${m.flipped}"><span>${ic('qr')}</span>二维码</button>
        <button data-t="link"${dis}><span>${ic('link')}</span>拷贝链接</button>
        <button data-t="more"${dis}><span>${ic('share')}</span>更多</button></div>
      <div class="seat" role="group" aria-label="${esc(avLabel)}"><div class="avs">${avs}</div><b>${esc(IV.seatLine(m))}</b></div>
      <div class="${PG}-sr" aria-live="polite" data-live></div>
    </div>
    <div class="btm"><button class="kb${IV.canStart(m) ? '' : ' off'}" data-t="start"${IV.canStart(m) ? '' : ' aria-disabled="true"'}>开始试玩</button></div>`;
  };

  const copyText = (t) => { try { if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(t).catch(() => {}); } catch (e) { /* clipboard blocked in the frame */ } };

  P.page({
    id: PG, title: '请人试玩', area: '主题工作室', route: null,
    states: ['iv-wait', 'iv-one', 'iv-two', 'iv-many', 'iv-full', 'iv-qr', 'iv-soon', 'iv-expired', 'iv-withdrawn', 'iv-withdrawn-empty', 'iv-new', 'loading', 'error', 'iv-not-open'],
    nav: false, tabbar: false, large: false,
    render: ({ state }) => `<div class="${PG}${state.indexOf('iv-withdrawn') === 0 || state === 'iv-expired' ? ' rv' : ''}">${authorView(authorFor(state))}</div>`,
    bind: (root, { state }) => {
      const host = root.querySelector('.' + PG); if (!host) return;
      root.classList.add(PG + '-scr');
      const m = authorFor(state);
      let timers = [];
      const live = (t) => { const l = host.querySelector('[data-live]'); if (l) { l.textContent = ''; setTimeout(() => { l.textContent = t; }, 30); } };
      const paint = (focus) => {
        const sc = host.querySelector('.sc'), y = sc ? sc.scrollTop : 0;
        host.classList.toggle('rv', IV.isDead(m, new Date())); host.innerHTML = authorView(m); m.justJoined = -1;
        const sc2 = host.querySelector('.sc'); if (sc2) sc2.scrollTop = y;
        if (focus) { const el = host.querySelector(focus); if (el) el.focus({ preventScroll: true }); }
      };
      const arrive = (f) => { if (!host.isConnected || IV.isDead(m, new Date())) return; if (IV.join(m, f)) { m.justJoined = m.friends.length - 1; paint(); live(`${f[1]} 加入了`); if (P.haptic && (!navigator.userActivation || navigator.userActivation.hasBeenActive)) P.haptic('light'); } };
      /* the card switches to 已过期 by itself when the code runs out */
      const face = () => (IV.isDead(m, new Date()) ? 'dead' : IV.expiryText(m.expiresAt, new Date()));
      let shown = face();
      const tick = setInterval(() => {
        if (!host.isConnected) { clearInterval(tick); return; }
        const now = face(); if (now === shown || m.phase !== 'ready') return;
        shown = now; paint(); if (now === 'dead' && !m.withdrawn) live('邀请码已过期');
      }, 30000);
      if (m.arrive) timers = [setTimeout(() => arrive(POOL[0]), 1600), setTimeout(() => arrive(POOL[1]), 3600)];
      host.addEventListener('click', (e) => {
        const b = e.target.closest('[data-t]'); if (!b) return;
        const k = b.dataset.t;
        if (k === 'close') { timers.forEach(clearTimeout); P.nav.pop(); return; }
        if (k === 'retry') { m.phase = 'loading'; paint(); setTimeout(() => { if (!host.isConnected) return; Object.assign(m, authorFor('iv-wait'), { arrive: false }); paint('.cod'); }, 700); return; }
        if (b.getAttribute('aria-disabled') === 'true') return;
        if (k === 'copy') { copyText(m.code); m.copied = true; paint('.cod'); live('已拷贝'); setTimeout(() => { if (!host.isConnected) return; m.copied = false; const u = host.querySelector('.cod i'); if (u) u.innerHTML = ic('copy'); }, 1300); return; }
        if (k === 'qr') { m.flipped = !m.flipped; const fl = host.querySelector('.fl'); fl.classList.toggle('rm', reduce()); fl.classList.toggle('f', m.flipped); b.classList.toggle('on', m.flipped); b.setAttribute('aria-pressed', String(m.flipped)); host.querySelector('.sd.fr').setAttribute('aria-hidden', String(m.flipped)); host.querySelector('.sd.bk').setAttribute('aria-hidden', String(!m.flipped)); live(m.flipped ? '二维码' : '邀请码'); return; }
        if (k === 'withdraw') { IV.withdraw(m); paint('[data-t="renew"]'); live('邀请码已收回'); return; }
        if (k === 'renew') { IV.renew(m, new Date()); paint('.cod'); live('新的邀请码 ' + IV.spoken(m.code)); return; }
        if (k === 'extend') { IV.renew(m, new Date()); paint('[data-t="extend"]'); live(IV.expiryText(m.expiresAt, new Date())); return; }
        if (k === 'wx') { P.toast('正在打开微信'); return; }
        if (k === 'link') { copyText('https://chein.app/t/' + m.code); P.toast('链接已拷贝'); return; }
        if (k === 'more') { P.openActionSheet({ items: [{ t: '存储二维码', toast: '已存到相册' }, { t: '用其他 App 发送', toast: '正在打开' }] }); return; }
        if (k === 'start') { if (!IV.canStart(m)) return; timers.forEach(clearTimeout); b.classList.add('busy'); b.textContent = '正在开始…'; setTimeout(() => { if (!host.isConnected) return; P.toast('试玩开始了'); P.nav.pop(); }, 800); }
      });
    },
  });

  /* ================= the friend ================= */
  const friendFor = (state) => {
    const f = { phase: 'open', inside: [['', STORY.author, 'av0'], ['乔', '乔乔', '']], me: false, signed: true, full: false };
    if (state === 'iv-joined') f.me = true;
    if (state === 'iv-many') f.inside = [['', STORY.author, 'av0']].concat(crowd(12).map((x) => [x[0], x[1], '']));
    if (state === 'iv-full') { f.inside = [['', STORY.author, 'av0']].concat(crowd(IV.MAX).map((x) => [x[0], x[1], ''])); f.full = true; }
    /* a wrong, expired or withdrawn code gets the same server answer */
    if (state === 'iv-unusable') f.phase = 'unusable';
    if (state === 'iv-blocked') f.phase = 'blocked'; // 5 wrong tries: blocked for 15 minutes
    if (state === 'signed-out') f.signed = false;
    if (state === 'loading') f.phase = 'loading';
    if (state === 'error') f.phase = 'error';
    if (state === 'iv-not-open') f.phase = 'notopen';
    return f;
  };
  const friendView = (f) => {
    const x = `<button class="xb" data-t="close" aria-label="关闭">${ic('x')}</button>`;
    if (f.phase === 'loading') return `${x}<div class="skl" role="progressbar" aria-label="加载中"><i style="height:30px;width:46%"></i><i style="height:50px;width:80%"></i><i style="height:48px;width:60%"></i><i style="height:54px;border-radius:27px"></i></div>`;
    if (f.phase === 'error') return `${x}<div class="msg"><h3>读取失败</h3><p>网络开小差了</p><button class="wb" data-t="retry">重试</button></div>`;
    if (f.phase === 'notopen') return `${x}<div class="msg"><h3>请人试玩</h3><p>还没开放</p><button class="wb" data-t="close">返回</button></div>`;
    if (f.phase === 'unusable') return `${x}<div class="msg"><h3>这个码不能用了</h3><button class="wb" data-t="close">好</button></div>`;
    if (f.phase === 'blocked') return `${x}<div class="msg"><h3>试得太多了</h3><p>15 分钟后再来</p><button class="wb" data-t="close">好</button></div>`;
    const head = `<div class="bg" aria-hidden="true"></div>${x}<div class="bd"><div class="who"><i aria-hidden="true"></i>${esc(STORY.author)}请你试玩</div><h3>${esc(STORY.name)}</h3><p>还没上线 · ${STORY.chapters} 章 · 步行约 ${STORY.km} 公里</p>`;
    /* who is already in: the author, then this person once joined, then the others */
    const people = f.me ? [f.inside[0], ['我', '我', 'you']].concat(f.inside.slice(1)) : f.inside;
    const fc = IV.faces(people);
    const faces = fc.shown.map((p) => `<i class="${p[2]}" aria-hidden="true">${esc(p[0])}</i>`).join('') + (fc.more ? `<i class="mo" aria-hidden="true">+${fc.more}</i>` : '');
    const line = f.full && !f.me ? '人满了' : `${people.length} 个人到了`;
    const lbl = `${people.length} 人：${people.slice(0, 4).map((p) => p[1]).join('，')}${people.length > 4 ? ' 等' : ''}`;
    let btn;
    if (f.full && !f.me) btn = '<button class="wb off" aria-disabled="true" data-t="none">人满了</button>';
    else if (!f.signed) btn = '<button class="wb" data-t="login">登录后加入</button>';
    else if (f.me) btn = `<button class="wb off" data-t="leave" aria-label="等${esc(STORY.author)}开始，轻点可退出">等${esc(STORY.author)}开始</button>`;
    else btn = '<button class="wb" data-t="join">加入</button>';
    return `${head}<div class="avs" role="group" aria-label="${esc(lbl)}">${faces}<b aria-hidden="true">${esc(line)}</b></div>${btn}<div class="${PG}-sr" aria-live="polite" data-live></div></div>`;
  };

  P.page({
    id: PJ, title: '试玩邀请', area: '主题工作室', route: null,
    states: ['iv-open', 'iv-joined', 'iv-many', 'iv-full', 'iv-unusable', 'iv-blocked', 'signed-out', 'loading', 'error', 'iv-not-open'],
    nav: false, tabbar: false, large: false,
    render: ({ state }) => `<div class="${PJ}">${friendView(friendFor(state))}</div>`,
    bind: (root, { state }) => {
      const host = root.querySelector('.' + PJ); if (!host) return;
      root.classList.add(PJ + '-scr');
      const f = friendFor(state);
      const paint = (focus) => { host.innerHTML = friendView(f); if (focus) { const el = host.querySelector(focus); if (el) el.focus({ preventScroll: true }); } };
      const live = (t) => { const l = host.querySelector('[data-live]'); if (l) l.textContent = t; };
      host.addEventListener('click', (e) => {
        const b = e.target.closest('[data-t]'); if (!b) return;
        const k = b.dataset.t;
        if (k === 'close') { P.nav.pop(); return; }
        if (k === 'retry') { f.phase = 'loading'; paint(); setTimeout(() => { if (!host.isConnected) return; Object.assign(f, friendFor('iv-open')); paint('.wb'); }, 700); return; }
        if (k === 'login') { P.nav.push('login'); return; }
        if (k === 'join') { b.classList.add('busy'); setTimeout(() => { if (!host.isConnected) return; f.me = true; paint('.wb'); live(`你加入了，等${STORY.author}开始`); P.haptic && P.haptic('success'); }, 450); return; }
        if (k === 'leave') { P.openActionSheet({ items: [{ t: '退出试玩', destructive: true, state: 'iv-open' }] }); }
      });
    },
  });
})(window.Proto);
