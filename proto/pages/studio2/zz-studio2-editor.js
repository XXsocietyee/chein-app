/* studio2-editor · 故事编辑器 (ui2-1222). (The old screens.js version is gone.)
   Spec: handoff/ui2-1222/studio2-phones.html section #ed, phones 1 write · 2 slash menu · 3 format panel · 4 story flow.
   The author writes a chapter like a note. Place chips, puzzle, choice, dialogue, clue card and image are lines or
   blocks inside the text and are edited in place. A place chip only points the way on the map; the phone's position
   opens nothing. 现场问题 is answered with something read on the spot, or from the material for those who cannot go.
   两人谜题 gives each of two players half of the clues. 记得选择 answers to an earlier fork. Ground and buttons follow 发布主题: white paper, round white buttons,
   black primary. States: normal (keyboard down), writing, insert, format, site, duo, echo, flow, empty, loading, error. */
(function (P) {
  'use strict';
  const ID = 'studio2-editor';
  const esc = P.esc;

  /* ---------------- icons (from the spec's symbol sheet) ---------------- */
  const PATHS = {
    back: '<path d="M15 5l-7 7 7 7"/>',
    x: '<path d="M6 6l12 12M18 6L6 18"/>',
    check: '<path d="M5 12.5l4.5 4.5L19 7"/>',
    undo: '<path d="M9 6L4.5 10.5 9 15M5 10.5h9a5 5 0 010 10h-3"/>',
    play: '<path d="M8 5.5v13l10.5-6.5z"/>',
    plus: '<path d="M12 5v14M5 12h14"/>',
    pin: '<path d="M12 21s-6.5-5.7-6.5-11a6.5 6.5 0 0113 0c0 5.3-6.5 11-6.5 11z"/><circle cx="12" cy="10" r="2.3"/>',
    quiz: '<circle cx="12" cy="12" r="9"/><path d="M9.5 9.7a2.5 2.5 0 015 0c0 2-2.5 2-2.5 4M12 17h.01"/>',
    fork: '<path d="M12 21v-7M12 14c0-4-6-3-6-8V4M12 14c0-4 6-3 6-8V4M3.5 6.5L6 4l2.5 2.5M15.5 6.5L18 4l2.5 2.5"/>',
    chat: '<path d="M5 5h14a1.5 1.5 0 011.5 1.5v8A1.5 1.5 0 0119 16h-8l-4.5 4v-4H5a1.5 1.5 0 01-1.5-1.5v-8A1.5 1.5 0 015 5z"/>',
    clue: '<path d="M6 3.5h9l3.5 3.5V20.5H6z"/><path d="M9 11h6M9 15h4"/>',
    img: '<rect x="3.5" y="5" width="17" height="14" rx="3"/><path d="M4 16l4.5-4.5 5 5M13 14l2.5-2.5 4.5 4.5"/>',
    site: '<path d="M4 9V6.5A2.5 2.5 0 016.5 4H9M15 4h2.5A2.5 2.5 0 0120 6.5V9M20 15v2.5a2.5 2.5 0 01-2.5 2.5H15M9 20H6.5A2.5 2.5 0 014 17.5V15"/><path d="M12 16.5s-3.2-2.8-3.2-5.3a3.2 3.2 0 016.4 0c0 2.5-3.2 5.3-3.2 5.3z"/>',
    duo: '<circle cx="8" cy="8.5" r="3"/><circle cx="16.5" cy="9.5" r="2.5"/><path d="M2.5 19c.4-3.2 2.6-5 5.5-5s5.1 1.8 5.5 5M15.5 14.6c2.9-.3 5.2 1.3 5.9 4.4"/>',
    echo: '<path d="M4 12a8 8 0 108-8 8.3 8.3 0 00-5.7 2.4L4 8.7"/><path d="M4 4v4.7h4.7M12 8v4.3l3 1.7"/>',
    more: '<rect x="4" y="4" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="2"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="2"/><path d="M16.75 13.5v6.5M13.5 16.75H20"/>',
    kb: '<rect x="3" y="4.5" width="18" height="11" rx="2.5"/><path d="M7 8.5h.01M10.3 8.5h.01M13.7 8.5h.01M17 8.5h.01M8.5 12h7M9.5 19l2.5 2.2 2.5-2.2"/>',
    grip: '<path d="M5 9h14M5 15h14"/>',
    ul: '<path d="M9 6h11M9 12h11M9 18h11M4.5 6h.01M4.5 12h.01M4.5 18h.01"/>',
    in: '<path d="M4 5h16M11 10h9M11 14h9M4 19h16M4 9.5l3 2.5-3 2.5"/>',
    hr: '<path d="M4 12h16"/>',
    warn: '<path d="M12 4l9 16H3z"/><path d="M12 10v4M12 17h.01"/>',
  };
  const ic = (n) => `<svg class="i" viewBox="0 0 24 24" aria-hidden="true">${PATHS[n] || ''}</svg>`;

  /* ---------------- styles (every rule under .studio2-editor) ---------------- */
  const CSS = `
.phone:has(.studio2-editor-scr:not(.under):not(.leave)) .status{color:#111}
.phone:has(.studio2-editor-scr:not(.under):not(.leave)) .status svg{filter:invert(1) brightness(.1)}
.studio2-editor-scr{background:#fff!important;overflow:hidden!important}
.studio2-editor{position:absolute;inset:0;background:#fff;color:#1c1c1c;font:15px/1.5 -apple-system,BlinkMacSystemFont,"PingFang SC","Helvetica Neue",sans-serif;-webkit-font-smoothing:antialiased;overflow:hidden}
.studio2-editor svg.i{width:20px;height:20px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.studio2-editor button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.studio2-editor button:active{transform:scale(.96)}
.studio2-editor button:focus-visible,.studio2-editor [role=button]:focus-visible{outline:2px solid #000;outline-offset:2px}
.studio2-editor .rb{width:38px;height:38px;border-radius:50%;background:#fff;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07);border:0;padding:0;cursor:pointer;flex:0 0 auto}
.studio2-editor .rb.k{background:#000;color:#fff}
.studio2-editor .rb svg.i{width:19px;height:19px}
.studio2-editor .rb[aria-disabled=true]{color:#c2c2c2}
.studio2-editor .pair{display:flex;height:38px;border-radius:19px;background:#fff;box-shadow:0 1px 2px rgba(0,0,0,.05),0 6px 18px rgba(0,0,0,.07)}
.studio2-editor .pair button{width:40px;height:38px;border:0;background:none;color:#111;display:flex;align-items:center;justify-content:center;cursor:pointer}
.studio2-editor .top{position:absolute;left:0;right:0;top:0;z-index:7;padding:54px 14px 14px;display:flex;align-items:center;gap:8px;background:linear-gradient(180deg,#fff 66%,rgba(255,255,255,0))}
.studio2-editor .top .sp{flex:1}
/* paper */
.studio2-editor .paper{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none;padding:108px 20px 330px}
.studio2-editor .paper::-webkit-scrollbar{display:none}
.studio2-editor.se-down .paper{padding-bottom:120px}
.studio2-editor.se-fmt .paper{padding-bottom:300px}
.studio2-editor ::selection{background:#d9d9d9;color:inherit}
.studio2-editor h3.tt{font-size:29px;line-height:1.2;font-weight:800;letter-spacing:-.015em;color:#000;margin:0 0 4px;padding:0;outline:none;caret-color:#000}
.studio2-editor .ph0:empty:before{content:attr(data-ph);color:#b3b3b3;pointer-events:none}
.studio2-editor .meta{font-size:12px;color:#8a8a8a;margin-bottom:12px;user-select:none;-webkit-user-select:none;font-variant-numeric:tabular-nums}
.studio2-editor .doc{outline:none;caret-color:#000;font-size:16.5px;line-height:1.72;color:#1c1c1c;min-height:200px}
.studio2-editor .doc p{margin:0 0 11px;min-height:1.72em}
.studio2-editor .doc.blank>p:first-child:before{content:"开始写";color:#b3b3b3;float:left;pointer-events:none;height:0}
.studio2-editor .doc p.h1{font-size:27px;font-weight:800;line-height:1.3;color:#000}
.studio2-editor .doc p.h2{font-size:20px;font-weight:700;line-height:1.35;color:#000}
.studio2-editor .doc p.say{color:#6b6b6b;padding-left:13px;box-shadow:inset 2px 0 0 #111}
.studio2-editor .doc p.let{font-family:"Songti SC","STSong",serif;font-size:17px;background:#f6f6f4;border-radius:12px;padding:10px 14px}
.studio2-editor .doc p.li{position:relative;padding-left:18px}
.studio2-editor .doc p.li:after{content:"";position:absolute;left:4px;top:.78em;width:5px;height:5px;border-radius:50%;background:currentColor}
.studio2-editor .doc p.ind{margin-left:22px}
.studio2-editor .pl{display:inline-flex;align-items:center;gap:4px;background:#111;color:#fff;border-radius:99px;padding:1px 10px 1px 7px;font-size:13.5px;font-weight:600;line-height:1.7;vertical-align:1px;user-select:none;-webkit-user-select:none;white-space:nowrap;cursor:pointer;font-family:-apple-system,"PingFang SC",sans-serif}
.studio2-editor .pl svg.i{width:13px;height:13px;stroke-width:2.1}
.studio2-editor .pl.unset{background:#fff;color:#111;box-shadow:inset 0 0 0 1.5px #111}
/* blocks */
.studio2-editor .bk{background:#f3f4f4;border-radius:18px;padding:12px 14px;margin:4px 0 14px;font-size:15px;line-height:1.55;position:relative;font-family:-apple-system,"PingFang SC",sans-serif}
.studio2-editor .bk.new,.studio2-editor .chat.new,.studio2-editor .imb.new{animation:studio2-editor-in .42s cubic-bezier(.2,.9,.25,1.08) both}
@keyframes studio2-editor-in{from{transform:scale(.94) translateY(8px);opacity:0}}
.studio2-editor .bk .k{display:flex;align-items:center;gap:6px;font-size:12px;font-weight:600;color:#111;user-select:none;-webkit-user-select:none}
.studio2-editor .bk .k svg.i{width:15px;height:15px}
.studio2-editor .bk .k button{margin-left:auto;border:0;background:none;padding:4px 0 4px 10px;font-size:12px;color:#8a8a8a;cursor:pointer}
.studio2-editor [contenteditable=true]{outline:none}
.studio2-editor .bk [contenteditable=true]{min-width:20px}
.studio2-editor .bk .q{font-weight:600;font-size:16px;margin-top:5px;color:#000}
.studio2-editor .bk .bd{margin-top:4px;color:#333;font-size:14.5px}
.studio2-editor .bk .ln{display:flex;gap:10px;margin-top:7px;font-size:14px;color:#333;align-items:baseline}
.studio2-editor .bk .ln b{flex:0 0 40px;white-space:nowrap;font-weight:400;color:#8a8a8a;font-size:12.5px;user-select:none;-webkit-user-select:none}
.studio2-editor .bk .ln>span{flex:1}
.studio2-editor .bk .ln>span.ans{flex:0 1 auto;border-radius:6px;padding:0 8px;margin-left:-8px;transition:background .2s,color .2s;cursor:pointer}
.studio2-editor .bk .ans:not(:focus):not(:empty){background:#111;color:#111}
.studio2-editor .bk .ans:focus{background:#fff}
.studio2-editor .br{display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:9px}
.studio2-editor .br>div{background:#fff;border-radius:12px;padding:9px 11px;font-size:14px;font-weight:600}
.studio2-editor .br button{display:block;border:0;background:none;padding:2px 0 0;font-weight:400;color:#8a8a8a;font-size:11.5px;cursor:pointer;text-align:left}
.studio2-editor .bk .k button.at{display:inline-flex;align-items:center;gap:4px;color:#111;font-weight:600}
.studio2-editor .bk .k button.at svg.i{width:12px;height:12px;stroke-width:2.1}
.studio2-editor .bk .k button.at.unset{text-decoration:underline;text-underline-offset:3px}
.studio2-editor .bk .ln>.ph0{min-height:1.55em}
.studio2-editor .bk[data-k=quiz] .ln.ox{display:none}
.studio2-editor .bk[data-k=quiz][data-kind="选项"] .ln.ox{display:flex}
.studio2-editor .br small{display:block;font-weight:400;color:#8a8a8a;font-size:11.5px;user-select:none;-webkit-user-select:none}
.studio2-editor .br .half{display:block;font-weight:400;font-size:14.5px;line-height:1.5;color:#1c1c1c;margin-top:2px;min-height:3em}
.studio2-editor .bk .mt{display:block;width:100%;border:0;background:none;padding:10px 0 0;margin:0;font-size:12px;color:#8a8a8a;text-align:left;cursor:pointer}
.studio2-editor .bk .gm{color:#6b6b6b;font-size:14px;margin-top:2px}
.studio2-editor .imb{margin:4px 0 14px;font-family:-apple-system,"PingFang SC",sans-serif}
.studio2-editor .imb .im{display:block;width:100%;height:150px;border-radius:18px;background:#eee center/cover;border:0;padding:0;cursor:pointer}
.studio2-editor .imb .icap{font-size:12.5px;color:#8a8a8a;margin-top:6px;text-align:center}
.studio2-editor .chat{display:flex;gap:9px;align-items:flex-end;margin:4px 0 14px;font-family:-apple-system,"PingFang SC",sans-serif}
.studio2-editor .chat>button{width:30px;height:30px;border-radius:50%;background:#111;color:#fff;border:0;padding:0;font-size:13px;font-weight:600;display:flex;align-items:center;justify-content:center;flex:0 0 auto;cursor:pointer}
.studio2-editor .chat>span{background:#f3f4f4;border-radius:18px 18px 18px 5px;padding:8px 13px;font-size:15px;line-height:1.5;min-width:60px}
.studio2-editor .hr{height:1px;background:#dcdcdc;margin:14px 0 18px}
/* keyboard + floating bar */
.studio2-editor .kbd{position:absolute;left:0;right:0;bottom:0;height:246px;background:#d6d9de;border-radius:26px 26px 0 0;z-index:8;padding:11px 5px 0;user-select:none;-webkit-user-select:none;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
.studio2-editor .kbd .rw{display:flex;gap:5px;justify-content:center;margin-bottom:9px}
.studio2-editor .kbd .rw button{flex:0 1 34px;height:40px;border-radius:7px;background:#fff;border:0;padding:0;font-size:19px;color:#111;display:flex;align-items:center;justify-content:center;box-shadow:0 1px 0 rgba(0,0,0,.16);transition:background .1s;cursor:pointer}
.studio2-editor .kbd .rw button.g{background:#c1c5cc;font-size:13px;flex:0 0 44px}
.studio2-editor .kbd .rw button.spc{flex:1 1 auto;font-size:14px}
.studio2-editor .kbd .rw button.hit,.studio2-editor .kbd .rw button.on{background:#111;color:#fff}
.studio2-editor .kbd .rw button:active{transform:none}
.studio2-editor .gb{position:absolute;left:10px;right:10px;bottom:254px;height:46px;border-radius:23px;z-index:9;background:rgba(255,255,255,.86);backdrop-filter:blur(22px) saturate(1.4);-webkit-backdrop-filter:blur(22px) saturate(1.4);box-shadow:0 0 0 .5px rgba(0,0,0,.08),0 8px 26px rgba(0,0,0,.13);display:flex;align-items:center;justify-content:space-around;padding:0 6px;transition:bottom .42s cubic-bezier(.2,.9,.25,1),opacity .2s}
.studio2-editor .gb button{border:0;background:none;color:#111;height:36px;min-width:44px;border-radius:18px;display:flex;align-items:center;justify-content:center;font-size:17px;font-weight:600;cursor:pointer}
.studio2-editor .gb button.on{background:#111;color:#fff}
.studio2-editor.se-down .kbd{transform:translateY(105%)}
.studio2-editor.se-down .gb{bottom:26px}
.studio2-editor.se-fmt .kbd{transform:translateY(105%)}
.studio2-editor.se-fmt .gb{opacity:0;pointer-events:none}
/* slash menu */
.studio2-editor .sl{position:absolute;left:16px;width:236px;z-index:12;background:rgba(255,255,255,.9);backdrop-filter:blur(26px) saturate(1.5);-webkit-backdrop-filter:blur(26px) saturate(1.5);border-radius:22px;box-shadow:0 0 0 .5px rgba(0,0,0,.09),0 18px 50px rgba(0,0,0,.2);padding:6px;transform-origin:14% 100%;animation:studio2-editor-sl .26s cubic-bezier(.2,.9,.25,1.1)}
@keyframes studio2-editor-sl{from{transform:scale(.86);opacity:0}}
.studio2-editor .sl .lst{max-height:218px;overflow-y:auto;scrollbar-width:none}
.studio2-editor .sl .lst::-webkit-scrollbar{display:none}
.studio2-editor .sl button{display:flex;width:100%;align-items:center;gap:12px;border:0;background:none;color:#111;border-radius:16px;height:44px;padding:0 12px;font-size:15.5px;text-align:left;cursor:pointer}
.studio2-editor .sl button svg.i{width:19px;height:19px}
.studio2-editor .sl button em{margin-left:auto;font-style:normal;font-size:12px;color:#8a8a8a}
.studio2-editor .sl button.on{background:rgba(0,0,0,.07)}
.studio2-editor .sl .no{padding:12px;color:#8a8a8a;font-size:14px}
/* format panel (replaces the keyboard) */
.studio2-editor .fs{position:absolute;left:8px;right:8px;bottom:8px;border-radius:32px 32px 36px 36px;background:rgba(255,255,255,.93);backdrop-filter:blur(26px);-webkit-backdrop-filter:blur(26px);box-shadow:0 0 0 .5px rgba(0,0,0,.08),0 -10px 44px rgba(0,0,0,.14);z-index:9;padding:14px 14px 22px;transform:translateY(115%);transition:transform .42s cubic-bezier(.2,.9,.25,1);visibility:hidden}
.studio2-editor.se-fmt .fs{transform:none;visibility:visible}
.studio2-editor .fs .fhd{display:flex;align-items:center;justify-content:space-between;font-size:17px;font-weight:700;margin-bottom:12px}
.studio2-editor .fs .fhd .rb{box-shadow:none;background:#efefef;width:34px;height:34px}
.studio2-editor .fs .st{display:flex;justify-content:space-between;margin:0 -6px 12px}
.studio2-editor .fs .st button{border:0;background:none;color:#111;border-radius:20px;height:40px;padding:0 10px;white-space:nowrap;font-size:15.5px;cursor:pointer}
.studio2-editor .fs .st button:nth-child(1){font-weight:800;font-size:19px}
.studio2-editor .fs .st button:nth-child(2){font-weight:700;font-size:17px}
.studio2-editor .fs .st button:nth-child(5){font-family:"Songti SC","STSong",serif}
.studio2-editor .fs .st button.on,.studio2-editor .fs .sg button.on{background:#111;color:#fff}
.studio2-editor .fs .rr{display:flex;gap:8px;margin-bottom:8px}
.studio2-editor .fs .sg{flex:1;display:flex;background:#eeeeec;border-radius:20px;overflow:hidden}
.studio2-editor .fs .sg button{flex:1;height:40px;border:0;background:none;color:#111;display:flex;align-items:center;justify-content:center;font-size:17px;cursor:pointer;border-radius:0}
/* loading + error */
.studio2-editor .skl{padding:108px 20px 0}
.studio2-editor .skl i{display:block;height:16px;border-radius:8px;margin:0 0 14px;background:linear-gradient(90deg,#efefef 0,#f7f7f7 40%,#efefef 80%) 0 0/300% 100%;animation:studio2-editor-sh 1.3s linear infinite}
.studio2-editor .skl i.t{height:30px;width:48%;margin-bottom:12px}
.studio2-editor .skl i.m{height:11px;width:36%;margin-bottom:22px}
.studio2-editor .skl i.b{height:110px;border-radius:18px}
@keyframes studio2-editor-sh{to{background-position:-300% 0}}
.studio2-editor .er{position:absolute;left:0;right:0;top:250px;text-align:center;padding:0 36px}
.studio2-editor .er .ib{width:56px;height:56px;border-radius:50%;background:#f3f4f4;display:flex;align-items:center;justify-content:center;margin:0 auto 14px}
.studio2-editor .er .ib svg.i{width:26px;height:26px}
.studio2-editor .er b{display:block;font-size:19px;font-weight:700;color:#000}
.studio2-editor .er p{color:#8a8a8a;font-size:14px;margin-top:4px}
.studio2-editor .kb2{height:48px;border-radius:24px;background:#000;color:#fff;font-weight:600;font-size:16px;border:0;padding:0 28px;margin-top:20px;cursor:pointer}
/* story flow */
.studio2-editor.se-flw{background:#f3f4f4;overflow-y:auto;scrollbar-width:none}
.studio2-editor.se-flw::-webkit-scrollbar{display:none}
.studio2-editor.se-flw .in{padding:54px 14px 60px}
.studio2-editor.se-flw .hd1{display:flex;align-items:center;justify-content:space-between;padding:4px 0 0}
.studio2-editor.se-flw h3{margin:0;font-size:32px;font-weight:800;letter-spacing:-.015em;padding:14px 4px 0;color:#000}
.studio2-editor.se-flw .sum{color:#8a8a8a;font-size:13px;padding:2px 4px 14px;font-variant-numeric:tabular-nums}
.studio2-editor.se-flw .fcard{background:#fff;border-radius:22px;position:relative;padding:4px 0}
.studio2-editor.se-flw .ch{position:relative;transition:transform .28s cubic-bezier(.2,.8,.2,1)}
.studio2-editor.se-flw .n{display:grid;grid-template-columns:54px 1fr 44px;align-items:center;min-height:66px;position:relative;cursor:pointer}
.studio2-editor.se-flw .n .d{width:26px;height:26px;border-radius:50%;background:#111;color:#fff;font-size:12.5px;font-weight:700;display:flex;align-items:center;justify-content:center;margin-left:14px;position:relative;z-index:2;font-variant-numeric:tabular-nums}
.studio2-editor.se-flw .n .d.o{background:#fff;color:#8a8a8a;box-shadow:inset 0 0 0 1.5px #c6c6c6}
.studio2-editor.se-flw .ch:not(:last-child) .n:after{content:"";position:absolute;left:26px;top:calc(50% + 17px);height:calc(100% - 34px);width:2px;background:repeating-linear-gradient(180deg,#bdbdbd 0 3px,transparent 3px 7px);border-radius:1px}
.studio2-editor.se-flw .n b{display:block;font-size:16px;font-weight:600;line-height:1.3;color:#111}
.studio2-editor.se-flw .n small{color:#8a8a8a;font-size:12.5px;display:flex;align-items:center;gap:4px;margin-top:1px}
.studio2-editor.se-flw .n small svg.i{width:12px;height:12px}
.studio2-editor.se-flw .n .g{color:#bbb;cursor:grab;touch-action:none;border:0;background:none;width:44px;height:44px;display:flex;align-items:center;justify-content:center;padding:0}
.studio2-editor.se-flw .fork{margin:0 12px 2px 54px;display:grid;grid-template-columns:1fr 1fr;gap:8px;position:relative;padding:0 0 12px}
.studio2-editor.se-flw .fork div{background:#f3f4f4;border-radius:14px;padding:9px 11px;font-size:13.5px;font-weight:600;line-height:1.35;color:#111}
.studio2-editor.se-flw .fork small{display:block;color:#8a8a8a;font-weight:400;font-size:11.5px;margin-top:2px}
.studio2-editor.se-flw .fork:before{content:"";position:absolute;left:-28px;top:-16px;bottom:-16px;width:2px;background:repeating-linear-gradient(180deg,#bdbdbd 0 3px,transparent 3px 7px)}
.studio2-editor.se-flw .ch.drag{background:#fff;box-shadow:0 14px 40px rgba(0,0,0,.18);border-radius:18px;z-index:5;transition:none}
.studio2-editor.se-flw .ch.drag .n:after,.studio2-editor.se-flw .ch.drag .fork:before,.studio2-editor.se-flw .ch:last-child .fork:before{display:none}
.studio2-editor.se-flw .fork div.mt{grid-column:1/-1;background:none;border-radius:0;font-weight:400;color:#8a8a8a;font-size:11.5px;padding:0 2px}
.studio2-editor.se-flw h4{margin:26px 4px 10px;font-size:19px;font-weight:700;color:#000}
.studio2-editor.se-flw .sty{display:grid;grid-template-columns:repeat(4,1fr);gap:9px}
.studio2-editor.se-flw .sty button{border:0;background:none;padding:0;color:#111;font-size:13px;cursor:pointer;text-align:center}
.studio2-editor.se-flw .sty i{display:block;height:92px;border-radius:18px;margin-bottom:7px;overflow:hidden;font-style:normal;position:relative;box-shadow:0 0 0 0 #000;transition:box-shadow .2s}
.studio2-editor.se-flw .sty i svg{width:100%;height:100%;display:block}
.studio2-editor.se-flw .sty button[aria-checked=true] i{box-shadow:0 0 0 2.5px #f3f4f4,0 0 0 5px #000}
.studio2-editor.se-flw .sty button[aria-checked=true]{font-weight:700}
.studio2-editor.se-flw .add{display:flex;align-items:center;gap:10px;width:100%;height:54px;padding:0 14px;margin-top:10px;background:#fff;border-radius:18px;font-size:15.5px;font-weight:600;border:0;color:#111;cursor:pointer;text-align:left}
@media (prefers-reduced-motion:reduce){.studio2-editor .bk.new,.studio2-editor .chat.new,.studio2-editor .imb.new,.studio2-editor .sl,.studio2-editor .skl i{animation:none}.studio2-editor .kbd,.studio2-editor .gb,.studio2-editor .fs,.studio2-editor.se-flw .ch{transition:none}}
.reduce-motion .studio2-editor .bk.new,.reduce-motion .studio2-editor .chat.new,.reduce-motion .studio2-editor .imb.new,.reduce-motion .studio2-editor .sl,.reduce-motion .studio2-editor .skl i{animation:none!important}
.reduce-motion .studio2-editor .kbd,.reduce-motion .studio2-editor .gb,.reduce-motion .studio2-editor .fs,.reduce-motion .studio2-editor.se-flw .ch{transition:none!important}
`;
  if (!document.getElementById('studio2-editor-css')) {
    const st = document.createElement('style'); st.id = 'studio2-editor-css'; st.textContent = CSS; document.head.appendChild(st);
  }

  /* ---------------- blocks ---------------- */
  const CAST = ['周', '老', '你'];
  const PHOTOS = ['assets/shanghai-slice.jpg', 'assets/fe-night.jpg', 'assets/flavor-tour.jpg', 'assets/city-camera.jpg'];
  const KINDS = ['文字作答', '选项', '拍照', '扫码'];
  const chip = (name, unset) => `<span class="pl${unset ? ' unset' : ''}" contenteditable="false" data-place="${esc(name)}" role="button" aria-label="地点：${esc(name)}">${ic('pin')}${esc(name)}</span>`;
  const field = (cls, ph, text, label) => `<span class="${cls} ph0" contenteditable="true" spellcheck="false" data-ph="${ph}" aria-label="${label || ph}">${text ? esc(text) : ''}</span>`;
  const B = {
    quiz: (o) => { o = o || {}; return `<div class="bk" contenteditable="false" data-k="quiz" data-kind="${o.kind || KINDS[0]}"><div class="k">${ic('quiz')}谜题<button data-se="kind" aria-label="作答方式：${o.kind || KINDS[0]}">${o.kind || KINDS[0]}</button></div><div class="q ph0" contenteditable="true" spellcheck="false" data-ph="写下问题" aria-label="问题">${o.q ? esc(o.q) : ''}</div><div class="ln"><b>答案</b>${field('ans', '可以写几种说法', o.a, '答案')}</div><div class="ln ox"><b>其他</b>${field('oth', '错的选项，用顿号隔开', o.o, '其他选项')}</div><div class="ln"><b>提示</b>${field('hint', '写一条提示', o.h, '提示')}</div></div>`; },
    site: (o) => { o = o || {}; return `<div class="bk" contenteditable="false" data-k="site" data-place="${esc(o.place || '')}"><div class="k">${ic('site')}现场问题<button class="at" data-se="at"></button></div><div class="q ph0" contenteditable="true" spellcheck="false" data-ph="问一件到了才看得到的事" aria-label="问题">${o.q ? esc(o.q) : ''}</div><div class="ln"><b>答案</b>${field('ans', '可以写几种说法', o.a, '答案')}</div><div class="ln"><b>去不了</b>${field('evid', '给不去的人看，读完也能答', o.e, '去不了现场的资料')}</div><div class="ln"><b>提示</b>${field('hint', '写一条提示', o.h, '提示')}</div></div>`; },
    duo: (o) => { o = o || {}; return `<div class="bk" contenteditable="false" data-k="duo"><div class="k">${ic('duo')}两人谜题</div><div class="q ph0" contenteditable="true" spellcheck="false" data-ph="两个人合起来才答得出" aria-label="问题">${o.q ? esc(o.q) : ''}</div><div class="br"><div><small>第一个人看到</small>${field('half', '写一半线索', o.a1, '第一个人看到')}</div><div><small>第二个人看到</small>${field('half', '写另一半', o.a2, '第二个人看到')}</div></div><div class="ln"><b>答案</b>${field('ans', '写一个', o.a, '答案')}</div><div class="ln"><b>其他</b>${field('oth', '错的选项，用顿号隔开', o.o, '其他选项')}</div><div class="ln"><b>提示</b>${field('hint', '写一条提示', o.h, '提示')}</div></div>`; },
    echo: (o) => { o = o || {}; return `<div class="bk" contenteditable="false" data-k="echo" data-src="${o.src || ''}"><div class="k">${ic('echo')}记得选择<button data-se="src"></button></div><div class="br"><div><small></small>${field('half', '写一句', o.a, '选了第一项的人看到')}</div><div><small></small>${field('half', '写另一句', o.b, '选了第二项的人看到')}</div></div></div>`; },
    game: (o) => { o = o || {}; return `<div class="bk" contenteditable="false" data-k="game" data-game="${esc(o.game || '')}"><div class="k">${ic('more')}${esc(o.name || '')}<button data-se="game">修改</button></div><div class="gm">${esc(o.line || '')}</div></div>`; },
    fork: (o) => { o = o || { a: '', b: '', ta: '', tb: '' }; return `<div class="bk" contenteditable="false" data-k="fork"><div class="k">${ic('fork')}选择分支<button data-se="noop" tabindex="-1" aria-hidden="true" style="pointer-events:none">2 条路</button></div><div class="br"><div>${field('opt', '选项一', o.a, '选项一')}<button data-se="to" data-to="${o.ta || ''}"></button></div><div>${field('opt', '选项二', o.b, '选项二')}<button data-se="to" data-to="${o.tb || ''}"></button></div></div><button class="mt" data-se="meet" data-to="${o.m || ''}"></button></div>`; },
    clue: (o) => { o = o || {}; return `<div class="bk" contenteditable="false" data-k="clue"><div class="k">${ic('clue')}线索卡<button data-se="noop" tabindex="-1" aria-hidden="true" style="pointer-events:none">放进线索册</button></div><div class="q ph0" contenteditable="true" spellcheck="false" data-ph="线索写什么" aria-label="线索标题">${o.q ? esc(o.q) : ''}</div><div class="bd ph0" contenteditable="true" spellcheck="false" data-ph="写下线索内容" aria-label="线索内容">${o.b ? esc(o.b) : ''}</div></div>`; },
    chat: (o) => { o = o || {}; const who = o.who || CAST[0]; return `<div class="chat" contenteditable="false" data-k="chat"><button data-se="who" aria-label="说话人：${who}，点按切换">${who}</button>${field('line', '说点什么', o.t, '对话')}</div>`; },
    img: (o) => { o = o || {}; const src = o.src || PHOTOS[0]; return `<div class="imb" contenteditable="false" data-k="img"><button class="im" data-se="photo" data-src="${src}" style="background-image:url(${src})" aria-label="图片，点按换一张"></button><div class="icap ph0" contenteditable="true" spellcheck="false" data-ph="图片说明" aria-label="图片说明">${o.c ? esc(o.c) : ''}</div></div>`; },
    hr: () => '<div class="hr" contenteditable="false" data-k="hr" role="separator"></div>',
  };
  const ITEMS = [
    ['place', 'pin', '地点', '在地图上指路', 'didian dd'],
    ['site', 'site', '现场问题', '到了找答案', 'xianchang wenti xcwt xc'],
    ['quiz', 'quiz', '谜题', '文字 · 选项 · 拍照', 'miti mt'],
    ['duo', 'duo', '两人谜题', '一人一半线索', 'liangren miti lrmt shuangren'],
    ['games', 'more', '更多玩法', '42 种', 'gengduo wanfa gdwf youxi yx'],
    ['fork', 'fork', '选择分支', '两条路', 'xuanze fenzhi xzfz'],
    ['echo', 'echo', '记得选择', '前面选了什么', 'jide xuanze jdxz'],
    ['chat', 'chat', '对话', '', 'duihua dh'],
    ['clue', 'clue', '线索卡', '', 'xiansuoka xiansuo xsk'],
  ];

  /* ---------------- the draft (in memory, autosaved to this browser tab) ---------------- */
  function sample() {
    return { story: '雨夜的来信', cur: 0, chapters: [
      { id: 'c1', title: '外滩源', html: `<p>雨停的时候，你在 ${chip('外滩源 33 号')} 门口捡到一封没有署名的信。</p><p class="let">钟声响过几下，门就开几扇。</p>${B.quiz({ q: '海关大楼的钟，三点会敲几下？', a: '三下、3', h: '站到马路对面，再数一次。' })}<p>你抬头看向江边。</p>` },
      { id: 'c2', title: '钟楼下', html: `<p>你在 ${chip('海关大楼')} 下站定，钟正好敲响。</p><p>信里夹着一张旧照片，背面写着两个地方。</p>${B.fork({ a: '走进咖啡馆', b: '沿江继续走', ta: 'c3', tb: 'c4' })}<p><br></p>` },
      { id: 'c3', title: '靠窗的位子', html: `<p>咖啡馆在 ${chip('圆明园路')} 的拐角。靠窗的位子上，有人留下了一只怀表。</p>${B.chat({ who: '周', t: '这封信，本来不是给你的。' })}<p><br></p>` },
      { id: 'c4', title: '外白渡桥', html: '<p>桥上的风很大。</p>' },
    ] };
  }
  /* the same story with a question on the spot, a two-player puzzle and a remembered choice (review states site, duo, echo) */
  function sampleLong() {
    return { story: '雨夜的来信', cur: 0, style: 'paper', chapters: [
      { id: 'c1', title: '外滩源', html: `<p>雨停的时候，你在 ${chip('外滩源 33 号')} 门口捡到一封没有署名的信。</p><p class="let">钟声响过几下，门就开几扇。</p><p>你抬头看向江边。</p>` },
      { id: 'c2', title: '钟楼下', html: `<p>你在 ${chip('海关大楼')} 下站定，钟正好敲响。</p>${B.site({ place: '海关大楼', q: '楼顶的大钟有几面？', a: '四面、4', e: '江海关旧照：塔楼东南西北各有一面钟。', h: '绕着楼走半圈，数一数。' })}<p>信里夹着一张旧照片，背面写着两个地方。</p>${B.fork({ a: '走进咖啡馆', b: '沿江继续走', ta: 'c3', tb: 'c4', m: 'c5' })}<p><br></p>` },
      { id: 'c3', title: '靠窗的位子', html: `<p>咖啡馆在 ${chip('圆明园路')} 的拐角。靠窗的位子上，有人留下了一只怀表。</p>${B.duo({ q: '他几点离开的？', a1: '怀表停在三点整。', a2: '账单背面写着：这只表快十分钟。', a: '两点五十', o: '三点、三点十分', h: '把两个人看到的合在一起算。' })}<p>茶还温着。</p>` },
      { id: 'c4', title: '外白渡桥', html: `<p>${chip('外白渡桥')} 上的风很大，船灯一盏一盏往后退。</p>` },
      { id: 'c5', title: '天亮以后', html: `<p>天亮了，你回到 ${chip('外滩源 33 号')}。信封上多了一行字。</p>${B.echo({ src: 'c2', a: '「那只表，替我收着。」', b: '「桥上的风，和那年一样大。」' })}<p><br></p>` },
    ] };
  }
  const blankChapter = () => ({ id: 'c' + Date.now().toString(36) + Math.floor(Math.random() * 1e4), title: '', html: '<p><br></p>' });
  const KEY = 'studio2-editor-draft';
  let M = null;
  try { const s = sessionStorage.getItem(KEY); if (s) M = JSON.parse(s); } catch (e) { M = null; }
  if (!M || !M.chapters || !M.chapters.length) M = sample();
  let A = M; // the draft on screen: the sample, or a new story in the empty state
  const persist = () => { if (A !== M) return; try { sessionStorage.setItem(KEY, JSON.stringify(M)); } catch (e) { /* private window: memory only */ } };

  /* 选地点 · 放在这里: the chapter's place chip (the unset one first) takes the saved name, in the draft and on screen */
  document.addEventListener('studio2-place:saved', (e) => {
    const d = e.detail || {}; const c = A.chapters[(d.chapter || 0) - 1];
    if (!c || !d.place || !d.place.name) return;
    const swap = (root) => { // the chapter's place: its chip, and the question on the spot
      const o = root.querySelector('.pl.unset') || root.querySelector('.pl'); if (o) o.replaceWith(parse(chip(d.place.name)).firstChild);
      const q = root.querySelector('[data-k=site]'); if (q) { q.dataset.place = d.place.name; atLabel(q); }
      return !!(o || q);
    };
    const box = parse(c.html); if (!swap(box)) return;
    c.html = box.innerHTML; persist();
    const live = document.querySelector('.studio2-editor .doc');
    if (live && A.chapters[A.cur] === c) swap(live);
  });

  const atLabel = (q) => { const b = q.querySelector('[data-se=at]'); const n = q.dataset.place; b.classList.toggle('unset', !n); b.innerHTML = n ? ic('pin') + esc(n) : '选地点'; b.setAttribute('aria-label', n ? '地点：' + n : '选地点'); };

  /* 加一个游戏 · 完成: the game comes back as a block at the caret */
  let putGame = null;
  document.addEventListener('studio2-game:saved', (e) => { if (putGame && e.detail && e.detail.name) putGame(e.detail); });

  /* word count: everything the author typed (title, text, chips, block fields), no spaces */
  const countIn = (root) => {
    let t = '';
    root.querySelectorAll(':scope > p, :scope [contenteditable=true]').forEach((n) => { t += n.textContent; });
    return t.replace(/[\s/\u00a0]/g, '').length;
  };
  const parse = (html) => { const d = document.createElement('div'); d.innerHTML = html; return d; };
  const chapterStats = (c) => {
    const d = parse(c.html);
    const pl = d.querySelector('.pl:not(.unset)') || d.querySelector('[data-k=site][data-place]:not([data-place=""])');
    const forks = [...d.querySelectorAll('[data-k=fork]')].map((f) => [...f.querySelectorAll('.br>div')].map((x) => ({ t: x.querySelector('.opt').textContent.trim(), to: x.querySelector('[data-to]').dataset.to })));
    const mt = [...d.querySelectorAll('[data-k=fork] .mt')].map((x) => x.dataset.to);
    return { words: countIn(d) + c.title.replace(/\s/g, '').length, place: pl ? pl.dataset.place : '', forks, meet: mt[0] || '' };
  };
  /* a way only goes forward: a chapter that was moved in front of its fork has to be picked again */
  const targetLabel = (to, chapters, from) => { const i = chapters.findIndex((c) => c.id === to); return i < 0 ? '去新的一章' : i <= from ? `第 ${i + 1} 章在前面，重选` : `去第 ${i + 1} 章`; };
  const waysOf = (chapters, stats) => P.s2ways(chapters.map((c, i) => ({ id: c.id, fork: stats[i].forks[0] ? { to: stats[i].forks[0].map((o) => o.to), meet: stats[i].meet } : null })));
  /* the chapters where the two ways can meet: after both */
  const meetable = (chapters, stats, i) => { const f = stats[i].forks[0]; if (!f) return []; const last = Math.max(...f.map((o) => chapters.findIndex((c) => c.id === o.to))); return last <= i ? [] : chapters.slice(last + 1).map((c) => c.id); };
  const meetLabel = (to, chapters, can) => { const i = chapters.findIndex((c) => c.id === to); return i < 0 || !can.includes(to) ? '两条路各走到结尾' : `两条路在第 ${i + 1} 章会合`; };
  const STYLES = [['paper', '纸笺'], ['cyber', '霓虹'], ['stardust', '星尘'], ['survival', '生存']];
  const SWATCH = {
    paper: '<rect width="80" height="92" fill="#fff"/><path d="M14 24h52M14 36h52M14 48h52M14 60h30" stroke="#d2d2d2" stroke-width="1.5"/><path d="M50 72c4-8 8-8 8-2s5 4 9-3" fill="none" stroke="#111" stroke-width="2" stroke-linecap="round"/>',
    cyber: '<rect width="80" height="92" fill="#0c0c0e"/><path d="M16 26h34l14 14v26H30L16 52z" fill="none" stroke="#fff" stroke-width="5" opacity=".2"/><path d="M16 26h34l14 14v26H30L16 52z" fill="none" stroke="#fff" stroke-width="1.8"/><path d="M26 42h22M26 50h12" stroke="#9a9a9f" stroke-width="2"/>',
    stardust: '<rect width="80" height="92" fill="#1a1a1e"/><g fill="#fff"><circle cx="17" cy="20" r="1"/><circle cx="62" cy="16" r="1.4"/><circle cx="70" cy="48" r=".9"/><circle cx="12" cy="58" r="1.2"/><circle cx="30" cy="78" r=".9"/><circle cx="64" cy="76" r="1.1"/><circle cx="40" cy="46" r="9"/></g><ellipse cx="40" cy="46" rx="22" ry="6" fill="none" stroke="#bdbdc2" stroke-width="1.5" transform="rotate(-18 40 46)"/>',
    survival: '<rect width="80" height="92" fill="#3a3a3c"/><path d="M-6 74L30 38M10 82L52 40M30 90L86 34" stroke="#59595c" stroke-width="7"/><rect x="18" y="26" width="44" height="30" rx="3" fill="#d8d8d8"/><path d="M26 36h20M26 45h28" stroke="#3a3a3c" stroke-width="3"/>',
  };

  /* ---------------- render ---------------- */
  const kbdRows = (mode) => {
    const rows = mode === 'num' ? ['1234567890', '-/:;()¥@“', '.,?!’'] : ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'];
    return rows.map((s, n) => `<div class="rw">${n === 2 ? `<button class="g" data-key="shift" aria-label="${mode === 'num' ? '符号' : '大写'}">${mode === 'num' ? '#+=' : '⇧'}</button>` : ''}${[...s].map((c) => `<button data-key="${esc(c)}" aria-label="${esc(c)}">${esc(c)}</button>`).join('')}${n === 2 ? '<button class="g" data-key="del" aria-label="删除">⌫</button>' : ''}</div>`).join('')
      + `<div class="rw" style="padding:0 1px"><button class="g" data-key="mode" aria-label="${mode === 'num' ? '字母' : '数字'}">${mode === 'num' ? 'ABC' : '123'}</button><button class="spc" data-key=" " aria-label="空格">拼音</button><button class="g" style="flex-basis:66px" data-key="enter" aria-label="换行">换行</button></div>`;
  };
  const topBar = (lite) => `<div class="top"><button class="rb" data-back aria-label="返回">${ic('back')}</button><span class="sp"></span>${lite ? '' : `<button class="rb" data-se="undo" aria-label="撤销" aria-disabled="true">${ic('undo')}</button><div class="pair"><button data-se="test" aria-label="试玩这一章">${ic('play')}</button><button data-se="flow" aria-label="故事流">${ic('fork')}</button></div><button class="rb k" data-se="done" aria-label="完成">${ic('check')}</button>`}</div>`;
  function editorHTML(state) {
    const c = A.chapters[A.cur];
    const mode = state === 'normal' || LONG[state] !== undefined ? ' se-down' : state === 'format' ? ' se-fmt' : '';
    return `<div class="studio2-editor${mode}" data-se-root>${topBar(false)}
      <div class="paper"><h3 class="tt ph0" contenteditable="true" spellcheck="false" data-ph="章节名" aria-label="章节名">${esc(c.title)}</h3>
        <div class="meta"><span class="sn">${esc(A.story || '未命名故事')}</span> · 第 ${A.cur + 1} 章 · <span class="wc">0</span> 字</div>
        <div class="doc" contenteditable="true" spellcheck="false" role="textbox" aria-multiline="true" aria-label="正文">${c.html}</div></div>
      <div class="gb" role="toolbar" aria-label="编辑工具"><button data-se="aa" aria-label="格式" aria-pressed="${state === 'format'}"${state === 'format' ? ' class="on"' : ''}>Aa</button><button data-se="plus" aria-label="插入" aria-expanded="false">${ic('plus')}</button><button data-ins="place" aria-label="插入地点">${ic('pin')}</button><button data-ins="quiz" aria-label="插入谜题">${ic('quiz')}</button><button data-ins="img" aria-label="插入图片">${ic('img')}</button><button data-se="kb" aria-label="${mode === ' se-down' ? '打开键盘' : '收起键盘'}">${ic('kb')}</button></div>
      <div class="kbd" aria-hidden="true">${kbdRows('abc')}</div>
      <div class="fs" role="dialog" aria-label="格式"><div class="fhd">格式<button class="rb" data-se="fsx" aria-label="关闭">${ic('x')}</button></div>
        <div class="st" role="radiogroup" aria-label="样式"><button data-sty="h1" role="radio">标题</button><button data-sty="h2" role="radio">小标题</button><button data-sty="" role="radio">正文</button><button data-sty="say" role="radio">旁白</button><button data-sty="let" role="radio">信件</button></div>
        <div class="rr"><div class="sg"><button data-cmd="bold" style="font-weight:800" aria-label="加粗" aria-pressed="false">B</button><button data-cmd="italic" style="font-style:italic;font-family:Georgia,serif" aria-label="斜体" aria-pressed="false">I</button><button data-cmd="underline" style="text-decoration:underline" aria-label="下划线" aria-pressed="false">U</button><button data-cmd="strikeThrough" style="text-decoration:line-through" aria-label="删除线" aria-pressed="false">S</button></div></div>
        <div class="rr" style="margin:0"><div class="sg"><button data-blk="li" aria-label="列表" aria-pressed="false">${ic('ul')}</button><button data-blk="ind" aria-label="缩进" aria-pressed="false">${ic('in')}</button><button data-blk="hr" aria-label="分隔线">${ic('hr')}</button></div></div></div>
    </div>`;
  }
  function flowHTML() {
    const ch = A.chapters;
    const st = ch.map(chapterStats);
    const placed = st.map((s) => s.place).filter(Boolean);
    const W = P.s2walk; // shared with the test report: one walking distance per story
    const m = W ? W.storyMetres(placed) : 0;
    const sum = `${ch.length} 章 · ${new Set(placed).size} 个地点${m ? ` · 步行约 ${W.km(placed)} 公里` : ''}`;
    const ways = waysOf(ch, st);
    const rows = ch.map((c, i) => {
      const s = st[i]; const w = ways.side[i];
      const only = w ? st[w.fork].forks[0][w.way].t : '';
      const sub = (s.place ? `${ic('pin')}${esc(s.place)} · ${s.words} 字` : '还没选地点 · 未写完') + (only ? ` · ${esc(only)}` : '');
      const forks = s.forks.map((f) => `<div class="fork">${f.map((o) => `<div>${esc(o.t || '未命名选项')}<small>${targetLabel(o.to, ch, i)}</small></div>`).join('')}<div class="mt">${meetLabel(s.meet, ch, meetable(ch, st, i))}</div></div>`).join('');
      return `<div class="ch" data-id="${c.id}"><div class="n" role="button" tabindex="0" data-go="${i}" aria-label="第 ${i + 1} 章 ${esc(c.title || '未命名')}，${s.place ? esc(s.place) : '还没选地点'}，${s.words} 字"><span class="d${s.place ? '' : ' o'}">${i + 1}</span><div><b>${esc(c.title || '未命名章节')}</b><small>${sub}</small></div><button class="g" data-grip aria-label="移动第 ${i + 1} 章，上下方向键排序">${ic('grip')}</button></div>${forks}</div>`;
    }).join('');
    return `<div class="studio2-editor se-flw" data-se-root><div class="in">
      <div class="hd1"><button class="rb" data-se="flowback" aria-label="返回">${ic('back')}</button><button class="rb k" data-se="testall" aria-label="试玩全部">${ic('play')}</button></div>
      <h3>${esc(A.story || '未命名故事')}</h3><div class="sum">${sum}</div>
      <div class="fcard" id="studio2-editor-fl" role="list">${rows}</div>
      <button class="add" data-se="addch">${ic('plus')}添加章节</button>
      <h4 id="studio2-editor-sty">风格</h4><div class="sty" role="radiogroup" aria-labelledby="studio2-editor-sty">${STYLES.map(([k, n]) => `<button role="radio" aria-checked="${(A.style || 'paper') === k}" data-style="${k}"><i><svg viewBox="0 0 80 92" preserveAspectRatio="xMidYMid slice" aria-hidden="true">${SWATCH[k]}</svg></i>${n}</button>`).join('')}</div></div></div>`;
  }

  const LONG = { site: 1, duo: 2, echo: 4 }; // review state → the chapter that shows the block

  P.page({
    id: ID, title: '故事编辑器', area: '主题工作室 · studio2', route: '/pages/publish/fabu/index（章节正文）',
    states: ['normal', 'writing', 'insert', 'format', 'site', 'duo', 'echo', 'flow', 'empty', 'loading', 'error'],
    refs: {},
    nav: false, tabbar: false,
    render: ({ state, params }) => {
      if (state === 'empty') { if (!A.fresh || A === M) A = { story: '未命名故事', cur: 0, fresh: true, chapters: [blankChapter()] }; }
      else if (LONG[state] !== undefined) { A = sampleLong(); A.cur = LONG[state]; }
      else if (state === 'loading' || state === 'error') A = M;
      if (params && params.ch && !params._seen) { params._seen = 1; A = M; A.cur = Math.max(0, Math.min(A.chapters.length - 1, (+params.ch || 1) - 1)); }
      if (state === 'loading') return `<div class="studio2-editor" data-se-root>${topBar(true)}<div class="skl" role="status" aria-label="加载中"><i class="t"></i><i class="m"></i><i></i><i style="width:86%"></i><i style="width:64%"></i><i class="b"></i><i></i><i style="width:72%"></i></div></div>`;
      if (state === 'error') return `<div class="studio2-editor" data-se-root>${topBar(true)}<div class="er" role="alert"><div class="ib">${ic('warn')}</div><b>草稿打不开</b><p>文件还在本机</p><button class="kb2" data-state="normal">重试</button></div></div>`;
      if (state === 'flow') return flowHTML();
      return editorHTML(state);
    },
    bind: (screen, ctx) => {
      screen.classList.add('studio2-editor-scr');
      const root = screen.querySelector('[data-se-root]');
      if (!root) return;
      if (ctx.state === 'flow') return bindFlow(root);
      if (root.querySelector('.doc')) bindEditor(root, ctx.state);
    },
  });

  /* ---------------- flow ---------------- */
  function bindFlow(root) {
    const L = root.querySelector('#studio2-editor-fl');
    const sync = () => { // DOM order → draft order, then redraw numbers and fork targets
      const ids = [...L.children].map((n) => n.dataset.id);
      const curId = A.chapters[A.cur] && A.chapters[A.cur].id;
      A.chapters.sort((a, b) => ids.indexOf(a.id) - ids.indexOf(b.id));
      A.cur = Math.max(0, A.chapters.findIndex((c) => c.id === curId));
      persist();
      [...L.children].forEach((n, i) => {
        const d = n.querySelector('.d'); d.textContent = i + 1;
        n.querySelector('[data-go]').dataset.go = i;
        n.querySelector('[data-grip]').setAttribute('aria-label', `移动第 ${i + 1} 章，上下方向键排序`);
        const c = A.chapters[i]; const s = chapterStats(c);
        n.querySelectorAll('.fork').forEach((f, k) => f.querySelectorAll('small').forEach((sm, j) => { sm.textContent = targetLabel(s.forks[k][j].to, A.chapters, i); }));
      });
      const st = A.chapters.map(chapterStats); const ways = waysOf(A.chapters, st);
      [...L.children].forEach((n, i) => {
        const w = ways.side[i]; const s = st[i]; const only = w ? st[w.fork].forks[0][w.way].t : '';
        n.querySelector('.n small').innerHTML = (s.place ? `${ic('pin')}${esc(s.place)} · ${s.words} 字` : '还没选地点 · 未写完') + (only ? ` · ${esc(only)}` : '');
        const mt = n.querySelector('.fork .mt'); if (mt) mt.textContent = meetLabel(s.meet, A.chapters, meetable(A.chapters, st, i));
      });
    };
    let d = null; let y0 = 0;
    L.addEventListener('pointerdown', (e) => { const g = e.target.closest('[data-grip]'); if (!g) return; d = g.closest('.ch'); y0 = e.clientY; d.classList.add('drag'); try { L.setPointerCapture(e.pointerId); } catch (er) { /* synthetic */ } e.preventDefault(); });
    L.addEventListener('pointermove', (e) => {
      if (!d) return;
      const k = L.getBoundingClientRect().height / L.offsetHeight || 1;
      let dy = (e.clientY - y0) / k;
      const sw = (n) => { const a = d.offsetTop; const ob = n.offsetTop; if (n.offsetTop > d.offsetTop) n.after(d); else n.before(d); const sh = d.offsetTop - a; y0 += sh * k; dy -= sh; if (n.animate && !reduce()) n.animate([{ transform: `translateY(${ob - n.offsetTop}px)` }, { transform: 'none' }], { duration: 260, easing: 'cubic-bezier(.2,.8,.2,1)' }); };
      const nx = d.nextElementSibling; const pv = d.previousElementSibling;
      if (nx && dy > nx.offsetHeight / 2) sw(nx); else if (pv && dy < -pv.offsetHeight / 2) sw(pv);
      d.style.transform = `translateY(${dy}px)`;
    });
    const up = () => { if (!d) return; const n = d; d = null; const t = n.style.transform; n.classList.remove('drag'); n.style.transform = ''; if (n.animate && !reduce()) n.animate([{ transform: t }, { transform: 'none' }], { duration: 300, easing: 'cubic-bezier(.2,.9,.25,1.1)' }); sync(); };
    L.addEventListener('pointerup', up); L.addEventListener('pointercancel', up);
    L.addEventListener('keydown', (e) => {
      const g = e.target.closest('[data-grip]');
      if (g && (e.key === 'ArrowUp' || e.key === 'ArrowDown')) {
        e.preventDefault(); const n = g.closest('.ch');
        if (e.key === 'ArrowUp' && n.previousElementSibling) n.previousElementSibling.before(n);
        else if (e.key === 'ArrowDown' && n.nextElementSibling) n.nextElementSibling.after(n);
        sync(); g.focus(); P.toast(`移到第 ${[...L.children].indexOf(n) + 1} 章`); return;
      }
      const r = e.target.closest('[data-go]'); if (r && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); r.click(); }
    });
    root.addEventListener('click', (e) => {
      if (e.target.closest('[data-grip]')) return;
      const go = e.target.closest('[data-go]'); if (go) { A.cur = +go.dataset.go; P.nav.setState('normal'); return; }
      const sy = e.target.closest('[data-style]');
      if (sy) { A.style = sy.dataset.style; persist(); root.querySelectorAll('[data-style]').forEach((x) => x.setAttribute('aria-checked', String(x === sy))); return; }
      const a = e.target.closest('[data-se]'); if (!a) return;
      const k = a.dataset.se;
      if (k === 'flowback') P.nav.setState('normal');
      if (k === 'testall') P.nav.push('studio2-test', { ch: 1 });
      if (k === 'addch') { A.chapters.push(blankChapter()); A.cur = A.chapters.length - 1; persist(); P.nav.setState('writing'); }
    });
  }
  const reduce = () => { const ph = document.getElementById('phone'); return (ph && ph.classList.contains('reduce-motion')) || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches); };

  /* ---------------- editor ---------------- */
  function bindEditor(R, state) {
    const doc = R.querySelector('.doc'); const tt = R.querySelector('h3.tt'); const paper = R.querySelector('.paper');
    const wc = R.querySelector('.wc'); const gb = R.querySelector('.gb'); const undoBtn = R.querySelector('[data-se=undo]');
    const kbd = R.querySelector('.kbd'); const plusBtn = R.querySelector('[data-se=plus]'); const aaBtn = R.querySelector('[data-se=aa]');
    const kbBtn = R.querySelector('[data-se=kb]');
    const c = A.chapters[A.cur];
    try { document.execCommand('defaultParagraphSeparator', false, 'p'); } catch (e) { /* older engines */ }
    let menu = null; let byPlus = false; let sel = 0; let range = null; let kmode = 'abc'; let shift = false;
    const history = []; let pending = false; let idle = 0;

    /* fork targets and labels */
    const statsNow = () => { const st = A.chapters.map(chapterStats); st[A.cur] = chapterStats({ title: tt.textContent, html: clean() }); return st; };
    const sources = (st) => A.chapters.map((x, i) => i).filter((i) => i < A.cur && st[i].forks[0]); // earlier chapters with a fork
    const refreshForks = () => {
      doc.querySelectorAll('[data-se=to]').forEach((b) => { b.textContent = targetLabel(b.dataset.to, A.chapters, A.cur); b.setAttribute('aria-label', '去向：' + b.textContent + '，点按切换'); });
      const st = statsNow();
      doc.querySelectorAll('[data-se=meet]').forEach((b) => { b.textContent = meetLabel(b.dataset.to, A.chapters, meetable(A.chapters, st, A.cur)); b.setAttribute('aria-label', b.textContent + '，点按切换'); });
      doc.querySelectorAll('[data-k=site]').forEach(atLabel);
      doc.querySelectorAll('[data-k=echo]').forEach((q) => {
        const i = A.chapters.findIndex((x) => x.id === q.dataset.src); const f = sources(st).includes(i) ? st[i].forks[0] : null;
        const b = q.querySelector('[data-se=src]'); b.textContent = f ? `第 ${i + 1} 章的选择` : '选一个分支'; b.setAttribute('aria-label', b.textContent + '，点按切换');
        q.querySelectorAll('small').forEach((sm, k) => { sm.textContent = f ? `选了「${f[k].t || (k ? '选项二' : '选项一')}」` : k ? '选了第二项' : '选了第一项'; });
      });
    };

    /* model */
    const clean = () => { const d = doc.cloneNode(true); d.querySelectorAll('.new').forEach((n) => n.classList.remove('new')); return d.innerHTML; };
    refreshForks();
    const count = () => { wc.textContent = countIn(doc) + tt.textContent.replace(/\s/g, '').length; doc.classList.toggle('blank', doc.children.length <= 1 && !doc.textContent.trim() && !doc.querySelector('.pl,[data-k]')); };
    const save = () => { c.title = tt.textContent.trim(); c.html = clean(); persist(); count(); };
    const snapNow = () => ({ t: tt.textContent, h: clean() });
    const snap = () => { history.push(snapNow()); if (history.length > 100) history.shift(); pending = false; undoBtn.setAttribute('aria-disabled', 'false'); };
    const typed = () => { if (!pending) { snap(); pending = true; } clearTimeout(idle); idle = setTimeout(() => { pending = false; }, 800); };
    let lastSnap = snapNow();
    const undo = () => {
      closeMenu();
      if (!history.length) { P.toast('没有可撤销的'); return; }
      const s = history.pop(); tt.textContent = s.t; doc.innerHTML = s.h; refreshForks(); pending = false;
      undoBtn.setAttribute('aria-disabled', history.length ? 'false' : 'true');
      const last = doc.lastElementChild; if (last) { doc.focus(); caretEnd(last); }
      save(); lastSnap = snapNow();
    };

    /* caret helpers */
    const top = (n) => { while (n && n.parentNode !== doc) n = n.parentNode; return n; };
    const inField = (n) => { const el = n && (n.nodeType === 1 ? n : n.parentElement); return !!(el && el.closest('[data-k]')); };
    const keep = () => { const s = getSelection(); if (s.rangeCount && doc.contains(s.anchorNode) && s.anchorNode !== doc && !inField(s.anchorNode)) range = s.getRangeAt(0).cloneRange(); };
    const place = (r) => { const s = getSelection(); s.removeAllRanges(); s.addRange(r); range = r.cloneRange(); };
    const caretEnd = (n) => { const r = document.createRange(); r.selectNodeContents(n); r.collapse(false); place(r); };
    const ensureTail = () => { const l = doc.lastElementChild; if (!l || l.tagName !== 'P') { const p = document.createElement('p'); p.innerHTML = '<br>'; doc.appendChild(p); } };
    const normalize = () => { // stray text typed between blocks becomes a paragraph
      [...doc.childNodes].forEach((n) => {
        if (n.nodeType === 3 && n.data.trim()) { const p = document.createElement('p'); n.before(p); p.appendChild(n); caretEnd(p); }
        else if (n.nodeType === 1 && (n.tagName === 'DIV' || n.tagName === 'BR') && !n.dataset.k && !n.classList.contains('bk')) { const p = document.createElement('p'); p.innerHTML = n.innerHTML || '<br>'; n.replaceWith(p); caretEnd(p); }
      });
      if (!doc.children.length) { doc.innerHTML = '<p><br></p>'; caretEnd(doc.firstChild); }
      doc.querySelectorAll('[contenteditable=true]').forEach((f) => { if (!f.textContent && f.innerHTML) f.innerHTML = ''; });
    };

    /* keep the caret line above the toolbar */
    const see = () => {
      const s = getSelection(); if (!s.rangeCount || !paper.contains(s.anchorNode)) return;
      const r = s.getRangeAt(0);
      const el = s.anchorNode.nodeType === 1 ? s.anchorNode : s.anchorNode.parentElement;
      const rc = r.getClientRects()[0] || el.getBoundingClientRect();
      const b = R.getBoundingClientRect(); const k = b.width / R.offsetWidth || 1;
      const lim = (R.classList.contains('se-fmt') ? R.querySelector('.fs').offsetTop : gb.offsetTop) - 26;
      const y = (rc.bottom - b.top) / k; const yt = (rc.top - b.top) / k;
      if (y > lim) paper.scrollTop += y - lim; else if (yt < 100) paper.scrollTop -= 100 - yt;
    };

    /* keyboard up / down / format */
    const setMode = (m) => {
      R.classList.toggle('se-down', m === 'down'); R.classList.toggle('se-fmt', m === 'fmt');
      aaBtn.classList.toggle('on', m === 'fmt'); aaBtn.setAttribute('aria-pressed', String(m === 'fmt'));
      kbBtn.setAttribute('aria-label', m === 'down' ? '打开键盘' : '收起键盘');
      if (m === 'fmt') syncFmt();
      setTimeout(see, 60);
    };
    const mode = () => (R.classList.contains('se-fmt') ? 'fmt' : R.classList.contains('se-down') ? 'down' : 'kb');

    /* slash menu */
    const slash = () => {
      const s = getSelection(); if (!s.rangeCount || !s.isCollapsed) return null;
      const n = s.anchorNode; if (!n || n.nodeType !== 3 || !doc.contains(n) || inField(n)) return null;
      const t = n.data.slice(0, s.anchorOffset); const i = t.lastIndexOf('/');
      if (i < 0 || s.anchorOffset - i > 8) return null;
      return { n, i, end: s.anchorOffset, q: t.slice(i + 1).trim() };
    };
    const hits = (q) => { q = q.toLowerCase(); return ITEMS.filter((x) => x[0] !== 'games' || P.pages['studio2-games']).filter((x) => !q || x[2].indexOf(q) >= 0 || x[4].split(' ').some((p) => p.indexOf(q) === 0)); };
    const draw = (q) => {
      const h = hits(q); sel = 0;
      menu.innerHTML = '<div class="lst" role="listbox" aria-label="插入">' + (h.length ? h.map((x, i) => `<button data-ins="${x[0]}" role="option" aria-selected="${!i}" class="${i ? '' : 'on'}">${ic(x[1])}${x[2]}<em>${x[3]}</em></button>`).join('') : '<div class="no">没有这个块</div>') + '</div>';
    };
    const openMenu = (q, rect) => {
      closeMenu(true);
      menu = document.createElement('div'); menu.className = 'sl'; R.appendChild(menu); draw(q);
      const b = R.getBoundingClientRect(); const k = b.width / R.offsetWidth || 1;
      const y = (rect.top - b.top) / k; const h = menu.offsetHeight;
      let tp = y - h - 8;
      if (tp < 100) tp = Math.min((rect.bottom - b.top) / k + 8, gb.offsetTop - h - 8);
      menu.style.top = tp + 'px'; menu.style.transformOrigin = tp < y ? '12% 100%' : '12% 0';
      plusBtn.classList.add('on'); plusBtn.setAttribute('aria-expanded', 'true'); // + is black while the menu is open, however it opened
    };
    function closeMenu(keepPlus) {
      if (menu) { menu.remove(); menu = null; }
      if (!keepPlus) { byPlus = false; plusBtn.classList.remove('on'); plusBtn.setAttribute('aria-expanded', 'false'); }
    }
    const caretRect = () => {
      const r = range; let rc = r && r.getClientRects()[0];
      if (!rc) { const n = r ? (r.startContainer.nodeType === 1 ? r.startContainer : r.startContainer.parentElement) : doc.lastElementChild; rc = (n || doc).getBoundingClientRect(); }
      return rc;
    };

    /* insert a line or block */
    const why = (kind) => { // what the engine cannot play is refused here, with the reason
      if (kind === 'site' && doc.querySelector('[data-k=site]')) return '一章只有一个现场问题';
      if (kind !== 'fork' && kind !== 'echo') return '';
      const st = statsNow(); const side = waysOf(A.chapters, st).side[A.cur];
      if (kind === 'fork') return st[A.cur].forks[0] ? '一章只有一个分支' : side ? '这一章在分支里，会合以后再分' : st.filter((x) => x.forks[0]).length >= 4 ? '一个故事最多 4 个分支' : '';
      return !sources(st).length ? '前面的章节还没有分支' : side ? '这一章在分支里，放到会合以后' : doc.querySelector('[data-k=echo]') ? '一章只记一次选择' : '';
    };
    const put = (kind, given) => {
      const no = why(kind); if (no) { closeMenu(); P.toast(no); return; }
      if (kind === 'games') { closeMenu(); save(); P.nav.push('studio2-games', { ch: A.cur + 1 }); return; }
      snap();
      const sl = slash(); let p = null;
      if (sl) { sl.n.data = sl.n.data.slice(0, sl.i) + sl.n.data.slice(sl.end); p = top(sl.n); const r = document.createRange(); r.setStart(sl.n, Math.min(sl.i, sl.n.data.length)); r.collapse(true); range = r; }
      closeMenu();
      if (!range || !doc.contains(range.startContainer)) { const l = doc.querySelector('p:last-of-type') || doc.lastElementChild; doc.focus(); caretEnd(l); }
      p = p || top(range.startContainer) || doc.lastElementChild;
      if (p === doc) p = doc.lastElementChild;
      if (kind === 'place') {
        if (p && p.tagName !== 'P') { const np = document.createElement('p'); p.after(np); np.innerHTML = ''; range = document.createRange(); range.setStart(np, 0); range.collapse(true); }
        const own = doc.querySelector('.pl:not(.unset)');
        const w = parse(own ? chip(own.dataset.place) : chip('选地点', true)).firstChild;
        const sp = document.createTextNode('\u00a0');
        range.insertNode(sp); range.insertNode(w);
        const r = document.createRange(); r.setStart(sp, 1); r.collapse(true); doc.focus(); place(r);
      } else {
        const own = doc.querySelector('.pl:not(.unset)'); const src = sources(statsNow());
        const nd = parse(B[kind](given || (kind === 'site' ? { place: own ? own.dataset.place : '' } : kind === 'echo' ? { src: A.chapters[src[src.length - 1]].id } : undefined))).firstChild; nd.classList.add('new');
        if (p && p.tagName === 'P' && range && range.collapsed && p.contains(range.startContainer)) {
          // split the paragraph at the caret: text before stays, the block goes in between, the rest follows
          const after = document.createRange(); after.setStart(range.startContainer, range.startOffset); after.setEndAfter(p.lastChild || p);
          const rest = after.extractContents(); const tail = document.createElement('p'); tail.className = p.className; tail.appendChild(rest);
          if (!tail.textContent.trim() && !tail.querySelector('.pl')) tail.innerHTML = '<br>';
          p.after(nd); nd.after(tail);
          if (!p.textContent.trim() && !p.querySelector('.pl')) p.remove();
        } else if (p) p.after(nd); else doc.appendChild(nd);
        ensureTail();
        if (!nd.nextElementSibling || nd.nextElementSibling.tagName !== 'P') { const np = document.createElement('p'); np.innerHTML = '<br>'; nd.after(np); }
        refreshForks();
        const f = nd.querySelector('[contenteditable=true]');
        if (f) { f.focus(); const r = document.createRange(); r.selectNodeContents(f); r.collapse(false); const s = getSelection(); s.removeAllRanges(); s.addRange(r); }
        else { doc.focus(); caretEnd(nd.nextElementSibling); }
        requestAnimationFrame(() => { paper.scrollTop = Math.max(0, nd.offsetTop - 150); });
      }
      if (mode() === 'down') setMode('kb');
      save();
    };
    putGame = (g) => { if (!R.isConnected) return; const o = editing && editing.isConnected ? editing : null; editing = null; if (o) { snap(); o.replaceWith(parse(B.game(g)).firstChild); save(); } else put('game', g); };
    let editing = null;

    /* format panel */
    const blocks = () => {
      const s = getSelection(); let r = s.rangeCount ? s.getRangeAt(0) : range;
      if (!r || !doc.contains(r.startContainer)) r = range; if (!r) return [];
      const a = top(r.startContainer); const z = top(r.endContainer); if (!a) return [];
      const out = []; let n = a; while (n) { if (n.tagName === 'P') out.push(n); if (n === z) break; n = n.nextElementSibling; }
      return out;
    };
    const STY = ['h1', 'h2', 'say', 'let'];
    function syncFmt() {
      const b = blocks(); const p = b[0];
      const cur = p ? (STY.find((k) => p.classList.contains(k)) || '') : null;
      R.querySelectorAll('[data-sty]').forEach((x) => { const on = cur !== null && x.dataset.sty === cur; x.classList.toggle('on', on); x.setAttribute('aria-checked', String(on)); });
      R.querySelectorAll('[data-cmd]').forEach((x) => { let on = false; try { on = document.queryCommandState(x.dataset.cmd); } catch (e) { on = false; } x.classList.toggle('on', on); x.setAttribute('aria-pressed', String(on)); });
      R.querySelectorAll('[data-blk=li],[data-blk=ind]').forEach((x) => { const on = !!p && p.classList.contains(x.dataset.blk); x.classList.toggle('on', on); x.setAttribute('aria-pressed', String(on)); });
    }

    /* the drawn keyboard types too */
    const typeKey = (k) => {
      const ae = document.activeElement;
      if (!(ae && R.contains(ae) && ae.isContentEditable)) { doc.focus(); if (range) place(range); }
      if (k === 'del') document.execCommand('delete');
      else if (k === 'enter') document.execCommand('insertParagraph');
      else if (k === 'shift') { shift = !shift; if (kmode === 'abc') kbd.querySelectorAll('[data-key]').forEach((b) => { if (b.dataset.key.length === 1 && /[a-z]/i.test(b.dataset.key)) { b.textContent = shift ? b.dataset.key.toUpperCase() : b.dataset.key; } }); kbd.querySelector('[data-key=shift]').classList.toggle('on', shift); }
      else if (k === 'mode') { kmode = kmode === 'abc' ? 'num' : 'abc'; shift = false; kbd.innerHTML = kbdRows(kmode); }
      else { document.execCommand('insertText', false, shift && kmode === 'abc' ? k.toUpperCase() : k); if (shift && kmode === 'abc') typeKey('shift'); }
    };

    /* ---- events ---- */
    R.addEventListener('mousedown', (e) => { if (e.target.closest('.gb,.sl,.fs,.kbd,.top,[data-se=to],[data-se=who],[data-se=kind],[data-se=meet],[data-se=src]')) e.preventDefault(); });
    doc.addEventListener('beforeinput', (e) => { if (e.inputType === 'historyUndo') { e.preventDefault(); undo(); return; } if (!e.isComposing) typed(); });
    tt.addEventListener('beforeinput', () => typed());
    tt.addEventListener('input', () => { if (!tt.textContent) tt.innerHTML = ''; save(); });
    tt.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); const f = doc.firstElementChild; doc.focus(); if (f) { const r = document.createRange(); r.setStart(f, 0); r.collapse(true); place(r); } } });
    doc.addEventListener('input', (e) => {
      normalize();
      if (e.inputType === 'insertParagraph') { const s = getSelection(); const p = s.rangeCount && top(s.anchorNode); if (p && p.tagName === 'P') p.classList.remove('h1', 'h2'); }
      keep(); save(); see();
      if (e.isComposing || e.inputType === 'insertCompositionText') return; // never filter while marked text is open
      const s = slash();
      if (s) { const r = document.createRange(); r.setStart(s.n, s.i); r.setEnd(s.n, s.i + 1); if (menu) draw(s.q); else openMenu(s.q, r.getBoundingClientRect()); }
      else if (menu && !byPlus) closeMenu();
    });
    doc.addEventListener('compositionend', () => { const s = slash(); if (s && menu) draw(s.q); });
    const onSel = () => { if (!R.isConnected) { document.removeEventListener('selectionchange', onSel); return; } keep(); if (R.classList.contains('se-fmt')) syncFmt(); };
    document.addEventListener('selectionchange', onSel);
    doc.addEventListener('keydown', (e) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'z') { e.preventDefault(); undo(); return; }
      if (menu) {
        const b = [...menu.querySelectorAll('button')];
        if (e.key === 'ArrowDown' || e.key === 'ArrowUp') { e.preventDefault(); if (!b.length) return; b[sel].classList.remove('on'); b[sel].setAttribute('aria-selected', 'false'); sel = (sel + (e.key === 'ArrowDown' ? 1 : b.length - 1)) % b.length; b[sel].classList.add('on'); b[sel].setAttribute('aria-selected', 'true'); b[sel].scrollIntoView({ block: 'nearest' }); return; }
        if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); if (b[sel]) put(b[sel].dataset.ins); else closeMenu(); return; }
        if (e.key === 'Escape') { e.preventDefault(); e.stopPropagation(); closeMenu(); return; }
      }
      const s = getSelection(); if (!s.rangeCount) return;
      const el = s.anchorNode && (s.anchorNode.nodeType === 1 ? s.anchorNode : s.anchorNode.parentElement);
      const fld = el && el.closest('[data-k] [contenteditable=true]');
      if (fld) { // single-line fields: Enter moves on, Backspace in an empty block removes it
        const blk = fld.closest('[data-k]');
        if (e.key === 'Enter' && !e.isComposing) {
          e.preventDefault(); const fs = [...blk.querySelectorAll('[contenteditable=true]')]; const nx = fs[fs.indexOf(fld) + 1];
          if (nx) { nx.focus(); const r = document.createRange(); r.selectNodeContents(nx); r.collapse(false); s.removeAllRanges(); s.addRange(r); }
          else { ensureTail(); let np = blk.nextElementSibling; if (!np || np.tagName !== 'P') { np = document.createElement('p'); np.innerHTML = '<br>'; blk.after(np); } doc.focus(); const r = document.createRange(); r.setStart(np, 0); r.collapse(true); place(r); }
          return;
        }
        if (e.key === 'Backspace' && !fld.textContent && ![...blk.querySelectorAll('[contenteditable=true]')].some((f) => f.textContent)) {
          e.preventDefault(); snap(); const pv = blk.previousElementSibling; blk.remove(); ensureTail(); doc.focus(); caretEnd(pv && pv.tagName === 'P' ? pv : doc.firstElementChild); save(); return;
        }
        return;
      }
      if (e.key === 'Backspace' && s.isCollapsed) { // at the start of a line right after a block: remove the block
        const p = top(s.anchorNode); if (!p || p.tagName !== 'P') return;
        const pre = document.createRange(); pre.setStart(p, 0); pre.setEnd(s.anchorNode, s.anchorOffset);
        if (pre.toString().length || pre.cloneContents().querySelector('.pl')) return;
        const pv = p.previousElementSibling;
        if (pv && pv.dataset.k) { e.preventDefault(); snap(); pv.remove(); save(); return; }
        if (!pv && !p.textContent && doc.children.length === 1) e.preventDefault();
      }
    });
    R.addEventListener('keydown', (e) => { const k = kbd.querySelector('[data-key="' + (window.CSS && CSS.escape ? CSS.escape(e.key.toLowerCase()) : e.key) + '"]'); if (k) { k.classList.add('hit'); setTimeout(() => k.classList.remove('hit'), 130); } });
    R.addEventListener('focusin', (e) => { if (e.target.isContentEditable && mode() === 'down') setMode('kb'); });
    paper.addEventListener('click', () => setTimeout(see, 0));

    R.addEventListener('click', (e) => {
      const key = e.target.closest('[data-key]'); if (key) { key.classList.add('hit'); setTimeout(() => key.classList.remove('hit'), 130); typeKey(key.dataset.key); return; }
      const pl = e.target.closest('.pl'); if (pl && doc.contains(pl)) { save(); P.nav.push('studio2-place', { ch: A.cur + 1, place: pl.dataset.place }); return; }
      const ins = e.target.closest('[data-ins]'); if (ins) { put(ins.dataset.ins); return; }
      const sty = e.target.closest('[data-sty]');
      if (sty) { snap(); blocks().forEach((p) => { p.classList.remove(...STY); if (sty.dataset.sty) p.classList.add(sty.dataset.sty); }); save(); syncFmt(); return; }
      const cmd = e.target.closest('[data-cmd]');
      if (cmd) { snap(); if (!doc.contains(getSelection().anchorNode) && range) { doc.focus(); place(range); } document.execCommand(cmd.dataset.cmd); save(); syncFmt(); return; }
      const blk = e.target.closest('[data-blk]');
      if (blk) {
        snap(); const ps = blocks();
        if (blk.dataset.blk === 'hr') { const p = ps[ps.length - 1] || doc.lastElementChild; const h = parse(B.hr()).firstChild; p.after(h); ensureTail(); if (!h.nextElementSibling || h.nextElementSibling.tagName !== 'P') { const np = document.createElement('p'); np.innerHTML = '<br>'; h.after(np); } doc.focus(); const r = document.createRange(); r.setStart(h.nextElementSibling, 0); r.collapse(true); place(r); }
        else { const on = !(ps[0] && ps[0].classList.contains(blk.dataset.blk)); ps.forEach((p) => p.classList.toggle(blk.dataset.blk, on)); }
        save(); syncFmt(); return;
      }
      const a = e.target.closest('[data-se]');
      if (a) {
        const k = a.dataset.se;
        if (k === 'undo') undo();
        else if (k === 'done') { save(); P.toast('已保存'); P.nav.pop(); }
        else if (k === 'test') { save(); P.nav.push('studio2-test', { ch: A.cur + 1 }); }
        else if (k === 'flow') { save(); P.nav.setState('flow'); }
        else if (k === 'kb') { closeMenu(); if (mode() === 'down') { doc.focus(); if (range) place(range); else caretEnd(doc.lastElementChild); setMode('kb'); } else { setMode('down'); if (document.activeElement && R.contains(document.activeElement)) document.activeElement.blur(); } }
        else if (k === 'aa') { closeMenu(); if (mode() === 'fmt') setMode('kb'); else { if (!doc.contains(getSelection().anchorNode)) { doc.focus(); if (range) place(range); else caretEnd(doc.lastElementChild); } setMode('fmt'); } }
        else if (k === 'fsx') setMode('kb');
        else if (k === 'plus') { if (menu) { closeMenu(); return; } if (!range) { doc.focus(); caretEnd(doc.querySelector('p:last-of-type') || doc.lastElementChild); } if (mode() !== 'kb') setMode('kb'); openMenu('', caretRect()); byPlus = true; }
        else if (k === 'kind') { const i = (KINDS.indexOf(a.textContent) + 1) % KINDS.length; snap(); a.textContent = KINDS[i]; a.closest('[data-k]').dataset.kind = KINDS[i]; a.setAttribute('aria-label', '作答方式：' + KINDS[i]); save(); }
        else if (k === 'who') { const i = (CAST.indexOf(a.textContent) + 1) % CAST.length; snap(); a.textContent = CAST[i]; a.setAttribute('aria-label', `说话人：${CAST[i]}，点按切换`); save(); }
        else if (k === 'to') { // forward only, and never the chapter the other way already takes
          const other = [...a.closest('.br').querySelectorAll('[data-se=to]')].find((x) => x !== a).dataset.to;
          const ids = A.chapters.slice(A.cur + 1).map((x) => x.id).filter((x) => x !== other).concat(['']); const i = (ids.indexOf(a.dataset.to) + 1) % ids.length; snap(); a.dataset.to = ids[i]; refreshForks(); save();
        }
        else if (k === 'meet') { const can = meetable(A.chapters, statsNow(), A.cur); if (!can.length) { P.toast('两条路后面还没有章节'); return; } const ids = [''].concat(can); const i = (ids.indexOf(a.dataset.to) + 1) % ids.length; snap(); a.dataset.to = ids[i]; refreshForks(); save(); }
        else if (k === 'src') { const src = sources(statsNow()).map((i) => A.chapters[i].id); if (!src.length) { P.toast('前面的章节还没有分支'); return; } const q = a.closest('[data-k]'); snap(); q.dataset.src = src[(src.indexOf(q.dataset.src) + 1) % src.length]; refreshForks(); save(); }
        else if (k === 'at') { save(); P.nav.push('studio2-place', { ch: A.cur + 1, place: a.closest('[data-k]').dataset.place }); }
        else if (k === 'game') { editing = a.closest('[data-k]'); save(); P.nav.push('studio2-games', { ch: A.cur + 1, game: editing.dataset.game }); }
        else if (k === 'photo') { const i = (PHOTOS.indexOf(a.dataset.src) + 1) % PHOTOS.length; snap(); a.dataset.src = PHOTOS[i]; a.style.backgroundImage = `url(${PHOTOS[i]})`; save(); }
        return;
      }
      if (menu && !e.target.closest('.sl')) closeMenu();
    });

    /* ---- open in the requested state ---- */
    ensureTail(); count(); lastSnap = snapNow();
    const lastP = () => { const ps = doc.querySelectorAll(':scope > p'); for (let i = ps.length - 1; i >= 0; i--) if (ps[i].textContent.trim()) return ps[i]; return ps[ps.length - 1] || doc.lastElementChild; };
    requestAnimationFrame(() => {
      if (!R.isConnected) return;
      if (state === 'writing' || state === 'empty') {
        if (!tt.textContent.trim()) { tt.focus(); } else { doc.focus(); caretEnd(lastP()); }
        see();
      } else if (state === 'insert') {
        const p = document.createElement('p'); p.textContent = '/'; const l = lastP(); l.after(p);
        doc.focus(); const r0 = document.createRange(); r0.setStart(p.firstChild, 1); r0.collapse(true); place(r0); see(); keep();
        const s = slash(); if (s) { const r = document.createRange(); r.setStart(s.n, s.i); r.setEnd(s.n, s.i + 1); openMenu('', r.getBoundingClientRect()); }
      } else if (LONG[state] !== undefined) {
        const b = doc.querySelector(`[data-k=${state}]`); paper.scrollTop = Math.max(0, b.offsetTop - 420);
      } else if (state === 'format') {
        const p = doc.querySelector('p.let') || lastP(); doc.focus();
        const r = document.createRange(); r.selectNodeContents(p); place(r); syncFmt();
        paper.scrollTop = Math.max(0, p.offsetTop - 180);
      }
    });
  }
})(window.Proto);
