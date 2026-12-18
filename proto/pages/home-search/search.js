/* home-search lane: search (/pages/search2/index), search-results (/pages/search2/result/index),
   search-map (/pages/searchmap/index) and city-picker (home city dropdown → native list).
   12-17 按小程序还原: search / search-results / search-map follow chengyinhub-xcx WXML/WXSS 1:1
   (cy-search pill, cy-btn ghost, cy-tabs chip, cy-empty art, cy-skeleton) — refs A22–A31. */
(function (P) {
  'use strict';
  const H = P.hs; const hs = H.data; const a = H.attrs; const esc = P.esc; const I = P.icon;
  const X = 'hsx-'; const K = H.K;

  /* ---------- mini-program component look-alikes shared by this lane (search + social) ---------- */
  const css = `
.${X}search{display:flex;align-items:center;gap:8px;min-height:44px;padding:0 12px;box-sizing:border-box;background:#3B3B3D;border-radius:999px;box-shadow:inset 0 0 0 1px rgba(255,255,255,.08);color:#A8A8A8}
.${X}search.filled{background:#1C1C1E}
.${X}search input{flex:1;min-width:0;height:44px;background:none;border:0;outline:none;color:#F8F8F8;font:14px var(--sys)}
.${X}search input::placeholder{color:#A3A3A5}
.${X}search .clr{flex:none;width:44px;height:44px;margin-right:-12px;display:flex;align-items:center;justify-content:center;background:none;border:0;cursor:pointer;color:#C7C7C7}
.${X}search .clr i{width:18px;height:18px;border-radius:50%;background:rgba(255,255,255,.16);display:flex;align-items:center;justify-content:center}
.${X}search .st{display:flex;flex-direction:column;align-items:center;font-size:11px;color:#A8A8A8;line-height:1.2}
.${X}spin{width:14px;height:14px;border:2px solid rgba(255,255,255,.16);border-top-color:#A8A8A8;border-radius:50%;animation:${X}spin .8s linear infinite;box-sizing:border-box}
@keyframes ${X}spin{to{transform:rotate(360deg)}}
.${X}ghost{display:inline-flex;align-items:center;justify-content:center;gap:6px;min-width:44px;min-height:44px;padding:0 4px;border:0;border-radius:12px;background:rgba(28,28,30,.82);color:#F8F8F8;font:600 12px var(--sys);cursor:pointer;flex:none}
.${X}ghost.wide{width:100%;padding:8px 20px;font:700 14px/1.6 var(--sys)}
.${X}ghost:active,.${X}pressable:active{opacity:.88}
.${X}primary{display:flex;align-items:center;justify-content:center;width:100%;min-height:44px;border:0;border-radius:12px;background:#F8F8F8;color:#000;font:700 14px var(--sys);cursor:pointer}
.${X}empty{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:24px 16px}
.${X}empty.fill{flex:1;min-height:420px}
.${X}empty .art{position:relative;width:180px;height:173px;margin-bottom:12px}
.${X}empty.lg .art{width:260px;height:250px}
.${X}empty .art img{position:absolute}
.${X}empty .art .bg{left:0;top:0;width:100%;height:100%}
.${X}empty .art .fg{left:21.17%;top:14%;width:57.8%;height:72%}
.${X}empty .gl{width:120px;height:90px;display:flex;align-items:center;justify-content:center;color:#A8A8A8}
.${X}empty b{font:600 14px var(--sys);color:#F8F8F8}
.${X}empty.lg b{font-size:18px}
.${X}empty p{margin:8px 0 0;font-size:14px;color:#C7C7C7}
.${X}empty .xcta{margin-top:16px;min-height:44px;padding:0 20px;border-radius:12px;background:#F8F8F8;color:#000;font:700 14px var(--sys);border:0;cursor:pointer}
.${X}empty .rt{margin-top:16px;min-height:44px;padding:0 24px;border-radius:999px;border:0;background:#F8F8F8;color:#000;font:700 14px var(--sys);cursor:pointer}
.${X}sk .bar{background:linear-gradient(90deg,#191919 25%,#242424 37%,#191919 63%);background-size:400% 100%;animation:${X}sk 1.4s ease infinite;border-radius:8px}
@keyframes ${X}sk{0%{background-position:100% 0}100%{background-position:-100% 0}}
@media (prefers-reduced-motion: reduce){.${X}sk .bar,.${X}spin{animation:none}}
.${X}sk{padding:12px 16px}
.${X}sk .ln{height:14px;margin-top:8px}.${X}sk .ln:first-child{margin-top:0}
.${X}sk .feed{overflow:hidden;margin-bottom:16px;border-radius:16px;background:#0A0A0B}
.${X}sk .feed .cv{height:180px;border-radius:0}
.${X}sk .feed .cp{padding:16px}
.${X}sk .meta{display:flex;gap:8px;margin-top:12px}
.${X}sk .chip{width:60px;height:24px;border-radius:999px}.${X}sk .chip.s{width:44px}
.${X}sk .hero{height:260px;border-radius:0;margin:0 -16px 12px}
.${X}sk .gap{height:16px}
.${X}sk .card{margin-bottom:16px}.${X}sk .card .cv{height:160px;border-radius:12px;margin-bottom:12px}
.${X}sk .row{display:flex;gap:12px;align-items:center;margin-bottom:16px}.${X}sk .row .av{width:40px;height:40px;border-radius:50%;flex:none}.${X}sk .row>div{flex:1}
.${X}sk .post{display:flex;gap:12px;margin-bottom:20px}.${X}sk .post .av{width:36px;height:36px;border-radius:50%;flex:none}.${X}sk .post>div{flex:1}.${X}sk .post .md{height:232px;margin-top:8px}.${X}sk .post .acts{display:flex;gap:16px;margin-top:10px}.${X}sk .post .acts i{width:40px;height:18px}
.${X}sk .map{margin-bottom:16px;border-radius:16px;overflow:hidden;background:#0A0A0B}.${X}sk .map .cv{height:260px;border-radius:0}.${X}sk .map .cp{padding:12px 16px}
.${X}w70{width:70%}.${X}w40{width:40%}.${X}w85{width:85%}.${X}w60{width:60%}.${X}w35{width:35%}
.${X}ierr{display:flex;align-items:center;gap:8px;margin:12px 0 0;padding:10px 12px;border-radius:12px;background:#0A0A0B;border:.5px solid rgba(255,255,255,.16);font-size:12px;color:#C7C7C7}
.${X}ierr span{flex:1}
.${X}ierr button{background:none;border:0;color:#F8F8F8;font:600 12px var(--sys);min-height:44px;cursor:pointer}

/* search2/index */
.screen[data-page="search"] .${X}wp{padding:0 12px}
.${X}sousuo{display:flex;align-items:center;gap:12px}
.${X}sousuo .${X}search{flex:1;min-width:0}
.${X}sousuo .${X}ghost img{width:16px;height:16px;margin-right:4px}
.${X}hk{margin:32px 0}
.${X}gt{font:700 14px var(--sys);color:#F8F8F8;margin-bottom:15px;display:flex;justify-content:space-between;align-items:center}
.${X}gt .clr{font:400 12px var(--sys);color:#A8A8A8;background:none;border:0;cursor:pointer;min-height:24px}
.${X}cont{display:flex;flex-wrap:wrap}
.${X}cont .li{font:12px var(--sys);color:#F8F8F8;min-height:44px;margin:0 10px 10px 0;display:flex;align-items:center;justify-content:center;padding:0 12px;box-sizing:border-box;border-radius:12px;border:.5px solid rgba(255,255,255,.16);background:none;cursor:pointer}
.${X}types{margin-bottom:32px}
.${X}types .list{display:flex;flex-wrap:wrap}
.${X}types .li{width:50%;box-sizing:border-box;cursor:pointer}
.${X}types .item{margin:6px;background:#0A0A0B;padding:5px;border-radius:8px;font:700 12px var(--sys);display:flex;align-items:center}
.${X}types .li.active .item{background:#1C1C1E}
.${X}types .icon{width:34px;height:36px;flex:none;margin-right:10px;display:flex;align-items:center;justify-content:center;color:#F8F8F8}
.${X}actions{margin-top:24px}

/* search2/result */
.screen[data-page="search-results"] .${X}rs{margin:0 16px}
.screen[data-page="search-results"] .${X}main{padding:0 16px;display:flex;flex-direction:column;min-height:640px}
.${X}tabs{display:flex;gap:8px;overflow-x:auto;scrollbar-width:none;padding:7px 0;margin-top:12px;white-space:nowrap}
.${X}tabs::-webkit-scrollbar{display:none}
.${X}tabs button{flex:none;height:30px;padding:0 12px;border-radius:999px;border:0;background:#1C1C1E;color:#C7C7C7;font:600 12px var(--sys);cursor:pointer}
.${X}tabs button.on{background:#F8F8F8;color:#000}
.${X}rlist{display:flex;flex-direction:column;gap:12px;margin-top:12px;padding-bottom:48px}
.${X}fly{animation:${X}fly .42s cubic-bezier(.2,.9,.3,1.1) both}
@keyframes ${X}fly{from{opacity:0;transform:translateY(16px)}to{opacity:1;transform:none}}
@media (prefers-reduced-motion: reduce){.${X}fly{animation:none}}
.${X}rc{min-height:76px;display:flex;align-items:center;gap:12px;padding:12px;border:.5px solid rgba(255,255,255,.16);border-radius:12px;background:#0A0A0B;box-sizing:border-box;cursor:pointer}
.${X}rc .cv{flex:none;width:60px;height:60px;border-radius:8px;background:#141416;object-fit:cover;display:flex;align-items:center;justify-content:center;color:#A8A8A8}
.${X}rc .bd{flex:1;min-width:0}
.${X}rc .ty{color:#C7C7C7;font-size:10px;line-height:1.2}
.${X}rc .tt{margin-top:2px;color:#F8F8F8;font:600 16px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${X}rc .dt{margin-top:3px;color:#A8A8A8;font-size:11px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${X}tags{display:flex;gap:4px;margin-top:8px;overflow:hidden}
.${X}tags i{flex:none;font-style:normal;max-width:75px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;padding:1px 8px;border-radius:999px;background:#141416;color:#C7C7C7;font-size:10px}
.${X}rc .ar{flex:none;color:#A8A8A8;display:flex}
.${X}tpl{position:relative;display:block;height:150px;overflow:hidden;border-radius:20px;background:linear-gradient(160deg,#5B6670,#2A2F35);cursor:pointer}
.${X}tpl img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.${X}tpl .sh{position:absolute;left:0;right:0;bottom:0;height:88%;background:linear-gradient(180deg,rgba(48,48,48,0),rgba(48,48,48,.5) 45%,rgba(58,58,58,.85))}
.${X}tpl .tg{position:absolute;left:12px;top:12px;padding:3px 8px;border-radius:999px;font:700 11px/1.5 var(--sys);background:rgba(255,255,255,.92);color:#141414}
.${X}tpl .bd{position:absolute;left:0;right:0;bottom:0;padding:0 16px 16px}
.${X}tpl .tt{font:800 20px/1.25 var(--sys);color:#fff;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${X}tpl .tpf{margin-top:8px;display:flex;align-items:center;justify-content:space-between;gap:8px}
.${X}tpl .tpm{flex:1;min-width:0;font-size:11px;color:rgba(255,255,255,.72);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${X}tpl .bt{flex:none;height:38px;line-height:38px;padding:0 16px;border-radius:999px;font:700 14px var(--sys);background:#141414;color:#fff}
.${X}pg{display:flex;flex-direction:column;gap:12px;padding:16px 0;color:#C7C7C7}
.${X}pg .end{text-align:center;font-size:11px}
.${X}pg .${X}ghost:disabled{opacity:.5}

/* searchmap */
.screen[data-page="search-map"] .${X}map{position:absolute;inset:0;overflow:hidden;background:#000}
.${X}map{cursor:grab}
.${X}map svg.base{position:absolute;left:-20%;top:-10%;width:140%;height:120%;transition:transform .35s var(--spring)}
.${X}so{position:absolute;left:0;right:0;top:50px;z-index:6;display:flex;align-items:center;gap:8px;height:44px;padding:0 16px 0 10px}
.${X}so .bk{flex:none;width:44px;height:44px;display:flex;align-items:center;justify-content:center;background:none;border:0;cursor:pointer;color:#F8F8F8}
.${X}so .bk i{width:32px;height:32px;border-radius:50%;display:flex;align-items:center;justify-content:center;background:rgba(28,28,30,.82);border:.5px solid rgba(255,255,255,.08)}
.${X}so .${X}search{flex:1;min-width:0}
.${X}locerr{position:absolute;left:16px;right:16px;top:104px;z-index:6;display:flex;align-items:center;justify-content:space-between;gap:8px;padding:0 12px 0 12px;background:#0A0A0B;border:.5px solid rgba(255,255,255,.16);border-radius:12px;color:#C7C7C7;font-size:11px}
.${X}locerr button{flex:none;min-height:44px;padding:0 8px;display:flex;align-items:center;background:none;border:0;color:#F8F8F8;font:600 11px var(--sys);cursor:pointer}
.${X}locbtn{position:absolute;right:16px;bottom:72px;z-index:5;width:44px;height:44px;border-radius:50%;background:#0A0A0B;border:0;color:#F8F8F8;font:11px var(--sys);cursor:pointer}
.${X}listbtn{position:absolute;left:50%;transform:translateX(-50%);bottom:32px;z-index:5;display:flex;align-items:center;gap:4px;background:#0A0A0B;color:#F8F8F8;font:12px var(--sys);padding:12px 24px;min-height:44px;box-sizing:border-box;border:.5px solid rgba(255,255,255,.16);border-radius:999px;white-space:nowrap;cursor:pointer}
.${X}listbtn.err{color:#E5484D;border-color:#E5484D}
.${X}listbtn.loading{color:#A8A8A8}
.${X}listbtn small{color:#A8A8A8;font-size:12px}
.${X}listbtn .${X}spin{border-color:currentColor;border-top-color:transparent}
.${X}moff{position:absolute;left:16px;right:16px;top:100px;z-index:6}
.${X}mk{position:absolute;transform:translate(-50%,-100%);width:30px;height:36px;border:0;background:none;padding:0;cursor:pointer;z-index:3}
.${X}mk img{width:30px;height:36px;display:block}
.${X}mk .co{position:absolute;left:50%;bottom:40px;transform:translateX(-50%);white-space:nowrap;padding:4px 8px;border-radius:8px;background:#0A0A0B;color:#F8F8F8;font-size:11px;display:none}
.${X}mk.sel .co{display:block}
.${X}me{position:absolute;left:48%;top:56%;width:14px;height:14px;border-radius:50%;background:#2F7CF6;border:2px solid #fff;z-index:2}
.${X}swiper{display:flex;overflow-x:auto;scroll-snap-type:x mandatory;margin:0 16px 12px;scrollbar-width:none;gap:16px}
.${X}swiper::-webkit-scrollbar{display:none}
.${X}swiper>div{flex:none;width:100%;scroll-snap-align:start}
.${X}dots{display:flex;justify-content:center;gap:6px;margin-bottom:8px}.${X}dots i{width:6px;height:6px;border-radius:50%;background:rgba(255,255,255,.3)}.${X}dots i.on{background:#F8F8F8}
.${X}item{padding:8px;box-sizing:border-box;background:#0A0A0B;border-radius:12px;border:.5px solid rgba(255,255,255,.16)}
.${X}item .pic{height:175px;background:#141416;border-radius:8px;position:relative;overflow:hidden}
.${X}item .pic img{width:100%;height:100%;object-fit:cover;border-radius:8px;cursor:pointer}
.${X}item .cat{position:absolute;left:8px;top:8px;z-index:1}
.${X}item .tgs{position:absolute;bottom:8px;right:4px;display:flex;gap:4px}
.${X}tag{display:inline-flex;align-items:center;height:20px;padding:0 8px;border-radius:999px;background:rgba(0,0,0,.56);color:#F8F8F8;font-size:10px}
.${X}item .txt{padding:8px 8px 0;cursor:pointer}
.${X}item .tit{font:700 16px var(--sys);color:#F8F8F8;border-bottom:1px solid rgba(255,255,255,.16);margin-top:4px;padding-bottom:8px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${X}item .as{margin-top:4px;color:#C7C7C7;font-size:11px}
.${X}item .meta{margin-top:8px;display:flex;flex-direction:column;gap:4px;padding-bottom:4px}
.${X}item .mr{display:flex;align-items:center;gap:4px;color:#A8A8A8;font-size:11px}
.${X}selcta{display:flex;gap:12px;margin:16px 16px 16px}
.${X}selcta>*{flex:1}
.${X}sync{display:block;margin:0 16px 8px;font-size:11px;color:#A8A8A8}
`;
  const st = document.createElement('style'); st.id = X + 'style'; st.textContent = css; document.head.appendChild(st);

  // cy-search
  H.xSearch = (o) => `<div class="${X}search${o.value ? ' filled' : ''}"${o.cls ? '' : ''}>${I('search', 16)}<input ${o.attr || ''} type="text" enterkeyhint="search" value="${esc(o.value || '')}" placeholder="${esc(o.ph)}" aria-label="${esc(o.ph)}">${o.loading ? `<span class="st" role="status" aria-label="搜索中">搜索中<span class="${X}spin"></span></span>` : ''}<button class="clr" data-xclr aria-label="清除搜索内容"${o.value ? '' : ' hidden'}><i>${I('xmark', 9)}</i></button></div>`;
  // cy-empty (kind="empty" → two-layer art; other kinds → glyph)
  H.xEmpty = (o) => `<div class="${X}empty${o.lg === false ? '' : ' lg'}${o.fill ? ' fill' : ''}" role="status">${o.glyph ? `<div class="gl">${I(o.glyph, 32)}</div>` : o.art === false ? '' : `<div class="art" aria-hidden="true"><img class="bg" src="assets/xcx/empty_state_bg.svg" alt=""><img class="fg" src="assets/xcx/empty_state_figure.svg" alt=""></div>`}<b>${esc(o.title)}</b>${o.sub ? `<p>${esc(o.sub)}</p>` : ''}${o.cta ? `<button class="xcta"${a(o.on || { back: '' })}>${esc(o.cta)}</button>` : ''}</div>`;
  // cy-error load-failure
  H.xError = (o) => `<div class="${X}empty${o.lg === false ? '' : ' lg'}${o.fill ? ' fill' : ''}" role="alert">${o.art ? `<div class="art" aria-hidden="true"><img class="bg" src="assets/xcx/empty_state_bg.svg" alt=""><img class="fg" src="assets/xcx/empty_state_figure.svg" alt=""></div>` : ''}<b>${esc(o.title)}</b>${o.sub ? `<p>${esc(o.sub)}</p>` : ''}<button class="rt"${a(o.on || { busy: '', 'busy-then': { state: 'normal' } })}>重试</button></div>`;
  // cy-inline-error
  H.xInline = (title, action, on) => `<div class="${X}ierr" role="alert">${I('wifioff', 14)}<span>${esc(title)}</span>${action ? `<button${a(on || { busy: '', 'busy-then': { state: 'normal' } })}>${esc(action)}</button>` : ''}</div>`;
  // cy-skeleton
  const bar = (c, s) => `<div class="bar ${c || ''}"${s ? ` style="${s}"` : ''}></div>`;
  H.xSk = (type, n) => {
    const rep = (h) => Array.from({ length: n || 3 }, () => h).join('');
    let h;
    if (type === 'feed-card') h = rep(`<div class="feed">${bar('cv')}<div class="cp">${bar(`ln ${X}w70`)}${bar('ln')}${bar(`ln ${X}w85`)}<div class="meta">${bar('chip')}${bar('chip s')}</div></div></div>`);
    else if (type === 'detail') h = `${bar('hero')}${bar(`ln ${X}w70`)}${bar(`ln ${X}w40`)}<div class="gap"></div>${bar('ln')}${bar('ln')}${bar(`ln ${X}w85`)}`;
    else if (type === 'card') h = rep(`<div class="card">${bar('cv')}${bar(`ln ${X}w60`)}${bar(`ln ${X}w35`)}</div>`);
    else if (type === 'map-card') h = rep(`<div class="map">${bar('cv')}<div class="cp">${bar(`ln ${X}w60`)}${bar(`ln ${X}w40`)}</div></div>`);
    else if (type === 'post-card') h = rep(`<div class="post">${bar('av')}<div>${bar(`ln ${X}w40`)}${bar('ln')}${bar(`ln ${X}w70`)}${bar('md')}<div class="acts">${bar('', 'width:40px;height:18px')}${bar('', 'width:40px;height:18px')}${bar('', 'width:40px;height:18px')}</div></div></div>`);
    else h = rep(`<div class="row">${bar('av')}<div>${bar(`ln ${X}w60`)}${bar(`ln ${X}w85`)}</div></div>`);
    return `<div class="${X}sk" role="status" aria-label="加载中">${h}</div>`;
  };
  // the cy-search clear button (any page of this lane)
  document.addEventListener('click', (e) => {
    const c = e.target.closest('[data-xclr]'); if (!c) return;
    const box = c.closest('.' + X + 'search'); const inp = box.querySelector('input');
    inp.value = ''; c.hidden = true; box.classList.remove('filled'); inp.focus(); inp.dispatchEvent(new Event('input', { bubbles: true }));
  });
  document.addEventListener('input', (e) => {
    const box = e.target.closest && e.target.closest('.' + X + 'search'); if (!box) return;
    const c = box.querySelector('[data-xclr]'); if (c) c.hidden = !e.target.value; box.classList.toggle('filled', !!e.target.value);
  });

  /* ======================= search (pages/search2/index) ======================= */
  const kwLi = (w) => `<button class="li"${a({ hskw: w })} aria-label="搜索${esc(w)}">${esc(w)}</button>`;
  const goSearch = (kw, extra) => {
    kw = (kw || '').trim();
    if (kw) { hs.history = [kw].concat(hs.history.filter((h) => h !== kw)).slice(0, 10); H.lastKeyword = kw; }
    P.nav.push('search-results', Object.assign({ keyword: kw, auto: true }, extra || {}), 'loading');
  };
  H.goSearch = goSearch;
  P.page({
    id: 'search', title: '搜索', area: '首页', route: '/pages/search2/index',
    // categoryList 为空时整块「类别」隐藏(A22–A24 实拍都没有类别);有类别 / 加载中 / 失败时才出现
    states: ['normal', 'no-history', 'categories', 'loading', 'error'],
    refs: { normal: 'A22-search2-before', 'no-history': 'A24-search2-nocategory' },
    nav: { title: '' },
    render: ({ state, params }) => {
      if (state !== 'no-history' && !hs.history.length) hs.history = ['外滩', '夜行'];
      const hist = state === 'no-history' ? [] : hs.history;
      let types = '';
      if (state === 'loading') types = H.xSk('card', 2);
      else if (state === 'error') types = H.xError({ title: '类别加载失败', sub: '网络开小差了，请稍后重试', lg: false });
      else if (state === 'categories') types = `<div class="list">${hs.categories.map((c) => `<div class="li" data-hscat="${esc(c.n)}" role="button" aria-label="搜索类别${esc(c.n)}"><div class="item"><span class="icon">${I(c.i, 20)}</span><span>${esc(c.n)}</span></div></div>`).join('')}</div>`;
      return `<div class="lt">搜索</div>
        <div class="${X}wp">
          <div class="${X}sousuo">${H.xSearch({ value: params.keyword || '', ph: '搜索主题、活动、俱乐部、商家', attr: 'data-hss="kw"' })}<button class="${X}ghost" data-sheet="hs-filter" data-full aria-label="筛选"><img src="assets/xcx/icon_cat.png" alt="">筛选</button></div>
          <div class="${X}hk" data-hss="hist"${hist.length ? '' : ' hidden'}><div class="${X}gt"><span>搜索历史</span><button class="clr" data-hss="clearhist" aria-label="清空搜索历史">清空</button></div><div class="${X}cont" data-hss="histlist">${hist.map(kwLi).join('')}</div></div>
          <div class="${X}hk"><div class="${X}gt">推荐搜索</div><div class="${X}cont">${hs.hot.map(kwLi).join('')}</div></div>
          ${types ? `<div class="${X}types"><div class="${X}gt">类别</div>${types}</div>` : ''}
          <div class="${X}actions"><button class="${X}ghost wide" data-push="search-map">${I('gps', 16)}在地图上找</button></div>
        </div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'no-history') hs.history = [];
      const input = root.querySelector('[data-hss="kw"]');
      input.addEventListener('input', () => { H.lastKeyword = input.value; });
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter') goSearch(input.value); });
      root.addEventListener('click', (e) => {
        if (e.target.closest('[data-hss="clearhist"]')) { hs.history = []; root.querySelector('[data-hss="hist"]').hidden = true; return; }
        const k = e.target.closest('[data-hskw]'); if (k) { input.value = k.dataset.hskw; goSearch(k.dataset.hskw); return; }
        const c = e.target.closest('[data-hscat]'); if (c) { root.querySelectorAll('[data-hscat]').forEach((x) => x.classList.toggle('active', x === c)); goSearch('', { category: c.dataset.hscat }); }
      });
    },
  });

  /* ======================= search-results (pages/search2/result/index) ======================= */
  const COVER = 'assets/xcx/route_city_cover.jpg';
  // A25 / A26 实拍数据
  const R_TOPIC = { type: 'topic', label: '主题', id: 't1', title: '城市线索路线', detail: '外滩 · 2小时', tags: ['建筑', '夜行'], img: COVER, on: { push: 'topic-detail', params: { id: 't1' } } };
  const R_ACT = { type: 'activity', label: '活动', id: 'a1', title: '外滩夜行', detail: '08.01 · 19:00', tags: ['限时'], img: COVER, on: { push: 'activity-detail', params: { id: 'a1' } } };
  // 其余类型(无实拍):按 utils/discover-search.js decorateItem 的字段与卡片分支
  const R_MORE = [
    { type: 'post', label: '帖文', id: 'p1', title: '昨晚的外滩夜行路线太好玩了，第三个线索在老码头。', detail: '公开帖文', tags: [], img: 'assets/fe-night.jpg', on: { push: 'square', params: { id: 'p1' } } },
    { type: 'club', label: '俱乐部', id: 'c1', title: '外滩夜行俱乐部', detail: '上海', tags: ['夜行'], img: '', icon: 'people', on: { push: 'club-detail', params: { id: 'c1' } } },
    { type: 'merchant', label: '商家', id: 'm1', title: '河畔咖啡', detail: '静安区南苏州路 1247 号', tags: ['咖啡'], img: 'assets/home-search/mer1.jpg', on: { push: 'poi-detail', params: { id: 'm1' } } },
    { type: 'gameTemplate', tpl: true, label: '玩法', id: 't6', title: '城市相机', detail: '2-6人 · 2小时', img: 'assets/city-camera.jpg', on: { push: 'template-detail', params: { id: 't6' } } },
  ];
  const TAB_OF = { topic: 'topic', topicTemplate: 'topic', activity: 'activity', post: 'post', club: 'club', merchant: 'merchant', gameTemplate: 'gameTemplate' };
  const TAB_LABEL = { topic: '主题', activity: '活动', post: '帖文', club: '俱乐部', merchant: '商家', gameTemplate: '玩法' };
  const resultsFor = (state) => {
    if (state === 'single') return [R_TOPIC];
    if (state === 'normal' || state === 'load-more-error') return [Object.assign({}, R_TOPIC, { tags: ['建筑'] }), R_ACT];
    if (state === 'all-types' || state === 'club-denied') return [R_TOPIC, R_ACT].concat(R_MORE).filter((r) => state !== 'club-denied' || r.type !== 'club');
    return [];
  };
  // resultTabs():全部 + 本次请求的每一组「名字 条数」(条数为 0 也列出,见 A27)
  const tabsFor = (state, res) => {
    if (state === 'loading') return [['all', '全部']];
    const groups = state === 'empty' ? ['topic', 'activity', 'club', 'merchant'] : state === 'all-types' || state === 'club-denied' ? ['topic', 'activity', 'post', 'club', 'merchant', 'gameTemplate'].filter((g) => state !== 'club-denied' || g !== 'club') : ['topic', 'activity'].filter((g) => res.some((r) => TAB_OF[r.type] === g));
    return [['all', '全部']].concat(groups.map((g) => [g, TAB_LABEL[g] + ' ' + res.filter((r) => TAB_OF[r.type] === g).length]));
  };
  const rcard = (r, i) => {
    const d = `animation-delay:${i < 5 ? i * 40 : 200}ms`;
    if (r.tpl) return `<div class="${X}fly" style="${d}"><div class="${X}tpl ${X}pressable"${a(r.on)} role="button" aria-label="查看${esc(r.label)}：${esc(r.title)}"><img src="${r.img}" alt=""><div class="sh"></div><div class="tg">${esc(r.label)}</div><div class="bd"><div class="tt">${esc(r.title)}</div><div class="tpf"><div class="tpm">${esc(r.detail)}</div><div class="bt">查看</div></div></div></div></div>`;
    return `<div class="${X}fly" style="${d}"><div class="${X}rc ${X}pressable"${a(r.on)} role="button" aria-label="查看${esc(r.label)}：${esc(r.title)}">${r.img ? `<img class="cv" src="${r.img}" alt="">` : `<span class="cv">${I(r.icon || 'map', 20)}</span>`}<div class="bd"><div class="ty">${esc(r.label)}</div><div class="tt">${esc(r.title)}</div><div class="dt">${esc(r.detail)}</div>${r.tags && r.tags.length ? `<div class="${X}tags">${r.tags.map((t) => `<i>${esc(t)}</i>`).join('')}</div>` : ''}</div><span class="ar">${I('arrowr', 12)}</span></div></div>`;
  };
  P.page({
    id: 'search-results', title: '搜索结果', area: '首页', route: '/pages/search2/result/index',
    states: ['normal', 'single', 'all-types', 'loading', 'empty', 'error', 'load-more-error', 'club-denied'],
    refs: { normal: 'A26-result-multi', single: 'A25-result-image', loading: 'A28-result-loading', empty: 'A27-result-empty' },
    nav: { title: '' },
    render: ({ state, params }) => {
      const kw = params.keyword != null && params.keyword !== '' ? params.keyword : (state === 'empty' ? 'zzz' : '路线');
      const res = resultsFor(state);
      const tabs = tabsFor(state, res);
      let body = '';
      if (state === 'loading') body = H.xSk('feed-card', 3).replace(`class="${X}sk"`, `class="${X}sk" style="padding:12px 0"`);
      else if (state === 'error') body = H.xError({ title: '没能完成搜索', sub: '网络开小差了，请稍后重试', fill: true });
      else if (state === 'empty') body = H.xEmpty({ title: '没有找到', fill: true });
      else {
        body = (state === 'club-denied' ? H.xInline('当前身份不能搜索俱乐部') : '') +
          `<div class="${X}rlist" data-hsr="list">${res.map(rcard).join('')}</div>`;
        if (state === 'all-types' || state === 'load-more-error') {
          body = (state === 'load-more-error' ? body.replace(`<div class="${X}rlist"`, `${H.xInline('这一页没有加载出来', '重试本页', { state: 'all-types' })}<div class="${X}rlist"`) : body) +
            `<div class="${X}pg">${state === 'load-more-error' ? '' : `<button class="${X}ghost wide" style="background:#1C1C1E" data-hsr="more">加载更多</button>`}<button class="${X}ghost wide" data-hsr="again">重新搜索</button></div>`;
        }
      }
      return `<div class="${X}rs">${H.xSearch({ value: kw, ph: '搜索主题、活动、帖文、俱乐部、商家', loading: state === 'loading', attr: 'data-hsr="kw"' })}</div>
        <div class="${X}main"><div class="${X}tabs" role="tablist" data-hsr="tabs">${tabs.map(([k, l], i) => `<button role="tab" class="${i ? '' : 'on'}" data-k="${k}">${esc(l)}</button>`).join('')}</div>${body}</div>`;
    },
    bind: (root, ctx) => {
      const input = root.querySelector('[data-hsr="kw"]');
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter') { const v = input.value.trim(); ctx.params.keyword = v; if (v) hs.history = [v].concat(hs.history.filter((h) => h !== v)).slice(0, 10); ctx.params.auto = true; P.nav.setState('loading'); } });
      if (ctx.state === 'loading' && ctx.params.auto) { delete ctx.params.auto; const v = (ctx.params.keyword || '').toLowerCase(); setTimeout(() => root.isConnected && P.nav.setState(/^(zzz|xyz|无)/.test(v) ? 'empty' : 'normal'), 900); }
      const list = root.querySelector('[data-hsr="list"]');
      let shown = resultsFor(ctx.state);
      root.querySelector('[data-hsr="tabs"]').addEventListener('click', (e) => {
        const b = e.target.closest('button'); if (!b || !list) return;
        root.querySelectorAll('[data-hsr="tabs"] button').forEach((x) => x.classList.toggle('on', x === b));
        const arr = shown.filter((r) => b.dataset.k === 'all' || TAB_OF[r.type] === b.dataset.k); list.innerHTML = arr.map(rcard).join('');
      });
      const more = root.querySelector('[data-hsr="more"]');
      if (more) more.addEventListener('click', () => { more.disabled = true; more.textContent = '加载中'; setTimeout(() => { if (!root.isConnected) return; more.outerHTML = `<span class="end">没有更多了</span>`; }, 800); });
      const again = root.querySelector('[data-hsr="again"]'); if (again) again.addEventListener('click', () => { ctx.params.auto = true; P.nav.setState('loading'); });
    },
  });

  /* ======================= search-map (pages/searchmap/index) ======================= */
  // marker icon = /pages/searchmap/images/icon_map*.png → drawn as an inline pin (no network)
  const pin = (m) => `<svg width="30" height="36" viewBox="0 0 30 36" aria-hidden="true"><path d="M15 35s12-11.6 12-20A12 12 0 0 0 3 15c0 8.4 12 20 12 20z" fill="${m ? '#F8F8F8' : '#E5484D'}" stroke="#000" stroke-opacity=".35"/><circle cx="15" cy="15" r="5" fill="${m ? '#0A0A0B' : '#fff'}"/></svg>`;
  const actItem = (it) => `<div class="${X}item"><div class="pic"><span class="cat"><span class="${X}tag">${esc(it.label || '活动节点')}</span></span><img src="${it.img}" alt="" role="button" aria-label="打开活动详情"${a({ push: it.merchant ? 'poi-detail' : 'activity-detail', params: { id: it.id } })}><div class="tgs">${it.tags.map((t) => `<span class="${X}tag">${esc(t)}</span>`).join('')}</div></div>
      <div class="txt"${a({ push: it.merchant ? 'poi-detail' : 'activity-detail', params: { id: it.id } })}><div class="tit">${esc(it.name)}</div>${it.topicId ? '<div class="as">关联主题路线</div>' : ''}<div class="meta"><div class="mr" data-hs="addr" data-name="${esc(it.name)}" data-addr="${esc(it.address)}" role="button" aria-label="在地图中打开 ${esc(it.address)}">${I('pin', 12)}<span>${esc(it.address || '位置暂未提供')}</span></div><div class="mr">${I('clock', 12)}<span>${esc(it.start)} - ${esc(it.end)}</span></div></div></div></div>`;
  const CAP = { loading: '附近活动', error: '加载失败，点这里重试', empty: '这一带还没有活动' };
  P.page({
    id: 'search-map', title: '地图找活动', area: '首页', route: '/pages/searchmap/index', nav: false,
    states: ['normal', 'loading', 'empty', 'error', 'no-permission', 'offline'],
    refs: { normal: 'A31-searchmap-summary', 'no-permission': 'A30-searchmap-noloc' },
    sheets: {
      list: ({ state }) => {
        const pts = hs.mapPoints; const ls = listState(state);
        let body;
        if (ls === 'error') body = H.xError({ title: '活动加载失败', sub: '网络开小差了，请稍后重试', lg: false, on: { close: '', state: 'normal' } });
        else if (ls === 'empty') body = H.xEmpty({ title: '这一带还没有活动', art: false, lg: false });
        else if (ls === 'loading') body = H.xSk('map-card', 3);
        else body = `<div class="${X}swiper" data-hsm="swipe">${pts.map((p) => `<div>${actItem(p)}</div>`).join('')}</div><div class="${X}dots" data-hsm="dots">${pts.map((_, i) => `<i class="${i ? '' : 'on'}"></i>`).join('')}</div><div style="padding:0 16px 20px"><button class="${X}ghost wide" data-busy data-busy-then='{"toast":"已加载全部结果"}' data-keep>加载更多</button></div>`;
        return { full: true, html: `<h4>${ls === 'ready' ? '全部 ' + pts.length + ' 个结果' : '搜索结果'}</h4>${body}` };
      },
      sel: () => {
        const it = hs.mapPoints.find((p) => p.id === H.mapSel) || hs.mapPoints[0];
        return `<h4>${esc(it.name || '活动')}</h4><div style="padding:0 16px">${actItem(it)}</div><div class="${X}selcta"><button class="${X}primary"${a({ push: it.merchant ? 'poi-detail' : 'activity-detail', params: { id: it.id } })}>查看活动详情</button>${it.topicId ? `<button class="${X}ghost wide"${a({ push: 'topic-detail', params: { id: it.topicId } })}>查看关联主题</button>` : ''}</div>`;
      },
    },
    render: ({ state }) => {
      const ls = listState(state);
      const pts = ls === 'ready' ? hs.mapPoints : [];
      const noCoord = 1;
      const cap = ls === 'ready' ? `查看全部 ${pts.length} 个结果<small> · ${noCoord} 个活动只在列表显示</small>` : CAP[ls];
      const locErr = state === 'no-permission';
      return `<div class="${X}map" data-hsm="map">${state === 'no-permission' ? '' : H.mapSvg()}${locErr || state === 'loading' ? '' : `<span class="${X}me" aria-label="我的位置"></span>`}
          ${pts.map((p) => `<button class="${X}mk" style="left:${p.x}%;top:${p.y}%" data-hsm="mk" data-id="${p.id}" aria-label="${esc(p.label)}：${esc(p.name)}">${pin(p.merchant)}<span class="co">${esc(p.name)}</span></button>`).join('')}</div>
        <div class="${X}so"><button class="bk" data-back aria-label="返回"><i>${I('back', 16)}</i></button>${H.xSearch({ ph: '搜索路线、地点等', loading: ls === 'loading', attr: 'data-hsm="kw"' })}<button class="${X}ghost" data-sheet="hs-filter-map" data-full aria-label="筛选地图结果">${I('filter', 18)}</button></div>
        ${state === 'offline' ? `<div class="${X}moff">${P.ui.offline().replace('</div>', `<button class="link" data-busy data-busy-then='{"state":"normal"}' style="margin-left:auto">重试连接</button></div>`)}</div>` : ''}
        ${locErr ? `<div class="${X}locerr"><span>定位权限未开启</span><button data-dialog='{"title":"允许城瘾使用你的位置？","msg":"在系统设置中允许定位后，地图会显示你附近的活动和据点。","ok":"去设置","then":{"state":"normal"}}' aria-label="打开设置开启定位权限">去设置</button></div>` : ''}
        <button class="${X}locbtn" data-hsm="loc" aria-label="定位到当前位置">定位</button>
        <button class="${X}listbtn${ls === 'error' ? ' err' : ls === 'loading' ? ' loading' : ''}" data-hsm="cap" aria-label="${esc(CAP[ls] || '查看全部结果')}，打开地图结果列表">${ls === 'error' ? I('warn', 12) : ''}${ls === 'loading' ? `<span class="${X}spin"></span>` : ''}${cap}</button>`;
    },
    bind: (root, ctx) => {
      const map = root.querySelector('[data-hsm="map"]'); const svg = map.querySelector('svg');
      root.addEventListener('click', (e) => {
        const mk = e.target.closest('[data-hsm="mk"]');
        if (mk) { root.querySelectorAll('[data-hsm="mk"]').forEach((m) => m.classList.toggle('sel', m === mk)); H.mapSel = mk.dataset.id; P.openSheet('sel', true); return; }
        const cap = e.target.closest('[data-hsm="cap"]');
        if (cap) { if (listState(ctx.state) === 'error') { cap.className = `${X}listbtn loading`; cap.innerHTML = `<span class="${X}spin"></span>附近活动`; setTimeout(() => P.nav.setState('normal'), 900); } else P.openSheet('list', true); return; }
        if (e.target.closest('[data-hsm="loc"]')) { if (ctx.state === 'no-permission') { P.openDialog({ title: '允许城瘾使用你的位置？', msg: '在系统设置中允许定位后，地图会显示你附近的活动和据点。', ok: '去设置', then: { state: 'normal' } }); return; } if (svg) svg.style.transform = 'translate(0,0)'; ox = 0; oy = 0; }
      });
      // drag to pan; a drag that ends re-queries the region (onRegionChange → 防抖重查), shown as the capsule's loading turn
      let drag = null; let ox = 0; let oy = 0; let moved = false;
      map.addEventListener('pointerdown', (e) => { if (!svg || e.target.closest('button')) return; drag = { x: e.clientX - ox, y: e.clientY - oy, sx: e.clientX, sy: e.clientY }; moved = false; svg.style.transition = 'none'; });
      const move = (e) => { if (!root.isConnected) { window.removeEventListener('pointermove', move); window.removeEventListener('pointerup', up); return; } if (!drag) return; ox = Math.max(-80, Math.min(80, e.clientX - drag.x)); oy = Math.max(-80, Math.min(80, e.clientY - drag.y)); if (Math.hypot(e.clientX - drag.sx, e.clientY - drag.sy) > 24) moved = true; svg.style.transform = `translate(${ox}px,${oy}px)`; };
      const up = () => {
        if (!drag) return; drag = null; svg.style.transition = '';
        if (moved && listState(ctx.state) === 'ready') { const cap = root.querySelector('[data-hsm="cap"]'); const html = cap.innerHTML; cap.classList.add('loading'); cap.innerHTML = `<span class="${X}spin"></span>附近活动`; setTimeout(() => { if (!root.isConnected) return; cap.classList.remove('loading'); cap.innerHTML = html; }, 700); }
      };
      window.addEventListener('pointermove', move); window.addEventListener('pointerup', up);
      const kw = root.querySelector('[data-hsm="kw"]');
      kw.addEventListener('keydown', (e) => { if (e.key === 'Enter') { P.nav.setState('loading'); const v = kw.value; setTimeout(() => P.nav.setState(/^(zzz|无)/.test(v) ? 'empty' : 'normal'), 900); } });
      if (!H.mapSheetBound) {
        H.mapSheetBound = true; const sheet = document.getElementById('sheet');
        new MutationObserver(() => { const sw = sheet.querySelector('[data-hsm="swipe"]'); const dots = sheet.querySelector('[data-hsm="dots"]'); if (!sw || sw.dataset.b) return; sw.dataset.b = 1; sw.addEventListener('scroll', () => { const i = Math.round(sw.scrollLeft / (sw.clientWidth + 16)); [...dots.children].forEach((d, j) => d.classList.toggle('on', j === i)); }); }).observe(sheet, { childList: true });
      }
    },
  });
  // A30: 定位失败 + 附近没有活动 → 胶囊「这一带还没有活动」
  function listState(state) { return state === 'loading' ? 'loading' : state === 'error' ? 'error' : state === 'empty' || state === 'no-permission' ? 'empty' : 'ready'; }

  /* ======================= city-picker ======================= */
  const INITIAL = { 北京市: 'B', 上海市: 'S', 广州市: 'G', 深圳市: 'S', 杭州市: 'H', 成都市: 'C', 重庆市: 'C', 武汉市: 'W', 西安市: 'X', 南京市: 'N', 苏州市: 'S', 天津市: 'T', 长沙市: 'C', 郑州市: 'Z', 青岛市: 'Q', 厦门市: 'X', 昆明市: 'K', 沈阳市: 'S', 济南市: 'J', 合肥市: 'H' };
  const groups = (q) => {
    const g = {};
    hs.cities.filter((c) => !q || c.includes(q) || INITIAL[c].toLowerCase() === q.toLowerCase()).forEach((c) => { (g[INITIAL[c]] = g[INITIAL[c]] || []).push(c); });
    return Object.keys(g).sort().map((k) => [k, g[k]]);
  };
  const cityList = (q) => {
    const gs = groups(q);
    if (!gs.length) return P.ui.empty({ icon: 'search', title: '没有找到这个城市', detail: '目前开通了 20 座城市，更多城市即将上线' });
    return gs.map(([k, cs]) => `<div class="group-title" id="hs-city-${k}">${k}</div><div class="group">${cs.map((c) => `<div class="cell" data-hscity="${c}"><div class="tx"><b>${c}</b></div>${c === hs.city ? `<span style="color:var(--link)">${I('check', 18)}</span>` : ''}</div>`).join('')}</div>`).join('');
  };
  P.page({
    id: 'city-picker', title: '选择城市', area: '首页', route: null,
    states: ['normal', 'locating', 'no-permission', 'error'],
    nav: { title: '选择城市' },
    render: ({ state }) => {
      const cur = state === 'locating' ? `<span class="sk" style="width:18px;height:18px;border-radius:50%"></span><b>定位中…</b>`
        : state === 'no-permission' ? `${I('lock', 18)}<b style="color:var(--ink2)">定位权限未开启</b><button class="btn small secondary" data-dialog='{"title":"需要定位权限","msg":"无法获取位置。请确认已开启手机定位，并在设置中允许城瘾使用位置信息。","ok":"去设置","cancel":"暂不","then":{"state":"normal"}}'>去设置</button>`
          : state === 'error' ? `${I('warn', 18)}<b style="color:#FF6961">暂时无法获取当前位置</b><button class="btn small secondary" data-busy data-busy-then='{"state":"normal"}'>重试定位</button>`
            : `${I('gps', 18)}<b>上海市</b><button class="btn small secondary" data-hscity="上海市">使用</button><button class="btn small secondary" data-state="locating" aria-label="重新定位">重新定位</button>`;
      return `<div class="searchf" style="margin:4px 16px 16px">${I('search', 16)}<input data-hsc="q" placeholder="搜索城市" aria-label="搜索城市"></div>
        <div class="group-title">当前定位</div><div class="${K}ccur">${cur}</div>
        ${(hs.recent || ['杭州市', '苏州市']).filter((c) => !hs.hotCities.includes(c)).length ? `<div class="group-title" style="margin-top:18px">最近访问</div><div class="${K}hot">${(hs.recent || ['杭州市', '苏州市']).filter((c) => !hs.hotCities.includes(c)).map((c) => `<button data-hscity="${c}">${c.replace(/市$/, '')}</button>`).join('')}</div>` : ''}<div class="group-title" style="margin-top:18px">热门城市</div><div class="${K}hot">${hs.hotCities.map((c) => `<button class="${c === hs.city ? 'sel' : ''}" data-hscity="${c}">${c.replace(/市$/, '')}</button>`).join('')}</div>
        <div data-hsc="list" style="margin-top:8px;padding-bottom:40px">${cityList('')}</div>
        <div class="${K}idx" aria-label="字母索引">${groups('').map(([k]) => `<button data-hsidx="${k}">${k}</button>`).join('')}</div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'locating') setTimeout(() => root.isConnected && P.nav.setState('normal'), 1300);
      const q = root.querySelector('[data-hsc="q"]'); const list = root.querySelector('[data-hsc="list"]');
      q.addEventListener('input', () => { const h = cityList(q.value.trim()); list.innerHTML = h && h.indexOf('data-hscity') > -1 ? h : P.ui.empty({ icon: 'search', title: '没有找到这个城市', detail: '城瘾目前在 40 多个城市开放，换个关键词试试' }); });
      root.addEventListener('click', (e) => {
        const c = e.target.closest('[data-hscity]');
        if (c) { hs.recent = [c.dataset.hscity].concat((hs.recent || []).filter((x) => x !== c.dataset.hscity)).slice(0, 4); hs.city = c.dataset.hscity; P.data.me.city = hs.city.replace(/市$/, ''); P.toast('已切换到' + hs.city); document.querySelectorAll('.nav [data-push="city-picker"]').forEach((b) => { b.firstChild.textContent = hs.city.replace(/市$/, '') + ' '; }); setTimeout(() => P.nav.pop(), 250); return; }
        const x = e.target.closest('[data-hsidx]');
        if (x) { const t = root.querySelector('#hs-city-' + x.dataset.hsidx); if (t) root.scrollTo({ top: t.offsetTop - 110, behavior: 'smooth' }); }
      });
    },
  });
})(window.Proto);
