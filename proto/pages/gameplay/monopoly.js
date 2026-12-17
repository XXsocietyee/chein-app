/* gameplay · 城市大富翁 (City Monopoly) — app only. Rebuilt 12-12 on the owner-approved v9+ design:
   tilted LIGHT street map with a nav camera; shops = photo tiles under red-white awnings (all shops red); owner avatar
   badge + houses/hotel on the awning; 机会格 = warm-gold star; me = purple core with breathing glow; far shops = dots;
   names under pins; rent = tappable gold coin bubble over own shops; WHITE pop-up cards (only the dice roll and the deed
   reveal are full-screen black); the bottom has ONLY one round camera button (gold within 40 m = 拍照打卡 / open own shop,
   otherwise a plain photo); tapping a shop opens an Apple-Maps-style place card with 路线; top-left is just the title;
   settings gear top-right with 在地图上显示我的状态.
   Economy: visitor pays rent (coins destroyed, the system pays the holder), visitor earns 声望; no daily tolls (tolls only
   in the weekly 城市局); buyout = an offer the holder accepts within 24 h; 7 days without a visit → 风化 (rent halved),
   15 days → released; the owner's arrival refreshes. NO fog on this map. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const IMG = (k) => `assets/gameplay/${k}.jpg`;
  const LV = ['空地', '一栋房', '两栋房', '三栋房', '酒店']; const MULT = [1, 1.5, 2.2, 3, 4.5];
  const M = (P.data.mono = P.data.mono || {
    bal: 1286, rep: 42, repLv: 2, sel: 2, me: { x: 47, y: 58 }, showMe: true, cam: { x: 0, y: 0 }, roll: null, offer: null,
    shops: [
      { id: 's1', n: '老麦咖啡馆', t: '咖啡', x: 38, y: 50, own: null, lv: 0, img: 'ch-9914611', m: 28, price: 120, base: 5 },
      { id: 's2', n: '老街炸串', t: '小吃', x: 64, y: 40, own: null, lv: 0, img: 'ch-9914612', m: 90, price: 60, base: 3 },
      { id: 's3', n: '转角奶茶', t: '饮品', x: 55, y: 66, own: '小周', ownAv: 'assets/member/memoji-3.webp', lv: 1, img: 'cover-9914301', m: 36, price: 120, base: 5, days: 2 },
      { id: 's4', n: '梧桐书店', t: '书店', x: 76, y: 56, own: '阿兰', ownAv: 'assets/member/memoji-2.webp', lv: 3, img: 'cover-9913601', m: 320, price: 160, base: 6, days: 1 },
      { id: 's5', n: '巷子面馆', t: '餐厅', x: 28, y: 70, own: 'me', lv: 2, img: 'cover-9914001', m: 60, price: 120, base: 5, days: 6, rent: 26 },
      { id: 's6', n: '武康大楼', t: '地标', x: 70, y: 80, own: 'me', lv: 4, img: 'cover-9914601', m: 1200, price: 400, base: 12, days: 9, rent: 54 },
      { id: 'c1', n: '机会格', t: '机会', x: 46, y: 36, chance: true, m: 200 },
      { id: 's7', n: '湖南路 105 号', t: '里弄', x: 86, y: 26, own: null, lv: 0, img: 'ch-9914613', m: 480, price: 240, base: 8, far: true },
      { id: 's8', n: '安福路面包', t: '烘焙', x: 14, y: 30, own: '林林', lv: 1, img: 'cover-9913301', m: 640, price: 120, base: 5, far: true },
      { id: 's9', n: '永康路酒馆', t: '酒吧', x: 90, y: 72, own: null, lv: 0, img: 'cover-9914301', m: 900, price: 120, base: 5, far: true },
    ],
    ledger: [['Mika', '巷子面馆', 26, '刚刚'], ['阿兰', '武康大楼', 54, '10:12'], ['林林', '巷子面馆', 26, '09:40'], ['小周', '武康大楼', 54, '昨天']],
    wall: [['Mika', '面很好吃，老板人超好', '2 小时前'], ['阿兰', '下雨天来最舒服', '昨天']],
    rank: [['阿兰', 'assets/member/memoji-2.webp', 3420, 7], ['我', 'assets/avatar.jpg', 2860, 6], ['小周', 'assets/member/memoji-3.webp', 2410, 5], ['林林', 'assets/member/memoji-1.webp', 1980, 4], ['Mika', 'assets/member/memoji-2.webp', 1220, 2]],
  });
  const shop = (id) => M.shops.find((s) => s.id === id) || M.shops[0];
  const cur = () => (typeof M.sel === 'string' ? shop(M.sel) : M.shops[M.sel] || M.shops[0]);
  const mine = () => M.shops.filter((s) => s.own === 'me');
  const weathered = (s) => (s.days || 0) >= 7;
  const rentOf = (s) => Math.round((s.base || 5) * MULT[s.lv || 0] * (weathered(s) ? 0.5 : 1));
  const coin = (n) => `<span class="mono9-c">✦</span>${n}`;
  const near = () => M.shops.filter((s) => !s.chance && s.m <= 40).sort((a, b) => a.m - b.m)[0];
  const dist = (m) => (m >= 1000 ? (m / 1000).toFixed(1) + ' 公里' : m + ' m');

  /* ---------------- styles ---------------- */
  if (!document.getElementById('mono9-css')) {
    const st = document.createElement('style'); st.id = 'mono9-css';
    st.textContent = `
.mono9{position:absolute;inset:0;overflow:hidden;background:#0e1218;color:#1C1C1E;touch-action:none}
.mono9-persp{position:absolute;inset:-10% -20% -6%;perspective:900px;perspective-origin:50% 30%}
.mono9-plane{position:absolute;inset:0;transform-origin:50% 60%;transform:rotateX(38deg) translate3d(var(--cx,0px),var(--cy,0px),0) scale(1.08);transition:transform .9s cubic-bezier(.22,.8,.2,1);background:url(assets/gameplay/map-9914601-dark.jpg) center/cover;box-shadow:inset 0 0 120px rgba(0,0,0,.45)}
.mono9-plane::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(8,10,14,.72),rgba(8,10,14,.15) 42%,rgba(8,10,14,.35))}
.mono9-pin{position:absolute;transform:translate(-50%,-100%) rotateX(-38deg);transform-origin:50% 100%;cursor:pointer;display:flex;flex-direction:column;align-items:center;z-index:2}
.mono9-pin .lbl{margin-top:4px;font:700 12px var(--sys);color:#F4F6FA;white-space:nowrap;text-shadow:0 1px 2px #000,0 0 6px rgba(0,0,0,.8)}
.mono9-tile{position:relative;width:52px;height:58px;border-radius:8px;background:#fff;box-shadow:0 6px 14px rgba(0,0,0,.22);overflow:hidden;transition:transform .35s cubic-bezier(.3,1.3,.5,1)}
.mono9-pin.sel .mono9-tile{transform:scale(1.18)}
.mono9-tile .awn{position:absolute;left:0;right:0;top:0;height:17px;background:repeating-linear-gradient(90deg,#E5484D 0 8px,#fff 8px 16px);-webkit-mask:radial-gradient(circle 4px at 4px 100%,transparent 3.6px,#000 4px) 0 0/8px 100% repeat-x;mask:radial-gradient(circle 4px at 4px 100%,transparent 3.6px,#000 4px) 0 0/8px 100% repeat-x;z-index:2}
.mono9-tile .ph{position:absolute;left:3px;right:3px;top:14px;bottom:3px;border-radius:8px;background:center/cover #ddd}
.mono9-houses{position:absolute;left:0;right:0;top:-1px;display:flex;justify-content:center;gap:2px;z-index:3}
.mono9-houses i{width:8px;height:8px;background:#30A14E;clip-path:polygon(50% 0,100% 45%,100% 100%,0 100%,0 45%);border-radius:1px}
.mono9-houses i.hotel{width:16px;background:#D70015;clip-path:none;border-radius:2px}
.mono9-ownav{position:absolute;right:-6px;bottom:-6px;width:22px;height:22px;border-radius:50%;border:2px solid #fff;background:center/cover #ccc;z-index:4;box-shadow:0 2px 6px rgba(0,0,0,.25)}
.mono9-pin.weather .ph{filter:grayscale(.75) sepia(.25)}
.mono9-rent{position:absolute;top:-30px;left:50%;transform:translateX(-50%);height:24px;padding:0 8px 0 4px;border-radius:12px;background:linear-gradient(#FFE08A,#F2B705);color:#5A3B00;font:800 12px var(--sys);display:flex;align-items:center;gap:4px;box-shadow:0 4px 10px rgba(242,183,5,.45);animation:mono9bob 2.4s ease-in-out infinite;z-index:5;border:0;cursor:pointer}
.mono9-rent b{width:16px;height:16px;border-radius:50%;background:#F6C544;border:1.5px solid #B07D00;display:grid;place-items:center;font-size:12px}
@keyframes mono9bob{50%{transform:translate(-50%,-4px)}}
.mono9-star{width:40px;height:40px;border-radius:50%;background:radial-gradient(circle at 35% 30%,#FFE9A8,#F2B705);display:grid;place-items:center;color:#fff;box-shadow:0 0 0 4px rgba(242,183,5,.25),0 6px 14px rgba(0,0,0,.2);font-size:20px}
.mono9-dot{width:12px;height:12px;border-radius:50%;background:#E5484D;border:2px solid #fff;box-shadow:0 2px 4px rgba(0,0,0,.25)}
.mono9-me{position:absolute;transform:translate(-50%,-50%) rotateX(-38deg);z-index:3;width:18px;height:18px;border-radius:50%;background:#7B5BD6;border:3px solid #fff;box-shadow:0 2px 8px rgba(123,91,214,.6)}
.mono9-me::before{content:"";position:absolute;inset:-16px;border-radius:50%;background:rgba(123,91,214,.28);animation:mono9breath 2.6s ease-in-out infinite}
@keyframes mono9breath{0%,100%{transform:scale(.55);opacity:.9}50%{transform:scale(1.15);opacity:.25}}
.mono9-top{position:absolute;left:16px;right:16px;top:54px;z-index:6;display:flex;align-items:flex-start;justify-content:space-between}
.mono9-title{font:800 24px var(--sysd);color:#1C1C1E;letter-spacing:.5px;background:none;border:0;padding:0;cursor:pointer}
.mono9-stats{display:flex;gap:6px;margin-top:6px}
.mono9-chip{height:28px;padding:0 10px;border-radius:12px;background:rgba(255,255,255,.86);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);font:700 12px var(--sys);display:inline-flex;align-items:center;gap:4px;color:#1C1C1E;border:0;box-shadow:0 2px 8px rgba(0,0,0,.08);cursor:pointer}
.mono9-c{color:#E0A100;font-weight:900}
.mono9-gear{width:44px;height:44px;border-radius:22px;border:0;background:rgba(255,255,255,.86);backdrop-filter:blur(20px);display:grid;place-items:center;color:#1C1C1E;cursor:pointer;box-shadow:0 2px 8px rgba(0,0,0,.1)}
.mono9-camwrap{position:absolute;left:0;right:0;bottom:36px;z-index:6;display:flex;flex-direction:column;align-items:center;gap:8px;pointer-events:none}
.mono9-cam{pointer-events:auto;width:76px;height:76px;border-radius:50%;border:5px solid rgba(255,255,255,.9);background:#fff;display:grid;place-items:center;color:#1C1C1E;cursor:pointer;box-shadow:0 10px 24px rgba(0,0,0,.25);transition:transform .25s cubic-bezier(.3,1.4,.5,1),background .3s}
.mono9-cam:active{transform:scale(.9)}
.mono9-cam.gold{background:radial-gradient(circle at 35% 30%,#FFE9A8,#F2B705);border-color:#fff;color:#5A3B00;animation:mono9pulse 2s ease-in-out infinite}
@keyframes mono9pulse{50%{box-shadow:0 0 0 10px rgba(242,183,5,.18),0 10px 24px rgba(0,0,0,.25)}}
.mono9-camlbl{pointer-events:auto;font:700 13px var(--sys);color:#1C1C1E;background:rgba(255,255,255,.9);padding:6px 12px;border-radius:12px;box-shadow:0 2px 8px rgba(0,0,0,.08)}
.mono9-scrim{position:absolute;inset:0;z-index:8;background:rgba(0,0,0,.18)}
.mono9-card{position:absolute;left:10px;right:10px;bottom:16px;z-index:9;background:#fff;color:#1C1C1E;border-radius:28px;box-shadow:0 20px 50px rgba(0,0,0,.25);max-height:80%;overflow:auto;animation:mono9up .42s cubic-bezier(.2,.9,.25,1.05)}
@keyframes mono9up{from{transform:translateY(40px);opacity:0}}
.mono9-card .hero{height:150px;background:center/cover #ddd;position:relative}
.mono9-card .hero .awn{position:absolute;left:0;right:0;bottom:-1px;height:16px;background:repeating-linear-gradient(90deg,#E5484D 0 12px,#fff 12px 24px);-webkit-mask:radial-gradient(circle 6px at 6px 100%,transparent 5.6px,#000 6px) 0 0/12px 100% repeat-x;mask:radial-gradient(circle 6px at 6px 100%,transparent 5.6px,#000 6px) 0 0/12px 100% repeat-x}
.mono9-x{position:absolute;top:12px;right:12px;width:32px;height:32px;border-radius:16px;border:0;background:rgba(0,0,0,.45);color:#fff;display:grid;place-items:center;cursor:pointer;z-index:2}
.mono9-card .bd{padding:14px 18px 20px}
.mono9-card h3{margin:0;font:800 20px var(--sysd)}
.mono9-card .sub{color:#6E6E73;font-size:13px;margin-top:2px}
.mono9-acts{display:flex;gap:8px;margin:14px 0 6px}
.mono9-acts button{flex:1;height:52px;border-radius:12px;border:0;background:#F2F2F7;color:#1C1C1E;font:600 13px var(--sys);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:2px;cursor:pointer}
.mono9-acts button.blue{background:#0A84FF;color:#fff}
.mono9-acts button.gold{background:linear-gradient(#FFE08A,#F2B705);color:#5A3B00}
.mono9-row{display:flex;align-items:center;justify-content:space-between;padding:11px 0;border-top:.5px solid #E5E5EA;font-size:15px}
.mono9-row span{color:#6E6E73}
.mono9-owner{display:flex;align-items:center;gap:10px;padding:10px 12px;border-radius:12px;background:#F2F2F7;margin-top:10px}
.mono9-owner img{width:34px;height:34px;border-radius:50%;object-fit:cover}
.mono9-btn{width:100%;height:52px;border-radius:28px;border:0;font:600 15px var(--sys);cursor:pointer;margin-top:10px}
.mono9-btn.dark{background:#1C1C1E;color:#fff}.mono9-btn.lite{background:#F2F2F7;color:#1C1C1E}.mono9-btn.goldb{background:linear-gradient(#FFE08A,#F2B705);color:#5A3B00}
.mono9-black{position:absolute;inset:0;z-index:12;background:#000;color:#fff;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:24px;text-align:center;animation:mono9fade .3s ease}
@keyframes mono9fade{from{opacity:0}}
.mono9-odds{display:flex;gap:3px;margin:16px 0 6px;width:100%}
.mono9-odds i{flex:1;height:22px;border-radius:4px;background:#3A3A3C}.mono9-odds i.w{background:#F2B705}
.mono9-deed{width:270px;background:#FFFDF6;color:#1C1C1E;border-radius:16px;overflow:hidden;box-shadow:0 30px 60px rgba(242,183,5,.25);animation:mono9deed .9s cubic-bezier(.2,1.1,.3,1)}
@keyframes mono9deed{0%{transform:rotateY(90deg) scale(.6)}60%{transform:rotateY(-8deg) scale(1.03)}100%{transform:none}}
.mono9-deed .band{background:#E5484D;color:#fff;padding:12px;font:800 13px var(--sys);letter-spacing:2px}
.mono9-deed .ph{height:120px;background:center/cover}
.mono9-deed .rows{padding:12px 16px;font-size:13px;text-align:left}
.mono9-deed .rows div{display:flex;justify-content:space-between;padding:4px 0;border-bottom:.5px dashed #ddd}
.mono9-list{position:absolute;inset:0;z-index:7;background:#F2F2F7;color:#1C1C1E;overflow:auto;padding:100px 16px 40px}
.mono9-list h2{font:800 28px var(--sysd);margin:0 0 4px}
.mono9-li{display:flex;gap:12px;align-items:center;background:#fff;border-radius:16px;padding:12px;margin-bottom:10px}
.mono9-li .im{width:52px;height:52px;border-radius:12px;background:center/cover #ddd;flex:0 0 auto;border-top:5px solid #E5484D}
.mono9-li .tx{flex:1;min-width:0}.mono9-li b{display:block}.mono9-li small{color:#6E6E73}
.mono9-tag{display:inline-block;font:700 12px var(--sys);padding:2px 7px;border-radius:8px;background:#FFF4D6;color:#8A5A00;margin-left:4px}
.mono9-tag.red{background:#FFE5E7;color:#C2002E}
.mono9-back{position:absolute;left:16px;top:56px;z-index:8;width:44px;height:44px;border-radius:22px;border:0;background:#fff;display:grid;place-items:center;color:#1C1C1E;box-shadow:0 2px 8px rgba(0,0,0,.1);cursor:pointer}
.mono9-sw{width:51px;height:31px;border-radius:16px;border:0;background:#E5E5EA;position:relative;cursor:pointer;flex:0 0 auto}
.mono9-sw::after{content:"";position:absolute;top:2px;left:2px;width:27px;height:27px;border-radius:50%;background:#fff;box-shadow:0 2px 4px rgba(0,0,0,.2);transition:transform .3s cubic-bezier(.3,1.3,.5,1)}
.mono9-sw.on{background:#34C759}.mono9-sw.on::after{transform:translateX(20px)}
.mono9-rank{display:flex;align-items:center;gap:10px;padding:10px 0;border-top:.5px solid #E5E5EA}
.mono9-rank .n{width:22px;font:800 15px var(--sys);text-align:center}
.mono9-rank img{width:34px;height:34px;border-radius:50%}
.mono9-share{background:linear-gradient(160deg,#FFF6E0,#FFE3E5);border-radius:22px;padding:18px;margin-top:14px;position:relative;overflow:hidden}
.mono9-share::before{content:"";position:absolute;left:0;right:0;top:0;height:14px;background:repeating-linear-gradient(90deg,#E5484D 0 10px,#fff 10px 20px)}
@media (prefers-reduced-motion:reduce){.mono9-plane{transition:none}.mono9-rent,.mono9-me::before,.mono9-cam.gold{animation:none}}
`;
    document.head.appendChild(st);
  }

  /* ---------------- map ---------------- */
  function pinHtml(s) {
    const i = M.shops.indexOf(s); const sel = cur() === s;
    const lbl = `<span class="lbl">${esc(s.n)}</span>`;
    if (s.chance) return `<div class="mono9-pin${sel ? ' sel' : ''}" style="left:${s.x}%;top:${s.y}%" data-gp="mono-pin" data-i="${i}" role="button" aria-label="机会格，距你 ${dist(s.m)}"><div class="mono9-star">★</div>${lbl}</div>`;
    if (s.far) return `<div class="mono9-pin" style="left:${s.x}%;top:${s.y}%" data-gp="mono-pin" data-i="${i}" role="button" aria-label="${esc(s.n)}，${s.own ? (s.own === 'me' ? '你的店' : s.own + '的店') : '空店'}，距你 ${dist(s.m)}"><div class="mono9-dot"></div>${lbl}</div>`;
    const houses = s.own ? (s.lv >= 4 ? '<i class="hotel"></i>' : Array.from({ length: s.lv }, () => '<i></i>').join('')) : '';
    const av = s.own && s.own !== 'me' ? `<span class="mono9-ownav" style="background-image:url(${s.ownAv || 'assets/member/memoji-1.webp'})"></span>` : s.own === 'me' ? '<span class="mono9-ownav" style="background-image:url(assets/avatar.jpg)"></span>' : '';
    const rent = s.own === 'me' && s.rent ? `<button class="mono9-rent" data-gp="mono-collect" data-i="${i}" aria-label="收取租金 ${s.rent} 城币"><b>✦</b>+${s.rent}</button>` : '';
    return `<div class="mono9-pin${sel ? ' sel' : ''}${weathered(s) ? ' weather' : ''}" style="left:${s.x}%;top:${s.y}%" data-gp="mono-pin" data-i="${i}" role="button" aria-label="${esc(s.n)}，${s.own ? (s.own === 'me' ? '你的店' : s.own + '的店') + '，' + LV[s.lv] : '空店，可以占'}，距你 ${dist(s.m)}${weathered(s) ? '，已风化' : ''}">${rent}<div class="mono9-tile"><span class="awn"></span><span class="mono9-houses">${houses}</span><span class="ph" style="background-image:url(${IMG(s.img)})"></span></div>${av}${lbl}</div>`;
  }
  const board = () => `<div class="mono9-persp"><div class="mono9-plane" style="--cx:${M.cam.x}px;--cy:${M.cam.y}px">${M.shops.map(pinHtml).join('')}${M.showMe ? `<span class="mono9-me" style="left:${M.me.x}%;top:${M.me.y}%" aria-label="我的位置"></span>` : ''}</div></div>`;
  const top = () => `<div class="mono9-top"><div><button class="mono9-title" data-back aria-label="城市大富翁，返回">城市大富翁</button><div class="mono9-stats"><button class="mono9-chip" data-state="rent">${coin(M.bal.toLocaleString())}</button><button class="mono9-chip" data-state="my-shops">🏠 ${mine().length}</button><button class="mono9-chip" data-state="season">声望 ${M.rep}</button></div></div><button class="mono9-gear" data-state="settings" aria-label="设置">${I('gear', 21)}</button></div>`;
  function camBtn() {
    const n = near();
    const own = n && n.own === 'me';
    const label = n ? (own ? `打开我的店 · ${n.n}` : `拍照打卡 · ${n.n} ${n.m} m`) : '拍张照片';
    return `<div class="mono9-camwrap"><span class="mono9-camlbl" aria-hidden="true">${esc(label)}</span><button class="mono9-cam${n ? ' gold' : ''}" data-gp="mono-cam" aria-label="${esc(label)}">${I('camera', 30)}</button></div>`;
  }
  const close = '<button class="mono9-x" data-state="normal" aria-label="关闭">' + I('xmark', 14) + '</button>';
  function placeCard(s) {
    const own = s.own === 'me'; const rival = s.own && !own;
    const head = `<div class="hero" style="background-image:url(${IMG(s.img)})">${close}<span class="awn"></span></div>`;
    const ownerRow = s.own ? `<div class="mono9-owner"><img src="${own ? 'assets/avatar.jpg' : s.ownAv || 'assets/member/memoji-1.webp'}" alt=""><div style="flex:1"><b>${own ? '你的店' : esc(s.own) + ' 的店'}</b><div class="sub">${LV[s.lv]} · 租金 ✦${rentOf(s)}${weathered(s) ? ' · 已风化，租金减半' : ''}</div></div>${own ? '' : `<span class="mono9-tag">${s.days ? s.days + ' 天前有人到访' : '今天有人到访'}</span>`}</div>` : `<div class="mono9-owner"><span style="font-size:20px">🏪</span><div style="flex:1"><b>还没有主人</b><div class="sub">到店拍照打卡并停留 60 秒，就归你</div></div></div>`;
    const acts = `<div class="mono9-acts"><button class="blue" data-gp="mono-route" aria-label="路线">${I('route', 20)}路线</button>${rival ? `<button class="gold" data-state="challenge">${I('star', 20)}挑战</button><button data-state="buyout">${I('bag', 20)}收购报价</button>` : own ? `<button data-gp="mono-up" data-i="${M.shops.indexOf(s)}">${I('plus', 20)}加盖</button><button data-state="wall">${I('bubble', 20)}留言墙</button>` : `<button data-state="wall">${I('bubble', 20)}留言墙</button><button data-gp="mono-share">${I('share', 20)}分享</button>`}</div>`;
    const rows = `<div class="mono9-row"><span>距离</span><b>${dist(s.m)} · 步行 ${Math.max(1, Math.round(s.m / 80))} 分钟</b></div><div class="mono9-row"><span>${s.own ? '到访租金' : '占店价'}</span><b>${s.own ? coin(rentOf(s)) : coin(s.price)}</b></div><div class="mono9-row"><span>今日到访</span><b>${3 + (s.lv || 0) * 2} 人</b></div>${own ? `<div class="mono9-row"><span>风化</span><b>${weathered(s) ? '已风化 · 15 天无人到访会被收回' : (7 - (s.days || 0)) + ' 天后风化'}</b></div>` : ''}`;
    return `${head}<div class="bd"><h3>${esc(s.n)}</h3><div class="sub">${esc(s.t)} · ${dist(s.m)} · 营业中</div>${ownerRow}${acts}${rows}${s.m <= 40 ? `<button class="mono9-btn goldb" data-gp="mono-cam">${own ? '打开我的店' : s.own ? '拍照打卡 · 付租金 ✦' + rentOf(s) : '拍照打卡 · 占下这家店'}</button>` : `<button class="mono9-btn lite" data-gp="mono-route">走过去 · 40 m 内才能打卡</button>`}</div>`;
  }

  P.page({
    id: 'monopoly', title: '城市大富翁', area: '玩法', route: null, large: false,
    states: ['normal', 'place', 'place-mine', 'place-rival', 'claim', 'deed', 'pay', 'challenge', 'dice', 'dice-win', 'dice-lose', 'chance', 'buyout', 'buyout-sent', 'offer-in', 'wall', 'settings', 'privacy-off', 'my-shops', 'rent', 'weekly', 'season', 'season-end', 'list', 'loading', 'empty', 'unavailable'],
    nav: false,
    render: ({ state }) => {
      if (state === 'privacy-off') M.showMe = false;
      if (state === 'place-mine') M.sel = 's5';
      if (state === 'place-rival' || state === 'challenge' || state === 'buyout' || state === 'buyout-sent') { if (!cur().own || cur().own === 'me') M.sel = 's3'; }
      if (state === 'place') M.sel = 's1';
      const s = cur();
      if (state === 'loading') return `<div class="mono9"><div class="sk" style="position:absolute;inset:0;border-radius:0;opacity:.25"></div>${top()}</div>`;
      if (state === 'unavailable') return `<div class="mono9" style="display:grid;place-items:center"><div style="padding:24px;text-align:center"><div style="font-size:40px">🏙️</div><h3>城市大富翁暂未在这座城开放</h3><p style="color:#6E6E73">先去城市定向或自由探索看看。</p><button class="mono9-btn dark" data-back>返回</button></div></div>`;
      if (state === 'empty') return `<div class="mono9"><div class="mono9-persp"><div class="mono9-plane"></div></div>${top()}<div class="mono9-card"><div class="bd" style="text-align:center"><h3>附近 3 公里还没有棋盘店</h3><p class="sub">换个街区，或请喜欢的店加入城瘾。</p><button class="mono9-btn dark" data-push="city-picker">选择街区</button></div></div></div>`;
      if (['my-shops', 'rent', 'weekly', 'season', 'season-end', 'list', 'settings'].includes(state)) return listView(state);
      let overlay = '';
      if (['place', 'place-mine', 'place-rival', 'wall', 'buyout', 'buyout-sent', 'pay', 'offer-in'].includes(state)) {
        let body = placeCard(s);
        if (state === 'wall') body = `<div class="bd" style="padding-top:18px">${close}<h3>留言墙 · ${esc(s.n)}</h3><div class="sub">声望 Lv1 解锁文字留言，Lv2 可以贴照片</div>${M.wall.map(([n, t, w]) => `<div class="mono9-row" style="align-items:flex-start"><div><b>${esc(n)}</b><div style="margin-top:2px">${esc(t)}</div></div><span>${w}</span></div>`).join('')}<input aria-label="写一句留言" placeholder="写一句留言…" style="width:100%;height:46px;border-radius:12px;border:0;background:#F2F2F7;padding:0 14px;font:15px var(--sys);margin-top:10px"><button class="mono9-btn dark" data-gp="mono-post">贴上墙</button></div>`;
        if (state === 'buyout') body = `<div class="bd" style="padding-top:18px">${close}<h3>向 ${esc(s.own)} 发收购报价</h3><div class="sub">报价 24 小时内有效，对方接受后过户。被拒绝或过期，城币原路退回。</div><div class="mono9-row"><span>当前租金</span><b>${coin(rentOf(s))} / 次</b></div><div class="mono9-row"><span>建议报价</span><b>${coin(s.price * 2)}</b></div><div style="display:flex;gap:8px;margin-top:12px">${[1.5, 2, 3].map((k, j) => `<button class="mono9-chip" style="flex:1;justify-content:center;height:44px;${j === 1 ? 'background:#1C1C1E;color:#fff' : ''}" data-toast="报价 ✦${Math.round(s.price * k)}">${coin(Math.round(s.price * k))}</button>`).join('')}</div><p class="sub" style="margin-top:10px">需要声望 Lv2 · 你现在 Lv${M.repLv}</p><button class="mono9-btn dark" data-state="buyout-sent">发出报价</button></div>`;
        if (state === 'buyout-sent') body = `<div class="bd" style="padding-top:18px;text-align:center">${close}<div style="font-size:42px">📨</div><h3>报价已发出</h3><p class="sub">${esc(s.own)} 有 24 小时决定。${coin(s.price * 2)} 已冻结，拒绝或过期会退回。</p><button class="mono9-btn lite" data-state="normal">回到地图</button></div>`;
        if (state === 'offer-in') body = `<div class="bd" style="padding-top:18px">${close}<h3>小周想收购 巷子面馆</h3><div class="sub">报价 ${coin(360)} · 23 小时内有效</div><div class="mono9-row"><span>你的租金收入</span><b>${coin(rentOf(shop('s5')))} / 次 · 本周 ✦182</b></div><div style="display:flex;gap:8px"><button class="mono9-btn lite" data-gp="mono-offer" data-k="no">拒绝</button><button class="mono9-btn dark" data-gp="mono-offer" data-k="yes">接受 · 过户</button></div></div>`;
        if (state === 'pay') body = `<div class="bd" style="padding-top:18px;text-align:center">${close}<div style="font-size:42px">🧾</div><h3>打卡成功 · ${esc(s.n)}</h3><p class="sub">你付了租金 ${coin(rentOf(s))}，这笔城币会被销毁，系统付给店主同样的数目。</p><div class="mono9-row"><span>声望</span><b>+3 · 现在 ${M.rep}</b></div><button class="mono9-btn dark" data-state="normal">好的</button></div>`;
        overlay = `<div class="mono9-scrim" data-state="normal"></div><div class="mono9-card">${body}</div>`;
      }
      if (state === 'chance') overlay = `<div class="mono9-scrim" data-state="normal"></div><div class="mono9-card"><div class="bd" style="text-align:center;padding-top:22px">${close}<div class="mono9-star" style="width:64px;height:64px;font-size:34px;margin:0 auto">★</div><div class="sub" style="margin-top:10px;letter-spacing:2px">机会卡</div><h3 style="margin:6px 0">${esc(M.card || '老街坊请你喝茶')}</h3><p class="sub">获得 ${coin(15)} · 今天还剩 1 张</p><button class="mono9-btn goldb" data-gp="mono-chance">收下</button></div></div>`;
      if (state === 'claim') overlay = `<div class="mono9-scrim"></div><div class="mono9-card"><div class="bd" style="text-align:center;padding-top:22px">${close}<h3>占下 ${esc(s.n)}</h3><p class="sub">拍照已上传 · 在门口停留 60 秒</p><svg viewBox="0 0 148 148" width="148" height="148" style="margin:8px auto;display:block"><circle cx="74" cy="74" r="64" fill="none" stroke="#F2F2F7" stroke-width="10"/><circle class="mono9-ring" cx="74" cy="74" r="64" fill="none" stroke="#E5484D" stroke-width="10" stroke-linecap="round" stroke-dasharray="0 402" transform="rotate(-90 74 74)" style="transition:stroke-dasharray 4s linear"/><text x="74" y="84" text-anchor="middle" font-size="30" font-weight="800" class="mono9-rn">60s</text></svg><p class="sub">占店价 ${coin(s.price)} · 停留满 60 秒即可占下</p><button class="mono9-btn dark mono9-claimgo" disabled style="opacity:.4">等待停留完成</button></div></div>`;
      if (state === 'deed') overlay = `<div class="mono9-black"><div class="mono9-deed"><div class="band">地 契 · TITLE DEED</div><div class="ph" style="background-image:url(${IMG(s.img)})"></div><div class="rows"><b style="font-size:17px">${esc(s.n)}</b><div><span>每次到访租金</span><b>✦${rentOf(s)}</b></div><div><span>加盖一栋房</span><b>✦${Math.round(s.price * 0.5)}</b></div><div><span>风化</span><b>7 天无人到访</b></div></div></div><p style="margin:18px 0 4px;font:700 20px var(--sysd)">${esc(s.n)} 归你了</p><p style="color:rgba(255,255,255,.6);margin:0 0 18px">15 天内常来一次，它就一直是你的。</p><button class="mono9-btn goldb" style="max-width:280px" data-state="normal">回到地图</button></div>`;
      if (state === 'challenge') overlay = `<div class="mono9-scrim" data-state="normal"></div><div class="mono9-card"><div class="bd" style="padding-top:18px">${close}<h3>挑战 ${esc(s.n)}</h3><div class="sub">${esc(s.own)} 的店 · ${LV[s.lv]}</div><div style="display:flex;justify-content:space-between;margin-top:14px"><b>需要掷出 ≥ 12</b><span class="sub">声望加成 +3 · 赢面 60%</span></div><div class="mono9-odds">${Array.from({ length: 20 }, (_, k) => `<i class="${k + 1 + 3 >= 12 ? 'w' : ''}" aria-hidden="true"></i>`).join('')}</div><div class="sub">金色的面能赢。输了不扣店，只扣挑战费。</div><button class="mono9-btn goldb" data-gp="mono-roll">掷金色 d20 · ✦90</button></div></div>`;
      if (state === 'dice' || state === 'dice-win' || state === 'dice-lose') {
        const win = state === 'dice-win'; const r = M.roll || (win ? 14 : 5);
        overlay = `<div class="mono9-black">${state === 'dice' ? `${GP.d20(null)}<p style="margin-top:16px;color:rgba(255,255,255,.6)">需要 ≥ 12</p>` : `${GP.d20(r, win ? 'gameplay-rise' : 'lost')}<div style="font:800 56px var(--cond);margin-top:10px;color:${win ? '#F6C544' : '#fff'}">${r + 3}</div><p>${win ? `掷出 ${r}，加成 +3。${esc(s.n)} 归你了。` : `掷出 ${r}，加成 +3，合计 ${r + 3}，没到 12。`}</p><button class="mono9-btn goldb" style="max-width:280px" data-state="${win ? 'deed' : 'normal'}">${win ? '看地契' : '回到地图'}</button>`}</div>`;
      }
      return `<div class="mono9">${board()}${top()}${overlay ? '' : camBtn()}${overlay}<button class="mono9-chip" style="position:absolute;right:16px;top:150px;z-index:6" data-state="list" aria-label="用列表查看地图上的店">${I('filter', 14)}列表</button></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'dice') { const d = root.querySelector('.gameplay-d20'); const r = 1 + Math.floor(Math.random() * 20); M.roll = r; GP.rollAnim(d, () => { const win = r === 20 || (r !== 1 && r + 3 >= 12); if (win) { const s = cur(); s.own = 'me'; s.lv = Math.max(0, s.lv - 1); s.ownAv = null; } P.nav.setState(win ? 'dice-win' : 'dice-lose'); }, 1400); }
      if (state === 'claim') {
        const ring = root.querySelector('.mono9-ring'); const n = root.querySelector('.mono9-rn'); const go = root.querySelector('.mono9-claimgo');
        requestAnimationFrame(() => { ring.style.strokeDasharray = '402 402'; });
        let k = 60; const iv = setInterval(() => { if (!root.isConnected) return clearInterval(iv); k -= 15; n.textContent = Math.max(0, k) + 's'; if (k <= 0) { clearInterval(iv); n.textContent = '✓'; go.disabled = false; go.style.opacity = 1; go.textContent = '占下这家店 · ✦' + cur().price; go.dataset.gp = 'mono-claim'; GP.haptic(); } }, 1000);
      }
      if (state === 'season-end' && P.poster) { const b = root.querySelector('[data-mono-poster]'); if (b) b.addEventListener('click', () => P.poster({ kind: 'monopoly-season', title: '城市大富翁 · 第 1 赛季', lines: ['第 2 名 · 6 家店', '✦2,860 · 声望 42'] })); }
    },
  });

  function listView(state) {
    let h = '';
    if (state === 'my-shops') h = `<h2>我的地盘</h2><p class="sub" style="color:#6E6E73">7 天没人来会风化（租金减半），15 天会被收回。本人到店停留 30 秒就能刷新。</p>${mine().map((s) => `<div class="mono9-li" data-gp="mono-goto" data-id="${s.id}" role="button"><span class="im" style="background-image:url(${IMG(s.img)})"></span><div class="tx"><b>${esc(s.n)}${weathered(s) ? '<span class="mono9-tag red">已风化</span>' : s.days >= 5 ? '<span class="mono9-tag">快风化</span>' : ''}</b><small>${LV[s.lv]} · 租金 ✦${rentOf(s)} · ${s.days} 天前有人到访</small></div>${I('chev', 14)}</div>`).join('')}<button class="mono9-btn dark" data-state="offer-in">有 1 个收购报价</button>`;
    if (state === 'rent') h = `<h2>收租</h2><p class="sub" style="color:#6E6E73">访客付的租金会被销毁，系统付给你同样的数目。</p><div class="mono9-li"><div class="tx"><b style="font-size:24px">${coin(70)}</b><small>今天已入账 · 待领 ✦80</small></div><button class="mono9-chip" data-gp="mono-collect-all">全部领取</button></div>${M.ledger.map(([w, p, n, t]) => `<div class="mono9-li"><div class="tx"><b>${esc(p)}</b><small>${esc(w)} 来打卡 · ${t}</small></div><b style="color:#E0A100">+${n}</b></div>`).join('')}`;
    if (state === 'weekly') h = `<h2>城市局</h2><p class="sub" style="color:#6E6E73">每周一局 · 只有这里有过路费。周日 22:00 结算。</p><div class="mono9-li"><div class="tx"><b>本周：湖南路街区</b><small>经过对手的街区付过路费 ✦8；你的街区收过路费。</small></div></div><div class="mono9-li"><div class="tx"><b>已收过路费 ✦96 · 已付 ✦24</b><small>还剩 2 天</small></div></div><button class="mono9-btn dark" data-state="normal">回到地图</button>`;
    if (state === 'season') h = `<h2>第 1 赛季</h2><p class="sub" style="color:#6E6E73">还剩 16 天 · 至 12 月 28 日</p>${M.rank.map(([n, av, c, k], i) => `<div class="mono9-rank"><span class="n">${i + 1}</span><img src="${av}" alt=""><div style="flex:1"><b>${esc(n)}</b><div class="sub" style="color:#6E6E73">${k} 家店</div></div><b>${coin(c.toLocaleString())}</b></div>`).join('')}<button class="mono9-btn lite" data-state="weekly">本周城市局</button>`;
    if (state === 'season-end') h = `<h2>赛季结算</h2><p class="sub" style="color:#6E6E73">第 1 赛季 · 12 月 28 日结束</p><div class="mono9-share"><div style="margin-top:10px;font:800 13px var(--sys);letter-spacing:2px;color:#C2002E">城市大富翁 · 第 1 赛季</div><div style="font:800 44px var(--sysd);margin:6px 0">第 2 名</div><div>6 家店 · ${coin('2,860')} · 声望 42</div><div style="display:flex;gap:8px;margin-top:14px">${['🏆 银色招牌', '✦ 300 奖励', '🏠 新赛季保留 2 家'].map((t) => `<span class="mono9-chip" style="cursor:default">${t}</span>`).join('')}</div></div>${M.rank.slice(0, 3).map(([n, av, c], i) => `<div class="mono9-rank"><span class="n">${['🥇', '🥈', '🥉'][i]}</span><img src="${av}" alt=""><b style="flex:1">${esc(n)}</b><b>${coin(c.toLocaleString())}</b></div>`).join('')}<button class="mono9-btn goldb" data-mono-poster data-sheet="share">分享战绩卡</button><button class="mono9-btn lite" data-state="normal">开始新赛季</button>`;
    if (state === 'list') h = `<h2>地图上的店</h2><p class="sub" style="color:#6E6E73">和地图一样的内容，按距离排列。</p>${M.shops.slice().sort((a, b) => a.m - b.m).map((s) => `<div class="mono9-li" data-gp="mono-goto" data-id="${s.id}" role="button" aria-label="${esc(s.n)}，${dist(s.m)}"><span class="im" style="${s.chance ? 'background:radial-gradient(circle,#FFE9A8,#F2B705);border-top-color:#F2B705' : `background-image:url(${IMG(s.img)})`}"></span><div class="tx"><b>${esc(s.n)}</b><small>${s.chance ? '机会格' : s.own ? (s.own === 'me' ? '你的店' : esc(s.own) + ' 的店') + ' · ' + LV[s.lv] : '空店 · 可占'} · ${dist(s.m)}</small></div>${I('chev', 14)}</div>`).join('')}`;
    if (state === 'settings') h = `<h2>设置</h2><div class="mono9-li"><div class="tx"><b>在地图上显示我的状态</b><small>关闭后别人看不到你的实时位置和最近到访，打卡匿名。</small></div><button class="mono9-sw${M.showMe ? ' on' : ''}" data-gp="mono-privacy" aria-label="在地图上显示我的状态" aria-pressed="${M.showMe}"></button></div><div class="mono9-li"><div class="tx"><b>收租提醒</b><small>有人到你的店打卡时通知你</small></div><button class="mono9-sw on" data-toggle="已开启"></button></div><div class="mono9-li" data-state="season" role="button"><div class="tx"><b>赛季与排行</b></div>${I('chev', 14)}</div><div class="mono9-li" data-dialog='{"title":"城市大富翁怎么玩","msg":"到店拍照打卡并停留 60 秒占店；别人来打卡付你租金；去别人的店也付租金并赚声望；声望够了可以挑战或报价收购。7 天无人到访风化，15 天收回。","ok":"知道了","cancel":false}' role="button"><div class="tx"><b>规则说明</b></div>${I('chev', 14)}</div><button class="mono9-btn lite" data-back>退出棋盘</button>`;
    return `<div class="mono9"><div class="mono9-list">${h}</div><button class="mono9-back" data-state="normal" aria-label="回到地图">${I('back', 20)}</button></div>`;
  }

  /* ---------------- actions ---------------- */
  const cam = (s, root) => { // nav camera: slide the plane so the selected shop comes to the centre
    const plane = (root || document).querySelector('.mono9-plane'); if (!plane || !s) return;
    M.cam = { x: Math.round((50 - s.x) * 3.2), y: Math.round((55 - s.y) * 5) }; plane.style.setProperty('--cx', M.cam.x + 'px'); plane.style.setProperty('--cy', M.cam.y + 'px');
  };
  GP.on('mono-pin', (el) => {
    M.sel = +el.dataset.i; const s = cur(); cam(s, el.closest('.screen'));
    setTimeout(() => { if (s.chance) { M.card = ['老街坊请你喝茶', '路过的猫给你带路', '下雨了，店里客人变多', '发现一条近路'][Math.floor(Math.random() * 4)]; P.nav.setState('chance'); return; } P.nav.setState(s.own === 'me' ? 'place-mine' : s.own ? 'place-rival' : 'place'); }, 380);
  });
  GP.on('mono-goto', (el) => { M.sel = el.dataset.id; const s = cur(); P.nav.setState(s.chance ? 'chance' : s.own === 'me' ? 'place-mine' : s.own ? 'place-rival' : 'place'); });
  GP.on('mono-cam', () => {
    const s = near(); const sel = cur();
    const target = sel && sel.m <= 40 && !sel.chance ? sel : s;
    if (!target) { P.toast('已保存照片 · 走到店 40 m 内才能打卡'); return; }
    M.sel = target.id;
    if (target.own === 'me') { target.days = 0; P.toast('到店 30 秒 · 风化已刷新'); P.nav.setState('place-mine'); return; }
    if (target.own) { M.bal -= rentOf(target); M.rep += 3; P.nav.setState('pay'); return; }
    P.nav.setState('claim');
  });
  GP.on('mono-claim', () => { const s = cur(); M.bal -= s.price; s.own = 'me'; s.lv = 0; s.days = 0; s.rent = 0; P.nav.setState('deed'); GP.haptic(); });
  GP.on('mono-roll', () => { M.bal -= 90; P.nav.setState('dice'); });
  GP.on('mono-collect', (el) => { const s = M.shops[+el.dataset.i]; M.bal += s.rent; const n = s.rent; s.rent = 0; el.style.transition = 'transform .5s cubic-bezier(.3,1.3,.5,1),opacity .5s'; el.style.transform = 'translate(-50%,-60px) scale(1.4)'; el.style.opacity = '0'; P.toast(`收租 ✦${n}`); GP.haptic(); setTimeout(() => P.nav.setState((location.hash.match(/state=([\w-]+)/) || [0, 'normal'])[1]), 520); });
  GP.on('mono-collect-all', () => { mine().forEach((s) => { M.bal += s.rent || 0; s.rent = 0; }); P.toast('已全部领取'); P.nav.setState('rent'); });
  GP.on('mono-route', () => {
    const s = cur(); const name = s && s.n ? s.n : '这家店';
    GP.turnNav.key = 'shop'; GP.turnNav.patch = { key: 'shop', dest: name };
    const b = document.createElement('button');
    b.dataset.gp = 'tn-open'; b.dataset.tn = 'shop'; b.dataset.dest = name; b.hidden = true;
    document.getElementById('phone').appendChild(b); b.click(); b.remove();
  });
  GP.on('mono-share', () => P.openSheet('share'));
  GP.on('mono-post', () => { P.toast('已贴上留言墙'); P.nav.setState('wall'); });
  GP.on('mono-up', (el) => { const s = M.shops[+el.dataset.i]; if (s.lv >= 4) return P.toast('已经是酒店了'); const cost = Math.round(s.price * 0.5); P.openDialog({ title: `给 ${s.n} 加盖`, msg: `${LV[s.lv]} → ${LV[s.lv + 1]}，租金 ×${MULT[s.lv + 1]}。需要本人在店里停留 1 分钟。`, ok: `加盖 · ✦${cost}`, then: { gp: 'mono-up-ok', i: String(M.shops.indexOf(s)) } }); });
  GP.on('mono-up-ok', (el) => { P.closeOverlays(); const s = M.shops[+el.dataset.i]; M.bal -= Math.round(s.price * 0.5); s.lv += 1; P.toast(`已加盖：${LV[s.lv]}`); GP.haptic(); P.nav.setState('place-mine'); });
  GP.on('mono-chance', () => { M.bal += 15; P.toast('获得 ✦15'); P.nav.setState('normal'); });
  GP.on('mono-offer', (el) => { if (el.dataset.k === 'yes') { const s = shop('s5'); s.own = '小周'; s.ownAv = 'assets/member/memoji-3.webp'; M.bal += 360; P.toast('已过户 · 收到 ✦360'); } else P.toast('已拒绝报价'); P.nav.setState('my-shops'); });
  GP.on('mono-privacy', (el) => { M.showMe = !M.showMe; el.classList.toggle('on', M.showMe); el.setAttribute('aria-pressed', String(M.showMe)); P.toast(M.showMe ? '别人能在地图上看到你' : '已隐藏你的状态 · 打卡匿名'); });
})(window.Proto);
