/* 小程序 · 手机号绑定 (storyboard frames 1–5 and the mini-program companions).
   Drawn from the live mini-program on chengyin master, not from iOS: rpx → px = × 402 / 750, colours from style/tokens.wxss.
     mp-checkout  pages/topic/components/cy/self-play-checkout/index.{wxml,wxss}
     mp-profile   pages/gerenziliao/gerenziliao.{wxml,wxss}
     dialog       components/cy/modal + components/cy/modal-host (input, contact button) · toast · loading-mask · consent-check
     mp-home      pages/index/index + components/cy/privacy-gate
   WeChat's own steps (number panel, payment, support chat) are plain labelled stand-ins. */
(function (P) {
  'use strict';
  const S = P.link, { T, L, mask, SAMPLE } = S;
  const esc = P.esc;
  const topic = () => (P.data.tt && P.data.tt.findTopic ? P.data.tt.findTopic() : { title: '老建筑年份线索', cover: 'assets/shanghai-slice.jpg' });

  /* components/cy/icon paths */
  const IC = {
    right: '<path d="M9 5L16 12L9 19"/>', back: '<path d="M15 19L8 12L15 5"/>', close: '<path d="M16 16L8 8M16 8L8 16"/>',
    edit: '<path d="M12 8 4 16v4h4l8-8M12 8l2.87-2.87c.4-.4.6-.6.82-.67.2-.06.42-.06.62 0 .23.08.43.27.82.67l1.74 1.74c.4.4.6.6.67.82.06.2.06.42 0 .62-.08.23-.27.43-.67.82L16 12M12 8l4 4"/>',
    image: '<rect x="3" y="4.5" width="18" height="15" rx="3.5"/><circle cx="8.6" cy="10" r="1.6"/><path d="M20.5 15.5L15.8 10.8L8.5 18.1"/>',
    finance: '<rect x="3" y="5" width="18" height="14" rx="3"/><path d="M3 9h18M3 11h18M7 15h4"/>', walk: '<path d="M15 6V21M9 18L15 21L21 18V3L15 6M9 18L3 21V6L9 3L15 6M9 18V3"/>',
  };
  const ic = (n, s) => `<svg class="mpi" width="${s}" height="${s}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${IC[n]}</svg>`;

  const css = document.createElement('style'); css.id = 'mp-link-css';
  css.textContent = `
.screen[data-page^="mp-"]{overflow:hidden;background:#000}
.mp{--r:calc(402px / 750);position:absolute;inset:0;background:#000;color:#F8F8F8;font:400 calc(28*var(--r))/1.45 -apple-system,"PingFang SC",system-ui,sans-serif}
.mp button{font:inherit;color:inherit;border:0;background:none;padding:0;margin:0;cursor:pointer;text-align:left}
.mp button:active{opacity:.75}
.mp .mpi{display:block;flex:none}
.mp-cap{position:absolute;right:7px;top:60px;width:87px;height:32px;border-radius:16px;z-index:5;display:flex;align-items:center;background:rgba(0,0,0,.3);box-shadow:inset 0 0 0 .5px rgba(255,255,255,.32);pointer-events:none}
.mp-cap i{flex:1;display:grid;place-items:center}.mp-cap i+i{border-left:.5px solid rgba(255,255,255,.3);height:18px}
.mp-nav{position:absolute;left:0;right:0;top:0;height:98px;z-index:4;display:flex;align-items:flex-end;justify-content:center;padding-bottom:calc(12*var(--r));background:linear-gradient(to bottom,rgba(0,0,0,.78) 0%,rgba(0,0,0,.35) 55%,rgba(0,0,0,0) 100%)}
.mp-nav b{font-size:calc(36*var(--r));font-weight:600;line-height:calc(72*var(--r))}
.mp-back{position:absolute;left:calc(32*var(--r));bottom:calc(12*var(--r));width:calc(72*var(--r));height:calc(72*var(--r));border-radius:50%;display:grid;place-items:center}
.mp-back::after{content:"";position:absolute;inset:-3px}
.mp-back.pill{background:rgba(28,28,30,.72)!important}
.mp-back.bare{left:2px;width:44px;height:44px;bottom:0}
.mp-sc{position:absolute;inset:98px 0 0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none;padding:0 calc(32*var(--r))}
.ck-in{animation:mp-in .45s cubic-bezier(.2,.82,.2,1)}
@keyframes mp-in{from{transform:translateX(100%)}}
/* checkout */
.mpc-hero{position:relative;margin-top:calc(24*var(--r));height:calc(360*var(--r));border-radius:calc(40*var(--r));overflow:hidden;background:#0A0A0B center/cover}
.mpc-hero::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 35%,rgba(0,0,0,.8) 100%)}
.mpc-hero>div{position:absolute;left:calc(28*var(--r));right:calc(28*var(--r));bottom:calc(24*var(--r));z-index:1}
.mpc-hero b{display:block;font-size:calc(36*var(--r));font-weight:700;line-height:1.3}
.mpc-hero span{display:inline-block;margin:calc(16*var(--r)) calc(12*var(--r)) 0 0;padding:calc(6*var(--r)) calc(16*var(--r));border-radius:99px;background:rgba(255,255,255,.16);font-size:12px}
.mpc-h{margin:calc(40*var(--r)) 0 calc(18*var(--r));font-size:calc(28*var(--r));font-weight:700}
.mpc-card{background:#19191C;border-radius:calc(32*var(--r));padding:0 calc(28*var(--r))}
.mpc-f{width:100%;min-height:calc(96*var(--r));display:flex;align-items:center;justify-content:space-between;gap:calc(24*var(--r))}
.mpc-f .k,.mpc-r .k{font-size:calc(29*var(--r));color:#C7C7C7;flex:none}
.mpc-f .v{flex:1;min-width:0;text-align:right;font-size:calc(28*var(--r))}.mpc-f .v.s{font-size:calc(26*var(--r));color:#C7C7C7}
.mpc-f .v.b{font-weight:500}.mpc-f.alert .v{color:#E5484D}
.mpc-f .mpi{color:#C7C7C7}
.mpc-f input,.mpc-pr input{flex:1;min-width:0;border:0;outline:0;background:none;color:#F8F8F8;font:calc(28*var(--r)) -apple-system,"PingFang SC",sans-serif;text-align:right;height:44px}
.mp input::placeholder{color:#A8A8A8;opacity:1}
.mpc-r{display:flex;justify-content:space-between;padding:calc(24*var(--r)) calc(4*var(--r))}.mpc-r .v{font-size:calc(29*var(--r));font-weight:500}.mpc-r .v.m{color:#22C55E}
.mpc-rows{padding-top:calc(16*var(--r));padding-bottom:calc(16*var(--r))}
.mpc-tot{padding:calc(24*var(--r)) calc(4*var(--r)) calc(20*var(--r))}.mpc-tot span{display:block;font-size:12px;color:#C7C7C7}.mpc-tot b{display:block;margin-top:4px;font-size:calc(48*var(--r));font-weight:800;line-height:1.1}
.mpc-tr{display:flex;justify-content:space-around;margin-top:calc(48*var(--r));font-size:12px;color:#C7C7C7;text-align:center}.mpc-tr div{flex:1;display:grid;justify-items:center;gap:5px}
.mpc-pr{display:flex;align-items:center;gap:calc(16*var(--r));padding:calc(12*var(--r)) 0;min-height:calc(120*var(--r))}
.mpc-pr .k{flex:none;font-size:calc(29*var(--r));color:#C7C7C7}
.mpc-pr input{max-width:calc(280*var(--r));margin-left:auto;padding:0 8px;height:44px;border-radius:calc(16*var(--r));background:#141416}
.mpc-pr button{flex:none;position:relative;height:calc(60*var(--r));padding:0 calc(24*var(--r));border-radius:99px;background:#F8F8F8!important;color:#0A0A0A!important;font-size:12px!important;font-weight:600!important}
.mpc-pr button::after{content:"";position:absolute;inset:-6px -2px}
.mpc-pr button.x{background:none!important;color:#C7C7C7!important;font-weight:400!important}
.mpc-pr .ok{margin-left:auto;padding:3px 8px;border-radius:99px;background:rgba(34,197,94,.14);color:#22C55E;font-size:12px;font-weight:600}
.mpc-e{padding-bottom:calc(24*var(--r));text-align:right;font-size:12px;color:#FF6961}
.mpc-bar{margin-top:calc(48*var(--r));padding:calc(16*var(--r)) 0 calc(96*var(--r) + 20px)}
.mpc-ag{width:100%;display:flex;gap:calc(16*var(--r));align-items:flex-start;min-height:44px;padding:calc(16*var(--r)) 0!important;font-size:12px!important;line-height:1.5!important;color:#C7C7C7!important}
.mpc-ag i{flex:none;width:20px;height:20px;border-radius:50%;box-shadow:inset 0 0 0 1.5px #A8A8A8;display:grid;place-items:center;color:#0A0A0A}.mpc-ag.on i{background:#F8F8F8;box-shadow:none}.mpc-ag:not(.on) i svg{display:none}
.mpc-ag.alert{color:#D58300!important}.mpc-ag.alert i{box-shadow:inset 0 0 0 1.5px #D58300}
.mpc-pay{display:flex;align-items:center;margin-top:calc(20*var(--r))}
.mpc-pay b{display:block;font-size:calc(50*var(--r));font-weight:800;line-height:1.2}.mpc-pay small{font-size:12px;color:#C7C7C7}
.mpc-pay button{margin-left:auto;height:calc(96*var(--r));padding:0 calc(58*var(--r));border-radius:99px;background:#fff!important;color:#000!important;font-size:calc(31*var(--r))!important;font-weight:600!important}
/* profile */
.mpp-bg{position:absolute;left:0;right:0;top:0;height:calc(640*var(--r));overflow:hidden}.mpp-bg img{width:110%;height:110%;margin:-5%;object-fit:cover;filter:blur(21px);transform:scale(1.06)}
.mpp-bg::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.35) 0%,rgba(0,0,0,.45) 55%,#000 100%)}
.mp-sc.p{inset:0;padding-top:98px}
.mpp-hd{position:relative;display:flex;flex-direction:column;align-items:center;padding-top:calc(32*var(--r))}
.mpp-hd img{width:calc(208*var(--r));height:calc(208*var(--r));border-radius:50%;object-fit:cover;display:block}
.mpp-ed{width:44px;height:44px;margin-top:-23px!important;display:grid;place-items:center;position:relative}.mpp-ed i{width:30px;height:30px;border-radius:50%;background:#F8F8F8;color:#0A0A0A;border:2px solid #000;display:grid;place-items:center}
.mpp-hd b{margin-top:calc(24*var(--r));font-size:calc(36*var(--r));font-weight:700}
.mpp-hb{min-height:44px;margin-top:4px!important;display:flex;align-items:center}.mpp-hb span{height:30px;padding:0 13px;border-radius:99px;display:flex;align-items:center;gap:6px;font-size:12px;background:rgba(0,0,0,.38)}
.mpp-g{position:relative;margin-top:calc(32*var(--r));border-radius:calc(32*var(--r));background:#0A0A0B;overflow:hidden}
.mpp-r{position:relative;width:100%;display:flex;align-items:center;gap:calc(16*var(--r));min-height:calc(104*var(--r));padding:0 calc(24*var(--r)) 0 calc(32*var(--r))!important}
.mpp-r+.mpp-r::before{content:"";position:absolute;left:calc(32*var(--r));right:0;top:0;height:.5px;background:rgba(255,255,255,.16)}
.mpp-r .v{flex:1;text-align:right;color:#A8A8A8}.mpp-r .mpi{color:#A8A8A8}.mpp-r em{font-style:normal;margin-left:auto;padding:2px 8px;border-radius:99px;background:rgba(255,255,255,.08);font-size:12px;color:#A8A8A8}
.mpp-ft{position:absolute;left:0;right:0;bottom:0;z-index:3;background:#000;padding:calc(24*var(--r)) calc(32*var(--r)) 34px}.mpp-ft button{width:100%;height:calc(88*var(--r));border-radius:99px;background:#F8F8F8!important;color:#0A0A0A!important;font-size:calc(32*var(--r))!important;font-weight:700!important;text-align:center!important}
/* dialog (cy-modal + modal-host) */
.mp-ov{position:absolute;inset:0;z-index:10;display:flex;flex-direction:column;background:rgba(0,0,0,.6);animation:mp-f .2s ease-out}
.mp-ov .mid{flex:1;min-height:0;display:grid;place-items:center}
@keyframes mp-f{from{opacity:0}}@keyframes mp-pop{from{transform:scale(.92);opacity:0}}@keyframes mp-up{from{transform:translateY(100%)}}
.mo{position:relative;width:calc(640*var(--r));padding:calc(16*var(--r)) calc(32*var(--r)) calc(24*var(--r));border-radius:calc(32*var(--r));background:#4D4D4D;animation:mp-pop .32s cubic-bezier(.3,1.25,.5,1)}
.mp .mo-x{position:absolute;right:0;top:calc(16*var(--r));width:47px;height:47px;display:grid;place-items:center;color:#C7C7C7}
.mo h3{margin:0 0 calc(16*var(--r));min-height:47px;padding:0 47px;display:grid;place-items:center;text-align:center;font-size:calc(34*var(--r));line-height:1.35;font-weight:700}
.mo p{margin:0 0 calc(24*var(--r));font-size:calc(28*var(--r));line-height:1.6;color:#C7C7C7;text-align:center;text-wrap:pretty}
.mo .ed p{text-align:left;line-height:1.5}
.mo .inp{width:100%;height:47px;margin:0 0 calc(24*var(--r))!important;padding:0 calc(24*var(--r))!important;border-radius:calc(16*var(--r));background:#5C5C5C!important;font-size:calc(28*var(--r))!important;display:flex;align-items:center;letter-spacing:.04em;font-variant-numeric:tabular-nums}
.mo .inp .ph{color:#D6D6D6;letter-spacing:0}
.mo .inp .lk-car{height:18px}
.mo .ct{display:grid!important;place-items:center;width:100%;height:47px;margin:0 0 calc(24*var(--r))!important;border-radius:calc(16*var(--r))}
.mo .bs{display:flex;gap:calc(16*var(--r))}
.mo .bs button,.mo .ct{min-width:0;min-height:47px;text-align:center!important;font-size:calc(32*var(--r))!important;font-weight:700!important;line-height:1.3!important}
.mo .bs button{flex:1;padding:8px 10px!important;border-radius:calc(32*var(--r))}
.mo .two,.mo .ct{background:rgba(255,255,255,.04)!important;color:#CACACA!important}.mo .ct{font-size:calc(28*var(--r))!important;font-weight:400!important}
.mo .pri{background:#F8F8F8!important;color:#0A0A0A!important}
.mp-ov .kpad{animation:mp-up .3s cubic-bezier(.4,0,.2,1)}
.mp .kpad button{font:400 25px var(--sysd);text-align:center}.mp .kpad button:not(.del){background:#6B6B6E}
.mp-ld{position:absolute;inset:0;z-index:12;display:grid;place-content:center;justify-items:center;gap:17px;background:rgba(0,0,0,.6);backdrop-filter:blur(13px);-webkit-backdrop-filter:blur(13px);font-size:15px;letter-spacing:.04em}
.mp-ld i{width:34px;height:34px;border-radius:50%;border:1.6px solid rgba(255,255,255,.16);border-top-color:#F8F8F8;animation:spin .7s linear infinite}
.mp-to{position:absolute;left:50%;bottom:120px;z-index:14;max-width:calc(600*var(--r));width:max-content;padding:11px 17px;border-radius:24px;background:#4D4D4D;font-size:15px;line-height:1.4;text-align:center;opacity:0;transform:translate(-50%,8px);transition:opacity .15s,transform .32s cubic-bezier(.3,1.25,.5,1);pointer-events:none}
.mp-to.in{opacity:1;transform:translate(-50%,0)}.mp-to.lift{bottom:216px}
/* stand-ins for WeChat's own steps */
.mp-ov.bot{justify-content:flex-end}
.wx{padding:20px 16px 34px;background:#2C2C2E;border-radius:16px 16px 0 0;display:grid;gap:10px;animation:mp-up .3s cubic-bezier(.4,0,.2,1)}
.wx small{font-size:13px;color:#C7C7C7;text-align:center}.wx b{font-size:17px;text-align:center;margin-bottom:8px}
.wx button{height:48px;border-radius:12px;background:#48484A!important;text-align:center!important;font-size:16px!important;font-weight:600!important}
/* home + privacy gate */
.mph{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.55),rgba(0,0,0,.25) 45%,rgba(0,0,0,.65)),url(assets/home-bg.jpg) center 70%/cover;padding:54px 23px}
.mph .logo{height:44px;display:flex;align-items:center}.mph .w{display:flex;justify-content:space-between;align-items:center;font:700 38px/1 var(--cond);margin:10px 0 24px}
.mph .w button{width:44px;height:44px;border-radius:50%;overflow:hidden}.mph .w img{width:100%;height:100%;display:block}
.mph .l{display:flex;align-items:baseline;gap:10px;min-height:46px;font-size:25px;font-weight:700}.mph .l i{font:600 16px var(--cond);letter-spacing:.6px}
.mph .l.g{flex-direction:column;gap:2px;margin-top:44px}.mph .l.g+.l.g{margin-top:34px}
.pg{position:relative;margin:0 calc(24*var(--r)) calc(24*var(--r) + 10px);padding:14px 20px 12px;border-radius:24px;background:#1C1C1E;display:flex;flex-direction:column;align-items:center;text-align:center;animation:mp-up .3s cubic-bezier(.4,0,.2,1)}
.pg u{width:39px;height:5px;border-radius:9px;background:rgba(255,255,255,.2);margin-bottom:28px}
.pg h3{margin:0;font-size:calc(44*var(--r));line-height:1.3;font-weight:800}
.pg .t{margin-top:13px;display:grid;gap:4px;font-size:15px;line-height:1.5;color:#C7C7C7}
.pg .d{margin-top:8px;display:flex;flex-wrap:wrap;justify-content:center}.pg .d button{min-height:44px;padding:0 2px;font-size:13px}
.mp .pg .a{width:100%;height:56px;margin-top:14px;border-radius:99px;background:#F8F8F8;color:#0A0A0A;font-size:17px;font-weight:700;text-align:center}
.mp .pg .n{min-height:47px;padding:0 24px;font-size:15px;color:#C7C7C7}
@media (prefers-reduced-motion:reduce){.mp *,.mp-to{animation:none!important;transition:none!important}}
.phone.reduce-motion .mp *,.phone.reduce-motion .mp-to{animation:none!important;transition:none!important}
`;
  document.head.appendChild(css);
  const cap = '<span class="mp-cap" aria-hidden="true"><i><svg width="18" height="6" viewBox="0 0 18 6" fill="#fff"><circle cx="2.4" cy="3" r="1.9"/><circle cx="9" cy="3" r="2.8"/><circle cx="15.6" cy="3" r="1.9"/></svg></i><i><svg width="18" height="18" viewBox="0 0 18 18"><circle cx="9" cy="9" r="7.4" fill="none" stroke="#fff" stroke-width="2"/><circle cx="9" cy="9" r="3" fill="#fff"/></svg></i></span>';

  /* ---------------- page state ---------------- */
  const D0 = () => ({ name: '探索者', promo: '', promoOk: false, consent: false, alert: false, consentAlert: false, whoRow: false });
  let ck = D0();
  let root = null, host = 'checkout', code = '', keyFn = null;
  const el = (sel) => root && root.querySelector(sel);
  const contact = () => S.phone || S.orderPhone;
  const total = () => 39 - (ck.promoOk ? 10 : 0);

  function checkout() {
    const t = topic(); const n = contact();
    const who = ck.whoRow && n
      ? `<div class="mpc-card"><div class="mpc-f"><span class="k">${L('参与人', 'Attendee')}</span><span class="v">${esc(ck.name)}&ensp;<span style="font-size:14px;color:#C7C7C7">${mask(n)}</span></span></div></div>`
      : `<div class="mpc-card"><label class="mpc-f"><span class="k">${L('姓名', 'Name')}</span><input data-mpi="name" value="${esc(L(ck.name, ck.name === '探索者' ? 'Explorer' : ck.name))}" placeholder="${L('输入姓名', 'Enter a name')}"></label>
        ${n ? `<div class="mpc-f"><span class="k">${L('手机号', 'Phone')}</span><span class="v s">${mask(n)}</span></div>` : `<button class="mpc-f${ck.alert ? ' alert' : ''}" data-mp="phone"><span class="k">${L('手机号', 'Phone')}</span><span class="v b">${L('绑定手机号', 'Link phone number')}</span>${ic('right', 15)}</button>`}</div>`;
    const promo = S.owned ? '' : `<div class="mpc-h">${L('优惠码', 'Promo code')}</div><div class="mpc-card"><div class="mpc-pr"><span class="k">${L('优惠码', 'Promo code')}${ck.promoOk ? ' ' + esc(ck.promo) : ''}</span>${ck.promoOk ? `<span class="ok">${L('优惠已生效', 'Applied')}</span><button class="x" data-mp="clear">${L('清除', 'Remove')}</button>` : `<input data-mpi="promo" value="${esc(ck.promo)}" placeholder="${L('输入优惠码', 'Enter a code')}" aria-label="${L('优惠码', 'Promo code')}"><button data-mp="promo">${L('使用', 'Use')}</button>`}</div>${ck.promoErr ? `<div class="mpc-e" role="alert">${L('优惠码无效', 'This code is not valid')}</div>` : ''}</div>`;
    return `<div class="mp" data-mp-page="checkout"><div class="mp-lay"><div class="mp-nav"><button class="mp-back pill" data-back aria-label="${L('返回', 'Back')}">${ic('back', 20)}</button><b>${L('确认订单', 'Confirm order')}</b></div>
      <div class="mp-sc"><div class="mpc-hero" style="background-image:url(${t.cover || t.img})"><div><b>${esc(t.title)}</b><span>${L('城市定向', 'City quest')}</span><span>${L('3 章', '3 chapters')}</span></div></div>
      <div class="mpc-h">${L('参与人信息', 'Attendee info')}</div>${who}
      <div class="mpc-h">${L('费用明细', 'Price details')}</div><div class="mpc-card mpc-rows"><div class="mpc-r"><span class="k">${L('标准单人票', 'Standard single ticket')}</span><span class="v">¥39</span></div>${ck.promoOk ? `<div class="mpc-r"><span class="k">${L('优惠码', 'Promo code')}</span><span class="v m">-¥10</span></div>` : ''}<div class="mpc-r"><span class="k">${L('截止日期', 'Valid until')}</span><span class="v">${L('可玩至 03/22', 'Play until 03/22')}</span></div><div class="mpc-tot"><span>${L('总计', 'Total')}</span><b>¥${total()}</b></div></div>
      <div class="mpc-h">${L('购买须知', 'Purchase notice')}</div><div class="mpc-card"><button class="mpc-f" data-mp="notice"><span class="k">${L('购买须知与退款规则', 'Purchase notice and refund rules')}</span>${ic('right', 15)}</button></div>
      <div class="mpc-tr"><div>${ic('finance', 19)}${L('现在可全额退', 'Full refund now')}</div><div>${ic('walk', 19)}${L('1 人自玩', '1 player')}</div></div>
      ${promo}
      <div class="mpc-bar"><button class="mpc-ag${ck.consent ? ' on' : ''}${ck.consentAlert ? ' alert' : ''}" role="checkbox" aria-checked="${ck.consent}" data-mp="consent"><i>${P.icon('check', 12)}</i>${L('同意将姓名、手机号提供给主办方，用于报名核验', 'I agree to share my name and phone number with the host for sign-up verification')}</button>
      <div class="mpc-pay"><div><b>¥${total()}</b><small>${L('1 人', '1 person')}</small></div><button data-mp="pay">${S.owned ? T.keepPlaying() : L(`支付 ¥${total()}`, `Pay ¥${total()}`)}</button></div></div></div></div>${cap}</div>`;
  }
  function profile() {
    const row = (k, v, on, right) => `<button class="mpp-r" data-mp="${on || 'other'}"><span>${k}</span>${v}${right || ic('right', 17)}</button>`;
    const val = (t) => `<span class="v">${t}</span>`; const no = val(L('未填写', 'Not set'));
    const phoneRow = S.joining && !S.phone ? `<div class="mpp-r"><span>${L('手机号', 'Phone')}</span>${val(T.joining())}</div>` : row(L('手机号', 'Phone'), val(S.phone ? mask(S.phone) : L('未绑定', 'Not linked')), 'phone', ic('edit', 17));
    return `<div class="mp" data-mp-page="profile"><div class="mp-lay"><div class="mp-nav" style="background:none"><button class="mp-back bare" data-back aria-label="${L('返回', 'Back')}">${ic('back', 26)}</button></div>
      <div class="mp-sc p"><div class="mpp-bg"><img src="assets/member/profile-hero.jpg" alt=""></div><div class="mpp-hd"><img src="assets/avatar.jpg" alt=""><button class="mpp-ed" data-mp="other" aria-label="${L('修改头像', 'Change photo')}"><i>${ic('edit', 14)}</i></button><b>${L('城瘾玩家', 'Chein player')}</b><button class="mpp-hb" data-mp="other"><span>${ic('image', 16)}${L('更换背景', 'Change background')}</span></button></div>
      <div class="mpp-g">${row(L('昵称', 'Nickname'), no)}${row(L('个人介绍', 'Bio'), no)}</div><div class="mpp-g">${phoneRow}</div>
      <div class="mpp-g">${row(L('探索作品', 'Showcase'), no)}${row(L('联系二维码', 'Contact QR code'), no)}${row(L('路线偏好', 'Route preferences'), `<em>${L('城市探索', 'City exploration')}</em>`)}</div><div style="height:120px"></div></div>
      <div class="mpp-ft"><button data-mp="other">${L('保存', 'Save')}</button></div></div>${cap}</div>`;
  }
  const html = () => (host === 'checkout' ? checkout() : profile());
  function redraw(slide) {
    const m = root && root.querySelector('.mp'); if (!m) return;
    const sc = m.querySelector('.mp-sc'); const y = sc ? sc.scrollTop : 0;
    const d = document.createElement('div'); d.innerHTML = html(); const lay = d.querySelector('.mp-lay'); m.querySelector('.mp-lay').replaceWith(lay);
    lay.querySelector('.mp-sc').scrollTop = slide ? 0 : y; if (slide) lay.classList.add('ck-in');
  }

  /* ---------------- overlays inside the mini-program ---------------- */
  function over(inner, cls) { shut(); const d = document.createElement('div'); d.className = 'mp-ov ' + (cls || ''); d.innerHTML = inner; el('.mp').appendChild(d); return d; }
  function shut() { keyFn = null; root && root.querySelectorAll('.mp-ov,.mp-ld').forEach((x) => x.remove()); }
  let acts = {};
  let tt = 0;
  function toast(t) { const m = el('.mp'); if (!m || !t) return; const o = m.querySelector('.mp-to'); if (o) o.remove(); const d = document.createElement('div'); d.className = 'mp-to' + (host === 'checkout' ? ' lift' : ''); d.setAttribute('role', 'alert'); d.textContent = t; m.appendChild(d); requestAnimationFrame(() => requestAnimationFrame(() => d.classList.add('in'))); clearTimeout(tt); tt = setTimeout(() => { d.classList.remove('in'); setTimeout(() => d.remove(), 200); }, 2200); }
  function busy(then) { shut(); const at = root; const d = document.createElement('div'); d.className = 'mp-ld'; d.setAttribute('role', 'alert'); d.innerHTML = `<i></i>${L('请稍候…', 'Please wait…')}`; el('.mp').appendChild(d); setTimeout(() => { if (root !== at || !at.isConnected) return; d.remove(); then(); }, 600); }
  /* cy-modal: title + ✕, text or number field or contact button, 取消 left / main right */
  function modal(c) {
    acts = { ok: c.onOk, no: c.onNo || (() => {}), support };
    const field = c.input ? `<div class="ed"><p role="status">${esc(c.msg)}</p><button class="inp" data-mp="key" aria-label="${L('短信验证码', 'SMS code')}"></button></div>` : '';
    over(`<div class="mid"><div class="mo" role="alertdialog" aria-label="${esc(c.title)}"><button class="mo-x" data-mp="no" aria-label="${L('关闭', 'Close')}">${ic('close', 24)}</button><h3>${esc(c.title)}</h3>${field || (c.msg ? `<p>${esc(c.msg)}</p>` : '')}${c.contact ? `<button class="ct" data-mp="support">${T.support()}</button>` : ''}<div class="bs">${c.no === false ? '' : `<button class="two" data-mp="no">${esc(c.no || T.cancel())}</button>`}<button class="pri" data-mp="ok">${esc(c.ok)}</button></div></div></div>${c.input ? P.kpad() : ''}`);
    if (c.input) { code = c.code || ''; const paint = () => { const i = el('.mo .inp'); if (i) i.innerHTML = `${code || ''}<span class="lk-car"></span>${code ? '' : `<span class="ph">&ensp;${L('短信验证码', 'SMS code')}</span>`}`; }; keyFn = (k) => { code = k === 'del' ? code.slice(0, -1) : (code + k).slice(0, 6); paint(); }; paint(); }
  }
  const standIn = (title, buttons) => over(`<div class="wx" role="dialog" aria-label="${esc(title)}"><small>${L('微信步骤 · 示意', 'WeChat step · stand-in')}</small><b>${esc(title)}</b>${buttons.map(([t, a]) => `<button data-mp="${a}">${esc(t)}</button>`).join('')}</div>`, 'bot');

  /* ---------------- flow ---------------- */
  const back = (msg) => { shut(); redraw(); toast(msg); };
  function wxPhone() { acts = { allow: () => busy(answered), deny: () => back(L('您已取消授权', 'Permission declined')) }; standIn(L('手机号面板', 'Phone-number panel'), [[L('允许', 'Allow'), 'allow'], [L('不允许', 'Don\u2019t allow'), 'deny']]); }
  function answered() {
    if (S.offline) { back(T.offline()); return; }
    const a = S.answer();
    if (a.ok) linked(false); else if (a.ask === 'join') join1(); else both(a.frozen);
  }
  function linked(switched) { S.settle(SAMPLE, switched); shut(); ck.alert = false; if (switched && host === 'checkout') { ck.consent = false; ck.whoRow = true; redraw(true); } else redraw(); }
  function join1() { modal({ title: T.joinTitle(), msg: T.joinMp(mask(SAMPLE)), ok: T.getCode(), onOk: () => busy(() => { if (S.offline) back(T.offline()); else if (S.daily) back(T.daily()); else join2(); }), onNo: () => back() }); }
  function join2(reason, typed) {
    modal({ title: T.enterCode(), msg: reason || L(`验证码已发送到 ${mask(SAMPLE)}`, `Code sent to ${mask(SAMPLE)}`), input: true, code: typed, ok: T.join(), onNo: () => back(), onOk: () => { const c = code; busy(() => {
      if (S.offline) { back(T.offline()); return; }
      if (c === '000000' || !/^\d{4,6}$/.test(c)) { join2(T.wrong()); return; }
      if (S.kase === 'expired') { back(T.expired()); return; }
      linked(S.kase === 'thisEmpty');
    }); } });
  }
  function both(frozen, first) {
    const pay = host === 'checkout' && !first;
    modal({ title: T.review(), msg: T.reviewMsg(pay), contact: true, ok: pay ? T.payOn() : T.gotIt(), no: pay ? undefined : false, onNo: () => back(), onOk: () => { if (pay) S.orderPhone = SAMPLE; ck.alert = false; S.changed(); back(); } });
  }
  function support() { S.joining = true; S.changed(); acts = { leave: () => back() }; standIn(L('客服会话', 'Support chat'), [[L('返回', 'Back'), 'leave']]); }
  function pay() {
    if (S.owned) { P.toast(P.missingText ? P.missingText('play-session') : T.keepPlaying()); if (P.pages['play-session']) P.nav.push('play-session', {}); return; }
    if (!contact()) { ck.alert = true; redraw(); return; }
    if (!ck.consent) { ck.consentAlert = true; redraw(); return; }
    acts = { leave: () => back() }; standIn(L(`微信支付 ¥${total()}`, `WeChat Pay ¥${total()}`), [[L('返回', 'Back'), 'leave']]);
  }
  function expired() { modal({ title: L('登录后继续', 'Sign in to continue'), msg: L('登录已过期，填写的内容还在', 'Your sign-in expired. What you typed is still here.'), ok: L('微信登录', 'Sign in with WeChat'), no: L('暂不登录', 'Not now'), onNo: () => back(), onOk: () => busy(() => back()) }); }

  function tap(e) {
    const k = e.target.closest('[data-key]'); if (k) { if (keyFn) keyFn(k.dataset.key); return; }
    const b = e.target.closest('[data-mp]'); if (!b) return; const a = b.dataset.mp;
    if (a === 'phone') wxPhone(); else if (a === 'pay') pay();
    else if (a === 'consent') { ck.consent = !ck.consent; ck.consentAlert = false; redraw(); }
    else if (a === 'promo') { if (/^CHENGYIN/i.test(ck.promo.trim())) { ck.promoOk = true; ck.promoErr = false; } else ck.promoErr = true; redraw(); }
    else if (a === 'clear') { ck.promoOk = false; ck.promo = ''; redraw(); }
    else if (a === 'notice') modal({ title: L('购买须知与退款规则', 'Purchase notice and refund rules'), msg: L('未开始游玩可随时全额退款；已开始游玩不支持退款。', 'Full refund any time before you start playing; no refund after you start.'), ok: T.gotIt(), no: false, onOk: () => shut(), onNo: () => shut() });
    else if (a === 'other') toast(L('不在这份原型里', 'Not part of this prototype'));
    else if (a !== 'key' && acts[a]) acts[a]();
  }
  document.addEventListener('keydown', (e) => { if (!keyFn || !root || !root.isConnected) return; if (/^\d$/.test(e.key)) keyFn(e.key); else if (e.key === 'Backspace') keyFn('del'); });

  /* ---------------- states ---------------- */
  const end = () => setTimeout(() => { const s = el('.mp-sc'); if (s && host === 'checkout') s.scrollTop = s.scrollHeight - s.clientHeight - 44; }, 30);
  const ST = {
    'mp-start': ['1 未绑定', {}, () => { ck.promo = ''; }],
    'mp-alert': ['1 没绑定就点支付', {}, () => { ck.alert = true; redraw(); }, 'checkout'],
    'mp-wechat': ['2 微信步骤', {}, () => wxPhone()],
    'mp-linked': ['3 已绑定', { kase: 'free', phone: SAMPLE }, () => { ck.consent = true; redraw(); end(); }],
    'mp-linked-empty': ['3 空账号已并入', { kase: 'emptyOther', phone: SAMPLE }, () => { ck.consent = true; redraw(); end(); }],
    'mp-switched': ['3 换到原账号', { kase: 'thisEmpty', phone: SAMPLE }, () => { ck.whoRow = true; ck.promo = 'CHENGYIN10'; ck.promoOk = true; redraw(true); end(); }],
    'mp-owned': ['3 已购买本主题', { kase: 'thisEmpty', phone: SAMPLE, owned: true }, () => { ck.whoRow = true; redraw(); end(); }, 'checkout'],
    'mp-declined': ['2 不允许', {}, () => toast(L('您已取消授权', 'Permission declined'))],
    'mp-offline': ['2→3 没有网络', { offline: true }, () => toast(T.offline())],
    'mp-join': ['4 合并？本账号为空', { kase: 'thisEmpty' }, () => join1()],
    'mp-join-empty': ['4 合并？对方为空', { kase: 'emptyOther' }, () => join1()],
    'mp-code': ['4 输入验证码', { kase: 'thisEmpty' }, () => join2()],
    'mp-code-wrong': ['4 验证码错误', { kase: 'thisEmpty' }, () => join2(T.wrong())],
    'mp-code-daily': ['4 今日上限', { kase: 'thisEmpty', daily: true }, () => toast(T.daily())],
    'mp-code-offline': ['4 没有网络', { kase: 'thisEmpty', offline: true }, () => toast(T.offline())],
    'mp-expired': ['4 确认已过期', { kase: 'expired' }, () => toast(T.expired())],
    'mp-both': ['5 两边都有内容', { kase: 'both' }, () => both()],
    'mp-both-first': ['5 第一版', { kase: 'both' }, () => both(false, true), 'checkout'],
    'mp-frozen': ['5 需要客服', { kase: 'frozen' }, () => both(true)],
    'mp-joining': ['合并处理中', { kase: 'both', joining: true }, () => {}, 'profile'],
    'mp-cancelled': ['取消后', {}, () => {}],
    'mp-signin': ['B 登录过期', {}, () => { ck.promo = 'CHENGYIN10'; redraw(); expired(); }, 'checkout'],
  };
  Object.keys(ST).forEach((k) => { P.stateNames[k] = ST[k][0]; });
  const statesFor = (h) => Object.keys(ST).filter((k) => !ST[k][3] || ST[k][3] === h);
  const page = (id, h, title, route, refs) => P.page({
    id, title, area: '小程序 · 手机号绑定', route, nav: false, large: false, refs,
    states: ['normal'].concat(statesFor(h)),
    render: (ctx) => {
      if (ctx.params.__mp !== ctx.state) { const s = ST[ctx.state]; ck = D0(); S.reset(s ? s[1] : {}); }
      host = h; return html();
    },
    bind: (r, ctx) => {
      root = r; host = h; r.addEventListener('click', (e) => { root = r; host = h; tap(e); });
      r.addEventListener('input', (e) => { const i = e.target.dataset.mpi; if (i) ck[i] = e.target.value; });
      const s = ST[ctx.state]; if (ctx.params.__mp === ctx.state) return; ctx.params.__mp = ctx.state;
      if (s) setTimeout(() => { if (root === r) s[2](); }, 60);
    },
  });
  page('mp-checkout', 'checkout', '小程序 · 确认订单', '/pages/topic/index/index', {});
  page('mp-profile', 'profile', '小程序 · 个人资料', '/pages/gerenziliao/gerenziliao', { normal: 'A52-gerenziliao-default' });

  /* companion A: first launch, the privacy half sheet over the home page */
  const gate = () => over(`<div class="pg" role="dialog"><u></u><h3>${L('你的数据，你说了算', 'Your data, your call')}</h3><div class="t"><span>${L('仅在你使用对应功能时收集必要信息', 'We only collect what a feature needs, when you use it.')}</span><span>${L('位置用于首页城市、附近内容、打卡、玩法和漫游记录', 'Location is used for your home city, nearby results, check-ins, play and roam records.')}</span><span>${L('可随时在「设置 · 隐私与定位」中撤回授权', 'You can withdraw this any time in Settings · Privacy and location.')}</span></div><div class="d"><button data-mp="other">${L('《用户服务协议》', 'Terms of Service')}</button><button data-mp="other">${L('《隐私保护指引》', 'Privacy Policy')}</button></div><button class="a" data-mp="agree">${L('同意并继续', 'Agree and continue')}</button><button class="n" data-mp="decline">${L('暂不同意', 'Not now')}</button></div>`, 'bot');
  const openGate = (then) => { acts = { agree: () => { S.agreed = true; shut(); if (then) then(); }, decline: () => { S.agreed = false; shut(); } }; gate(); };
  P.stateNames['mp-gate'] = 'A 隐私保护'; P.stateNames['mp-guest'] = 'A 再次打开';
  P.page({
    id: 'mp-home', title: '小程序 · 首页（未登录）', area: '小程序 · 手机号绑定', route: '/pages/index/index', nav: false, large: false,
    states: ['normal', 'mp-gate', 'mp-guest'], refs: { normal: 'A04-index-logout' },
    render: () => {
      const l = (a, b, g) => `<button class="l${g ? ' g' : ''}" data-mp="other"><span>${L(a, b[0])}</span><i>${L(b[1], '')}</i></button>`;
      return `<div class="mp"><div class="mph"><div class="logo">${P.icon('logo', 30)}</div><div class="w">CHEIN<button data-mp="login" aria-label="${L('登录', 'Sign in')}"><img src="assets/member/avatar-default.webp" alt=""></button></div>${l('推荐主题', ['Editor\u2019s picks', 'EDITOR\u2019S PICKS'])}${l('附近活动', ['Nearby', 'NEARBY'])}${l('成为俱乐部', ['Clubs', 'CLUBS'])}${l('成为商家', ['Merchants', 'MERCHANTS'])}${l('圣诞颂歌', ['Christmas carol', 'CHRISTMAS CAROL'])}${l('开始探索', ['Start exploring', 'START EXPLORING'], 1)}${l('我的票夹', ['My tickets', 'MY TICKETS'], 1)}</div>${cap}</div>`;
    },
    bind: (r, ctx) => {
      root = r; host = 'home'; r.addEventListener('click', (e) => { root = r; host = 'home'; tap(e); });
      const wechat = () => { acts = { ok: () => busy(() => {}), no: () => shut() }; modal({ title: L('登录后继续', 'Sign in to continue'), msg: L('登录后即可报名、加入俱乐部和发帖', 'Sign in to join events, clubs and posts'), ok: L('微信登录', 'Sign in with WeChat'), no: L('暂不登录', 'Not now'), onOk: () => busy(() => {}), onNo: () => shut() }); };
      r.addEventListener('click', (e) => { if (e.target.closest('[data-mp="login"]')) { if (S.agreed) wechat(); else openGate(wechat); } });
      S.agreed = ctx.state === 'normal';
      if (ctx.state === 'mp-gate') setTimeout(() => { if (root === r) openGate(); }, 60);
    },
  });

  /* review-only pages with their own canvas: the app's palette and margins do not apply to a drawing of the mini-program */
  const MINE = ['mp-checkout', 'mp-profile', 'mp-home'];
  MINE.forEach((id) => { P.parents[id] = ''; });
  const start0 = P.start;
  P.start = function () { if (P.fk) { P.fk.KEEP.push(...MINE); P.fk.refresh(); } return start0.apply(this, arguments); };
})(window.Proto);
