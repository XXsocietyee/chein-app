/* gameplay · 玩法平台 (owner 12-11: "implement free exploration and integrate City Monopoly and City Orienteering into
   this single platform"). One hub launches three DIFFERENT games, each with its own screens:
     城市定向  orient   → ordered theme routes: existing app pages play-session (story HUD) / orienteering (checkpoint scoring)
     自由探索  explore  → the mini-program's mode-2 theme play (pages/play/index.wxml「自由探索(mode2)首屏」): a foil card
                          pack → dealt station grid, any order, progress ring, station sheet → task → stamp, recap
     城市大富翁 monopoly → its own board (pages/gameplay/monopoly.js), app only
   城市漫游 · 迷雾 (pages/roam fog-of-war) is NOT one of these — it stays where it is and is only linked as its own entry.
   Shared: the session lifecycle in P.play (start → pause/resume → finish → recap → history) feeding the 继续游戏 player. */
(function (P) {
  'use strict';
  const ui = P.ui; const esc = P.esc; const I = P.icon;

  /* ---------------- shared session layer ---------------- */
  const MODES = {
    orient: { name: '城市定向', page: 'play-session', tint: '#FF8A3D' },
    score: { name: '计分定向', page: 'orienteering', tint: '#FF8A3D' },
    explore: { name: '自由探索', page: 'fe-play', tint: '#B07CFF' },
    monopoly: { name: '城市大富翁', page: 'monopoly', tint: '#E5484D' },
    roam: { name: '城市漫游', page: 'roam-session', tint: '#3FB6A8' },
  };
  const D = P.data;
  D.play = D.play || {
    active: { mode: 'orient', title: '外滩夜行计划', chapter: '第 3 章', progress: 0.42, startedAt: Date.now() - 42 * 60000, page: 'play-session', paused: false, dist: 420, next: '老码头' },
    history: [
      { mode: 'explore', title: '城市附近发现', when: '昨天 15:20', km: 2.2, mins: 74, line: '6 家里体验了 4 家 · 集到 4 枚印章' },
      { mode: 'monopoly', title: '徐汇梧桐区', when: '12月9日', km: 1.8, mins: 35, line: '+64 城币 · 声望 +3 · 新占 1 店' },
      { mode: 'orient', title: '老建筑年份线索', when: '12月7日', km: 3.2, mins: 96, line: '6/6 站 · 第 3 章 · 通关' },
      { mode: 'score', title: '徐汇梧桐区定向', when: '12月2日', km: 2.6, mins: 41, line: '120 分 · 全场第 2' },
    ],
  };
  const S = D.play;
  // Live Activity distance: walking ~1.4 m/s toward the next stop while a run is active and not paused (P2 #19).
  setInterval(() => { const a = S.active; if (!a || a.paused) return; a.dist = Math.max(0, Math.round((a.dist == null ? 420 : a.dist) - 1.4)); if (a.dist <= 0) a.dist = 420; }, 1000);
  const listeners = [];
  const emit = () => listeners.forEach((f) => { try { f(S.active); } catch (e) { console.error(e); } });
  P.play = {
    modes: MODES,
    get active() { return S.active; },
    onChange(f) { listeners.push(f); },
    start(mode, opts) {
      const m = MODES[mode] || MODES.orient; const o = opts || {};
      S.active = { mode, title: o.title || m.name, chapter: o.chapter || '', progress: o.progress || 0, startedAt: Date.now(), page: o.page || m.page, params: o.params || {}, paused: false, dist: o.dist || 420, next: o.next || '下一站' };
      emit(); return S.active;
    },
    // viewing a game page never starts or replaces the active run (audit C19); only 开始/继续 call start()
    touch(mode, patch) { if (!S.active || S.active.mode !== mode) return null; const p = Object.assign({}, patch || {}); delete p.startedAt; Object.assign(S.active, p); emit(); return S.active; },
    pause() { if (S.active) { S.active.paused = true; emit(); } },
    resume() { if (S.active) { S.active.paused = false; emit(); } },
    finish(summary) {
      const a = S.active; if (!a) return null;
      const mins = Math.max(1, Math.round((Date.now() - a.startedAt) / 60000));
      const rec = Object.assign({ mode: a.mode, title: a.title, when: '刚刚', km: 0, mins }, summary || {});
      S.history.unshift(rec); S.last = rec; S.active = null; emit(); return rec;
    },
    openActive() {
      const a = S.active;
      if (!a) { P.nav.push('play-hub'); return; }
      const navPage = a.page === 'play-session' || a.page === 'orienteering';
      if (navPage && P.gp && P.gp.turnNav) {
        P.gp.turnNav.key = a.page === 'orienteering' ? 'orient' : 'story';
        if (P.gp.turnNav.live) P.gp.turnNav._keep = true;
      }
      const st = navPage ? (a.paused ? 'nav-paused' : 'nav') : a.page === 'fe-play' ? 'dealt' : 'normal';
      P.nav.push(a.page, a.params || {}, st);
    },
    lastOf(mode) { return S.history.find((h) => h.mode === mode || (mode === 'orient' && h.mode === 'score')); },
  };

  /* ---------------- styles (prefix pf- hub, fe- free explore) ---------------- */
  const css = document.createElement('style');
  css.textContent = `
.pf-hub{padding:0 16px 24px;display:flex;flex-direction:column;gap:14px}
.pf-game{position:relative;border-radius:28px;overflow:hidden;min-height:228px;cursor:pointer;isolation:isolate;transition:transform .2s var(--spring);border:.5px solid rgba(255,255,255,.08)}
.pf-game:active{transform:scale(.985)}
.pf-game .art{position:absolute;inset:0;background:center/cover no-repeat;z-index:-2}
.pf-game .art::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.05) 0%,rgba(0,0,0,.25) 45%,rgba(0,0,0,.8))}
.pf-game .body{position:relative;padding:18px 18px 16px;display:flex;flex-direction:column;min-height:228px}
.pf-game .tag{align-self:flex-start;display:inline-flex;align-items:center;gap:6px;height:26px;padding:0 10px;border-radius:12px;font:700 12px var(--sys);background:rgba(0,0,0,.45);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
.pf-game .tag i{width:8px;height:8px;border-radius:50%;background:var(--tint)}
.pf-game h2{margin:auto 0 4px;font:800 28px/1.1 var(--sysd);letter-spacing:.5px}
.pf-game .en{font:600 13px var(--cond);letter-spacing:1.4px;opacity:.75;margin-bottom:8px}
.pf-game p{margin:0 0 12px;font-size:13px;color:rgba(255,255,255,.82);max-width:30ch;line-height:1.45}
.pf-game .row2{display:flex;align-items:center;gap:10px}
.pf-game .go{height:44px;padding:0 20px;border-radius:22px;border:0;background:#F8F8F8;color:#0A0A0A;font:700 15px var(--sys);cursor:pointer;display:inline-flex;align-items:center;gap:6px;flex:0 0 auto}
.pf-game .go.cont{background:#F8F8F8;color:#0A0A0A}
.pf-game .go.cont svg{color:var(--tint)}
.pf-game .last{font-size:12px;color:rgba(255,255,255,.72);line-height:1.35;min-width:0}
.pf-game .last b{display:block;color:#fff;font-weight:600}
.pf-game .rules{position:absolute;top:10px;right:10px;width:44px;height:44px;border-radius:22px;border:0;background:rgba(0,0,0,.4);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:#fff;display:grid;place-items:center;cursor:pointer}
.pf-active{display:flex;align-items:center;gap:12px;padding:12px 14px;border-radius:22px;background:rgba(30,30,34,.7);border:.5px solid rgba(255,255,255,.1);cursor:pointer}
.pf-active .dot{width:10px;height:10px;border-radius:50%;background:#30D158;box-shadow:0 0 0 4px rgba(48,209,88,.2);animation:pfPulse 2s ease-in-out infinite;flex:0 0 auto}
.pf-active.paused .dot{background:#FF9F0A;box-shadow:0 0 0 4px rgba(255,159,10,.2);animation:none}
@keyframes pfPulse{50%{box-shadow:0 0 0 8px rgba(48,209,88,0)}}
.pf-active b{display:block;font:600 15px var(--sys)}.pf-active span{font-size:12px;color:var(--ink2)}
.pf-roam{display:flex;align-items:center;gap:12px;padding:14px;border-radius:22px;background:linear-gradient(120deg,rgba(63,182,168,.22),rgba(30,30,34,.7));border:.5px solid rgba(255,255,255,.08);cursor:pointer}
.pf-roam .ic{width:44px;height:44px;border-radius:12px;background:#3FB6A8;display:grid;place-items:center;flex:0 0 auto}
.pf-roam b{display:block;font:700 15px var(--sys)}.pf-roam span{font-size:12px;color:var(--ink2)}
.pf-quick{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.pf-quick button{height:84px;border-radius:16px;border:.5px solid rgba(255,255,255,.08);background:rgba(30,30,34,.6);color:var(--ink);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;font:600 13px var(--sys);cursor:pointer}
.pf-quick button svg{width:24px;height:24px}
.pf-hist{display:flex;gap:12px;align-items:center;padding:12px 0;border-bottom:.5px solid rgba(255,255,255,.08);cursor:pointer}
.pf-hist .m{width:40px;height:40px;border-radius:12px;display:grid;place-items:center;flex:0 0 auto;font:800 13px var(--sysd);color:#fff}
.pf-hist b{display:block;font:600 15px var(--sys)}.pf-hist span{font-size:12px;color:var(--ink2)}
.pf-prism{width:22px;height:22px;display:inline-block;flex:0 0 auto}
.pf-pick{display:flex;flex-direction:column;gap:10px;padding:0 16px 24px}
.pf-pick .opt{border-radius:16px;background:rgba(255,255,255,.06);padding:14px;display:flex;gap:12px;align-items:center;cursor:pointer}
.pf-pick .opt .im{width:64px;height:64px;border-radius:12px;background:center/cover;flex:0 0 auto}
.pf-pick .opt b{display:block;font:700 15px var(--sysd)}.pf-pick .opt span{font-size:12px;color:var(--ink2)}
.pf-recap{padding:0 16px 30px}
.pf-recap .cover{height:220px;border-radius:22px;background:center/cover;position:relative;overflow:hidden}
.pf-recap .cover::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,transparent 40%,rgba(0,0,0,.6))}
.pf-recap .big{display:flex;gap:10px;margin:16px 0}
.pf-recap .big>div{flex:1;border-radius:16px;background:rgba(30,30,34,.7);padding:12px;text-align:center}
.pf-recap .big b{display:block;font:800 28px var(--cond)}.pf-recap .big span{font-size:12px;color:var(--ink2)}
.pf-stamps{display:flex;gap:10px;flex-wrap:wrap;margin:6px 0 4px}
.pf-stamps span{width:58px;height:58px;border-radius:50%;border:2px dashed rgba(255,255,255,.25);display:grid;place-items:center;font:700 12px var(--sys);color:var(--ink2);text-align:center;line-height:1.15}
.pf-stamps span.on{border:2px solid #B07CFF;color:#fff;background:rgba(176,124,255,.18);transform:rotate(-8deg)}

/* ---- 自由探索 mode2 (mini-program pages/play .fx-*) ---- */
.fe{position:relative;min-height:100%;padding:0 0 40px;isolation:isolate}
.fe-cover{position:relative;height:300px;margin-bottom:-110px;background:center/cover;z-index:0}.fe-cover i{position:absolute;inset:0;background:linear-gradient(180deg,rgba(10,10,11,.25) 0%,rgba(10,10,11,0) 30%,rgba(10,10,11,.55) 70%,#0A0A0B 100%)}
.fe-pass{position:relative;z-index:1}
.fe-bg{position:absolute;inset:0 0 auto;height:900px;z-index:-1;overflow:hidden;pointer-events:none}
.fe-bg b{position:absolute;inset:-40px;background:center/cover;filter:blur(36px) saturate(1.2);transform:scale(1.2)}
.fe-bg i{position:absolute;inset:0;background:linear-gradient(180deg,rgba(10,10,11,.35),rgba(10,10,11,.7) 60%,#0A0A0B);transition:opacity .6s}
.fe.pack .fe-bg i{opacity:.45}
.fe-pass,.fe-lhd,.fe-grid{transition:opacity .45s ease,transform .45s var(--el)}
.fe.pack .fe-pass,.fe.pack .fe-lhd{opacity:0;transform:translateY(12px);pointer-events:none}
.fe-pass{padding:6px 16px 18px}
.fe-claim{font:800 24px/1.3 var(--sysd);margin-top:4px}
.fe-sub{margin-top:8px;font-size:13px;line-height:1.6;color:rgba(255,255,255,.72)}
.fe-prow{display:flex;align-items:center;gap:16px;margin-top:16px}
.fe-ring{position:relative;width:78px;height:78px;flex:0 0 auto}
.fe-ring svg{width:78px;height:78px;transform:rotate(-90deg)}
.fe-ring .c{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center}
.fe-ring .c b{font:800 20px var(--cond);font-variant-numeric:tabular-nums}
.fe-ring .c span{font-size:12px;color:var(--ink2)}
.fe-meta{display:flex;flex-direction:column;gap:4px;font-size:13px;color:var(--ink2)}
.fe-meta b{color:var(--ink);font-weight:600}
.fe-lhd{display:flex;align-items:center;padding:0 16px 10px}
.fe-lhd b{font:700 15px var(--sys)}
.fe-lhd button{margin-left:auto;width:40px;height:40px;border-radius:22px;border:0;background:rgba(255,255,255,.08);color:var(--ink);display:grid;place-items:center;cursor:pointer}
.fe-grid{display:flex;flex-wrap:wrap;gap:11px;padding:0 16px}
.fe-tile{position:relative;width:calc((100% - 11px)/2);height:186px;border-radius:22px;overflow:hidden;cursor:pointer;background:#1C1C1E;opacity:0;transform:translate(var(--tx0,0),var(--ty0,0)) rotate(var(--rot,0deg)) scale(.6)}
.fe-tile.dealt{opacity:1;transform:none;transition:transform .62s cubic-bezier(.25,1.25,.45,1),opacity .25s}
.fe-tile:active{filter:brightness(1.15)}
.fe-tile .im{position:absolute;inset:0;background:center/cover;transition:filter .4s}
.fe-tile .sh{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.08) 30%,rgba(0,0,0,.78))}
.fe-tile .tags{position:absolute;left:10px;top:10px;display:flex;flex-direction:column;gap:5px;align-items:flex-start}
.fe-tile .chap{padding:3px 9px;border-radius:8px;background:rgba(0,0,0,.5);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);font:700 12px var(--sys)}
.fe-tile .biz{display:flex;align-items:center;gap:5px;padding:3px 9px;border-radius:8px;background:rgba(0,0,0,.42);font:600 12px var(--sys)}
.fe-tile .biz i{width:6px;height:6px;border-radius:50%;background:#30D158}.fe-tile .biz i.closed{background:#8E8E93}.fe-tile .biz i.soon{background:#FF9F0A}
.fe-tile .st{position:absolute;right:10px;top:10px;padding:3px 9px;border-radius:8px;background:rgba(255,159,10,.92);color:#141416;font:700 12px var(--sys);max-width:62%}
.fe-tile .c{position:absolute;left:12px;right:12px;bottom:12px}
.fe-tile .n{display:block;font:700 15px var(--sysd);color:#fff}
.fe-tile .p{display:block;margin-top:3px;font-size:12px;color:rgba(255,255,255,.66)}
.fe-tile.done .im{filter:grayscale(.85) brightness(.55)}
.fe-tile.done .n{color:#B7BBC2}
.fe-tile .stamp{position:absolute;right:10px;top:10px;bottom:auto;width:46px;height:46px;border-radius:50%;border:2px solid #B07CFF;color:#D8C2FF;display:grid;place-items:center;font:800 12px var(--sys);transform:rotate(-14deg);background:rgba(176,124,255,.12)}
.fe-tile.just .stamp{animation:feStamp .55s cubic-bezier(.3,1.6,.5,1)}
@keyframes feStamp{0%{transform:rotate(-14deg) scale(2.2);opacity:0}60%{transform:rotate(-14deg) scale(.92);opacity:1}100%{transform:rotate(-14deg) scale(1)}}
.fe-tile.flip{animation:feFlip .6s ease-in-out}
@keyframes feFlip{0%{transform:perspective(600px) rotateY(0)}50%{transform:perspective(600px) rotateY(90deg)}100%{transform:perspective(600px) rotateY(0)}}
/* foil card pack */
.fe-packwrap{position:absolute;left:0;right:0;top:40px;height:560px;display:grid;place-items:center;z-index:5;cursor:pointer}
.fe-pack{position:relative;width:216px;height:378px;transform:rotate(-4deg);transition:transform .3s var(--el)}
.fe-pack .bd{position:absolute;inset:0;border-radius:8px;overflow:hidden;background:linear-gradient(125deg,#cfd6e6 0%,#f6f7fb 18%,#b9c7ff 32%,#ffd6f2 46%,#c9fff2 60%,#e9ecf5 74%,#aab6d6 100%);box-shadow:0 30px 60px rgba(0,0,0,.55),inset 0 0 0 1px rgba(255,255,255,.4)}
.fe-pack .bd::before{content:"";position:absolute;inset:0;background:repeating-linear-gradient(100deg,rgba(255,255,255,0) 0 14px,rgba(255,255,255,.35) 18px,rgba(255,255,255,0) 24px);mix-blend-mode:overlay}
.fe-pack .sheen{position:absolute;inset:-40%;background:linear-gradient(105deg,transparent 40%,rgba(255,255,255,.75) 50%,transparent 60%);animation:feSheen 3.2s ease-in-out infinite}
@keyframes feSheen{0%{transform:translateX(-60%)}60%,100%{transform:translateX(60%)}}
.fe-pack .pr{position:absolute;left:22px;right:22px;top:110px;font:900 28px/1.25 var(--sysd);color:#0A0A0A;letter-spacing:.5px}
.fe-pack .seal{position:absolute;left:0;right:0;height:30px;background:repeating-linear-gradient(90deg,rgba(0,0,0,.12) 0 2px,transparent 2px 6px),linear-gradient(90deg,#c8cfe0,#eef0f7,#c3cbe2);border-radius:10px 10px 0 0}
.fe-pack .seal.t{top:0;transition:transform .45s cubic-bezier(.4,0,.2,1)}
.fe-pack .seal.b{bottom:0;border-radius:0 0 10px 10px}
.fe-pack.shake{animation:feShake .36s ease-in-out}
@keyframes feShake{0%,100%{transform:rotate(-4deg)}20%{transform:rotate(3deg) translateX(4px)}40%{transform:rotate(-7deg) translateX(-4px)}60%{transform:rotate(2deg)}80%{transform:rotate(-5deg)}}
.fe-pack.tear .seal.t{transform:translateX(130%) rotate(8deg)}
.fe-pack.burst{animation:feBurst .5s ease-in forwards}
@keyframes feBurst{to{transform:rotate(-4deg) scale(1.25);opacity:0;filter:brightness(2)}}
.fe-rays{position:absolute;left:50%;top:50%;width:0;height:0;pointer-events:none}
.fe-rays i{position:absolute;left:-3px;bottom:0;width:6px;height:0;border-radius:3px;background:linear-gradient(0deg,#fff,rgba(255,255,255,0));transform-origin:50% 100%;animation:feRay .6s ease-out forwards}
@keyframes feRay{from{height:0;opacity:1}to{height:240px;opacity:0}}
.fe-dim{position:absolute;inset:0;background:rgba(0,0,0,.35);z-index:4;pointer-events:none;transition:opacity .4s}
.fe:not(.pack) .fe-dim{opacity:0}
.fe.pack .fe-grid{visibility:hidden}
/* station sheet (mode-2 sheet) */
.fe-sheet .cov{position:relative;height:200px;margin:-8px 0 0;background:center/cover #222}
.fe-sheet .cov .tg{position:absolute;left:14px;top:14px;padding:4px 10px;border-radius:12px;background:rgba(0,0,0,.55);font:700 12px var(--sys)}
.fe-sheet .cov .op{position:absolute;left:14px;top:46px;display:flex;gap:6px;align-items:center;padding:4px 10px;border-radius:12px;background:rgba(0,0,0,.55);font:600 12px var(--sys)}
.fe-sheet .cov .op i{width:7px;height:7px;border-radius:50%}
.fe-sheet .cov .fade{position:absolute;inset:auto 0 0;height:70px;background:linear-gradient(transparent,rgba(30,30,34,.96))}
.fe-sheet .bd{padding:4px 18px 22px}
.fe-sheet .nm{font:700 24px "Songti SC","New York",Georgia,serif}
.fe-sheet .mt{font-size:13px;color:var(--ink2);margin-top:4px}
.fe-sheet .hook{margin-top:14px;padding:12px 14px;border-radius:16px;background:rgba(176,124,255,.12);line-height:1.6}
.fe-sheet .hook small{display:block;font:700 12px var(--sys);color:#C9A7FF;margin-bottom:4px}
.fe-sheet .game{margin-top:14px;padding:14px;border-radius:16px;background:rgba(255,255,255,.06)}
.fe-sheet .game b{display:block;font:700 17px "Songti SC",Georgia,serif}
.fe-sheet .game span{display:block;font-size:13px;color:var(--ink2);margin-top:4px;line-height:1.5}
.fe-sheet .note{margin-top:12px;font-size:13px;color:var(--ink2);text-align:center}
.fe-sheet .nav{display:flex;gap:8px;align-items:center;justify-content:center;margin-top:12px;height:44px;border-radius:22px;background:rgba(255,255,255,.06);font:600 13px var(--sys);cursor:pointer}
.fe-sheet .opts{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-top:12px}
.fe-sheet .opts button{height:72px;border-radius:16px;border:0;background:rgba(255,255,255,.08);color:var(--ink);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;font:600 12px var(--sys);cursor:pointer}
.fe-sheet .opts button svg{width:22px;height:22px}
.fe-sheet .done-row{display:flex;justify-content:space-between;margin-top:14px;padding:12px 14px;border-radius:12px;background:rgba(48,209,88,.12);color:#5BE584;font-weight:600}
`;
  document.head.appendChild(css);

  const prism = (c) => `<svg class="pf-prism" viewBox="0 0 24 24" aria-hidden="true"><path d="M12 2 21 19H3z" fill="${c || '#111'}"/><path d="M12 2 21 19l-9 3z" fill="rgba(255,255,255,.18)"/><path d="M12 2v20" stroke="rgba(255,255,255,.35)" stroke-width=".8"/></svg>`;
  const modeChip = (m) => { const c = MODES[m] || MODES.orient; return `<span class="m" style="background:${c.tint}">${c.name.slice(0, 2)}</span>`; };

  /* ---------------- 自由探索 data (theme card pack) ---------------- */
  const FE = {
    title: '自由探索 · 城市附近发现',
    sub: '6 家小店 · 30 天内任意顺序',
    cover: 'assets/gameplay/ch-9914611.jpg',
    nodes: [
      { id: 'n1', name: '一只猫咖啡', chap: '第一章', img: 'assets/gameplay/ch-9914611.jpg', play: '手冲一杯 · 店猫陪坐', open: ['营业中', ''], dist: '320 m', hook: '店猫芋圆认得常来的人，你还不算。坐满二十分钟它会过来闻你一下。', game: ['店猫观察', '在店里找到芋圆，拍一张它的照片。'], kind: 'photo' },
      { id: 'n2', name: '慎成里面包房', chap: '第二章', img: 'assets/gameplay/ch-9914612.jpg', play: '下午茶套餐 · 葱油卷', open: ['营业中', ''], dist: '540 m', hook: '下午三点出炉的葱油卷，五点前就卖完。', game: ['猜面包', '老板会给你一块切片，猜出它是哪一款。'], kind: 'choice', crowd: '排队中，建议先去别家' },
      { id: 'n3', name: '嘉澜庭花店', chap: '第三章', img: 'assets/gameplay/ch-9914613.jpg', play: '一束小花 · 第 48 页', open: ['即将打烊', 'soon'], dist: '780 m', hook: '门口一桶一桶的洋桔梗，店主会把第 48 页的诗夹进花里。', game: ['第 48 页', '翻到店里那本诗集的第 48 页，写下第一句。'], kind: 'answer' },
      { id: 'n4', name: '永嘉路照相馆', chap: '第四章', img: 'assets/gameplay/cover-9914301.jpg', play: '一张老照片明信片', open: ['营业中', ''], dist: '1.1 km', hook: '柜台抽屉里有一沓 1980 年代的底片，可以挑一张冲出来。', game: ['扫码到店', '扫柜台上的城瘾码，领一张明信片。'], kind: 'qr' },
      { id: 'n5', name: '老洋房茶室', chap: '第五章', img: 'assets/gameplay/cover-9914001.jpg', play: '一壶单丛 · 花园位', open: ['休息中', 'closed'], dist: '1.4 km', hook: '花园里那棵广玉兰比房子还老。', game: ['闻香', '三只杯子里各是什么茶？'], kind: 'choice' },
      { id: 'n6', name: '步高里书店', chap: '第六章', img: 'assets/gameplay/cover-9913601.jpg', play: '旧书换书 · 一枚书签', open: ['营业中', ''], dist: '1.6 km', hook: '带一本你读完的书来，可以换走架上任意一本。', game: ['换一本书', '拍下你换走的那本书的封面。'], kind: 'photo' },
    ],
    done: new Set(['n4']),
  };

  /* ---------------- play hub ---------------- */
  const GAMES = [
    { mode: 'orient', title: '城市定向', en: 'CITY ORIENTEERING', img: 'assets/gameplay/cover-9913601.jpg', tint: '#FF8A3D', tag: '主题路线 · 按顺序', line: '跟着故事，一站一站解锁', rule: '跟着主题故事一站一站走：到点打卡、解谜，过章节门开下一章。也可以玩限时的计分定向。' },
    { mode: 'explore', title: '自由探索', en: 'FREE EXPLORE', img: 'assets/gameplay/ch-9914611.jpg', tint: '#B07CFF', tag: '主题卡包 · 不分先后', line: '几家好店，想去哪家先去哪家', rule: '拆开主题卡包，几家互补的店和地点一次发给你。想去哪家先去哪家，体验一家盖一枚章。' },
    { mode: 'monopoly', title: '城市大富翁', en: 'CITY MONOPOLY', img: 'assets/gameplay/cover-9914601.jpg', tint: '#E5484D', tag: '仅 App', line: '到店打卡，占下整条街', rule: '街上的店就是地产格。到店拍照打卡占下它，别人来打卡付你租金；对手的店用 d20 挑战。' },
  ];
  const RULES = {
    orient: [['主题路线', '按故事顺序走站点，下一站写在故事里。'], ['打卡', '到点 40 米内打卡，解谜或拍照完成本站。'], ['章节门', '每章结束有一座黑色三棱镜，过关进入下一章。'], ['计分定向', '检查点顺序不限，越快分越高。']],
    explore: [['卡包', '每个主题是一包卡：拆开后，几家店和地点同时发到你面前。'], ['不分先后', '没有第几站，也不要求一天走完。想去哪家先去哪家。'], ['到店', '到店后出示核销码给商家扫，或完成店里的小任务。'], ['集章', '体验一家，卡面盖一枚章。集满就能领主题奖励。']],
    monopoly: [['占店', '到店门口拍照打卡并停留 60 秒，空店就归你。'], ['租金', '别人来你的店打卡会付租金；你去别人的店也要付。'], ['声望', '去别人店打卡赚声望，可解锁挑战、发帖、收购报价。'], ['挑战', '对手的店用金色 d20 挑战，赢了就易主。'], ['风化', '7 天没人来，租金减半；15 天没人来，店会被收回。']],
  };
  P.page({
    id: 'play-hub', title: '开始漫游', area: '玩法', route: '/pages/roam/index → 三种玩法入口',
    states: ['normal', 'active', 'no-active', 'loading', 'signed-out'],
    nav: { right: [{ icon: 'medal', label: '排行榜', on: { push: 'leaderboard' } }] },
    sheets: {
      orientPick: () => `<h4>选择定向玩法</h4><div class="pf-pick">
        <div class="opt" data-pf="orient-theme" role="button"><span class="im" style="background-image:url(assets/gameplay/cover-9913601.jpg)"></span><div style="flex:1"><b>主题路线 · 剧情定向</b><span>跟着故事按顺序走站点，到点打卡解锁下一章</span></div>${prism('#111')}</div>
        <div class="opt" data-pf="orient-score" role="button"><span class="im" style="background-image:url(assets/gameplay/cover-9914301.jpg)"></span><div style="flex:1"><b>计分定向 · 检查点</b><span>5 个检查点，60 分钟，越快越高分</span></div>${I('flag', 20)}</div>
        <div class="opt" data-push="topic-list" role="button"><span class="im" style="background-image:url(assets/gameplay/cover-9914001.jpg)"></span><div style="flex:1"><b>换一条主题路线</b><span>浏览全部城市主题</span></div>${I('chev', 16)}</div></div>`,
      pfRules: () => { const g = GAMES.find((x) => x.mode === P.pfRules) || GAMES[0]; return `<h4>${g.title} · 规则</h4><div class="pad">${RULES[g.mode].map(([k, v]) => `<div class="gameplay-kv"><b>${k}</b><span style="text-align:right;max-width:66%">${v}</span></div>`).join('')}<div style="height:20px"></div></div>`; },
    },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后开始漫游，三种玩法共用一本漫游护照' });
      if (state === 'loading') return ui.skeleton('cards');
      const a = state === 'no-active' ? null : (S.active || null);
      const act = a ? `<div class="pf-active${a.paused ? ' paused' : ''}" data-pf="open-active" role="button" aria-label="继续 ${esc(a.title)}"><span class="dot"></span><div style="flex:1;min-width:0"><b>${a.paused ? '已暂停' : '进行中'} · ${esc(MODES[a.mode].name)}</b><span>${esc(a.title)}${a.chapter ? ' · ' + esc(a.chapter) : ''}</span></div><button class="btn small primary" style="width:auto" data-pf="open-active">继续</button></div>` : '';
      const card = (g) => {
        const isAct = a && (a.mode === g.mode || (g.mode === 'orient' && a.mode === 'score'));
        const last = P.play.lastOf(g.mode);
        return `<div class="pf-game" style="--tint:${g.tint}" data-pf="game" data-mode="${g.mode}" role="button" aria-label="${g.title}">
          <span class="art" style="background-image:url(${g.img})"></span>
          <button class="rules" data-pf="rules" data-mode="${g.mode}" aria-label="${g.title}规则">${I('info', 18)}</button>
          <div class="body"><span class="tag"><i></i>${g.tag}</span>
            <h2>${g.title}</h2><div class="en">${g.en}</div><p>${g.line || g.rule}</p>
            <div class="row2"><button class="go${isAct ? ' cont' : ''}" data-pf="game" data-mode="${g.mode}">${isAct ? I('play', 16) + '继续' : '开始'}</button>${last ? `<div class="last"><b>上次 · ${esc(last.title)}</b>${esc(last.line)}</div>` : ''}</div></div></div>`;
      };
      return `<div class="pf-hub">${act}${GAMES.map(card).join('')}
        <div class="pf-roam" data-push="roam-start" role="button" aria-label="城市漫游 · 迷雾"><span class="ic">${I('compass', 22)}</span><div style="flex:1"><b>城市漫游 · 迷雾</b><span>不挑主题，随便走走，走过的街会被点亮</span></div>${I('chev', 14)}</div>
        <div class="pf-quick"><button data-push="roam-history">${I('route', 24)}漫游记录</button><button data-push="roam-passport">${I('ticket', 24)}漫游护照</button><button data-push="theme-picker">${I('map', 24)}全部主题</button></div>
        <div class="sec" style="margin:8px 0 0"><h3>最近</h3><button class="link" data-push="roam-history">全部 ${I('chev', 14)}</button></div>
        <div>${S.history.slice(0, 4).map((h) => `<div class="pf-hist" data-push="play-recap" data-params='${esc(JSON.stringify({ i: S.history.indexOf(h) }))}' role="button">${modeChip(h.mode)}<div style="flex:1;min-width:0"><b>${esc(h.title)}</b><span>${esc(MODES[h.mode].name)} · ${esc(h.when)} · ${h.km} km · ${h.mins} 分钟</span><span style="display:block">${esc(h.line)}</span></div>${I('chev', 14)}</div>`).join('')}</div></div>`;
    },
    bind: (root) => {
      root.addEventListener('click', (e) => {
        const t = e.target.closest('[data-pf]'); if (!t) return;
        const k = t.dataset.pf; e.stopPropagation();
        if (k === 'rules') { P.pfRules = t.dataset.mode; P.openSheet('pfRules'); return; }
        if (k === 'open-active') { P.play.openActive(); return; }
        if (k === 'game') {
          const mode = t.dataset.mode; const a = S.active;
          if (a && (a.mode === mode || (mode === 'orient' && a.mode === 'score'))) { P.play.openActive(); return; }
          if (mode === 'orient') { P.openSheet('orientPick'); return; }
          if (mode === 'explore') { P.play.start('explore', { title: FE.title, page: 'fe-play' }); P.nav.push('fe-play', {}, 'pack'); return; }
          P.play.start('monopoly', { title: '徐汇梧桐区', page: 'monopoly' }); P.nav.push('monopoly');
        }
      });
    },
  });
  document.addEventListener('click', (e) => {
    const t = e.target.closest('.sheet [data-pf]'); if (!t) return;
    if (t.dataset.pf === 'orient-theme') { P.closeOverlays(); P.play.start('orient', { title: '老建筑年份线索', chapter: '第 1 章', page: 'play-session' }); setTimeout(() => P.nav.push('play-session', {}, 'leg'), 200); }
    if (t.dataset.pf === 'orient-score') { P.closeOverlays(); P.play.start('score', { title: '徐汇梧桐区定向', page: 'orienteering' }); setTimeout(() => P.nav.push('orienteering'), 200); }
  });

  /* ---------------- 自由探索 page (mini-program pages/play mode 2: 卡包 → 六宫格) ---------------- */
  const feRing = (n, total) => {
    const r = 33, C = 2 * Math.PI * r, gap = 4, seg = C / total - gap;
    let off = 0; let out = '';
    for (let i = 0; i < total; i++) { out += `<circle cx="39" cy="39" r="${r}" fill="none" stroke="${i < n ? '#B07CFF' : 'rgba(255,255,255,.14)'}" stroke-width="6" stroke-linecap="round" stroke-dasharray="${seg.toFixed(2)} ${(C - seg).toFixed(2)}" stroke-dashoffset="${(-off).toFixed(2)}"/>`; off += seg + gap; }
    return `<svg viewBox="0 0 78 78" aria-hidden="true">${out}</svg>`;
  };
  const feTile = (n) => {
    const done = FE.done.has(n.id);
    return `<div class="fe-tile${done ? ' done' : ''}" data-fe-tile="${n.id}" role="button" aria-label="${esc(n.chap)}，${esc(n.name)}${done ? '，已体验' : ''}">
      <span class="im" style="background-image:url(${n.img})"></span><span class="sh"></span>
      <span class="tags"><span class="chap">${esc(n.chap)}</span>${done ? '' : `<span class="biz"><i class="${n.open[1]}"></i>${esc(n.open[0])}</span>`}${n.crowd && !done ? `<span class="st st-q">${esc(n.crowd)}</span>` : ''}</span>
      <span class="c"><span class="n">${esc(n.name)}</span><span class="p">${esc(n.play)}</span></span>
      ${done ? '<span class="stamp">已体验</span>' : ''}</div>`;
  };
  P.page({
    id: 'fe-play', title: '自由探索', area: '玩法', route: '/pages/play/index (mode=2)', large: false,
    states: ['pack', 'dealt', 'station', 'station-done', 'all-done', 'empty', 'expired', 'loading', 'offline', 'signed-out'],
    refs: { pack: 'B13-play-free', dealt: 'B13-play-free' },
    nav: ({ state }) => ({ title: '', clear: true, right: state === 'pack' ? [] : [{ icon: 'ellipsis', label: '游玩工具', on: { sheet: 'feTools' } }] }),
    sheets: {
      feTools: () => `<h4>游玩工具</h4><div class="group">${[['gift', '我的权益', 'free-explore'], ['qr', '入场码', 'citynode-code'], ['pencil', '旅程手记', 'journey-report'], ['route', '漫游记录', 'roam-history']].map(([ic, t, pu]) => ui.cell({ icon: ic, title: t, on: { push: pu } })).join('')}${ui.cell({ icon: 'info', title: '玩法说明', on: { sheet: 'feRules' } })}</div><div style="height:20px"></div>`,
      feRules: () => `<h4>自由探索 · 怎么玩</h4><div class="pad">${RULES.explore.map(([k, v]) => `<div class="gameplay-kv"><b>${k}</b><span style="text-align:right;max-width:66%">${v}</span></div>`).join('')}<div style="height:20px"></div></div>`,
      feStation: () => {
        const n = FE.nodes.find((x) => x.id === P.feNode) || FE.nodes[0]; const done = FE.done.has(n.id);
        const opts = { photo: [['camera', '拍照证明'], ['image', '从相册选'], ['qr', '扫码到店']], choice: [['check', '选一个答案'], ['qr', '扫码到店'], ['camera', '拍照证明']], answer: [['pencil', '写下答案'], ['qr', '扫码到店'], ['camera', '拍照证明']], qr: [['qr', '扫城瘾码'], ['camera', '拍照证明'], ['pencil', '输入编号']] }[n.kind];
        const dot = n.open[1] === 'closed' ? '#8E8E93' : n.open[1] === 'soon' ? '#FF9F0A' : '#30D158';
        return `<div class="fe-sheet"><div class="cov" style="background-image:url(${n.img})"><span class="tg">${done ? '已体验' : '本站权益'}</span><span class="op"><i style="background:${dot}"></i>${esc(n.open[0])}</span><span class="fade"></span></div>
          <div class="bd"><div class="nm">${esc(n.name)}</div><div class="mt">${esc(n.chap)} · ${esc(n.dist)} · ${esc(n.play)}</div>
          <div class="hook"><small>小瘾说</small>${esc(n.hook)}</div>
          ${done ? `<div class="done-row"><span>这一家你已体验</span><span>+1 枚章</span></div><button class="btn primary" style="margin-top:14px" data-close>看看别的店</button>`
            : `<div class="game"><b>${esc(n.game[0])}</b><span>${esc(n.game[1])}</span></div>
              <div class="opts">${opts.map(([ic, t]) => `<button data-fe-do="${n.id}" data-how="${t}">${I(ic, 22)}${t}</button>`).join('')}</div>
              <div class="note">到店后出示核销码给商家扫 · 也可以直接完成上面的小任务</div>
              <div class="nav" role="button" data-toast="打开地图导航去 ${esc(n.name)}">${I('route', 16)}导航去这里</div>
              <button class="btn secondary" style="margin-top:10px" data-push="citynode-code" data-params='{"poiId":"${n.id}"}'>${I('qr', 18)}出示核销码</button>`}
          </div></div>`;
      },
    },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后拆开主题卡包' });
      if (state === 'loading') return `<div style="height:110px"></div>${ui.skeleton('cards')}`;
      if (state === 'empty') return `<div style="height:110px"></div>${ui.empty({ icon: 'gift', title: '这个主题还没有上架的店', detail: '商家确认后会出现在卡包里', action: { label: '返回', on: { back: '' } } })}`;
      if (state === 'expired') FE.done = new Set(['n1', 'n4']);
      if (state === 'all-done') FE.done = new Set(FE.nodes.map((n) => n.id));
      if (state === 'station-done') FE.done.add('n1');
      const pack = state === 'pack';
      const n = FE.done.size, total = FE.nodes.length;
      return `<div class="fe${pack ? ' pack' : ''}" data-fe>
        <div class="fe-bg"><b style="background-image:url(${FE.cover})"></b><i></i></div>
        <div class="fe-cover" style="background-image:url(${FE.cover})"><i></i></div>
        ${state === 'offline' ? `<div style="margin:0 16px 10px">${ui.offline().replace('显示的是上次缓存的内容', '核销要联网，卡包照常可看')}</div>` : ''}
        ${state === 'expired' ? '<div class="banner" style="margin:0 16px 10px">这包权益已过期 · 只能翻看集章记录</div>' : ''}
        <div class="fe-pass"><div class="fe-claim">${esc(FE.title)}</div><div class="fe-sub">${esc(FE.sub)}</div>
          <div class="fe-prow"><div class="fe-ring" data-fe-ring>${feRing(n, total)}<div class="c"><b data-fe-n>${n}/${total}</b><span>已完成</span></div></div>
          <div class="fe-meta"><span>今晚身份 · <b>城市拾荒者</b></span><span>${total} 章 · ${total} 家商家</span><span>有效期至 1 月 10 日</span></div></div></div>
        <div class="fe-lhd"><b>探索节点</b><button data-sheet="feTools" aria-label="游玩工具">${I('ellipsis', 18)}</button></div>
        <div class="fe-grid" data-fe-grid>${FE.nodes.map(feTile).join('')}</div>
        ${state === 'all-done' ? `<div class="pad" style="margin-top:18px"><button class="btn primary" data-fe-finish>${I('gift', 18)}集满了 · 领主题奖励</button></div>` : ''}
        <div class="fe-dim"></div>
        ${pack ? `<div class="fe-packwrap" data-fe-pack role="button" aria-label="打开卡包"><div class="fe-pack" data-fe-packel><div class="bd"><span class="sheen"></span><div class="pr">${esc(FE.title)}</div><span class="seal b"></span></div><span class="seal t"></span></div><div class="fe-rays" data-fe-rays></div></div>` : ''}
      </div>`;
    },
    bind: (root, ctx) => {
      const st = ctx.state;
      if (['signed-out', 'loading', 'empty'].includes(st)) return;
      P.play.touch('explore', { title: FE.title, page: 'fe-play', progress: FE.done.size / FE.nodes.length, paused: false });
      const fe = root.querySelector('[data-fe]'); const grid = root.querySelector('[data-fe-grid]');
      const deal = (instant) => {
        const tiles = [...grid.querySelectorAll('.fe-tile')];
        const gr = grid.getBoundingClientRect(); const cx = gr.left + gr.width / 2; const cy = gr.top + 120;
        tiles.forEach((t, i) => {
          if (instant) { t.classList.add('dealt'); return; }
          const r = t.getBoundingClientRect(); const z = r.width / (t.offsetWidth || r.width) || 1;
          t.style.setProperty('--tx0', ((cx - (r.left + r.width / 2)) / z) + 'px'); t.style.setProperty('--ty0', ((cy - (r.top + r.height / 2)) / z) + 'px'); t.style.setProperty('--rot', ((i % 2 ? 1 : -1) * (6 + i * 2)) + 'deg');
          setTimeout(() => t.classList.add('dealt'), 90 + i * 85);
        });
      };
      if (st !== 'pack') requestAnimationFrame(() => deal(true));
      const pack = root.querySelector('[data-fe-pack]');
      if (pack) {
        let busy = false;
        pack.addEventListener('click', (e) => {
          e.stopPropagation(); if (busy) return; busy = true; const el = root.querySelector('[data-fe-packel]');
          el.classList.add('shake');
          setTimeout(() => { el.classList.remove('shake'); el.classList.add('tear'); }, 380);
          setTimeout(() => {
            const rays = root.querySelector('[data-fe-rays]');
            rays.innerHTML = Array.from({ length: 14 }, (_, i) => `<i style="transform:rotate(${(i * 360 / 14).toFixed(1)}deg);animation-delay:${(i % 3) * 30}ms"></i>`).join('');
            el.classList.add('burst');
          }, 820);
          setTimeout(() => { pack.remove(); fe.classList.remove('pack'); requestAnimationFrame(() => deal(false)); }, 1250);
        });
      }
      const ring = () => { const n = FE.done.size, total = FE.nodes.length; const r = root.querySelector('[data-fe-ring]'); if (!r) return; r.querySelector('svg').outerHTML = feRing(n, total); root.querySelector('[data-fe-n]').textContent = `${n}/${total}`; if (S.active) S.active.progress = n / total; };
      grid.addEventListener('click', (e) => { const t = e.target.closest('[data-fe-tile]'); if (!t) return; e.stopPropagation(); P.feNode = t.dataset.feTile; const nd = FE.nodes.find((x) => x.id === P.feNode); if (P.feHero) P.feHero(t, nd, { done: FE.done.has(nd.id) }); else P.openSheet('feStation', false, false, true); });
      if (st === 'station' || st === 'station-done') { P.feNode = 'n1'; setTimeout(() => { if (!root.isConnected) return; const t = grid.querySelector('[data-fe-tile="n1"]'); const nd = FE.nodes.find((x) => x.id === 'n1'); if (P.feHero && t) P.feHero(t, nd, { done: FE.done.has('n1') }); else P.openSheet('feStation', false, false, true); }, 650); }
      const fin = root.querySelector('[data-fe-finish]');
      if (fin) fin.addEventListener('click', () => { P.play.finish({ km: 2.6, line: `${FE.nodes.length} 家全部体验 · 集满 ${FE.nodes.length} 枚印章`, stamps: FE.nodes.length }); P.nav.push('play-recap', {}, 'explore'); });
      // a station task is finished from its sheet (outside this screen's DOM)
      const onDo = (e) => {
        const b = e.target.closest('[data-fe-do]'); if (!b || !root.isConnected) return;
        const id = b.dataset.feDo; const how = b.dataset.how;
        b.classList.add('busy');
        P.toast(/扫/.test(how) ? '已扫码 · 确认到店' : /拍照|相册/.test(how) ? '照片已上传 · 店家确认中' : '答案已提交');
        setTimeout(() => {
          P.closeOverlays(); FE.done.add(id);
          const tile = grid.querySelector(`[data-fe-tile="${id}"]`); const node = FE.nodes.find((x) => x.id === id);
          if (tile) { tile.classList.add('flip'); setTimeout(() => { tile.outerHTML = feTile(node); const nt = grid.querySelector(`[data-fe-tile="${id}"]`); if (nt) nt.classList.add('dealt', 'just'); }, 300); }
          ring(); if (P.seal) P.seal({ glyph: node.name.slice(0, 2), title: `${node.name} · 已体验`, sub: `${FE.done.size}/${FE.nodes.length} 枚印章`, label: '自由探索' }); else P.toast(`${node.name} 已体验 · 盖了一枚章`);
          if (FE.done.size === FE.nodes.length) setTimeout(() => { if (root.isConnected) P.nav.setState('all-done'); }, 1200);
        }, 900);
      };
      document.addEventListener('click', onDo);
      const watch = setInterval(() => { if (!root.isConnected) { document.removeEventListener('click', onDo); clearInterval(watch); } }, 2000);
    },
  });

  /* ---------------- recap (shared by every mode) ---------------- */
  function recapHtml(rec) {
    const m = MODES[rec.mode] || MODES.orient;
    const cover = { explore: FE.cover, monopoly: 'assets/gameplay/cover-9914601.jpg', orient: 'assets/gameplay/cover-9913601.jpg', score: 'assets/gameplay/cover-9914301.jpg', roam: 'assets/gameplay/map-9914601-light.jpg' }[rec.mode] || FE.cover;
    const stampsN = rec.stamps || 4;
    const big = rec.mode === 'explore' ? [[`${stampsN}`, '枚印章'], [`${stampsN}/${FE.nodes.length}`, '家已体验'], [`${(+rec.km || 0).toFixed(1)}`, '公里']]
      : rec.mode === 'monopoly' ? [['+64', '城币'], ['+3', '声望'], ['1', '新占店铺']]
        : rec.mode === 'score' ? [['120', '总分'], ['5/5', '检查点'], ['第 2', '全场']] : [['6/6', '站点'], ['3', '章节'], ['1', '新邮票']];
    const stamps = rec.mode === 'explore' ? `<div class="pf-stamps">${FE.nodes.map((n, i) => `<span class="${i < stampsN ? 'on' : ''}">${esc(n.name.slice(0, 4))}</span>`).join('')}</div>` : '';
    return `<div class="pf-recap"><div class="cover" style="background-image:url(${cover})"></div>
      <div class="gameplay-k" style="margin-top:16px;color:${m.tint}">${m.name}</div><div style="font:800 24px var(--sysd);margin:2px 0">${esc(rec.title)}</div><div class="muted small">${esc(rec.when || '刚刚')} · ${(+rec.km || 0).toFixed(1)} km · ${rec.mins || 0} 分钟</div>
      <div class="big">${big.map(([v, k]) => `<div><b>${v}</b><span>${k}</span></div>`).join('')}</div>${stamps}
      <div class="muted small" style="line-height:1.6">${esc(rec.line || '')}</div>
      <div class="cta" style="padding-inline:0"><button class="btn secondary" data-push="roam-history">漫游记录</button><button class="btn primary" data-push="play-hub">再玩一局</button></div></div>`;
  }
  P.page({
    id: 'play-recap', title: '本局回顾', area: '玩法', route: null, large: false,
    states: ['normal', 'explore', 'orient', 'score', 'monopoly'],
    render: ({ state, params }) => {
      const pick = state !== 'normal' ? (S.last && S.last.mode === state ? S.last : S.history.find((h) => h.mode === state)) : null;
      const rec = pick || S.history[(params && params.i) || 0] || S.last;
      return recapHtml(rec);
    },
  });

  /* ---------------- wire the existing games into the shared session ---------------- */
  const wrap = (id, fn) => { const d = P.pages[id]; if (!d) return; const orig = d.bind; d.bind = function (root, ctx) { if (orig) orig(root, ctx); try { fn(root, ctx); } catch (e) { console.error(e); } }; };
  const boot = () => {
    wrap('monopoly', (root, ctx) => { if (['loading', 'empty'].includes(ctx.state)) return; P.play.touch('monopoly', { title: '徐汇梧桐区', page: 'monopoly', paused: false }); });
    wrap('orienteering', (root, ctx) => {
      if (ctx.state === 'running' || ctx.state === 'checkpoint') P.play.touch('score', { title: '徐汇梧桐区定向', page: 'orienteering', paused: false });
      if (ctx.state === 'paused' && S.active && S.active.mode === 'score') P.play.pause();
      if (ctx.state === 'done' && S.active && S.active.mode === 'score') P.play.finish({ km: 2.6, line: '5/5 检查点 · 用时计分' });
    });
    wrap('play-session', (root, ctx) => {
      if (['leg', 'gate', 'hold', 'story', 'journal', 'flight', 'intro'].includes(ctx.state)) P.play.touch('orient', { page: 'play-session', paused: false, title: (S.active && S.active.mode === 'orient' && S.active.title) || '外滩夜行计划' });
      if (ctx.state === 'success' && S.active && S.active.mode === 'orient') P.play.finish({ km: 3.2, line: '6/6 站 · 第 3 章 · 通关' });
    });
  };
  const start0 = P.start;
  P.start = function () { boot(); return start0.apply(this, arguments); };
})(window.Proto);
