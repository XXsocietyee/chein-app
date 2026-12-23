/* Lane proto-channel · Discord structure (owner review 4): every club is a server with a header (搜索 / 邀请 / 活动 / 俱乐部),
   a server info sheet, 活动 + 日历, create channel / category / server, join by invite, channel settings, channel search and a
   notification centre. Reference: owner's Discord recording 17-39-12. Loads after discord.js (it relies on CH.dc helpers). */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan;
  const DC = CH.dc;
  const img = (n) => 'assets/' + n;
  const J = (o) => esc(JSON.stringify(o));
  const srv = (params) => CH.convs[(params && params.id) || DC.sel] || CH.convs.c1;
  const AREA = '频道与消息';

  Object.assign(P.icons, {
    speaker: P.icons.speaker || '<path fill="currentColor" d="M4 9.5h3.5L12 5.5v13l-4.5-4H4z"/><path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" d="M15.5 9a4.5 4.5 0 0 1 0 6M18 6.5a8 8 0 0 1 0 11"/>',
    rocket: '<path fill="currentColor" d="M14.5 3.5c3 0 6 3 6 6l-6.5 6.5-6-6zM7 11.5l5.5 5.5-2.5 2.5-1-1.5-1.5 1.5L6 18l1.5-1.5L6 15.5zM16 7.5a1.5 1.5 0 1 0 0 3 1.5 1.5 0 0 0 0-3"/>',
    link: '<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M10 14a4 4 0 0 0 5.7 0l3-3A4 4 0 0 0 13 5.3l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3A4 4 0 0 0 11 18.7l1-1"/>',
    pin2: '<path fill="currentColor" d="M14.5 3 21 9.5l-2 .8-3.6 3.6.3 4.1-1.6 1.6-3.6-3.6L5 21l-1-1 5.1-5.6-3.6-3.6 1.6-1.6 4.1.3L14.8 6z"/>',
    file: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M6 3.5h8.5L19 8v12.5H6zM14 3.5V8.5h5"/>',
    shield: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M12 3 4.5 6v5.5c0 4.6 3.2 8.2 7.5 9.5 4.3-1.3 7.5-4.9 7.5-9.5V6z"/>',
    repeat: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M17 3.5l3 3-3 3M4 11V9.5a3 3 0 0 1 3-3h13M7 20.5l-3-3 3-3M20 13v1.5a3 3 0 0 1-3 3H4"/>',
  });
  Object.assign(P.stateNames, {
    calendar: '日历', 'past': '已结束', interested: '已感兴趣', step2: '第二步', step3: '第三步', invalid: '链接无效', joining: '加入中',
    mentions: '提及', all: '全部', 'no-results': '无结果', saving: '保存中', 'delete-confirm': '删除确认', private: '私密', created: '已创建',
  });

  /* ---------------- CSS ---------------- */
  const css = `
.dcx-gs{margin:0 14px;padding:14px;border-radius:22px;background:rgba(255,255,255,.06);border:.5px solid rgba(255,255,255,.1)}
.dcx-gs .hd{display:flex;align-items:center;justify-content:space-between;margin-bottom:10px}
.dcx-gs .hd b{display:block;font:700 17px var(--sysd)}
.dcx-gs .hd span{font-size:12px;color:var(--ink3)}
.dcx-gs .row1{display:flex;align-items:center;gap:10px;padding:10px;border-radius:12px;transition:background .25s,opacity .3s}
.dcx-gs .row1.cur{background:rgba(255,255,255,.07)}
.dcx-gs .row1 .cb{width:18px;height:18px;border-radius:50%;border:1.5px solid rgba(255,255,255,.35);flex:0 0 auto;display:grid;place-items:center}
.dcx-gs .row1.busy .cb{border-color:var(--green);border-right-color:transparent;animation:spin .8s linear infinite}
.dcx-gs .row1 .tx{flex:1;min-width:0}
.dcx-gs .row1 .tx b,.dcx-gs .row1>b{display:block;font:500 15px var(--sys);flex:1}
.dcx-gs .row1 .tx span{font-size:12px;color:var(--ink3)}
.dcx-gs .st{height:30px;padding:0 13px;border-radius:16px;border:0;background:none;color:var(--ink2);font:600 13px var(--sys);cursor:pointer}
.dcx-gs .st.pri{background:#F8F8F8;color:#0A0A0A}
.dcx-gs .row1.busy .st{background:none;color:var(--ink3)}
.dcx-gs .row1.done{padding:6px 10px;color:var(--ink2)}
.dcx-gs .row1.done .cb{background:var(--green);border-color:var(--green);color:#000;animation:pop .45s var(--spring)}
@keyframes pop{0%{transform:scale(.4)}70%{transform:scale(1.15)}100%{transform:none}}
.dcx-gs .cg{display:flex;justify-content:space-between;align-items:center;margin-top:8px;border-top:.5px solid var(--line);padding-top:8px}
.dcx-gs .cgh,.dcx-gs .rs{background:none;border:0;color:var(--ink3);font:600 12px var(--sys);cursor:pointer;display:flex;align-items:center;gap:4px}
.dcx-gs .cg .cgh svg{transition:transform .3s var(--spring);transform:rotate(180deg)}
.dcx-gs .cg.shut .cgh svg{transform:none}
.dcx-gs .cl{overflow:hidden;max-height:300px;transition:max-height .4s var(--spring),opacity .3s}
.dcx-gs .cl.shut{max-height:0;opacity:0}
.dcx-ring.ok{animation:pop .5s var(--spring)}
.dcx-go{height:52px;margin-top:4px}
.dcx-inv{border-radius:22px;background:rgba(36,36,40,.5);backdrop-filter:blur(20px) saturate(170%);-webkit-backdrop-filter:blur(20px) saturate(170%);border:.5px solid rgba(255,255,255,.12);overflow:hidden;transition:border-radius .4s var(--spring)}
.dcx-inv .pill{display:flex;align-items:center;gap:10px;width:100%;padding:10px 12px;border:0;background:none;color:var(--ink);text-align:left;cursor:pointer}
.dcx-inv .pill .lg{width:30px;height:30px;border-radius:50%;background:#F8F8F8;color:#000;display:grid;place-items:center;flex:0 0 auto}
.dcx-inv .pill div{flex:1;min-width:0}
.dcx-inv .pill b{display:block;font:600 13px var(--sys)}
.dcx-inv .pill span{display:block;font-size:12px;color:var(--ink3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.dcx-inv .pill i{width:24px;height:24px;border-radius:12px;background:rgba(255,255,255,.1);display:grid;place-items:center;transition:transform .35s var(--spring)}
.dcx-inv.open .pill i{transform:rotate(180deg)}
.dcx-inv .card{max-height:0;opacity:0;overflow:hidden;transition:max-height .5s var(--spring),opacity .3s}
.dcx-inv.open .card{max-height:420px;opacity:1}
.dcx-inv:not(.open) .card{height:0;visibility:hidden}
.dcx-inv .map{height:130px;margin:0 10px;border-radius:12px;background:center/cover url(assets/gameplay/map-9914601-dark.jpg);position:relative;filter:saturate(1.2)}
.dcx-inv .map::after{content:"";position:absolute;inset:0;border-radius:12px;background:rgba(40,70,140,.18)}
.dcx-inv .map .pin{position:absolute;transform:translate(-50%,-50%);display:flex;flex-direction:column;align-items:center;z-index:1;animation:pop .5s var(--spring) both}
.dcx-inv .map .pin img{width:28px;height:28px;border-radius:50%;border:2px solid #fff;object-fit:cover;background:#fff}
.dcx-inv .map .pin em{margin-top:-5px;font:700 12px var(--sys);font-style:normal;background:#0A0A0A;color:#fff;padding:2px 6px;border-radius:8px;white-space:nowrap}
.dcx-inv .map .flag{position:absolute;transform:translate(-50%,-50%);width:26px;height:26px;border-radius:50%;background:#0A0A0A;border:2px solid #fff;display:grid;place-items:center;color:#fff;z-index:1}
.dcx-inv .map .me{position:absolute;left:44%;top:58%;width:60px;height:60px;margin:-30px 0 0 -30px;border-radius:50%;background:rgba(10,132,255,.25);animation:roamPulse 2.4s ease-out infinite}
.dcx-inv .bd{padding:10px 12px 12px}
.dcx-inv .bd>b{display:block;font:700 15px var(--sysd)}
.dcx-inv .bd>span{display:block;font-size:12px;color:var(--ink3);margin:2px 0 8px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.dcx-inv .tags{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px}
.dcx-inv .tags em{font:600 12px var(--sys);font-style:normal;padding:3px 7px;border-radius:8px;display:inline-flex;gap:3px;align-items:center}
.dcx-inv .tags em svg{width:11px;height:11px}
.dcx-inv .tags .o{background:rgba(255,159,10,.18);color:#FFB340}.dcx-inv .tags .b{background:rgba(10,132,255,.2);color:#64A8FF}.dcx-inv .tags .p{background:rgba(191,90,242,.2);color:#D59CF7}
.acc-btn{position:relative;width:100%;height:44px;border-radius:22px;border:0;background:#F8F8F8;color:#0A0A0A;font:600 15px var(--sys);cursor:pointer;display:grid;place-items:center;transition:transform .25s var(--spring)}
.acc-btn:active{transform:scale(.96)}
.dcx-inv.acc .acc-btn{background:#0A84FF;color:#fff}
.acc-btn svg{animation:pop .45s var(--spring)}
.acc-btn .cf{position:absolute;left:50%;top:50%;width:6px;height:9px;border-radius:2px;pointer-events:none;animation:cf .9s cubic-bezier(.15,.7,.3,1) forwards}
@keyframes cf{0%{transform:translate(-50%,-50%) rotate(0);opacity:1}100%{transform:translate(calc(-50% + var(--x)),calc(-50% + var(--y) + 40px)) rotate(var(--r));opacity:0}}
.dc-sname{background:none;border:0;padding:0;color:inherit;text-align:left;cursor:pointer;min-width:0;display:flex;flex-direction:column;gap:2px}
.dc-sname b svg{opacity:.7}
.dc-hbtns{display:grid;grid-template-columns:repeat(4,1fr);gap:6px;padding:12px 12px 0}
.dc-hbtns button{display:flex;flex-direction:column;align-items:center;gap:4px;height:58px;justify-content:center;border-radius:12px;border:.5px solid rgba(255,255,255,.08);background:rgba(255,255,255,.06);color:var(--ink);font:600 12px var(--sys);cursor:pointer;transition:transform .2s var(--spring),background .2s;white-space:nowrap;overflow:hidden}
.dc-hbtns button:active{transform:scale(.94);background:rgba(255,255,255,.12)}
.dc-hbtns svg{width:18px;height:18px}
.dc-boost{margin:10px 12px 0;padding:9px 12px;border-radius:12px;background:linear-gradient(90deg,rgba(255,115,250,.16),rgba(10,132,255,.14));display:flex;align-items:center;gap:8px;font-size:12px;color:var(--ink2);cursor:pointer}
.dc-boost .bar{flex:1;height:5px;border-radius:3px;background:rgba(255,255,255,.12);overflow:hidden}
.dc-boost .bar i{display:block;height:100%;background:linear-gradient(90deg,#FF73FA,#0A84FF);border-radius:3px}
.dc-boost svg{width:15px;height:15px;color:#FF73FA}
.dc-cathw{display:flex;align-items:center;padding-right:8px}
.dc-cathw .dc-cath{flex:1}
.dc-catadd{width:28px;height:24px;border:0;background:none;color:var(--ink3);cursor:pointer;display:grid;place-items:center;border-radius:8px}
.dc-catadd:active{background:rgba(255,255,255,.1)}
.dc-new{animation:dcNew .9s var(--spring)}
@keyframes dcNew{0%{opacity:0;transform:translateX(-18px);background:rgba(10,132,255,.35)}60%{opacity:1;transform:none;background:rgba(10,132,255,.25)}100%{background:transparent}}
.dcx-sh{padding:0 16px}
.dcx-sh .hero{height:120px;border-radius:22px;background:center/cover var(--raised);position:relative;overflow:hidden;margin-bottom:-28px}
.dcx-sh .hero::after{content:"";position:absolute;inset:0;background:linear-gradient(transparent,rgba(0,0,0,.45))}
.dcx-sh .logo{width:64px;height:64px;border-radius:22px;border:4px solid #1c1c1f;background:center/cover var(--elev);position:relative;margin-left:14px;display:grid;place-items:center;font:700 24px var(--sysd)}
.dcx-sh h3{margin:8px 0 2px;font:700 20px var(--sysd);display:flex;align-items:center;gap:6px}
.dcx-sh .desc{color:var(--ink2);font-size:13px;margin:4px 0 8px}
.dcx-sh .cnt{display:flex;gap:14px;font-size:12px;color:var(--ink2);margin-bottom:12px}
.dcx-sh .cnt i{display:inline-block;width:8px;height:8px;border-radius:50%;margin-right:5px;vertical-align:1px}
.dcx-q{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin-bottom:12px}
.dcx-q button{height:62px;border-radius:12px;border:0;background:rgba(255,255,255,.07);color:var(--ink);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;font:600 12px var(--sys);cursor:pointer}
.dcx-q button:active{transform:scale(.95)}
.dcx-q svg{width:20px;height:20px}
.dcx-list{background:rgba(255,255,255,.06);border-radius:16px;overflow:hidden;margin-bottom:12px}
.dcx-list .r{display:flex;align-items:center;gap:12px;padding:13px 14px;cursor:pointer;font-size:15px;position:relative}
.dcx-list .r+.r::before{content:"";position:absolute;top:0;left:14px;right:0;border-top:.5px solid var(--line)}
.dcx-list .r:active{background:rgba(255,255,255,.06)}
.dcx-list .r span{flex:1}
.dcx-list .r .v{flex:0 0 auto;color:var(--ink3);font-size:13px}
.dcx-list .r.red{color:var(--red)}
.dcx-list .r svg.chev{width:13px;height:13px;opacity:.45}
.dce{margin:0 16px 12px;border-radius:16px;background:rgba(28,28,31,.78);border:.5px solid rgba(255,255,255,.08);overflow:hidden;cursor:pointer;transition:transform .2s var(--spring)}
.dce:active{transform:scale(.985)}
.dce .cov{height:118px;background:center/cover var(--raised);position:relative}
.dce .cov .when{position:absolute;left:12px;top:12px;padding:4px 9px;border-radius:8px;background:rgba(0,0,0,.55);backdrop-filter:blur(6px);-webkit-backdrop-filter:blur(6px);font:600 12px var(--sys);display:flex;gap:5px;align-items:center}
.dce .cov .live{position:absolute;right:12px;top:12px;padding:4px 9px;border-radius:8px;background:var(--green);color:#000;font:700 12px var(--sys)}
.dce .bd{padding:12px 14px 14px}
.dce .bd .t{font:700 17px var(--sysd);margin-bottom:3px}
.dce .bd .m{font-size:12px;color:var(--ink3);display:flex;gap:6px;align-items:center;margin-bottom:6px}
.dce .bd p{margin:0 0 10px;color:var(--ink2);font-size:13px;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.dce .ser{display:flex;gap:6px;flex-wrap:wrap;margin-bottom:10px}
.dce .ser{align-items:center}
.dce .ser span{display:inline-grid;place-items:center;min-width:44px;height:44px;padding:0 10px;border-radius:12px;font:600 13px var(--sys);font-variant-numeric:tabular-nums;background:rgba(255,255,255,.07);color:var(--ink2)}
.dce .ser span.x{text-decoration:line-through;color:var(--red)}
.dce .ft{display:flex;gap:8px;align-items:center}
.dce .ft .n{flex:1;font-size:12px;color:var(--ink3);display:flex;align-items:center;gap:6px}
.dce .ft .faces{display:flex}
.dce .ft .faces img{width:20px;height:20px;border-radius:50%;border:1.5px solid #1c1c1f;margin-left:-6px}
.dce .ft .faces img:first-child{margin-left:0}
.dcx-int{height:44px;padding:0 16px;border-radius:22px;border:0;background:rgba(255,255,255,.1);color:var(--ink);font:600 13px var(--sys);display:inline-flex;align-items:center;gap:6px;cursor:pointer;transition:background .2s,transform .25s var(--spring)}
.dcx-int.on{background:#0A84FF;color:#fff}
.dcx-int:active{transform:scale(.93)}
.dcx-int svg{width:15px;height:15px}
.dcx-sq{width:44px;height:44px;border-radius:22px;border:0;background:rgba(255,255,255,.1);color:var(--ink);display:grid;place-items:center;cursor:pointer}
.dcx-sq svg{width:16px;height:16px}
.dcal{margin:0 16px;padding:14px;border-radius:22px;background:rgba(28,28,31,.78);border:.5px solid rgba(255,255,255,.08)}
.dcal .hd{display:flex;align-items:center;justify-content:space-between;margin-bottom:10px}
.dcal .hd b{font:700 17px var(--sysd)}
.dcal .hd button{width:32px;height:32px;border-radius:16px;border:0;background:rgba(255,255,255,.08);color:var(--ink);cursor:pointer;display:grid;place-items:center}
.dcal .hd button{position:relative}.dcal .hd button::after{content:"";position:absolute;inset:-6px}
.dcal .wk,.dcal .gd{display:grid;grid-template-columns:repeat(7,1fr);text-align:center}
.dcal .wk span{font-size:12px;color:var(--ink3);padding-bottom:6px}
.dcal .gd button{height:42px;border:0;background:none;color:var(--ink);font:500 15px var(--sys);cursor:pointer;position:relative;border-radius:12px;font-variant-numeric:tabular-nums;transition:background .2s}
.dcal .gd button.o{color:var(--ink3);opacity:.35}
.dcal .gd button.today{color:#0A84FF;font-weight:700}
.dcal .gd button.sel{background:#0A84FF;color:#fff;font-weight:700}
.dcal .gd button i{position:absolute;left:50%;bottom:5px;width:5px;height:5px;margin-left:-2.5px;border-radius:50%;background:#0A84FF}
.dcal .gd button.sel i{background:#fff}
.dcal-day{margin:16px 16px 10px;font:700 15px var(--sysd);color:var(--ink2)}
.dcx-types{display:flex;flex-direction:column;gap:8px;margin:0 16px 8px}
.dcx-type{display:flex;align-items:center;gap:12px;padding:12px 14px;border-radius:16px;background:rgba(255,255,255,.06);border:1.5px solid transparent;cursor:pointer;transition:border-color .2s,background .2s}
.dcx-type.on{border-color:#0A84FF;background:rgba(10,132,255,.12)}
.dcx-type .ic{width:38px;height:38px;border-radius:12px;background:rgba(255,255,255,.08);display:grid;place-items:center}
.dcx-type .ic svg{width:20px;height:20px}
.dcx-type div{flex:1}
.dcx-type b{display:block;font-size:15px}
.dcx-type span{font-size:12px;color:var(--ink3)}
.dcx-type .rd{width:22px;height:22px;border-radius:50%;border:2px solid rgba(255,255,255,.3);flex:0 0 auto;transition:all .2s}
.dcx-type.on .rd{border:7px solid #0A84FF}
.dcx-prefix{display:flex;align-items:center;gap:8px;background:var(--elev);border-radius:12px;padding:0 14px;color:var(--ink3)}
.dcx-prefix input{flex:1;background:none!important;border:0;padding:14px 0!important}
.dcx-tpl{display:flex;align-items:center;gap:12px;margin:0 16px 8px;padding:12px 14px;border-radius:16px;background:rgba(255,255,255,.06);cursor:pointer}
.dcx-tpl:active{background:rgba(255,255,255,.1)}
.dcx-tpl .ic{width:42px;height:42px;border-radius:12px;display:grid;place-items:center;font-size:20px}
.dcx-tpl b{flex:1;font-size:15px}
.dcx-up{width:96px;height:96px;border-radius:50%;border:2px dashed rgba(255,255,255,.35);margin:6px auto 16px;display:grid;place-items:center;position:relative;cursor:pointer;background:center/cover}
.dcx-up .pl{position:absolute;right:0;top:0;width:28px;height:28px;border-radius:50%;background:#0A84FF;display:grid;place-items:center}
.dcx-up .pl svg{width:16px;height:16px}
.dcx-ck{display:flex;align-items:center;gap:12px;padding:13px 14px;margin:0 16px 8px;border-radius:16px;background:rgba(255,255,255,.06);cursor:pointer}
.dcx-ck .e{width:38px;height:38px;border-radius:12px;display:grid;place-items:center;font-size:20px;background:rgba(255,255,255,.08)}
.dcx-ck b{flex:1;font-size:15px}
.dcx-ck.done b{color:var(--ink3);text-decoration:line-through}
.dcx-ck .ok{width:22px;height:22px;border-radius:50%;border:2px solid rgba(255,255,255,.3);display:grid;place-items:center;transition:all .25s var(--spring)}
.dcx-ck.done .ok{background:var(--green);border-color:var(--green);color:#000}
.dcx-ck .ok svg{width:13px;height:13px;opacity:0}
.dcx-ck.done .ok svg{opacity:1}
.dcx-prog{margin:0 16px 14px;height:6px;border-radius:3px;background:rgba(255,255,255,.1);overflow:hidden}
.dcx-prog i{display:block;height:100%;background:var(--green);border-radius:3px;transition:width .5s var(--spring)}
.dcx-radio{display:flex;align-items:center;padding:13px 14px;cursor:pointer;position:relative}
.dcx-radio+.dcx-radio::before{content:"";position:absolute;top:0;left:14px;right:0;border-top:.5px solid var(--line)}
.dcx-radio span{flex:1;font-size:15px}
.dcx-radio i{width:22px;height:22px;border-radius:50%;border:2px solid rgba(255,255,255,.3);transition:all .2s}
.dcx-radio.on i{border:7px solid #0A84FF}
.dcx-res{display:flex;gap:10px;padding:10px 16px;cursor:pointer}
.dcx-res:active{background:rgba(255,255,255,.05)}
.dcx-res .tx{flex:1;min-width:0}
.dcx-res b{font-size:15px}
.dcx-res .ch{font-size:12px;color:var(--ink3);margin-left:6px}
.dcx-res p{margin:2px 0 0;font-size:13px;color:var(--ink2)}
.dcx-res mark{background:rgba(255,214,10,.3);color:var(--ink);border-radius:3px;padding:0 1px}
.dcx-media{display:grid;grid-template-columns:repeat(3,1fr);gap:3px;margin:0 16px}
.dcx-media img{width:100%;aspect-ratio:1;object-fit:cover;border-radius:8px;cursor:zoom-in}
.dcx-nt{display:flex;gap:12px;padding:12px 16px;cursor:pointer;position:relative}
.dcx-nt.un::after{content:"";position:absolute;right:16px;top:20px;width:8px;height:8px;border-radius:50%;background:#0A84FF}
.dcx-nt .sv{width:40px;height:40px;border-radius:12px;background:center/cover var(--raised);flex:0 0 auto;display:grid;place-items:center;font:700 15px var(--sysd)}
.dcx-nt .tx{flex:1;min-width:0;padding-right:16px}
.dcx-nt .tx b{font-size:15px}
.dcx-nt .tx p{margin:3px 0 0;font-size:13px;color:var(--ink2)}
.dcx-nt .tx small{font-size:12px;color:var(--ink3)}
.dcx-role{display:flex;align-items:center;gap:12px;padding:12px 14px;position:relative;cursor:pointer}
.dcx-role+.dcx-role::before{content:"";position:absolute;top:0;left:14px;right:0;border-top:.5px solid var(--line)}
.dcx-role i{width:14px;height:14px;border-radius:50%}
.dcx-role b{flex:1;font-size:15px}
.dcx-role span{font-size:13px;color:var(--ink3)}
`;
  const st = document.createElement('style'); st.id = 'channel-dc2-css'; st.textContent = css; document.head.appendChild(st);

  /* ---------------- R3 (owner-1219f): iOS Form sections for every create / edit page in this lane ----------------
     NATIVE-RULES §2 Forms: Form › Section(header:footer:) › TextField / TextEditor / inline Picker (checkmark rows).
     Sources: kobra · Form, Input, Textarea; affectui · Form Field (header label, grouped field, footer helper + counter).
     Shared by dc-*, channel-create and dc-role-edit; the header is the label, the footer is the helper or the error. */
  const F = (CH.f = {
    sec: (rows, o) => { const q = o || {}; return `<div class="r3e-sec${q.err ? ' err' : ''}"${q.attrs || ''}>${q.h ? `<div class="r3e-h">${esc(q.h)}</div>` : ''}<div class="r3e">${rows}</div>${q.foot != null || q.max ? `<div class="r3e-f"><span class="r3e-msg">${esc(q.foot || '')}</span>${q.max ? `<span class="r3e-cnt">${q.cnt || 0}/${q.max}</span>` : ''}</div>` : ''}</div>`; },
    input: (o) => `<label class="r3e-in">${o.prefix || ''}<input ${o.attrs || ''} value="${esc(o.value || '')}" placeholder="${esc(o.ph || '')}"${o.max ? ` maxlength="${o.max}"` : ''} aria-label="${esc(o.label || o.ph || '')}"${o.disabled ? ' disabled' : ''}></label>`,
    area: (o) => `<label class="r3e-in area"><textarea ${o.attrs || ''} rows="${o.rows || 3}" placeholder="${esc(o.ph || '')}"${o.max ? ` maxlength="${o.max}"` : ''} aria-label="${esc(o.label || o.ph || '')}">${esc(o.value || '')}</textarea></label>`,
    pick: (o) => `<div class="r3e-pick${o.on ? ' on' : ''}" role="radio" aria-checked="${!!o.on}" tabindex="0" ${o.attrs || ''}>${o.icon ? `<span class="ic"${o.tint ? ` style="background:${o.tint}"` : ''}>${I(o.icon, 18)}</span>` : ''}<span class="tx"><b>${esc(o.t)}</b>${o.s ? `<span>${esc(o.s)}</span>` : ''}</span><span class="ck">${I('check', 16)}</span></div>`,
    err: (el, msg) => { const sec = el.closest('.r3e-sec'); if (!sec) return; sec.classList.add('err'); const m = sec.querySelector('.r3e-msg'); if (m) m.textContent = msg; if (sec.animate) sec.animate([{ transform: 'translateX(0)' }, { transform: 'translateX(-6px)' }, { transform: 'translateX(5px)' }, { transform: 'translateX(-3px)' }, { transform: 'none' }], { duration: 320 }); if (P.haptic) P.haptic('error'); },
    ok: (el, msg) => { const sec = el.closest('.r3e-sec'); if (!sec) return; sec.classList.remove('err'); const m = sec.querySelector('.r3e-msg'); if (m && msg != null) m.textContent = msg; },
    count: (el) => { const sec = el.closest('.r3e-sec'); const c = sec && sec.querySelector('.r3e-cnt'); if (c) c.textContent = el.value.length + '/' + (el.maxLength > 0 ? el.maxLength : ''); },
  });
  // checkmark pickers: one selection per group (data-group), keyboard + click
  document.addEventListener('click', (e) => {
    const r = e.target.closest && e.target.closest('.r3e-pick[data-group]'); if (!r) return;
    const g = r.dataset.group; const root = r.closest('.screen, .sheet') || document;
    root.querySelectorAll(`.r3e-pick[data-group="${g}"]`).forEach((x) => { x.classList.toggle('on', x === r); x.setAttribute('aria-checked', String(x === r)); });
    if (P.haptic) P.haptic('selection');
  });
  const css2 = `
.r3e-sec{margin-top:28px}
.r3e-sec:first-child{margin-top:8px}
.r3e-h{margin:0 36px 8px;font:500 13px var(--sys);color:var(--ink3);letter-spacing:.2px}
.r3e{margin:0 20px;border-radius:20px;background:var(--r3-card,var(--elev));overflow:hidden}
.r3e>*{position:relative}
.r3e>*+*::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line);pointer-events:none}
.r3e>.r3e-pick+.r3e-pick::before{left:62px}.r3e>.r3e-pick.noic+.r3e-pick.noic::before{left:16px}
.r3e-in{display:flex;align-items:center;gap:8px;min-height:52px;padding:0 16px;color:var(--ink3);cursor:text}
.r3e-in input,.r3e-in textarea{flex:1;min-width:0;background:none!important;border:0;outline:none;color:var(--ink);font:400 17px/1.35 var(--sys);padding:15px 0;resize:none}
.r3e-in textarea{min-height:92px}
.r3e-in input::placeholder,.r3e-in textarea::placeholder{color:var(--ph)}
.r3e-in svg{width:18px;height:18px;flex:0 0 auto}
.r3e-f{display:flex;justify-content:space-between;gap:12px;margin:8px 36px 0;font:400 13px var(--sys);color:var(--ink3)}
.r3e-f .r3e-cnt{font-variant-numeric:tabular-nums;flex:0 0 auto}
.r3e-sec.err .r3e-msg{color:var(--red)}
.r3e-sec.err .r3e{box-shadow:inset 0 0 0 1px color-mix(in srgb,var(--red) 55%,transparent)}
.r3e-pick{display:flex;align-items:center;gap:14px;min-height:60px;padding:10px 16px;cursor:pointer;transition:background .2s}
.r3e-pick:active{background:var(--r3-press,rgba(255,255,255,.06))}
.r3e-pick .ic{width:32px;height:32px;border-radius:9px;display:grid;place-items:center;background:var(--raised);color:var(--ink);flex:0 0 auto}
.r3e-pick .tx{flex:1;min-width:0}.r3e-pick .tx b{display:block;font:400 17px var(--sys)}.r3e-pick .tx span{display:block;font:400 14px var(--sys);color:var(--ink3);margin-top:1px}
.r3e-pick .ck{color:var(--r3-accent,var(--link));opacity:0;transform:scale(.6);transition:opacity .2s,transform .32s var(--spring)}
.r3e-pick.on .ck{opacity:1;transform:none}
.r3e-row{display:flex;align-items:center;justify-content:space-between;gap:12px;min-height:52px;padding:8px 16px;font:400 17px var(--sys)}
.r3e-caps{display:flex;gap:8px}
.r3e-cap{height:34px;padding:0 12px;border-radius:8px;border:0;background:rgba(118,118,128,.24);color:var(--ink);font:400 17px var(--sys);font-variant-numeric:tabular-nums;cursor:pointer}
.r3e-cap:active{opacity:.7}
.r3e-nav{display:flex;align-items:center;gap:14px;min-height:60px;padding:10px 16px;cursor:pointer;width:100%;border:0;background:none;color:var(--ink);text-align:left;font:inherit}
.r3e-nav:active{background:var(--r3-press,rgba(255,255,255,.06))}
.r3e-nav .ic{width:40px;height:40px;border-radius:11px;display:grid;place-items:center;color:#fff;flex:0 0 auto}
.r3e-nav .ic svg{width:20px;height:20px}
.r3e-nav b{flex:1;font:400 17px var(--sys)}
.r3e-nav>svg{width:13px;height:13px;opacity:.4}
.r3e-ctx{margin:-6px 20px 4px;font:400 15px var(--sys);color:var(--ink3)}
/* R3 restyle of the lane's own cards on R3 screens (direction A): one card surface, no borders, accent = cinnabar */
.dce{margin:0 20px 16px;border-radius:20px;background:var(--r3-card,rgba(28,28,31,.78));border:0}
.dce .cov{height:150px}
.dce .cov .when{left:14px;top:14px;border-radius:10px;padding:6px 10px;background:rgba(15,12,9,.58)}
.dce .cov .live{right:14px;top:14px;border-radius:10px;padding:6px 10px;background:rgba(15,12,9,.58);color:#fff;display:inline-flex;align-items:center;gap:6px}
.dce .cov .live::before{content:"";width:7px;height:7px;border-radius:50%;background:var(--r3-accent,var(--green))}
.dce .bd{padding:14px 16px 16px}
.dce .bd .t{font:700 19px/1.25 var(--sysd);margin-bottom:4px}
.dce .bd .m{font-size:14px;margin-bottom:8px}
.dce .bd p{font-size:15px;line-height:1.45}
.dce .ser span{background:var(--r3-fill,rgba(255,255,255,.07))}
.dce .ft .faces img{border-color:var(--r3-card,#1c1c1f)}
.dce .ft .n{font-size:13px}
.dcx-int,.dcx-sq{background:var(--r3-fill,rgba(255,255,255,.1))}
.dcx-int.on{background:var(--r3-accent,#0A84FF);color:var(--r3-pri-fg,#fff)}
.dcal{margin:0 20px;border-radius:20px;background:var(--r3-card,rgba(28,28,31,.78));border:0;padding:16px}
.dcal .hd button{background:var(--r3-fill,rgba(255,255,255,.08))}
.dcal .gd button.today{color:var(--r3-accent,#0A84FF)}
.dcal .gd button.sel{background:var(--r3-accent,#0A84FF);color:#fff}
.dcal .gd button i{background:var(--r3-accent,#0A84FF)}
.dcal-day{margin:28px 20px 12px;font:700 22px var(--sysd);color:var(--ink)}
.dcx-inv{border-radius:20px;background:var(--r3-card,rgba(36,36,40,.92));border:0}
.dcx-inv .pill .lg{background:var(--r3-seal,#F8F8F8);color:var(--r3-on-seal,#000);border-radius:8px}
.dcx-inv .pill b{font-size:15px}.dcx-inv .pill span{font-size:13px}
.dcx-inv .pill i{background:var(--r3-fill,rgba(255,255,255,.1))}
.dcx-inv .map::after{background:rgba(60,40,20,.14)}
.dcx-inv.acc .acc-btn{background:var(--r3-jade,#0A84FF);color:#fff}
.dcx-inv .tags em{background:var(--r3-fill,rgba(255,255,255,.08))!important;color:var(--ink2)!important}
.dcx-nt{padding:14px 20px;min-height:72px;align-items:flex-start}
.dcx-nt.un::after{right:20px;background:var(--r3-accent,#0A84FF)}
.dcx-nt .sv{width:44px;height:44px}
.dcx-nt .tx b{font-weight:600}
.dcx-nt+.dcx-nt{box-shadow:inset 0 .5px 0 var(--line)}
.dcx-res{padding:12px 20px;min-height:64px;align-items:flex-start}
.dcx-res mark{background:color-mix(in srgb,var(--r3-accent,#FFD60A) 30%,transparent)}
.dcx-media{margin:0 20px}
.dcx-role{min-height:64px;padding:10px 16px}
.dcx-role b{font-weight:600}
.dcx-up{border-color:var(--line)}
.dcx-up .pl{background:var(--r3-accent,#0A84FF)}
.dcx-ev-host{background:none;border:0;padding:0;color:var(--ink);font:inherit;cursor:pointer;text-decoration:none}
.dcx-ev-host b{font-weight:600}
.dcx-ev-ppl{display:flex;align-items:center;gap:12px;margin:0 20px;padding:12px 16px;border-radius:20px;background:var(--r3-card,var(--elev));border:0;width:calc(100% - 40px);color:var(--ink);font:inherit;text-align:left;cursor:pointer}
.dcx-ev-ppl span{flex:1;color:var(--ink2);font-size:15px}
.dcx-ev-ppl>svg{width:13px;height:13px;opacity:.4}
.dcx-ev-desc{margin:0 20px;font:400 17px/1.55 var(--sys);color:var(--ink2)}
`;
  const st2 = document.createElement('style'); st2.id = 'channel-dc2-r3'; st2.textContent = css2; document.head.appendChild(st2);

  /* ---------------- events data ---------------- */
  const FACES = ['assets/member/memoji-1.webp', 'assets/member/memoji-2.webp', 'assets/member/memoji-3.webp', 'assets/avatar.jpg'];
  const EV = (DC.events = {
    c1: [
      { id: 'e1', title: '外滩夜行 · 老码头集合', day: 12, time: '19:30 – 22:00', place: '老码头 · 中山南路 505 号', desc: '沿外滩一路往北，夜里的灯光最好看。迟到 10 分钟以上视为自动放弃，记得带充电宝。', interested: 18, cover: img('fe-night.jpg'), series: [12, 19, 26], live: true, act: 'activity-detail' },
      { id: 'e2', title: '苏州河骑行 · 周日慢骑', day: 14, time: '09:00 – 11:30', place: '昌化路桥北岸', desc: '12 公里慢骑，中途在四行仓库停留拍照，自备头盔。', interested: 9, cover: img('shanghai-slice.jpg'), series: [], act: 'activity-detail' },
      { id: 'e3', title: '新人见面会', day: 17, time: '20:00 – 21:00', place: '#夜行语音', desc: '语音频道里的新人见面会，聊聊你想走的路线。', interested: 6, cover: img('city-camera.jpg'), series: [3, 17, 31], skip: [3], voice: true },
      { id: 'e4', title: '圣诞夜 · 城市寻树', day: 24, time: '18:00 – 23:00', place: '豫园 · 九曲桥', desc: '和圣诞颂歌联动的夜游，找到 5 棵圣诞树换限定印章。', interested: 42, cover: img('treasure-hunter.jpg'), series: [], act: 'xmas-intro' },
    ],
    c2: [
      { id: 'e5', title: '胶片外拍 · 第二站', day: 13, time: '15:00 – 18:00', place: '四行仓库', desc: '黄昏光线，带 400 度胶卷。', interested: 11, cover: img('shanghai-slice.jpg'), series: [13, 27] },
      { id: 'e6', title: '作品点评夜', day: 20, time: '20:00 – 21:30', place: '#外拍语音', desc: '每人带 3 张作品，社长点评。', interested: 7, cover: img('city-camera.jpg'), series: [], voice: true },
    ],
    c3: [{ id: 'e7', title: '第 3 条线索揭晓', day: 15, time: '20:00', place: '#线索广播', desc: '每晚 20:00 更新线索。', interested: 25, cover: img('treasure-hunter.jpg'), series: [12, 13, 14, 15, 16], act: 'xmas-intro' }],
    c4: [],
  });
  DC.eventsOf = (sid) => (EV[sid] = EV[sid] || []);
  const findEv = (sid, eid) => DC.eventsOf(sid).find((e) => e.id === eid) || DC.eventsOf(sid)[0];
  const WD = ['日', '一', '二', '三', '四', '五', '六'];
  const dateLabel = (d) => { const w = new Date(2026, 11, d).getDay(); return `12月${d}日 周${WD[w]}`; };
  DC.boostHtml = (c) => (c.club ? `<div class="dc-boost" data-push="dc-events" data-params='${J({ id: c.id })}' role="button">${I('rocket', 15)}<span>俱乐部等级 2 · 再 3 次活动升级</span><span class="bar"><i style="width:68%"></i></span></div>` : '');

  const evCard = (sid, e) => `<article class="dce" data-push="dc-event" data-params='${J({ id: sid, eid: e.id })}'>
      <div class="cov" style="background-image:url(${e.cover})"><span class="when">${I('calendar', 13)}${esc(dateLabel(e.day))} · ${esc(e.time.split(' ')[0])}</span>${e.live ? '<span class="live">今天</span>' : ''}</div>
      <div class="bd"><div class="t">${esc(e.title)}</div><div class="m">${I(e.voice ? 'speaker' : 'pin', 13)}${esc(e.place)}</div><p>${esc(e.desc)}</p>
        ${e.series && e.series.length > 1 ? `<div class="ser">${I('repeat', 13)}${e.series.map((d) => `<span class="${(e.skip || []).includes(d) ? 'x' : ''}">${d}日</span>`).join('')}</div>` : ''}
        <div class="ft"><span class="n"><span class="faces">${FACES.slice(0, 3).map((f) => `<img src="${f}" alt="">`).join('')}</span>${e.interested} 人感兴趣</span><button class="dcx-int${e.on ? ' on' : ''}" ${CH.act('dcxInt', sid + '|' + e.id)}>${I(e.on ? 'check' : 'bell', 15)}${e.on ? '已感兴趣' : '感兴趣'}</button><button class="dcx-sq" ${ui.attrs({ sheet: 'share' })} aria-label="分享">${I('share', 16)}</button></div></div></article>`;
  CH.acts.dcxInt = (arg, el) => {
    const [sid, eid] = String(arg).split('|'); const e = findEv(sid, eid); if (!e) return;
    e.on = !e.on; e.interested += e.on ? 1 : -1;
    el.classList.toggle('on', e.on); el.innerHTML = I(e.on ? 'check' : 'bell', 15) + (e.on ? '已感兴趣' : '感兴趣');
    const n = el.closest('.ft, .dcx-evft'); const lbl = n && n.querySelector('.n'); if (lbl) lbl.lastChild.textContent = `${e.interested} 人感兴趣`;
    P.toast(e.on ? '已标记感兴趣 · 开始前会提醒你' : '已取消');
  };

  /* ---------------- sheets on the 频道 root ---------------- */
  P.sheets = P.sheets || {};
  P.sheets['dc-server'] = () => {
    const c = CH.convs[DC.sel] || CH.convs.c1; const L = DC.look(c);
    const members = (c.members || []).length; const on = (c.members || []).filter((k) => DC.online[k]).length;
    const act = (o) => ui.attrs(o);
    return { html: `<div class="dcx-sh">
      <div class="hero" style="background-image:url(${L.banner})"></div>
      <div class="logo" style="${L.icon ? `background-image:url(${L.icon})` : `background:${c.color}`}">${L.icon ? '' : esc(c.letter)}</div>
      <h3>${esc(c.name)}</h3>
      <div class="desc">${c.club ? '城瘾俱乐部 · 每周夜行与骑行，欢迎新朋友。' : '城瘾官方服务器 · 活动与更新。'}</div>
      <div class="cnt"><span><i style="background:var(--green)"></i>${on} 在线</span><span><i style="background:var(--ink3)"></i>${members} 位成员</span></div>
      ${c.club ? `<button class="btn primary" style="margin-bottom:12px" ${act({ push: 'club-detail', params: JSON.stringify({ id: c.club }) })}>${I('people', 18)}查看俱乐部主页</button>` : ''}
      <div class="dcx-q"><button ${act({ sheet: 'dc-invite' })}>${I('person-plus')}邀请</button><button ${act({ asheet: { title: '通知设置', items: [{ t: '所有消息', toast: '已设为所有消息' }, { t: '仅 @提及', toast: '已设为仅 @提及' }, { t: '无', toast: '已关闭通知' }] } })}>${I('bell')}通知</button><button ${act({ push: 'channel-info', params: JSON.stringify({ id: c.id }) })}>${I('gear')}设置</button></div>
      <div class="dcx-list">
        <div class="r" ${CH.act('dcReadAll', c.id)}>${I('check', 18)}<span>标记为已读</span></div>
        <div class="r" ${act({ push: 'dc-events', params: JSON.stringify({ id: c.id }) })}>${I('calendar', 18)}<span>活动与日历</span><span class="v">${DC.eventsOf(c.id).length} 个</span>${I('chev', 13).replace('<svg', '<svg class="chev"')}</div>
        <div class="r" ${act({ push: 'dc-roles', params: JSON.stringify({ id: c.id }) })}>${I('shield', 18)}<span>频道和身份组</span>${I('chev', 13).replace('<svg', '<svg class="chev"')}</div>
        <div class="r" ${act({ push: 'dc-server-profile', params: JSON.stringify({ id: c.id }) })}>${I('person', 18)}<span>编辑服务器个人资料</span>${I('chev', 13).replace('<svg', '<svg class="chev"')}</div>
        <div class="r">${I('hash', 18)}<span>显示所有频道</span><button class="toggle on" data-toggle="已显示所有频道" aria-label="显示所有频道"></button></div>
      </div>
      <div class="dcx-list">
        <div class="r" ${act({ push: 'dc-channel-create', params: JSON.stringify({ id: c.id }) })}>${I('plus', 18)}<span>创建频道</span></div>
        <div class="r" ${act({ push: 'dc-category-create', params: JSON.stringify({ id: c.id }) })}>${I('tray', 18)}<span>创建分类</span></div>
        <div class="r" ${act({ push: 'dc-event-create', params: JSON.stringify({ id: c.id }) })}>${I('calendar', 18)}<span>创建活动</span></div>
      </div>
      <div class="dcx-list"><div class="r red" ${act({ dialog: { title: `离开「${c.name}」？`, msg: '离开后不会再收到这个服务器的消息，可以随时通过邀请重新加入。', ok: '离开', danger: true, then: { chanact: 'leaveChannel', chanarg: c.id } } })}>${I('door', 18)}<span>离开服务器</span></div></div>
    </div>` };
  };
  P.sheets['dc-invite'] = () => {
    const c = CH.convs[DC.sel] || CH.convs.c1;
    const friends = ['lin', 'you', 'bei', 'mo'].map((k) => CH.person(k));
    return `<h4>邀请好友加入 ${esc(c.name)}</h4>
      <div class="pad gap12"><div class="searchf" style="margin:0">${I('search', 15)}<input placeholder="搜索好友" aria-label="搜索好友"></div>
      ${friends.map((p) => `<div class="row" style="gap:12px">${p.avatar ? `<img class="avatar" src="${p.avatar}" width="38" height="38" alt="">` : `<span class="avatar" style="width:38px;height:38px;display:grid;place-items:center;background:${p.color};font-weight:700">${esc(p.letter)}</span>`}<b style="flex:1">${esc(p.name)}</b><button class="btn secondary small" data-busy data-busy-then='{"toast":"已发送邀请"}' data-keep>邀请</button></div>`).join('')}
      <div class="dcx-list" style="margin:4px 0 0"><div class="r" data-toast="链接已复制" data-keep>${I('link', 18)}<span>chein.cn/i/${esc(c.id)}x7Kz</span><span class="v">复制</span></div></div>
      <div class="tiny faint">邀请链接 7 天后失效 · <button class="link tiny" data-toast="已设为永不过期">设为永久</button></div></div>`;
  };
  /* setup checklist — "Get started" pattern: progress ring, rows with 开始, completed rows collapse into 已完成 (n), final 一切就绪 */
  const SETUP = [['icon', '上传服务器图标', '让成员一眼认出你的俱乐部'], ['invite', '邀请你的好友', '分享邀请链接，7 天内有效'], ['chan', '创建第一个频道', '比如 #集合点、#照片墙'], ['msg', '发送第一条消息', '在 #闲聊 打个招呼'], ['event', '创建第一个活动', '成员可以标记感兴趣']];
  const ring = (n, t, done) => { const r = 13, L = 2 * Math.PI * r; return `<svg class="dcx-ring${done ? ' ok' : ''}" width="34" height="34" viewBox="0 0 34 34" aria-hidden="true"><circle cx="17" cy="17" r="${r}" fill="none" stroke="rgba(255,255,255,.14)" stroke-width="3.5"/><circle cx="17" cy="17" r="${r}" fill="${done ? 'var(--green)' : 'none'}" stroke="var(--green)" stroke-width="3.5" stroke-linecap="round" stroke-dasharray="${L}" stroke-dashoffset="${L * (1 - n / t)}" transform="rotate(-90 17 17)" style="transition:stroke-dashoffset .6s var(--spring)"/>${done ? '<path d="m11.5 17.5 3.8 3.8 7.2-7.6" fill="none" stroke="#000" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/>' : ''}</svg>`; };
  DC.setupHtml = () => {
    const S = DC.setup || (DC.setup = { done: {}, open: true });
    const n = SETUP.filter((i) => S.done[i[0]]).length; const all = n === SETUP.length;
    const todo = SETUP.filter((i) => !S.done[i[0]]); const done = SETUP.filter((i) => S.done[i[0]]);
    return `<div class="dcx-gs" data-dcx-gs>
      <div class="hd"><div><b>${all ? '一切就绪' : '开始设置服务器'}</b><span>已完成 ${n} / ${SETUP.length}</span></div>${ring(n, SETUP.length, all)}</div>
      ${all ? `<button class="btn primary dcx-go" data-close>进入服务器 ${I('chev', 14)}</button>` : todo.map(([k, t, d], i) => `<div class="row1${i === 0 ? ' cur' : ''}" data-k="${k}"><span class="cb"></span><div class="tx"><b>${t}</b>${i === 0 ? `<span>${d}</span>` : ''}</div><button class="st${i === 0 ? ' pri' : ''}" ${CH.act('dcxSetup', k)} data-keep>开始</button></div>`).join('')}
      ${done.length ? `<div class="cg${S.open === false ? ' shut' : ''}"><button class="cgh" ${CH.act('dcxSetupFold', '')} data-keep>已完成 (${done.length}) ${I('down', 11)}</button><button class="rs" ${CH.act('dcxSetupReset', '')} data-keep>重置</button></div><div class="cl${S.open === false ? ' shut' : ''}">${done.map(([k, t]) => `<div class="row1 done"><span class="cb">${I('check', 11)}</span><b>${t}</b></div>`).join('')}</div>` : ''}
    </div>`;
  };
  P.sheets['dc-setup'] = () => `${DC.setupHtml()}<div class="pad" style="margin-top:6px"><button class="btn secondary" data-close>稍后再说</button></div>`;
  const redrawSetup = () => { const box = document.querySelector('#sheet [data-dcx-gs]'); if (box) box.outerHTML = DC.setupHtml(); };
  CH.acts.dcxSetup = (k, el) => {
    const row = el.closest('.row1'); row.classList.add('busy'); el.textContent = k === 'invite' ? '发送中…' : k === 'icon' ? '上传中…' : '处理中…'; el.disabled = true;
    setTimeout(() => { (DC.setup || (DC.setup = { done: {} })).done[k] = true; redrawSetup(); if (SETUP.every((i) => DC.setup.done[i[0]])) P.toast('服务器设置完成 🎉'); }, 850);
  };
  CH.acts.dcxSetupFold = () => { const S = DC.setup; S.open = S.open === false; const sh = document.querySelector('#sheet'); sh.querySelectorAll('.cg,.cl').forEach((x) => x.classList.toggle('shut', S.open === false)); };
  CH.acts.dcxSetupReset = () => { DC.setup = { done: {}, open: true }; redrawSetup(); };
  // 12-19 pop-up audit: the lane's own glass + grabber button were removed; these sheets use the kit container (C / D)

  /* invite card (活动邀请 / RSVP): collapsed pill → card with mini map, avatar pins with ETA pills, tags, 接受邀请 → confetti → ✓ */
  DC.inviteHtml = (sid, e, open) => `<div class="dcx-inv${open ? ' open' : ''}${e.accepted ? ' acc' : ''}" data-inv="${esc(sid + '|' + e.id)}">
      <button class="pill" ${CH.act('dcxInvOpen', '')}><span class="lg">${I('calendar', 15)}</span><div><b>活动邀请</b>${P.lang() === 'en' ? `<span><span style="display:inline">${esc(CH.person('host').name)}</span> invited you to “<span style="display:inline">${esc(e.title)}</span>”</span>` : `<span>${esc(CH.person('host').name)} 邀请你参加「${esc(e.title)}」</span>`}</div><i>${I('down', 12)}</i></button>
      <div class="card"><div class="map"><span class="me"></span>
        ${[['assets/member/memoji-1.webp', 22, 30, '7 分钟'], ['assets/member/memoji-2.webp', 58, 18, '3 分钟'], ['assets/avatar.jpg', 80, 54, '15 分钟']].map(([a, x, y, eta]) => `<span class="pin" style="left:${x}%;top:${y}%"><img src="${a}" alt=""><em>${eta}</em></span>`).join('')}
        <span class="flag" style="left:44%;top:58%">${I('flag', 13)}</span></div>
        <div class="bd"><b>${esc(e.title)}</b><span>${esc(e.desc)}</span>
          <div class="tags"><em class="o">${I('clock', 11)}${esc(dateLabel(e.day).replace(/^12月/, '12/').replace('日', ''))} ${esc(e.time.split(' ')[0])}</em><em class="b">${I(e.voice ? 'speaker' : 'pin', 11)}${e.voice ? '语音' : '线下'}</em><em class="p">${I('sparkle', 11)}${esc(CH.convs[sid] ? CH.convs[sid].name.slice(0, 4) : '俱乐部')}</em></div>
          <button class="acc-btn" ${CH.act('dcxInvAccept', sid + '|' + e.id)}>${e.accepted ? I('check', 18) : '接受邀请'}</button></div></div></div>`;
  CH.acts.dcxInvOpen = (a, el) => el.closest('.dcx-inv').classList.toggle('open');
  CH.acts.dcxInvAccept = (arg, el) => {
    const [sid, eid] = String(arg).split('|'); const e = findEv(sid, eid); if (!e || e.accepted) return;
    e.accepted = true; e.on = true; e.interested += 1;
    const box = el.closest('.dcx-inv'); box.classList.add('acc'); el.innerHTML = I('check', 18);
    const cols = ['#FF453A', '#FFD60A', '#30D158', '#0A84FF', '#BF5AF2', '#FF9F0A'];
    for (let i = 0; i < 28; i++) { const c = document.createElement('i'); c.className = 'cf'; const ang = (Math.random() * Math.PI) + Math.PI; const d = 50 + Math.random() * 70; c.style.cssText = `background:${cols[i % 6]};--x:${Math.cos(ang) * d * 1.6}px;--y:${Math.sin(ang) * d}px;--r:${Math.random() * 540 - 270}deg;animation-delay:${Math.random() * 0.06}s`; el.appendChild(c); setTimeout(() => c.remove(), 1000); }
    P.toast('已接受邀请 · 出发前 30 分钟提醒你');
  };

  /* ---------------- 活动 list ---------------- */
  P.page({
    id: 'dc-events', title: '活动', area: AREA, route: null,
    states: ['normal', 'calendar', 'empty', 'loading'],
    nav: ({ params }) => ({ right: [{ icon: 'calendar', label: '日历', on: { push: 'dc-calendar', params: JSON.stringify({ id: srv(params).id }) } }, { icon: 'plus', label: '创建活动', on: { push: 'dc-event-create', params: JSON.stringify({ id: srv(params).id }) } }] }),
    render: ({ state, params }) => {
      const c = srv(params); const evs = DC.eventsOf(c.id);
      if (state === 'loading') return ui.skeleton('cards');
      if (state === 'calendar') { setTimeout(() => P.nav.push('dc-calendar', { id: c.id }), 0); return ui.skeleton('cards'); }
      if (state === 'empty' || !evs.length) return ui.empty({ icon: 'calendar', title: '还没有活动', action: { label: '创建活动', on: { push: 'dc-event-create', params: JSON.stringify({ id: c.id }) } } });
      const today = evs.filter((e) => e.live); const later = evs.filter((e) => !e.live);
      const inv = evs.find((e) => !e.voice && !e.accepted) || evs[0];
      return `<div class="r3e-ctx">${esc(c.name)} · ${evs.length} 个活动</div>${inv ? `<div style="margin:16px 20px 0">${DC.inviteHtml(c.id, inv, false)}</div>` : ''}
        ${today.length ? `${P.r3 ? P.r3.sec('今天') : '<div class="group-title">今天</div>'}${today.map((e) => evCard(c.id, e)).join('')}` : ''}
        ${P.r3 ? P.r3.sec('即将举行', { action: { label: '日历', on: { push: 'dc-calendar', params: JSON.stringify({ id: c.id }) } } }) : '<div class="group-title">即将举行</div>'}${later.map((e) => evCard(c.id, e)).join('')}<div style="height:24px"></div>`;
    },
  });

  /* ---------------- 活动 detail ---------------- */
  P.page({
    id: 'dc-event', title: '活动详情', area: AREA, route: null, large: false,
    states: ['normal', 'interested', 'past'],
    nav: { clear: true, right: [{ icon: 'share', label: '分享', on: { sheet: 'share' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '编辑活动', toast: '打开编辑' }, { t: '复制活动链接', toast: '已复制' }, { t: '取消本次活动', destructive: true, dialog: { title: '取消本次活动？', msg: '已感兴趣的成员会收到通知。', ok: '取消活动', danger: true, then: { back: '' } } }] } } }] },
    render: ({ state, params }) => {
      const c = srv(params); const e = findEv(c.id, params && params.eid);
      if (!e) return ui.empty({ icon: 'calendar', title: '活动不存在' });
      if (state === 'interested') e.on = true;
      const past = state === 'past';
      const hostN = esc(P.t ? P.t(CH.person('host').name) : CH.person('host').name);
      const dot = P.r3 ? P.r3.dot(past ? 'off' : 'live', past ? '已结束' : e.live ? '今天' : '即将举行') : '';
      return `<div style="height:320px;margin-top:-106px;background:center/cover url(${e.cover});position:relative"><div style="position:absolute;inset:0;background:linear-gradient(rgba(0,0,0,.05) 40%,var(--bg,#15110D))"></div></div>
        <div style="margin:-84px 20px 0;position:relative">
          ${dot}
          <h2 style="font:700 28px/1.2 var(--sysd);margin:8px 0 8px;letter-spacing:.2px">${esc(e.title)}</h2>
          <div style="font:400 15px var(--sys);color:var(--ink2);margin-bottom:22px"><button class="dcx-ev-host" ${c.club ? ui.attrs({ push: 'club-detail', params: JSON.stringify({ id: c.club }) }) : ui.attrs({ tab: 'channel' })}><b>${esc(c.name)}</b></button> · ${P.lang() === 'en' ? `hosted by <button class="dcx-ev-host" data-chanact="profile" data-chanarg='"host"'><b>${hostN}</b></button>` : `<button class="dcx-ev-host" data-chanact="profile" data-chanarg='"host"'><b>${esc(CH.person('host').name)}</b></button> 发起`}</div>
        </div>
        <div class="group">${ui.cell({ icon: 'calendar', title: dateLabel(e.day), sub: e.time, chev: false })}${ui.cell({ icon: e.voice ? 'speaker' : 'pin', title: e.place, sub: e.voice ? '语音频道' : '点击查看地图', on: e.voice ? { toast: '已加入语音频道' } : { toast: '打开地图导航' } })}${e.series && e.series.length > 1 ? ui.cell({ icon: 'repeat', title: '每周重复', sub: e.series.map((d) => (P.lang() === 'en' ? 'Dec ' + d : d + '日')).join(' · '), chev: false }) : ''}</div>
        ${past ? '' : `<div style="margin:16px 20px 0">${DC.inviteHtml(c.id, e, true)}</div>`}
        ${P.r3 ? P.r3.sec('介绍') : '<div class="group-title">介绍</div>'}<div class="dcx-ev-desc">${esc(e.desc)}</div>
        ${P.r3 ? P.r3.sec(`${e.interested} 人感兴趣`) : ''}
        <button class="dcx-ev-ppl" data-sheet="dc-ev-people">${P.c7 ? P.c7.avatars(FACES, { max: 4, size: 32, total: e.interested }) : ''}<span>阿柚、林野 等</span>${I('chev', 13)}</button>
        ${e.act ? `<div class="group" style="margin-top:16px">${ui.cell({ icon: 'ticket', title: '报名详情', on: { push: e.act } })}</div>` : ''}
        <div style="height:110px"></div>
        <div class="cta dcx-evft">${past ? `<button class="btn secondary" data-push="dc-events" data-params='${J({ id: c.id })}'>查看即将举行的活动</button>` : `<span class="n" hidden>${e.interested} 人感兴趣</span><button class="btn ${e.on ? 'secondary' : 'primary'}" ${CH.act('dcxIntBig', c.id + '|' + e.id)}>${I(e.on ? 'check' : 'bell', 18)}${e.on ? '已感兴趣' : '感兴趣'}</button>`}</div>`;
    },
  });
  CH.acts.dcxIntBig = (arg, el) => { const [sid, eid] = String(arg).split('|'); const e = findEv(sid, eid); e.on = !e.on; e.interested += e.on ? 1 : -1; el.className = 'btn ' + (e.on ? 'secondary' : 'primary'); el.innerHTML = I(e.on ? 'check' : 'bell', 18) + (e.on ? '已感兴趣' : '感兴趣'); P.toast(e.on ? '开始前 30 分钟会提醒你' : '已取消'); };

  P.sheets['dc-ev-people'] = () => `<h4>感兴趣的人</h4><div class="r3-list" style="margin:0 12px 12px">${[['you', '外滩夜行俱乐部'], ['lin', '常一起走'], ['host', '群主'], ['mo', '新成员']].map(([k, s]) => { const p = CH.person(k); return `<button type="button" class="r3-person" data-chanact="profile" data-chanarg='"${k}"'>${p.avatar ? `<img src="${p.avatar}" alt="">` : `<img alt="" style="background:${p.color}">`}<span class="t"><b>${esc(p.name)}</b><span>${esc(s)}</span></span>${I('chev', 13).replace('<svg', '<svg style="opacity:.4"')}</button>`; }).join('')}</div>`;

  /* ---------------- 日历 ---------------- */
  P.page({
    id: 'dc-calendar', title: '日历', area: AREA, route: null,
    states: ['normal', 'empty'],
    nav: ({ params }) => ({ right: [{ icon: 'plus', label: '创建活动', on: { push: 'dc-event-create', params: JSON.stringify({ id: srv(params).id }) } }] }),
    render: ({ state, params }) => {
      const c = srv(params); const evs = state === 'empty' ? [] : DC.eventsOf(c.id);
      const days = {}; evs.forEach((e) => (e.series && e.series.length ? e.series : [e.day]).forEach((d) => { if (!(e.skip || []).includes(d)) (days[d] = days[d] || []).push(e); }));
      const mo = DC.calMonth == null ? 11 : DC.calMonth; const Y = 2026 + Math.floor(mo / 12); const M = ((mo % 12) + 12) % 12;
      const isDec = Y === 2026 && M === 11; const mdays = isDec ? days : {};
      const first = new Date(Y, M, 1).getDay(); const dim = new Date(Y, M + 1, 0).getDate(); const prevDim = new Date(Y, M, 0).getDate(); const cells = [];
      for (let i = 0; i < first; i++) cells.push(`<button class="o" disabled>${prevDim - first + i + 1}</button>`);
      for (let d = 1; d <= dim; d++) cells.push(`<button class="${isDec && d === 11 ? 'today' : ''}${d === (isDec ? 12 : 1) ? ' sel' : ''}" data-day="${d}" aria-label="${M + 1}月${d}日${mdays[d] ? '，有活动' : ''}">${d}${mdays[d] ? '<i></i>' : ''}</button>`);
      let nx = 1; while (cells.length % 7) cells.push(`<button class="o" disabled>${nx++}</button>`);
      DC.calDays = mdays; DC.calSid = c.id; DC.calLabel = `${Y}年${M + 1}月`; DC.calM = M;
      return `<div class="r3e-ctx">${esc(c.name)}</div><div style="height:12px"></div>
        <div class="dcal"><div class="hd"><button data-dcm="-1" aria-label="上个月">${I('back', 16)}</button><b>${DC.calLabel}</b><button data-dcm="1" aria-label="下个月">${I('chev', 16)}</button></div>
        <div class="wk">${(P.lang() === 'en' ? ['S', 'M', 'T', 'W', 'T', 'F', 'S'] : WD).map((w) => `<span translate="no">${w}</span>`).join('')}</div><div class="gd">${cells.join('')}</div></div>
        <div data-dcal-list></div>`;
    },
    bind: (root) => {
      const list = root.querySelector('[data-dcal-list]');
      const show = (d) => {
        const evs = (DC.calDays || {})[d] || [];
        list.innerHTML = `<div class="dcal-day">${dateLabel(d)}</div>` + (evs.length ? evs.map((e) => evCard(DC.calSid, e)).join('') : `<div class="state-box" style="margin:0 20px;padding:24px"><b style="font-size:17px">这天没有活动</b><button class="btn primary" data-push="dc-event-create" data-params='${J({ id: DC.calSid, day: d })}'>在这天创建活动</button></div>`);
        list.querySelectorAll('.dce').forEach((n, i) => { n.classList.add('rise'); n.style.animationDelay = i * 0.05 + 's'; });
      };
      root.querySelectorAll('.gd button[data-day]').forEach((b) => b.addEventListener('click', () => { root.querySelectorAll('.gd button').forEach((x) => x.classList.toggle('sel', x === b)); show(+b.dataset.day); }));
      root.querySelectorAll('[data-dcm]').forEach((b) => b.addEventListener('click', () => { DC.calMonth = (DC.calMonth == null ? 11 : DC.calMonth) + +b.dataset.dcm; P.nav.setState((location.hash.match(/state=([\w-]+)/) || [0, 'normal'])[1]); }));
      show(DC.calM === 11 ? 12 : 1);
    },
  });

  /* ---------------- 创建活动 ---------------- */
  P.page({
    id: 'dc-event-create', title: '创建活动', area: AREA, route: null,
    states: ['normal', 'saving', 'error'],
    render: ({ state, params }) => {
      const c = srv(params); const d = (params && params.day) || 20;
      const cap = (v, items, lab) => `<button class="r3e-cap" type="button" aria-label="${lab}" ${ui.attrs({ asheet: { title: lab, items: items.map((t) => ({ t, toast: lab + '：' + t })) } })}>${v}</button>`;
      return `<div class="r3e-ctx">${esc(c.name)}</div>
        ${F.sec(F.pick({ icon: 'speaker', t: '语音频道', s: '#语音', on: true, attrs: 'data-pick="loc" data-group="loc"' }) + F.pick({ icon: 'pin', t: '线下集合点', s: '成员可一键导航', attrs: 'data-pick="loc" data-group="loc"' }), { h: '地点' })}
        ${F.sec(F.input({ attrs: 'data-dc-req', ph: '例如：周五外滩夜行', max: 40, label: '活动名称' }), { h: '名称', err: state === 'error', foot: state === 'error' ? '请填写活动名称' : '', max: 40 })}
        ${F.sec(`<div class="r3e-row"><span>开始</span><span class="r3e-caps">${cap('12月' + d + '日', ['12月19日', '12月20日', '12月21日', '12月26日'], '日期')}${cap('19:30', ['18:00', '19:00', '19:30', '20:00'], '时间')}</span></div>`, { h: '时间' })}
        ${F.sec(F.area({ ph: '这次活动做什么（选填）', label: '活动介绍' }), { h: '介绍' })}
        <div style="height:28px"></div><div class="group">${ui.cell({ icon: 'repeat', title: '重复', value: '不重复', on: { asheet: { title: '重复', items: ['不重复', '每周', '每两周', '每月'].map((t) => ({ t, toast: '重复：' + t })) } } })}${ui.cell({ icon: 'bell', title: '开始前提醒成员', toggle: true })}${ui.cell({ icon: 'hash', title: '同步发到 #活动通知', toggle: true })}</div>
        <div style="height:120px"></div>
        <div class="cta"><button class="btn primary${state === 'saving' ? ' busy' : ''}" data-dc-submit ${CH.act('dcxEventSave', c.id + '|' + d)}>${state === 'saving' ? '' : '创建活动'}</button></div>`;
    },
    bind: (root) => {
      root.querySelectorAll('[data-pick]').forEach((b) => b.addEventListener('click', () => root.querySelectorAll(`[data-pick="${b.dataset.pick}"]`).forEach((x) => x.classList.toggle('on', x === b))));
      const inp = root.querySelector('[data-dc-req]');
      inp.addEventListener('input', () => { F.count(inp); if (inp.value.trim()) F.ok(inp, ''); });
    },
  });
  CH.acts.dcxEventSave = (arg, el, top) => {
    const [sid, d] = String(arg).split('|'); const inp = top.querySelector('[data-dc-req]');
    if (!inp.value.trim()) { F.err(inp, '请填写活动名称'); inp.focus(); return; }
    el.classList.add('busy'); el.textContent = '';
    setTimeout(() => {
      const voice = top.querySelector('[data-pick].on .ic svg') && top.querySelectorAll('[data-pick]')[0].classList.contains('on');
      DC.eventsOf(sid).push({ id: 'n' + Date.now(), title: inp.value.trim(), day: +d, time: '19:30', place: voice ? '#语音' : '待定集合点', desc: top.querySelector('textarea').value || '新活动', interested: 1, on: true, cover: img('fe-night.jpg'), series: [], voice });
      P.nav.pop(); P.toast('活动已创建 · 已同步到 #活动通知');
    }, 800);
  };

  /* ---------------- 创建频道 / 分类 ---------------- */
  const TYPES = [['text', 'hash', '文字', '发送消息、图片、表情和 GIF'], ['voice', 'speaker', '语音', '一起语音聊天、集合时报位置'], ['announce', 'megaphone', '公告', '只有管理员发言，成员可关注'], ['event', 'calendar', '活动', '集中发布和讨论俱乐部活动']];
  P.page({
    id: 'dc-channel-create', title: '创建频道', area: AREA, route: null,
    states: ['normal', 'private', 'saving', 'error'],
    render: ({ state, params }) => {
      const c = srv(params); const cats = CH.subsFor(c); const ci = params && params.cat != null ? +params.cat : Math.min(1, cats.length - 1);
      DC.ccatSid = c.id;
      const catItems = cats.map((g, i) => ({ t: g.cat, chanact: 'dcxPickCat', chanarg: i })).concat([{ t: '新建分类', push: 'dc-category-create', params: { id: c.id } }]);
      return `<div class="r3e-ctx">${esc(c.name)}</div>
        ${F.sec(TYPES.map(([k, ic, t, s], i) => F.pick({ icon: ic, t, s, on: i === 0, attrs: `data-ctype="${k}" data-group="ctype"` })).join(''), { h: '类型' })}
        ${F.sec(F.input({ prefix: `<span data-cpre>${I('hash', 18)}</span>`, attrs: 'data-dc-req', ph: '新频道', max: 20, label: '频道名称' }), { h: '名称', err: state === 'error', foot: state === 'error' ? '频道名称不能为空' : '文字、数字和连字符', max: 20 })}
        <div style="height:28px"></div><div class="group"><div class="cell" data-ccat-row data-ci="${ci}" ${ui.attrs({ asheet: { title: '分类', items: catItems } })} role="button"><div class="tx"><b>分类</b></div><span class="val">${esc((cats[ci] || {}).cat || '')}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>${ui.cell({ title: '私密频道', sub: '仅选定的成员可见', toggle: state === 'private' })}</div>
        <div style="height:120px"></div>
        <div class="cta"><button class="btn primary${state === 'saving' ? ' busy' : ''}" disabled data-dc-submit ${CH.act('dcxChanSave', c.id)}>${state === 'saving' ? '' : '创建频道'}</button></div>`;
    },
    bind: (root) => {
      const pre = root.querySelector('[data-cpre]');
      root.querySelectorAll('[data-ctype]').forEach((b) => b.addEventListener('click', () => { root.querySelectorAll('[data-ctype]').forEach((x) => x.classList.toggle('on', x === b)); const t = TYPES.find((x) => x[0] === b.dataset.ctype); pre.innerHTML = I(t[1], 18); }));
      const inp = root.querySelector('[data-dc-req]'); const btn = root.querySelector('[data-dc-submit]');
      inp.addEventListener('input', () => { btn.disabled = !inp.value.trim(); F.count(inp); if (inp.value.trim()) F.ok(inp, '文字、数字和连字符'); });
    },
  });
  CH.acts.dcxPickCat = (i) => { const top = CH.top(); const row = top && top.querySelector('[data-ccat-row]'); if (!row) return; row.dataset.ci = i; const g = CH.subsFor(CH.convs[DC.ccatSid] || CH.convs.c1)[+i]; row.querySelector('.val').textContent = g ? g.cat : ''; };
  CH.acts.dcxChanSave = (sid, el, top) => {
    const c = CH.convs[sid]; const name = top.querySelector('[data-dc-req]').value.trim(); if (!name) return;
    const type = (top.querySelector('[data-ctype].on') || {}).dataset.ctype || 'text';
    const gi = +((top.querySelector('[data-ccat-row]') || {}).dataset || {}).ci || 0;
    const priv = top.querySelector('.toggle.on');
    el.classList.add('busy'); el.textContent = '';
    setTimeout(() => {
      const cats = CH.subsFor(c); const g = cats[gi] || cats[0]; const key = 'n' + Date.now();
      const t = type === 'event' ? 'text' : type;
      if (t === 'voice') g.items.push({ key, name, type: 'voice', inVoice: [] });
      else {
        const id = c.id + '~' + key;
        CH.convs[id] = { id, kind: 'channel', sub: true, hidden: true, server: c.id, name: c.name, chName: name, chType: t, readonly: t === 'announce', club: c.club, color: c.color, letter: c.letter, role: c.role, members: c.members, notice: '', unread: 0, mention: 0, time: '刚刚', msgs: [{ id: 'm' + Date.now(), from: 'sys', type: 'text', time: '刚刚', text: `欢迎来到 #${name}${priv ? ' · 私密频道' : ''}` }], replies: [] };
        g.items.push({ key, name, type: t, id });
      }
      DC.justAdded = t === 'voice' ? c.id + '~' + key : c.id + '~' + key; DC.sel = c.id;
      P.nav.switchTab('channel'); P.toast(`已创建 #${name}`);
      setTimeout(() => { DC.justAdded = null; }, 1500);
    }, 700);
  };
  P.page({
    id: 'dc-category-create', title: '创建分类', area: AREA, route: null,
    states: ['normal', 'saving'],
    render: ({ state, params }) => {
      const c = srv(params);
      return `<div class="r3e-ctx">${esc(c.name)}</div>
        ${F.sec(F.input({ attrs: 'data-dc-req', ph: '例如：路线讨论', max: 20, label: '分类名称' }), { h: '名称' })}
        <div style="height:28px"></div><div class="group">${ui.cell({ icon: 'lock', title: '私密分类', sub: '新频道默认私密', toggle: false })}</div>
        <div style="height:120px"></div>
        <div class="cta"><button class="btn primary${state === 'saving' ? ' busy' : ''}" disabled data-dc-submit ${CH.act('dcxCatSave', c.id)}>${state === 'saving' ? '' : '创建分类'}</button></div>`;
    },
    bind: (root) => { const inp = root.querySelector('[data-dc-req]'); const b = root.querySelector('[data-dc-submit]'); inp.addEventListener('input', () => { b.disabled = !inp.value.trim(); }); },
  });
  CH.acts.dcxCatSave = (sid, el, top) => {
    const name = top.querySelector('[data-dc-req]').value.trim(); if (!name) return;
    el.classList.add('busy'); el.textContent = '';
    setTimeout(() => { CH.subsFor(CH.convs[sid]).push({ cat: name, items: [] }); P.nav.pop(); P.toast(`已创建分类「${name}」`); }, 600);
  };

  /* ---------------- 频道设置 ---------------- */
  P.page({
    id: 'dc-channel-settings', title: '频道设置', area: AREA, route: null,
    states: ['normal', 'saving', 'delete-confirm'],
    render: ({ state, params }) => {
      const s = CH.convs[params && params.id] || CH.convs['c1~meet'] || CH.convs.c1;
      const slow = s.slow || 0; const opts = ['关闭', '5 秒', '30 秒', '1 分钟', '5 分钟', '1 小时'];
      if (state === 'delete-confirm') setTimeout(() => { const tp = CH.top && CH.top(); if (tp && tp.dataset && tp.dataset.page !== 'dc-channel-settings') return; P.openDialog({ title: `删除 #${s.chName || '频道'}？`, msg: '删除后频道里的所有消息都会消失，无法恢复。', ok: '删除频道', danger: true, then: { chanact: 'dcxChanDelete', chanarg: s.id } }); }, 300);
      return `<div class="r3e-ctx">${esc(s.name)}</div>
        ${F.sec(F.input({ prefix: I('hash', 18), value: s.chName || '闲聊', max: 20, label: '频道名称' }), { h: '名称' })}
        ${F.sec(F.area({ value: s.topic || '', ph: '这个频道聊什么', label: '频道主题' }), { h: '主题' })}
        <div style="height:28px"></div><div class="group">${ui.cell({ icon: 'pin2', title: '已标记消息', value: '2', on: { toast: '打开已标记消息' } })}${ui.cell({ icon: 'link', title: '邀请', on: { sheet: 'dc-invite' } })}${ui.cell({ icon: 'shield', title: '权限', on: { push: 'dc-roles', params: JSON.stringify({ id: s.server || s.id }) } })}</div>
        ${F.sec(opts.map((o, i) => F.pick({ t: o, on: i === slow, attrs: `data-slow="${i}" data-group="slow"` }).replace('r3e-pick', 'r3e-pick noic')).join(''), { h: '慢速模式' })}
        ${F.sec(['1 小时', '24 小时', '3 天', '1 周'].map((o, i) => F.pick({ t: o, on: i === 2, attrs: `data-hide="${i}" data-group="hide"` }).replace('r3e-pick', 'r3e-pick noic')).join(''), { h: '不活跃后隐藏' })}
        <div style="height:28px"></div>
        <div class="group">${ui.cell({ icon: 'trash', title: '删除频道', destructive: true, chev: false, on: { dialog: { title: `删除 #${s.chName || '频道'}？`, msg: '删除后频道里的所有消息都会消失，无法恢复。', ok: '删除频道', danger: true, then: { chanact: 'dcxChanDelete', chanarg: s.id } } } })}</div>
        <div style="height:120px"></div>
        <div class="cta"><button class="btn primary${state === 'saving' ? ' busy' : ''}" data-busy data-busy-then='{"back":"","toast":"已保存"}'>${state === 'saving' ? '' : '保存'}</button></div>`;
    },
  });
  CH.acts.dcxChanDelete = (id) => {
    const s = CH.convs[id]; if (!s) return; const c = CH.convs[s.server] || s;
    CH.subsFor(c).forEach((g) => { g.items = g.items.filter((i) => i.id !== id); });
    if (s.sub) s.left = true;
    P.nav.switchTab('channel'); P.toast(`已删除 #${s.chName}`);
  };

  /* ---------------- 创建 / 加入服务器 ---------------- */
  const TPL = [['plus', '#5E5CE6', '从零开始创建'], ['moon', '#2F5E3A', '城市夜行俱乐部'], ['camera', '#3A4C7A', '摄影外拍社'], ['bike', '#8D5A2B', '骑行队'], ['sparkle', '#7A3A3A', '剧本 · 解谜小组'], ['people', '#5A524A', '朋友小圈子']];
  Object.assign(P.icons, {
    moon: P.icons.moon || '<path fill="currentColor" d="M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5"/>',
    bike: P.icons.bike || '<circle cx="6" cy="16" r="3.6" fill="none" stroke="currentColor" stroke-width="1.9"/><circle cx="18" cy="16" r="3.6" fill="none" stroke="currentColor" stroke-width="1.9"/><path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M6 16l4-7h6l2 7M10 9 8.5 6H7m5.5 10L16 9"/>',
  });
  P.page({
    id: 'dc-server-create', title: '创建服务器', area: AREA, route: null,
    states: ['normal', 'step2', 'saving', 'step3'],
    render: ({ state, params }) => {
      const t = (params && params.tpl) || TPL[1][2];
      if (state === 'step2' || state === 'saving') return `<div class="dcx-up" style="margin-top:12px" data-toast="打开相册" role="button" aria-label="上传图标">${I('camera', 28)}<span class="pl">${I('plus', 16)}</span></div>
        ${F.sec(F.input({ attrs: 'data-dc-req', value: P.data.me.name + '的' + (t === '从零开始创建' ? '服务器' : t), max: 30, label: '服务器名称' }), { h: '名称' })}
        <div class="dock-legal"><p class="legal-pin">创建即表示你同意城瘾的 <button class="link" data-push="legal">社区准则</button>。</p><button class="btn primary${state === 'saving' ? ' busy' : ''}" ${CH.act('dcxServerSave', '')}>${state === 'saving' ? '' : '创建服务器'}</button></div>`;
      if (state === 'step3') { setTimeout(() => P.openSheet('dc-setup'), 350); return `<div class="state-box"><span class="ico" style="background:var(--r3-jade,var(--green));color:#fff">${I('check', 26)}</span><b>服务器已创建</b><button class="btn primary" data-sheet="dc-setup">继续设置</button></div>`; }
      return `${F.sec(TPL.map(([ic, col, name]) => `<button type="button" class="r3e-nav" data-push="dc-server-create" data-pstate="step2" data-params='${J({ tpl: name })}'><span class="ic" style="background:${col}">${I(ic, 20)}</span><b>${name}</b>${I('chev', 13)}</button>`).join(''), { h: '选择模板' })}
        ${F.sec(`<button type="button" class="r3e-nav" data-push="dc-join"><span class="ic" style="background:var(--raised);color:var(--ink)">${I('link', 20)}</span><b>通过邀请链接加入</b>${I('chev', 13)}</button>`, { h: '已有邀请' })}<div style="height:32px"></div>`;
    },
  });
  CH.acts.dcxServerSave = (a, el, top) => {
    const name = top.querySelector('[data-dc-req]').value.trim() || '我的服务器';
    el.classList.add('busy'); el.textContent = '';
    setTimeout(() => {
      const id = 'cs' + Date.now();
      CH.convs[id] = { id, kind: 'channel', name, letter: name[0], color: '#5865F2', unread: 0, time: '刚刚', role: 'owner', created: true, members: ['me'], notice: '', msgs: [{ id: 'm' + Date.now(), from: 'sys', type: 'text', time: '刚刚', text: `欢迎来到「${name}」，这是服务器的第一个频道。` }], replies: [] };
      DC.sel = id; DC.setup = { done: {} };
      P.nav.push('dc-server-create', {}, 'step3');
    }, 800);
  };
  P.page({
    id: 'dc-join', title: '加入服务器', area: AREA, route: null,
    states: ['normal', 'invalid', 'joining'],
    render: ({ state }) => `${F.sec(F.input({ prefix: I('link', 18), attrs: 'data-dc-req', value: state === 'normal' ? '' : 'chein.cn/i/xx', ph: 'chein.cn/i/c1x7Kz', label: '邀请链接' }), { h: '邀请链接', err: state === 'invalid', foot: state === 'invalid' ? '邀请链接无效或已过期' : '例如 c1x7Kz' })}
      <div class="group-title">或者</div>
      <div class="group">${ui.cell({ icon: 'qr', title: '扫一扫邀请码', on: { toast: '打开扫码' } })}${ui.cell({ icon: 'compass', title: '去发现俱乐部', on: { tab: 'clubs' } })}</div>
      <div style="height:120px"></div>
      <div class="cta"><button class="btn primary${state === 'joining' ? ' busy' : ''}" ${CH.act('dcxJoin', '')}>${state === 'joining' ? '' : '通过邀请链接加入'}</button></div>`,
  });
  CH.acts.dcxJoin = (a, el, top) => {
    const inp = top.querySelector('[data-dc-req]'); const v = inp.value.trim();
    if (!/c[1-4]/.test(v)) { F.err(inp, '邀请链接无效或已过期'); return; }
    el.classList.add('busy'); el.textContent = '';
    setTimeout(() => { const id = v.match(/c[1-4]/)[0]; const c = CH.convs[id]; if (c) c.left = false; DC.sel = id; P.nav.switchTab('channel'); P.toast(`已加入「${c ? c.name : '服务器'}」`); }, 800);
  };

  /* ---------------- 搜索 ---------------- */
  P.page({
    id: 'dc-search', title: '搜索', area: AREA, route: null, large: true, nav: { right: [{ icon: 'search', label: '搜索', on: { toast: '输入关键词搜索' } }] },
    states: ['normal', 'no-results', 'loading'],
    render: ({ state, params }) => {
      const c = srv(params); const subs = DC.subConvs(c).concat([c]);
      const msgs = []; subs.forEach((s) => (s && s.msgs || []).forEach((m) => { if (m.type === 'text' && m.from !== 'sys') msgs.push([s, m]); }));
      const q = state === 'no-results' ? '火星' : '';
      const res = (arr) => arr.map(([s, m]) => { const p = CH.person(m.from); return `<div class="dcx-res" data-push="channel-chat" data-params='${J({ id: s.id })}'>${CH.avatarHtml(m.from, 'dcav')}<div class="tx"><b>${esc(p.name)}</b><span class="ch">#${esc(s.chName || '闲聊')}${m.time ? ' · ' + esc(m.time) : ''}</span><p>${esc(m.text)}</p></div></div>`; }).join('');
      const imgs = []; subs.forEach((s) => (s && s.msgs || []).forEach((m) => { if (m.type === 'image') imgs.push(m.src); }));
      const people = (c.members || []).map((k) => { const p = CH.person(k); const r = CH.roleOf(c, k); return `<div class="dcx-res" ${k === 'me' ? '' : `data-chanact="profile" data-chanarg='"${k}"'`}>${CH.avatarHtml(k, 'dcav')}<div class="tx"><b style="color:${DC.ROLE[r][1] || 'var(--ink)'}">${esc(p.name)}</b><p>${DC.ROLE[r][0] || '成员'}${DC.online[k] ? ' · 在线' : ''}</p></div></div>`; }).join('');
      const links = `<div class="dcx-res" data-toast="打开链接">${I('link', 22)}<div class="tx"><b>chein.cn/route/bund-night</b><p>外滩夜行路线 · #活动通知</p></div></div><div class="dcx-res" data-toast="打开链接">${I('link', 22)}<div class="tx"><b>chein.cn/t/t3</b><p>高温末日逃生 · #公告</p></div></div>`;
      const files = `<div class="dcx-res" data-toast="已下载">${I('file', 22)}<div class="tx"><b>俱乐部守则.pdf</b><p>128 KB · #公告</p></div></div>`;
      const pins = `<div class="dcx-res">${I('pin2', 22)}<div class="tx"><b>俱乐部守则</b><p>集合不迟到、拍照先征得同意、离队前在频道里说一声。</p></div></div>`;
      const none = ui.empty({ icon: 'search', title: '没有找到结果' });
      if (state === 'loading') return `<div class="searchf" style="margin:0 16px 10px">${I('search', 16)}<input placeholder="${P.lang() === 'en' ? `Search ${esc(P.t ? P.t(c.name) : c.name)}` : `在 ${esc(c.name)} 中搜索`}" aria-label="搜索"></div>${ui.skeleton('list')}`;
      return `<div class="searchf" style="margin:0 20px 12px">${I('search', 16)}<input data-dcs value="${esc(q)}" placeholder="${P.lang() === 'en' ? `Search ${esc(P.t ? P.t(c.name) : c.name)}` : `在 ${esc(c.name)} 中搜索`}" aria-label="搜索"></div>
        ${ui.seg(['消息', '成员', '媒体', '文件', '置顶'], 0, 'dcs', 'segmented')}<div style="height:12px"></div>
        ${ui.pane('dcs', 0, q ? none : `<div data-dcs-list>${res(msgs)}</div><div data-dcs-none hidden>${none}</div>`)}
        ${ui.pane('dcs', 1, people)}
        ${ui.pane('dcs', 2, imgs.length ? `<div class="dcx-media">${imgs.map((s) => `<img src="${s}" alt="" data-chanact="viewImg" data-chanarg='"${s}"'>`).join('')}</div>` : none)}
        ${ui.pane('dcs', 3, links + files)}${ui.pane('dcs', 4, pins)}`;
    },
    bind: (root) => {
      const inp = root.querySelector('[data-dcs]'); if (!inp) return;
      inp.addEventListener('input', () => {
        const q = inp.value.trim().toLowerCase(); let n = 0;
        root.querySelectorAll('[data-dcs-list] .dcx-res').forEach((r) => { const hit = !q || r.textContent.toLowerCase().includes(q); r.hidden = !hit; if (hit) n++; });
        const none = root.querySelector('[data-dcs-none]'); if (none) none.hidden = n > 0;
      });
    },
  });
  if (!CH.acts.viewImg) CH.acts.viewImg = (src) => (CH.viewImage ? CH.viewImage(src) : P.toast('查看大图'));

  /* ---------------- 通知中心 ---------------- */
  P.page({
    id: 'dc-notify', title: '通知', area: AREA, route: null,
    states: ['normal', 'mentions', 'empty'],
    nav: { right: [{ icon: 'gear', label: '通知设置', on: { asheet: { title: '通知设置', items: [{ t: '显示身份组提及', toast: '已开启' }, { t: '显示 @everyone 提及', toast: '已开启' }, { t: '全部标为已读', toast: '已全部标为已读' }] } } }] },
    render: ({ state }) => {
      if (state === 'empty') return ui.empty({ icon: 'bell', title: '没有新通知' });
      const L = (id) => DC.look(CH.convs[id] || {});
      const rows = [
        ['c1', true, '林野 在 #集合点 提到了你', '@探索者 你从哪个口进来？我在 2 号门等', '2 分钟前', true],
        ['c1', true, '群主·老陈 在 #闲聊 提到了你', '今晚 19:30 老码头集合 @探索者 记得带上次的通关卡', '21:04', true],
        ['c1', false, '外滩夜行俱乐部 有新活动', '圣诞夜 · 城市寻树 · 12月24日 18:00', '1 小时前', false],
        ['c2', false, '苏州河摄影社 · #器材交流', '阿柚：别买过期卷就行 😂', '昨天', false],
        ['c3', false, '圣诞颂歌 · 城市夜游', '第 3 条线索已解锁', '周一', false],
      ].filter((r) => state !== 'mentions' || r[1]);
      return `${ui.seg(['全部', '提及'], state === 'mentions' ? 1 : 0, 'dcn', 'segmented')}<div style="height:12px"></div>
        ${[0, 1].map((p) => ui.pane('dcn', p, rows.filter((r) => p === 0 || r[1]).map(([id, men, t, body, when, un]) => { const c = CH.convs[id] || {}; const lk = L(id); return `<div class="dcx-nt${un ? ' un' : ''}" data-push="channel-chat" data-params='${J({ id: men ? (id + (t.includes('集合点') ? '~meet' : '')) : id })}'><span class="sv" style="${lk.icon ? `background-image:url(${lk.icon})` : `background:${c.color || '#555'}`}">${lk.icon ? '' : esc(c.letter || '')}</span><div class="tx"><b>${esc(t)}</b><p>${esc(body)}</p><small>${esc(when)}</small></div></div>`; }).join(''), state === 'mentions' ? 1 : 0)).join('')}`;
    },
  });

  /* ---------------- 频道和身份组 / 服务器个人资料 ---------------- */
  P.page({
    id: 'dc-roles', title: '频道和身份组', area: AREA, route: null,
    states: ['normal'],
    nav: ({ params }) => ({ right: [{ icon: 'plus', label: '新建身份组', on: { push: 'dc-role-edit', params: JSON.stringify({ id: srv(params).id, role: '' }) } }] }),
    render: ({ params }) => {
      const c = srv(params);
      const roles = [['群主', '#FFB340', 1, '全部权限'], ['管理员', '#64A8FF', 2, '管理频道、置顶消息、禁言'], ['领队', '#30D158', 3, '创建活动、在 #公告 发言'], ['成员', '#C7C7C7', (c.members || []).length, '查看与发言']];
      return `<div class="r3e-ctx">${esc(c.name)}</div><div style="height:12px"></div><div class="group">${roles.map(([n, col, k, d]) => `<div class="dcx-role" data-push="dc-role-edit" data-params='${J({ id: c.id, role: n })}' role="button" aria-label="编辑身份组 ${n}，${k} 人"><i style="background:${col}"></i><b style="color:${col}">${n}<div class="tiny faint" style="font-weight:400">${d}</div></b><span>${k} 人</span>${I('chev', 13)}</div>`).join('')}</div>
        <div class="group-title">频道权限</div><div class="group">${CH.subsFor(c).map((g) => ui.cell({ icon: 'tray', title: g.cat, sub: g.items.map((i) => (i.type === 'voice' ? '🔊' : '#') + i.name).join(' · '), on: { push: 'dc-role-edit', params: JSON.stringify({ id: c.id, role: '成员', cat: g.cat }) } })).join('')}</div>`;
    },
  });
  P.page({
    id: 'dc-server-profile', title: '服务器个人资料', area: AREA, route: null,
    states: ['normal', 'saving'],
    render: ({ state, params }) => {
      const c = srv(params);
      return `<div class="dcx-up" style="margin-top:12px;background-image:url(${P.data.me.avatar});border-style:solid" data-toast="更换头像" role="button" aria-label="更换头像"><span class="pl">${I('pencil', 14)}</span></div>
        ${F.sec(F.input({ value: P.data.me.name, max: 32, label: '服务器昵称' }), { h: '昵称', foot: P.lang() === 'en' ? 'Only in ' + (P.t ? P.t(c.name) : c.name) : '仅在 ' + c.name + ' 显示' })}
        ${F.sec(F.area({ ph: '介绍一下自己', label: '个人简介' }), { h: '简介' })}
        <div style="height:28px"></div><div class="group">${ui.cell({ icon: 'shield', title: '身份组', value: c.role === 'owner' ? '群主' : '成员', chev: false })}</div>
        <div style="height:120px"></div>
        <div class="cta"><button class="btn primary${state === 'saving' ? ' busy' : ''}" data-busy data-busy-then='{"back":"","toast":"已保存"}'>${state === 'saving' ? '' : '保存'}</button></div>`;
    },
  });
})(window.Proto);
/* R3 (owner-1219f) English for the strings added by the restyle */
Object.assign(window.__EN || {}, { '地点': 'Location', '名称': 'Name', '时间': 'Time', '介绍': 'About', '开始': 'Starts', '日期': 'Date', '#语音': '#voice', '成员可一键导航': 'One-tap directions', '这次活动做什么（选填）': 'What is it about (optional)', '类型': 'Type', '文字、数字和连字符': 'Letters, numbers and hyphens', '分类': 'Category', '新建分类': 'New category', '仅选定的成员可见': 'Only chosen members', '新频道默认私密': 'New channels are private', '主题': 'Topic', '这个频道聊什么': 'What this channel is for', '慢速模式': 'Slow mode', '不活跃后隐藏': 'Hide after inactivity', '选择模板': 'Pick a template', '已有邀请': 'Have an invite', '通过邀请链接加入': 'Join with an invite link', '例如 c1x7Kz': 'e.g. c1x7Kz', '昵称': 'Nickname', '简介': 'Bio', '介绍一下自己': 'Say something about yourself', '感兴趣的人': 'Interested', '报名详情': 'Sign-up details', '日历': 'Calendar', '新成员': 'New member', '常一起走': 'Walks together often', '名称与颜色': 'Name and colour', '群主拥有全部权限': 'The owner has every permission', '移出身份组': 'Remove from role', '已移出': 'Removed', '24 小时内处理': 'Handled within 24 hours', '补充说明（选填）': 'Details (optional)', '注明出处': 'Credited to you', '关闭后打卡匿名': 'Off: check-ins are anonymous', '去俱乐部': 'Browse clubs', '谁可以私信我': 'Who can message me', '今天': 'Today', '即将举行': 'Upcoming', '已结束': 'Ended' });
