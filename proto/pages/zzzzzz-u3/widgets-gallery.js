/* u3 · 小组件 (widgets-gallery), 12-22 hand-off. Replaces proto/pages/widgets/widgets-gallery.js in place
   (same id, area, route and incoming link from 设置 › 小组件).
   One iPhone outline that swipes between 主屏幕 / 锁定屏幕 / 待机; the switch's thumb follows the scroll 1:1;
   the lower edge fades out; one white button 怎么添加 opens the how-to sheet.
   Only widgets the WidgetKit extension really ships are drawn (LiveActivityWidget/QuestBoardWidgets.swift and
   QuestNextStopWidget.swift on ui/preview-1220):
     城市进度 QuestCityProgressWidget   systemSmall · systemMedium · accessoryCircular · accessoryRectangular
     连续探索 QuestRoamStreakWidget     systemSmall · systemMedium · accessoryCircular · accessoryRectangular
     下一场活动 QuestEventCountdownWidget systemSmall · systemMedium · accessoryRectangular · accessoryInline
     下一站 QuestNextStopWidget         systemSmall · systemMedium · accessoryRectangular · accessoryCircular
   No widget has a large family, so the size menu offers 小 / 中 only.
   Removed on purpose (owner, 12-22): 天色 / 外观 / 标注 review switches, size captions, app icons, control centre,
   remove / edit / jiggle flows, 感兴趣 intent button, StandBy rotate and night toggle. */
