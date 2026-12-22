/* studio · player-facing play flow for a published 工作室 story (wave-1224 lane H10, owner review — no native UI yet).
   Flow: catalog → story detail → one-tap start (or light trial: guest, no persistent rewards) → two-seat crew →
   opening hook → stations (arrive with distance / accuracy / radius, or the archive alternative · kit · private seat
   clue · server-judged answer · branch choice whose consequence shows later) → offline / kill resume (server state
   first, then confirm or retry the pending answer — never auto-replayed, the timer does not continue) → ending +
   completion cards + optional personal credential + single-run recap.
   Behaviour basis (functions / states only, no content): App/Studio*.swift on feature/questify-city-play-1220 —
   StudioDirectoryBrowser (catalog cards, version lock, launch), StudioCrewRoute/View (create / join code, seats A/B,
   2 h expiry), StudioRemotePreviewChannel/API (revision-checked answers judged by the server, partners clue, fork,
   site visit + archive alternative, signals), StudioChannelRecovery (pending answer: confirmed / restored / changed),
   StudioCompletionCards + StudioPersonalMemory (opt-in credential, read-back verified, 24 h share link).
   All story content below is invented sample text. Reuses the gameplay lane's parts unchanged: the arrive map
   (.op-map / .op-ring / .op-me / .op-pill / .op-card / .op-row / .op-tag), kit markup (.gameplay-kit / -kitk /
   -opt / -input / -verdict / GP.pill), direction-A tokens + seal kit (P.r4.seal / sealRow / stats / list / moment /
   stampIn), P.haptic cues. No network, system fonts. */
