/* Scan-to-collectible (bet 2, owner 12-18, waiting for review). Shared data, sticker art, region switch and the
   iOS share sheet for the lane. References per page: pages/scan-collectible/REFERENCES.md.
   Native decisions mirrored from cursor/ar-creator: USDZ is the app format (GLB gets converted), in-app Object
   Capture on LiDAR iPhones, warn at 10 万 faces / 2048 px, block at 30 万 / 4096 px / 50 MB, no AI image-to-3D.
   Guardrails: collectibles can't be bought, sold or traded; no reward for sharing; location history has its own
   consent and can be deleted. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const at = P.ui.attrs;

  // ?region=cn|us anywhere in the URL; otherwise English → us, Chinese → cn
  // read once at load: the router rewrites the hash and drops extra params
  const REGION0 = (/[?&#]region=(cn|us)\b/.exec(location.href) || [])[1];
  const region = () => { const m = /[?&#]region=(cn|us)\b/.exec(location.href); if (m) return m[1]; if (REGION0) return REGION0; return document.documentElement.lang === 'en' || /[?&]lang=en\b/.test(location.search) ? 'us' : 'cn'; };
  // lane wording where the shared dictionary already maps the word differently (收下 = Accept, 信息 = Info)
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const reduce = () => matchMedia('(prefers-reduced-motion: reduce)').matches;

  // ---------- sticker art: flat SVG stand-ins for the scanned objects (viewBox 100×100) ----------
  const ART = {
    kettle: '<path d="M26 56C10 56 13 31 5 24" fill="none" stroke="#C8743A" stroke-width="6" stroke-linecap="round"/><path d="M74 50c17 0 17 29 0 29" fill="none" stroke="#3b2414" stroke-width="7"/><path d="M28 44h44l4 34a8 8 0 0 1-8 9H32a8 8 0 0 1-8-9z" fill="#C8743A"/><path d="M31 62h38" stroke="#EDB07E" stroke-width="3"/><rect x="33" y="36" width="34" height="10" rx="4" fill="#9C5224"/><circle cx="50" cy="31" r="5" fill="#3b2414"/>',
    kettleGold: '<path d="M26 56C10 56 13 31 5 24" fill="none" stroke="#E8C25A" stroke-width="6" stroke-linecap="round"/><path d="M74 50c17 0 17 29 0 29" fill="none" stroke="#5a4210" stroke-width="7"/><path d="M28 44h44l4 34a8 8 0 0 1-8 9H32a8 8 0 0 1-8-9z" fill="#F2CF63"/><path d="M31 62h38" stroke="#FFF2B8" stroke-width="3"/><rect x="33" y="36" width="34" height="10" rx="4" fill="#C9A23E"/><circle cx="50" cy="31" r="5" fill="#5a4210"/><path d="M84 18l3 7 7 3-7 3-3 7-3-7-7-3 7-3z" fill="#FFF2B8"/>',
    lantern: '<rect x="44" y="6" width="12" height="8" rx="2" fill="#3b2414"/><rect x="30" y="13" width="40" height="8" rx="3" fill="#E0A63A"/><ellipse cx="50" cy="50" rx="32" ry="30" fill="#D9372B"/><path d="M50 21v58M34 26c-8 14-8 34 0 48M66 26c8 14 8 34 0 48" fill="none" stroke="#A3231B" stroke-width="3"/><rect x="30" y="77" width="40" height="8" rx="3" fill="#E0A63A"/><path d="M44 86v10M50 86v12M56 86v10" stroke="#E0A63A" stroke-width="3" stroke-linecap="round"/>',
    teapot: '<path d="M22 50c-14-2-16 20-2 24" fill="none" stroke="#2F5FA8" stroke-width="6"/><path d="M78 56c10-4 14-14 16-22" fill="none" stroke="#2F5FA8" stroke-width="7" stroke-linecap="round"/><ellipse cx="50" cy="62" rx="30" ry="24" fill="#F4F6FA"/><path d="M30 60c8 6 14-6 20 0s12 6 20 0" fill="none" stroke="#2F5FA8" stroke-width="3"/><circle cx="50" cy="72" r="5" fill="none" stroke="#2F5FA8" stroke-width="2.5"/><ellipse cx="50" cy="39" rx="17" ry="5" fill="#2F5FA8"/><circle cx="50" cy="32" r="5" fill="#2F5FA8"/>',
    lion: '<rect x="20" y="78" width="60" height="12" rx="3" fill="#7C7C80"/><path d="M30 78V52c0-18 10-30 22-30s20 10 20 24v32z" fill="#A9A9AE"/><circle cx="52" cy="40" r="20" fill="#8E8E93"/><circle cx="52" cy="42" r="12" fill="#B9B9BE"/><circle cx="47" cy="40" r="2.5" fill="#3A3A3C"/><circle cx="57" cy="40" r="2.5" fill="#3A3A3C"/><path d="M48 48q4 3 8 0" fill="none" stroke="#3A3A3C" stroke-width="2.5" stroke-linecap="round"/><circle cx="40" cy="70" r="7" fill="#8E8E93"/>',
    steamer: '<ellipse cx="50" cy="36" rx="38" ry="12" fill="#E3C27E"/><path d="M12 36v34c0 7 17 13 38 13s38-6 38-13V36c0 7-17 12-38 12S12 43 12 36z" fill="#C9A15A"/><path d="M12 52c0 7 17 12 38 12s38-5 38-12" fill="none" stroke="#A47D3A" stroke-width="3"/><path d="M28 32q6-8 12 0M46 30q6-8 12 0M62 33q5-7 10 0" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" opacity=".9"/>',
    vinyl: '<circle cx="50" cy="50" r="42" fill="#1C1C1E"/><circle cx="50" cy="50" r="34" fill="none" stroke="#3A3A3C" stroke-width="1.5"/><circle cx="50" cy="50" r="26" fill="none" stroke="#3A3A3C" stroke-width="1.5"/><circle cx="50" cy="50" r="15" fill="#E2483D"/><circle cx="50" cy="50" r="3" fill="#1C1C1E"/><path d="M24 30a34 34 0 0 1 16-12" fill="none" stroke="#636366" stroke-width="3" stroke-linecap="round"/>',
    umbrella: '<path d="M50 14c-26 0-40 20-40 34 6-5 14-5 20 0 6-5 14-5 20 0 6-5 14-5 20 0 6-5 14-5 20 0 0-14-14-34-40-34z" fill="#E86A3C"/><path d="M50 14c-10 8-14 22-14 34M50 14c10 8 14 22 14 34M50 14v34" fill="none" stroke="#B8462A" stroke-width="2.5"/><path d="M50 48v34a7 7 0 0 1-14 0" fill="none" stroke="#3b2414" stroke-width="5" stroke-linecap="round"/>',
    mooncake: '<circle cx="50" cy="52" r="38" fill="#C98A3A"/><circle cx="50" cy="52" r="30" fill="#DDA54E"/><path d="M50 30l6 14 15 1-12 9 4 15-13-8-13 8 4-15-12-9 15-1z" fill="#B87628"/><circle cx="50" cy="52" r="38" fill="none" stroke="#A86E22" stroke-width="4" stroke-dasharray="6 5"/>',
  };
  const svg = (k, size) => `<svg viewBox="0 0 100 100" width="${size || 96}" height="${size || 96}" aria-hidden="true">${ART[k] || ART.kettle}</svg>`;
  // sticker = art with a white die-cut outline (CapWords); dark silhouette when not found yet
  const sticker = (k, a, b) => { const o = typeof a === 'object' && a ? a : Object.assign({ size: a }, b || {}); return `<span class="sc-stk${o.sil ? ' sil' : ''}${o.cls ? ' ' + o.cls : ''}" style="--s:${o.size || 96}px">${svg(k, o.size)}</span>`; };

  const RAR = { common: ['常驻', ''], limited: ['限时', 'orange'], hidden: ['隐藏款', 'gold'] };
  const SHOP = { id: 'm1', name: '河畔咖啡', addr: '静安区南苏州路 1247 号', district: '静安', city: '上海', hours: '每天 08:00 – 20:00', img: 'assets/home-search/shop.jpg' };
  // the city collection (Shanghai). found = date string; n = collector number
  const ITEMS = [
    { id: 'c1', art: 'kettle', name: '河畔铜壶', shop: '河畔咖啡', addr: '静安区南苏州路 1247 号', d: '静安', rar: 'common', story: '老板从苏州河边的旧货摊淘来的手冲壶，每天第一壶都用它。', found: '12月18日 15:42', n: 23 },
    { id: 'c2', art: 'lantern', name: '走马灯', shop: '豫园灯铺', addr: '黄浦区福佑路 168 号', d: '黄浦', rar: 'limited', win: '12月1日 – 12月15日', story: '灯铺第三代手艺，转起来是一整条老城厢。', found: '12月10日 19:05', n: 58 },
    { id: 'c3', art: 'teapot', name: '青花茶壶', shop: '湖心亭茶楼', addr: '黄浦区豫园路 257 号', d: '黄浦', rar: 'common', story: '九曲桥上那座茶楼，柜台后面摆了四十年的一把壶。', found: '12月10日 17:20', n: 211 },
    { id: 'c4', art: 'lion', name: '门口石狮', shop: '和平饭店', addr: '黄浦区南京东路 20 号', d: '黄浦', rar: 'common', story: '左边这只脚下踩着绣球，摸它的人多，头顶已经发亮。', found: '12月6日 21:12', n: 340 },
    { id: 'c5', art: 'vinyl', name: '第一张黑胶', shop: '武康路唱片行', addr: '徐汇区武康路 99 号', d: '徐汇', rar: 'common', story: '店里卖出的第一张唱片，老板后来又花三倍价钱买了回来。', found: '11月29日 14:30', n: 87 },
    { id: 'c6', art: 'steamer', name: '头笼小笼', shop: '佳家汤包', addr: '黄浦区黄河路 90 号', d: '黄浦', rar: 'common', story: '早上六点开第一笼，排队的人比蒸汽还早。', found: '11月20日 07:15', n: 402 },
    { id: 'c7', art: 'mooncake', name: '月饼木模', shop: '杏花楼', addr: '黄浦区福州路 343 号', d: '黄浦', rar: 'limited', win: '9月1日 – 10月8日', story: '1928 年刻的梨木模子，中秋前后才拿出来。', found: '10月3日 16:40', n: 19 },
    { id: 'c8', art: 'umbrella', name: '油纸伞', shop: '田子坊伞铺', addr: '黄浦区泰康路 210 弄', d: '黄浦', rar: 'common', story: '桐油要刷七遍，下雨天店门口挂满一排。' },
    { id: 'c9', art: 'kettleGold', name: '夜光铜壶', shop: '河畔咖啡', addr: '静安区南苏州路 1247 号', d: '静安', rar: 'hidden', hint: '有人在晚上 8 点以后的河畔咖啡见过它', story: '打烊前最后一壶，铜壶在灯下会发金光。' },
    { id: 'c10', art: 'lantern', name: '兔子灯', shop: '多伦路灯笼铺', addr: '虹口区多伦路 201 号', d: '虹口', rar: 'limited', win: '1月20日 – 2月12日', story: '元宵前后才挂出来的兔子灯。' },
    { id: 'c11', art: 'teapot', name: '老虎灶铜壶', shop: '长乐茶馆', addr: '长宁区愚园路 1088 号', d: '长宁', rar: 'common', story: '老虎灶时代留下来的一把开水壶。' },
    { id: 'c12', art: 'vinyl', name: '夜场唱片', shop: '武康路唱片行', addr: '徐汇区武康路 99 号', d: '徐汇', rar: 'hidden', hint: '周五晚上的唱片行会换一张碟', story: '只有周五夜场才会放的那张碟。' },
  ];
  const item = (id) => ITEMS.find((x) => x.id === id) || ITEMS[0];
  const rarChip = (r, extra) => { const [t, tone] = RAR[r] || RAR.common; return `<span class="sc-rar ${tone}">${r === 'hidden' ? I('sparkle', 12) : ''}${t}${extra ? ' · ' + esc(extra) : ''}</span>`; };

  if (!document.getElementById('sc-css')) {
    const st = document.createElement('style'); st.id = 'sc-css';
    st.textContent = `
.sc-stk{display:inline-grid;place-items:center;width:var(--s);height:var(--s);filter:drop-shadow(2.5px 0 0 #fff) drop-shadow(-2.5px 0 0 #fff) drop-shadow(0 2.5px 0 #fff) drop-shadow(0 -2.5px 0 #fff) drop-shadow(0 6px 10px rgba(0,0,0,.45))}
.sc-stk svg{width:100%;height:100%;display:block}
.sc-stk.sil{filter:brightness(0) invert(.2)}
.sc-rar{display:inline-flex;align-items:center;gap:3px;font:600 12px var(--sys,inherit);padding:4px 9px;border-radius:12px;background:rgba(255,255,255,.12);color:#E5E5EA;white-space:nowrap}
.sc-rar.orange{background:rgba(255,159,10,.16);color:#FFB340}.sc-rar.gold{background:rgba(242,207,99,.18);color:#F2CF63}
.sc-glow{position:relative;display:grid;place-items:center}
.sc-glow::before{content:'';position:absolute;width:260px;height:260px;border-radius:50%;background:radial-gradient(rgba(255,214,120,.42),rgba(255,214,120,.12) 45%,transparent 70%);z-index:-1}
.sc-glow.gold::before{background:radial-gradient(rgba(242,207,99,.6),rgba(242,207,99,.18) 45%,transparent 70%)}
.sc-pop{animation:scpop .62s cubic-bezier(.2,1.4,.4,1) both}
@keyframes scpop{from{opacity:0;transform:scale(.4) rotate(-8deg)}}
/* full-screen camera shell (Apple Store placing an object) */
.sc-cam{position:absolute;inset:0;background:#000 center/cover;overflow:hidden;color:#fff}
.sc-cam.shop{background-image:url(assets/midlife-day.jpg)}
.sc-cam.dark{background:#000}
.sc-cam.stage{background:radial-gradient(110% 80% at 50% 40%,#2a2a2e,#0c0c0d 70%)}
.sc-cam::after{content:'';position:absolute;inset:0;background:linear-gradient(rgba(0,0,0,.45),transparent 22%,transparent 60%,rgba(0,0,0,.6));pointer-events:none}
.sc-cam.dim::after{background:rgba(0,0,0,.62)}
.sc-top{position:absolute;left:16px;right:16px;top:calc(env(safe-area-inset-top,0px) + 56px);z-index:4;display:grid;grid-template-columns:44px 1fr 44px;align-items:center}
.sc-rb{width:44px;height:44px;border-radius:22px;border:0;display:grid;place-items:center;background:rgba(40,40,42,.6);backdrop-filter:blur(20px) saturate(1.4);-webkit-backdrop-filter:blur(20px) saturate(1.4);color:#fff;padding:0}
.sc-seg{justify-self:center;display:flex;padding:3px;border-radius:18px;background:rgba(40,40,42,.6);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
.sc-seg button{border:0;background:none;color:#fff;font:600 14px var(--sys,inherit);height:32px;min-width:56px;padding:0 12px;border-radius:15px}
.sc-seg button.on{background:rgba(255,255,255,.22)}
.sc-cap{position:absolute;left:50%;top:calc(env(safe-area-inset-top,0px) + 112px);transform:translateX(-50%);z-index:4;white-space:nowrap;font:600 13px var(--sys,inherit);padding:7px 14px;border-radius:16px;background:rgba(40,40,42,.66);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
.sc-coach{position:absolute;left:0;right:0;top:40%;z-index:3;display:flex;flex-direction:column;align-items:center;gap:14px;text-align:center;font:600 17px var(--sys,inherit);text-shadow:0 1px 6px rgba(0,0,0,.6)}
.sc-cube{width:86px;height:86px;animation:sccube 2.4s ease-in-out infinite}
@keyframes sccube{0%,100%{transform:translateX(-14px) rotate(-6deg)}50%{transform:translateX(14px) rotate(6deg)}}
.sc-placed{position:absolute;left:50%;top:50%;z-index:3;transform:translate(-50%,-50%);display:flex;flex-direction:column;align-items:center}
.sc-placed .sh{width:150px;height:26px;margin-top:-10px;border-radius:50%;background:radial-gradient(rgba(0,0,0,.6),transparent 70%)}
.sc-sway{animation:scsway 6s ease-in-out infinite;transform-style:preserve-3d}
@keyframes scsway{0%,100%{transform:perspective(500px) rotateY(-22deg)}50%{transform:perspective(500px) rotateY(22deg)}}
.sc-chips{display:flex;gap:10px;margin-bottom:14px}
.sc-chips button{width:40px;height:40px;border-radius:20px;border:0;display:grid;place-items:center;background:rgba(40,40,42,.62);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:#fff;padding:0}
.sc-tag{margin-bottom:12px;display:flex;align-items:center;gap:8px;padding:6px 12px 6px 8px;border-radius:18px;background:rgba(40,40,42,.62);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);font:600 14px var(--sys,inherit)}
.sc-bot{position:absolute;left:16px;right:16px;bottom:calc(env(safe-area-inset-bottom,0px) + 30px);z-index:4;display:flex;flex-direction:column;gap:10px}
.sc-bot .btn{height:56px;border-radius:28px}
.sc-bot .fine{color:rgba(255,255,255,.7);font-size:13px;line-height:1.4;text-align:center;margin:0 8px 2px}
.sc-card{position:absolute;left:12px;right:12px;bottom:calc(env(safe-area-inset-bottom,0px) + 14px);z-index:4;border-radius:30px;background:#F2F2F7;color:#000;padding:22px 22px 18px}
.sc-card .k{font:600 13px var(--sys,inherit);color:#0A6CFF}
.sc-card h3{font:700 26px var(--sysd,inherit);margin:4px 0 10px;letter-spacing:-.3px}
.sc-card ul{margin:0 0 18px;padding-left:20px;color:#3A3A3C;font-size:15px;line-height:1.5}
.sc-card p{color:#3A3A3C;font-size:15px;line-height:1.5;margin:0 0 16px}
.sc-card .btn{height:56px;border-radius:28px}
.sc-card .btn.primary{background:#000;color:#fff}
.sc-card .btn.line{color:#000;border-color:#C7C7CC}
.sc-card .row2{display:flex;gap:10px}.sc-card .row2 .btn{flex:1}
.sc-dial{position:absolute;left:50%;top:46%;width:250px;height:250px;margin:-125px 0 0 -125px;z-index:3}
.sc-dial svg{width:100%;height:100%;overflow:visible}
.sc-dial .obj{position:absolute;inset:0;display:grid;place-items:center}
.sc-count{position:absolute;left:0;right:0;bottom:calc(env(safe-area-inset-bottom,0px) + 118px);z-index:4;text-align:center;font:600 15px var(--sys,inherit);text-shadow:0 1px 4px rgba(0,0,0,.6)}
.sc-count span{display:block;font-weight:400;font-size:13px;color:rgba(255,255,255,.75);margin-top:3px}
.sc-shutter{position:absolute;left:50%;bottom:calc(env(safe-area-inset-bottom,0px) + 34px);margin-left:-36px;z-index:4;width:72px;height:72px;border-radius:50%;border:4px solid #fff;background:none;display:grid;place-items:center;padding:0}
.sc-shutter i{width:56px;height:56px;border-radius:50%;background:#fff;display:block}
.sc-shutter.rec i{width:28px;height:28px;border-radius:7px;background:#FF3B30}
.sc-spin{width:44px;height:44px;border-radius:50%;border:3.5px solid rgba(255,255,255,.25);border-top-color:#fff;animation:scspin .9s linear infinite}
@keyframes scspin{to{transform:rotate(360deg)}}
.sc-prog{width:200px;height:4px;border-radius:2px;background:rgba(255,255,255,.2);overflow:hidden}.sc-prog b{display:block;height:100%;width:0;background:#fff;animation:scprog 2.2s ease-out forwards}
@keyframes scprog{to{width:100%}}
/* light pages */
.sc-pad{padding:0 18px 140px}
.sc-sub{color:#8E8E93;font-size:15px;line-height:1.45;margin:4px 2px 0}
.sc-lbl{color:#8E8E93;font-size:13px;margin:22px 4px 8px;display:flex;justify-content:space-between}
.sc-grp{background:#1C1C1E;border-radius:22px;overflow:hidden}
.sc-row{display:flex;align-items:center;gap:12px;width:100%;min-height:56px;padding:10px 16px;box-sizing:border-box;border:0;background:none;color:#fff;text-align:left;font-family:inherit}
.sc-row+.sc-row{border-top:.5px solid rgba(255,255,255,.08)}
.sc-row .ic{flex:0 0 32px;height:32px;border-radius:10px;background:#2C2C2E;display:grid;place-items:center}
.sc-row .tx{flex:1;min-width:0}.sc-row b{display:block;font-size:16px;font-weight:500}.sc-row .s{display:block;color:#8E8E93;font-size:13px;line-height:1.4;margin-top:2px}
.sc-row .v{color:#8E8E93;font-size:15px;text-align:right}
.sc-row .chev{color:#636366;flex:none}
.sc-row:is(button):active{background:rgba(255,255,255,.05)}
.sc-row input,.sc-row textarea{flex:1;min-width:0;background:none;border:0;outline:none;color:#fff;font:inherit;font-size:16px;text-align:right;resize:none}
.sc-row textarea{text-align:left;line-height:1.45;width:100%;align-self:stretch}
.sc-foot{color:#8E8E93;font-size:13px;line-height:1.45;margin:8px 6px 0}
.sc-banner{display:flex;gap:10px;align-items:flex-start;padding:12px 14px;border-radius:18px;margin-top:10px;font-size:14px;line-height:1.45}
.sc-banner.warn{background:rgba(255,159,10,.14);color:#FFB340}.sc-banner.err{background:rgba(255,69,58,.14);color:#FF6961}.sc-banner.ok{background:rgba(48,209,88,.12);color:#5BE584}
.sc-banner div{display:flex;flex-direction:column;gap:2px}.sc-banner span{color:#C7C7CC;font-size:13px}
.sc-banner svg{flex:none;margin-top:1px}
.sc-hero{position:relative;height:300px;margin:0 -18px;display:grid;place-items:center;background:radial-gradient(90% 80% at 50% 45%,#2b2622,#0A0A0B 72%)}
.sc-hero .pills{position:absolute;left:0;right:0;bottom:16px;display:flex;justify-content:center;gap:10px}
.sc-hero .pills button{height:38px;padding:0 16px;border-radius:19px;border:.5px solid rgba(255,255,255,.22);background:rgba(40,40,42,.6);color:#fff;font:600 14px var(--sys,inherit);display:flex;align-items:center;gap:6px}
.sc-dock{position:fixed;left:16px;right:16px;bottom:12px;z-index:30;display:flex;flex-direction:column;gap:8px;padding:16px 0 8px;background:#0A0A0B;box-shadow:0 -28px 28px rgba(10,10,11,.92)}
.sc-dock .row2{display:flex;gap:10px}.sc-dock .row2 .btn{flex:1}
/* share sheet (iOS UIActivityViewController look) */
.sc-sh{padding:0 16px 10px}
.sc-sh-hd{display:flex;gap:12px;align-items:center;padding:4px 4px 16px;border-bottom:.5px solid rgba(255,255,255,.1)}
.sc-sh-hd .th{flex:0 0 46px;height:60px;border-radius:8px;background:#2C2C2E center/cover;display:grid;place-items:center;overflow:hidden}
.sc-sh-hd .th.c34{height:58px;flex-basis:44px}
.sc-sh-hd b{display:block;font-size:16px}.sc-sh-hd span{display:block;color:#8E8E93;font-size:13px;margin-top:2px}
.sc-apps{display:flex;gap:14px;overflow-x:auto;padding:16px 4px;scrollbar-width:none}
.sc-apps button{flex:0 0 64px;border:0;background:none;color:#fff;display:flex;flex-direction:column;align-items:center;gap:6px;font:400 12px var(--sys,inherit);padding:0}
.sc-apps .ai{width:60px;height:60px;border-radius:15px;display:grid;place-items:center;font:700 22px var(--sysd,inherit);color:#fff}
.sc-acts{background:#2C2C2E;border-radius:14px;overflow:hidden;margin-top:6px}
.sc-acts button{display:flex;justify-content:space-between;align-items:center;width:100%;height:50px;padding:0 16px;border:0;background:none;color:#fff;font:400 16px var(--sys,inherit)}
.sc-acts button+button{border-top:.5px solid rgba(255,255,255,.08)}
@media (prefers-reduced-motion:reduce){.sc-pop,.sc-cube,.sc-sway,.sc-spin{animation:none}.sc-prog b{animation:none;width:100%}}
@media (prefers-reduced-transparency:reduce){.sc-rb,.sc-seg,.sc-cap,.sc-chips button,.sc-tag{background:#2C2C2E;backdrop-filter:none;-webkit-backdrop-filter:none}}`;
    document.head.appendChild(st);
  }

  P.sheets = P.sheets || {};
  // iOS share sheet; targets follow the region. Same sheet for the 9:16 clip and the 3:4 card.
  const APPS = {
    cn: [['微信', '#07C160', '微'], ['小红书', '#FF2442', '红'], ['抖音', '#111', '抖'], ['MSG', '#34C759', I('bubble', 26)], ['邮件', '#0A84FF', '@']],
    us: [['MSG', '#34C759', I('bubble', 26)], ['Instagram', 'linear-gradient(45deg,#F58529,#DD2A7B,#8134AF)', 'IG'], ['TikTok', '#111', 'TT'], ['WhatsApp', '#25D366', 'W'], ['邮件', '#0A84FF', '@']],
  };
  P.sheets['sc-share'] = () => {
    const card = P._scShareKind === 'card';
    const apps = APPS[region()];
    const it = item(P._scShareItem || 'c1');
    return `<h4>分享</h4><div class="sc-sh">
      <div class="sc-sh-hd"><span class="th${card ? ' c34' : ''}" style="background:#1d1a17">${sticker(it.art, 34)}</span><div><b>${esc(it.name)} · ${esc(it.shop)}</b><span>${card ? '图片 · 3:4' : '视频 · 9:16 · 8 秒'}</span></div></div>
      <div class="sc-apps">${apps.map(([n0, bg, g]) => { const n = n0 === 'MSG' ? L('信息', 'Messages') : n0; return `<button${at({ toast: n0 === 'MSG' ? L('已打开信息', 'Opened Messages') : '已打开' + n })}><span class="ai" style="background:${bg}" translate="no">${g}</span><span translate="${n0 === 'MSG' ? 'no' : 'yes'}">${esc(n)}</span></button>`; }).join('')}</div>
      <div class="sc-acts"><button${at({ toast: card ? '已存储图像' : '已存储视频'  })}>${card ? '存储图像' : '存储视频'}${I('down', 18)}</button><button${at({ toast: '已存到「文件」'  })}>存储到「文件」${I('tray', 18)}</button><button${at({ toast: '已拷贝'  })}>拷贝</button></div>
    </div>`;
  };
  // C · location history consent, before the first collect (its own consent, can be deleted)
  P.sheets['sc-consent'] = () => {
    const cn = region() === 'cn';
    return `<h4>记下你在哪儿找到的</h4><div class="sc-sh" style="padding:0 18px 8px">
      <div class="sc-grp" style="background:#2C2C2E">
        <div class="sc-row"><span class="ic">${I('pin', 18)}</span><span class="tx"><b>只在你收下时记一次</b><span class="s">记下店名和时间，不会在后台一直定位</span></span></div>
        <div class="sc-row"><span class="ic">${I('lock', 18)}</span><span class="tx"><b>只有你自己看得到</b><span class="s">收藏详情里的「哪天找到的」就来自这条记录</span></span></div>
        <div class="sc-row"><span class="ic">${I('trash', 18)}</span><span class="tx"><b>随时可以删</b><span class="s">在「设置 · 隐私与定位 · 找到记录」里删一条或全部</span></span></div>
      </div>
      <p class="sc-foot">不记也能收下，只是收藏里不会显示你是哪天找到的。确认你在店里只用一次定位，不会存下来</p>
      <div class="dock-legal" style="position:static;box-shadow:none;background:none;padding-top:14px"><p class="legal-pin">${cn ? '这是一项单独同意：用于在你的城市收藏里显示找到地点和时间（《个人信息保护法》）' : '你可以随时在设置里关掉或删除找到记录'}</p>
      <button class="btn primary"${at({ sc: 'consent', v: 'yes' })}>同意并继续</button><button class="btn line"${at({ sc: 'consent', v: 'no' })}>只收下，不记地点</button></div></div>`;
  };
  const mapsSheet = (shop) => ({ title: esc(shop || SHOP.name), items: (region() === 'cn' ? ['苹果地图', '高德地图', '百度地图'] : ['苹果地图', 'Google 地图']).map((t) => ({ t, toast: '正在打开' + t })) });

  // one click hook for data-sc actions across the lane's pages and sheets
  P.SC = { L, region, reduce, svg, sticker, ART, RAR, SHOP, ITEMS, item, rarChip, mapsSheet, on: {} };
  if (!P._scHooks) {
    P._scHooks = true;
    document.addEventListener('click', (e) => {
      const b = e.target.closest('[data-sc]'); if (!b || b.disabled) return;
      const fn = P.SC.on[b.dataset.sc]; if (!fn) return;
      e.stopPropagation(); e.preventDefault();
      const inSheet = !!b.closest('.sheet,.asheet,.dialog');
      fn(b, inSheet);
    }, true);
  }
})(window.Proto);
