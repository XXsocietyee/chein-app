/* u3 · 导入游戏 (game-import) — 12-22 redesign (handoff/u3/game-import.md on proto/u3-spec-1222).
   The owner-approved flow of 12-17 stays: 选来源 → 读取 → 检查 → 确认 → 我的游戏, with its rules (name, type, cover and link
   required before 导入; 审核通过前只有你能看到), its category sheet, its confirm dialog, its failure sheet and its 我的游戏
   result. What changes is the order of the questions and the look: first ask only where the game is, read the rest from
   it, then show it for a check.
   Replaces the old page in place (same id, area, route, parent, incoming links and states; adds link / incomplete /
   uploading / upload-failed). Old aliases kept: filled (my-templates › 编辑信息) and the 12-19 form states f-*. */
(function (P) {
  'use strict';
  const d = P.pages['game-import'];
  if (!d) return;
  const esc = P.esc;
  const ui = P.ui;
  const PG = '.screen[data-page="game-import"]';

  /* the 12-19 form kit wraps this page at start-up; this page is no longer a form, so it opts out (gallery links to the
     f-* states keep working through the aliases below) */
  if (P.fk && P.fk.wrap && !P.fk._u3gi) {
    const w0 = P.fk.wrap; P.fk._u3gi = true;
    P.fk.wrap = function (id, spec, o) { if (id === 'game-import') { spec.id = id; if (P.fk.forms) P.fk.forms[id] = spec; return; } return w0.apply(this, arguments); };
    if (Array.isArray(P.fk.KEEP) && P.fk.KEEP.indexOf('game-import') < 0) P.fk.KEEP.push('game-import');
  }

  /* ---------- icons (the drawing's sprite, inline) ---------- */
  const PATHS = {
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    back: '<path d="M15 5l-7 7 7 7"/>',
    chev: '<path d="M9 5l7 7-7 7"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
    pen: '<path d="M12 20H5V5h8"/><path d="M19 4.5a2 2 0 0 1 .5 3L12 15l-3.5.8.8-3.5L17 4.5a1.6 1.6 0 0 1 2 0z"/>',
    link: '<path d="M10 14a4 4 0 0 0 5.7 0l3-3A4 4 0 0 0 13 5.3l-1 1"/><path d="M14 10a4 4 0 0 0-5.7 0l-3 3A4 4 0 0 0 11 18.7l1-1"/>',
    qr: '<rect x="4" y="4" width="6" height="6" rx="1"/><rect x="14" y="4" width="6" height="6" rx="1"/><rect x="4" y="14" width="6" height="6" rx="1"/><path d="M14 14h2.5v2.5M20 14v.01M14 20h.01M17.5 20H20v-2.5"/>',
    doc: '<path d="M6 3.5h8l4 4V20.5H6z"/><path d="M14 3.5v4h4"/>',
    play: '<path d="M8 5.5v13l10.5-6.5z" fill="currentColor"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    photo: '<rect x="4" y="5" width="16" height="14" rx="3"/><path d="M5 17l4.5-4.5 3 3 2.5-2.5 4 4"/><circle cx="15.5" cy="9" r="1.2"/>',
    clock: '<circle cx="12" cy="12" r="8"/><path d="M12 7.5V12l3 2"/>',
    bang: '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5v5.5M12 16.2v.3"/>',
    cloud: '<path d="M7 18h10a4 4 0 0 0 .6-8A6 6 0 0 0 6 9.5 4.3 4.3 0 0 0 7 18z"/>',
    folder: '<path d="M3.5 7.5a2 2 0 0 1 2-2h4l2 2h7a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z"/>',
  };
  const ic = (n, s, cls) => `<svg class="u3-gi-i${cls ? ' ' + cls : ''}" width="${s}" height="${s}" viewBox="0 0 24 24" aria-hidden="true">${PATHS[n]}</svg>`;

  /* ---------- data ---------- */
  const IMG = {
    a: 'assets/treasure-hunter.jpg', // p19
    b: 'assets/fe-night.jpg', // p12
    cover: 'assets/fe-night.jpg', // p12
    shots: ['assets/gameplay/cover-9914301.jpg', 'assets/gameplay/cover-9913601.jpg', 'assets/shanghai-slice.jpg'], // p7 p5 p13
    more: ['assets/gameplay/cover-9914401.jpg', 'assets/treasure-hunter.jpg', 'assets/fe-night.jpg'],
  };
  const SAMPLE = { name: '夜行外滩', cat: '解谜 · 线索推理', desc: '跟着线索走过外滩的夜色，在老建筑之间找出藏起来的钟声。', cover: IMG.cover, shots: IMG.shots.slice() };
  // the 12-17 category list, unchanged
  const CATS = [
    { t: '解谜', items: ['密室解谜', '线索推理', '拼图'] },
    { t: '答题', items: ['知识问答', '猜地点'] },
    { t: '寻宝', items: ['定向寻宝', '拍照打卡'] },
    { t: '剧情', items: ['互动剧情', '角色扮演'] },
    { t: '休闲', items: ['小游戏', '节奏'] },
  ];
  const LINK = 'https://game.example.com/night-walk';
  const G = { src: '', url: '', name: '', cat: '', desc: '', cover: '', shots: [], flow: false, from: null, failAt: 0 };
  const SH = { tab: 0, cat: '', name: '', desc: '', link: '' };
  const complete = () => !!(G.name.trim() && G.cat && G.cover && G.url);
  const catShort = (v) => (v ? v.split(' · ').pop() : '');
  const looksLikeLink = (v) => /^(https?:\/\/)?[\w-]+(\.[\w-]+)+(\/\S*)?$/i.test(String(v || '').trim());

  /* panel / deep-link entry: each state starts from its own sample; in-flow changes keep what the person did */
  const ALIAS = { filled: 'ready', 'f-empty': 'normal', 'f-focused': 'link', 'f-filled': 'ready', 'f-error': 'failed', 'f-loading': 'reading' };
  const base = (st) => ALIAS[st] || st;
  function preset(st) {
    const s = base(st);
    const fresh = { src: '', url: '', name: '', cat: '', desc: '', cover: '', shots: [], failAt: 0 };
    if (s === 'normal' || s === 'link' || s === 'signed-out') return Object.assign(G, fresh);
    if (s === 'reading') return Object.assign(G, fresh, { src: 'link', url: LINK });
    if (s === 'checking') return Object.assign(G, fresh, { src: 'link', url: LINK, name: SAMPLE.name, cover: SAMPLE.cover });
    if (s === 'uploading') return Object.assign(G, fresh, { src: 'file', url: '' });
    if (s === 'upload-failed') return Object.assign(G, fresh, { src: 'file', url: '', failAt: 63 });
    if (s === 'failed') return Object.assign(G, fresh, { src: 'link', url: 'https://game.example.com/broken' });
    if (s === 'incomplete') return Object.assign(G, JSON.parse(JSON.stringify(SAMPLE)), { src: 'link', url: LINK, cat: '', shots: [] });
    Object.assign(G, JSON.parse(JSON.stringify(SAMPLE)), { src: 'link', url: LINK }); // ready, confirm, done
    return G;
  }

  /* ---------- styles: the drawing's rules (handoff/u3/_kit.html), only the ones used, scoped to this page ---------- */
  if (!document.getElementById('u3-gi-css')) {
    const st = document.createElement('style'); st.id = 'u3-gi-css';
    st.textContent = `
${PG}{background:#000!important;color:#fff}
${PG} > .amb{display:none}
${PG} > .nav::before{background:transparent!important}
${PG} .nav .glass-btn{width:44px;padding:0}
${PG} .u3-gi-i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto;display:block}
${PG} .u3-gi{min-height:calc(100% - 106px);display:flex;flex-direction:column}
${PG} .u3-gi-grow{flex:1 0 auto}
${PG} .u3-gi-btn{all:unset;box-sizing:border-box;cursor:pointer;-webkit-tap-highlight-color:transparent}
${PG} .u3-gi-btn:focus-visible{outline:2px solid #fff;outline-offset:2px}
/* 1 · 选来源 */
${PG} .u3-gi-fly{position:relative;aspect-ratio:402/276;margin-top:0;container-type:inline-size}
${PG} .u3-gi-fly svg.ar{position:absolute;inset:0;width:100%;height:100%}
${PG} .u3-gi-fly path{fill:none;stroke:#8e8e93;stroke-width:2;stroke-dasharray:5 7;stroke-linecap:round;vector-effect:non-scaling-stroke;animation:u3gida 1.2s linear infinite}
${PG} .u3-gi-fly path.hd{stroke-dasharray:none;animation:none}
${PG} .u3-gi-fly .t{position:absolute;border-radius:27px;background-size:cover;background-position:center;box-shadow:0 16px 34px rgba(0,0,0,.6),inset 0 0 0 .5px rgba(255,255,255,.2)}
${PG} .u3-gi-fly .a{left:8.2%;top:23%;width:27%;aspect-ratio:1;border-radius:6.7cqw;--r:-9deg;transform:rotate(var(--r));animation:u3gifl 6s ease-in-out infinite}
${PG} .u3-gi-fly .b{left:19.4%;top:54%;width:23.4%;aspect-ratio:1;border-radius:6.7cqw;--r:7deg;transform:rotate(var(--r));animation:u3gifl 7.5s ease-in-out -2.5s infinite}
${PG} .u3-gi-fly .c{right:9.5%;top:35%;width:30.4%;aspect-ratio:1;border-radius:8cqw;background:#fff;color:#000;display:flex;align-items:center;justify-content:center;font-weight:800;font-size:9.2cqw;letter-spacing:-.04em}
@keyframes u3gifl{0%,100%{transform:rotate(var(--r)) translateY(0)}50%{transform:rotate(var(--r)) translateY(-6px)}}
@keyframes u3gida{to{stroke-dashoffset:-12}}
${PG} .u3-gi-h{font-size:34px;font-weight:700;line-height:1.15;letter-spacing:-.01em;padding:0 20px}
${PG} .u3-gi-p{color:#8e8e93;font-size:18px;padding:4px 20px 0;margin-bottom:16px}
${PG} .u3-gi-src{display:flex;width:auto;margin:12px 16px 0;min-height:80px;border-radius:27px;background:#1c1c1e;align-items:center;gap:16px;padding:0 20px;font-size:20px;font-weight:600;color:#fff;transition:transform .2s cubic-bezier(.2,.9,.25,1.1),background .2s}
${PG} .u3-gi-src:active{transform:scale(.97);background:#2c2c2e}
${PG} .u3-gi-src .ch{margin-left:auto;color:#636366}
${PG} .u3-gi-legal{color:#636366;font-size:14px;text-align:center;padding:16px 30px 14px}
/* 2 · 读取 */
${PG} .u3-gi-scan{position:relative;width:min(258px,calc(100% - 64px));height:auto;aspect-ratio:3/4;margin:26px auto 0;border-radius:36px;overflow:hidden;background:#2c2c2e center/cover;flex:0 0 auto}
${PG} .u3-gi-scan .im{position:absolute;inset:0;background:center/cover;opacity:0;transition:opacity .6s}
${PG} .u3-gi-scan.found .im{opacity:1}
${PG} .u3-gi-scan .dk{position:absolute;inset:0;background:rgba(0,0,0,.5);animation:u3gicl 2.8s cubic-bezier(.5,0,.3,1) infinite}
${PG} .u3-gi-scan .lt{position:absolute;left:0;right:0;height:110px;top:-110px;background:linear-gradient(180deg,rgba(255,255,255,0),rgba(255,255,255,.55));border-bottom:2px solid #fff;animation:u3gisc 2.8s cubic-bezier(.5,0,.3,1) infinite}
${PG} .u3-gi-scan.end .dk,${PG} .u3-gi-scan.end .lt,${PG} .u3-gi-scan.stop .dk,${PG} .u3-gi-scan.stop .lt{animation:none}
${PG} .u3-gi-scan.end .dk{opacity:0;transition:opacity .35s}
${PG} .u3-gi-scan.end .lt{opacity:0;transition:opacity .25s}
${PG} .u3-gi-scan.stop .lt{display:none}
@keyframes u3gisc{0%{top:-110px}70%,100%{top:364px}}
@keyframes u3gicl{0%{clip-path:inset(0 0 0 0)}70%,100%{clip-path:inset(100% 0 0 0)}}
${PG} .u3-gi-ttl{text-align:center;font-size:26px;font-weight:700;margin-top:30px}
${PG} .u3-gi-steps{margin:34px 70px 0;display:grid;gap:22px;font-size:19px}
${PG} .u3-gi-steps>div{display:flex;gap:13px;align-items:center;min-height:24px;transition:color .25s}
${PG} .u3-gi-steps .w{color:#636366}
${PG} .u3-gi-steps em{margin-left:auto;font-style:normal;color:#8e8e93;font-variant-numeric:tabular-nums}
${PG} .u3-gi-steps .ok path{stroke-dasharray:24;stroke-dashoffset:0}
${PG} .u3-gi-steps .ok.draw path{animation:u3gitk .38s cubic-bezier(.3,.7,.3,1) both}
@keyframes u3gitk{from{stroke-dashoffset:24}to{stroke-dashoffset:0}}
${PG} .u3-gi-sp{width:22px;height:22px;border-radius:50%;border:2.5px solid #3a3a3c;border-top-color:#fff;animation:u3giro .8s linear infinite;flex:0 0 auto;box-sizing:border-box}
${PG} .u3-gi-wt{width:22px;height:22px;border-radius:50%;border:2px solid #3a3a3c;flex:0 0 auto;box-sizing:border-box}
@keyframes u3giro{to{transform:rotate(360deg)}}
/* 3 · 看看对不对 */
${PG} .u3-gi-cov{position:relative;margin:14px 16px 0;height:290px;border-radius:32px;background:#2c2c2e center/cover;overflow:hidden;display:block;width:auto}
${PG} .u3-gi-cov:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 45%,rgba(0,0,0,.8));pointer-events:none}
${PG} .u3-gi-cov .nm{position:absolute;left:20px;right:18px;bottom:18px;z-index:2;display:flex;align-items:flex-end;justify-content:space-between;gap:12px}
${PG} .u3-gi-cov b{font-size:30px;font-weight:700;line-height:1.1;text-align:left;word-break:break-all}
${PG} .u3-gi-cov .ph{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;color:#8e8e93;font-size:16px;z-index:1}
${PG} .u3-gi-c{width:44px;height:44px;border-radius:50%;background:rgba(44,44,46,.72);-webkit-backdrop-filter:blur(18px);backdrop-filter:blur(18px);display:flex;align-items:center;justify-content:center;color:#fff;flex:0 0 auto;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)}
${PG} .u3-gi-g{margin:14px 16px 0;background:#1c1c1e;border-radius:22px;overflow:hidden}
${PG} .u3-gi-g .r{display:flex;width:100%;align-items:center;gap:12px;min-height:60px;padding:12px 18px;font-size:18px;position:relative;color:#fff;text-align:left}
${PG} .u3-gi-g .r+.r:before{content:"";position:absolute;left:18px;right:0;top:0;height:.5px;background:#38383a}
${PG} .u3-gi-g .r:active{background:#2c2c2e}
${PG} .u3-gi-g .r em{margin-left:auto;font-style:normal;color:#8e8e93;font-size:17px;display:flex;align-items:center;gap:4px;flex:0 0 auto}
${PG} .u3-gi-g .r em.add{color:#fff;font-weight:600}
${PG} .u3-gi-g .r .tx{flex:1;min-width:0}
${PG} .u3-gi-g .r small{display:block;color:#8e8e93;font-size:16px;line-height:1.4;margin-top:3px}
${PG} .u3-gi-strip{display:flex;gap:5px;overflow-x:auto;padding:0 18px 16px;scrollbar-width:none}
${PG} .u3-gi-strip::-webkit-scrollbar{display:none}
${PG} .u3-gi-strip button{flex:0 0 auto}
${PG} .u3-gi-strip img{width:104px;height:104px;object-fit:cover;border-radius:12px;display:block}
${PG} .u3-gi-foot{position:sticky;bottom:0;z-index:8;padding:22px 16px 26px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 32%);display:flex;flex-direction:column;gap:12px;margin-top:auto}
${PG} .u3-gi-two{display:grid;grid-template-columns:1fr 1.6fr;gap:10px}
${PG} .u3-gi-w,${PG} .u3-gi-gb{height:54px;border-radius:27px;font-weight:600;font-size:17px;display:flex;align-items:center;justify-content:center;gap:7px;transition:transform .2s cubic-bezier(.2,.9,.25,1.1),background .25s,color .25s}
${PG} .u3-gi-w{background:#fff;color:#000}
#phone:has(.asheet.on) ${PG} .u3-gi-foot{opacity:0;pointer-events:none;transition:opacity .15s}
${PG} .u3-gi-w[aria-disabled="true"]{background:#2c2c2e;color:#636366;cursor:default}
${PG} .u3-gi-gb{background:#1c1c1e;color:#fff}
${PG} .u3-gi-w:not([aria-disabled="true"]):active,${PG} .u3-gi-gb:active{transform:scale(.96)}
${PG} .u3-gi-tb{height:44px;color:#8e8e93;font-size:17px;display:flex;align-items:center;justify-content:center}
${PG} .u3-gi-fine{text-align:center;color:#8e8e93;font-size:13px}
/* done */
${PG} .u3-gi-done{display:flex;flex-direction:column;align-items:center;text-align:center;padding:36px 24px 0}
${PG} .u3-gi-done .tile{width:150px;height:150px;border-radius:36px;background:#2c2c2e center/cover;box-shadow:0 16px 34px rgba(0,0,0,.6),inset 0 0 0 .5px rgba(255,255,255,.2);animation:u3gipop .6s cubic-bezier(.2,.9,.3,1.25) both}
${PG} .u3-gi-done h2{font-size:28px;font-weight:700;margin-top:26px;line-height:1.2}
${PG} .u3-gi-done p{color:#8e8e93;font-size:17px;margin-top:6px}
@keyframes u3gipop{0%{transform:scale(.6);opacity:0}100%{transform:none;opacity:1}}
${PG} .u3-gi-g .st{display:flex;align-items:center;gap:14px;min-height:62px;padding:10px 18px;position:relative;text-align:left}
${PG} .u3-gi-g .st+.st:before{content:"";position:absolute;left:54px;right:0;top:0;height:.5px;background:#38383a}
${PG} .u3-gi-g .st b{display:block;font-size:17px;font-weight:600}
${PG} .u3-gi-g .st span{display:block;color:#8e8e93;font-size:15px}
${PG} .u3-gi-g .st.w b{color:#8e8e93}
/* reduce motion: movement becomes a fade */
@media (prefers-reduced-motion:reduce){${PG} .u3-gi-fly .t,${PG} .u3-gi-fly path,${PG} .u3-gi-sp,${PG} .u3-gi-done .tile{animation:none}${PG} .u3-gi-scan .lt{display:none}${PG} .u3-gi-scan .dk{animation:u3gifd 2.8s ease-in-out infinite}${PG} .u3-gi-steps .ok.draw path{animation:none}${PG} .u3-gi-steps .ok.draw{animation:u3gifi .3s both}}
.phone.reduce-motion ${PG} .u3-gi-fly .t,.phone.reduce-motion ${PG} .u3-gi-fly path,.phone.reduce-motion ${PG} .u3-gi-sp,.phone.reduce-motion ${PG} .u3-gi-done .tile{animation:none}
.phone.reduce-motion ${PG} .u3-gi-scan .lt{display:none}
.phone.reduce-motion ${PG} .u3-gi-scan .dk{animation:u3gifd 2.8s ease-in-out infinite}
.phone.reduce-motion ${PG} .u3-gi-steps .ok.draw path{animation:none}
.phone.reduce-motion ${PG} .u3-gi-steps .ok.draw{animation:u3gifi .3s both}
${PG} .u3-gi-scan.end .dk{animation:none!important}
@keyframes u3gifd{0%,100%{opacity:1}50%{opacity:.35}}
@keyframes u3gifi{from{opacity:0}to{opacity:1}}
/* sheets (outside the screen, so scoped by the sheet's own wrapper) */
.sheet .u3-gi-sh{padding:0 0 10px;color:#fff}
.sheet .u3-gi-sh .hd{display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:2px 14px 4px}
.sheet .u3-gi-sh .hd b{text-align:center;font-size:17px;font-weight:600}
.sheet .u3-gi-sh .hd .ok{width:44px;height:44px;border-radius:50%;background:#fff;color:#000;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer}
.sheet .u3-gi-sh .hd .ok[disabled]{background:#2c2c2e;color:#636366;cursor:default}
.sheet .u3-gi-sh .hd .ok svg,.sheet .u3-gi-sh .u3-gi-i{stroke:currentColor;fill:none;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round;display:block}
.sheet .u3-gi-sh .in{margin:14px 16px 0;min-height:52px;border-radius:26px;background:#2c2c2e;display:flex;align-items:center;gap:8px;padding:0 8px 0 18px}
.sheet .u3-gi-sh .in input{flex:1;min-width:0;background:none;border:0;outline:none;color:#fff;font:400 17px var(--sys,-apple-system,sans-serif);padding:14px 0}
.sheet .u3-gi-sh .in input::placeholder,.sheet .u3-gi-sh textarea::placeholder{color:#8e8e93}
.sheet .u3-gi-sh .paste{height:36px;border-radius:18px;background:#fff;color:#000;border:0;padding:0 14px;font:600 15px var(--sys,-apple-system,sans-serif);cursor:pointer;flex:0 0 auto;display:flex;align-items:center;gap:6px}
.sheet .u3-gi-sh .cnt{color:#8e8e93;font-size:13px;flex:0 0 auto;padding-right:10px;font-variant-numeric:tabular-nums}
.sheet .u3-gi-sh .msg{color:#fff;font-size:14px;padding:8px 34px 0;min-height:22px;display:flex;gap:6px;align-items:center}
.sheet .u3-gi-sh .msg:empty{visibility:hidden}
.sheet .u3-gi-sh .go{display:flex;width:calc(100% - 32px);margin:14px 16px 0;height:54px;border-radius:27px;background:#fff;color:#000;border:0;font:600 17px var(--sys,-apple-system,sans-serif);align-items:center;justify-content:center;cursor:pointer}
.sheet .u3-gi-sh .go[disabled]{background:#2c2c2e;color:#636366;cursor:default}
.sheet .u3-gi-sh textarea{display:block;width:calc(100% - 32px);box-sizing:border-box;margin:14px 16px 0;min-height:150px;border-radius:22px;background:#2c2c2e;border:0;outline:none;resize:none;color:#fff;font:400 17px/1.45 var(--sys,-apple-system,sans-serif);padding:14px 18px}
.sheet .u3-gi-sh .cnt2{text-align:right;color:#8e8e93;font-size:13px;padding:6px 32px 0;font-variant-numeric:tabular-nums}
.sheet .u3-gi-sh .seg{margin:10px 16px 0}
.sheet .u3-gi-sh .lst{margin:14px 16px 0;background:#2c2c2e;border-radius:20px;overflow:hidden}
.sheet .u3-gi-sh .lst button{display:flex;width:100%;align-items:center;gap:12px;min-height:52px;padding:0 18px;background:none;border:0;color:#fff;font:400 17px var(--sys,-apple-system,sans-serif);text-align:left;position:relative;cursor:pointer}
.sheet .u3-gi-sh .lst button+button:before{content:"";position:absolute;left:18px;right:0;top:0;height:.5px;background:#48484a}
.sheet .u3-gi-sh .lst button .ck{margin-left:auto;color:#fff}
.sheet .u3-gi-sh .lst img{width:40px;height:40px;border-radius:10px;object-fit:cover}
.sheet .u3-gi-sh .lst small{display:block;color:#8e8e93;font-size:14px}
.sheet .u3-gi-sh .shots{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:14px 16px 0}
.sheet .u3-gi-sh .shots>*{position:relative;aspect-ratio:1;border-radius:14px;overflow:hidden;background:#2c2c2e;border:0;padding:0;cursor:pointer;color:#8e8e93;display:flex;align-items:center;justify-content:center;flex-direction:column;gap:4px;font:400 14px var(--sys,-apple-system,sans-serif)}
.sheet .u3-gi-sh .shots img{width:100%;height:100%;object-fit:cover;display:block}
.sheet .u3-gi-sh .shots .rm{position:absolute;top:6px;right:6px;width:26px;height:26px;border-radius:50%;background:rgba(0,0,0,.6);color:#fff;display:flex;align-items:center;justify-content:center}
.sheet .u3-gi-sh .qr{position:relative;margin:30px auto 0;width:250px;height:250px;border-radius:30px;background:radial-gradient(circle at 50% 45%,#3a3a3c,#111 75%)}
.sheet .u3-gi-sh .qr i{position:absolute;width:46px;height:46px;border:4px solid #fff}
.sheet .u3-gi-sh .qr i:nth-child(1){left:0;top:0;border-right:0;border-bottom:0;border-top-left-radius:30px}
.sheet .u3-gi-sh .qr i:nth-child(2){right:0;top:0;border-left:0;border-bottom:0;border-top-right-radius:30px}
.sheet .u3-gi-sh .qr i:nth-child(3){left:0;bottom:0;border-right:0;border-top:0;border-bottom-left-radius:30px}
.sheet .u3-gi-sh .qr i:nth-child(4){right:0;bottom:0;border-left:0;border-top:0;border-bottom-right-radius:30px}
.sheet .u3-gi-sh .qr .code{position:absolute;inset:70px;color:#8e8e93;opacity:.0;transition:opacity .4s}
.sheet .u3-gi-sh .qr.seen .code{opacity:1;color:#fff}
.sheet .u3-gi-sh .qr .code svg{width:100%;height:100%;stroke:currentColor;fill:none;stroke-width:1.4}
.sheet .u3-gi-sh .qrt{text-align:center;color:#fff;font-size:17px;margin-top:22px}
.sheet .u3-gi-sh .trial{margin:4px 16px 0;height:560px;border-radius:32px;background:center/cover;position:relative;overflow:hidden}
.sheet .u3-gi-sh .trial span{position:absolute;left:16px;top:16px;background:rgba(0,0,0,.55);border-radius:14px;padding:5px 12px;font-size:13px}
`;
    document.head.appendChild(st);
  }

  /* ---------- pieces ---------- */
  const xBtn = `<button class="glass-btn u3-gi-x" data-back aria-label="关闭">${ic('x', 20)}</button>`;
  const backBtn = (filled) => filled ? `<button class="glass-btn u3-gi-x" data-back aria-label="返回">${ic('back', 21)}</button>` : `<button class="glass-btn u3-gi-x" data-u3gi="restart" aria-label="返回">${ic('back', 21)}</button>`;
  const btn = (cls, act, label, extra) => `<button class="u3-gi-btn ${cls}" data-u3gi="${act}"${extra || ''}>${label}</button>`;

  function sourcePage() {
    return `<div class="u3-gi">
      <div class="u3-gi-fly" aria-hidden="true">
        <svg class="ar" viewBox="0 0 320 236" preserveAspectRatio="none"><path d="M126 88C146 60 172 66 182 106"/><path class="hd" d="M173 101l9.5 7 5.5-10.5"/></svg>
        <div class="t a" style="background-image:url(${IMG.a})"></div><div class="t b" style="background-image:url(${IMG.b})"></div><div class="t c">城瘾</div>
      </div>
      <h1 class="u3-gi-h">把你做的游戏<br>搬进来</h1>
      <div class="u3-gi-p">网页小游戏就可以</div>
      ${btn('u3-gi-src', 'link', `${ic('link', 26)}粘贴链接<span class="ch">${ic('chev', 18)}</span>`)}
      ${btn('u3-gi-src', 'qr', `${ic('qr', 26)}扫二维码<span class="ch">${ic('chev', 18)}</span>`)}
      ${btn('u3-gi-src', 'file', `${ic('doc', 26)}选择文件<span class="ch">${ic('chev', 18)}</span>`)}
      <div class="u3-gi-legal">只能导入你有权发布的游戏</div>
    </div>`;
  }

  /* steps: 'done' | 'run' | 'wait' | 'fail' */
  const stepRow = (k, s, t, extra) => {
    const lead = s === 'done' ? ic('check', 22, 'ok') : s === 'run' ? '<span class="u3-gi-sp" aria-hidden="true"></span>' : s === 'fail' ? ic('bang', 22) : '<span class="u3-gi-wt" aria-hidden="true"></span>';
    const said = s === 'done' ? '，已完成' : s === 'run' ? '，进行中' : s === 'fail' ? '，没有完成' : '';
    return `<div data-step="${k}" class="${s === 'wait' ? 'w' : ''}" aria-label="${esc(t + said)}">${lead}<span>${esc(t)}</span>${extra || ''}</div>`;
  };
  function readingPage(st) {
    const file = G.src === 'file';
    const first = file ? '打开文件' : '打开链接';
    let s1 = 'done', s2 = 'run', s3 = 'wait', title = '正在读取', pct = '';
    if (st === 'uploading') { s1 = 'run'; s2 = 'wait'; pct = '<em data-pct>0%</em>'; }
    if (st === 'upload-failed') { s1 = 'fail'; s2 = 'wait'; title = '没有传完'; pct = `<em>${G.failAt}%</em>`; }
    if (st === 'checking') { s2 = 'done'; s3 = 'run'; }
    if (st === 'failed') { s1 = 'fail'; s2 = 'wait'; title = '读不出来'; }
    const found = st === 'checking';
    const halt = st === 'failed' || st === 'upload-failed';
    const foot = halt
      ? `${btn('u3-gi-w', st === 'failed' ? 'another' : 'retry', st === 'failed' ? '换一个' : '重试')}${btn('u3-gi-tb', 'cancel', '取消')}`
      : btn('u3-gi-tb', 'cancel', '取消');
    return `<div class="u3-gi">
      <div class="u3-gi-scan${found ? ' found' : ''}${halt ? ' stop' : ''}" data-scan role="img" aria-label="${esc(found ? '封面：' + G.name : '封面')}"><div class="im" style="background-image:url(${esc(G.cover || SAMPLE.cover)})"></div><div class="dk"></div><div class="lt"></div></div>
      <div class="u3-gi-ttl" data-ttl aria-live="polite">${title}</div>
      <div class="u3-gi-steps" data-steps>${stepRow(1, s1, first, pct)}${stepRow(2, s2, '找到封面和名字')}${stepRow(3, s3, '检查能不能玩')}</div>
      <div class="u3-gi-grow"></div>
      <div class="u3-gi-foot">${foot}</div>
    </div>`;
  }

  function checkPage(st) {
    const can = complete();
    const shots = G.shots.length
      ? `${btn('r', 'shots', `<span class="tx">截图</span><em>${G.shots.length} ${ic('chev', 15)}</em>`)}<div class="u3-gi-strip">${G.shots.map((s, i) => `<button class="u3-gi-btn" data-u3gi="shots" aria-label="截图 ${i + 1}"><img src="${esc(s)}" alt=""></button>`).join('')}</div>`
      : btn('r', 'shots', '<span class="tx">截图</span><em class="add">添加</em>');
    return `<div class="u3-gi">
      <div class="u3-gi-cov" data-cov style="${G.cover ? `background-image:url(${esc(G.cover)})` : ''}">
        ${G.cover ? '' : btn('ph', 'cover', `${ic('photo', 30)}添加封面`)}
        ${G.cover ? `<button class="u3-gi-btn" data-u3gi="cover" style="position:absolute;inset:0;z-index:1" aria-label="换封面"></button>` : ''}
        <div class="nm">${G.name ? `<b>${esc(G.name)}</b>` : `<b style="color:#8e8e93">${btn('', 'name', '添加名字')}</b>`}${btn('u3-gi-c', 'name', ic('pen', 22), ' aria-label="改名字"')}</div>
      </div>
      <div class="u3-gi-g">
        ${btn('r', 'cat', `<span class="tx">类型</span>${G.cat ? `<em>${esc(catShort(G.cat))} ${ic('chev', 15)}</em>` : '<em class="add">添加</em>'}`)}
        ${btn('r', 'desc', `<span class="tx">简介${G.desc ? `<small>${esc(G.desc)}</small>` : ''}</span>${G.desc ? '' : '<em class="add">添加</em>'}`)}
      </div>
      <div class="u3-gi-g">${shots}</div>
      <div class="u3-gi-grow" style="min-height:30px"></div>
      <div class="u3-gi-foot">
        <div class="u3-gi-two">${btn('u3-gi-gb', 'trial', `${ic('play', 17)}试玩`)}${btn('u3-gi-w', 'import', '导入', can ? '' : ' aria-disabled="true"')}</div>
        <div class="u3-gi-fine">审核通过前只有你能看到</div>
      </div>
    </div>`;
  }

  function donePage() {
    return `<div class="u3-gi">
      <div class="u3-gi-done"><div class="tile" style="background-image:url(${esc(G.cover || SAMPLE.cover)})" role="img" aria-label="${esc(G.name)}"></div>
        <h2>已放进「我的游戏」</h2><p>${esc(G.name || SAMPLE.name)} · 审核中</p></div>
      <div class="u3-gi-g" style="margin-top:28px">
        <div class="st">${ic('check', 22)}<div><b>已导入</b><span>只有你能看到</span></div></div>
        <div class="st">${ic('clock', 22)}<div><b>审核</b><span>通常 1 个工作日</span></div></div>
        <div class="st w"><span class="u3-gi-wt" aria-hidden="true"></span><div><b>通过</b><span>可以用在玩法模板里</span></div></div>
      </div>
      <div class="u3-gi-grow"></div>
      <div class="u3-gi-foot">${btn('u3-gi-w', 'make', '用它做玩法模板')}${btn('u3-gi-tb', 'finish', '完成')}</div>
    </div>`;
  }

  /* ---------- sheets ---------- */
  const head = (title, okAct, can) => `<div class="hd"><button class="ios-x" data-close aria-label="关闭">${ic('x', 17)}</button><b>${esc(title)}</b>${okAct ? `<button class="ok" data-u3gi="${okAct}"${can ? '' : ' disabled'} aria-label="完成">${ic('check', 18)}</button>` : '<span></span>'}</div>`;
  const SHEETS = {
    'u3gi-link': () => ({ fit: true, html: `<div class="u3-gi-sh" data-u3gi-sheet="u3gi-link">${head('粘贴链接')}
      <label class="in"><input id="u3gi-url" type="url" inputmode="url" autocomplete="off" autocapitalize="off" spellcheck="false" placeholder="游戏链接" value="${esc(SH.link)}" aria-label="游戏链接"><button class="paste" data-u3gi="paste" type="button">粘贴</button></label>
      <div class="msg" id="u3gi-msg"></div>
      <button class="go" data-u3gi="read"${looksLikeLink(SH.link) ? '' : ' disabled'}>读取</button></div>` }),
    'u3gi-qr': () => ({ cover: true, html: `<div class="u3-gi-sh" data-u3gi-sheet="u3gi-qr" style="padding-top:60px"><div class="qr" data-qr><i></i><i></i><i></i><i></i><span class="code">${ic('qr', 110)}</span></div><div class="qrt" data-qrt>对准电脑上的二维码</div></div>` }),
    'u3gi-file': () => ({ fit: true, html: `<div class="u3-gi-sh" data-u3gi-sheet="u3gi-file">${head('选择文件')}
      <div class="lst">
        <button data-u3gi="pick" data-v="ok"><img src="${IMG.cover}" alt=""><span>夜行外滩<small>最近</small></span></button>
        <button data-u3gi="pick" data-v="bad"><img src="${IMG.more[0]}" alt=""><span>外滩旧版<small>最近</small></span></button>
        <button data-u3gi="browse">${ic('cloud', 22)}<span>iCloud 云盘</span><span class="ck">${ic('chev', 15)}</span></button>
        <button data-u3gi="browse">${ic('folder', 22)}<span>浏览</span><span class="ck">${ic('chev', 15)}</span></button>
      </div></div>` }),
    'u3gi-name': () => ({ fit: true, html: `<div class="u3-gi-sh" data-u3gi-sheet="u3gi-name">${head('名字', 'namedone', !!SH.name.trim())}
      <label class="in"><input id="u3gi-name" maxlength="20" placeholder="给游戏起个名字" value="${esc(SH.name)}" aria-label="名字"><span class="cnt" id="u3gi-namec">${SH.name.length}/20</span></label></div>` }),
    'u3gi-desc': () => ({ fit: true, html: `<div class="u3-gi-sh" data-u3gi-sheet="u3gi-desc">${head('简介', 'descdone', true)}
      <textarea id="u3gi-desc" maxlength="200" placeholder="怎么玩、适合谁、玩多久" aria-label="简介">${esc(SH.desc)}</textarea><div class="cnt2" id="u3gi-descc">${SH.desc.length}/200</div></div>` }),
    'u3gi-cat': () => {
      const g = CATS[SH.tab];
      return { fit: true, html: `<div class="u3-gi-sh" data-u3gi-sheet="u3gi-cat">${head('类型', 'catdone', !!SH.cat)}
        <div class="seg" role="tablist">${CATS.map((x, i) => `<button role="tab" class="${i === SH.tab ? 'sel' : ''}" aria-selected="${i === SH.tab}" data-u3gi="cattab" data-i="${i}">${esc(x.t)}</button>`).join('')}</div>
        <div class="lst" role="radiogroup">${g.items.map((n) => { const v = `${g.t} · ${n}`; const on = SH.cat === v; return `<button role="radio" aria-checked="${on}" data-u3gi="catpick" data-v="${esc(v)}"><span>${esc(n)}</span><span class="ck">${on ? ic('check', 18) : ''}</span></button>`; }).join('')}</div></div>` };
    },
    'u3gi-shots': () => ({ fit: true, html: `<div class="u3-gi-sh" data-u3gi-sheet="u3gi-shots">${head('截图', 'shotsdone', true)}
      <div class="shots">${G.shots.map((s, i) => `<button data-u3gi="shotrm" data-i="${i}" aria-label="删掉截图 ${i + 1}"><img src="${esc(s)}" alt=""><span class="rm">${ic('x', 13)}</span></button>`).join('')}${G.shots.length < 6 ? `<button data-u3gi="shotadd">${ic('plus', 24)}添加</button>` : ''}</div></div>` }),
    'u3gi-trial': () => ({ cover: true, html: `<div class="u3-gi-sh" data-u3gi-sheet="u3gi-trial" style="padding-top:44px"><div class="trial" style="background-image:url(${esc(G.cover || SAMPLE.cover)})"><span>试玩 · 只有你能看到</span></div></div>` }),
  };
  const repaint = () => { const w = document.querySelector('#sheet.on [data-u3gi-sheet]'); if (!w) return; const r = SHEETS[w.dataset.u3giSheet](); const tmp = document.createElement('div'); tmp.innerHTML = r.html; w.replaceWith(tmp.firstElementChild); bindSheet(); };

  /* ---------- page def ---------- */
  const STATES = ['normal', 'link', 'reading', 'checking', 'uploading', 'upload-failed', 'ready', 'incomplete', 'confirm', 'failed', 'done', 'signed-out', 'filled'];
  const isCheck = (s) => s === 'ready' || s === 'incomplete' || s === 'confirm';
  Object.assign(d, {
    states: STATES,
    large: false,
    tabbar: false,
    nav: (ctx) => {
      const st = ctx.state; const s = base(st);
      if (isCheck(s)) return { title: '看看对不对', left: backBtn(st === 'filled'), right: [] };
      return { title: '', left: xBtn, right: [] };
    },
    sheets: Object.assign({}, d.sheets || {}, SHEETS),
    render: (ctx) => {
      const st = ctx.state; const s = base(st);
      if (s === 'signed-out') return `<div style="height:20px"></div>${ui.signedOut({ title: '登录后导入游戏', detail: '登录后导入你自己做的游戏' })}`;
      if (!G.flow) preset(st);
      if (s === 'reading' || s === 'checking' || s === 'uploading' || s === 'upload-failed' || s === 'failed') return readingPage(s);
      if (isCheck(s)) return checkPage(s);
      if (s === 'done') return donePage();
      return sourcePage();
    },
    bind: (root, ctx) => bind(root, ctx),
  });

  /* ---------- behaviour ---------- */
  const reduce = () => { const ph = document.getElementById('phone'); return (ph && ph.classList.contains('reduce-motion')) || matchMedia('(prefers-reduced-motion: reduce)').matches; };
  const hap = (k) => { if (P.haptic) P.haptic(k); };
  const topScreen = () => { const s = document.querySelectorAll('#stack > .screen:not(.out)'); return s[s.length - 1] || null; };
  const alive = (root) => root.isConnected && !root.classList.contains('out');
  let timers = [];
  const later = (fn, ms) => { timers.push(setTimeout(fn, ms)); };
  const clearTimers = () => { timers.forEach(clearTimeout); timers = []; };
  let curState = 'normal';
  function go(s) { clearTimers(); G.flow = true; P.nav.setState(s); }
  const afterCheck = () => (complete() ? 'ready' : 'incomplete');

  function startRead(src, url) { Object.assign(G, { src, url: url || '', name: '', cat: '', desc: '', cover: '', shots: [], failAt: 0 }); P.closeOverlays(); setTimeout(() => go(src === 'file' ? 'uploading' : 'reading'), 220); }

  /* the reading screen ticks off each step as it finishes (simulated here; the app reports real progress) */
  function runReading(root, st) {
    const R = reduce();
    const scan = root.querySelector('[data-scan]');
    const row = (k) => root.querySelector(`[data-step="${k}"]`);
    const setStep = (k, s) => {
      const r = row(k); if (!r) return;
      const t = k === 1 ? (G.src === 'file' ? '打开文件' : '打开链接') : k === 2 ? '找到封面和名字' : '检查能不能玩';
      const em = r.querySelector('em');
      const tmp = document.createElement('div'); tmp.innerHTML = stepRow(k, s, t, em && s !== 'done' ? em.outerHTML : '');
      const n = tmp.firstElementChild; if (s === 'done') { n.querySelector('.ok').classList.add('draw'); hap('light'); }
      r.replaceWith(n);
    };
    const finish = () => {
      scan.classList.add('end'); // the pass ends early when reading ends
      const r = scan.getBoundingClientRect(); const sr = root.getBoundingClientRect();
      G.from = { x: r.left - sr.left, y: r.top - sr.top + root.scrollTop, w: r.width, h: r.height };
      later(() => { if (!alive(root)) return; const next = afterCheck(); hap(next === 'ready' ? 'success' : 'light'); go(next); }, R ? 250 : 420);
    };
    const step3 = (t0) => {
      later(() => { setStep(3, 'done'); if (!G.name) Object.assign(G, JSON.parse(JSON.stringify(SAMPLE))); finish(); }, t0);
    };
    const step2 = (t0) => {
      later(() => { setStep(2, 'done'); Object.assign(G, { name: SAMPLE.name, cover: SAMPLE.cover }); if (G.url.indexOf('partial') < 0) Object.assign(G, { cat: SAMPLE.cat, desc: SAMPLE.desc, shots: SAMPLE.shots.slice() }); scan.classList.add('found'); setStep(3, 'run'); step3(1100); }, t0);
    };
    if (st === 'reading') {
      if (/broken/.test(G.url)) { later(() => { if (alive(root)) { hap('error'); go('failed'); } }, 1300); return; }
      step2(1000);
    } else if (st === 'checking') {
      step3(1100);
    } else if (st === 'uploading') {
      const pctEl = () => root.querySelector('[data-pct]');
      let p = 0; const failAt = G.url === 'bad' ? 63 : 0;
      const tick = () => {
        if (!alive(root)) return;
        p = Math.min(100, p + 7);
        if (failAt && p >= failAt) { G.failAt = failAt; hap('error'); go('upload-failed'); return; }
        const e = pctEl(); if (e) e.textContent = p + '%';
        if (p >= 100) { setStep(1, 'done'); G.url = 'file'; setStep(2, 'run'); step2(900); return; }
        later(tick, 110);
      };
      later(tick, 200);
    }
  }

  function grow(root) {
    // step 2 → 3: the cover grows into the header (matched geometry); Reduce Motion: a fade
    const f = G.from; G.from = null;
    const cov = root.querySelector('[data-cov]'); if (!cov || !cov.animate) return;
    if (!f || reduce()) { cov.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 280, easing: 'ease-out' }); return; }
    requestAnimationFrame(() => {
      const r = cov.getBoundingClientRect(); const sr = root.getBoundingClientRect();
      const x = r.left - sr.left, y = r.top - sr.top + root.scrollTop;
      const sx = f.w / r.width, sy = f.h / r.height;
      cov.style.transformOrigin = '0 0';
      cov.animate([{ transform: `translate(${f.x - x}px,${f.y - y}px) scale(${sx},${sy})`, borderRadius: '36px' }, { transform: 'none', borderRadius: '32px' }], { duration: 560, easing: 'cubic-bezier(.2,.9,.25,1.05)' });
      [...root.querySelectorAll('.u3-gi-g,.u3-gi-foot')].forEach((el, i) => el.animate([{ opacity: 0, transform: 'translateY(14px)' }, { opacity: 1, transform: 'none' }], { duration: 380, delay: 220 + i * 60, easing: 'cubic-bezier(.2,.8,.2,1)', fill: 'backwards' }));
    });
  }

  const confirmImport = () => P.openDialog({ title: `导入「${G.name}」？`, msg: '审核通过前只有你能看到', ok: '导入', cancel: '取消', then: { state: 'done' } });
  const failSheet = () => P.openActionSheet({ title: '这个游戏读不出来', msg: '换一个链接或文件再试', items: [{ t: '换一个', state: 'normal' }] });

  function bind(root, ctx) {
    const st = base(ctx.state); curState = ctx.state;
    G.flow = false; clearTimers();
    root.querySelectorAll(':scope > .nav .u3-gi-x').forEach((b) => b.classList.remove('plain'));
    if (st === 'link') setTimeout(() => { if (alive(root)) openLink(); }, 80);
    if (st === 'reading' || st === 'checking' || st === 'uploading') runReading(root, st);
    if (isCheck(st)) grow(root);
    if (st === 'confirm') setTimeout(() => { if (alive(root)) confirmImport(); }, 120);
    if (st === 'failed') setTimeout(() => { if (alive(root) && !document.querySelector('.asheet.on')) failSheet(); }, 160);
    if (st === 'upload-failed' || st === 'failed') { /* error haptic fires when the flow lands here */ }
  }

  function openLink() { SH.link = ''; P.openSheet('u3gi-link'); setTimeout(bindSheet, 60); }
  function bindSheet() {
    const url = document.getElementById('u3gi-url');
    if (url && !url._u3) {
      url._u3 = true;
      const sync = () => { SH.link = url.value; const go2 = document.querySelector('#sheet [data-u3gi="read"]'); if (go2) go2.disabled = !looksLikeLink(url.value); const m = document.getElementById('u3gi-msg'); if (m) m.textContent = url.value.trim() && !looksLikeLink(url.value) ? '这不像是一个链接' : ''; };
      url.addEventListener('input', sync);
      url.addEventListener('keydown', (e) => { if (e.key === 'Enter' && looksLikeLink(url.value)) { e.preventDefault(); startRead('link', url.value.trim()); } });
      setTimeout(() => { try { url.focus({ preventScroll: true }); } catch (e) { /* ignore */ } }, 300);
    }
    const nm = document.getElementById('u3gi-name');
    if (nm && !nm._u3) { nm._u3 = true; nm.addEventListener('input', () => { SH.name = nm.value; document.getElementById('u3gi-namec').textContent = `${nm.value.length}/20`; const ok = document.querySelector('#sheet [data-u3gi="namedone"]'); if (ok) ok.disabled = !nm.value.trim(); }); }
    const ds = document.getElementById('u3gi-desc');
    if (ds && !ds._u3) { ds._u3 = true; ds.addEventListener('input', () => { SH.desc = ds.value; document.getElementById('u3gi-descc').textContent = `${ds.value.length}/200`; }); }
    const qr = document.querySelector('#sheet [data-qr]');
    if (qr && !qr._u3) {
      qr._u3 = true;
      setTimeout(() => { if (!qr.isConnected) return; qr.classList.add('seen'); const t = document.querySelector('#sheet [data-qrt]'); if (t) t.textContent = '已找到'; hap('light'); setTimeout(() => { if (qr.isConnected) startRead('scan', LINK); }, 600); }, 1600);
    }
  }
  const backToCheck = () => { P.closeOverlays(); setTimeout(() => go(afterCheck()), 240); };

  document.addEventListener('click', (e) => {
    const b = e.target.closest && e.target.closest('[data-u3gi]'); if (!b || b.disabled) return;
    const root = topScreen(); if (!root || root.dataset.page !== 'game-import') return;
    const a = b.dataset.u3gi; e.preventDefault(); e.stopPropagation();
    switch (a) {
      /* 1 · source */
      case 'link': openLink(); break;
      case 'qr': P.openSheet('u3gi-qr'); setTimeout(bindSheet, 60); break;
      case 'file': P.openSheet('u3gi-file'); break;
      case 'paste': { const u = document.getElementById('u3gi-url'); if (u) { u.value = LINK; u.dispatchEvent(new Event('input')); } hap('light'); break; }
      case 'read': if (looksLikeLink(SH.link)) startRead('link', SH.link.trim()); break;
      case 'pick': startRead('file', b.dataset.v === 'bad' ? 'bad' : 'pending'); break;
      case 'browse': P.toast('打开「文件」'); break;
      /* 2 · reading */
      case 'cancel': clearTimers(); go('normal'); break;
      case 'retry': G.url = 'pending'; go('uploading'); break;
      case 'another': go('normal'); break;
      /* 3 · check */
      case 'restart': go('normal'); break;
      case 'name': SH.name = G.name; P.openSheet('u3gi-name'); setTimeout(bindSheet, 60); break;
      case 'namedone': G.name = SH.name.trim(); backToCheck(); break;
      case 'desc': SH.desc = G.desc; P.openSheet('u3gi-desc'); setTimeout(bindSheet, 60); break;
      case 'descdone': G.desc = SH.desc.trim(); backToCheck(); break;
      case 'cat': { SH.cat = G.cat; const gi = CATS.findIndex((g) => G.cat.indexOf(g.t) === 0); SH.tab = gi >= 0 ? gi : 0; P.openSheet('u3gi-cat'); break; }
      case 'cattab': SH.tab = +b.dataset.i; repaint(); break;
      case 'catpick': SH.cat = b.dataset.v; repaint(); break;
      case 'catdone': G.cat = SH.cat; backToCheck(); break;
      case 'shots': P.openSheet('u3gi-shots'); break;
      case 'shotrm': G.shots.splice(+b.dataset.i, 1); repaint(); break;
      case 'shotadd': { const pool = SAMPLE.shots.concat(IMG.more); G.shots.push(pool[G.shots.length % pool.length]); repaint(); break; }
      case 'shotsdone': backToCheck(); break;
      case 'cover': P.openActionSheet({ title: '封面', items: [{ t: '从相册选择', 'u3gi-cov': 'album' }, ...(G.shots.length ? [{ t: '用一张截图', 'u3gi-cov': 'shot' }] : [])] }); break;
      case 'trial': P.openSheet('u3gi-trial'); break;
      case 'import': if (complete()) confirmImport(); else hap('warning'); break;
      /* done */
      case 'make': P.nav.push('template-editor', { game: 'import' }); break;
      case 'finish': P.nav.pop(); break;
      default: break;
    }
  }, true);
  // cover choices from the action sheet (its rows carry data-u3gi-cov)
  document.addEventListener('click', (e) => {
    const b = e.target.closest && e.target.closest('[data-u3gi-cov]'); if (!b) return;
    const root = topScreen(); if (!root || root.dataset.page !== 'game-import') return;
    e.preventDefault(); e.stopPropagation();
    G.cover = b.dataset.u3giCov === 'shot' && G.shots.length ? G.shots[0] : IMG.more[0];
    P.closeOverlays(); setTimeout(() => go(afterCheck()), 240);
  }, true);
})(window.Proto);
