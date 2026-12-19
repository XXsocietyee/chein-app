/* opt-play · team leader console + team trail (FEATURE-GAPS #9, mini-program pages/play/index.js 6040-6640)
   and sensor kits as playable tasks (#18, pages/playkit/components/*: compass, ballshake, quiethold, steps,
   face-down ritual, tilt-flip). Sensors are simulated with buttons/drag in HTML; each kit has its own animated UI. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const buzz = (p) => { try { (window.Proto && window.Proto.haptic ? window.Proto.haptic((Array.isArray(p) ? 'success' : (p >= 20 ? 'rigid' : p >= 12 ? 'medium' : 'light'))) : 0); } catch (_) { /* web */ } };
  const reduce = () => window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;

  const css = `
.tl-map{position:relative;height:280px;margin:0 -16px;background:#0f1523 center/cover;overflow:hidden}
.tl-map svg{position:absolute;inset:0;width:100%;height:100%}
.tl-map::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(10,10,11,.4),rgba(10,10,11,0) 30%,rgba(10,10,11,0) 70%,#0A0A0B);pointer-events:none}
.tl-mem{position:absolute;display:flex;flex-direction:column;align-items:center;gap:2px;transform:translate(-50%,-50%);z-index:2}
.tl-mem img{width:30px;height:30px;border-radius:50%;border:2px solid var(--c,#fff);object-fit:cover}
.tl-mem small{font:600 12px var(--sys);background:rgba(0,0,0,.6);padding:1px 6px;border-radius:8px}
.tl-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.tl-grid button{height:86px;border-radius:16px;border:0;background:rgba(28,28,32,.72);color:var(--ink);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;font:600 13px var(--sys);cursor:pointer;border:.5px solid rgba(255,255,255,.08);transition:transform .2s var(--spring)}
.tl-grid button:active{transform:scale(.95)}
.tl-grid button svg{width:24px;height:24px}
.tl-grid button.on{background:rgba(48,209,88,.16);color:#5BE584}
.tl-list .r{display:flex;align-items:center;gap:12px;padding:10px 0}
.tl-list .r+.r{border-top:.5px solid rgba(255,255,255,.08)}
.tl-list img{width:36px;height:36px;border-radius:50%;object-fit:cover}
.tl-list .tx{flex:1;min-width:0}.tl-list .tx b{display:block;font-size:15px}.tl-list .tx span{font-size:12px;color:var(--ink2)}
.sk-stage{position:relative;height:330px;display:grid;place-items:center}
.sk-dial{width:250px;height:250px;border-radius:50%;background:radial-gradient(circle,#1b1b20 55%,#121216);box-shadow:inset 0 0 0 2px rgba(255,255,255,.12),0 20px 50px rgba(0,0,0,.5);position:relative;transition:transform .6s cubic-bezier(.3,1.2,.5,1)}
.sk-dial span{position:absolute;left:50%;top:50%;font:700 15px var(--sysd);color:var(--ink2)}
.sk-needle{position:absolute;left:50%;top:50%;width:6px;height:200px;margin:-100px 0 0 -3px;background:linear-gradient(#FF453A 50%,#F2F2F7 50%);border-radius:3px;pointer-events:none}
.sk-target{position:absolute;left:50%;top:8px;transform:translateX(-50%);color:#30D158;font:700 12px var(--sys)}
.sk-ball{width:120px;height:120px;border-radius:50%;background:radial-gradient(circle at 35% 30%,#fff,#C8102E 45%,#6b0716);box-shadow:0 20px 40px rgba(200,16,46,.35)}
.sk-ball.shake{animation:skShake .35s ease-in-out}
@keyframes skShake{0%,100%{transform:none}25%{transform:translate(-14px,4px) rotate(-8deg)}75%{transform:translate(14px,-4px) rotate(8deg)}}
.sk-meter{width:100%;height:14px;border-radius:8px;background:rgba(255,255,255,.1);overflow:hidden}
.sk-meter i{display:block;height:100%;border-radius:8px;background:linear-gradient(90deg,#30D158,#FFD60A,#FF453A);transition:width .15s}
.sk-wave{display:flex;align-items:flex-end;gap:5px;height:140px}
.sk-wave i{width:10px;border-radius:5px;background:#64D2FF;transition:height .15s}
.sk-steps{font:800 64px var(--sysd);font-variant-numeric:tabular-nums}
.sk-phone{width:120px;height:220px;border-radius:28px;border:3px solid rgba(255,255,255,.7);display:grid;place-items:center;transition:transform .8s cubic-bezier(.3,1.2,.5,1),background .4s}
.sk-phone.down{transform:rotateX(180deg);background:rgba(255,255,255,.06)}
.sk-card{width:200px;height:280px;border-radius:22px;background:center/cover;transform-style:preserve-3d;transition:transform .8s cubic-bezier(.3,1.2,.5,1);position:relative}
.sk-card .back{position:absolute;inset:0;border-radius:22px;background:#C8102E;display:grid;place-items:center;font:800 40px var(--sysd);color:#fff;backface-visibility:hidden;transform:rotateY(180deg)}
.sk-kits{display:grid;grid-template-columns:repeat(2,1fr);gap:10px}
.sk-kits button{height:96px;border-radius:16px;border:.5px solid rgba(255,255,255,.08);background:rgba(28,28,32,.72);color:var(--ink);display:flex;flex-direction:column;align-items:flex-start;justify-content:flex-end;gap:4px;padding:14px;font:600 15px var(--sys);cursor:pointer;text-align:left}
.sk-kits button small{font:400 12px var(--sys);color:var(--ink2)}
.sk-kits button.done::after{content:"✓ 已完成";font:600 12px var(--sys);color:#5BE584}
@media (prefers-reduced-motion:reduce){.sk-ball.shake{animation:none}}
`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);

  /* ---------------- team ---------------- */
  const TEAM = [
    { n: '老周', a: 'assets/member/memoji-3.webp', role: '领队', c: '#FFD60A', x: 58, y: 44, st: '在老码头', tk: '已核销' },
    { n: '阿柚', a: 'assets/member/memoji-2.webp', role: '', c: '#64D2FF', x: 46, y: 58, st: '离站 80 m', tk: '已核销' },
    { n: '林野', a: 'assets/member/memoji-1.webp', role: '', c: '#BF5AF2', x: 36, y: 70, st: '离站 240 m', tk: '待核销' },
    { n: '探索者', a: 'assets/avatar.jpg', role: '我', c: '#30D158', x: 52, y: 52, st: '在老码头', tk: '已核销' },
  ];
  const trail = `<svg viewBox="0 0 100 100" preserveAspectRatio="none" aria-hidden="true"><path d="M18 88 C28 76 30 70 36 70 S44 60 46 58 S54 48 58 44" fill="none" stroke="#FFD60A" stroke-width=".9" stroke-dasharray="2 1.5" opacity=".9"/><path d="M20 90 C30 80 40 66 52 52" fill="none" stroke="#30D158" stroke-width=".7" opacity=".7"/></svg>`;
  const mapHtml = () => `<div class="tl-map" style="background-image:url(assets/gameplay/map-9914601-dark.jpg)" role="img" aria-label="队伍足迹地图：${TEAM.map((m) => m.n + ' ' + m.st).join('，')}">${trail}${TEAM.map((m) => `<span class="tl-mem" style="left:${m.x}%;top:${m.y}%;--c:${m.c}"><img src="${m.a}" alt=""><small>${esc(m.n)}</small></span>`).join('')}</div>`;
  const TL = { started: true, chapter: 3, released: new Set(['s1', 's2', 's3']) };
  P.page({
    id: 'play-lead', title: '领队台', area: '玩法', route: '/pages/play/index (leader)', large: false,
    states: ['leader', 'not-started', 'member', 'broadcast', 'verify', 'settle', 'settled'],
    nav: ({ state }) => ({ title: state === 'member' ? '我的队伍' : '领队台', right: [{ icon: 'bubble', label: '队伍频道', on: { push: 'channel-chat', params: { id: 'c1' } } }] }),
    sheets: {
      tlBroadcast: () => `<h4>广播给全队</h4><div class="pad gap12"><div class="chips">${['集合了，快到老码头', '下一章开了', '注意安全，靠右走', '十分钟后结束'].map((t) => `<button>${t}</button>`).join('')}</div><div class="field"><label>内容</label><textarea placeholder="例如：19:50 在老码头 3 号门集合">19:50 在老码头 3 号门集合，等齐了一起开第四章。</textarea></div><button class="btn primary" data-toast="已广播 · 4 人收到">发送广播</button></div>`,
      tlRelease: () => `<h4>放出站点</h4><div class="pad">${['外滩源', '外白渡桥', '老码头', '十六铺', '董家渡'].map((n, i) => ui.cell({ title: `第 ${i + 1} 站 · ${n}`, sub: TL.released.has('s' + (i + 1)) ? '已放出' : '未放出 · 队员看不到', toggle: TL.released.has('s' + (i + 1)) })).join('')}</div>`,
    },
    render: ({ state }) => {
      if (state === 'not-started') return `<div class="pad gap12">${mapHtml()}<div class="op-card"><div class="op-h">还没开局</div><p class="op-p">4 人里 3 人已到集合点。开局后计时开始，第一章对全队放出。</p></div><div class="tl-list op-card">${TEAM.map((m) => `<div class="r"><img src="${m.a}" alt=""><div class="tx"><b>${esc(m.n)}${m.role ? ` · ${m.role}` : ''}</b><span>${esc(m.st)}</span></div><span class="op-tag ${m.st.startsWith('在') ? 'ok' : 'warn'}">${m.st.startsWith('在') ? '已到' : '路上'}</span></div>`).join('')}</div><div class="op-bar"><button class="btn primary" data-busy data-busy-then='{"state":"leader","toast":"已开局 · 第一章对全队放出"}'>开局</button></div></div>`;
      if (state === 'member') return `<div class="pad gap12">${mapHtml()}<div class="op-card"><span class="op-tag ok">第三章 · 老码头的灯</span><p class="op-p" style="margin-top:8px">领队 老周 · 4 人同行。领队放出的站会出现在你的故事里。</p></div><div class="op-card"><b>最新广播</b><p class="op-p">19:50 在老码头 3 号门集合，等齐了一起开第四章。<br><span class="tiny faint">老周 · 2 分钟前</span></p></div><div class="tl-list op-card">${TEAM.map((m) => `<div class="r"><img src="${m.a}" alt=""><div class="tx"><b>${esc(m.n)}${m.role ? ` · ${m.role}` : ''}</b><span>${esc(m.st)}</span></div></div>`).join('')}</div></div>`;
      if (state === 'verify') return `<div class="pad gap12"><div class="op-h">核销门票</div><p class="op-p">扫队员的入场码，或在下面直接确认。</p><div class="tl-list op-card">${TEAM.map((m) => `<div class="r"><img src="${m.a}" alt=""><div class="tx"><b>${esc(m.n)}</b><span>标准票 · ¥39</span></div>${m.tk === '已核销' ? '<span class="op-tag ok">已核销</span>' : '<button class="btn primary small" data-toast="已核销 林野">核销</button>'}</div>`).join('')}</div><div class="op-bar"><button class="btn primary" data-push="play-scan">扫码核销</button></div></div>`;
      if (state === 'settle' || state === 'settled') {
        const done = state === 'settled';
        return `<div class="pad gap12"><div class="op-h">${done ? '已集体结算' : '集体结算'}</div><p class="op-p">${done ? '奖励已发到每个人的漫游护照。' : '结束这一局，按全队进度给每人发奖励。没走完的人会按完成的站数结算。'}</p><div class="op-card"><div class="op-row"><span>全队用时</span><b>1:42:05</b></div><div class="op-row"><span>完成站数</span><b>11 / 12</b></div><div class="op-row"><span>每人奖励</span><b>5 枚城瘾 · 120 城币</b></div><div class="op-row"><span>未完成</span><b>林野 · 差 1 站</b></div></div><div class="op-bar">${done ? '<button class="btn primary" data-push="play-recap">看本局回顾</button>' : '<button class="btn danger" data-dialog=\'{"title":"结束这一局？","msg":"全队计时停下，按当前进度结算，不能撤回。","ok":"结束并结算","danger":true,"then":{"state":"settled"}}\'>结束并结算</button>'}</div></div>`;
      }
      const tiles = [['play', TL.started ? '已开局' : '开局', TL.started ? 'on' : '', { toast: '已开局' }], ['route', '解锁第四章', '', { dialog: { title: '为全队解锁第四章？', msg: '还有 1 人没到老码头。解锁后他也能直接看到第四章。', ok: '解锁', then: { toast: '第四章已对全队解锁' } } }], ['flag', '放出站点', '', { sheet: 'tlRelease' }], ['ticket', '核销门票', '', { state: 'verify' }], ['megaphone', '广播', '', { sheet: 'tlBroadcast' }], ['check', '集体结算', '', { state: 'settle' }]];
      return `<div class="pad gap12">${mapHtml()}<div class="op-card"><div class="between"><b>外滩夜行小队 · 4 人</b><span class="op-tag ok">第三章进行中</span></div><p class="op-p" style="margin-top:6px">黄线是全队的足迹，绿线是你的。林野离站 240 m。</p><button class="btn secondary" data-gp="tn-open" data-tn="team" style="margin-top:10px">开始导航</button></div>
        <div class="tl-grid">${tiles.map(([ic, t, on, act]) => `<button class="${on}" ${ui.attrs(act)} aria-label="${t}">${I(ic, 24)}${t}</button>`).join('')}</div>
        <div class="tl-list op-card">${TEAM.map((m) => `<div class="r"><img src="${m.a}" alt=""><div class="tx"><b>${esc(m.n)}${m.role ? ` · ${m.role}` : ''}</b><span>${esc(m.st)} · 门票${esc(m.tk)}</span></div><button class="glass-btn" aria-label="提醒 ${esc(m.n)}" data-toast="已提醒 ${esc(m.n)}">${I('bell', 18)}</button></div>`).join('')}</div></div>`;
    },
  });

  /* ---------------- sensor kits ---------------- */
  const KITS = [
    ['compass', '指南针', '转到正北，找到钟楼的方向'], ['shake', '摇一摇', '用力摇，把信从瓶里摇出来'], ['quiet', '静默', '保持安静 10 秒，听见老码头的钟'],
    ['steps', '数步数', '沿河走 120 步'], ['facedown', '扣下手机', '把手机扣在桌上 15 秒，像在等一封信'], ['tilt', '翻转卡片', '把手机翻过来，看卡的背面'],
  ];
  const KS = { done: new Set() };
  const kitDone = (k, title) => { KS.done.add(k); buzz([20, 40, 30]); const go = () => P.nav.setState('done'); if (P.seal) P.seal({ glyph: '感', title, sub: '体感小游戏 · 完成' }).then(go); else go(); };
  P.page({
    id: 'play-sensor', title: '体感小游戏', area: '玩法', route: '/pages/playkit/components/*', large: false,
    // denied: owner review pending (state-gap lane, play) — Motion & Fitness access is off; the kit falls back to manual controls
    states: ['list', 'compass', 'shake', 'quiet', 'steps', 'facedown', 'tilt', 'done', 'denied'],
    nav: ({ state }) => ({ title: state === 'list' || state === 'denied' ? '体感小游戏' : (KITS.find((k) => k[0] === state) || ['', '完成'])[1] }),
    render: ({ state }) => {
      if (state !== 'denied' && state !== 'done' && state !== 'list' && !KITS.find((k) => k[0] === state)) state = 'list';
      if (state === 'denied') return `<div style="padding-top:60px">${ui.empty({ icon: 'lock', title: '动作与健身权限未开启', detail: '指南针、摇一摇和数步数要读手机的传感器。可以去设置里打开，也可以先用手动操作玩', action: { label: '改用手动操作', on: { state: 'list' } } })}</div>`;
      if (state === 'list') return `<div class="pad gap12"><p class="op-p">用手机解题：方向、晃动、声音、步数</p><div class="sk-kits">${KITS.map(([k, t, d]) => `<button class="${KS.done.has(k) ? 'done' : ''}" data-state="${k}">${t}<small>${d}</small></button>`).join('')}</div></div>`;
      if (state === 'done') return `<div class="pad gap12" style="text-align:center;padding-top:60px"><div style="font-size:64px" aria-hidden="true">✓</div><div class="op-h">这一关过了</div><p class="op-p">线索已放进本局线索。</p><div class="op-bar"><button class="btn primary" data-state="list">再玩一个</button><button class="btn secondary" data-push="play-session" data-pstate="story">回到故事</button></div></div>`;
      const kit = KITS.find((k) => k[0] === state);
      const head = `<div class="op-card"><b>${kit[1]}</b><p class="op-p" style="margin-top:4px">${kit[2]}</p></div>`;
      const stage = {
        compass: `<div class="sk-stage"><div class="sk-dial" data-sk-dial style="transform:rotate(130deg)" role="slider" aria-label="当前朝向" aria-valuemin="0" aria-valuemax="359" aria-valuenow="130" tabindex="0">${['北', '东', '南', '西'].map((d, i) => `<span style="transform:translate(-50%,-50%) rotate(${i * 90}deg) translateY(-104px) rotate(${-i * 90}deg)">${d}</span>`).join('')}<span class="sk-target" style="top:auto;bottom:10px">钟楼</span></div><div class="sk-needle" aria-hidden="true"></div></div><div class="op-card" role="status" data-sk-read>朝向 230° · 离目标还差 130°</div><div class="between"><button class="btn secondary" style="width:48%" data-sk-turn="-30">向左转</button><button class="btn secondary" style="width:48%" data-sk-turn="30">向右转</button></div>`,
        shake: `<div class="sk-stage"><div class="sk-ball" data-sk-ball aria-hidden="true"></div></div><div class="sk-meter" role="progressbar" aria-label="摇晃进度" aria-valuenow="0"><i data-sk-m style="width:0%"></i></div><button class="btn primary" data-sk-shake>摇（连点）</button>`,
        quiet: `<div class="sk-stage"><div class="sk-wave" data-sk-wave aria-hidden="true">${Array.from({ length: 16 }).map(() => '<i style="height:20px"></i>').join('')}</div></div><div class="op-card" role="status" data-sk-q>保持安静 · 10</div><button class="btn primary" data-sk-hold>按住保持安静</button>`,
        steps: `<div class="sk-stage"><div><div class="sk-steps" data-sk-n role="status" aria-live="polite">0</div><div class="muted" style="text-align:center">/ 120 步</div></div></div><button class="btn primary" data-sk-walk>走几步（模拟）</button>`,
        facedown: `<div class="sk-stage" style="perspective:800px"><div class="sk-phone" data-sk-phone aria-hidden="true">${I('phone', 40)}</div></div><div class="op-card" role="status" data-sk-f>把手机扣下 · 15 秒</div><button class="btn primary" data-sk-down>扣下手机（模拟）</button>`,
        tilt: `<div class="sk-stage" style="perspective:900px"><div class="sk-card" data-sk-card style="background-image:url(assets/fe-night.jpg)"><div class="back">印</div></div></div><button class="btn primary" data-sk-flip>翻转手机（模拟）</button>`,
      }[state];
      return `<div class="pad gap12">${head}${stage}</div>`;
    },
    bind: (root, ctx) => {
      const s = ctx.state;
      if (s === 'compass') { let h = 130; const dial = root.querySelector('[data-sk-dial]'); const rd = root.querySelector('[data-sk-read]');
        const upd = () => { dial.style.transform = `rotate(${h}deg)`; const head = ((360 - h) % 360 + 360) % 360; const off = Math.abs(((head - 0 + 540) % 360) - 180); rd.textContent = off < 10 ? '朝向正北 · 对准钟楼了' : `朝向 ${head}° · 离目标还差 ${Math.round(off)}°`; dial.setAttribute('aria-valuenow', head); if (off < 10) { buzz(15); setTimeout(() => kitDone('compass', '找到钟楼的方向'), 500); } };
        root.querySelectorAll('[data-sk-turn]').forEach((b) => b.addEventListener('click', () => { h += +b.dataset.skTurn; upd(); })); }
      if (s === 'shake') { let v = 0; const m = root.querySelector('[data-sk-m]'); const ball = root.querySelector('[data-sk-ball]');
        root.querySelector('[data-sk-shake]').addEventListener('click', () => { v = Math.min(100, v + 14); m.style.width = v + '%'; m.parentNode.setAttribute('aria-valuenow', v); ball.classList.remove('shake'); void ball.offsetWidth; ball.classList.add('shake'); buzz(10); if (v >= 100) kitDone('shake', '信摇出来了'); }); }
      if (s === 'quiet') { const bars = [...root.querySelectorAll('[data-sk-wave] i')]; const q = root.querySelector('[data-sk-q]'); let n = 10, t = null, loud = null;
        loud = setInterval(() => { if (!root.isConnected) { clearInterval(loud); return; } bars.forEach((b) => { b.style.height = (t ? 6 + Math.random() * 10 : 20 + Math.random() * 110) + 'px'; }); }, 160);
        const b = root.querySelector('[data-sk-hold]');
        b.addEventListener('pointerdown', () => { t = setInterval(() => { n -= 1; q.textContent = `保持安静 · ${n}`; if (n <= 0) { clearInterval(t); clearInterval(loud); kitDone('quiet', '听见了钟声'); } }, 1000); });
        ['pointerup', 'pointerleave'].forEach((ev) => b.addEventListener(ev, () => { if (t && n > 0) { clearInterval(t); t = null; n = 10; q.textContent = '有声音，重新开始 · 10'; } })); }
      if (s === 'steps') { let n = 0; const el = root.querySelector('[data-sk-n]'); root.querySelector('[data-sk-walk]').addEventListener('click', () => { const to = Math.min(120, n + 24); const a = n; const t0 = performance.now(); const step = (now) => { const p = Math.min(1, (now - t0) / 500); el.textContent = Math.round(a + (to - a) * p); if (p < 1) requestAnimationFrame(step); }; requestAnimationFrame(step); n = to; buzz(8); if (n >= 120) setTimeout(() => kitDone('steps', '沿河走完 120 步'), 600); }); }
      if (s === 'facedown') { const ph = root.querySelector('[data-sk-phone]'); const f = root.querySelector('[data-sk-f]'); root.querySelector('[data-sk-down]').addEventListener('click', (e) => { ph.classList.add('down'); e.target.disabled = true; let n = 15; const t = setInterval(() => { if (!root.isConnected) { clearInterval(t); return; } n -= 1; f.textContent = `等信中 · ${n}`; if (n <= 10) { clearInterval(t); f.textContent = '信到了'; kitDone('facedown', '等到一封信'); } }, reduce() ? 200 : 600); }); }
      if (s === 'tilt') { const c = root.querySelector('[data-sk-card]'); root.querySelector('[data-sk-flip]').addEventListener('click', () => { c.style.transform = 'rotateY(180deg)'; buzz(15); setTimeout(() => kitDone('tilt', '看见卡的背面'), 900); }); }
    },
  });
})(window.Proto);
