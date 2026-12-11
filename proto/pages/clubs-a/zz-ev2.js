/* club 活动 cards v2 (owner review 6): title on the photo over a progressive blur, legible status pill, one meta row. */
(function () {
  const st = document.createElement('style');
  st.textContent = `
.clubs-a-ev.ev2{background:rgba(28,28,32,.6);border:.5px solid rgba(255,255,255,.08)}
.clubs-a-ev.ev2 .cv{height:210px;isolation:isolate;overflow:hidden}
.clubs-a-ev.ev2 .cv::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0) 45%,rgba(0,0,0,.5));z-index:0}
.clubs-a-ev.ev2 .st{position:absolute;left:12px;top:12px;z-index:2;display:inline-flex;align-items:center;gap:6px;height:28px;padding:0 11px;border-radius:14px;background:rgba(20,20,24,.62);backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px);color:#fff;font:600 12.5px var(--sys)}
.clubs-a-ev.ev2 .st i{width:7px;height:7px;border-radius:50%;background:#8E8E93}
.clubs-a-ev.ev2 .st.live i{background:#30D158;box-shadow:0 0 0 3px rgba(48,209,88,.25)}
.clubs-a-ev.ev2 .more{position:absolute;right:12px;top:12px;z-index:2;width:32px;height:32px;border-radius:16px;border:0;display:grid;place-items:center;color:#fff;background:rgba(20,20,24,.5);backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px);cursor:pointer}
.clubs-a-ev.ev2 .cap{position:absolute;left:14px;right:14px;bottom:12px;z-index:2}
.clubs-a-ev.ev2 .nm{font:700 19px/1.25 var(--sysd);color:#fff}
.clubs-a-ev.ev2 .tm{color:rgba(255,255,255,.82);font-size:13px;margin-top:3px;display:flex;align-items:center;gap:3px}
.clubs-a-ev.ev2 .meta{display:flex;align-items:center;gap:16px;padding:12px 14px;color:var(--ink2);font-size:13px;flex-wrap:wrap}
.clubs-a-ev.ev2 .meta b{color:var(--ink);font:700 15px var(--sysd);font-variant-numeric:tabular-nums}
.clubs-a-ev.ev2 .meta .clubs-a-mini{margin-left:auto}
`;
  document.head.appendChild(st);
})();
