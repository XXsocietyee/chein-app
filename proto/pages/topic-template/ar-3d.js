/* AR for the 显形 station + importing a phone-scanned 3D model (owner 12-18, waiting for review).
   Grounded in the mini-program (chengyinhub-xcx, read-only):
   - pages/publish/temp/index.js + .wxml: scanKinds 显形「扫完东西出现在镜头里」; scanArModes NONE 不开 / PLANE 放在地上 /
     MARKER 认一张图 with their subs; 识别图（现场那件实物的正面照片）; 3D 模型 row only when AR is on, "上传 .glb 模型" /
     "已上传 3D 模型"; uploadScanModel → app.chooseDocument(['glb']) through the shared upload (privacy gate + 10MB
     pre-check, utils/transport/upload-client.js oversizeMessage); no model → the 显形图 becomes a stand-up card.
   - pages/playkit/components/playkit-scan/ar-gate.js: AR only when 显形 · scanned · AR configured · phone can run it ·
     not failed this round; anything else falls back to the camera overlay ("回落", same play). pillOf wording.
     index.wxml: 退出, 对准这一站的码, 看不到？改成叠图, reply bubble.
   - pages/privacy (media list) + components/media-model-preview: 3D 模型 · 待审核 / 已通过 / 未通过 / 审核暂不可用,
     reason line, 本人预览, 转动模型, 重新提审.
   - components/cy/privacy-gate: 隐私保护 card, 同意并继续 / 暂不同意.
   New for the app (no mini-program source): importing .usdz (converted to GLB), the share-sheet import from scanning
   apps, the how-to sheet, the size / face / texture hints. Pop-ups follow rules A–F (zz-popup-rules.js). */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const at = P.ui.attrs;
  const reduce = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
  const CUBE = '<svg width="22" height="22" viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M12 2.8 20.5 7.5v9L12 21.2 3.5 16.5v-9zM3.8 7.6 12 12.2l8.2-4.6M12 12.2v8.8"/></svg>';
  const FILES = '<svg width="22" height="22" viewBox="0 0 24 24" aria-hidden="true"><path fill="currentColor" d="M3 6.5A1.5 1.5 0 0 1 4.5 5h5l2 2h8A1.5 1.5 0 0 1 21 8.5v10a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 18.5z"/></svg>';

  const MODES = [
    { key: 'NONE', label: '不开', sub: '镜头上叠一张图' },
    { key: 'PLANE', label: '放在地上', sub: '识别地面或桌面，点一下放在那儿' },
    { key: 'MARKER', label: '认一张图', sub: '认出你拍的实物照片，贴着它长出来' },
  ];
  const REVIEW = { HOLD: ['待审核', 'orange'], APPROVED: ['已通过', 'green'], REJECTED: ['未通过', 'red'], UNAVAILABLE: ['审核暂不可用', ''] };
  const OVERSIZE = '文件过大，请压缩或更换文件后上传（单个文件最大10MB）';
  const MODELS = {
    glb: { name: 'xinhao-lantern.glb', size: '6.4 MB', faces: '4.8 万个面', tex: '贴图 2048×2048' },
    usdz: { name: 'xinhao-lantern.usdz', size: '7.1 MB', faces: '5.2 万个面', tex: '贴图 2048×2048', from: 'USDZ' },
    heavy: { name: 'stone-lion.glb', size: '9.6 MB', faces: '18.2 万个面', tex: '贴图 4096×4096', heavy: true },
  };
  // state → scenario. Interactions change M and repaint the same state (M.from keeps it from being reset).
  const PRESET = {
    normal: { mode: 'PLANE' },
    off: { mode: 'NONE' },
    marker: { mode: 'MARKER' },
    privacy: { mode: 'PLANE', gate: true },
    uploading: { mode: 'PLANE', busy: 'upload' },
    converting: { mode: 'PLANE', busy: 'convert' },
    review: { mode: 'PLANE', model: 'glb', review: 'HOLD' },
    usdz: { mode: 'PLANE', model: 'usdz', review: 'HOLD' },
    heavy: { mode: 'PLANE', model: 'heavy', review: 'HOLD' },
    'too-big': { mode: 'PLANE', err: OVERSIZE, errFile: 'stone-lion.glb · 14.8 MB' },
    approved: { mode: 'MARKER', model: 'glb', review: 'APPROVED' },
    rejected: { mode: 'PLANE', model: 'glb', review: 'REJECTED', reason: '模型像是用 AI 从图片生成的，第一版暂不接受。请换成实物扫描的模型后重新提审' },
    shared: { mode: 'PLANE', share: true },
  };
  const M = { from: '', mode: 'PLANE', model: '', review: '', reason: '', busy: '', err: '', errFile: '', gate: false, share: false, privacyOk: false, angle: 0 };
  function apply(state) {
    const p = PRESET[state] || PRESET.normal;
    Object.assign(M, { mode: 'PLANE', model: '', review: '', reason: '', busy: '', err: '', errFile: '', gate: false, share: false, angle: 0 }, p, { from: state });
    if (state === 'privacy') M.privacyOk = false;
  }
  const modeOf = (k) => MODES.find((m) => m.key === k) || MODES[0];

  // ---------- a CSS 3D stand-in for the scanned model (a street lantern), rotatable ----------
  const model3d = (cls) => `<div class="ar3-obj ${cls || ''}" aria-hidden="true"><div class="ar3-rot">
    <i class="f f1"></i><i class="f f2"></i><i class="f f3"></i><i class="f f4"></i><i class="cap"></i><i class="base"></i></div><span class="ar3-shadow"></span></div>`;

  if (!document.getElementById('ar3-css')) {
    const st = document.createElement('style'); st.id = 'ar3-css';
    st.textContent = `
.ar3{padding:0 18px 24px}
.ar3-sub{color:#8E8E93;font-size:15px;line-height:1.4;margin:6px 2px 4px}
.ar3-lbl{display:flex;justify-content:space-between;align-items:baseline;color:#8E8E93;font-size:13px;margin:22px 4px 8px}
.ar3-lbl .req{color:#FF6B6B;margin-left:2px}
.ar3-lbl .opt{color:#636366}
.ar3-img{position:relative;display:block;width:100%;aspect-ratio:16/9;border-radius:22px;border:0;background:#1C1C1E center/cover;overflow:hidden;padding:0}
.ar3-img .tag{position:absolute;left:12px;bottom:12px;background:rgba(0,0,0,.55);color:#fff;font-size:12px;padding:5px 10px;border-radius:12px;backdrop-filter:blur(10px)}
.ar3-img.sq{aspect-ratio:4/3}
.ar3-range{display:flex;align-items:center;gap:12px;height:52px;border-radius:18px;background:#1C1C1E;padding:0 16px;margin-top:8px;color:#fff;font-size:15px}
.ar3-range .tr{flex:1;height:4px;border-radius:2px;background:#3A3A3C;position:relative}
.ar3-range .tr b{position:absolute;left:0;top:0;bottom:0;width:60%;border-radius:2px;background:#fff}
.ar3-range .tr i{position:absolute;left:60%;top:50%;width:22px;height:22px;margin:-11px 0 0 -11px;border-radius:50%;background:#fff;box-shadow:0 1px 4px rgba(0,0,0,.4)}
.ar3-pick{display:flex;align-items:center;gap:12px;width:100%;min-height:64px;border-radius:22px;border:0;background:#1C1C1E;padding:10px 18px;color:#fff;text-align:left;font-family:inherit;box-sizing:border-box}
.ar3-pick .tx{flex:1;min-width:0}.ar3-pick b{display:block;font-size:17px;font-weight:600}.ar3-pick span{display:block;color:#8E8E93;font-size:14px;margin-top:2px}
.ar3-pick .chev{color:#636366}
.ar3-foot{color:#8E8E93;font-size:13px;line-height:1.45;margin:8px 6px 0}
.ar3-card{background:#161618;border-radius:22px;padding:6px 0}
.ar3-row{display:flex;gap:14px;align-items:center;width:100%;padding:12px 18px;min-height:64px;box-sizing:border-box;border:0;background:none;color:#fff;text-align:left;font-family:inherit}
.ar3-row+.ar3-row{border-top:.5px solid rgba(255,255,255,.08)}
.ar3-row .ic{flex:0 0 36px;height:36px;border-radius:12px;background:#2C2C2E;display:grid;place-items:center;color:#fff}
.ar3-row .tx{flex:1;min-width:0}.ar3-row b{display:block;font-size:16px;font-weight:600}.ar3-row span.s{display:block;color:#8E8E93;font-size:13px;line-height:1.4;margin-top:2px}
.ar3-row .chev{color:#636366}
.ar3-row:active{background:rgba(255,255,255,.05)}
.ar3-prog{height:4px;border-radius:2px;background:#2C2C2E;overflow:hidden;margin-top:8px}.ar3-prog b{display:block;height:100%;width:0;background:#fff;border-radius:2px;animation:ar3p 1.3s ease-out forwards}
@keyframes ar3p{to{width:100%}}
.ar3-spin{width:20px;height:20px;border-radius:50%;border:2.5px solid #3A3A3C;border-top-color:#fff;animation:ar3s .8s linear infinite}
@keyframes ar3s{to{transform:rotate(360deg)}}
.ar3-banner{display:flex;gap:10px;align-items:flex-start;padding:12px 14px;border-radius:18px;margin-top:10px;font-size:14px;line-height:1.45}
.ar3-banner.warn{background:rgba(255,159,10,.14);color:#FFB340}.ar3-banner.err{background:rgba(255,69,58,.14);color:#FF6961}
.ar3-banner div{display:flex;flex-direction:column;gap:2px}.ar3-banner span{color:#C7C7CC;font-size:13px}
.ar3-banner svg{flex:none;margin-top:1px}
.ar3-pv{background:#161618;border-radius:22px;overflow:hidden}
.ar3-stage{position:relative;height:230px;background:radial-gradient(120% 90% at 50% 30%,#2a2a2e,#111113 70%);touch-action:pan-y;cursor:grab;display:grid;place-items:center}
.ar3-stage .hint{position:absolute;left:0;right:0;bottom:10px;text-align:center;color:#8E8E93;font-size:12px}
.ar3-stage .who{position:absolute;left:12px;top:12px;background:rgba(0,0,0,.45);color:#C7C7CC;font-size:12px;padding:4px 10px;border-radius:12px}
.ar3-meta{display:flex;align-items:center;gap:10px;padding:14px 16px 4px}
.ar3-meta .tx{flex:1;min-width:0}.ar3-meta b{display:block;font-size:16px;font-weight:600;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.ar3-meta span{display:block;color:#8E8E93;font-size:13px;margin-top:2px}
.ar3-chip{flex:none;font-size:12px;font-weight:600;padding:4px 10px;border-radius:12px;background:#2C2C2E;color:#C7C7CC}
.ar3-chip.orange{background:rgba(255,159,10,.16);color:#FFB340}.ar3-chip.green{background:rgba(48,209,88,.16);color:#4CD964}.ar3-chip.red{background:rgba(255,69,58,.16);color:#FF6961}
.ar3-conv{display:inline-flex;align-items:center;gap:4px;margin:6px 16px 0;font-size:12px;color:#C7C7CC;background:#2C2C2E;border-radius:10px;padding:3px 8px}
.ar3-acts{display:flex;gap:8px;padding:12px 16px 16px}
.ar3-acts .btn{flex:1}
.ar3-pv .ar3-banner{margin:4px 16px 0}
.ar3-in{width:100%;box-sizing:border-box;height:56px;border-radius:18px;background:#1C1C1E;border:0;color:#fff;font-size:17px;font-family:inherit;padding:0 16px;outline:none}
.ar3-in::placeholder{color:#636366}
.ar3-bar{position:sticky;bottom:0;z-index:5;padding:12px 18px calc(18px + env(safe-area-inset-bottom,0px));background:linear-gradient(rgba(0,0,0,0),rgba(0,0,0,.92) 18px,#000 40px)}
.ar3-bar .fine{color:#8E8E93;font-size:13px;line-height:1.4;text-align:center;margin:0 6px 12px}
.ar3-bar .btn{width:100%;height:56px;border-radius:28px}
/* CSS stand-in model */
.ar3-obj{position:relative;width:90px;height:150px;perspective:600px}
.ar3-rot{position:absolute;inset:0;transform-style:preserve-3d;transform:rotateX(-12deg) rotateY(var(--a,30deg));transition:transform .5s cubic-bezier(.2,.8,.2,1)}
.ar3-obj.spin .ar3-rot{animation:ar3r 9s linear infinite}
@keyframes ar3r{from{transform:rotateX(-12deg) rotateY(0)}to{transform:rotateX(-12deg) rotateY(360deg)}}
.ar3-rot .f{position:absolute;left:15px;top:30px;width:60px;height:90px;background:linear-gradient(#ffcf7a,#e08a2e);border:3px solid #3b2414;box-sizing:border-box;box-shadow:inset 0 0 18px rgba(255,240,200,.8)}
.ar3-rot .f::before{content:'';position:absolute;inset:8px 26px;background:#3b2414}
.ar3-rot .f::after{content:'';position:absolute;left:6px;right:6px;top:40px;height:3px;background:#3b2414}
.ar3-rot .f1{transform:translateZ(30px)}.ar3-rot .f2{transform:rotateY(90deg) translateZ(30px)}.ar3-rot .f3{transform:rotateY(180deg) translateZ(30px)}.ar3-rot .f4{transform:rotateY(-90deg) translateZ(30px)}
.ar3-rot .cap{position:absolute;left:5px;top:-10px;width:80px;height:80px;background:#3b2414;transform:translateY(0) rotateX(90deg) translateZ(-40px);border-radius:8px}
.ar3-rot .base{position:absolute;left:10px;top:75px;width:70px;height:70px;background:#2a190e;transform:rotateX(90deg) translateZ(-45px)}
.ar3-shadow{position:absolute;left:5px;right:5px;bottom:-14px;height:22px;border-radius:50%;background:radial-gradient(rgba(0,0,0,.55),transparent 70%)}
@media (prefers-reduced-motion:reduce){.ar3-obj.spin .ar3-rot{animation:none}.ar3-rot{transition:none}.ar3-prog b{animation:none;width:100%}.ar3-spin{animation:none}}
/* sheets */
.ar3-sh{padding:0 18px 8px}
.ar3-sh .p{color:#C7C7CC;font-size:15px;line-height:1.5;margin:0 2px 12px}
.ar3-sh .h{font:600 17px var(--sysd,inherit);margin:22px 2px 10px;color:#fff}
.ar3-sh .ar3-card{background:#2C2C2E}
.ar3-sh .ar3-row .ic{background:rgba(255,255,255,.08)}
.ar3-opt{display:flex;align-items:center;gap:14px;width:100%;padding:12px 16px;min-height:64px;box-sizing:border-box;border:0;background:none;color:#fff;text-align:left;font-family:inherit}
.ar3-opt+.ar3-opt{border-top:.5px solid rgba(255,255,255,.08)}
.ar3-opt .tx{flex:1}.ar3-opt b{display:block;font-size:16px;font-weight:600}.ar3-opt span{display:block;color:#8E8E93;font-size:13px;margin-top:2px}
.ar3-opt .ck{width:22px;height:22px;border-radius:50%;border:1.5px solid #48484A;flex:none;display:grid;place-items:center}
.ar3-opt.on .ck{background:#fff;border-color:#fff;color:#000}
.ar3-steps{counter-reset:s;margin:0;padding:0;list-style:none}
.ar3-steps li{counter-increment:s;display:flex;gap:12px;align-items:flex-start;color:#C7C7CC;font-size:15px;line-height:1.45;padding:8px 0}
.ar3-steps li::before{content:counter(s);flex:0 0 26px;height:26px;border-radius:13px;background:#3A3A3C;color:#fff;font-size:13px;font-weight:700;display:grid;place-items:center}
.ar3-apps{display:flex;gap:8px;flex-wrap:wrap;margin:4px 0 0}
.ar3-apps span{background:#2C2C2E;border-radius:14px;padding:6px 12px;font-size:14px;color:#fff}
.ar3-no{display:flex;gap:10px;padding:12px 14px;border-radius:18px;background:rgba(255,69,58,.12);color:#FF8A84;font-size:14px;line-height:1.45}
.ar3-no b{color:#FF6961;display:block}.ar3-no span{color:#C7C7CC}
.ar3-gate{display:flex;flex-direction:column;align-items:center;gap:10px;padding:6px 0 4px}
.ar3-gate .bd{width:64px;height:64px;border-radius:32px;background:#2C2C2E;display:grid;place-items:center}
.ar3-gate b{font-size:19px}
.ar3-gate ul{list-style:none;margin:6px 0 0;padding:14px 16px;border-radius:18px;background:#2C2C2E;width:100%;box-sizing:border-box}
.ar3-gate li{display:flex;gap:10px;align-items:baseline;color:#C7C7CC;font-size:14px;line-height:1.5;padding:3px 0}
.ar3-gate li::before{content:'';flex:0 0 6px;height:6px;border-radius:3px;background:#8E8E93;transform:translateY(-2px)}
.ar3-recv{display:flex;gap:14px;align-items:center;padding:14px 16px;border-radius:20px;background:#2C2C2E}
.ar3-recv .ic{flex:0 0 48px;height:48px;border-radius:14px;background:rgba(255,255,255,.08);display:grid;place-items:center}
.ar3-recv b{display:block;font-size:16px}.ar3-recv span{display:block;color:#8E8E93;font-size:13px;margin-top:2px}
/* player AR (full-screen camera) */
.arp{position:absolute;inset:0;background:#000 url(assets/city-camera.jpg) center/cover;overflow:hidden}
.arp::after{content:'';position:absolute;inset:0;background:linear-gradient(rgba(0,0,0,.35),transparent 22%,transparent 62%,rgba(0,0,0,.55))}
.arp-top{position:absolute;left:16px;right:16px;top:calc(env(safe-area-inset-top,0px) + 54px);z-index:3;display:flex;justify-content:space-between;align-items:center}
.arp-exit{height:40px;padding:0 16px;border-radius:20px;border:0;background:rgba(30,30,32,.55);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:#fff;font:600 15px var(--sys,inherit);display:flex;align-items:center;gap:4px}
.arp-pill{position:absolute;left:16px;right:16px;bottom:calc(env(safe-area-inset-bottom,0px) + 34px);z-index:3;display:flex;gap:12px;align-items:center;padding:14px 16px;border-radius:24px;background:rgba(30,30,32,.62);backdrop-filter:blur(24px) saturate(1.4);-webkit-backdrop-filter:blur(24px) saturate(1.4)}
.arp-pill .mk{flex:0 0 52px;height:52px;border-radius:12px;background:#333 center/cover;border:2px solid rgba(255,255,255,.7)}
.arp-pill .tx{flex:1;min-width:0}.arp-pill b{display:block;font-size:16px;color:#fff}.arp-pill span{display:block;font-size:14px;color:rgba(255,255,255,.75);margin-top:2px}
.arp-give{flex:none;border:0;background:rgba(255,255,255,.14);color:#fff;font:600 13px var(--sys,inherit);padding:8px 12px;border-radius:16px}
.arp-aim{position:absolute;left:50%;top:44%;width:220px;height:220px;margin:-110px 0 0 -110px;z-index:2}
.arp-aim i{position:absolute;width:34px;height:34px;border:4px solid #fff;border-radius:6px;filter:drop-shadow(0 0 3px rgba(0,0,0,.55))}
.arp-aim i:nth-child(1){left:0;top:0;border-right:0;border-bottom:0}.arp-aim i:nth-child(2){right:0;top:0;border-left:0;border-bottom:0}.arp-aim i:nth-child(3){left:0;bottom:0;border-right:0;border-top:0}.arp-aim i:nth-child(4){right:0;bottom:0;border-left:0;border-top:0}
.arp-ret{position:absolute;left:50%;top:70%;width:150px;height:56px;margin:-28px 0 0 -75px;border-radius:50%;border:3px dashed rgba(255,255,255,.55);z-index:2;transition:border-color .2s}
.arp-ret.found{border:3px solid #fff;box-shadow:0 0 0 6px rgba(255,255,255,.18)}
.arp-ret.hunt{animation:arph 1.6s ease-in-out infinite}
@keyframes arph{0%,100%{transform:translateX(-26px)}50%{transform:translateX(26px)}}
.arp-mframe{position:absolute;left:50%;top:42%;width:190px;height:140px;margin:-70px 0 0 -95px;border-radius:14px;border:3px solid rgba(255,255,255,.5);z-index:2;background:center/cover;opacity:.92}
.arp-mframe.ok{border-color:#fff;box-shadow:0 0 0 6px rgba(255,255,255,.18)}
.arp-place{position:absolute;left:50%;z-index:2;transform:translateX(-50%) scale(1.25);transform-origin:50% 100%}
.arp-place.floor{top:calc(70% - 168px)}
.arp-place.onmark{top:calc(42% - 210px);transform:translateX(-50%) scale(1.05)}
.arp-in{animation:arpi .7s cubic-bezier(.2,.8,.2,1) both}
@keyframes arpi{from{opacity:0;transform:translateX(-50%) translateY(26px) scale(.9)}}
.arp-over{position:absolute;left:20%;right:20%;top:24%;z-index:2;border-radius:18px;overflow:hidden;box-shadow:0 18px 50px rgba(0,0,0,.5)}
.arp-over img{display:block;width:100%}
.arp-bub{position:absolute;left:24px;right:24px;bottom:calc(env(safe-area-inset-bottom,0px) + 40px);z-index:3;padding:14px 16px;border-radius:22px;background:rgba(30,30,32,.62);backdrop-filter:blur(24px);-webkit-backdrop-filter:blur(24px);color:#fff;font-size:15px;line-height:1.5}
.arp-tap{position:absolute;inset:0;z-index:1;border:0;background:none}
@media (prefers-reduced-motion:reduce){.arp-ret.hunt,.arp-in{animation:none}}
@media (prefers-reduced-transparency:reduce){.arp-pill,.arp-bub,.arp-exit{background:#1C1C1E;backdrop-filter:none;-webkit-backdrop-filter:none}}`;
    document.head.appendChild(st);
  }

  // ---------- creator: 显形 settings (publish → station → 扫码 · 显形) ----------
  const row = (ic, t, s, on, end) => { const tag = on ? 'button' : 'div'; return `<${tag} class="ar3-row"${at(on)}><span class="ic">${ic}</span><span class="tx"><b>${t}</b>${s ? `<span class="s">${s}</span>` : ''}</span>${end == null ? `<span class="chev">${I('chev', 14)}</span>` : end}</${tag}>`; };
  const importRows = () => `<div class="ar3-card">
      ${row(FILES, '从「文件」导入', 'GLB 或 USDZ · 单个文件最大 10MB', { ar3: 'files' })}
      ${row(I('share', 20), '从扫描 App 导入', '在 Scaniverse、Polycam 等 App 里点「分享」，选城瘾', { sheet: 'ar3-fromapp' })}
      ${row(I('info', 20), '怎么做 3D 模型', '用 iPhone 扫一件实物，导出后放进来', { sheet: 'ar3-howto' })}</div>`;
  function modelBlock() {
    if (M.busy) {
      const conv = M.busy === 'convert';
      return `<div class="ar3-card"><div class="ar3-row"><span class="ic">${CUBE}</span><span class="tx"><b>${conv ? '正在把 USDZ 转成 GLB' : '上传中'}</b><span class="s">${conv ? 'xinhao-lantern.usdz · 7.1 MB' : 'xinhao-lantern.glb · 6.4 MB'}</span><div class="ar3-prog"><b></b></div></span><span class="ar3-spin" aria-label="进行中"></span></div></div>`;
    }
    if (!M.model) {
      const err = M.err ? `<div class="ar3-banner err">${I('warn', 18)}<div><b>${esc(M.err)}</b><span>${esc(M.errFile)}</span></div></div>` : '';
      return `${err}${err ? '<div style="height:10px"></div>' : ''}${importRows()}<p class="ar3-foot">没有模型时，玩家看到的是显形图做成的立牌</p>`;
    }
    const m = MODELS[M.model];
    const [lab, tone] = REVIEW[M.review] || REVIEW.HOLD;
    const warn = m.heavy ? `<div class="ar3-banner warn">${I('warn', 18)}<div><b>模型偏大，部分手机可能跑不动</b><span>${m.faces}，建议 10 万个面以内</span><span>${m.tex}，建议 2048×2048 以内</span><span>跑不动的手机会自动改成镜头叠图</span></div></div>` : '';
    const rej = M.review === 'REJECTED' ? `<div class="ar3-banner err">${I('error', 18)}<div><b>未通过</b><span>${esc(M.reason)}</span></div></div>` : '';
    const acts = M.review === 'REJECTED'
      ? `<button class="btn primary small"${at({ ar3: 'resubmit' })}>重新提审</button><button class="btn secondary small"${at({ ar3: 'replace' })}>替换</button>`
      : `<button class="btn secondary small"${at({ ar3: 'rotate' })}>转动模型</button><button class="btn secondary small"${at({ ar3: 'replace' })}>替换</button>`;
    return `<div class="ar3-pv">
      <div class="ar3-stage" data-ar3-stage role="img" aria-label="3D 模型预览，左右拖动可转动"><span class="who">本人预览</span>${model3d()}<span class="hint">左右拖动转动</span></div>
      <div class="ar3-meta"><span class="tx"><b>${esc(m.name)}</b><span>${m.size} · ${m.faces} · ${m.tex}</span></span><span class="ar3-chip ${tone}">${lab}</span></div>
      ${m.from ? `<span class="ar3-conv">${I('check', 12)} 已从 USDZ 转成 GLB</span>` : ''}
      ${warn}${rej}
      <div class="ar3-acts">${acts}<button class="btn secondary small" aria-label="删除 3D 模型"${at({ ar3: 'remove' })}>${I('trash', 16)}</button></div></div>
      ${M.review === 'HOLD' ? '<p class="ar3-foot">审核通过前只有你能看到；玩家先看到显形图做成的立牌。审核进度也在「设置 · 隐私与定位 · 我的待审媒体」</p>' : ''}
      ${M.review === 'APPROVED' ? '<p class="ar3-foot">已通过审核，玩家扫中这一站后就能看到它</p>' : ''}`;
  }
  function editor() {
    const mode = modeOf(M.mode);
    const marker = M.mode === 'MARKER' ? `<div class="ar3-lbl"><span>识别图（现场那件实物的正面照片）<i class="req">*</i></span></div>
      <button class="ar3-img sq" style="background-image:url(assets/shanghai-slice.jpg)" aria-label="更换识别图"${at({ toast: '已更换识别图' })}><span class="tag">${I('camera', 12)} 识别图</span></button>` : '';
    const model = M.mode !== 'NONE' ? `<div class="ar3-lbl"><span>3D 模型</span><span class="opt">选填</span></div>${modelBlock()}` : '';
    const fine = M.model && M.review === 'HOLD' ? '3D 模型审核通过前，玩家看到的是显形图' : '保存后可以在预览里试一下这一站';
    return `<div class="ar3">
      <div class="ar3-sub">第 3 站 · 外滩信号塔 · 扫完东西出现在镜头里</div>
      <div class="ar3-lbl"><span>显形图<i class="req">*</i></span></div>
      <button class="ar3-img" style="background-image:url(assets/fe-night.jpg)" aria-label="更换显形图"${at({ toast: '已更换显形图' })}><span class="tag">${I('camera', 12)} 显形图</span></button>
      <div class="ar3-lbl"><span>图片宽度（%）</span></div>
      <div class="ar3-range" aria-label="图片宽度 60%"><span class="tr"><b></b><i></i></span><span>60</span></div>
      <div class="ar3-lbl"><span>东西怎么出来</span></div>
      <button class="ar3-pick"${at({ sheet: 'ar3-mode' })}><span class="tx"><b>${mode.label}</b><span>${mode.sub}</span></span><span class="chev">${I('chev', 16)}</span></button>
      <p class="ar3-foot">手机跑不动时自动回落成镜头上叠一张图，这一站照样走得完</p>
      ${marker}${model}
      <div class="ar3-lbl"><span>奖励分</span></div>
      <input class="ar3-in" type="number" inputmode="numeric" placeholder="0 至 200" value="20" aria-label="奖励分">
    </div>
    <div class="ar3-bar"><div class="fine">${fine}</div><button class="btn primary"${at({ toast: '已保存' })}>保存</button></div>`;
  }

  P.sheets = P.sheets || {};
  // C · ≤ 6 options picker
  P.sheets['ar3-mode'] = () => `<h4>东西怎么出来</h4><div class="ar3-sh"><div class="ar3-card">${MODES.map((m) => `<button class="ar3-opt${M.mode === m.key ? ' on' : ''}" role="radio" aria-checked="${M.mode === m.key}"${at({ ar3: 'mode', v: m.key })}><span class="tx"><b>${m.label}</b><span>${m.sub}</span></span><span class="ck">${M.mode === m.key ? I('check', 14) : ''}</span></button>`).join('')}</div>
    <p class="ar3-foot">选「放在地上」或「认一张图」后可以加 3D 模型</p></div>`;
  // D · content-heavy how-to
  P.sheets['ar3-howto'] = () => ({ tall: true, title: '导入 3D 模型', sub: '把现场的一件实物扫成模型，玩家扫中这一站时它会出现在镜头里',
    html: `<div class="ar3-sh">
      <div class="h">用 iPhone 相机扫</div>
      <ol class="ar3-steps"><li>把实物放在光线均匀的地方，四周留出空间</li><li>绕着它慢慢走一圈，从高、中、低三个角度拍</li><li>生成后导出为 USDZ</li></ol>
      <p class="ar3-foot" style="margin:2px 2px 0">iPhone 自带的物体扫描（Object Capture）需要带激光雷达（LiDAR）的 iPhone，例如 iPhone 12 Pro 及之后的 Pro 机型</p>
      <div class="h">用扫描 App</div>
      <div class="ar3-apps"><span>Scaniverse</span><span>Polycam</span><span>KIRI Engine</span></div>
      <ol class="ar3-steps" style="margin-top:8px"><li>在 App 里扫好并打开这个模型</li><li>点「分享」或「导出」，格式选 GLB 或 USDZ</li><li>在分享面板里选「城瘾」，或先存到「文件」</li></ol>
      <div class="h">文件要求</div>
      <div class="ar3-card">
        ${row(CUBE, 'GLB 或 USDZ', 'USDZ 会自动转成 GLB', null, '')}
        ${row(FILES, '单个文件最大 10MB', '太大时先在扫描 App 里降低精度再导出', null, '')}
        ${row(I('sparkle', 20), '建议 10 万个面以内，贴图 2048×2048 以内', '再大的话，部分手机会改成镜头叠图', null, '')}
      </div>
      <div class="h">暂不接受</div>
      <div class="ar3-no">${I('error', 18)}<div><b>用 AI 从图片生成的 3D 模型</b><span>第一版只收实物扫描的模型。生成式 AI 内容需要先完成备案，备案后再开放</span></div></div>
      <div class="h">审核</div>
      <p class="p">上传后进入审核，通过前只有你能看到。只上传你有权使用的东西：别人的作品、带商标或人像的物品请先取得授权。</p>
    </div>
    <div class="dock-legal"><p class="legal-pin">上传即表示你有权使用这个模型</p><button class="btn primary"${at({ ar3: 'files' })}>从「文件」导入</button><button class="btn line"${at({ sheet: 'ar3-fromapp' })}>从扫描 App 导入</button></div>` });
  // C · short steps for the share-sheet import
  P.sheets['ar3-fromapp'] = () => `<h4>从扫描 App 导入</h4><div class="ar3-sh">
    <ol class="ar3-steps"><li>在 Scaniverse、Polycam 或 KIRI Engine 里打开扫好的模型</li><li>点「分享」，格式选 GLB 或 USDZ</li><li>在分享面板里选「城瘾」，回到这一站就能用</li></ol>
    <button class="btn primary" data-close>知道了</button></div>`;
  // C · arrived from the share sheet
  P.sheets['ar3-share'] = () => `<h4>收到一个 3D 模型</h4><div class="ar3-sh">
    <div class="ar3-recv"><span class="ic">${CUBE}</span><div><b>xinhao-lantern.usdz</b><span>来自 Polycam · 7.1 MB · USDZ 会转成 GLB</span></div></div>
    <div class="h" style="margin-top:18px">用在哪一站</div>
    <div class="ar3-card">${[['第 3 站 · 外滩信号塔', '扫码 · 显形 · 放在地上', true], ['第 5 站 · 和平饭店', '扫码 · 显形 · 认一张图', false]].map(([t, s, on]) => `<button class="ar3-opt${on ? ' on' : ''}" role="radio" aria-checked="${on}"><span class="tx"><b>${t}</b><span>${s}</span></span><span class="ck">${on ? I('check', 14) : ''}</span></button>`).join('')}</div>
    <p class="ar3-foot">只列出这个主题里开了 AR 的显形站</p>
    <button class="btn primary"${at({ ar3: 'useShared' })}>用在这一站</button></div>`;
  // C · privacy gate before the first upload (components/cy/privacy-gate)
  P.sheets['ar3-privacy'] = () => `<div class="ar3-sh"><div class="ar3-gate"><span class="bd">${I('lock', 28)}</span><b>隐私保护</b>
    <ul><li>仅在你使用对应功能时收集必要信息</li><li>可随时在「设置 · 隐私与定位」中撤回授权</li></ul></div>
    <div class="dock-legal"><p class="legal-pin">继续即表示同意《用户服务协议》《隐私保护指引》</p><button class="btn primary"${at({ ar3: 'agree' })}>同意并继续</button><button class="btn line" data-close>暂不同意</button></div></div>`;

  P.page({
    id: 'station-reveal', title: '显形', area: '发布', route: '/pages/publish/temp/index（扫码 · 显形）',
    states: Object.keys(PRESET),
    nav: { title: '显形' },
    render: ({ state }) => { if (M.from !== state) apply(state); return editor(); },
    bind: (root, { state }) => {
      const repaint = () => P.nav.setState(state);
      const go = (s) => { M.from = ''; P.nav.setState(s); };
      if (M.busy) root._t = setTimeout(() => { if (!root.isConnected) return; P.haptic && P.haptic('success'); go(M.busy === 'convert' ? 'usdz' : 'review'); }, reduce() ? 300 : 1400);
      if (M.gate) setTimeout(() => P.openSheet('ar3-privacy'), 380);
      if (M.share) setTimeout(() => P.openSheet('ar3-share'), 380);
      const stage = root.querySelector('[data-ar3-stage]');
      if (stage) {
        const rot = stage.querySelector('.ar3-rot');
        const set = () => rot.style.setProperty('--a', (30 + M.angle) + 'deg');
        set();
        let x0 = null, a0 = 0;
        stage.addEventListener('pointerdown', (e) => { x0 = e.clientX; a0 = M.angle; rot.style.transition = 'none'; stage.setPointerCapture(e.pointerId); });
        stage.addEventListener('pointermove', (e) => { if (x0 == null) return; M.angle = a0 + (e.clientX - x0) * 0.8; set(); });
        const end = () => { x0 = null; rot.style.transition = ''; };
        stage.addEventListener('pointerup', end); stage.addEventListener('pointercancel', end);
        P._ar3Rotate = () => { M.angle += 45; set(); };
      }
      P._ar3 = { repaint, go };
    },
  });
  // one capture listener for page + sheet actions (data-ar3)
  if (!P._ar3Hooks) {
    P._ar3Hooks = true;
    document.addEventListener('click', (e) => {
      const b = e.target.closest('[data-ar3]'); if (!b || b.disabled || !P._ar3) return;
      e.stopPropagation(); e.preventDefault();
      const a = b.dataset.ar3; const { repaint, go } = P._ar3;
      const inSheet = !!b.closest('.sheet,.asheet,.dialog');
      const after = (fn) => { if (inSheet) { P.closeOverlays(); setTimeout(fn, 280); } else fn(); };
      if (a === 'mode') { M.mode = b.dataset.v; P.haptic && P.haptic('selection'); after(repaint); }
      else if (a === 'files') after(() => { if (!M.privacyOk) { P.openSheet('ar3-privacy'); return; } P.toast('已选择 xinhao-lantern.glb'); go('uploading'); });
      else if (a === 'agree') { M.privacyOk = true; after(() => { P.toast('已选择 xinhao-lantern.glb'); go('uploading'); }); }
      else if (a === 'useShared') { M.privacyOk = true; after(() => go('converting')); }
      else if (a === 'rotate') { P._ar3Rotate && P._ar3Rotate(); }
      else if (a === 'resubmit') { P.toast('已重新提审'); go('review'); }
      else if (a === 'replace') P.openActionSheet({ title: '替换 3D 模型', items: [{ t: '从「文件」导入', state: 'uploading' }, { t: '从扫描 App 导入', sheet: 'ar3-fromapp' }, { t: '怎么做 3D 模型', sheet: 'ar3-howto' }] });
      else if (a === 'remove') P.openDialog({ title: '删除 3D 模型？', msg: '删除后玩家看到的是显形图做成的立牌', ok: '删除', cancel: '取消', danger: true, alert: true, then: { state: 'normal' } });
    }, true);
  }

  // ---------- player: AR reveal (play → 扫码站 · 显形), full-screen camera (type E) ----------
  const REPLY = '欢迎来到外滩信号塔。这盏灯 1907 年就挂在这里，给进港的船报时。';
  const PL = {
    normal: { pill: ['外滩信号塔', '对准这一站的码'], aim: true, next: 'plane-find' },
    'plane-find': { pill: ['外滩信号塔', '对着地面慢慢移动手机'], ret: 'hunt', give: true, auto: 'plane-found' },
    'plane-found': { pill: ['外滩信号塔', '点一下屏幕，把它放在这儿'], ret: 'found', give: true, next: 'plane-placed' },
    'plane-placed': { place: 'floor', bub: true },
    'marker-find': { pill: ['外滩信号塔', '对准这张图'], mk: true, frame: '', give: true, auto: 'marker-tracked' },
    'marker-tracked': { frame: 'ok', place: 'onmark', bub: true },
    fallback: { over: true, bub: true },
  };
  P.page({
    id: 'ar-reveal', title: '显形 · AR', area: '玩法', route: '/pages/playkit（扫码 · 显形 · cy-scan-ar）',
    states: Object.keys(PL), nav: false, large: false, dockHide: true,
    render: ({ state }) => {
      const s = PL[state] || PL.normal;
      const pill = s.pill ? `<div class="arp-pill">${s.mk ? '<span class="mk" style="background-image:url(assets/shanghai-slice.jpg)" role="img" aria-label="要找的那张图"></span>' : ''}<div class="tx"><b>${s.pill[0]}</b><span>${s.pill[1]}</span></div>${s.give ? `<button class="arp-give" aria-label="看不到，改成镜头叠图"${at({ state: 'fallback' })}>看不到？改成叠图</button>` : ''}</div>` : '';
      return `<div class="arp" role="img" aria-label="相机取景">
        ${s.next ? `<button class="arp-tap" aria-label="${state === 'normal' ? '模拟扫中这一站的码' : '把它放在这儿'}"${at({ state: s.next })}></button>` : ''}
        ${s.aim ? '<div class="arp-aim" aria-hidden="true"><i></i><i></i><i></i><i></i></div>' : ''}
        ${s.ret ? `<div class="arp-ret ${s.ret}" aria-hidden="true"></div>` : ''}
        ${s.frame != null ? `<div class="arp-mframe ${s.frame}" style="background-image:url(assets/shanghai-slice.jpg)" aria-hidden="true"></div>` : ''}
        ${s.place ? `<div class="arp-place ${s.place} arp-in">${model3d(reduce() ? '' : 'spin')}</div>` : ''}
        ${s.over ? '<div class="arp-over arp-in" style="left:20%;right:20%"><img src="assets/fe-night.jpg" alt="显形出来的图"></div>' : ''}
        <div class="arp-top"><button class="arp-exit" data-back aria-label="退出">${I('back', 16)}退出</button></div>
        ${pill}${s.bub ? `<div class="arp-bub">${REPLY}</div>` : ''}</div>`;
    },
    bind: (root, { state }) => {
      const s = PL[state] || PL.normal;
      if (s.auto) root._t = setTimeout(() => { if (root.isConnected) { P.haptic && P.haptic('selection'); P.nav.setState(s.auto); } }, reduce() ? 500 : 1800);
      if (s.place) P.haptic && P.haptic('success');
    },
  });
})(window.Proto);
