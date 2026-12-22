/* u3b · 添加小组件 (widget-howto), 12-22 hand-off (handoff/u3b/widget-howto.md + widget-howto.html).
   A short sheet over 设置 with three steps and one white button 知道了. It replaces the in-app widget gallery:
   Apple asks apps not to copy their widgets inside the app, so the phone previews (主屏幕 / 锁定屏幕 / 待机) are gone.
   - widget-howto is a new page id declared present:'sheet' with 设置 as its parent, so a link (#/widget-howto) or a push
     opens it as a pop-up over 设置.
   - widgets-gallery keeps its id only as a redirect stub (P.aliases): the old link from 设置 › 小组件 and any copied
     #/widgets-gallery link now open 设置 with this sheet.
   - The pop-up is the framework sheet (#sheet); it carries data-sheet-name="__page:widget-howto", so every rule
     below is scoped to that attribute (a sheet is not a .screen).
   Motion: the small icons in step 1 jiggle; they stand still under Reduce Motion. No haptics, no sound. */
(function (P) {
  'use strict';
  const ID = 'widget-howto';
  const OLD = 'widgets-gallery';
  const esc = P.esc;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  /* the drawing is a 320 × 716 phone; the prototype phone is 402 × 874: lengths scale by K, text also by --ts */
  const K = 402 / 320;
  const z = (n) => `${+(n * K).toFixed(2)}px`;
  const t = (n) => `calc(${z(n)} * var(--ts, 1))`;
  const S = `#sheet[data-sheet-name="__page:${ID}"]`;

  if (!document.getElementById('u3-widget-howto-css')) {
    const css = document.createElement('style');
    css.id = 'u3-widget-howto-css';
    css.textContent = `
.scrim:has(+ ${S}.on){background:rgba(0,0,0,.6)}
${S}{left:0;right:0;bottom:0;top:auto;height:72.6%;max-height:calc(100% - 60px);padding:0;border:0;border-radius:${z(38)} ${z(38)} ${z(43)} ${z(43)};background:#1c1c1e!important;-webkit-backdrop-filter:none!important;backdrop-filter:none!important;box-shadow:none;display:flex;flex-direction:column;overflow:hidden;color:#fff;transition:transform .5s var(--spring),height .45s var(--spring)}
${S}.large{height:calc(100% - 60px)}
${S}>.grab{position:relative;top:0;flex:0 0 auto;margin:0;padding:${z(6)} 0 0;height:auto;cursor:pointer}
${S}>.grab::before{display:none}
${S}>.grab::after{width:${z(36)};height:${z(5)};border-radius:3px;background:#5a5a5e}
${S} .u3-hwr{flex:1;min-height:0;display:flex;flex-direction:column}
${S} .u3-sh{flex:0 0 auto;display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:${z(8)} ${z(14)} 0}
${S} .u3-sh b{text-align:center;font:600 ${t(17)}/1.3 var(--sys);margin:0}
${S} .u3-sh .u3-c{all:unset;box-sizing:border-box;width:${z(36)}!important;height:${z(36)}!important;min-width:0!important;border-radius:50%!important;border:0!important;padding:0!important;background:rgba(44,44,46,.72)!important;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14)!important;-webkit-backdrop-filter:blur(18px)!important;backdrop-filter:blur(18px)!important;color:#fff!important;display:flex!important;align-items:center;justify-content:center;cursor:pointer;position:relative;transition:transform .3s var(--spring)}
${S} .u3-sh .u3-c:after{content:"";position:absolute;inset:-4px}
${S} .u3-sh .u3-c:active{transform:scale(.92)}
${S} .u3-sh .u3-c:focus-visible{outline:2px solid #fff;outline-offset:2px}
${S} .u3-sh .u3-c svg{width:${z(18)}!important;height:${z(18)}!important;stroke:currentColor;fill:none;stroke-width:1.8;stroke-linecap:round}
${S} .u3-shb{flex:1;min-height:0;overflow-y:auto;overscroll-behavior:contain;margin:0;padding:${z(10)} 0 0;list-style:none;scrollbar-width:none}
${S} .u3-shb::-webkit-scrollbar{display:none}
${S} .u3-hw{display:flex;gap:${z(14)};align-items:center;padding:${z(14)} ${z(20)};margin:0}
${S} .u3-hw .n{font:600 ${t(16.5)}/1.35 var(--sys);flex:1;min-width:0;overflow-wrap:anywhere}
${S} .u3-hw .n small{display:block;font-weight:400;color:#8e8e93;font-size:${t(14)}}
${S} .u3-hw .il{width:${z(104)};height:${z(84)};border-radius:${z(18)};background:#2c2c2e;overflow:hidden;position:relative;flex:0 0 auto;color:#fff}
${S} .u3-jg{display:grid;grid-template-columns:repeat(3,1fr);gap:${z(9)};padding:${z(12)}}
${S} .u3-jg i{aspect-ratio:1;border-radius:${z(8)};background:#5a5a5e;animation:u3whJg .28s ease-in-out infinite alternate}
${S} .u3-jg i:nth-child(2n){animation-delay:-.14s}
@keyframes u3whJg{from{transform:rotate(-2.5deg)}to{transform:rotate(2.5deg)}}
${S} .u3-act{position:absolute;left:${z(12)};top:${z(14)};height:${z(26)};border-radius:${z(13)};padding:0 ${z(12)};font:600 ${z(12)}/1 var(--sys);background:#fff;color:#000;display:flex;align-items:center}
${S} .u3-addw{position:absolute;left:${z(12)};right:0;top:${z(46)};height:${z(50)};box-sizing:border-box;background:#48484a;border-radius:${z(10)} 0 0 0;font:400 ${z(11.5)}/1.3 var(--sys);padding:${z(7)} ${z(10)};white-space:nowrap}
${S} .u3-in{margin:${z(10)} ${z(8)} 0;height:${z(26)};border-radius:${z(13)};background:#48484a;display:flex;align-items:center;gap:${z(4)};padding:0 ${z(8)};color:#fff;font:400 ${z(12)}/1 var(--sys)}
${S} .u3-in svg{width:${z(12)};height:${z(12)};flex:0 0 auto;stroke:currentColor;fill:none;stroke-width:1.8;stroke-linecap:round}
${S} .u3-mini{margin:${z(8)} ${z(26)} 0;height:${z(52)};border-radius:${z(12)};padding:${z(7)};background:#000;box-sizing:border-box;overflow:hidden;box-shadow:0 8px 20px rgba(0,0,0,.35)}
${S} .u3-mini small{display:block;font:400 ${z(8)}/1.3 var(--sys);color:#aeaeb2}
${S} .u3-mini b{display:block;font:700 ${z(15)}/1.3 var(--sysd);letter-spacing:-.02em;font-variant-numeric:tabular-nums}
${S} .u3-shf{flex:0 0 auto;padding:${z(12)} ${z(16)} ${z(24)}}
${S} .u3-wbtn{all:unset;box-sizing:border-box;width:100%;min-height:${z(52)};padding:${z(8)} ${z(16)};border-radius:${z(26)};background:#fff;color:#000;font:600 ${t(16)}/1.2 var(--sys);display:flex;align-items:center;justify-content:center;text-align:center;cursor:pointer;transition:transform .3s var(--spring)}
${S} .u3-wbtn:active{transform:scale(.96)}
${S} .u3-wbtn:focus-visible{outline:2px solid #fff;outline-offset:3px}
.phone.reduce-motion ${S}{transition:opacity .25s;transform:none;opacity:0}
.phone.reduce-motion ${S}.on{opacity:1}
.phone.reduce-motion ${S} .u3-jg i,.phone.reduce-motion ${S} .u3-wbtn,.phone.reduce-motion ${S} .u3-c{animation:none;transition:none}
@media (prefers-reduced-motion:reduce){
${S}{transition:opacity .25s;transform:none;opacity:0}${S}.on{opacity:1}
${S} .u3-jg i,${S} .u3-wbtn,${S} .u3-c{animation:none;transition:none}
}
`;
    document.head.appendChild(css);
  }

  const svgI = (d) => `<svg viewBox="0 0 24 24" aria-hidden="true">${d}</svg>`;
  const ICON = { x: '<path d="M6 6l12 12M18 6L6 18"/>', search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>' };

  /* the three steps: title, grey line, small picture (pictures are decoration; the text says it all) */
  const steps = () => [
    [L('按住桌面空白处', 'Touch and hold an empty spot'), L('图标会开始抖动', 'The icons start to jiggle'),
      `<div class="u3-jg">${'<i></i>'.repeat(6)}</div>`],
    [L('点左上角「编辑」', 'Tap Edit, top left'), L('再点「添加小组件」', 'Then tap Add Widget'),
      `<span class="u3-act">${esc(L('编辑', 'Edit'))}</span><span class="u3-addw">${esc(L('添加小组件', 'Add Widget'))}</span>`],
    [L('搜索「城瘾」', 'Search for Chein'), L('选一个样子，点添加', 'Pick a style, tap Add Widget'),
      `<div class="u3-in">${svgI(ICON.search)}${esc(L('城瘾', 'Chein'))}</div><div class="u3-mini"><small>${esc(L('上海', 'Shanghai'))}</small><b>17.4%</b></div>`],
  ];

  P.page({
    id: ID,
    title: '添加小组件',
    area: '我的',
    route: null,
    present: 'sheet',
    states: ['normal'],
    sheetOpts: { medium: true },
    nav: { title: '添加小组件' },
    render: () => `<div class="u3-hwr"><div class="u3-sh"><button class="u3-c" data-close aria-label="${esc(L('关闭', 'Close'))}">${svgI(ICON.x)}</button><b role="heading" aria-level="2">${esc(L('添加小组件', 'Add a widget'))}</b><span></span></div>
      <ol class="u3-shb">${steps().map((s) => `<li class="u3-hw"><div class="n">${esc(s[0])}<small>${esc(s[1])}</small></div><div class="il" aria-hidden="true">${s[2]}</div></li>`).join('')}</ol>
      <div class="u3-shf"><button class="u3-wbtn" data-close>${esc(L('知道了', 'Got it'))}</button></div>
    </div>`,
  });
  P.parents[ID] = 'settings';
  if (P.entryLabels) P.entryLabels[ID] = ['设置 · 添加小组件', 'Settings · Add a widget'];

  /* widgets-gallery: id kept for old links only. P.aliases sends push / open / #/widgets-gallery to widget-howto,
     which opens as a sheet over 设置 (its parent). The gallery body is gone. */
  P.aliases[OLD] = ID;
  if (P.pages[OLD]) {
    Object.assign(P.pages[OLD], {
      title: '添加小组件',
      states: ['normal'],
      nav: { title: '' },
      sheets: undefined,
      render: () => '',
      bind: undefined,
    });
  }
})(window.Proto);
