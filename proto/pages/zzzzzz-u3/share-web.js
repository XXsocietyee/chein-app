/* u3b · share-web, 12-22. The web page that people without the app see behind a shared link (handoff/u3b/share-web.html).
   Three kinds: theme /t/<id>, team /j/<code>, and one page for expired, unknown and private links (they must look
   exactly the same, so nobody can tell them apart). The server renders these pages; the files it takes over are
   proto/share-web/{theme,team,expired}.html (plain HTML + CSS, no script, placeholders {{like_this}}, see the README there).
   This prototype page shows those same files inside a browser frame: the templates below are byte-for-byte copies
   (generated, do not edit by hand), filled with sample values by a tiny Mustache subset, and drawn in an iframe so
   the page's own media queries see a real viewport (402 phone, 320 narrow, 960 desktop).
   New id: P.page() + P.parents (review-only, not part of the app). No other file is touched. */
(function (P) {
  'use strict';
  if (!P || !P.pages) return;
  const ID = 'share-web';
  const S = `.screen[data-page="${ID}"]`;
  const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const asset = (p) => (window.__assetURL ? window.__assetURL(p) : p);

  /* ---- server templates (copies of proto/share-web/*.html) ---- */
  const HEAD = `<!doctype html>
<html lang="{{lang}}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="color-scheme" content="dark">
<meta name="theme-color" content="#000000">
`;
  const CSS = `/* shared by theme.html, team.html, expired.html: keep the three copies identical */
:root{color-scheme:dark}
*{box-sizing:border-box;margin:0;padding:0}
html{background:#000;color:#fff;-webkit-text-size-adjust:100%;text-size-adjust:100%}
body{background:#000;color:#fff;font-family:-apple-system,BlinkMacSystemFont,"PingFang SC","Hiragino Sans GB","Microsoft YaHei","Helvetica Neue",Arial,sans-serif;line-height:1.4;-webkit-font-smoothing:antialiased}
a{color:inherit;text-decoration:none}
.pg{position:relative;min-height:100vh;min-height:100svh;display:flex;flex-direction:column;justify-content:flex-end;padding-top:max(180px,calc(100vh - 340px));overflow:hidden}
.cv{position:absolute;left:0;right:0;top:0;height:max(300px,calc(100vh - 218px));background:#1c1c1e}
.cv img{display:block;width:100%;height:100%;object-fit:cover}
.cv:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.35),rgba(0,0,0,0) 30%,rgba(0,0,0,0) 45%,#000 98%)}
.bd{position:relative;z-index:1;padding:0 20px calc(36px + env(safe-area-inset-bottom))}
.c{text-align:center}
h1{font-size:2rem;font-weight:800;letter-spacing:-.02em;line-height:1.12;overflow-wrap:anywhere;text-shadow:0 1px 14px rgba(0,0,0,.45)}
.c h1{font-size:1.75rem}
h1+.btn{margin-top:18px}
.m{font-size:.9375rem;color:#c7c7cc;margin:8px 0 18px;overflow-wrap:anywhere}
.btn{display:flex;align-items:center;justify-content:center;min-height:52px;border-radius:26px;padding:12px 20px;background:#fff;color:#000;font-size:1rem;font-weight:600;line-height:1.2;text-align:center}
.btn.g{background:#2c2c2e;color:#fff}
.gt{display:flex;align-items:center;justify-content:center;min-height:44px;margin-top:3px;font-size:.9375rem;color:#c7c7cc;text-align:center}
.btn:focus-visible,.gt:focus-visible,.wx a:focus-visible{outline:2px solid #fff;outline-offset:3px}
.btn:active{transform:scale(.97)}
.seat{display:flex;justify-content:center;margin:0 0 22px}
.seat>*{width:74px;height:74px;margin:0 -7px;border-radius:50%;box-shadow:0 0 0 4px #000;flex:0 0 auto}
.seat img{display:block;object-fit:cover;background:#2c2c2e}
.seat .ini{display:flex;align-items:center;justify-content:center;background:#2c2c2e;color:#fff;font-size:28px;font-weight:600}
.seat .me{display:flex;align-items:center;justify-content:center;background:#000;border:2px dashed #fff;font-size:22px;font-weight:700;animation:seat 2.2s ease-in-out infinite}
@keyframes seat{50%{transform:scale(1.07)}}
.wx{display:none;position:fixed;inset:0;z-index:20;background:rgba(0,0,0,.86)}
.wx:target{display:block}
.wx svg{position:absolute;top:10px;right:22px;width:92px;height:120px;fill:none;stroke:#fff;stroke-width:2.5;stroke-linecap:round;stroke-linejoin:round}
.wx p{position:absolute;top:140px;left:24px;right:24px;text-align:right;font-size:1.375rem;font-weight:700;line-height:1.3}
.wx a{position:absolute;left:20px;right:20px;bottom:calc(36px + env(safe-area-inset-bottom))}
/* expired / unknown / private: one page for all */
.ex{padding-top:0}
.ex .mid{flex:1;display:flex;flex-direction:column;justify-content:flex-end;padding:96px 20px 64px}
.ex .seat{opacity:.38;filter:grayscale(1)}
.ex .seat .ini{background:#c7c7cc}
.ex .seat .me{animation:none}
@media (prefers-reduced-motion:reduce){.seat .me{animation:none}.btn:active{transform:none}}
@media (min-width:760px){
.pg{flex-direction:row;align-items:center;justify-content:flex-end;padding:48px 0}
.cv{right:auto;bottom:0;width:52%;height:auto;min-height:0}
.cv:after{background:linear-gradient(90deg,rgba(0,0,0,0) 55%,#000)}
.bd{width:48%;padding:0 56px}
.bd>*{max-width:400px}
.c>*{margin-left:auto;margin-right:auto}
.wx{display:none!important}
.ex{flex-direction:column;justify-content:center}
.ex .mid{flex:0 0 auto;padding:48px 20px 40px}
.ex .bd{width:100%;max-width:440px;padding:0 20px}
}`;
  const WX = `<div class="wx" id="wx" role="dialog" aria-label="在浏览器打开"><svg viewBox="0 0 92 120" aria-hidden="true"><path d="M8 114C44 104 72 72 76 14"/><path d="M62 28L76 12 88 30"/></svg><p>右上角 → 在浏览器打开</p><a class="btn g" href="#">完成</a></div>`;
  const BODY = {
    theme: `<title>{{theme_title}} · 城瘾</title>
<meta name="description" content="{{theme_meta}}">
<link rel="canonical" href="{{page_url}}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="城瘾">
<meta property="og:url" content="{{page_url}}">
<meta property="og:title" content="{{theme_title}}">
<meta property="og:description" content="{{theme_meta}}">
{{#cover_url}}<meta property="og:image" content="{{cover_url}}">
<meta name="twitter:card" content="summary_large_image">
{{/cover_url}}<style>
@@CSS@@
</style>
</head>
<body>
<main class="pg">
{{#cover_url}}<div class="cv"><img src="{{cover_url}}" alt=""></div>{{/cover_url}}
<div class="bd">
<h1>{{theme_title}}</h1>
{{#theme_meta}}<p class="m">{{theme_meta}}</p>{{/theme_meta}}
<a class="btn" href="{{open_url}}">在城瘾中打开</a>
<a class="gt" href="{{download_url}}">下载城瘾</a>
</div>
</main>
@@WX@@
</body>
</html>
`,
    team: `<meta name="robots" content="noindex,nofollow">
<title>{{^is_full}}{{inviter_first_name}}邀请你加入小队{{/is_full}}{{#is_full}}小队已满{{/is_full}} · 城瘾</title>
<meta property="og:type" content="website">
<meta property="og:site_name" content="城瘾">
<meta property="og:title" content="{{^is_full}}{{inviter_first_name}}邀请你加入小队{{/is_full}}{{#is_full}}小队已满{{/is_full}}">
<meta property="og:description" content="{{theme_title}}{{#start_time}} · {{start_time}}{{/start_time}}">
{{#cover_url}}<meta property="og:image" content="{{cover_url}}">
<meta name="twitter:card" content="summary_large_image">
{{/cover_url}}<style>
@@CSS@@
</style>
</head>
<body>
<main class="pg">
{{#cover_url}}<div class="cv"><img src="{{cover_url}}" alt=""></div>{{/cover_url}}
<div class="bd c">
<div class="seat" aria-hidden="true">{{#members}}{{#photo_url}}<img src="{{photo_url}}" alt="">{{/photo_url}}{{^photo_url}}<span class="ini">{{initial}}</span>{{/photo_url}}{{/members}}{{^is_full}}<span class="me">你</span>{{/is_full}}</div>
{{^is_full}}<h1>{{inviter_first_name}}邀请你加入小队</h1>{{/is_full}}{{#is_full}}<h1>小队已满</h1>{{/is_full}}
<p class="m">{{theme_title}}{{#start_time}} · {{start_time}}{{/start_time}}</p>
{{^is_full}}<a class="btn" href="{{join_url}}">加入小队</a>{{/is_full}}{{#is_full}}<a class="btn" href="{{open_url}}">在城瘾中打开</a>{{/is_full}}
<a class="gt" href="{{download_url}}">下载城瘾</a>
</div>
</main>
@@WX@@
</body>
</html>
`,
    expired: `<meta name="robots" content="noindex,nofollow">
<title>城瘾</title>
<meta property="og:type" content="website">
<meta property="og:site_name" content="城瘾">
<meta property="og:title" content="城瘾">
<style>
@@CSS@@
</style>
</head>
<body>
<main class="pg ex">
<div class="mid c">
<div class="seat" aria-hidden="true"><span class="ini"></span><span class="ini"></span><span class="ini"></span><span class="me"></span></div>
<h1>邀请已过期</h1>
<p class="m">请对方重新发送</p>
</div>
<div class="bd"><a class="btn g" href="{{app_open_url}}">打开城瘾</a></div>
</main>
@@WX@@
</body>
</html>
`,
  };
  const file = (k) => (HEAD + BODY[k]).replace('@@CSS@@', CSS).replace('@@WX@@', WX);

  /* Mustache subset, as the server is expected to use it: {{name}} (HTML-escaped), {{#name}}…{{/name}} (shown when
     set; repeated for a list) and {{^name}}…{{/name}} (shown when missing or empty). */
  const SEC = /\{\{([#^])(\w+)\}\}([\s\S]*?)\{\{\/\2\}\}/g;
  function mu(t, v) {
    return t.replace(SEC, (m, k, n, inner) => {
      const x = v[n]; const empty = x == null || x === '' || x === false || (Array.isArray(x) && !x.length);
      if (k === '^') return empty ? mu(inner, v) : '';
      if (empty) return '';
      return Array.isArray(x) ? x.map((it) => mu(inner, Object.assign({}, v, it))).join('') : mu(inner, v);
    }).replace(/\{\{(\w+)\}\}/g, (m, n) => esc(v[n] == null ? '' : v[n]));
  }

  /* Fixed copy, zh-Hans → en (same table as proto/share-web/README.md). Longest first. */
  const COPY = [
    ['右上角 → 在浏览器打开', 'Tap ⋯ at the top right → Open in Browser'], ['邀请已过期', 'Invitation expired'], ['请对方重新发送', 'Ask for a new invitation'],
    ['在城瘾中打开', 'Open in Chein'], ['小队已满', 'Team is full'], ['邀请你加入小队', ' invited you to a team'], ['在浏览器打开', 'Open in Browser'],
    ['下载城瘾', 'Get Chein'], ['加入小队', 'Join the team'], ['打开城瘾', 'Open Chein'], ['完成', 'Done'], ['城瘾', 'Chein'], ['>你<', '>You<'],
  ];
  const toEn = (html) => COPY.reduce((s, [zh, en]) => s.split(zh).join(en), html);

  /* ---- sample values (prototype only; the server fills these from the theme / team) ---- */
  const IMG = { p16: 'assets/midlife-day.jpg', p8: 'assets/gameplay/cover-9914401.jpg', m1: 'assets/member/memoji-1.webp', m2: 'assets/member/memoji-2.webp', m3: 'assets/member/memoji-3.webp' };
  const LINK = { open: 'app:open', join: 'app:join', home: 'app:home', get: 'app:get' };
  function sample(state, en) {
    const wx = state === 'wechat';
    const base = { lang: en ? 'en' : 'zh-Hans', page_url: '', download_url: wx ? '#wx' : LINK.get, app_open_url: wx ? '#wx' : LINK.home };
    if (state === 'team' || state === 'team-full') {
      return Object.assign(base, {
        inviter_first_name: en ? 'Ayou' : '阿柚', theme_title: en ? 'Old Buildings, Year Clues' : '老建筑年份线索', start_time: en ? 'Sat 14:00' : '周六 14:00',
        cover_url: asset(IMG.p8), members: [{ photo_url: asset(IMG.m2) }, { photo_url: asset(IMG.m1) }, { photo_url: asset(IMG.m3) }],
        is_full: state === 'team-full', join_url: LINK.join, open_url: LINK.open,
      });
    }
    return Object.assign(base, {
      theme_title: en ? 'Old Buildings, Year Clues' : '老建筑年份线索', theme_meta: en ? 'Shanghai · 6 stops · 3.2 km · about 4 h' : '上海 · 6 站 · 3.2 公里 · 约 4 小时',
      cover_url: asset(IMG.p16), open_url: wx ? '#wx' : LINK.open,
    });
  }
  const KIND = { theme: 'theme', english: 'theme', wide: 'theme', wechat: 'theme', team: 'team', 'team-full': 'team', expired: 'expired', 'not-found': 'expired' };
  // expired and not-found get the same values (none): the page cannot know which one it is
  const doc = (state) => {
    const en = state === 'english' || (P.lang && P.lang() === 'en');
    const html = mu(file(KIND[state] || 'theme'), sample(state, en));
    return en ? toEn(html) : html;
  };

  const lock = '<svg class="u3sw-i" width="15" height="15" viewBox="0 0 24 24" aria-hidden="true"><rect x="6" y="11" width="12" height="9" rx="2.5"/><path d="M8.5 11V8a3.5 3.5 0 0 1 7 0v3"/></svg>';
  const label = (state) => ({ theme: '分享的主题网页', english: '分享的主题网页 · 英文', wechat: '分享的主题网页 · 微信里', wide: '分享的主题网页 · 电脑', team: '小队邀请网页', 'team-full': '小队邀请网页 · 已满', expired: '链接过期网页', 'not-found': '链接过期网页' }[state] || '网页');
  function render({ state }) {
    const src = esc(doc(state));
    if (state === 'wide') {
      return `<div class="u3sw-desk"><div class="u3sw-win"><div class="u3sw-bar"><i></i><i></i><i></i><span>${lock}城瘾</span></div>
        <div class="u3sw-vp"><iframe class="u3sw-f" title="${label(state)}" srcdoc="${src}"></iframe></div></div><p class="u3sw-cap">电脑浏览器 · 960 宽</p></div>`;
    }
    const en = state === 'english' || (P.lang && P.lang() === 'en');
    if (state === 'wechat') {
      // in-app browser of a chat app: its own bar on top (close, title, more), no address bar below
      return `<div class="u3sw-wxbar" aria-hidden="true"><span>✕</span><b>老建筑年份线索 · 城瘾</b><span>⋯</span></div><iframe class="u3sw-f u3sw-in" title="${label(state)}" srcdoc="${src}"></iframe>`;
    }
    return `<iframe class="u3sw-f" title="${label(state)}" srcdoc="${src}"></iframe><div class="u3sw-url" aria-hidden="true">${lock}${en ? 'Chein' : '城瘾'}</div>`;
  }

  // Links inside the page: the prototype stands in for what the phone would do.
  const GO = {
    [LINK.open]: () => P.run({ push: 'topic-detail' }), [LINK.join]: () => P.run({ push: 'team-detail' }),
    [LINK.home]: () => P.run({ tab: 'home' }), [LINK.get]: () => P.toast('前往 App Store'),
  };
  // Text size from the review panel = the browser's own text size (root font size), not a zoom of the frame
  const textSize = (fr) => { const d = fr.contentDocument; if (d && d.documentElement) d.documentElement.style.fontSize = ((parseFloat(getComputedStyle(document.documentElement).getPropertyValue('--ts')) || 1) * 100) + '%'; };
  function bind(root, ctx) {
    const f = root.querySelector('.u3sw-f'); if (!f) return;
    const a11y = document.getElementById('pp-a11y');
    if (a11y && !a11y.dataset.u3sw) { a11y.dataset.u3sw = '1'; a11y.addEventListener('click', () => setTimeout(() => document.querySelectorAll(`${S} .u3sw-f`).forEach(textSize), 0)); }
    const hook = () => {
      const d = f.contentDocument; if (!d || !d.body) return;
      textSize(f);
      if (ctx.state === 'wechat' && f.contentWindow) f.contentWindow.location.hash = 'wx';
      d.addEventListener('click', (e) => {
        const a = e.target.closest && e.target.closest('a[href]'); if (!a) return;
        const h = a.getAttribute('href'); e.preventDefault();
        // a srcdoc page resolves "#wx" against the prototype's own address, so set the fragment directly (the real page needs no script)
        if (h.charAt(0) === '#') { f.contentWindow.location.hash = h.slice(1); return; }
        (GO[h] || (() => P.toast(h)))();
      });
    };
    if (f.contentDocument && f.contentDocument.readyState === 'complete' && f.contentDocument.body && f.contentDocument.body.childElementCount) hook();
    else f.addEventListener('load', hook, { once: true });
  }

  P.page({
    id: ID, title: '分享链接网页', area: '分享', route: null,
    states: ['theme', 'team', 'team-full', 'expired', 'not-found', 'english', 'wide', 'wechat'],
    nav: false, large: false, sheets: {},
    render, bind,
  });
  P.parents[ID] = '';
  if (P.entryLabels) P.entryLabels[ID] = ['没装 App 的人点开分享链接', 'A shared link opened without the app'];
  if (P.review && !P.review[ID]) P.review[ID] = { kind: 'new', status: 'pending', date: '12-22', note: '分享链接网页（没装 App 的人看到）：主题 / 小队邀请 / 链接过期（过期、不存在、私密同一页）。服务端模板在 proto/share-web/' };
  P.stateNames = P.stateNames || {};
  Object.entries({ theme: '主题', team: '小队邀请', 'team-full': '小队已满', expired: '链接过期', 'not-found': '链接不存在（同过期）', english: 'English', wide: '电脑 · 960 宽', wechat: '微信里点按钮' })
    .forEach(([k, v]) => { if (!P.stateNames[k]) P.stateNames[k] = v; });
  const EN = window.__EN = window.__EN || {};
  Object.entries({
    分享链接网页: 'Shared link web page', 分享的主题网页: 'Shared theme web page', 小队邀请网页: 'Team invite web page', 链接过期网页: 'Expired link web page',
    '电脑浏览器 · 960 宽': 'Desktop browser · 960 wide', '前往 App Store': 'Opening the App Store', 微信里: 'in WeChat', 已满: 'full', 电脑: 'desktop', 英文: 'English',
    '没装 App 的人点开分享链接': 'A shared link opened without the app', 小队已满: 'Team full', 链接过期: 'Link expired', '链接不存在（同过期）': 'Unknown link (same as expired)', 微信里点按钮: 'Button tapped in WeChat',
  }).forEach(([k, v]) => { if (!EN[k]) EN[k] = v; });

  /* ---- prototype frame (scoped). The page itself carries all of its own styles. ---- */
  const css = `
#phone #stack > ${S}{background:#000!important;overflow:hidden}
${S} > .amb{display:none}
#phone.ts-big #stack > ${S}{zoom:1;width:100%;height:100%}
${S} .u3sw-f{position:absolute;left:0;top:0;width:100%;height:calc(100% - 68px);border:0;display:block;background:#000}
${S} .u3sw-f.u3sw-in{top:98px;height:calc(100% - 98px)}
${S} .u3sw-wxbar{position:absolute;left:0;right:0;top:54px;height:44px;display:flex;align-items:center;justify-content:space-between;padding:0 18px;background:#1c1c1e;color:#fff;font-size:17px;z-index:9}
${S} .u3sw-wxbar b{font-weight:600;font-size:16px}
${S} .u3sw-wxbar span{width:24px;text-align:center;font-weight:700}
${S} .u3sw-wxbar::before{content:"";position:absolute;left:0;right:0;bottom:100%;height:54px;background:#1c1c1e}
${S} .u3sw-i{stroke:currentColor;fill:none;stroke-width:1.8;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
${S} .u3sw-url{position:absolute;left:12px;right:12px;bottom:22px;height:46px;border-radius:23px;background:rgba(58,58,60,.86);-webkit-backdrop-filter:blur(20px);backdrop-filter:blur(20px);display:flex;align-items:center;justify-content:center;gap:6px;font-size:15px;color:#fff;z-index:9;pointer-events:none}
${S} .u3sw-desk{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:60px 0 40px}
${S} .u3sw-win{width:386px;border-radius:12px;overflow:hidden;background:#1c1c1e;box-shadow:0 0 0 .5px #38383a}
${S} .u3sw-bar{height:30px;display:flex;align-items:center;gap:5px;padding:0 10px;position:relative}
${S} .u3sw-bar i{width:8px;height:8px;border-radius:50%;background:#48484a}
${S} .u3sw-bar span{position:absolute;left:50%;transform:translateX(-50%);height:20px;padding:0 12px;border-radius:10px;background:#2c2c2e;display:flex;align-items:center;gap:4px;font-size:11px;color:#c7c7cc}
${S} .u3sw-bar .u3sw-i{width:11px;height:11px}
${S} .u3sw-vp{position:relative;width:386px;height:261px;overflow:hidden}
${S} .u3sw-vp .u3sw-f{width:960px;height:650px;transform:scale(.4021);transform-origin:0 0}
${S} .u3sw-cap{margin-top:12px;font-size:13px;color:#8e8e93}
@media (prefers-reduced-transparency:reduce){${S} .u3sw-url{background:#3a3a3c;-webkit-backdrop-filter:none;backdrop-filter:none}}
`;
  const st = document.createElement('style'); st.dataset.u3 = ID; st.textContent = css; document.head.appendChild(st);
})(window.Proto);