(function (P) {
  'use strict';
  const ID = 'widgets-gallery';
  const def = P.pages[ID];
  if (!def) return;
  const esc = P.esc;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  /* the drawing is a 320-pt-wide phone; the prototype phone is 402 pt: scale every drawn length by the same factor */
  const K = 402 / 320;
  const z = (n) => `${+(n * K).toFixed(2)}px`;
  const S = `.screen[data-page="${ID}"]`;

  /* ---------------- sample data (prototype only; native reads the App Group sections) ---------------- */
  const DATA = {
    city: { name: '上海', revealed: 0.174, stamps: 18 },
    streak: { days: 5, week: [1, 1, 1, 1, 1, 0, 0] },
    // 12 weeks × 7 days for the medium grid, oldest first; the last 7 match the small widget's dots
    grid: (() => { const g = []; for (let i = 0; i < 84; i++) g.push(i >= 77 ? [1, 1, 1, 1, 1, 0, 0][i - 77] : ((i * 7 + 3) % 5 === 0 || (i * 3) % 11 === 1) ? 1 : 0); return g; })(),
    event: { title: '外滩夜行', when: '今晚 19:30', photo: 'assets/club_apply_hero.jpg' },
    next: { stop: '老码头', left: '还有 420 米' },
    lockDate: '12月19日 周六',
  };
  const EVENT_AT = Date.now() + ((9 * 60 + 49) * 60 + 12) * 1000;
  const pad = (n) => String(n).padStart(2, '0');
  const countdown = () => { const s = Math.max(0, Math.round((EVENT_AT - Date.now()) / 1000)); return `${pad(Math.floor(s / 3600))}:${pad(Math.floor(s / 60) % 60)}:${pad(s % 60)}`; };

  /* sizes that exist in the extension, per widget on the Home Screen */
  const FAM = { city: ['s', 'm'], streak: ['s', 'm'], event: ['s', 'm'] };
  const NAME = { city: ['城市进度', 'City progress'], streak: ['连续探索', 'Streak'], event: ['下一场活动', 'Next activity'] };
  const SIZE = { s: ['小', 'Small'], m: ['中', 'Medium'], l: ['大', 'Large'] };
  const V = { size: { city: 's', streak: 's', event: 'm' }, screen: 0, menu: null };

  /* ---------------- styles (shared rules taken from _kit.html, scaled) ---------------- */
  const css = document.createElement('style');
  css.dataset.u3 = ID;
  css.textContent = `
${S},#phone #stack ${S}{background:#000;overflow:hidden;--glass:rgba(44,44,46,.72);--glass-edge:rgba(255,255,255,.14);--ink:#fff}
${S}>.nav{position:absolute;left:0;right:0;top:0}
${S} .u3-wgp{position:absolute;inset:0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none;padding-top:106px;display:flex;flex-direction:column;color:#fff}
${S} .u3-wgp::-webkit-scrollbar{display:none}
${S} .u3-h1{text-align:center;padding:${z(4)} ${z(20)} 0;margin:10px 0 0;font:700 ${z(28)}/1.5 var(--sysd);letter-spacing:-.01em}
${S} .u3-seg{position:relative;display:flex;margin:${z(16)} ${z(36)} 0;background:#1c1c1e;border-radius:${z(10)};padding:${z(2)};touch-action:manipulation}
${S} .u3-seg button{all:unset;position:relative;z-index:1;flex:1;text-align:center;padding:${z(6)} 0;font:400 ${z(13)}/1.5 var(--sys);color:#aaa;border-radius:${z(8)};cursor:pointer;min-height:${z(19.5)};transition:color .2s}
${S} .u3-seg button.on{color:#fff;font-weight:600}
${S} .u3-seg button:focus-visible{outline:2px solid #fff;outline-offset:-2px}
${S} .u3-seg .th{position:absolute;z-index:0;left:${z(2)};top:${z(2)};bottom:${z(2)};width:calc((100% - ${z(4)}) / 3);background:#3a3a3c;border-radius:${z(8)};will-change:transform}
${S} .u3-dev{display:flex;overflow-x:auto;overflow-y:hidden;scroll-snap-type:x mandatory;scrollbar-width:none;margin-top:${z(8)};-webkit-mask-image:linear-gradient(#000 82%,transparent);mask-image:linear-gradient(#000 82%,transparent);overscroll-behavior-x:contain;cursor:grab;flex:0 0 auto;-webkit-user-select:none;user-select:none}
${S} .u3-dev.drag{scroll-snap-type:none;cursor:grabbing}
${S} .u3-dev::-webkit-scrollbar{display:none}
${S} .u3-dev>div{flex:0 0 100%;scroll-snap-align:center;scroll-snap-stop:always;display:flex;justify-content:center}
${S} .u3-ip{width:${z(252)};max-width:calc(100% - 24px);height:${z(430)};border-radius:${z(44)} ${z(44)} 0 0;border:${z(5)} solid #3a3a3c;border-bottom:0;background:linear-gradient(160deg,#4a4a4e,#1a1a1c 60%);padding:${z(44)} ${z(14)} 0;position:relative;overflow:hidden;box-sizing:border-box}
${S} .u3-ip:before{content:"";position:absolute;left:50%;top:${z(10)};width:${z(70)};height:${z(20)};margin-left:${z(-35)};border-radius:${z(10)};background:#000;z-index:3}
${S} .u3-hs{display:grid;grid-template-columns:1fr 1fr;gap:${z(12)};grid-auto-flow:row dense}
${S} .u3-wg{all:unset;box-sizing:border-box;display:flex;flex-direction:column;align-items:stretch;justify-content:flex-start;text-align:left;border-radius:${z(20)};background:#000;color:#fff;padding:${z(12)};overflow:hidden;position:relative;box-shadow:0 ${z(8)} ${z(20)} rgba(0,0,0,.35);height:${z(105)};cursor:pointer;-webkit-user-select:none;user-select:none;-webkit-tap-highlight-color:transparent;transition:transform .42s var(--spring),box-shadow .3s,filter .3s;min-width:0}
${S} .u3-wg.m{grid-column:span 2}
${S} .u3-wg:focus-visible{outline:2px solid #fff;outline-offset:3px}
${S} .u3-wg:active{transform:scale(.97)}
${S} .u3-wg small{font:400 ${z(10.5)}/1.5 var(--sys);color:#aeaeb2;display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S} .u3-wg b{font:700 ${z(28)}/1.5 var(--sysd);letter-spacing:-.02em;font-variant-numeric:tabular-nums}
${S} .u3-wg .u3-u{font:400 ${z(14)}/1.5 var(--sys)}
${S} .u3-ring{position:absolute;left:50%;top:${z(26)};margin-left:${z(-35)};width:${z(70)};height:${z(70)}}
${S} .u3-wg.m .u3-ring{left:auto;right:${z(18)};margin-left:0;top:${z(17)}}
${S} .u3-ring .pr{animation:u3wgRing .9s var(--ease) .15s both}
@keyframes u3wgRing{from{stroke-dashoffset:157}}
${S} .u3-wk7{display:flex;gap:${z(4)};margin-top:${z(10)}}
${S} .u3-wk7 i{width:${z(8)};height:${z(8)};border-radius:50%;background:#fff}
${S} .u3-wk7 i.o{background:#3a3a3c}
${S} .u3-grid{position:absolute;right:${z(14)};top:${z(12)};display:grid;grid-template-rows:repeat(7,${z(8)});grid-auto-flow:column;grid-auto-columns:${z(8)};gap:${z(3)}}
${S} .u3-grid i{border-radius:50%;background:#3a3a3c}${S} .u3-grid i.on{background:#fff}
${S} .u3-ev{background-color:#000;--ph:none}
${S} .u3-ev.m{background:linear-gradient(90deg,#000 34%,rgba(0,0,0,.1)),var(--ph) right center/62% no-repeat #000}
${S} .u3-ev .tt{font:700 ${z(17)}/1.3 var(--sysd);margin-top:${z(3)};white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
${S} .u3-ev b.cd{position:absolute;left:${z(12)};bottom:${z(10)};font-size:${z(22)};line-height:1.3;animation:u3wgRise .5s var(--ease) .1s both}
${S} .u3-ev:not(.m) b.cd{font-size:${z(17)}}
${S} .u3-ev .em{font:600 ${z(14)}/1.35 var(--sys);margin-top:${z(6)};white-space:normal}
@keyframes u3wgRise{from{opacity:0;transform:translateY(${z(8)})}}
${S} .u3-st{font:700 ${z(15)}/1.4 var(--sys)!important;letter-spacing:0!important;display:block;margin-top:${z(6)}}
${S} .u3-ap{display:grid;grid-template-columns:repeat(4,1fr);gap:${z(14)} ${z(12)};margin-top:${z(16)}}
${S} .u3-ap i{aspect-ratio:1;border-radius:${z(12)};background:rgba(255,255,255,.12)}
${S} .u3-lkip{background:linear-gradient(180deg,rgba(0,0,0,.35),rgba(0,0,0,.1)),url(assets/gameplay/cover-9914401.jpg) center/cover}
${S} .u3-lk{text-align:center;color:#fff}
${S} .u3-lk .d{font:400 ${z(13)}/1.5 var(--sys);opacity:.85}
${S} .u3-lk .h{font:600 ${z(70)}/1 var(--sysd);letter-spacing:-.03em;font-variant-numeric:tabular-nums}
${S} .u3-lw{display:flex;gap:${z(8)};justify-content:center;margin-top:${z(14)}}
${S} .u3-lw>button{all:unset;cursor:pointer;transition:transform .42s var(--spring)}
${S} .u3-lw>button:focus-visible{outline:2px solid #fff;outline-offset:2px}
${S} .u3-lw .o{width:${z(52)};height:${z(52)};border-radius:50%;background:rgba(255,255,255,.16);display:flex;align-items:center;justify-content:center;font:700 ${z(14)}/1 var(--sys);position:relative;white-space:nowrap}
${S} .u3-lw .o svg{position:absolute;inset:${z(4)};width:calc(100% - ${z(8)});height:calc(100% - ${z(8)})}
${S} .u3-lw .rr{display:block;height:${z(52)};box-sizing:border-box;border-radius:${z(14)};background:rgba(255,255,255,.16);padding:${z(9)} ${z(10)};text-align:left;font:600 ${z(12)}/1.4 var(--sys);white-space:nowrap;max-width:${z(140)};overflow:hidden;text-overflow:ellipsis}
${S} .u3-lw .rr small{font-weight:400;opacity:.8;font-size:${z(11.5)};display:block;overflow:hidden;text-overflow:ellipsis}
${S} .u3-sby{width:${z(292)};max-width:calc(100% - 24px);height:${z(150)};box-sizing:border-box;border-radius:${z(26)};border:${z(5)} solid #3a3a3c;background:#000;margin-top:${z(96)};display:grid;grid-template-columns:1fr 1fr;gap:${z(12)};padding:${z(14)};align-items:center}
${S} .u3-sby .u3-lk .h{font-size:${z(52)}}
${S} .u3-sby .u3-wg{height:${z(112)};background:#1c1c1e}
${S} .u3-lift{transform:scale(1.06)!important;box-shadow:0 ${z(18)} ${z(40)} rgba(0,0,0,.6);z-index:6;position:relative}
${S} .u3-dimw{position:absolute;inset:0;z-index:5;background:rgba(0,0,0,.45);opacity:0;pointer-events:none;transition:opacity .25s}
${S} .u3-dimw.on{opacity:1;pointer-events:auto}
${S} .u3-menu{position:absolute;z-index:7;min-width:${z(150)};border-radius:${z(20)};background:rgba(44,44,46,.92);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);padding:${z(6)} 0;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.16),0 20px 50px rgba(0,0,0,.5);animation:u3wgMenu .42s cubic-bezier(.2,.9,.25,1.12) both;transform-origin:var(--ox,50%) 0}
${S} .u3-menu button{all:unset;box-sizing:border-box;display:flex;align-items:center;gap:${z(12)};width:100%;min-height:44px;padding:0 ${z(16)};font:400 ${z(15)}/1.3 var(--sys);cursor:pointer}
${S} .u3-menu button:focus-visible{background:rgba(255,255,255,.08)}
${S} .u3-menu button svg{width:${z(16)};height:${z(16)};stroke:currentColor;fill:none;stroke-width:2;stroke-linecap:round;stroke-linejoin:round;margin-left:auto}
${S} .u3-menu button+button{box-shadow:inset 0 .5px 0 #48484a}
@keyframes u3wgMenu{0%{transform:scale(.4);opacity:0}100%{transform:none;opacity:1}}
${S} .u3-foot{position:sticky;bottom:0;margin-top:auto;padding:${z(28)} ${z(16)} ${z(30)};background:linear-gradient(180deg,rgba(0,0,0,0),#000 32%);display:flex;flex-direction:column;gap:${z(10)};z-index:4}
${S} .u3-wbtn{all:unset;box-sizing:border-box;width:100%;height:${z(52)};border-radius:${z(26)};background:#fff;color:#000;font:600 ${z(16)}/1.2 var(--sys);display:flex;align-items:center;justify-content:center;cursor:pointer;transition:transform .3s var(--spring);text-align:center}
${S} .u3-wbtn:active{transform:scale(.96)}
${S} .u3-wbtn:focus-visible{outline:2px solid #fff;outline-offset:3px}
${S} .u3-tbtn{all:unset;box-sizing:border-box;width:100%;min-height:44px;color:#8e8e93;font:400 ${z(15)}/1.3 var(--sys);display:flex;align-items:center;justify-content:center;cursor:pointer;text-align:center}
${S} .u3-c{all:unset;box-sizing:border-box;border-radius:50%;background:rgba(44,44,46,.72);-webkit-backdrop-filter:blur(18px);backdrop-filter:blur(18px);display:flex;align-items:center;justify-content:center;color:#fff;box-shadow:inset 0 0 0 .5px rgba(255,255,255,.14);width:44px;height:44px;cursor:pointer}
${S} .u3-c svg{width:${z(18)};height:${z(18)};stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round}
${S} .u3-c:focus-visible{outline:2px solid #fff;outline-offset:2px}
/* how-to sheet */
${S} .u3-hto{position:absolute;inset:0;z-index:40;pointer-events:none}
${S} .u3-hto.on{pointer-events:auto}
${S} .u3-hto .dm{position:absolute;inset:0;background:rgba(0,0,0,.6);opacity:0;transition:opacity .3s}
${S} .u3-hto.on .dm{opacity:1}
${S} .u3-sheet{position:absolute;left:0;right:0;bottom:0;min-height:${z(520)};max-height:calc(100% - 60px);display:flex;flex-direction:column;background:#1c1c1e;border-radius:${z(38)} ${z(38)} ${z(43)} ${z(43)};overflow:hidden;transform:translateY(105%);transition:transform .5s cubic-bezier(.32,1.12,.52,1)}
${S} .u3-hto.on .u3-sheet{transform:none}
${S} .u3-hto.drag .u3-sheet{transition:none}
${S} .u3-sheet .gb{all:unset;display:block;width:${z(36)};height:${z(5)};border-radius:3px;background:#5a5a5e;margin:${z(6)} auto 0;cursor:grab;position:relative}
${S} .u3-sheet .gb:after{content:"";position:absolute;left:-30px;right:-30px;top:-14px;bottom:-14px}
${S} .u3-sh{display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:${z(8)} ${z(14)} 0;touch-action:none}
${S} .u3-sh b{text-align:center;font:600 ${z(17)}/1.3 var(--sys)}
${S} .u3-shb{flex:1;overflow-y:auto;padding-top:${z(10)};scrollbar-width:none}
${S} .u3-hw{display:flex;gap:${z(14)};align-items:center;padding:${z(14)} ${z(20)}}
${S} .u3-hw .n{font:600 ${z(16.5)}/1.35 var(--sys);flex:1;min-width:0}
${S} .u3-hw .n small{display:block;font-weight:400;color:#8e8e93;font-size:${z(14)}}
${S} .u3-hw .il{width:${z(104)};height:${z(84)};border-radius:${z(18)};background:#2c2c2e;overflow:hidden;position:relative;flex:0 0 auto}
${S} .u3-jg{display:grid;grid-template-columns:repeat(3,1fr);gap:${z(9)};padding:${z(12)}}
${S} .u3-jg i{aspect-ratio:1;border-radius:${z(8)};background:#5a5a5e;animation:u3wgJg .28s ease-in-out infinite alternate}
${S} .u3-jg i:nth-child(2n){animation-delay:-.14s}
@keyframes u3wgJg{from{transform:rotate(-2.5deg)}to{transform:rotate(2.5deg)}}
${S} .u3-act{position:absolute;left:${z(12)};top:${z(14)};height:${z(26)};border-radius:${z(13)};padding:0 ${z(12)};font:600 ${z(12)}/1 var(--sys);background:#fff;color:#000;display:flex;align-items:center}
${S} .u3-addw{position:absolute;left:${z(12)};right:0;top:${z(46)};height:${z(50)};background:#48484a;border-radius:${z(10)} 0 0 0;font:400 ${z(11.5)}/1.3 var(--sys);padding:${z(7)} ${z(10)};white-space:nowrap}
${S} .u3-in{margin:${z(10)} ${z(8)} 0;height:${z(26)};border-radius:${z(13)};background:#48484a;display:flex;align-items:center;gap:${z(4)};padding:0 ${z(8)};color:#fff;font:400 ${z(12)}/1 var(--sys)}
${S} .u3-in svg{width:${z(12)};height:${z(12)};stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round}
${S} .u3-mini{margin:${z(8)} ${z(26)} 0;height:${z(52)};border-radius:${z(12)};padding:${z(7)};background:#000;box-sizing:border-box;overflow:hidden}
${S} .u3-mini small{display:block;font:400 ${z(8)}/1.3 var(--sys);color:#aeaeb2}
${S} .u3-mini b{font:700 ${z(15)}/1.3 var(--sysd);font-variant-numeric:tabular-nums}
${S} .u3-shf{padding:${z(12)} ${z(16)} ${z(24)}}
.phone.reduce-motion ${S} .u3-jg i,.phone.reduce-motion ${S} .u3-ring .pr,.phone.reduce-motion ${S} .u3-ev b.cd,.phone.reduce-motion ${S} .u3-menu{animation:none}
.phone.reduce-motion ${S} .u3-sheet{transition:none;opacity:0}
.phone.reduce-motion ${S} .u3-hto.on .u3-sheet{opacity:1;transition:opacity .25s}
.phone.reduce-motion ${S} .u3-wg,.phone.reduce-motion ${S} .u3-lw>button{transition:filter .2s}
.phone.reduce-motion ${S} .u3-lift{transform:none!important;filter:brightness(1.25)}
@media (prefers-reduced-motion:reduce){
${S} .u3-jg i,${S} .u3-ring .pr,${S} .u3-ev b.cd,${S} .u3-menu{animation:none}
${S} .u3-sheet{transition:none;opacity:0}${S} .u3-hto.on .u3-sheet{opacity:1;transition:opacity .25s}
${S} .u3-wg,${S} .u3-lw>button{transition:filter .2s}${S} .u3-lift{transform:none!important;filter:brightness(1.25)}
}
`;
  document.head.appendChild(css);

  /* ---------------- drawing helpers ---------------- */
  const svgI = (d) => `<svg viewBox="0 0 24 24" aria-hidden="true">${d}</svg>`;
  const ICON = { x: '<path d="M6 6l12 12M18 6L6 18"/>', check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>', search: '<circle cx="11" cy="11" r="6.5"/><path d="M16 16l4.5 4.5"/>' };
  // the drawing's ring: r 25 in a 60 box, stroke 7, dasharray 157
  const ring = (v, txt, track) => {
    const off = (157 * (1 - Math.max(0, Math.min(1, v || 0)))).toFixed(1);
    return `<svg class="u3-ring" viewBox="0 0 60 60" aria-hidden="true"><g transform="rotate(-90 30 30)"><circle cx="30" cy="30" r="25" fill="none" stroke="${track || '#2c2c2e'}" stroke-width="7"/>${v > 0 ? `<circle class="pr" cx="30" cy="30" r="25" fill="none" stroke="#fff" stroke-width="7" stroke-linecap="round" stroke-dasharray="157" stroke-dashoffset="${off}"/>` : ''}</g>${txt ? `<text x="30" y="35" text-anchor="middle" fill="#fff" font-size="15" font-weight="700">${esc(txt)}</text>` : ''}</svg>`;
  };
  const pct = (v) => `${Math.round(v * 100)}%`;

  /* each widget is a <button>: tap = lift + size menu */
  const wBtn = (k, cls, label, inner, extra) => `<button class="u3-wg ${cls}" data-u3-w="${k}" aria-haspopup="menu" aria-label="${esc(label)}"${extra || ''}>${inner}</button>`;

  function cityW(size, empty, where) {
    const d = DATA.city;
    const lab = empty ? L('还没有开始', 'Not started') : d.name;
    const a11y = empty ? `${L('城市进度', 'City progress')}，${lab}` : `${L('城市进度', 'City progress')}，${d.name} ${pct(d.revealed)}`;
    if (size === 'm') {
      const left = empty ? `<small>${esc(L('城市进度', 'City progress'))}</small><b class="u3-st">${esc(lab)}</b>`
        : `<small>${esc(d.name)}</small><b>${d.stamps}</b><small>${esc(L('枚印章', 'stamps'))}</small>`;
      return wBtn('city', 'm', a11y, left + ring(empty ? 0 : d.revealed, empty ? '' : pct(d.revealed)));
    }
    return wBtn('city', where === 'sb' ? 'sb' : '', a11y, `<small>${esc(lab)}</small>${ring(empty ? 0 : d.revealed, empty ? '' : pct(d.revealed))}`);
  }
  function streakW(size, empty) {
    const d = DATA.streak;
    const a11y = empty ? `${L('连续探索', 'Streak')}，${L('还没有开始', 'Not started yet')}` : `${L('连续探索', 'Streak')} ${d.days} ${L('天', 'days')}`;
    const head = `<small>${esc(L('连续探索', 'Streak'))}</small>${empty ? `<b class="u3-st">${esc(L('还没有开始', 'Not yet'))}</b>` : `<div><b>${d.days}</b><span class="u3-u"> ${esc(L('天', 'days'))}</span></div>`}`;
    if (size === 'm') {
      const grid = `<div class="u3-grid" aria-hidden="true">${DATA.grid.map((g) => `<i class="${g && !empty ? 'on' : ''}"></i>`).join('')}</div>`;
      return wBtn('streak', 'm', a11y, head + grid);
    }
    return wBtn('streak', '', a11y, `${head}<div class="u3-wk7" aria-hidden="true">${d.week.map((x) => `<i class="${x && !empty ? '' : 'o'}"></i>`).join('')}</div>`);
  }
  function eventW(size, empty) {
    const d = DATA.event;
    if (empty) {
      return wBtn('event', `u3-ev${size === 'm' ? ' m' : ''}`, `${L('下一场活动', 'Next activity')}，${L('暂无即将开始的活动', 'No upcoming activity')}`,
        `<small>${esc(L('下一场活动', 'Next activity'))}</small><div class="em">${esc(L('暂无即将开始的活动', 'No upcoming activity'))}</div>`);
    }
    const when = L(d.when, 'Tonight 19:30');
    const inner = `<small>${esc(when)}</small><div class="tt">${esc(L(d.title, 'Bund Night Walk'))}</div><b class="cd" data-u3-cd>${countdown()}</b>`;
    return wBtn('event', `u3-ev${size === 'm' ? ' m' : ''}`, `${L('下一场活动', 'Next activity')}，${when} ${L(d.title, 'Bund Night Walk')}`, inner, size === 'm' ? ` style="--ph:url(${d.photo})"` : '');
  }

  function homeScreen(empty) {
    const W = { city: cityW, streak: streakW, event: eventW };
    const tiles = ['city', 'streak', 'event'].map((k) => W[k](V.size[k], empty)).join('');
    return `<div class="u3-ip" aria-label="${esc(L('主屏幕', 'Home Screen'))}"><div class="u3-hs">${tiles}</div><div class="u3-ap" aria-hidden="true">${'<i></i>'.repeat(8)}</div></div>`;
  }
  function lockScreen(empty) {
    const c = DATA.city; const st = DATA.streak; const n = DATA.next;
    const cityO = empty ? `<span class="o">${ring(0, '', 'rgba(255,255,255,.22)').replace('class="u3-ring"', '')}</span>` : `<span class="o">${pct(c.revealed)}</span>`;
    const stO = `<span class="o">${empty ? 0 : st.days} ${esc(L('天', 'd'))}</span>`;
    const rr = empty ? `<span class="rr">${esc(L('城市护照', 'City Passport'))}<small>${esc(L('打开集邮册', 'Open album'))}</small></span>`
      : `<span class="rr">${esc(L('下一站', 'Next stop'))} ${esc(L(n.stop, 'Old Dock'))}<small>${esc(L(n.left, '420 m to go'))}</small></span>`;
    return `<div class="u3-ip u3-lkip" aria-label="${esc(L('锁定屏幕', 'Lock Screen'))}"><div class="u3-lk"><div class="d">${esc(L(DATA.lockDate, 'Saturday, December 19'))}</div><div class="h">9:41</div></div>
      <div class="u3-lw">
        <button data-u3-lk aria-label="${esc(L('城市进度', 'City progress'))} ${empty ? esc(L('还没有开始', 'Not started yet')) : pct(c.revealed)}">${cityO}</button>
        <button data-u3-lk aria-label="${esc(L('连续探索', 'Streak'))} ${empty ? 0 : st.days} ${esc(L('天', 'days'))}">${stO}</button>
        <button data-u3-lk aria-label="${empty ? esc(L('城市护照', 'City Passport')) : esc(`${L('下一站', 'Next stop')} ${L(n.stop, 'Old Dock')}，${L(n.left, '420 m to go')}`)}">${rr}</button>
      </div></div>`;
  }
  function standby(empty) {
    return `<div class="u3-sby" aria-label="${esc(L('待机', 'StandBy'))}"><div class="u3-lk" aria-hidden="true"><div class="h">9:41</div></div>${cityW('s', empty, 'sb').replace('data-u3-w="city"', 'data-u3-w="city" data-u3-fixed')}</div>`;
  }

  function sheetHtml() {
    return `<div class="u3-hto" data-u3-hto role="dialog" aria-modal="true" aria-label="${esc(L('添加小组件', 'Add a widget'))}" aria-hidden="true">
      <div class="dm" data-u3-hclose></div>
      <div class="u3-sheet">
        <button class="gb" data-u3-grab aria-label="${esc(L('关闭', 'Close'))}"></button>
        <div class="u3-sh" data-u3-grabzone><button class="u3-c" data-u3-hclose aria-label="${esc(L('关闭', 'Close'))}">${svgI(ICON.x)}</button><b>${esc(L('添加小组件', 'Add a widget'))}</b><span></span></div>
        <div class="u3-shb">
          <div class="u3-hw"><div class="n">${esc(L('按住桌面空白处', 'Touch and hold an empty spot'))}<small>${esc(L('图标会开始抖动', 'The icons start to jiggle'))}</small></div><div class="il" aria-hidden="true"><div class="u3-jg">${'<i></i>'.repeat(6)}</div></div></div>
          <div class="u3-hw"><div class="n">${esc(L('点左上角「编辑」', 'Tap Edit, top left'))}<small>${esc(L('再点「添加小组件」', 'Then tap Add Widget'))}</small></div><div class="il" aria-hidden="true"><span class="u3-act">${esc(L('编辑', 'Edit'))}</span><span class="u3-addw">${esc(L('添加小组件', 'Add Widget'))}</span></div></div>
          <div class="u3-hw"><div class="n">${esc(L('搜索「城瘾」', 'Search for Chein'))}<small>${esc(L('选一个样子，点添加', 'Pick a style, then tap Add'))}</small></div><div class="il" aria-hidden="true"><div class="u3-in">${svgI(ICON.search)}${esc(L('城瘾', 'Chein'))}</div><div class="u3-mini"><small>${esc(L('上海', 'Shanghai'))}</small><b>17.4%</b></div></div></div>
        </div>
        <div class="u3-shf"><button class="u3-wbtn" data-u3-hclose>${esc(L('知道了', 'Got it'))}</button></div>
      </div></div>`;
  }

  const SCREENS = ['normal', 'lock', 'standby'];
  const SEG = [['主屏幕', 'Home Screen'], ['锁定屏幕', 'Lock Screen'], ['待机', 'StandBy']];

  Object.assign(def, {
    title: '小组件',
    states: ['normal', 'lock', 'standby', 'how-to', 'no-data', 'signed-out'],
    large: false,
    nav: { title: '' },
    render: ({ state }) => {
      const empty = state === 'no-data' || state === 'signed-out';
      const idx = Math.max(0, SCREENS.indexOf(state));
      V.screen = idx; V.menu = null;
      return `<div class="u3-wgp" data-u3-root data-start="${idx}">
        <h1 class="u3-h1">${esc(L('把城市放在桌面上', 'Put your city on your Home Screen'))}</h1>
        <div class="u3-seg" role="tablist" aria-label="${esc(L('预览位置', 'Preview'))}" data-u3-seg><span class="th" aria-hidden="true"></span>${SEG.map((t, i) => `<button role="tab" aria-selected="${i === idx}" class="${i === idx ? 'on' : ''}" data-i="${i}">${esc(L(t[0], t[1]))}</button>`).join('')}</div>
        <div class="u3-dev" data-u3-dev>
          <div data-pg="0">${homeScreen(empty)}</div>
          <div data-pg="1">${lockScreen(empty)}</div>
          <div data-pg="2">${standby(empty)}</div>
        </div>
        <div class="u3-dimw" data-u3-dim></div>
        <div class="u3-foot"><button class="u3-wbtn" data-u3-how>${esc(L('怎么添加', 'How to add'))}</button>${state === 'signed-out' ? `<button class="u3-tbtn" data-push="login">${esc(L('登录后显示你的进度', 'Sign in to see your progress'))}</button>` : ''}</div>
      </div>${sheetHtml()}`;
    },
    bind: (root, ctx) => {
      const R = root.querySelector('[data-u3-root]'); if (!R) return;
      const phone = document.getElementById('phone');
      const reduce = () => (phone && phone.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);
      const hap = (n) => { if (P.haptic) P.haptic(n); };
      // drawn back button sits in a glass circle (the drawing's .u3-c), not the bare chevron
      const back = root.querySelector(':scope > .nav [data-back]'); if (back) back.classList.remove('plain');

      const dev = R.querySelector('[data-u3-dev]');
      const seg = R.querySelector('[data-u3-seg]');
      const tabs = [...seg.querySelectorAll('button')];
      const thumb = seg.querySelector('.th');
      let cur = +R.dataset.start || 0;

      /* switch thumb follows the phone 1:1 */
      const follow = () => {
        const w = dev.clientWidth || 1; const p = Math.max(0, Math.min(2, dev.scrollLeft / w));
        thumb.style.transform = `translateX(${p * thumb.offsetWidth}px)`;
        const n = Math.round(p);
        tabs.forEach((b, i) => { b.classList.toggle('on', i === n); b.setAttribute('aria-selected', String(i === n)); });
        return n;
      };
      const settle = () => { const n = follow(); if (n !== cur && Math.abs(dev.scrollLeft - n * dev.clientWidth) < 2) { cur = n; V.screen = n; hap('selection'); } };
      let st;
      dev.addEventListener('scroll', () => { closeMenu(); follow(); clearTimeout(st); st = setTimeout(settle, 90); }, { passive: true });
      if ('onscrollend' in dev) dev.addEventListener('scrollend', settle);
      const go = (i, instant) => {
        i = Math.max(0, Math.min(2, i));
        if (instant || reduce()) {
          if (reduce() && !instant) { dev.style.transition = 'opacity .18s'; dev.style.opacity = '0'; setTimeout(() => { dev.scrollLeft = i * dev.clientWidth; follow(); dev.style.opacity = '1'; }, 180); }
          else { dev.scrollLeft = i * dev.clientWidth; follow(); }
        } else dev.scrollTo({ left: i * dev.clientWidth, behavior: 'smooth' });
      };
      tabs.forEach((b, i) => b.addEventListener('click', () => go(i)));
      seg.addEventListener('keydown', (e) => { if (e.key === 'ArrowRight' || e.key === 'ArrowLeft') { e.preventDefault(); const n = cur + (e.key === 'ArrowRight' ? 1 : -1); go(n); const t = tabs[Math.max(0, Math.min(2, n))]; if (t) t.focus(); } });
      requestAnimationFrame(() => { go(cur, true); thumb.style.transition = 'none'; });

      /* mouse drag = swipe (touch and trackpads scroll natively); snaps with a spring-like smooth scroll */
      let drag = null;
      dev.addEventListener('pointerdown', (e) => {
        if (e.pointerType !== 'mouse' || e.button !== 0) return;
        drag = { x: e.clientX, l: dev.scrollLeft, moved: false, t: performance.now(), id: e.pointerId };
      });
      dev.addEventListener('pointermove', (e) => {
        if (!drag) return; const dx = e.clientX - drag.x;
        if (!drag.moved && Math.abs(dx) > 6) { drag.moved = true; dev.classList.add('drag'); try { dev.setPointerCapture(drag.id); } catch (_) { /* ok */ } }
        if (drag.moved) dev.scrollLeft = drag.l - dx;
      });
      const endDrag = (e) => {
        if (!drag) return; const d = drag; drag = null;
        if (!d.moved) return;
        R.dataset.dragged = String(Date.now());
        dev.classList.remove('drag');
        const dx = (e.clientX || d.x) - d.x; const v = dx / Math.max(1, performance.now() - d.t);
        const w = dev.clientWidth; let n = Math.round(d.l / w);
        if (dx < -w * 0.18 || v < -0.4) n = Math.round(d.l / w) + 1; else if (dx > w * 0.18 || v > 0.4) n = Math.round(d.l / w) - 1;
        go(n);
      };
      dev.addEventListener('pointerup', endDrag);
      dev.addEventListener('pointercancel', () => { if (!drag) return; const d = drag; drag = null; dev.classList.remove('drag'); if (d.moved) go(Math.round(dev.scrollLeft / dev.clientWidth)); });
      dev.addEventListener('dragstart', (e) => e.preventDefault());

      /* tap a widget: it lifts, a small menu offers the sizes that exist */
      const dim = R.querySelector('[data-u3-dim]');
      let menuEl = null; let lifted = null;
      function closeMenu() {
        if (menuEl) { menuEl.remove(); menuEl = null; }
        if (lifted) { lifted.classList.remove('u3-lift'); lifted.setAttribute('aria-expanded', 'false'); lifted = null; }
        dim.classList.remove('on'); V.menu = null;
      }
      function openMenu(w) {
        const k = w.dataset.u3W; const fixed = w.hasAttribute('data-u3-fixed');
        closeMenu();
        lifted = w; w.classList.add('u3-lift'); w.setAttribute('aria-expanded', 'true'); dim.classList.add('on'); hap('light');
        if (fixed) { setTimeout(() => { if (lifted === w) closeMenu(); }, 650); return; } // StandBy shows the small size only
        const fams = FAM[k] || ['s'];
        const m = document.createElement('div'); m.className = 'u3-menu'; m.setAttribute('role', 'menu'); m.setAttribute('aria-label', L(NAME[k][0], NAME[k][1]));
        m.innerHTML = ['s', 'm', 'l'].filter((f) => fams.includes(f)).map((f) => `<button role="menuitemradio" aria-checked="${V.size[k] === f}" data-f="${f}">${esc(L(SIZE[f][0], SIZE[f][1]))}${V.size[k] === f ? svgI(ICON.check) : ''}</button>`).join('');
        R.appendChild(m); menuEl = m; V.menu = k;
        const rr = R.getBoundingClientRect(); const wr = w.getBoundingClientRect(); const zf = (R.offsetWidth ? rr.width / R.offsetWidth : 1) || 1;
        const mw = m.offsetWidth; const mh = m.offsetHeight;
        let left = (wr.left - rr.left) / zf + (wr.width / zf - mw) / 2; left = Math.max(12, Math.min(R.clientWidth - mw - 12, left));
        let top = (wr.bottom - rr.top) / zf + R.scrollTop + 10;
        if (top + mh > R.scrollTop + R.clientHeight - 12) top = (wr.top - rr.top) / zf + R.scrollTop - mh - 10;
        m.style.left = left + 'px'; m.style.top = top + 'px';
        m.style.setProperty('--ox', ((wr.left - rr.left) / zf + wr.width / zf / 2 - left) + 'px');
        const first = m.querySelector('[aria-checked="true"]') || m.querySelector('button'); if (first) first.focus({ preventScroll: true });
        m.addEventListener('click', (e) => {
          const b = e.target.closest('button[data-f]'); if (!b) return;
          const f = b.dataset.f; const changed = V.size[k] !== f; V.size[k] = f; closeMenu();
          if (!changed) return;
          hap('selection');
          const hs = R.querySelector('.u3-hs'); const empty = ctx.state === 'no-data' || ctx.state === 'signed-out';
          const swap = () => { const W = { city: cityW, streak: streakW, event: eventW }; hs.innerHTML = ['city', 'streak', 'event'].map((x) => W[x](V.size[x], empty)).join(''); const nw = hs.querySelector(`[data-u3-w="${k}"]`); if (nw) nw.focus({ preventScroll: true }); };
          if (reduce()) { hs.style.transition = 'opacity .15s'; hs.style.opacity = '0'; setTimeout(() => { swap(); hs.style.opacity = '1'; }, 150); return; }
          // FLIP so the other widgets glide to their new places
          const before = new Map([...hs.children].map((c) => [c.dataset.u3W, c.getBoundingClientRect()]));
          swap();
          [...hs.children].forEach((c) => { const b0 = before.get(c.dataset.u3W); if (!b0 || !c.animate) return; const b1 = c.getBoundingClientRect(); c.animate([{ transform: `translate(${b0.left - b1.left}px,${b0.top - b1.top}px)`, opacity: c.dataset.u3W === k ? 0.4 : 1 }, { transform: 'none', opacity: 1 }], { duration: 480, easing: 'cubic-bezier(.32,1.2,.52,1)' }); });
        });
        m.addEventListener('keydown', (e) => {
          const bs = [...m.querySelectorAll('button')]; const i = bs.indexOf(document.activeElement);
          if (e.key === 'Escape') { e.preventDefault(); const back2 = w; closeMenu(); back2.focus(); }
          else if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); const n = bs[(i + (e.key === 'ArrowDown' ? 1 : bs.length - 1)) % bs.length]; if (n) n.focus(); }
        });
      }
      R.addEventListener('click', (e) => {
        if (Date.now() - (+R.dataset.dragged || 0) < 250) { e.stopPropagation(); return; }
        const w = e.target.closest('[data-u3-w]');
        if (w) { e.stopPropagation(); if (lifted === w) closeMenu(); else openMenu(w); return; }
        const lk = e.target.closest('[data-u3-lk]');
        if (lk) { // lock-screen accessories come in one size: lift as feedback only
          closeMenu(); hap('light'); lk.classList.add('u3-lift'); setTimeout(() => lk.classList.remove('u3-lift'), 420); return;
        }
        if (e.target.closest('[data-u3-dim]')) closeMenu();
      });

      /* live countdown (WidgetKit draws it with Text(timerInterval:)) */
      const tick = setInterval(() => {
        if (!root.isConnected) { clearInterval(tick); return; }
        const t = countdown(); root.querySelectorAll('[data-u3-cd]').forEach((x) => { if (x.textContent !== t) x.textContent = t; });
      }, 1000);

      /* 怎么添加 sheet */
      const hto = root.querySelector('[data-u3-hto]'); const sheet = hto.querySelector('.u3-sheet');
      const howBtn = R.querySelector('[data-u3-how]');
      const openHow = (instant) => {
        closeMenu();
        if (instant) { sheet.style.transition = 'none'; requestAnimationFrame(() => requestAnimationFrame(() => { sheet.style.transition = ''; })); }
        hto.classList.add('on'); hto.setAttribute('aria-hidden', 'false'); R.setAttribute('aria-hidden', 'true');
        if (!instant) setTimeout(() => { const x = hto.querySelector('.u3-sh [data-u3-hclose]'); if (x) x.focus({ preventScroll: true }); }, 320);
      };
      const closeHow = () => {
        if (!hto.classList.contains('on')) return;
        sheet.style.transform = ''; hto.classList.remove('on', 'drag'); hto.setAttribute('aria-hidden', 'true'); R.removeAttribute('aria-hidden');
        if (ctx.state === 'how-to') history.replaceState(null, '', location.hash.replace(/([?&])state=how-to&?/, '$1').replace(/[?&]$/, ''));
        if (howBtn) howBtn.focus({ preventScroll: true });
      };
      howBtn.addEventListener('click', () => openHow(false));
      hto.addEventListener('click', (e) => { if (e.target.closest('[data-u3-hclose]')) closeHow(); });
      root.addEventListener('keydown', (e) => {
        if (e.key !== 'Escape') return;
        if (hto.classList.contains('on')) { e.preventDefault(); closeHow(); } else if (menuEl) { e.preventDefault(); const w = lifted; closeMenu(); if (w) w.focus(); }
      });
      // focus stays inside the sheet while it is open
      hto.addEventListener('keydown', (e) => {
        if (e.key !== 'Tab') return; const f = [...hto.querySelectorAll('button')].filter((b) => b.offsetParent); if (!f.length) return;
        const i = f.indexOf(document.activeElement);
        if (e.shiftKey && i <= 0) { e.preventDefault(); f[f.length - 1].focus(); } else if (!e.shiftKey && i === f.length - 1) { e.preventDefault(); f[0].focus(); }
      });
      // drag the grabber / header down to dismiss
      let sd = null;
      hto.querySelectorAll('[data-u3-grab],[data-u3-grabzone]').forEach((g) => {
        g.addEventListener('pointerdown', (e) => { if (e.target.closest('[data-u3-hclose]')) return; sd = { y: e.clientY, t: performance.now(), dy: 0 }; try { g.setPointerCapture(e.pointerId); } catch (_) { /* ok */ } hto.classList.add('drag'); });
        g.addEventListener('pointermove', (e) => { if (!sd) return; sd.dy = Math.max(0, e.clientY - sd.y); sheet.style.transform = `translateY(${sd.dy}px)`; });
        const up = () => {
          if (!sd) return; const d = sd; sd = null; hto.classList.remove('drag');
          const v = d.dy / Math.max(1, performance.now() - d.t);
          if (d.dy > 120 || v > 0.6) { hap('light'); closeHow(); } else if (d.dy < 4 && g.matches('[data-u3-grab]')) { closeHow(); } else sheet.style.transform = '';
        };
        g.addEventListener('pointerup', up); g.addEventListener('pointercancel', up);
      });
      if (ctx.state === 'how-to') openHow(true);
    },
  });
})(window.Proto);