(function (P) {
  'use strict';
  const ui = P.ui; const esc = P.esc; const I = P.icon;
  const GP = P.gp || {}; const R4 = P.r4 || {};
  const A = ui.attrs;
  /* haptics: noted on the island cue (P.haptic); only after a real tap so deep-linked review states stay console-clean */
  const hap = (k) => { const ua = navigator.userActivation; if (P.haptic && (!ua || ua.hasBeenActive)) P.haptic(k); };
  const seal = (g, o) => (R4.seal ? R4.seal(g, o) : `<b>${esc(g)}</b>`);
  const pill = (t, c) => (GP.pill ? GP.pill(t, c) : `<span>${t}</span>`);

  /* ---------------- sample content (invented) ---------------- */
  const MAP = 'assets/gameplay/map-9914601-dark.jpg';
  const STORY = {
    id: 'sp1', title: '钟楼停摆的那一晚', author: '工作室 · 小河', city: '示例城 · 河滨区', cover: 'assets/fe-night.jpg', version: 3,
    mins: 50, km: 1.4, stops: 4, seats: 2, playing: 6,
    blurb: '钟楼的指针停在了九点十七分。书亭里有一张字条：要两个人一起沿河走完四站，钟才会再走。',
    hook: '字条只写了一半，另一半在你搭档手里。先去书亭，看看是谁留下的。',
  };
  const CATALOG = [
    STORY,
    { id: 'sp2', title: '雨棚下的第七把伞', author: '工作室 · 青檐', city: '示例城 · 老街', cover: 'assets/gameplay/cover-9914301.jpg', version: 1, mins: 40, km: 1.1, stops: 4, seats: 2, playing: 2 },
    { id: 'sp3', title: '邮筒不收的信', author: '工作室 · 纸鸢', city: '示例城 · 北岸', cover: 'assets/gameplay/cover-9914501.jpg', version: 2, mins: 65, km: 2.0, stops: 5, seats: 2, playing: 0 },
    { id: 'sp4', title: '桥洞里的回声', author: '工作室 · 小河', city: '示例城 · 河滨区', cover: 'assets/gameplay/cover-9913601.jpg', version: 5, mins: 30, km: 0.9, stops: 3, seats: 2, playing: 11 },
  ];
  const STOPS = [
    { n: 1, g: '书', name: '旧书亭', addr: '河滨路 12 号旁', kind: 'type', note: '起点站 · 开局就在范围内' },
    { n: 2, g: '桥', name: '石桥', addr: '石桥东头', kind: 'seat', note: '两人各看一半线索' },
    { n: 3, g: '钟', name: '钟楼广场', addr: '广场北侧台阶', kind: 'branch', note: '选择会改变终点' },
    { n: 4, g: '堤', name: '河堤长椅', addr: '第三张长椅', kind: 'qa', note: '终点' },
  ];
  const BRANCH = [{ k: 'lamp', t: '把字条交给守钟人', later: '守钟人认出了字条，替你们点亮了河堤的路灯。' }, { k: 'keep', t: '把字条留在自己身上', later: '没人帮你们点灯，河堤一片漆黑，只能借手电看长椅上的刻痕。' }];

  /* ---------------- run state (one prototype session) ---------------- */
  const RUN = (P.studioPlay = P.studioPlay || { at: 0, done: 0, branch: null, trial: false, seat: 'A', partner: true, tries: 0, draft: '', elapsed: 8 * 60 + 12, taps: 0, t0: 0, counting: false });
  const startCount = () => { RUN.taps = 0; RUN.t0 = Date.now(); RUN.counting = true; };
  const mm = (s) => String(Math.floor(s / 60)).padStart(2, '0') + ':' + String(s % 60).padStart(2, '0');
  const stop = () => STOPS[Math.min(RUN.at, STOPS.length - 1)];

  /* ---------------- CSS (own layout only; reused parts keep their own styles) ---------------- */
  const css = `
.spl{min-height:100%;padding-bottom:140px}
.spl-in{animation:splIn .55s var(--spring,cubic-bezier(.2,1.25,.3,1)) both}
.spl-in2{animation:splIn .55s .06s var(--spring,cubic-bezier(.2,1.25,.3,1)) both}
.spl-in3{animation:splIn .55s .12s var(--spring,cubic-bezier(.2,1.25,.3,1)) both}
@keyframes splIn{from{opacity:0;transform:translateY(14px) scale(.98)}to{opacity:1;transform:none}}
.reduce-motion .spl-in,.reduce-motion .spl-in2,.reduce-motion .spl-in3{animation:none}
@media (prefers-reduced-motion:reduce){.spl-in,.spl-in2,.spl-in3{animation:none}}
.spl-hero{position:relative;margin:0 20px;border-radius:26px;overflow:hidden;aspect-ratio:4/5;background:#231D17 center/cover;display:flex;flex-direction:column;justify-content:flex-end;padding:20px;cursor:pointer}
.spl-hero::before{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(21,17,13,0) 35%,rgba(21,17,13,.92))}
.spl-hero>*{position:relative}
.spl-hero h2{font:900 30px/1.15 var(--sysd);margin:6px 0 6px;color:#F2EBDF}
.spl-hero p{margin:0;color:#D8CDBE;font-size:15px;line-height:1.5}
.spl-kick{font:600 12px var(--sys);letter-spacing:.04em;color:var(--r4-accent,#FF6F61)}
.spl-meta{display:flex;flex-wrap:wrap;gap:6px;margin-top:12px}
.spl-chip{display:inline-flex;align-items:center;gap:5px;height:26px;padding:0 10px;border-radius:13px;background:rgba(242,235,223,.12);font:600 12px var(--sys);color:var(--r4-ink,#F2EBDF)}
.spl-chip.live i{width:7px;height:7px;border-radius:50%;background:#5FC2A4}
.spl-row{display:flex;gap:14px;align-items:center;padding:12px 20px;cursor:pointer;border:0;background:none;color:inherit;width:100%;text-align:left;font:inherit}
.spl-row .th{width:84px;height:84px;border-radius:18px;background:#231D17 center/cover;flex:none}
.spl-row b{display:block;font:600 17px/1.3 var(--sys)}
.spl-row span{display:block;color:var(--r4-ink2,#B3A797);font-size:13px;margin-top:3px}
.spl-cover{position:relative;height:360px;background:#231D17 center/cover}
.spl-cover::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(21,17,13,.3),rgba(21,17,13,0) 30%,rgba(21,17,13,.4) 60%,var(--r4-paper,#15110D))}
.spl-cover .tx{position:absolute;left:20px;right:20px;bottom:10px;z-index:1}
.spl-cover h1{font:900 32px/1.15 var(--sysd);margin:6px 0 0;color:#F2EBDF}
.spl-p{margin:0;color:var(--r4-ink2,#B3A797);font-size:15px;line-height:1.6}
.spl-card{margin:0 20px;padding:18px;border-radius:22px;background:var(--r4-card,#231D17)}
.spl-card h4{margin:0 0 6px;font:700 17px var(--sys)}
.spl-gap{display:flex;flex-direction:column;gap:14px}
.spl-bar{position:sticky;bottom:0;margin-top:20px;padding:12px 20px 30px;display:flex;flex-direction:column;gap:10px;z-index:5;background:linear-gradient(rgba(21,17,13,0),var(--r4-paper,#15110D) 22%)}
.spl-bar.static{position:static;background:none}
.spl-bar .btn[disabled]{opacity:1!important;background:var(--r4-raised,#2E261F);color:var(--r4-ink3,#958979)}
.spl-hintb{flex:0 0 auto!important;width:auto!important;padding:0 18px!important}
.spl-bar .btn{height:52px}
.spl-fine{font-size:12px;color:var(--r4-ink3,#958979);text-align:center;line-height:1.5}
.spl-seats{display:grid;grid-template-columns:1fr 1fr;gap:12px;margin:0 20px}
.spl-seat{border-radius:22px;background:var(--r4-card,#231D17);padding:16px;display:flex;flex-direction:column;align-items:flex-start;gap:8px;min-height:150px;border:1.5px solid transparent;cursor:pointer;color:inherit;font:inherit;text-align:left}
.spl-seat.me{border-color:var(--r4-accent,#FF6F61)}
.spl-seat.empty{border:1.5px dashed rgba(242,235,223,.22);background:transparent}
.spl-seat .av{width:44px;height:44px;border-radius:50%;background:#3D342B center/cover;display:grid;place-items:center;font:700 16px var(--sys)}
.spl-seat b{font:700 17px var(--sys)}
.spl-seat small{color:var(--r4-ink2,#B3A797);font-size:13px}
.spl-dot{display:inline-flex;align-items:center;gap:6px;font:600 12px var(--sys)}
.spl-dot i{width:8px;height:8px;border-radius:50%;background:var(--c,#5FC2A4)}
.spl-code{display:flex;gap:6px;justify-content:center;margin:6px 0}
.spl-code span{width:26px;height:38px;border-radius:8px;background:rgba(242,235,223,.08);display:grid;place-items:center;font:700 19px var(--mono,monospace)}
.spl-code.hid span{color:transparent;background:repeating-linear-gradient(45deg,rgba(242,235,223,.08) 0 4px,rgba(242,235,223,.03) 4px 8px)}
.spl-codein{width:100%;height:56px;border-radius:16px;border:1.5px solid rgba(242,235,223,.16);background:rgba(242,235,223,.06);color:inherit;font:700 22px var(--mono,monospace);letter-spacing:.2em;text-align:center;text-transform:uppercase;outline:none}
.spl-codein.err{border-color:#FF6961}
/* run (full-screen game) */
.spl-run{position:relative;min-height:100%;background:var(--r4-paper,#15110D);padding-bottom:150px}
.spl-hud{position:sticky;top:0;z-index:8;padding:54px 14px 10px;display:flex;align-items:center;gap:10px;background:linear-gradient(rgba(21,17,13,.92),rgba(21,17,13,.6) 70%,rgba(21,17,13,0))}
.spl-hud .glass-btn{flex:none}
.spl-hud .mid{flex:1;min-width:0;display:flex;flex-direction:column;align-items:center;gap:4px}
.spl-hud .mid b{font:600 13px var(--sys);color:var(--r4-ink2,#B3A797);font-variant-numeric:tabular-nums}
.spl-prog{display:flex;gap:5px}
.spl-prog .r4-seal{transition:transform .5s var(--spring)}
.spl-mate{display:inline-flex;align-items:center;gap:6px;height:36px;padding:0 12px;border-radius:18px;background:rgba(48,40,32,.62);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid rgba(255,240,222,.16);font:600 13px var(--sys);color:var(--r4-ink,#F2EBDF);cursor:pointer;flex:none}
.spl-mate i{width:8px;height:8px;border-radius:50%;background:var(--c,#5FC2A4)}
.spl-banner{margin:0 14px 10px;padding:11px 14px;border-radius:16px;display:flex;gap:10px;align-items:center;font:600 13px/1.4 var(--sys);background:rgba(242,235,223,.08)}
.spl-banner.err{background:rgba(255,105,97,.14);color:#FF9A92}
.spl-banner.warn{background:rgba(217,181,74,.16);color:#E6C866}
.spl-banner.ok{background:rgba(95,194,164,.16);color:#7FD6BB}
.spl-banner button{margin-left:auto;flex:none;border:0;height:30px;padding:0 12px;border-radius:15px;background:rgba(242,235,223,.14);color:inherit;font:600 13px var(--sys);cursor:pointer}
.spl-stage{padding:0 16px;display:flex;flex-direction:column;gap:14px}
.spl-hook{position:absolute;inset:0;background:#000 center/cover;display:flex;flex-direction:column;justify-content:flex-end;padding:0 24px 120px}
.spl-hook::before{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.2),rgba(21,17,13,.55) 45%,#15110D 92%)}
.spl-hook>*{position:relative}
.spl-hook h1{font:900 34px/1.15 var(--sysd);margin:10px 0 14px;color:#F2EBDF}
.spl-hook p{font-size:17px;line-height:1.7;color:#E7DDCD;margin:0 0 10px}
.spl-hook .btn{margin-top:18px;height:54px}
.spl-kitcard{background:var(--r4-card,#231D17);border-radius:24px;padding:18px}
.spl-sim{display:flex;gap:6px;flex-wrap:wrap;align-items:center;margin-top:10px;padding-top:10px;border-top:1px dashed rgba(242,235,223,.16)}
.spl-sim small{color:var(--r4-ink3,#958979);font-size:11px;width:100%}
.spl-sim button{height:28px;padding:0 10px;border-radius:14px;border:1px dashed rgba(242,235,223,.3);background:none;color:var(--r4-ink2,#B3A797);font:600 12px var(--sys);cursor:pointer}
.spl-clue{position:relative;border-radius:22px;padding:18px;background:linear-gradient(135deg,#2E261F,#231D17);border:1px solid rgba(255,111,97,.35);user-select:none;-webkit-user-select:none;cursor:pointer;touch-action:none}
.spl-clue .veil{position:absolute;inset:0;border-radius:22px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;background:rgba(35,29,23,.96);transition:opacity .35s var(--spring);font:600 14px var(--sys);color:var(--r4-ink2,#B3A797)}
.spl-clue.peek .veil{opacity:0}
.spl-clue p{margin:6px 0 0;font-size:16px;line-height:1.6}
.spl-sig{display:grid;grid-template-columns:repeat(4,1fr);gap:8px}
.spl-sig button{height:60px;border-radius:16px;border:0;background:rgba(242,235,223,.08);color:inherit;font:600 12px var(--sys);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;cursor:pointer;transition:transform .3s var(--spring)}
.spl-sig button:active{transform:scale(.96)}
.spl-sig button.on{background:rgba(95,194,164,.2);color:#7FD6BB}
.spl-fork{display:grid;gap:10px}
.spl-fork button{min-height:76px;border-radius:20px;border:1.5px solid rgba(242,235,223,.14);background:rgba(242,235,223,.05);color:inherit;font:600 16px/1.4 var(--sys);text-align:left;padding:14px 16px;cursor:pointer;transition:transform .35s var(--spring),border-color .2s}
.spl-fork button small{display:block;font-weight:400;font-size:13px;color:var(--r4-ink3,#958979);margin-top:4px}
.spl-fork button.sel{border-color:var(--r4-accent,#FF6F61);background:rgba(255,111,97,.1);transform:scale(1.01)}
.spl-echo{border-left:3px solid var(--r4-accent,#FF6F61);padding:10px 14px;border-radius:4px 16px 16px 4px;background:rgba(255,111,97,.08);font-size:14px;line-height:1.6}
.spl-steps{display:flex;flex-direction:column;gap:2px}
.spl-step{display:flex;gap:12px;align-items:flex-start;padding:10px 0}
.spl-step i{width:24px;height:24px;border-radius:12px;flex:none;display:grid;place-items:center;font:700 12px var(--sys);font-style:normal;background:rgba(242,235,223,.1)}
.spl-step i.y{background:rgba(95,194,164,.22);color:#7FD6BB}.spl-step i.w{background:rgba(217,181,74,.22);color:#E6C866}
.spl-step i.spin{border:2px solid rgba(242,235,223,.2);border-top-color:#F2EBDF;background:none;animation:splSpin .8s linear infinite}
@keyframes splSpin{to{transform:rotate(360deg)}}
.spl-step b{display:block;font:600 15px var(--sys)}.spl-step span{display:block;font-size:13px;color:var(--r4-ink2,#B3A797);margin-top:2px}
.spl-big{display:flex;flex-direction:column;align-items:center;text-align:center;gap:10px;padding:26px 10px 6px}
.spl-big .ring{width:64px;height:64px;border-radius:50%;display:grid;place-items:center;border:3px solid rgba(242,235,223,.18);border-top-color:#F2EBDF;animation:splSpin .9s linear infinite}
.spl-big h3{margin:0;font:700 20px var(--sysd)}
.spl-cards{display:flex;gap:12px;overflow-x:auto;padding:4px 20px 8px;scroll-snap-type:x mandatory;scrollbar-width:none}
.spl-cards::-webkit-scrollbar{display:none}
.spl-cc{flex:0 0 78%;scroll-snap-align:center;border-radius:24px;padding:20px;min-height:200px;display:flex;flex-direction:column;gap:8px;background:linear-gradient(150deg,#3D2A22,#231D17 60%);border:1px solid rgba(242,235,223,.1);cursor:pointer}
.spl-cc:nth-child(2){background:linear-gradient(150deg,#1F3A33,#231D17 60%)}
.spl-cc:nth-child(3){background:linear-gradient(150deg,#3A3420,#231D17 60%)}
.spl-cc b{font:900 22px/1.2 var(--sysd)}
.spl-cc span{color:var(--r4-ink2,#B3A797);font-size:13px;line-height:1.5}
.spl-cc .ft{margin-top:auto;display:flex;justify-content:space-between;align-items:flex-end}
.spl-tl{margin:0 20px;display:flex;flex-direction:column}
.spl-tl .it{display:flex;gap:12px;padding:10px 0;position:relative}
.spl-tl .it:not(:last-child)::after{content:"";position:absolute;left:17px;top:48px;bottom:-6px;width:2px;background:rgba(242,235,223,.12)}
.spl-tl b{display:block;font:600 15px var(--sys)}.spl-tl span{display:block;font-size:13px;color:var(--r4-ink2,#B3A797);margin-top:2px}
.spl-tap{align-self:center;margin:6px auto 0;padding:6px 12px;border-radius:12px;border:1px dashed rgba(242,235,223,.35);background:rgba(21,17,13,.85);font:600 12px var(--sys);color:#E6C866;white-space:nowrap;pointer-events:none}
.op-map.spl-map{margin:0 -16px;height:280px}
`;
  if (!document.getElementById('studio-play-css')) { const st = document.createElement('style'); st.id = 'studio-play-css'; st.textContent = css; document.head.appendChild(st); }

  /* direction-A dark tokens on our screens + overlays (same classes the gameplay lane's R4 layer uses) */
  const MINE = /^studio-play-/;
  function mark() {
    const phone = document.getElementById('phone'); const stack = document.getElementById('stack'); if (!phone || !stack) return;
    const scr = [...stack.children].filter((s) => s.classList.contains('screen'));
    scr.forEach((s) => { if (MINE.test(s.dataset.page || '') && !s.classList.contains('r4s')) s.classList.add('r4m', 'r4s', 'r4-h'); });
    const live = scr.filter((s) => !s.classList.contains('leave') && !s.classList.contains('out'));
    const top = live[live.length - 1];
    if (top && MINE.test(top.dataset.page || '') && !phone.classList.contains('r4')) phone.classList.add('r4');
  }
  function boot() {
    const stack = document.getElementById('stack'); if (!stack) return;
    new MutationObserver(mark).observe(stack, { childList: true });
    new MutationObserver(mark).observe(stack, { attributes: true, attributeFilter: ['class'], subtree: true });
    mark();
    /* tap counter for the first-time path (catalog → first playable station) */
    document.getElementById('phone').addEventListener('click', (e) => {
      const cs = e.target.closest('.screen[data-page="studio-play-catalog"] [data-push]');
      if (cs && !RUN.counting) { startCount(); RUN.at = 0; RUN.draft = ''; RUN.trial = false; }
      if (!RUN.counting) return;
      const el = e.target.closest('button,[data-push],[data-state],[role=button],.spl-hero,.spl-row'); if (!el) return;
      const scr = e.target.closest('.screen'); const sh = e.target.closest('#sheet,#dialog,#asheet');
      if ((scr && MINE.test(scr.dataset.page || '')) || sh) RUN.taps++;
    }, true);
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot); else setTimeout(boot, 0);

  if (P.parents) Object.assign(P.parents, { 'studio-play-catalog': 'home', 'studio-play-detail': 'studio-play-catalog', 'studio-play-crew': 'studio-play-detail', 'studio-play-run': 'studio-play-crew', 'studio-play-end': 'studio-play-run' });

  const coverStyle = (src) => `background-image:url(${src})`;
  const chip = (t, cls) => `<span class="spl-chip ${cls || ''}">${cls === 'live' ? '<i></i>' : ''}${esc(t)}</span>`;

  /* =============== 1 · catalog =============== */
  P.page({
    id: 'studio-play-catalog', title: '工作室故事', area: '故事工作室 · 玩家', route: null,
    states: ['normal', 'loading', 'empty', 'offline', 'error', 'catalog-mismatch', 'more'],
    nav: { title: '工作室故事', right: [{ icon: 'search', label: '搜索', on: { sheet: 'spSearch' } }, { icon: 'filter', label: '城市', on: { sheet: 'spRegion' } }] },
    sheets: {
      spSearch: () => `<h4>搜索故事</h4><div class="pad gap12"><input class="gameplay-input" placeholder="故事名、工作室、街区" aria-label="搜索故事"><div class="spl-meta">${['两人同玩', '1 小时内', '有室内查档', '新上架'].map((t) => `<button class="spl-chip" data-toggle>${t}</button>`).join('')}</div><button class="btn primary" data-close data-toast="已按条件筛选">查看结果</button></div>`,
      spRegion: () => `<h4>城市</h4><div class="pad">${ui.group([{ title: '示例城', value: '当前', on: { close: '' } }, { title: '全国', sub: '所有城市开放的作品', on: { toast: '已切换为全国' } }], null, '作品按开放城市显示；只显示你的队伍能开局的作品。')}</div>`,
    },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="spl">${ui.skeleton('cards')}</div>`;
      if (state === 'empty') return `<div class="spl">${ui.empty({ icon: 'book', title: '这座城市还没有开放的故事', detail: '换个城市，或看看全国开放的作品', action: { label: '查看全国作品', on: { state: 'normal' } } })}</div>`;
      if (state === 'error') return `<div class="spl">${ui.error({ title: '故事目录没加载出来', detail: '已显示的内容都还在，重试不会重复开局' })}</div>`;
      if (state === 'catalog-mismatch') return `<div class="spl">${ui.empty({ icon: 'refresh', title: '目录和当前版本对不上', detail: '服务器上的玩法比这个版本的 App 新。刷新目录；仍不行就更新 App。', action: { label: '刷新目录', on: { busy: '', 'busy-then': { state: 'normal' } } } })}</div>`;
      const feat = CATALOG[0];
      const rows = CATALOG.slice(1).concat(state === 'more' ? [{ id: 'sp5', title: '最后一班渡轮', author: '工作室 · 北岸', city: '示例城 · 渡口', cover: 'assets/gameplay/cover-9915101.jpg', version: 1, mins: 45, km: 1.2, stops: 4, playing: 0 }] : []);
      return `<div class="spl">
        ${state === 'offline' ? `<div class="pad" style="margin-bottom:12px">${ui.offline()}</div>` : ''}
        <div class="pad" style="margin:4px 0 14px">${ui.seg(['附近', '最新', '两人同玩'], 0)}</div>
        <div class="spl-hero spl-in" style="${coverStyle(feat.cover)}" role="button" tabindex="0" aria-label="${esc(feat.title)}，查看详情"${A({ push: 'studio-play-detail', params: { id: feat.id } })}>
          <span class="spl-kick">本周推荐 · ${esc(feat.author)}</span><h2>${esc(feat.title)}</h2><p>${esc(feat.blurb)}</p>
          <div class="spl-meta">${chip(feat.mins + ' 分钟')}${chip(feat.km + ' 公里')}${chip(feat.stops + ' 站')}${chip('两人座')}${chip(feat.playing + ' 组在玩', 'live')}</div>
        </div>
        ${R4.sec ? R4.sec('附近开放', { t: '全部', on: { state: 'more' } }) : '<h3 class="sec">附近开放</h3>'}
        <div class="spl-in2">${rows.map((c) => `<button class="spl-row"${A({ push: 'studio-play-detail', params: { id: c.id } })}><span class="th" style="${coverStyle(c.cover)}"></span><span style="flex:1;min-width:0"><b>${esc(c.title)}</b><span>${esc(c.author)} · ${esc(c.city)}</span><span>${c.mins} 分钟 · ${c.stops} 站 · 两人座 · 免费</span></span>${I('chev', 14)}</button>`).join('')}</div>
        ${state === 'more' ? '<p class="spl-fine" style="margin-top:12px">已经到底了</p>' : `<div class="pad" style="margin-top:14px"><button class="btn secondary" data-state="more">继续查看</button></div>`}
      </div>`;
    },
  });

  /* =============== 2 · story detail =============== */
  P.page({
    id: 'studio-play-detail', title: '故事详情', area: '故事工作室 · 玩家', route: null,
    states: ['normal', 'loading', 'guest', 'in-progress', 'version-new', 'unavailable', 'launch-failed', 'offline'],
    nav: { title: '', clear: true, right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '举报这个作品', sheet: 'spReport' }, { t: '查看版本说明', sheet: 'spVersion' }] } } }] },
    sheets: {
      spReport: () => `<h4>举报作品</h4><div class="pad">${ui.group([{ title: '站点不安全', on: { toast: '已提交，处理结果会通知你' } }, { title: '内容不适宜', on: { toast: '已提交，处理结果会通知你' } }, { title: '侵犯隐私', on: { toast: '已提交，处理结果会通知你' } }, { title: '侵权', on: { toast: '已提交，处理结果会通知你' } }, { title: '玩不下去（站点失效等）', on: { toast: '已提交，处理结果会通知你' } }], null, '重复提交不会重复计数。')}</div>`,
      spVersion: () => `<h4>版本 ${STORY.version}</h4><div class="pad gap12"><p class="spl-p">开局后你们这一队锁定在这个版本，直到打完。作者中途发布新版本，不会改动你们正在玩的这一局。</p><button class="btn secondary" data-close>知道了</button></div>`,
      spTrial: () => `<h4>试玩第一站</h4><div class="pad gap12"><p class="spl-p">一个人、不用组队，直接玩起点站。</p>${R4.list ? R4.list([{ t: '不保存奖励', s: '试玩不发完成卡片和凭证', ic: 'info' }, { t: '不占用队伍', s: '正式开局时从头开始', ic: 'people' }, { t: '位置只在这一站用', s: '离开就停止', ic: 'pin' }]) : ''}<button class="btn primary"${A({ push: 'studio-play-run', params: { trial: 1 }, pstate: 'hook' })}>开始试玩</button><button class="btn secondary" data-close>取消</button></div>`,
    },
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'unavailable') return `<div class="spl" style="padding-top:110px">${ui.empty({ icon: 'lock', title: '这个故事暂时不开放', detail: '作者下架了，或你所在的城市不在开放范围。已经开局的队伍可以继续打完。', action: { label: '看看别的故事', on: { back: '' } } })}</div>`;
      const guest = state === 'guest';
      const top = `<div class="spl-cover" style="${coverStyle(STORY.cover)}"><div class="tx spl-in"><span class="spl-kick">${esc(STORY.author)} · 版本 ${STORY.version}</span><h1>${esc(STORY.title)}</h1></div></div>`;
      const banner = {
        offline: `<div class="pad">${ui.offline()}</div>`,
        'version-new': `<div class="spl-banner warn" style="margin:0 20px">${I('info', 16)}作者刚发布了版本 ${STORY.version}。你上次看的是版本 ${STORY.version - 1}，开局会用新版本。</div>`,
        'launch-failed': `<div class="spl-banner err" style="margin:0 20px">${I('warn', 16)}没能核对这个作品的发布签名，开局请求没有发出。<button data-busy data-busy-then='{"state":"normal"}'>重新核对</button></div>`,
        'in-progress': `<div class="spl-banner ok" style="margin:0 20px">${I('play', 16)}你们这一队打到第 2 站 · 还剩 1 小时 20 分<button${A({ push: 'studio-play-run', pstate: 'resume' })}>继续</button></div>`,
      }[state] || '';
      const cta = state === 'in-progress'
        ? `<button class="btn primary"${A({ push: 'studio-play-run', pstate: 'resume' })}>继续这一局</button>`
        : state === 'offline' ? `<button class="btn primary" disabled style="opacity:.5">联网后开始</button>`
          : guest ? `<button class="btn primary" data-sheet="spTrial">试玩第一站</button><button class="btn secondary" data-push="login">登录后两人开局</button>`
            : `<button class="btn primary"${A({ push: 'studio-play-crew', pstate: 'normal' })}>开始 · 两人座</button><button class="btn secondary" data-sheet="spTrial">先试玩第一站</button>`;
      return `<div class="spl" style="padding-bottom:0">${top}<div class="spl-gap" style="margin-top:6px">${banner}
        <div class="pad spl-in2"><p class="spl-p" style="color:var(--r4-ink)">${esc(STORY.blurb)}</p></div>
        ${R4.stats ? `<div class="pad">${R4.stats([{ v: STORY.mins, u: '分钟', l: '预计' }, { v: STORY.km, u: '公里', l: '步行' }, { v: STORY.stops, u: '站', l: '站点' }], { cols: 3 })}</div>` : ''}
        <div class="spl-card spl-in3"><h4>两人座</h4><p class="spl-p">A 座和 B 座各拿一半线索，要说给对方听才能解开。可以先出发，搭档随时用邀请码加入。</p></div>
        ${R4.list ? `<div>${R4.list(STOPS.map((s) => ({ t: (s.n === 1 ? '起点 · ' : s.n === STOPS.length ? '终点 · ' : '第 ' + s.n + ' 站 · ') + s.name, s: s.n === 1 ? s.addr + ' · ' + s.note : '开局后显示', seal: s.n === 1 ? s.g : '?', sealState: s.n === 1 ? 'next' : 'todo' })), { h: '路线', f: '室内或闭场时，每站都有查档的替代玩法。' })}</div>` : ''}
        <div class="spl-bar">${cta}<div class="spl-fine">${guest ? '游客试玩不保存进度和奖励。' : '免费 · 开局后锁定版本 ' + STORY.version + ' · 队伍 2 小时内有效'}</div></div>
      </div></div>`;
    },
  });

  /* =============== 3 · crew (two seats) =============== */
  const CODE = '7KQ3MZ8HTA';
  const seatCard = (slot, who, o) => {
    const opt = o || {};
    if (!who) return `<button class="spl-seat empty"${A({ sheet: 'spInvite' })}><span class="av">${I('person-plus', 20)}</span><b>${slot} 座 · 空</b><small>邀请搭档加入</small></button>`;
    return `<div class="spl-seat${opt.me ? ' me' : ''}"><span class="av" style="${who.img ? coverStyle(who.img) : ''}">${who.img ? '' : esc(who.n.slice(0, 1))}</span><b>${slot} 座 · ${esc(who.n)}</b><span class="spl-dot" style="--c:${opt.off ? '#958979' : '#5FC2A4'}"><i></i>${opt.off ? '离线 · 2 分钟前' : opt.me ? '你' : '在线'}</span>${slot === 'A' ? '<small>队长 · 负责开局</small>' : '<small>搭档</small>'}</div>`;
  };
  P.page({
    id: 'studio-play-crew', title: '组队', area: '故事工作室 · 玩家', route: null,
    states: ['normal', 'joined', 'join', 'join-error', 'partner-offline', 'expired', 'receipt-unconfirmed', 'leave-confirmed'],
    nav: { title: '两人座', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '输入邀请码加入别人', state: 'join' }, { t: '解散队伍', destructive: true, dialog: { title: '解散队伍？', msg: '搭档会被移出，这个邀请码作废。', ok: '解散', danger: true, then: { state: 'leave-confirmed' } } }] } } }] },
    sheets: {
      spInvite: () => `<h4>邀请搭档</h4><div class="pad gap12"><p class="spl-p" style="text-align:center">搭档在「工作室故事」里输入这串邀请码</p><div class="spl-code" id="spl-code">${CODE.split('').map((c) => `<span>${c}</span>`).join('')}</div><p class="spl-fine">30 秒后自动隐藏 · 2 小时内有效 · 最多 2 人</p><div class="row" style="gap:10px"><button class="btn secondary" data-toast="已复制邀请码">复制</button><button class="btn primary" data-sheet="share">发给好友</button></div></div>`,
    },
    bind: (root) => { const c = document.getElementById('spl-code'); if (c) setTimeout(() => c.classList.add('hid'), 30000); },
    render: ({ state }) => {
      const me = { n: '你', img: 'assets/avatar.jpg' }; const mate = { n: '阿禾' };
      if (state === 'leave-confirmed') return `<div class="spl">${ui.empty({ icon: 'check', title: '已解散队伍', detail: '已向服务器读回确认：你不在任何队伍里。邀请码已作废。', action: { label: '返回故事', on: { back: '' } } })}</div>`;
      if (state === 'expired') return `<div class="spl">${ui.empty({ icon: 'clock', title: '队伍已过期', detail: '队伍从创建起 2 小时内有效。重新创建一个就能开局。', action: { label: '重新创建', on: { busy: '', 'busy-then': { state: 'normal' } } } })}</div>`;
      if (state === 'join' || state === 'join-error') return `<div class="spl"><div class="spl-gap spl-in" style="padding-top:10px">
        <div class="pad"><h2 style="font:700 24px var(--sysd);margin:0 0 6px">输入邀请码</h2><p class="spl-p">10 位，字母和数字，不区分大小写</p></div>
        <div class="pad"><input class="spl-codein${state === 'join-error' ? ' err' : ''}" maxlength="10" value="${state === 'join-error' ? 'R2D9WQ4LMX' : ''}" placeholder="••••••••••" aria-label="邀请码" autocomplete="off"></div>
        ${state === 'join-error' ? `<div class="spl-banner err" style="margin:0 20px">${I('warn', 16)}这个码用不了：队伍已满、已过期，或你已经在别的队伍里。</div>` : ''}
        <div class="spl-bar"><button class="btn primary"${A({ busy: '', 'busy-then': { state: 'joined' } })}>加入</button><button class="btn secondary" data-state="normal">我来创建队伍</button></div></div></div>`;
      const joined = state === 'joined' || state === 'partner-offline';
      return `<div class="spl"><div class="spl-gap" style="padding-top:6px">
        ${state === 'receipt-unconfirmed' ? `<div class="spl-banner warn" style="margin:0 20px">${I('info', 16)}没收到服务器的回执，队伍可能已经建好。不会自动重发。<button data-busy data-busy-then='{"state":"normal"}'>重新读取</button></div>` : ''}
        <div class="pad spl-in"><span class="spl-kick">${esc(STORY.title)} · 版本 ${STORY.version}</span><h2 style="font:700 24px var(--sysd);margin:4px 0 6px">${joined ? '两个座位都坐满了' : '你坐 A 座'}</h2><p class="spl-p">${joined ? '两个人各自看自己的线索，到站后要互相说给对方听。' : '可以先出发：起点站一个人就能玩，到第 2 站之前等搭档加入。'}</p></div>
        <div class="spl-seats spl-in2">${seatCard('A', me, { me: true })}${joined ? seatCard('B', mate, { off: state === 'partner-offline' }) : seatCard('B', null)}</div>
        ${state === 'partner-offline' ? `<div class="spl-banner warn" style="margin:0 20px">${I('wifioff', 16)}阿禾离线了。座位会保留，回来后接着玩。</div>` : ''}
        ${!joined ? `<div class="spl-card spl-in3"><h4>邀请码</h4><div class="spl-code" style="justify-content:flex-start">${CODE.split('').map((c) => `<span>${c}</span>`).join('')}</div><div class="row" style="gap:10px;margin-top:8px"><button class="btn secondary small" data-toast="已复制邀请码">复制</button><button class="btn secondary small" data-sheet="share">发给好友</button></div></div>` : ''}
        <div class="spl-bar"><button class="btn primary"${A({ push: 'studio-play-run', pstate: 'hook' })}>${joined ? '一起出发' : '先出发'}</button><div class="spl-fine">队伍 2 小时内有效 · 只有 A 座能开局</div></div>
      </div></div>`;
    },
  });

  /* =============== 4 · run (full-screen game, leading close) =============== */
  const RUN_STATES = ['loading', 'hook', 'arrive', 'arrive-far', 'arrive-weak', 'location-denied', 'archive', 'kit', 'submitting', 'judged-ok', 'judged-wrong', 'rejected', 'rate-limited', 'seat-clue', 'waiting-partner', 'partner-offline', 'branch', 'branch-echo', 'offline', 'resume', 'resume-pending', 'resume-confirmed', 'resume-changed', 'version-changed', 'site-updated'];
  const AT = { hook: 0, arrive: 0, 'arrive-far': 0, 'arrive-weak': 0, 'location-denied': 0, archive: 0, kit: 0, submitting: 0, 'judged-ok': 0, 'judged-wrong': 0, rejected: 0, 'rate-limited': 0, 'seat-clue': 1, 'waiting-partner': 1, 'partner-offline': 1, branch: 2, 'branch-echo': 3, offline: 1, resume: 1, 'resume-pending': 1, 'resume-confirmed': 1, 'resume-changed': 1, 'version-changed': 2, 'site-updated': 2 };
  const hud = (st, o) => {
    const opt = o || {};
    const s = stop(); const done = RUN.at;
    const mateOff = st === 'partner-offline' || RUN.trial;
    const prog = STOPS.map((x, i) => seal(i < done ? x.g : i === done ? x.g : '·', { size: 26, state: i < done ? 'on' : i === done ? 'next' : 'todo' })).join('');
    return `<div class="spl-hud"><button class="glass-btn" aria-label="关闭"${A({ asheet: { title: '离开这一局？', items: [{ t: '离开（进度保存在服务器）', back: '' }, { t: '暂停计时', toast: '已暂停计时' }, { t: '结束这一局', destructive: true, dialog: { title: '结束这一局？', msg: '结束后不能继续，完成卡片只发给打完的队伍。', ok: '结束', danger: true, then: { back: '' } } }] } })}>${I('xmark', 18)}</button>
      <div class="mid"><div class="spl-prog" role="img" aria-label="进度 ${done}/${STOPS.length}">${prog}</div><b>${opt.title || ('第 ' + s.n + ' 站 · ' + s.name)} · ${st === 'offline' ? '计时暂停' : mm(RUN.elapsed)}</b></div>
      ${RUN.trial ? `<span class="spl-mate" style="--c:#D9B54A"><i></i>试玩</span>` : `<button class="spl-mate" style="--c:${mateOff ? '#958979' : '#5FC2A4'}"${A({ sheet: 'spMate' })}><i></i>B 座</button>`}
      <button class="glass-btn" aria-label="更多"${A({ sheet: 'spTools' })}>${I('ellipsis', 18)}</button></div>`;
  };
  const tapPill = () => (RUN.counting ? `<div class="spl-tap" role="note">评审 · 首次路径 ${RUN.taps} 次点击 · ${Math.round((Date.now() - RUN.t0) / 1000)} 秒${RUN.cur === 'kit' ? ' · 已到第一个可玩站' : ''}</div>` : '');
  const sim = (pairs) => `<div class="spl-sim"><small>评审 · 模拟服务器返回</small>${pairs.map(([t, s]) => `<button data-state="${s}">${t}</button>`).join('')}</div>`;
  const kitType = (draft, opt) => `<div class="spl-kitcard spl-in2"><div class="gameplay-kit" data-kit="studio-type"><div class="gameplay-kitk"><span>文字作答 · 服务器判定</span>${I('bubble', 16)}</div><h3>书亭的招牌一共有几个字？写成汉字。</h3>
      <input class="gameplay-input" id="spl-ans" value="${esc(draft || '')}" placeholder="把你看到的写在这里" aria-label="答案"${opt && opt.disabled ? ' disabled' : ''}>
      <div class="row" style="gap:10px;margin-top:12px"><button class="btn secondary small spl-hintb" data-sheet="spHint">提示</button><button class="btn primary" id="spl-submit"${opt && opt.disabled ? ' disabled style="opacity:.5"' : ''}>${opt && opt.label ? opt.label : '提交'}</button></div>
      <div class="gameplay-kitout">${opt && opt.out ? opt.out : ''}</div>${opt && opt.sim === false ? '' : sim([['正确', 'judged-ok'], ['不对', 'judged-wrong'], ['拒收', 'rejected'], ['太频繁', 'rate-limited']])}</div></div>`;
  const verdict = (ok, title, body, btn) => `<div class="gameplay-verdict"><div class="okm${ok ? '' : ' bad'}">${I(ok ? 'check' : 'xmark', 30)}</div><b style="font-size:20px">${esc(title)}</b>${body ? `<p class="gameplay-sub" style="margin:0;max-width:300px">${esc(body)}</p>` : ''}${btn || ''}</div>`;
  const arriveMap = (a) => `<div class="op-map spl-map" style="background-image:url(${MAP})" role="img" aria-label="站点地图：${esc(stop().name)}，距离 ${a.d} 米">
      <span class="op-ring${a.hl ? ' hl' : ''}" style="width:${a.ring}px;height:${a.ring}px" aria-hidden="true"></span>
      <span class="op-target" aria-hidden="true"><i>${stop().n}</i><b>${esc(stop().name)}</b></span>
      ${a.me ? `<span class="op-me" style="left:${a.me[0]}%;top:${a.me[1]}%;--acc:${Math.min(160, Math.max(24, a.acc * 1.4))}px" aria-hidden="true"></span>` : ''}
    </div><div class="op-pill" role="status"><i class="d" style="background:${a.c}" aria-hidden="true"></i>${a.text}</div>`;
  const banner = (cls, icon, t, btn) => `<div class="spl-banner ${cls}">${I(icon, 16)}<span>${t}</span>${btn || ''}</div>`;

  P.page({
    id: 'studio-play-run', title: '游玩', area: '故事工作室 · 玩家', route: null, nav: false, tabbar: false,
    states: RUN_STATES, refs: {},
    sheets: {
      spTools: () => `<h4>这一局</h4><div class="pad">${ui.group([
        { icon: 'pin', title: '用查档代替到达', sub: '室内、闭场或不方便定位时', on: { state: 'archive' } },
        { icon: 'route', title: '路线和已选分支', on: { sheet: 'spRoute' } },
        { icon: 'pause', title: '暂停计时', sub: '暂停时不能作答', on: { toast: '已暂停计时' } },
        { icon: 'refresh', title: '从服务器重新读取', sub: '本机没提交的输入会保留', on: { state: 'resume' } },
        { icon: 'flag', title: '举报这一站', on: { toast: '已提交，处理结果会通知你' } },
      ])}</div>`,
      spRoute: () => `<h4>路线</h4><div class="pad">${R4.list ? R4.list(STOPS.map((s, i) => ({ t: s.name, s: i < RUN.at ? '已完成' : i === RUN.at ? '进行中' : s.n === 3 ? '分支站 · 选择会改变终点' : '未开始', seal: s.g, sealState: i < RUN.at ? 'on' : i === RUN.at ? 'next' : 'todo' })), { f: RUN.branch ? '你们在钟楼广场选了「' + BRANCH.find((b) => b.k === RUN.branch).t + '」' : '还没走到分支站' }) : ''}</div>`,
      spMate: () => `<h4>B 座 · 阿禾</h4><div class="pad gap12"><div class="spl-sig">${[['check', '准备好'], ['info', '求助'], ['sparkle', '请提示'], ['star', '送感谢星']].map(([ic, t]) => `<button data-toggle data-toast="已发给阿禾：${t}">${I(ic, 18)}${t}</button>`).join('')}</div><p class="spl-fine">信号只发给搭档 · 这一局还能发 48 次</p>${ui.group([{ title: '静音阿禾的信号', toggle: false }, { title: '举报', on: { toast: '已提交，处理结果会通知你' } }])}</div>`,
      spHint: () => `<h4>提示</h4><div class="pad gap12"><div class="spl-card" style="margin:0"><h4>提示 1</h4><p class="spl-p">站到书亭正面，抬头看。</p></div><button class="btn secondary" data-toast="提示 2：繁体字也算一个字">再要一个提示</button><p class="spl-fine">提示不扣分，只记在你这一局的回顾里</p></div>`,
      spWhy: () => `<h4>为什么还不能到达</h4><div class="pad gap12"><div class="op-card"><div class="op-row"><span>站点范围</span><b>半径 60 米</b></div><div class="op-row"><span>定位精度</span><b>超过 100 米视为不准</b></div><div class="op-row"><span>最终判定</span><b>服务器</b></div></div><p class="op-p">走近一点，或到开阔处重新定位。实在不行，用查档代替到达。</p><button class="btn secondary"${A({ state: 'archive' })}>用查档代替</button></div>`,
    },
    bind: (root, ctx) => {
      const st = ctx.state;
      const go = (s, d) => setTimeout(() => P.nav.setState(s), d || 0);
      const sub = root.querySelector('#spl-submit');
      if (sub) sub.addEventListener('click', () => {
        const inp = root.querySelector('#spl-ans'); const v = inp ? inp.value.trim() : 'x';
        if (!v) { P.toast('先写下你的答案'); return; }
        RUN.draft = v; if (st === 'offline') { P.toast('联网后再提交 · 已保存在本机'); return; }
        hap('light'); go('submitting');
      });
      const inp = root.querySelector('#spl-ans'); if (inp) inp.addEventListener('input', () => { RUN.draft = inp.value; });
      if (st === 'submitting') go('judged-ok', 1300);
      if (st === 'loading') go('hook', 1200);
      if (st === 'resume') go('resume-pending', 1500);
      if (st === 'kit' && RUN.counting) { const n = RUN.taps; const s = Math.round((Date.now() - RUN.t0) / 1000); RUN.counting = false; RUN.lastPath = { n, s }; }
      if (st === 'judged-ok') { hap('success'); if (R4.stampIn && (!navigator.userActivation || navigator.userActivation.hasBeenActive)) R4.stampIn(root); }
      if (st === 'judged-wrong' || st === 'rejected') hap('warning');
      const clue = root.querySelector('.spl-clue');
      if (clue) {
        const on = () => { clue.classList.add('peek'); hap('soft'); }; const off = () => clue.classList.remove('peek');
        clue.addEventListener('pointerdown', on); ['pointerup', 'pointerleave', 'pointercancel'].forEach((e) => clue.addEventListener(e, off));
        clue.addEventListener('keydown', (e) => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); clue.classList.toggle('peek'); } });
      }
      root.querySelectorAll('[data-fork]').forEach((b) => b.addEventListener('click', () => {
        root.querySelectorAll('[data-fork]').forEach((x) => x.classList.toggle('sel', x === b)); hap('selection');
        const c = root.querySelector('#spl-forkgo'); if (c) { c.disabled = false; c.style.opacity = 1; c.dataset.k = b.dataset.fork; }
      }));
      const fg = root.querySelector('#spl-forkgo');
      if (fg) fg.addEventListener('click', () => { if (!fg.dataset.k) return P.toast('先选一个'); RUN.branch = fg.dataset.k; hap('medium'); P.toast('已提交选择 · 搭档会看到'); go('branch-echo', 500); });
      const pick = root.querySelectorAll('[data-qa]');
      pick.forEach((b) => b.addEventListener('click', () => { pick.forEach((x) => x.classList.toggle('sel', x === b)); }));
      const qa = root.querySelector('#spl-qa');
      if (qa) qa.addEventListener('click', () => { if (!root.querySelector('[data-qa].sel')) return P.toast('先选一个'); hap('success'); P.nav.push('studio-play-end', {}, RUN.trial ? 'trial' : 'normal'); });
    },
    render: ({ state, params }) => {
      const st = state === 'normal' ? 'hook' : state;
      RUN.cur = st;
      if (params && params.trial) RUN.trial = true;
      if (st === 'hook' && !(params && params.trial) && !RUN.counting && RUN.at === 0) RUN.trial = false;
      if (AT[st] != null) RUN.at = AT[st];
      if (st === 'branch-echo' && !RUN.branch) RUN.branch = 'lamp';
      const s = stop();
      if (st === 'loading') return `<div class="spl-run">${hud(st, { title: '正在读取' })}<div class="spl-stage"><div class="spl-big"><span class="ring"></span><h3>正在从服务器读取这一局</h3><p class="spl-p">先读服务器上的进度，再显示画面</p></div></div></div>`;
      if (st === 'hook') {
        return `<div class="spl-run" style="min-height:874px"><div class="spl-hook" style="${coverStyle(STORY.cover)}"><span class="spl-kick spl-in">${RUN.trial ? '试玩 · 起点站' : '序章'}</span><h1 class="spl-in">${esc(STORY.title)}</h1><p class="spl-in2">${esc(STORY.blurb)}</p><p class="spl-in2">${esc(STORY.hook)}</p>
          <button class="btn primary spl-in3" data-state="arrive">出发 · 去旧书亭</button><button class="btn secondary spl-in3" style="margin-top:10px;height:48px" data-state="arrive">跳过序章</button>${tapPill()}</div>
          <button class="glass-btn" style="position:absolute;left:16px;top:56px;z-index:3" aria-label="关闭" data-back>${I('xmark', 18)}</button></div>`;
      }
      const head = hud(st);
      const wrap = (inner, bar) => `<div class="spl-run">${head}<div class="spl-stage">${inner}${tapPill()}</div>${bar ? `<div class="spl-bar">${bar}</div>` : ''}</div>`;
      const arrive = {
        arrive: { d: 18, acc: 8, me: [50, 50], ring: 150, hl: true, c: '#30D158', text: '距离 18 m · 精度 ±8 m · 半径 60 m · <b>已在范围内</b>' },
        'arrive-far': { d: 340, acc: 12, me: [20, 82], ring: 150, c: '#FF9F0A', text: '距离 340 m · 精度 ±12 m · 半径 60 m · <b>还差 280 m</b>' },
        'arrive-weak': { d: 40, acc: 180, me: [44, 58], ring: 150, c: '#FF9F0A', text: '距离 40 m · 精度 <b>±180 m</b> · 半径 60 m · 定位不准' },
        'location-denied': { d: 0, acc: 0, me: null, ring: 150, c: '#FF453A', text: '没有定位权限 · 不能核对距离' },
      }[st];
      if (arrive) {
        const ok = st === 'arrive';
        const copy = { arrive: ['你已在旧书亭旁', '绿圈就是站点范围。确认后，服务器会核对你的位置。'], 'arrive-far': ['往旧书亭走', '沿河滨路向东 340 米，书亭在路口梧桐树下。'], 'arrive-weak': ['定位不准', '精度超过 100 米，服务器没法确认你在站点。到开阔处等几秒，或者用查档代替。'], 'location-denied': ['没有定位权限', '城瘾不能确认你到了哪里。每一站都可以改用查档：看站点的档案照片作答，进度一样算。'] }[st];
        const bar = ok ? `<button class="btn primary"${A({ busy: '', 'busy-then': { state: 'kit' } })}>我已到达</button><button class="btn secondary" data-sheet="spWhy">到达规则</button>`
          : st === 'location-denied' ? `<button class="btn primary" data-state="archive">用查档继续</button><button class="btn secondary" data-toast="已打开系统设置 · 城瘾 › 位置">去设置里打开定位</button>`
            : `<button class="btn primary" disabled style="opacity:.5">我已到达 · 走近后点亮</button><button class="btn secondary" data-sheet="spWhy">为什么还不能到达</button><button class="btn secondary" data-state="archive">用查档代替</button>`;
        return wrap(`${arriveMap(arrive)}<div class="op-steps" aria-hidden="true">${STOPS.map((x, i) => `<span class="${i <= RUN.at ? 'on' : ''}"></span>`).join('')}</div>
          <span class="op-tag ${ok ? 'ok' : st === 'location-denied' ? 'err' : 'warn'}" style="align-self:flex-start">${ok ? '已在范围内' : st === 'location-denied' ? '定位关闭' : st === 'arrive-weak' ? '定位不准' : '还差 280 米'}</span>
          <div><div class="op-h">${copy[0]}</div><p class="op-p" style="margin-top:6px">${copy[1]}</p></div>
          <div class="op-card"><div class="op-row"><span>站点</span><b>${esc(s.name)} · 第 ${s.n} 站</b></div><div class="op-row"><span>位置</span><b>${esc(s.addr)}</b></div><div class="op-row"><span>安全</span><b>请走人行道，不要进入施工区</b></div></div>`, bar);
      }
      if (st === 'archive') {
        return wrap(`<div class="spl-kitcard spl-in"><div class="gameplay-kitk"><span>查档 · 代替到达</span>${I('book', 16)}</div><h3 style="font:700 20px var(--sysd);margin:4px 0 10px">旧书亭 · 站点档案</h3>
          <div style="height:180px;border-radius:16px;background:#2E261F center/cover;${coverStyle('assets/gameplay/cover-9914001.jpg')}" role="img" aria-label="站点档案照片"></div>
          <p class="spl-p" style="margin-top:10px">作者在现场拍的档案照片和文字。用它回答这一站的问题，和到现场一样算完成。</p></div>
          ${banner('', 'info', '查档完成的站会在回顾里标「查档」，不影响完成卡片。')}${kitType(RUN.draft, { sim: false })}`);
      }
      if (['kit', 'submitting', 'judged-ok', 'judged-wrong', 'rejected', 'rate-limited', 'offline'].includes(st)) {
        let top = ''; let opt = {};
        if (st === 'offline') { top = banner('err', 'wifioff', '网络断开。你的输入保存在本机，联网后需要你自己点提交；计时已暂停。', `<button data-state="resume">重新连接</button>`); opt = { label: '联网后提交', sim: false }; }
        if (st === 'submitting') opt = { disabled: true, label: '服务器判定中…', sim: false, out: `<div class="spl-big" style="padding:14px 0 0"><span class="ring" style="width:36px;height:36px"></span><p class="spl-p">已发送，等服务器判定</p></div>` };
        if (st === 'judged-ok') return wrap(`<div class="spl-kitcard spl-in">${verdict(true, '对了', '服务器已确认。旧书亭盖上了第一枚印。', `<div class="r4-stamp" style="margin:8px 0">${seal('书', { size: 64, state: 'on', label: '旧书亭已完成' })}</div><div class="row" style="justify-content:center;gap:6px">${pill(RUN.trial ? '试玩 · 不保存奖励' : '+1 站', 'gold')}</div>`)}</div>
          ${RUN.trial ? `<div class="spl-card" style="margin:0"><h4>试玩结束</h4><p class="spl-p">喜欢的话，两人正式开局，从头开始并保存奖励。</p></div>` : `<div class="spl-card" style="margin:0"><h4>下一站 · 石桥</h4><p class="spl-p">从这里往东 220 米。到第 2 站要两个人一起。</p></div>`}`,
          RUN.trial ? `<button class="btn primary"${A({ push: 'studio-play-crew' })}>两人正式开局</button><button class="btn secondary" data-back>回到故事</button>` : `<button class="btn primary" data-state="seat-clue">去石桥</button>`);
        if (st === 'judged-wrong') opt = { out: verdict(false, '还不对', '服务器判定没有通过。你的输入还在，再看看招牌。第 2 次作答。', `<button class="btn secondary small" style="margin-top:6px" data-sheet="spHint">要个提示</button>`) };
        if (st === 'rejected') opt = { sim: false, out: verdict(false, '这次作答没有被接收', '搭档已经先答完了这一站，进度往前走了。已刷新到最新进度，你的输入没有丢。', `<button class="btn primary small" style="margin-top:8px" data-state="seat-clue">看最新进度</button>`) };
        if (st === 'rate-limited') opt = { sim: false, out: verdict(false, '提交太快了', '稍等 30 秒再提交。你的输入还在。', '') };
        return wrap(`${top}<div class="spl-card spl-in" style="margin:0"><span class="spl-kick">第 ${s.n} 站 · ${esc(s.name)}</span><p class="spl-p" style="margin-top:6px;color:var(--r4-ink)">字条上写着：“先数清招牌上的字，钟才认得你。”</p></div>${kitType(st === 'judged-wrong' || st === 'rejected' || st === 'offline' || st === 'rate-limited' ? (RUN.draft || '四') : RUN.draft, opt)}`);
      }
      if (st === 'seat-clue' || st === 'waiting-partner' || st === 'partner-offline') {
        const waiting = st === 'waiting-partner'; const off = st === 'partner-offline';
        return wrap(`${off ? banner('warn', 'wifioff', '阿禾离线了 · 这一站要两个人都作答。座位保留，回来后接着玩。', `<button data-sheet="spMate">发信号</button>`) : ''}
          <div class="spl-card spl-in" style="margin:0"><span class="spl-kick">第 2 站 · 石桥 · 两人座</span><p class="spl-p" style="margin-top:6px;color:var(--r4-ink)">桥栏上刻着一排符号。你们俩各看到一半，说给对方听。</p></div>
          <div class="spl-clue spl-in2" tabindex="0" role="button" aria-label="按住查看你的私密线索"><div class="gameplay-kitk"><span>A 座私密线索 · 只有你能看到</span>${I('eye', 16)}</div><p>从左数第三个符号像一弯月亮；最右边那个和它方向相反。</p><div class="veil">${I('lock', 22)}按住查看 · 松手隐藏</div></div>
          <div class="spl-kitcard spl-in3"><div class="gameplay-kit"><div class="gameplay-kitk"><span>选项 · 两人各自作答</span>${I('people', 16)}</div><h3>桥栏上的第四个符号是哪一个？</h3>
          ${['☾ 新月', '☽ 残月', '○ 满月'].map((t, i) => `<button class="gameplay-opt${waiting && i === 1 ? ' sel' : ''}" data-qa="${i}"${waiting ? ' disabled' : ''}><span class="o">${'ABC'[i]}</span>${t}</button>`).join('')}
          <div class="gameplay-kitout">${waiting ? verdict(true, '你已作答', '等阿禾也答完，服务器一起判定。', `<span class="spl-dot" style="--c:#D9B54A;margin-top:6px"><i></i>阿禾正在看线索…</span>`) : ''}</div>
          ${waiting ? sim([['阿禾答完 · 通过', 'branch'], ['阿禾离线', 'partner-offline']]) : `<button class="btn primary" style="margin-top:6px" data-state="waiting-partner">提交我的答案</button>`}</div></div>
          <div class="spl-sig">${[['check', '准备好'], ['info', '求助'], ['sparkle', '请提示'], ['star', '送感谢星']].map(([ic, t]) => `<button data-toggle data-toast="已发给阿禾：${t}">${I(ic, 18)}${t}</button>`).join('')}</div>`);
      }
      if (st === 'branch' || st === 'version-changed' || st === 'site-updated') {
        const top = st === 'version-changed' ? banner('warn', 'info', `作者发布了版本 ${STORY.version + 1}。你们这一局继续用版本 ${STORY.version} 打完，不会中途切换。`, `<button data-state="branch">知道了</button>`)
          : st === 'site-updated' ? banner('warn', 'pin', '这一站的现场信息刚更新了（广场北侧在施工）。请先看档案再作答。', `<button data-state="archive">看档案</button>`) : '';
        return wrap(`${top}<div class="spl-card spl-in" style="margin:0"><span class="spl-kick">第 3 站 · 钟楼广场 · 分支</span><p class="spl-p" style="margin-top:6px;color:var(--r4-ink)">守钟人坐在台阶上，问你们要不要把字条交给他。</p></div>
          <div class="spl-kitcard spl-in2"><div class="gameplay-kitk"><span>分支选择 · 两人商量后由一人提交</span>${I('route', 16)}</div><h3 style="font:700 20px var(--sysd);margin:4px 0 12px">你们怎么做？</h3>
          <div class="spl-fork">${BRANCH.map((b) => `<button data-fork="${b.k}"${RUN.branch === b.k ? ' class="sel"' : ''}>${esc(b.t)}<small>这个选择会在终点显现</small></button>`).join('')}</div>
          <button class="btn primary" id="spl-forkgo" style="margin-top:12px;opacity:.5" disabled>提交选择</button><p class="spl-fine" style="margin-top:8px">提交后不能改 · 搭档会收到你们的选择</p></div>`);
      }
      if (st === 'branch-echo') {
        const b = BRANCH.find((x) => x.k === RUN.branch) || BRANCH[0];
        return wrap(`<div class="spl-card spl-in" style="margin:0"><span class="spl-kick">终点 · 河堤长椅</span><p class="spl-p" style="margin-top:6px;color:var(--r4-ink)">长椅背上刻着最后一行字。</p></div>
          <div class="spl-echo spl-in2"><b>因为你们在钟楼广场「${esc(b.t)}」</b><br>${esc(b.later)}</div>
          <div class="spl-kitcard spl-in3"><div class="gameplay-kit"><div class="gameplay-kitk"><span>选项 · 服务器判定</span>${I('bubble', 16)}</div><h3>刻痕指向哪个时间？</h3>
          ${['九点十七分', '十点整', '午夜'].map((t, i) => `<button class="gameplay-opt" data-qa="${i}"><span class="o">${'ABC'[i]}</span>${t}</button>`).join('')}<button class="btn primary" id="spl-qa" style="margin-top:6px">提交</button></div></div>`);
      }
      if (st === 'resume' || st === 'resume-pending' || st === 'resume-confirmed' || st === 'resume-changed') {
        const step = (cls, t, d) => `<div class="spl-step"><i class="${cls}">${cls === 'y' ? '✓' : cls === 'w' ? '!' : ''}</i><div><b>${t}</b>${d ? `<span>${d}</span>` : ''}</div></div>`;
        const s1 = st === 'resume' ? step('spin', '读取服务器上的进度', '先以服务器为准') : step('y', '已读取服务器进度', '第 2 站 · 石桥 · 版本 ' + STORY.version);
        const s2 = st === 'resume' ? step('', '核对本机记录') : st === 'resume-pending' ? step('w', '你离开前提交过一个答案，服务器还没确认', '不会自动重发。你来决定。') : st === 'resume-confirmed' ? step('y', '服务器已确认你上次的答案', '不用再提交') : step('w', '进度或版本已经变了', '上次的答案没有重新发送');
        const s3 = step(st === 'resume' ? '' : 'y', '计时停在 ' + mm(RUN.elapsed), '离线期间不计时，继续后才接着走');
        const bar = st === 'resume' ? '' : st === 'resume-pending' ? `<button class="btn primary"${A({ busy: '', 'busy-then': { state: 'resume-confirmed' } })}>核对并重试原作答</button><button class="btn secondary" data-dialog='${esc(JSON.stringify({ title: '放弃这次作答？', msg: '只清掉本机的待确认记录，不改服务器上的进度。', ok: '放弃', danger: true, then: { state: 'seat-clue' } }))}'>放弃这次作答</button>`
          : `<button class="btn primary" data-state="seat-clue">继续 · 石桥</button>`;
        return wrap(`<div class="spl-card spl-in" style="margin:0"><span class="spl-kick">恢复这一局</span><h3 style="font:700 22px var(--sysd);margin:6px 0 4px">${st === 'resume' ? '正在恢复…' : st === 'resume-pending' ? '还有一个答案没确认' : st === 'resume-confirmed' ? '已恢复' : '进度已更新'}</h3><div class="spl-steps">${s1}${s2}${s3}</div></div>
          ${st === 'resume-pending' ? `<div class="op-card"><div class="op-row"><span>待确认的作答</span><b>第 2 站 · 选项 B</b></div><div class="op-row"><span>提交时间</span><b>20:41</b></div><div class="op-row"><span>重试方式</span><b>同一次作答，先读服务器</b></div></div>` : ''}
          ${st === 'resume-changed' ? banner('', 'info', '搭档在你离开时答完了第 2 站，已经显示最新进度。') : ''}`, bar);
      }
      return wrap(ui.error());
    },
  });

  /* =============== 5 · ending + completion =============== */
  P.page({
    id: 'studio-play-end', title: '终章', area: '故事工作室 · 玩家', route: null, nav: false, tabbar: false,
    states: ['normal', 'trial', 'saving', 'saved', 'save-failed', 'shared', 'recap'],
    sheets: {
      spConsent: () => `<h4>保存我的通关凭证</h4><div class="pad gap12"><p class="spl-p">凭证只存在你的账号里，别人看不到。保存后会向服务器读回确认。</p>${R4.list ? R4.list([{ t: '保存的内容', s: '故事名、版本、完成时间、你们走的分支', ic: 'doc' }, { t: '不保存', s: '你的位置轨迹、搭档的私密线索', ic: 'shield' }, { t: '随时删除', s: '我的 › 凭证 里永久删除', ic: 'trash' }]) : ''}<button class="btn primary"${A({ state: 'saving' })}>同意并保存</button><button class="btn secondary" data-close>先不保存</button></div>`,
      spShare: () => `<h4>分享完成卡片</h4><div class="pad gap12"><p class="spl-p">生成一个 24 小时只读链接。新链接会让旧链接失效。</p><button class="btn primary"${A({ state: 'shared' })}>生成链接</button><button class="btn secondary" data-close>取消</button></div>`,
    },
    bind: (root, ctx) => {
      if (ctx.state === 'saving') setTimeout(() => P.nav.setState('saved'), 1300);
      if (ctx.state === 'normal' || ctx.state === 'saved') { hap('success'); if (R4.stampIn && (!navigator.userActivation || navigator.userActivation.hasBeenActive)) R4.stampIn(root); }
    },
    render: ({ state }) => {
      const trial = state === 'trial';
      const b = BRANCH.find((x) => x.k === RUN.branch) || BRANCH[0];
      const close = `<button class="glass-btn" style="position:absolute;left:16px;top:56px;z-index:3" aria-label="关闭"${A({ tab: 'home' })}>${I('xmark', 18)}</button>`;
      if (state === 'recap') {
        return `<div class="spl-run" style="padding-top:110px">${close}<div class="pad"><span class="spl-kick">这一局回顾</span><h1 class="r4t" style="font-size:28px;margin:6px 0 4px">${esc(STORY.title)}</h1><p class="spl-p">版本 ${STORY.version} · 你 A 座 · 阿禾 B 座 · 用时 ${mm(RUN.elapsed + 1260)}</p></div>
          <div class="spl-tl" style="margin-top:18px">${[['书', '旧书亭', '第 2 次作答通过 · 用了 1 个提示'], ['桥', '石桥', '两人各自作答 · 一次通过'], ['钟', '钟楼广场', '分支：' + b.t], ['堤', '河堤长椅', b.later]].map(([g, t, d]) => `<div class="it">${seal(g, { size: 36, state: 'on' })}<div><b>${t}</b><span>${esc(d)}</span></div></div>`).join('')}</div>
          <p class="spl-fine" style="margin:18px 20px">回顾只包含这一局 · 不显示别的队伍</p><div class="spl-bar"><button class="btn secondary" data-state="normal">返回</button></div></div>`;
      }
      const cards = trial ? '' : `${R4.sec ? R4.sec('完成卡片') : ''}<div class="spl-cards">
        <div class="spl-cc" data-sheet="spShare"><span class="spl-kick">全部 4 站</span><b>钟又走了</b><span>和阿禾一起，用时 ${mm(RUN.elapsed + 1260)}</span><div class="ft">${seal('钟', { size: 40, state: 'on' })}<span>版本 ${STORY.version}</span></div></div>
        <div class="spl-cc" data-sheet="spShare"><span class="spl-kick">两人座</span><b>各执一半</b><span>石桥一次通过，没有求助</span><div class="ft">${seal('桥', { size: 40, state: 'on' })}<span>搭档 · 阿禾</span></div></div>
        <div class="spl-cc" data-sheet="spShare"><span class="spl-kick">你们的分支</span><b>${esc(b.t)}</b><span>${esc(b.later)}</span><div class="ft">${seal('堤', { size: 40, state: 'on' })}<span>2 条之一</span></div></div></div>`;
      const cred = trial ? '' : {
        normal: `<div class="spl-card"><h4>个人通关凭证 · 可选</h4><p class="spl-p">保存到你的账号，只有你自己看得到。不保存也不影响完成卡片。</p><button class="btn secondary" style="margin-top:12px" data-sheet="spConsent">保存我的通关凭证</button></div>`,
        saving: `<div class="spl-card"><h4>正在保存…</h4><div class="spl-steps"><div class="spl-step"><i class="spin"></i><div><b>保存并向服务器读回确认</b></div></div></div></div>`,
        saved: `<div class="spl-card">${banner('ok', 'check', '凭证已保存 · 已读回确认')}<div class="row" style="gap:10px;margin-top:12px"><button class="btn secondary small" data-push="badges">在我的凭证里查看</button><button class="btn secondary small" data-dialog='${esc(JSON.stringify({ title: '永久删除这份凭证？', msg: '删除后不能恢复。完成卡片不受影响。', ok: '删除', danger: true, then: { state: 'normal' } }))}'>删除</button></div></div>`,
        'save-failed': `<div class="spl-card">${banner('err', 'warn', '没能确认凭证已保存。没有重复提交。', `<button data-state="saving">重试</button>`)}</div>`,
        shared: `<div class="spl-card">${banner('ok', 'link', '只读链接已生成 · 24 小时后失效', `<button data-toast="已复制链接">复制</button>`)}<button class="btn secondary small" style="margin-top:10px" data-dialog='${esc(JSON.stringify({ title: '撤回分享链接？', msg: '已经打开链接的人也会看不到。', ok: '撤回', danger: true, then: { state: 'normal' } }))}'>撤回链接</button></div>`,
      }[state] || '';
      return `<div class="spl-run" style="padding-top:0">${close}
        <div class="spl-cover" style="height:380px;${coverStyle(STORY.cover)}"><div class="tx"><span class="spl-kick spl-in">${trial ? '试玩结束' : '终章 · ' + esc(b.t)}</span><h1 class="spl-in">${trial ? '起点站已解开' : '九点十八分，钟又走了'}</h1></div></div>
        <div class="spl-gap" style="margin-top:6px">
        <div class="pad spl-in2"><p class="spl-p" style="color:var(--r4-ink)">${trial ? '试玩不保存进度、卡片和凭证。两人正式开局会从头开始。' : esc(b.later) + ' 你们读出了最后一行字，指针轻轻跳了一格。'}</p></div>
        ${trial ? '' : `<div class="pad r4-stamp">${R4.sealRow ? R4.sealRow(STOPS.map((x) => [x.g, x.name]), STOPS.length, { label: '完成' }) : ''}</div>`}
        ${cards}${cred}
        <div class="spl-bar static">${trial ? `<button class="btn primary"${A({ push: 'studio-play-crew' })}>两人正式开局</button><button class="btn secondary" data-push="studio-play-catalog">看看别的故事</button>` : `<button class="btn primary" data-state="recap">这一局回顾</button><button class="btn secondary" data-sheet="spShare">分享完成卡片</button><button class="btn secondary" data-push="studio-play-catalog">看看别的故事</button>`}</div>
      </div></div>`;
    },
  });

})(window.Proto);
