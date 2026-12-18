/* Core: the six tab roots + login. Reference implementation for every other page module. */
(function (P) {
  const { ui, data, esc } = P;
  const I = P.icon;

  /* 主题 / 玩法 tab icons: monochrome line glyphs in the app's icon language (replaces the 3D-emoji SVGs, audit-3 P1) */
  const lineIc = (body) => 'data:image/svg+xml,' + encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40" fill="none" stroke="#F8F8F8" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round">${body}</svg>`);
  // owner 12-12: keep the 3D 主题/玩法 icons, shown as square tiles
  P.tplTabIcons = { topic: 'assets/core/tpl-tab-topic.svg', game: 'assets/core/tpl-tab-game.svg' };
  /* owner 12-17 xcx parity: cy-tabs variant=wide keeps the framework's full-cell underline (the audit-3 label-hugging override is gone). */

  /* ---------- xcx parity (owner 12-17): small helpers that draw the mini-program's own cy-empty / cy-error / cy-skeleton ---------- */
  const X = (P.xcx = P.xcx || {});
  X.empty = (o) => `<div class="xe${o.size ? ' xe-' + o.size : ''}"${o.style ? ` style="${o.style}"` : ''}>${o.glyph ? `<span class="xe-g">${I(o.glyph, o.size === 'lg' ? 34 : 26)}</span>` : ''}<div class="xe-t">${esc(o.title)}</div>${o.sub ? `<div class="xe-s">${esc(o.sub)}</div>` : ''}${o.cta ? `<button class="xe-c"${ui.attrs(o.on || { toast: o.cta })}>${esc(o.cta)}</button>` : ''}</div>`;
  X.error = (o) => `<div class="xe${o.size ? ' xe-' + o.size : ''}" role="alert"><div class="xe-t">${esc(o.title || '加载失败')}</div>${o.sub ? `<div class="xe-s">${esc(o.sub)}</div>` : ''}${o.retry === false ? '' : `<button class="xe-c xe-r"${ui.attrs(o.on || { busy: '', 'busy-then': { state: 'normal' } })}>${esc(o.retry || '重试')}</button>`}</div>`;
  X.skFeed = (n) => `<div class="xsk">${'<div class="sk xsk-card"></div><div class="sk xsk-l1"></div><div class="sk xsk-l2"></div>'.repeat(n || 2)}</div>`;
  X.skList = (n) => `<div class="xsk">${'<div class="xsk-row"><div class="sk xsk-av"></div><div style="flex:1"><div class="sk xsk-l1"></div><div class="sk xsk-l2"></div></div></div>'.repeat(n || 3)}</div>`;
  X.skCard = (n) => `<div class="xsk">${'<div class="sk xsk-club"></div>'.repeat(n || 3)}</div>`;
  X.css = (id, text) => { if (document.getElementById(id)) return; const st = document.createElement('style'); st.id = id; st.textContent = text; document.head.appendChild(st); };
  X.css('xcx-core', `
.xe{display:flex;flex-direction:column;align-items:center;justify-content:center;text-align:center;padding:24px 16px}
.xe-g{width:80px;height:60px;display:grid;place-items:center;color:#C7C7C7;margin-bottom:12px}
.xe-lg .xe-g{width:120px;height:90px}
.xe-t{font:600 14px var(--sys);color:#F8F8F8}
.xe-lg .xe-t{font-size:18px}
.xe-s{margin-top:4px;font-size:12px;line-height:1.5;color:#C7C7C7}
.xe-lg .xe-s{margin-top:8px;font-size:14px}
.xe-c{margin-top:12px;height:44px;padding:0 16px;border:0;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font:600 12px var(--sys);cursor:pointer}
.xe-r{padding:0 24px}
.xsk{padding:0 16px;display:flex;flex-direction:column}
.xsk-card{height:248px;border-radius:22px}.xsk-l1{height:16px;width:62%;margin-top:14px;border-radius:8px}.xsk-l2{height:12px;width:40%;margin:8px 0 22px;border-radius:6px}
.xsk-row{display:flex;gap:12px;align-items:center;padding:12px 0}.xsk-av{width:56px;height:56px;border-radius:12px;flex:none}.xsk-row .xsk-l2{margin-bottom:0}
.xsk-club{height:214px;border-radius:22px;margin-bottom:12px}
`);

  /* 首页 hero = pages/index/index.wxml #sec-hero (2026-12-08 改版): logo, CHEIN, avatar, 5-row menu, 两个 CTA, city line, chevron.
     The sections below the hero (推荐主题 / 附近活动 / 俱乐部 / 商家 / 发布 / 圣诞 / 主题·活动 feed) are home-feed (home-search/feed.js). */
  X.css('xcx-home', `
.screen[data-page="home"]{background:#000}
.xh-logo{position:sticky;top:0;height:0;z-index:40;pointer-events:none}
.xh-logo img{position:absolute;left:20px;top:52px;width:32px;height:32px;filter:brightness(0) invert(1)}
.xh-hero{position:relative;height:874px;overflow:hidden;background:#000}
.xh-fill{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.xh-shade{position:absolute;inset:0;background:linear-gradient(90deg,rgba(0,0,0,.6),rgba(0,0,0,.15))}
.xh-brand{position:absolute;left:21px;top:100px;z-index:2;font:700 38px/40px var(--cond);color:#fff;text-transform:uppercase;letter-spacing:.01em;pointer-events:none}
.xh-av{position:absolute;right:18px;top:99px;z-index:3;width:44px;height:44px;border-radius:999px;overflow:hidden;border:2px solid rgba(255,255,255,.16);padding:0;background:none;cursor:pointer}
.xh-av img{width:100%;height:100%;object-fit:cover;display:block}
.xh-menu{position:absolute;left:21px;top:160px;z-index:2}
.xh-mi{height:44px;display:flex;align-items:baseline;gap:10px;color:#fff;cursor:pointer;width:max-content}
.xh-mi b{font:700 25px var(--sysd)}
.xh-mi i,.xh-cta i{font:700 19px var(--cond);font-style:normal;text-transform:uppercase;letter-spacing:.01em}
.xh-ctas{position:absolute;left:21px;top:54.5%;z-index:2;display:flex;flex-direction:column;gap:40px;color:#fff}
.xh-cta{display:flex;flex-direction:column;cursor:pointer;width:max-content}
.xh-cta b{font:800 27px/1.1 var(--sysd)}
.xh-cta i{margin-top:2px}
.xh-city{position:absolute;left:21px;top:81.7%;z-index:2;font-size:12px;color:rgba(255,255,255,.85);cursor:pointer}
.xh-chev{position:absolute;left:50%;top:87.4%;width:11px;height:11px;margin-left:-5.5px;border-right:2px solid rgba(255,255,255,.45);border-bottom:2px solid rgba(255,255,255,.45);transform:rotate(45deg);z-index:2;cursor:pointer}
.xh-snow{position:sticky;top:0;height:0;z-index:45;pointer-events:none}
.xh-snow>div{position:absolute;left:0;top:0;width:100%;height:874px;overflow:hidden}
.xh-snow i{position:absolute;top:-10px;border-radius:50%;background:#fff;animation:xhSnow linear infinite}
@keyframes xhSnow{from{transform:translate3d(0,-20px,0)}to{transform:translate3d(23px,960px,0)}}
@media (prefers-reduced-motion:reduce){.xh-snow i{animation:none}}
.xh-pg{display:flex;flex-direction:column;gap:12px}
.xh-pg-h{display:flex;align-items:center;gap:10px}.xh-pg-h span{width:32px;height:32px;border-radius:50%;background:rgba(255,255,255,.08);display:grid;place-items:center}
.xh-pg-h b{font:700 18px var(--sysd)}
.xh-pg-c{background:rgba(255,255,255,.06);border-radius:16px;padding:12px 14px;display:flex;flex-direction:column;gap:8px}
.xh-pg-c div{display:flex;gap:8px;align-items:baseline;font-size:14px;color:#C7C7C7;line-height:1.5}.xh-pg-c div::before{content:"";width:5px;height:5px;border-radius:50%;background:#C7C7C7;flex:none;transform:translateY(-2px)}
.xh-pg-t{font-size:12px;color:#A8A8A8}.xh-pg-t button{background:none;border:0;color:#F8F8F8;font:inherit;padding:0;cursor:pointer}
`);
  const SNOW = Array.from({ length: 30 }, (_, i) => ({ x: (i * 37) % 100, d: 6 + (i * 7) % 9, s: (4 + (i * 5) % 8) / 2, dl: -((i * 13) % 12), o: (35 + (i % 5) * 12) / 100 }));
  P.xcx.snow = () => `<div class="xh-snow" aria-hidden="true"><div>${SNOW.map((f) => `<i style="left:${f.x}%;width:${f.s}px;height:${f.s}px;opacity:${f.o};animation-duration:${f.d}s;animation-delay:${f.dl}s"></i>`).join('')}</div></div>`;
  P.page({
    id: 'home', title: '首页', area: '核心', route: '/pages/index/index', nav: false,
    bind: (root, ctx) => {
      const tb = document.getElementById('tabbar'); const fw = root.querySelector('.home-feedwrap');
      root.addEventListener('scroll', () => { root.classList.toggle('scrolled', root.scrollTop > 8); const inFeed = !!fw && root.scrollTop > fw.offsetTop - root.clientHeight * 0.55; if (inFeed !== root.classList.contains('in-feed')) { root.classList.toggle('in-feed', inFeed); if (tb && root === document.querySelector('#stack > .screen:last-child')) tb.classList.toggle('mp-off', !inFeed); } }, { passive: true });
      // 菜单 / chevron scroll to their section, like onHomeMenuTap / the hx-chev snap
      root.querySelectorAll('[data-xh-to]').forEach((b) => b.addEventListener('click', () => { const sec = root.querySelector(`[data-sec="${b.dataset.xhTo}"]`) || root.querySelector('.home-feedwrap [data-sec]'); if (sec && fw) root.scrollTo({ top: fw.offsetTop + sec.offsetTop, behavior: 'smooth' }); }));
      if (ctx.state === 'privacy') setTimeout(() => P.openSheet('privacy'), 80);
      const hf = P.pages['home-feed']; if (hf && hf.bind) { try { hf.bind(root, Object.assign({}, ctx, { state: ctx.state })); } catch (e) { console.error(e); } }
    },
    states: ['normal', 'loading', 'error', 'empty', 'signed-out', 'locate', 'privacy', 'refreshing', 'load-more-error', 'splash', 'promo'],
    refs: { normal: 'A01-index-normal', loading: 'A02-index-skeleton', error: 'A03-index-error', 'signed-out': 'A04-index-logout' },
    sheets: {
      // components/cy/privacy-gate: 隐私授权闸(半屏,不可点遮罩关闭)
      privacy: () => `<div class="pad xh-pg" style="padding-bottom:20px" data-close-own><div class="xh-pg-h"><span>${I('lock', 16)}</span><b>隐私保护</b></div><div class="xh-pg-c"><div>仅在你使用对应功能时收集必要信息</div><div>位置仅用于确定首页城市与漫游记录，不作他用</div><div>可随时在「设置 · 隐私与定位」中撤回授权</div></div><div class="xh-pg-t">继续即表示同意<button data-push="legal">《用户服务协议》</button><button data-push="legal">《隐私保护指引》</button></div><button class="btn primary" data-close data-state="normal">同意并继续</button><button class="btn secondary" data-close data-toast="未同意隐私授权，部分功能不可用">暂不同意</button></div>`,
    },
    render: (ctx) => {
      const { state } = ctx;
      // HOME_MENU (pages/index/index.js): 圣诞期间第 5 项是「圣诞颂歌」
      const menu = [['推荐主题', "EDITOR'S PICKS", 'reco'], ['附近活动', 'NEARBY', 'nearby'], ['成为俱乐部', 'CLUBS', 'club'], ['成为商家', 'MERCHANTS', 'shop'], ['圣诞颂歌', 'CHRISTMAS CAROL', 'xmas']];
      const avatar = state === 'signed-out' ? 'assets/avatar.jpg' : data.me.avatar;
      const hero = `<section class="xh-hero" id="sec-hero"><img class="xh-fill" src="assets/xcx/home-hero.jpg" alt=""><div class="xh-shade"></div>
        <span class="xh-brand">CHEIN</span>
        <button class="xh-av"${ui.attrs(state === 'signed-out' ? { push: 'login' } : { tab: 'me' })} aria-label="打开我的主页"><img src="${avatar}" alt=""></button>
        <div class="xh-menu">${menu.map(([zh, en, to]) => `<div class="xh-mi" role="button" tabindex="0" aria-label="${zh}" data-xh-to="${to}"><b>${zh}</b><i>${en}</i></div>`).join('')}</div>
        <div class="xh-ctas"><div class="xh-cta" role="button" tabindex="0" aria-label="开始探索" data-tab="roam"><b>开始探索</b><i>START EXPLORING</i></div><div class="xh-cta" role="button" tabindex="0" aria-label="我的票夹"${ui.attrs(state === 'signed-out' ? { push: 'login' } : { push: 'ticket-wallet' })}><b>我的票夹</b><i>MY TICKETS</i></div></div>
        <span class="xh-chev" role="button" aria-label="下一屏" data-xh-to="reco"></span></section>`;
      const hf = P.pages['home-feed'];
      const feed = hf ? hf.render(Object.assign({}, ctx, { state, embedded: true })) : '';
      return `${P.xcx.homeOv ? P.xcx.homeOv(state) : ''}<div class="xh-logo"><img src="assets/xcx/cy_logo_mark.png" alt="城瘾"></div>${P.xcx.snow()}${hero}<div class="home-feedwrap">${feed}</div>`;
    },
  });

  P.page({
    id: 'roam', title: '漫游', area: '核心', route: '/pages/roam/index',
    bind: (root, ctx) => {
      if (P.roamPassportBind) P.roamPassportBind(root, { state: ctx.state === 'signed-out' ? 'guest' : 'normal' });
      // AUDIT-5 P1-16: the map pins live only in the open map window above 附近活动 — never over the section header or cards
      const pinsL = root.querySelector('.roam-pins'); const win = root.querySelector('.roam-mapwin');
      const fitPins = () => { if (!pinsL || !win || !win.offsetHeight) return; let y = 0; for (let n = win; n && n !== root; n = n.offsetParent) y += n.offsetTop; pinsL.style.top = y + 'px'; pinsL.style.height = win.offsetHeight + 'px'; pinsL.style.overflow = 'hidden'; };
      fitPins(); requestAnimationFrame(fitPins); setTimeout(fitPins, 300);
      // 漫游护照 is a fixed dark page: no 继续游戏 over it (owner 12-12)
      const tb = document.getElementById('tabbar');
      root.querySelectorAll('[data-pane="roamseg"] button').forEach((b, i) => b.addEventListener('click', () => { if (tb) tb.classList.toggle('mp-off', i === 1); root.classList.toggle('pp-on', i === 1); })); // 漫游护照 sits on plain black, like the mini-program
    },
    states: ['normal', 'loading', 'error', 'no-permission', 'empty', 'signed-out', 'recover', 'denied', 'passport-error'],
    refs: { normal: 'B01-roam-intro', 'no-permission': 'B03-roam-noperm', empty: 'B04-roam-notrack' },
    bg: 'map:assets/gameplay/map-9914601-dark.jpg',
    nav: { title: '', right: [{ icon: 'pin', label: '定位', on: { push: 'city-picker' } }, { icon: 'map', label: '地图', on: { push: 'roam-map' } }] },
    render: ({ state }) => {
      const pins = /signed-out|no-permission|loading|error/.test(state) ? '' : `<div class="roam-pins"><span class="roam-me" style="left:52%;top:50%"></span>${[[22, 30, 'flag', 'activity-detail'], [80, 24, 'camera', 'activity-detail'], [68, 70, 'star', 'activity-detail'], [32, 72, 'route', 'roam-start']].map(([x, y, ic, to]) => `<span class="roam-pin" style="left:${x}%;top:${y}%" data-push="${to}" role="button" aria-label="地图标记">${I(ic, 15)}</span>`).join('')}</div>`;
      if (state === 'signed-out') return `<div class="lt">漫游</div>${ui.signedOut({ detail: '登录后开始漫游，点亮你走过的城市' })}`;
      if (state === 'denied') return `<div class="lt">漫游</div><div class="state-box"><span class="ico">${I('lock', 26)}</span><b>当前内容无法查看</b></div>`;
      if (state === 'no-permission') return `<div class="lt">漫游</div>${ui.noPermission({ title: '需要定位才能开始漫游', detail: '请开启定位后重试', action: { label: '去设置', on: { dialog: { title: '允许城瘾使用你的位置？', msg: '用于显示附近路线和点亮城市地图', ok: '允许', then: { state: 'normal' } } } } })}`;
      // state gap (create area): the roam root loads nearby routes and the passport — a first open waits, a dropped network fails
      if (state === 'loading') return `<div class="roam-c"><div class="lt">漫游</div>${ui.skeleton('cards')}</div>`;
      if (state === 'error') return `<div class="roam-c"><div class="lt">漫游</div>${ui.error({ detail: '附近路线没有加载出来，检查网络后重试' })}</div>`;
      const perm = state === 'recover' ? `<div class="banner err">${I('warn', 16)}<span style="flex:1"><b>上次漫游需要确认</b><div class="small">本机漫游记录暂时无法读取，请重试确认</div></span><button class="link" data-busy data-busy-then='{"state":"normal"}'>确认漫游记录</button></div>` : '';
      const tickets = state === 'empty'
        ? ui.empty({ icon: 'route', title: '还没有漫游路线', detail: '从附近活动或主题里选一条，开始你的第一次漫游', action: { label: '去看看主题', on: { push: 'topic-list' } } })
        : `<div class="hscroll">${data.topics.slice(0, 3).map((t, i) => `<div class="ticket" style="--tc:${['#62B26F', '#5B8DEF', '#E8A23A'][i]}" data-push="play-hub" data-params='{"id":"${t.id}"}'><div class="stub">${I(['route', 'compass', 'flag'][i], 26)}<small>NO.0${i + 1}</small></div><div class="body"><b>${t.title}</b><span>${t.sub}</span></div></div>`).join('')}</div><div class="dots"><i class="on"></i><i></i><i></i></div>`;
      const passSel = state === 'passport-error' ? 1 : 0;
      return `${pins}<div class="roam-c"><div class="lt">漫游</div>${perm}<div class="roam-tabs" style="display:flex;align-items:center;justify-content:space-between">${ui.seg(['开始漫游', '漫游护照'], passSel, 'roamseg', 'plain').replace('margin:0 16px', '')}</div>${ui.pane('roamseg', 0, tickets, passSel)}${ui.pane('roamseg', 1, P.roamPassport ? P.roamPassport({ state, P, ui, data }, { state: state === 'passport-error' ? 'error' : 'normal' }) : '', passSel)}
        ${ui.pane('roamseg', 0, `<div class="roam-mapwin" style="height:176px"></div>
        <div class="sec"><h3>附近活动</h3><button class="link" data-push="activity-list">全部 ${I('chev', 14)}</button></div>
        <div class="hscroll">${data.activities.map((a) => `<div class="pcard" style="width:250px;height:170px;background-image:url(${a.img})" data-push="activity-detail" data-params='{"id":"${a.id}"}'><div class="cap"><b>${a.title}</b><span>${a.when} · ${a.where}</span></div></div>`).join('')}</div><div class="roam-endpad" aria-hidden="true"></div>`, passSel)}</div>`;
    },
  });

  /* ---------- mini-program cy-post-card (Figma 297:1827): avatar 36 · nick / club · time · body · one image or strip · 赞 评论 转发 · 分享 ---------- */
  const PI = {
    heart: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M12 19.8s-7.5-4.4-7.5-10.2A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 7.5 2.6c0 5.8-7.5 10.2-7.5 10.2z"/>',
    heartF: '<path fill="currentColor" d="M12 19.8s-7.5-4.4-7.5-10.2A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 7.5 2.6c0 5.8-7.5 10.2-7.5 10.2z"/>',
    comment: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M12 4.5c4.6 0 8 3 8 6.6s-3.4 6.6-8 6.6c-.8 0-1.6-.1-2.4-.3L5.5 19.5l.9-3.2C5 15 4 13.2 4 11.1c0-3.6 3.4-6.6 8-6.6z"/>',
    repost: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M17 3.5l3 3-3 3M4 11V9.5a3 3 0 0 1 3-3h13M7 20.5l-3-3 3-3M20 13v1.5a3 3 0 0 1-3 3H4"/>',
    plus: '<path stroke="currentColor" stroke-width="3" stroke-linecap="round" d="M12 6v12M6 12h12"/>',
  };
  const psv = (k, n) => `<svg width="${n || 20}" height="${n || 20}" viewBox="0 0 24 24" aria-hidden="true">${PI[k]}</svg>`;
  X.post = (p, o) => {
    const opt = o || {};
    const imgs = p.imgs || (p.img ? [p.img] : []);
    const media = imgs.length === 1 ? `<div class="xp-one"><img src="${imgs[0]}" alt="" data-xp="pic"></div>` : imgs.length > 1 ? `<div class="xp-strip">${imgs.map((m) => `<img src="${m}" alt="" data-xp="pic">`).join('')}</div>` : '';
    return `<article class="xp" data-push="post-detail" data-params='${esc(JSON.stringify({ id: p.id }))}' aria-label="查看${esc(p.who || '城瘾玩家')}的动态">
      <div class="xp-av"><img src="${p.face || data.me.avatar}" alt="">${opt.follow ? `<button class="xp-fl" data-xp="follow" aria-label="关注 ${esc(p.who)}">${psv('plus', 9)}</button>` : ''}</div>
      <div class="xp-main"><div class="xp-nick">${esc(p.who || '城瘾玩家')}</div><div class="xp-meta">${p.where ? `<span class="cl"${opt.club ? ' data-xp="club"' : ''}>${esc(p.where)}</span> · ` : ''}${esc(p.when || '')}</div>
      ${p.text ? `<div class="xp-text">${esc(p.text)}</div>` : ''}${media}
      <div class="xp-acts"><span class="l"><button class="xp-a" data-xp="like" data-n="${p.likes || 0}" aria-label="点赞，当前 ${p.likes || 0}">${psv('heart')}<span>${p.likes || ''}</span></button><button class="xp-a" data-xp="comment" aria-label="查看评论，当前 ${p.comments || 0}">${psv('comment')}<span>${p.comments || ''}</span></button>${opt.repost ? `<button class="xp-a" data-xp="repost" aria-label="转发">${psv('repost')}<span></span></button>` : ''}</span><button class="xp-a xp-sh" data-xp="share" aria-label="分享到微信"><img src="assets/xcx/icon_share.png" alt=""></button></div></div></article>`;
  };
  X.css('xcx-post', `
.xp{position:relative;display:block;padding:12px 16px 6px;border-bottom:.5px solid rgba(255,255,255,.08);cursor:pointer}
.xp-av{position:absolute;left:16px;top:12px;width:36px;height:36px}
.xp-av img{width:100%;height:100%;border-radius:50%;border:1.5px solid rgba(255,255,255,.16);box-sizing:border-box;object-fit:cover;background:#1C1C1E}
.xp-fl{position:absolute;right:-3px;bottom:-3px;width:18px;height:18px;padding:0;border-radius:50%;border:2px solid #000;background:#F8F8F8;color:#0A0A0A;display:grid;place-items:center;cursor:pointer}
.xp-fl.on{background:#30D158}
.xp-main{padding-left:48px;min-width:0}
.xp-nick{min-height:20px;font:600 14px var(--sys);color:#F8F8F8;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xp-meta{margin-top:1px;font-size:12px;color:#A8A8A8;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xp-text{margin-top:8px;font-size:14px;line-height:1.5;color:#F8F8F8;white-space:pre-wrap;display:-webkit-box;-webkit-line-clamp:6;-webkit-box-orient:vertical;overflow:hidden}
.xp-one{margin-top:8px;max-height:420px;overflow:hidden;border-radius:8px}.xp-one img{display:block;width:100%;border-radius:8px;background:#141416}
.xp-strip{display:flex;gap:6px;overflow-x:auto;margin:8px -16px 0 -64px;padding:0 16px 0 64px;scrollbar-width:none}.xp-strip img{flex:none;height:232px;max-width:280px;border-radius:8px;object-fit:cover}
.xp-acts{display:flex;align-items:center;justify-content:space-between;min-height:44px;margin:2px -9px 0}
.xp-acts .l{display:flex;align-items:center;gap:2px}
.xp-a{min-width:44px;min-height:44px;padding:0 9px;display:flex;align-items:center;gap:4px;border:0;background:none;color:#C7C7C7;font:400 12px var(--sys);cursor:pointer}
.xp-a.on[data-xp="like"]{color:#FF453A}.xp-a.on[data-xp="repost"]{color:#30D158}
.xp-sh img{width:20px;height:20px;filter:invert(1);opacity:.8}
`);
  // delegated: like / repost / follow / share on any X.post card
  document.addEventListener('click', (e) => {
    const t = e.target.closest('.xp [data-xp]'); if (!t) return;
    const k = t.dataset.xp; if (k === 'pic') { e.stopPropagation(); return; }
    e.stopPropagation(); e.preventDefault();
    if (k === 'like') { const on = !t.classList.contains('on'); t.classList.toggle('on', on); t.querySelector('svg').innerHTML = on ? PI.heartF : PI.heart; t.querySelector('span').textContent = (+t.dataset.n + (on ? 1 : 0)) || ''; }
    else if (k === 'repost') { t.classList.toggle('on'); P.toast(t.classList.contains('on') ? '已转发' : '已撤销转发'); }
    else if (k === 'follow') { t.classList.add('on'); t.innerHTML = '<svg width="9" height="9" viewBox="0 0 24 24"><path fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" d="m6 12.5 4 4L18 8"/></svg>'; P.toast('已关注'); setTimeout(() => t.remove(), 900); }
    else if (k === 'comment') { const pr = t.closest('.xp'); P.nav.push('post-detail', JSON.parse(pr.dataset.params || '{}')); }
    else if (k === 'club') P.nav.push('club-detail', { id: 'c1' });
    else if (k === 'share') P.openSheet('share');
  }, true);

  /* 发现 = pages/talent/list/index.wxml: 顶栏(左上铃铛 + 居中「发现」) → cy-tabs fill wide 帖文 / 俱乐部(默认俱乐部).
     俱乐部: 「创建你自己的俱乐部」行 → 一张完整列表(我创建的 → 我加入的 → 同城其他)cy-club-card;空 = cy-empty 还没有俱乐部 + 创建俱乐部.
     帖文: r2-store 通票卡 + 全站帖文 cy-post-card. (id stays 'clubs' for the dock; the dock's own 帖文 tab is the owner override.) */
  X.css('xcx-clubs', `
.screen[data-page="clubs"]{background:#0A0A0B}
.screen[data-page="clubs"]>.nav .t{font:700 18px var(--sysd)}
.xc-bell{width:44px;height:44px;display:grid;place-items:center;border:0;background:none;cursor:pointer;position:relative;padding:0}
.xc-bell img{width:22px;height:22px;filter:brightness(0) invert(1)}
.xc-bell i{position:absolute;top:4px;left:4px;min-width:15px;height:15px;padding:0 4px;box-sizing:border-box;border-radius:999px;background:#C7242B;color:#fff;font:700 11px/15px var(--sys);font-style:normal}
.xc-tabs{margin:0 0 8px}
.xc-body{padding:0 16px}
.xc-create{margin-top:16px;padding-bottom:4px;display:flex;align-items:center;justify-content:space-between;gap:10px}
.xc-create b{flex:1;min-width:0;font:700 18px/1.4 var(--sysd);color:#F8F8F8}
.xc-create button{flex:none;padding:7px 14px;border-radius:16px;border:.5px solid rgba(255,255,255,.16);background:transparent;color:#F8F8F8;font:700 12px var(--sys);cursor:pointer}
.xc-sec{margin-top:24px;display:flex;flex-direction:column;gap:12px}
.xc-card{position:relative;display:flex;flex-direction:column;box-sizing:border-box;min-height:214px;padding:14px 12px;gap:6px;overflow:hidden;border-radius:22px;color:#fff;background:#30383d;cursor:pointer;transition:opacity .15s}
.xc-card:active{opacity:.88}
.xc-card>img,.xc-card .gr{position:absolute;inset:0;width:100%;height:100%;border-radius:inherit;pointer-events:none;object-fit:cover}
.xc-card .gr{background:linear-gradient(180deg,rgba(0,0,0,.24) 0%,rgba(0,0,0,.14) 32%,rgba(0,0,0,.7) 60%,rgba(0,0,0,.94) 100%)}
.xc-top,.xc-bd{position:relative}
.xc-top{display:flex;align-items:center;gap:8px;min-height:28px}
.xc-top .f{flex:1}
.xc-city{display:flex;align-items:center;gap:4px;font-size:12px;line-height:15px;color:rgba(255,255,255,.9)}
.xc-city img,.xc-data img,.xc-arr{width:12px;height:12px;flex:none}
.xc-sp{flex:1;min-height:1px}
.xc-bd{display:flex;flex-direction:column;gap:4px}
.xc-name{font:700 18px/25px var(--sysd)}
.xc-data{display:flex;align-items:center;gap:5px;font-size:11px;line-height:15px;color:rgba(255,255,255,.84)}
.xc-bot{display:flex;align-items:flex-end;gap:8px;min-height:12px}
.xc-tags{display:flex;flex:1;flex-wrap:wrap;gap:6px;min-width:0}
.xc-tag{padding:3px 7px;border-radius:12px;background:rgba(255,255,255,.12);color:rgba(255,255,255,.82);font-size:11px;line-height:14px}
.xc-arr{margin-left:auto}
.xc-state{margin:12px 0;display:flex;align-items:center;gap:8px;font-size:12px;color:#C7C7C7}
.xc-state .sp{width:12px;height:12px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.xc-inl{display:flex;align-items:center;gap:10px;margin:12px 0;padding:12px 14px;border-radius:16px;background:#141416;font-size:13px}
.xc-inl div{flex:1}.xc-inl b{display:block;font-weight:600}.xc-inl small{display:block;margin-top:2px;color:#A8A8A8;font-size:12px}
.xc-inl button{border:0;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font:600 12px var(--sys);height:32px;padding:0 14px;cursor:pointer}
.xc-store{position:relative;display:flex;align-items:center;gap:16px;margin:16px;padding:24px;border-radius:20px;background:#3B3B3D;cursor:pointer}
.xc-store::before,.xc-store::after{content:"";position:absolute;top:50%;width:14px;height:14px;margin-top:-7px;border-radius:50%;background:#0A0A0B}
.xc-store::before{left:-7px}.xc-store::after{right:-7px}
.xc-store .mn{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.xc-store .mn b{font:700 16px var(--sysd)}.xc-store .mn small{font-size:11px;color:#C7C7C7}
.xc-store .tg{display:flex;flex-wrap:wrap;gap:4px;margin-top:2px}.xc-store .tg span{max-width:110px;padding:1px 7px;border-radius:999px;background:rgba(255,255,255,.1);font-size:10px;color:#C7C7C7;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xc-store .sd{flex:none;display:flex;flex-direction:column;align-items:flex-end;gap:6px}
.xc-store .sd b{font:800 18px var(--sysd)}.xc-store .sd span{min-height:32px;line-height:32px;padding:0 14px;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font:600 11px var(--sys)}
.screen[data-page="clubs"].mer{background:#F3F4F4;color:#111114}
`);
  const COVER = 'assets/xcx/club-default-cover.jpg';
  const clubCard = (c, i) => `<div class="xc-card" role="button" aria-label="查看俱乐部：${esc(c.name)}" data-push="club-detail" data-params='${esc(JSON.stringify({ id: c.id }))}' style="animation:home-search-rise .45s var(--spring) both;animation-delay:${i * 30}ms"><img src="${c.cover || COVER}" alt=""><span class="gr" aria-hidden="true"></span>
    <div class="xc-top">${c.joined ? '<span class="xc-tag">已加入</span>' : ''}<span class="f"></span>${c.city ? `<span class="xc-city"><img src="assets/xcx/card-pin.svg" alt="">${esc(c.city)}</span>` : ''}</div><div class="xc-sp"></div>
    <div class="xc-bd"><span class="xc-name">${esc(c.name)}</span><span class="xc-data"><img src="assets/xcx/card-members.svg" alt="">${c.members} 位成员 · ${c.groups} 个近期团</span><div class="xc-bot"><div class="xc-tags">${(c.tags || ['免费加入']).map((t) => `<span class="xc-tag">${esc(t)}</span>`).join('')}</div><img class="xc-arr" src="assets/xcx/card-chevron.svg" alt="" aria-hidden="true"></div></div></div>`;
  const MY = [{ id: 'c1', name: '外滩夜行俱乐部', city: '上海', members: 26, groups: 3 }];
  const NEAR = [{ id: 'c3', name: '苏州河骑行社', city: '上海', members: 12, groups: 2 }];
  P.page({
    id: 'clubs', title: '发现', area: '核心', route: '/pages/talent/list/index', large: false,
    states: ['normal', 'nearby', 'empty', 'loading', 'error', 'signed-out', 'denied', 'refreshing', 'feed', 'feed-loading', 'feed-empty', 'feed-error', 'feed-signed-out', 'merchant', 'merchant-empty', 'merchant-city'],
    refs: { normal: 'A14-talent-mine-content', nearby: 'A15-talent-nearby-content', empty: 'A16-talent-nearby-empty' },
    nav: { title: '发现', keepLeft: true, left: `<button class="xc-bell" data-push="im-list" aria-label="站内消息"><img src="assets/xcx/icon_bell.svg" alt=""></button>` },
    render: ({ state }) => {
      const feedTab = /^feed/.test(state);
      const merchant = /^merchant/.test(state);
      const tabs = `<div class="xc-tabs">${ui.seg(['帖文', '俱乐部'], feedTab ? 0 : 1, 'disc', 'wide')}</div>`;
      /* ===== 帖文 ===== */
      const store = merchant ? '' : `<div class="xc-store" data-push="market" role="button" aria-label="上海通票 ¥99.00"><div class="mn"><b>上海通票</b><small>5 个主题</small><div class="tg"><span>外滩夜行档案</span><span>城市相机</span><span>高温末日逃生</span></div></div><div class="sd"><b>¥99.00</b><span>获取通票</span></div></div>`;
      let feed;
      if (state === 'feed-loading') feed = X.skList(3);
      else if (state === 'feed-error') feed = X.error({ title: '动态加载失败', sub: '网络开小差了，请稍后重试' });
      else if (state === 'feed-signed-out') feed = X.error({ title: '登录后查看帖文', retry: '登录', on: { push: 'login' } });
      else if (state === 'feed-empty') feed = X.empty({ title: '还没有帖文' });
      else {
        const FACES = ['assets/member/memoji-2.webp', 'assets/member/memoji-1.webp', 'assets/member/memoji-3.webp'];
        const posts = [{ id: 'p0', who: '城瘾官方', where: '城瘾', when: '2 分钟前', text: '外滩夜行路线本周更新：第 3 站换成老码头，夜里灯光最好看。今晚 19:30 集合。', imgs: ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/flavor-tour.jpg'], likes: 391, comments: 36 }]
          .concat(data.posts.map((p) => Object.assign({}, p)))
          .map((p, i) => Object.assign(p, { face: FACES[i % FACES.length] }));
        feed = posts.map((p) => X.post(p, { follow: true, club: true, repost: true })).join('');
      }
      const feedPane = `${state === 'feed-loading' || state === 'feed-error' || state === 'feed-signed-out' ? '' : store}${feed}<div style="height:70px"></div>`;
      /* ===== 俱乐部 ===== */
      let club;
      if (state === 'loading') club = `<div class="xc-create"><b>创建你自己的俱乐部</b><button data-push="club-create">创建俱乐部</button></div><div style="margin:24px -16px 0">${X.skCard(3)}</div>`;
      else if (state === 'error' || state === 'signed-out' || state === 'denied') {
        const t = state === 'signed-out' ? '登录后查看我的俱乐部' : state === 'denied' ? '当前身份不能查看俱乐部' : '俱乐部列表加载失败';
        club = `<div class="xc-create"><b>创建你自己的俱乐部</b><button data-push="club-create">创建俱乐部</button></div><div style="min-height:460px;display:flex;flex-direction:column;justify-content:center">${X.error({ title: t, sub: state === 'error' ? '网络开小差了，请稍后重试' : '', retry: state === 'signed-out' ? '登录' : '重试', on: state === 'signed-out' ? { push: 'login' } : undefined })}</div>`;
      } else {
        const list = state === 'empty' || state === 'merchant-empty' ? [] : merchant ? NEAR.concat([{ id: 'c2', name: '苏州河摄影社', city: '上海', members: 58, groups: 1 }]) : state === 'nearby' ? NEAR : MY;
        const create = merchant || !list.length ? '' : `<div class="xc-create"><b>创建你自己的俱乐部</b><button data-push="club-create" aria-label="创建俱乐部">创建俱乐部</button></div>`;
        const refresh = state === 'refreshing' ? '<div class="xc-state" role="status"><span class="sp"></span>正在更新俱乐部</div>' : '';
        const city = state === 'merchant-city' ? '<div class="xc-inl" role="alert"><div><b>同城范围暂未确认</b><small>网络异常，请稍后重试</small></div><button data-busy data-busy-then=\'{"state":"merchant"}\'>重试</button></div>' : '';
        const body = list.length ? `<div class="xc-sec">${list.map(clubCard).join('')}</div>`
          : `<div class="xc-sec">${merchant ? X.empty({ title: '本城还没有俱乐部' }) : X.empty({ title: '还没有俱乐部', cta: '创建俱乐部', on: { push: 'club-create' } })}</div>`;
        club = create + refresh + city + body;
      }
      return `${tabs}${ui.pane('disc', 0, feedPane, feedTab ? 0 : 1)}${ui.pane('disc', 1, `<div class="xc-body">${club}</div><div style="height:70px"></div>`, feedTab ? 0 : 1)}`;
    },
  });

  /* 帖文 — the post feed, split out of 俱乐部; Threads-style layout (owner review 2). */
  const TH = {
    heart: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M12 19.8s-7.5-4.4-7.5-10.2A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 7.5 2.6c0 5.8-7.5 10.2-7.5 10.2z"/>',
    heartF: '<path fill="currentColor" d="M12 19.8s-7.5-4.4-7.5-10.2A4.2 4.2 0 0 1 12 7a4.2 4.2 0 0 1 7.5 2.6c0 5.8-7.5 10.2-7.5 10.2z"/>',
    reply: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M20 11.5a8 8 0 1 1-3.1-6.3A8 8 0 0 1 20 11.5zM20 11.5v8l-3-2.2"/>',
    repost: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round" d="M17 3.5l3 3-3 3M4 11V9.5a3 3 0 0 1 3-3h13M7 20.5l-3-3 3-3M20 13v1.5a3 3 0 0 1-3 3H4"/>',
    send: '<path fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" d="M21 3.5 3.5 10.2l7 2.8 2.8 7zM10.5 13l4.5-4.5"/>',
    plus: '<path stroke="currentColor" stroke-width="3" stroke-linecap="round" d="M12 6v12M6 12h12"/>',
    check: '<path fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" d="m6 12.5 4 4L18 8"/>',
    ver: '<path fill="currentColor" d="m12 2 2.4 1.8 3-.2.9 2.9 2.5 1.7-1 2.8 1 2.8-2.5 1.7-.9 2.9-3-.2L12 22l-2.4-1.8-3 .2-.9-2.9-2.5-1.7 1-2.8-1-2.8 2.5-1.7.9-2.9 3 .2z"/><path fill="none" stroke="#fff" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="m8.5 12 2.4 2.4L15.5 9.8"/>',
    dots: '<circle cx="5" cy="12" r="1.7" fill="currentColor"/><circle cx="12" cy="12" r="1.7" fill="currentColor"/><circle cx="19" cy="12" r="1.7" fill="currentColor"/>',
  };
  const sv = (k, n) => `<svg width="${n || 20}" height="${n || 20}" viewBox="0 0 24 24" aria-hidden="true">${TH[k]}</svg>`;
  const FACES = ['assets/member/memoji-1.webp', 'assets/member/memoji-2.webp', 'assets/member/memoji-3.webp', 'assets/avatar.jpg'];
  P.page({
    id: 'post-feed', title: '帖文', area: '核心', route: '/pages/talent/list/index?tab=post',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'refreshing'],
    refs: { normal: 'A10-square-detail-normal' },
    nav: { right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }, { icon: 'bell', label: '动态', on: { push: 'notifications' } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看帖文', detail: '登录后查看和发布帖文' });
      const compose = `<div class="th-compose" data-push="post-compose"><img class="avatar" src="${data.me.avatar}" width="36" height="36" alt=""><div class="ph"><b>${esc(data.me.name)}</b>有什么新鲜事？</div><button class="btn secondary small" data-push="post-compose">发布</button></div>`;
      const store = `<div class="card" data-push="market" style="margin:12px 16px;padding:14px 16px;display:flex;gap:12px;align-items:center"><div style="flex:1"><b>上海通票</b><div class="small muted">5 个主题</div><div style="margin-top:8px;display:flex;gap:6px;flex-wrap:wrap"><span class="chip">外滩夜行档案</span><span class="chip">城市相机</span><span class="chip">高温末日逃生</span></div></div><div style="text-align:right"><b>¥99.00</b><div class="tiny" style="margin-top:4px">获取通票</div></div></div>`;
      if (state === 'loading') return `${ui.seg(['为你推荐', '关注'], 0, 'pf', 'wide')}${compose}${ui.skeleton('list')}`;
      if (state === 'error') return `${ui.seg(['为你推荐', '关注'], 0, 'pf', 'wide')}${compose}${ui.error({ title: '动态加载失败', detail: '动态加载失败，请重试' })}`;
      if (state === 'empty') return `${ui.seg(['为你推荐', '关注'], 0, 'pf', 'wide')}${compose}${ui.empty({ icon: 'bubble', title: '还没有帖文' })}`;
      const refreshing = state === 'refreshing' ? `<div class="banner" style="margin:12px 16px">正在更新帖文</div>` : '';
      const extra = [
        { id: 'p1', who: '城瘾官方', ver: true, where: '城瘾', when: '2 分钟', text: '外滩夜行路线本周更新：第 3 站换成老码头，夜里灯光最好看。今晚 19:30 集合 👇', imgs: ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/flavor-tour.jpg'], likes: 391, comments: 36, face: 'assets/member/memoji-2.webp' },
      ];
      const posts = extra.concat(data.posts.map((p, i) => Object.assign({}, p, { imgs: p.img ? [p.img] : [], face: FACES[i % FACES.length] })));
      const card = (p, i) => `<article class="th-post" data-push="post-detail" data-params='${esc(JSON.stringify({ id: p.id }))}'>
        <div class="th-l"><div class="th-av"><img src="${p.face}" alt=""><button class="fl" data-th="follow" aria-label="关注">${sv('plus', 10)}</button></div><span class="th-line"></span><span class="th-faces"><img src="${FACES[(i + 1) % 4]}" style="left:0;top:0" alt=""><img src="${FACES[(i + 2) % 4]}" style="left:11px;top:4px" alt=""></span></div>
        <div class="th-r"><div class="th-meta"><b>${esc(p.who)}</b>${p.ver ? `<span class="ver">${sv('ver', 15)}</span>` : ''}<time>${esc(p.when)}</time><button class="more" aria-label="更多" data-th="more">${sv('dots', 18)}</button></div>
          ${p.where ? `<div class="th-sub">${esc(p.where)}</div>` : ''}
          <div class="th-text">${esc(p.text)}</div>
          ${p.imgs.length ? `<div class="th-media" data-th="media">${p.imgs.map((m) => `<img src="${m}" alt="" style="${p.imgs.length > 1 ? 'width:200px' : ''}">`).join('')}</div>` : ''}
          <div class="th-acts"><button class="lk" data-th="like" data-n="${p.likes}">${sv('heart')}<span>${p.likes}</span></button><button data-th="reply">${sv('reply')}<span>${p.comments}</span></button><button class="rp" data-th="repost">${sv('repost')}<span></span></button><button data-th="share">${sv('send')}</button></div>
          <div class="th-foot">${p.comments} 条回复 · ${p.likes} 次赞</div></div></article>`;
      const list = posts.map(card).join('');
      return `${ui.seg(['为你推荐', '关注'], 0, 'pf', 'wide')}${refreshing}${store}${compose}${ui.pane('pf', 0, list)}${ui.pane('pf', 1, posts.slice(1, 3).map(card).join(''))}`;
    },
    bind: (root) => {
      const burst = (x, y, host) => { const b = document.createElement('div'); b.className = 'th-burst'; b.innerHTML = sv('heartF', 80); b.style.left = x + 'px'; b.style.top = y + 'px'; host.appendChild(b); setTimeout(() => b.remove(), 750); };
      const like = (btn, force) => {
        const on = force || !btn.classList.contains('on'); if (force && btn.classList.contains('on')) return;
        btn.classList.toggle('on', on); const n = +btn.dataset.n + (on ? 1 : 0);
        btn.querySelector('svg').innerHTML = on ? TH.heartF : TH.heart; btn.querySelector('span').textContent = n;
      };
      let lastTap = 0;
      root.addEventListener('click', (e) => {
        const t = e.target.closest('[data-th]'); if (!t) return;
        e.stopPropagation(); e.preventDefault();
        const k = t.dataset.th;
        if (k === 'like') like(t);
        else if (k === 'repost') { t.classList.toggle('on'); P.toast(t.classList.contains('on') ? '已转发' : '已取消转发'); }
        else if (k === 'reply') P.nav.push('post-detail', { id: t.closest('.th-post') && JSON.parse(t.closest('.th-post').dataset.params).id });
        else if (k === 'share') P.openSheet('share');
        else if (k === 'more') P.openActionSheet({ items: [{ t: '收藏', toast: '已收藏' }, { t: '不感兴趣', toast: '将减少此类内容' }, { t: '屏蔽', toast: '已屏蔽' }, { t: '举报', destructive: true, toast: '已提交举报' }] });
        else if (k === 'follow') { t.classList.toggle('on'); t.innerHTML = sv(t.classList.contains('on') ? 'check' : 'plus', 10); P.toast(t.classList.contains('on') ? '已关注' : '已取消关注'); }
        else if (k === 'media') {
          const now = Date.now();
          if (now - lastTap < 320) { const post = t.closest('.th-post'); const r = post.getBoundingClientRect(); const pr = root.getBoundingClientRect(); burst(e.clientX - pr.left, e.clientY - pr.top + root.scrollTop, root); like(post.querySelector('[data-th="like"]'), true); }
          lastTap = now;
        }
      }, true);
    },
  });

  /* 模板 = pages/template/index.wxml + pages/templatedetail/shelf (业主定稿原型 v21):
     顶栏(左上铃铛 · 居中「模板」)→ 立体图标 tab 主题 / 玩法 + 搜索药丸 → 主题:横版精选大卡 + 点 → 标签行(吸顶)→ 货架
     (全部主题 3 行一列 · 两小时内玩完 / 科幻异常 / 城市记忆 / 一个人也能玩 中卡);玩法:App Store 游戏卡 → 标签 → 到店互动 / 小队协作 / 城市探索.
     点标签 = 分类页;「全部分类」半屏;商家态浅色 + 悬浮发布钮 + 发布半屏(自由探索 / 城市定向 / 互动). */
  X.css('xcx-template', `
.screen[data-page="template"]{background:#000}
.screen[data-page="template"]:has(.xt.light){background:#F3F4F4}
.screen[data-page="template"]>.nav .t{font:700 18px var(--sysd)}
.screen[data-page="template"]:has(.xt.light)>.nav .t{color:#111114}
.screen[data-page="template"]:has(.xt.light)>.nav .xc-bell img{filter:none}
.xt{--fg:#F8F8F8;--fg2:rgba(255,255,255,.55);--fg3:rgba(255,255,255,.45);--fill:rgba(255,255,255,.08);--card:#17171a;--tile:#1C1C1E;--line:rgba(255,255,255,.1);--on-bg:#F8F8F8;--on-fg:#0A0A0A;--pg:#000;position:relative;color:var(--fg);padding-bottom:110px}
.xt.light{--fg:#111114;--fg2:rgba(17,17,20,.55);--fg3:rgba(17,17,20,.45);--fill:rgba(17,17,20,.06);--card:#E9E9EE;--tile:#F2F2F5;--line:rgba(17,17,20,.1);--on-bg:#111114;--on-fg:#fff;--pg:#F3F4F4}
.xt-glow{position:absolute;left:0;right:0;top:-306px;height:670px;pointer-events:none;z-index:0;background:radial-gradient(130% 75% at 50% 30%,var(--glow,rgba(0,0,0,0)) 0,rgba(0,0,0,0) 72%);transition:background .6s ease}
.xt-top{position:relative;z-index:1;display:flex;align-items:center;gap:14px;padding:4px 16px 0}
.xt-tabs{display:flex;gap:16px}
.xt-tabs button{position:relative;display:flex;flex-direction:column;align-items:center;gap:2px;padding:0 0 9px;border:0;background:none;color:var(--fg);opacity:.5;font:600 12px var(--sys);cursor:pointer;transition:opacity .25s}
.xt-tabs button img{width:40px;height:40px;transform:scale(.9);transition:transform .45s var(--spring)}
.xt-tabs button.sel{opacity:1}.xt-tabs button.sel img{transform:none}
.xt-tabs button.sel::after{content:"";position:absolute;left:50%;bottom:0;width:24px;height:2.5px;margin-left:-12px;border-radius:2px;background:var(--fg)}
.xt-search{flex:1;min-width:0;height:44px;margin-bottom:3px;display:flex;align-items:center;border:0;background:none;padding:0;cursor:pointer}
.xt-search span{flex:1;min-width:0;height:34px;padding:0 12px;border-radius:999px;background:var(--fill);display:flex;align-items:center;gap:8px;font-size:12px;color:var(--fg3);white-space:nowrap;overflow:hidden}
.xt-search img{width:16px;height:16px;opacity:.6;filter:invert(1)}.xt.light .xt-search img{filter:none}
.xt-rail{position:relative;z-index:1;display:flex;gap:10px;overflow-x:auto;padding:12px 16px 4px;scrollbar-width:none;scroll-snap-type:x mandatory}
.xt-rail::-webkit-scrollbar{display:none}
.xt-lc{flex:0 0 311px;height:184px;border-radius:20px;overflow:hidden;position:relative;background:var(--card);cursor:pointer;scroll-snap-align:start}
.xt-lc img{width:100%;height:100%;object-fit:cover;display:block}
.xt-lc .xt-cap{position:absolute;left:0;right:0;bottom:0;padding:44px 14px 12px;background:linear-gradient(180deg,rgba(0,0,0,0),rgba(0,0,0,.78));display:flex;flex-direction:column}
.xt-lc .xt-ty{font:600 11px var(--sys);letter-spacing:.02em}.ty-free{color:#8BE6C4}.ty-city{color:#CBB8FF}
.xt-lc .xt-nm{font:700 18px var(--sysd);margin-top:2px;color:#fff;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xt-lc .xt-mt{font-size:12px;color:rgba(255,255,255,.75);margin-top:2px}
.xt-dots{position:relative;z-index:1;display:flex;justify-content:center;gap:6px;padding-top:10px}
.xt-dots i{width:6px;height:6px;border-radius:3px;background:rgba(128,128,128,.4);transition:background .25s}.xt-dots i.on{width:16px;background:var(--fg);opacity:.85}
.xt-tags{position:sticky;top:100px;z-index:15;display:flex;gap:6px;overflow-x:auto;padding:10px 16px 8px;background:var(--pg);scrollbar-width:none}
.xt-tags::-webkit-scrollbar{display:none}
.xt-tg{flex-shrink:0;height:30px;padding:0 13px;border-radius:15px;display:inline-flex;align-items:center;border:0;font:500 13px var(--sys);color:var(--fg);opacity:.92;background:var(--fill);cursor:pointer}
.xt-tg.on{background:var(--on-bg);color:var(--on-fg);font-weight:600;opacity:1}
.xt-tg img{width:26px;height:26px;margin:-4px 18px -4px -8px;flex-shrink:0}
.xt-tg.more{color:var(--fg2)}
.xt-h5{display:flex;align-items:center;gap:2px;padding:22px 16px 0;font:700 19px var(--sysd)}
.xt-h5 img{width:17px;height:17px}.xt:not(.light) .xt-h5 img{filter:invert(1)}
.xt-col{flex:0 0 311px;display:flex;flex-direction:column}
.xt-r5{display:flex;align-items:center;gap:12px;padding:7px 0;cursor:pointer}
.xt-r5 img{width:104px;height:64px;border-radius:12px;flex-shrink:0;object-fit:cover;background:var(--card)}
.xt-r5 .xt-tx{flex:1;min-width:0;align-self:stretch;display:flex;flex-direction:column;justify-content:center;border-bottom:.5px solid var(--line);padding-bottom:7px;margin-bottom:-7px}
.xt-r5:last-child .xt-tx{border-bottom:0}
.xt-r5 b{font:600 14.5px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xt-r5 .xt-sb{font-size:12.5px;color:var(--fg3);margin-top:2px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xt-r5 .xt-mt{font-size:11px;color:var(--fg3);margin-top:4px;display:flex;gap:6px;align-items:center;white-space:nowrap}
.xt-tb{font:700 10.5px/1.2 var(--sys);padding:2px 6px;border-radius:5px}
.tb-free{background:rgba(111,216,176,.14);color:#7FE0BB}.tb-city{background:rgba(183,155,255,.16);color:#C9B5FF}
.xt.light .tb-free{color:#3FBF8E}.xt.light .tb-city{color:#A68BFF}
.xt-mc{flex:0 0 212px;cursor:pointer}
.xt-mc img{width:212px;height:119px;border-radius:14px;display:block;object-fit:cover;background:var(--card)}
.xt-mc b{display:block;font:600 14px var(--sys);margin-top:8px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xt-mc span{display:block;font-size:11.5px;color:var(--fg3);margin-top:2px}
.xt-ap{flex:0 0 318px;cursor:pointer;scroll-snap-align:start}
.xt-ap .xt-eb{display:block;font:600 12px var(--sys)}
.xt-ap .xt-bl{margin-top:2px;font-size:20px;line-height:1.25;height:2.5em;color:var(--fg2);overflow:hidden;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical}
.xt-ap .xt-bl b{color:var(--fg);font-weight:400}
.xt-ap .xt-cd{margin-top:10px;height:204px;border-radius:16px;position:relative;overflow:hidden;background:var(--tile);box-shadow:0 2px 8px rgba(0,0,0,.25)}
.xt-ap .xt-cd>img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.xt-ap .xt-bz{position:absolute;left:0;right:0;bottom:0;height:46%;backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px);-webkit-mask-image:linear-gradient(to bottom,transparent,#000 50%);mask-image:linear-gradient(to bottom,transparent,#000 50%)}
.xt-ap .xt-tn{position:absolute;left:0;right:0;bottom:0;height:46%}
.xt-ap .xt-br{position:absolute;left:0;right:0;bottom:0;height:62px;display:flex;align-items:center;gap:10px;padding:0 12px;color:#fff}
.xt-ap .xt-br>img{width:40px;height:40px;flex-shrink:0}
.xt-ap .xt-br div{flex:1;min-width:0;display:flex;flex-direction:column}.xt-ap .xt-br b{font:600 14px var(--sys)}.xt-ap .xt-br small{font-size:12px;color:rgba(255,255,255,.75)}
.xt-ap .xt-br span{flex-shrink:0;height:28px;padding:0 18px;border-radius:14px;display:flex;align-items:center;font:700 14px var(--sys);color:#007AFF;background:rgba(235,235,245,.92)}
.xt-col.g{flex:0 0 290px;overflow:hidden}
.xt-r16{display:flex;align-items:center;gap:12px;padding:7px 0;cursor:pointer}
.xt-r16 img{width:60px;height:60px;padding:4px;box-sizing:border-box;border-radius:50%;flex-shrink:0;background:radial-gradient(closest-side,rgba(255,255,255,.12),rgba(255,255,255,0))}
.xt-r16 div{flex:1;min-width:0;display:flex;flex-direction:column}.xt-r16 b{font:500 15px var(--sys)}.xt-r16 small{font-size:13px;color:var(--fg2);margin-top:2px}
.xt-ch9{display:flex;align-items:center;gap:12px;padding:16px 16px 6px}
.xt-ch9 img{width:64px;height:64px;padding:6px;box-sizing:border-box;border-radius:50%;background:radial-gradient(closest-side,rgba(255,255,255,.14),rgba(255,255,255,0))}
.xt-ch9 b{font:700 22px var(--sysd);letter-spacing:-.01em}
.xt-tci{margin:16px 16px 0;display:block;cursor:pointer}
.xt-tci>img{width:100%;height:193px;border-radius:16px;display:block;object-fit:cover;background:var(--card)}
.xt-tci .xt-tx{padding:10px 2px 14px;border-bottom:.5px solid var(--line);display:flex;flex-direction:column}
.xt-tci .xt-ty{font:600 11.5px var(--sys)}.xt-tci b{font:700 18px var(--sysd);margin-top:3px}.xt-tci .xt-sb{font-size:13px;color:var(--fg2);margin-top:2px}.xt-tci p{margin:6px 0 0;font-size:13px;line-height:1.55;color:var(--fg3)}
.xt-gg{display:grid;grid-template-columns:1fr 1fr;gap:18px 12px;padding:14px 16px 0}
.xt-gg>div{min-width:0;display:flex;flex-direction:column;cursor:pointer}
.xt-gg .xt-im{width:100%;padding-top:100%;position:relative;border-radius:14px;overflow:hidden;background:var(--tile)}
.xt-gg .xt-im img{position:absolute;left:19%;top:19%;width:62%;height:62%;object-fit:contain}
.xt-gg b{font:600 15px var(--sys);margin-top:8px}.xt-gg small{font-size:12.5px;color:var(--fg2);margin-top:2px}
.xt-note{display:block;margin:8px 16px;padding:12px 14px;border-radius:12px;background:rgba(255,255,255,.08);color:#F8F8F8;font-size:13px;border:0;text-align:left;width:calc(100% - 32px);cursor:pointer}
.xt-fab{position:sticky;bottom:96px;margin:-42px 16px 0 auto;z-index:30;width:42px;height:42px;border-radius:999px;border:0;background:#F8F8F8;color:#0A0A0A;display:grid;place-items:center;box-shadow:0 6px 18px rgba(0,0,0,.35);cursor:pointer}
.xt.light ~ .xt-fab,.xt-fab.dk{background:#111114;color:#fff}
.xt-at h5{margin:16px 0 8px;font:600 11px var(--sys);color:#C7C7C7}.xt-at .xt-w{display:flex;flex-wrap:wrap;gap:8px 6px}
.xt-at .xt-tg{background:rgba(255,255,255,.1);color:#F8F8F8}
`);
  const PROP = (k) => `assets/xcx/props/${k}.png`;
  const TT = () => data.topics.map((t, i) => Object.assign({}, t, {
    type: t.tag === '自由探索' ? 'free' : 'city', typeName: t.tag === '玩法' ? '城市定向' : t.tag,
    hours: [4, 5, 6, 3, 3, 2][i] || 3, glow: ['hsla(31,35%,34%,.85)', 'hsla(18,42%,34%,.85)', 'hsla(209,35%,34%,.85)', 'hsla(26,35%,34%,.85)', 'hsla(97,35%,34%,.85)', 'hsla(211,35%,34%,.85)'][i],
    desc: t.sub + '。' + t.meta + '，跟着线索走完一条城市路线。',
  }));
  // art.js TOPIC_TAG_GROUPS / TOPIC_ROW, matched to the prototype's six topics (tags with nothing under them do not show)
  const TOPIC_TAGS = [
    ['类型', [['explore', '城市探索', 'cat-city', ['t1', 't2', 't4']], ['survival', '生存逃脱', 'tag-firstaid', ['t3']], ['life', '生活实用', 'cat-life', ['t6']]]],
    ['风格', [['nostalgia', '怀旧人文', 'tag-lamp', ['t2', 't5']], ['calm', '治愈放松', 'cat-indoor', ['t4', 't5']]]],
    ['适合谁', [['solo', '一个人', 'cat-solo', ['t1', 't2', 't3', 't4', 't5', 't6']], ['date', '约会', 'tag-balloon', ['t1', 't2']], ['newcomer', '初来上海', 'tag-suitcase', ['t1', 't2']]]],
    ['时长', [['t2h', '两小时内', 'cat-quick', ['t6']], ['halfday', '半天', 'tag-clocktower', ['t1', 't2', 't3', 't4', 't5']]]],
  ];
  const TOPIC_ROW = ['explore', 'survival', 'nostalgia', 'solo', 't2h'];
  // game-covers.js GAMES + art.js FEATURED_GAMES
  const GAMES = [['今晚的暗号', 'secret-code', 'shop', '说出暗号拿奖励'], ['老板的秘密题', 'secret-question', 'shop', '答对店铺小问题'], ['拍下这一刻', 'photo-moment', 'city', '一张照片过关'], ['收集这枚风味印章', 'flavor-stamp', 'shop', '到店集印章'], ['新品盲测局', 'blind-test', 'shop', '抢先试新品'], ['今日搭配任务', 'style-mission', 'shop', '搭出今日风格'], ['集合点亮', 'gather', 'team', '到点领身份'], ['小队竞速点亮', 'team-race', 'team', '抢先点亮目标'], ['街角谜题', 'street-puzzle', 'city', '找线索解暗号'], ['城市取景任务', 'city-camera', 'city', '按主题拍一张'], ['城市接力棒', 'relay', 'team', '解题传给下一队'], ['今日角色任务', 'role-mission', 'team', '抽身份做任务'], ['招牌菜限时盲猜', 'signature-dish', 'shop', '限时猜菜名'], ['咖啡风味人格', 'coffee-personality', 'shop', '两题测风味'], ['分支故事接力', 'branch-story', 'team', '轮流讲故事'], ['细节观察挑战', 'detail-observation', 'city', '90 秒找细节'], ['一桌任务宾果', 'table-bingo', 'team', '同桌破冰'], ['小队能量接力', 'team-energy', 'team', '小队答题接力'], ['闭眼味觉师', 'blind-taste', 'shop', '闭眼猜味道'], ['沉默点单', 'silent-order', 'shop', '不说话点单'], ['便利店调酒师', 'diy-drink', 'shop', '调一杯起个名'], ['治愈音乐角', 'music-corner', 'shop', '听完一首歌'], ['午夜电台', 'midnight-radio', 'shop', '只在深夜开放'], ['低碳行动', 'low-carbon', 'city', '步数换爪印'], ['今日城市签', 'daily-city-sign', 'city', '每天一张签']];
  const FEAT = [['一桌任务宾果', '三项任务，一桌人。', '等餐时抽三张卡，同桌一起完成。', '#2f3636'], ['分支故事接力', '轮到你讲下一段。', '2–4 人接力，故事走向由你们决定。', '#423c23'], ['招牌菜限时盲猜', '60 秒猜出招牌。', '看三条线索，抢先说出店里的招牌菜。', '#4e4a4a'], ['闭眼味觉师', '闭上眼，尝一口。', '从四个选项里猜出杯里是什么。', '#764a22'], ['城市取景任务', '拍下今天的城市。', '按主题找画面，一张照片就过关。', '#483933'], ['小队竞速点亮', '谁先到，谁点亮。', '和队友分头出发，抢先点亮目标点。', '#262f3f'], ['拍下这一刻', '把这一刻拍下来。', '一张照片，完成今天的城市任务。', '#392b3a'], ['咖啡风味人格', '测测你的咖啡人格。', '两道选择题，抽一张专属风味卡。', '#373d41']];
  const GRP = { shop: ['到店互动', '#FF9F0A'], team: ['小队协作', '#0A84FF'], city: ['城市探索', '#30D158'] };
  const GAME_TAGS = [
    ['用途', [['promo', '营销引流', 'tag-promo', ['今晚的暗号', '老板的秘密题', '收集这枚风味印章', '新品盲测局', '招牌菜限时盲猜', '咖啡风味人格']], ['plugin', '插件玩法', 'tag-map', ['拍下这一刻', '集合点亮', '今日角色任务', '城市接力棒', '今日城市签', '午夜电台', '治愈音乐角']], ['icebreak', '社交破冰', 'tag-icebreak', ['一桌任务宾果', '分支故事接力', '便利店调酒师', '今日搭配任务']], ['teambuild', '团建', 'tag-teambuild', ['小队能量接力', '小队竞速点亮', '一桌任务宾果', '分支故事接力']]]],
    ['玩法', [['riddle', '解谜', 'tag-puzzle', ['街角谜题', '今晚的暗号', '老板的秘密题', '细节观察挑战']], ['quiz', '问答抢答', 'tag-quiz', ['老板的秘密题', '招牌菜限时盲猜', '咖啡风味人格', '小队能量接力']], ['blind', '盲猜盲测', 'tag-blind', ['闭眼味觉师', '新品盲测局', '招牌菜限时盲猜']], ['photo', '拍照打卡', 'tag-photo', ['拍下这一刻', '城市取景任务']]]],
    ['题材', [['sport', '运动', 'tag-ball', ['低碳行动', '小队竞速点亮']], ['versus', '竞技对抗', 'tag-trophy', ['小队竞速点亮', '小队能量接力', '招牌菜限时盲猜']], ['taste', '味觉', 'tag-taste', ['闭眼味觉师', '便利店调酒师', '咖啡风味人格']], ['music', '音乐', 'tag-music', ['治愈音乐角', '午夜电台']]]],
    ['时间', [['quick', '5 分钟内', 'tag-quick', ['拍下这一刻', '今日城市签', '咖啡风味人格', '招牌菜限时盲猜']], ['night', '深夜限定', 'tag-night', ['午夜电台']], ['daily', '每日一次', 'tag-daily', ['今日城市签', '今日搭配任务', '今日角色任务']]]],
  ];
  const GAME_ROW = ['promo', 'plugin', 'riddle', 'sport', 'versus', 'icebreak', 'taste', 'quick'];
  const flat = (g) => g.reduce((a2, x) => a2.concat(x[1]), []);
  const tagBtn = (t, on, kind) => `<button class="xt-tg${on ? ' on' : ''}" data-xt-tag="${t[0]}" data-xt-kind="${kind}" aria-label="${esc(t[1])}"><img src="${PROP(t[2])}" alt="">${esc(t[1])}</button>`;
  const r5 = (t) => `<div class="xt-r5" data-push="template-detail" data-params='{"id":"${t.id}"}' role="button" aria-label="${esc(t.title)}"><img src="${t.img}" alt="" loading="lazy"><div class="xt-tx"><b>${esc(t.title)}</b><span class="xt-sb">${esc(t.sub)}</span><span class="xt-mt"><span class="xt-tb tb-${t.type}">${esc(t.typeName)}</span><span>${esc(t.meta)}</span></span></div></div>`;
  const mc = (t) => `<div class="xt-mc" data-push="template-detail" data-params='{"id":"${t.id}"}' role="button" aria-label="${esc(t.title)}"><img src="${t.img}" alt="" loading="lazy"><b>${esc(t.title)}</b><span>${esc(t.meta)}</span></div>`;
  const gameRow = (g) => `<div class="xt-r16" data-push="template-detail" data-params='${esc(JSON.stringify({ id: 'g-' + g[1] }))}' role="button" aria-label="${esc(g[0])}"><img src="${PROP(g[1])}" alt="" loading="lazy"><div><b>${esc(g[0])}</b><small>${esc(g[3])}</small></div></div>`;
  const cols = (arr2, n) => { const out = []; for (let i = 0; i < arr2.length; i += n) out.push(arr2.slice(i, i + n)); return out; };
  const topicPane = (tf) => {
    const T = TT();
    const feat = `<div class="xt-rail" data-xt="rail">${T.map((t) => `<div class="xt-lc" data-push="template-detail" data-params='{"id":"${t.id}"}' data-glow="${t.glow}" role="button" aria-label="${esc(t.title)}"><img src="${t.img}" alt=""><div class="xt-cap"><span class="xt-ty ty-${t.type}">${esc(t.typeName)}</span><span class="xt-nm">${esc(t.title)}</span><span class="xt-mt">${esc(t.meta)}</span></div></div>`).join('')}</div><div class="xt-dots" data-xt="dots">${T.map((_, i) => `<i class="${i ? '' : 'on'}"></i>`).join('')}</div>`;
    const all = flat(TOPIC_TAGS);
    const tags = `<div class="xt-tags"><button class="xt-tg${tf ? '' : ' on'}" data-xt-tag="all" data-xt-kind="topic">全部</button>${TOPIC_ROW.map((k) => tagBtn(all.find((x) => x[0] === k), tf === k, 'topic')).join('')}<button class="xt-tg more" data-sheet="xtAll" data-params='{"kind":"topic"}' aria-label="全部分类">全部分类</button></div>`;
    let body;
    if (tf) {
      const tag = all.find((x) => x[0] === tf);
      body = `<div class="xt-ch9"><img src="${PROP(tag[2])}" alt=""><b>${esc(tag[1])}</b></div>${T.filter((t) => tag[3].includes(t.id)).map((t) => `<div class="xt-tci" data-push="template-detail" data-params='{"id":"${t.id}"}' role="button" aria-label="${esc(t.title)}"><img src="${t.img}" alt="" loading="lazy"><div class="xt-tx"><span class="xt-ty ty-${t.type}">${esc(t.typeName)} · ${esc(t.meta)}</span><b>${esc(t.title)}</b><span class="xt-sb">${esc(t.sub)}</span><p>${esc(t.desc)}</p></div></div>`).join('')}`;
    } else {
      const shelves = [['两小时内玩完', T.filter((t) => t.hours <= 2)], ['科幻异常', []], ['城市记忆', T.filter((t) => ['t2', 't5'].includes(t.id))], ['一个人也能玩', T]].filter((x) => x[1].length);
      body = `<div class="xt-h5"><span>全部主题</span><img src="assets/xcx/tpl-chev.svg" alt=""></div><div class="xt-rail">${cols(T, 3).map((c) => `<div class="xt-col">${c.map(r5).join('')}</div>`).join('')}</div>${shelves.map(([h, it]) => `<div class="xt-h5"><span>${h}</span><img src="assets/xcx/tpl-chev.svg" alt=""></div><div class="xt-rail">${it.map(mc).join('')}</div>`).join('')}`;
    }
    return feat + tags + body;
  };
  const gamePane = (gf) => {
    const byT = (t) => GAMES.find((g) => g[0] === t);
    const feat = `<div class="xt-rail">${FEAT.map(([t, lead, rest, tint]) => { const g = byT(t); return `<div class="xt-ap" data-push="template-detail" data-params='${esc(JSON.stringify({ id: 'g-' + g[1] }))}' role="button" aria-label="${esc(t)}"><span class="xt-eb" style="color:${GRP[g[2]][1]}">${GRP[g[2]][0]}</span><div class="xt-bl"><b>${esc(lead)}</b>${esc(rest)}</div><div class="xt-cd"><img src="assets/topic-template/covers/game-${g[1]}.jpg" alt="" loading="lazy"><span class="xt-bz"></span><span class="xt-tn" style="background:linear-gradient(to bottom,rgba(0,0,0,0),${tint}cc 45%,${tint})"></span><div class="xt-br"><img src="${PROP(g[1])}" alt=""><div><b>${esc(t)}</b><small>${esc(g[3])}</small></div><span>使用</span></div></div></div>`; }).join('')}</div>`;
    const all = flat(GAME_TAGS);
    const tags = `<div class="xt-tags"><button class="xt-tg${gf ? '' : ' on'}" data-xt-tag="all" data-xt-kind="game">全部</button>${GAME_ROW.map((k) => tagBtn(all.find((x) => x[0] === k), gf === k, 'game')).join('')}<button class="xt-tg more" data-sheet="xtAll" data-params='{"kind":"game"}' aria-label="全部分类">全部分类</button></div>`;
    let body;
    if (gf) {
      const tag = all.find((x) => x[0] === gf);
      body = `<div class="xt-ch9"><img src="${PROP(tag[2])}" alt=""><b>${esc(tag[1])}</b></div><div class="xt-gg">${GAMES.filter((g) => tag[3].includes(g[0])).map((g) => `<div data-push="template-detail" data-params='${esc(JSON.stringify({ id: 'g-' + g[1] }))}' role="button" aria-label="${esc(g[0])}"><div class="xt-im"><img src="${PROP(g[1])}" alt="" loading="lazy"></div><b>${esc(g[0])}</b><small>${esc(g[3])}</small></div>`).join('')}</div>`;
    } else body = Object.keys(GRP).map((k) => `<div class="xt-h5"><span>${GRP[k][0]}</span><img src="assets/xcx/tpl-chev.svg" alt=""></div><div class="xt-rail">${cols(GAMES.filter((g) => g[2] === k), 3).map((c) => `<div class="xt-col g">${c.map(gameRow).join('')}</div>`).join('')}</div>`).join('');
    return feat + tags + body;
  };
  P.page({
    id: 'template', title: '模板', area: '核心', route: '/pages/template/index', large: false,
    states: ['normal', 'game', 'category', 'loading', 'empty', 'error', 'merchant', 'merchant-locked', 'merchant-error', 'publish-error'],
    refs: { normal: 'B59-template-index' },
    nav: { title: '模板', keepLeft: true, left: `<button class="xc-bell" data-push="im-list" aria-label="消息"><img src="assets/xcx/icon_bell.svg" alt=""></button>` },
    dockHide: true, plus: { sheet: 'xtPub' },
    sheets: {
      // components/cy/publish-sheet: 自由探索 / 城市定向 / 互动
      xtPub: (ctx) => { const tn = ctx.state === 'publish-error' ? '发布信息尚未就绪，请稍后重试' : ''; return `${P.ui.sheetHead ? P.ui.sheetHead('发布', false) : '<h4>发布</h4>'}<div class="group" style="margin:0 16px 20px">${[['自由探索', 'publish-topic'], ['城市定向', 'publish-topic'], ['互动', 'publish-template']].map(([t, to]) => ui.cell({ title: t, on: tn ? { toast: tn } : { push: to } })).join('')}</div>`; },
      // shelf「全部分类」:按组列出当前 tab 的全部标签
      xtAll: (ctx) => { const kind = (ctx.params && ctx.params.kind) || (document.querySelector('.screen[data-page="template"] .xt[data-kind]') || { dataset: {} }).dataset.kind || 'topic'; const G = kind === 'game' ? GAME_TAGS : TOPIC_TAGS; return `${P.ui.sheetHead ? P.ui.sheetHead('全部分类', false) : '<h4>全部分类</h4>'}<div class="pad xt-at" style="padding-bottom:20px">${G.map(([g, tags]) => `<h5>${g}</h5><div class="xt-w">${tags.map((t) => tagBtn(t, false, kind)).join('')}</div>`).join('')}</div>`; },
    },
    bind: (root, ctx) => {
      const wrap = root.querySelector('.xt'); if (!wrap) return;
      const draw = (kind, tag) => { wrap.dataset.kind = kind; wrap.dataset.tag = tag || ''; const pane = wrap.querySelector('[data-xt="pane"]'); pane.innerHTML = kind === 'game' ? gamePane(tag) : topicPane(tag); wrap.querySelectorAll('.xt-tabs button').forEach((b) => b.classList.toggle('sel', b.dataset.xtTab === kind)); hook(); };
      const hook = () => {
        const rail = wrap.querySelector('[data-xt="rail"]'); const dots = wrap.querySelectorAll('[data-xt="dots"] i');
        const glow = (k) => { const c = rail && rail.children[k]; wrap.style.setProperty('--glow', wrap.dataset.kind === 'game' || !c ? 'rgba(0,0,0,0)' : c.dataset.glow); };
        glow(0);
        if (rail) rail.addEventListener('scroll', () => { const k = Math.round(rail.scrollLeft / 321); dots.forEach((d, i) => d.classList.toggle('on', i === k)); glow(k); }, { passive: true });
      };
      wrap.addEventListener('click', (e) => {
        const tb = e.target.closest('[data-xt-tab]'); if (tb) { draw(tb.dataset.xtTab, ''); return; }
        const tg = e.target.closest('[data-xt-tag]'); if (tg) { const t = tg.dataset.xtTag; draw(tg.dataset.xtKind, t === 'all' ? '' : t); root.scrollTo({ top: 0, behavior: 'smooth' }); }
      });
      // tags picked inside the 全部分类 sheet
      const sh = (e) => { const tg = e.target.closest('#sheet [data-xt-tag]'); if (!tg || !root.isConnected) return; P.closeOverlays(); draw(tg.dataset.xtKind, tg.dataset.xtTag); };
      document.addEventListener('click', sh, true);
      hook();
    },
    render: ({ state }) => {
      const merchant = /^merchant|publish-error/.test(state);
      const kind = state === 'game' ? 'game' : 'topic';
      const tag = state === 'category' ? 'explore' : '';
      const top = `<div class="xt-glow" aria-hidden="true"></div><div class="xt-top"><div class="xt-tabs" role="tablist">${[['topic', '主题', 'assets/core/tpl-tab-topic.svg'], ['game', '玩法', 'assets/core/tpl-tab-game.svg']].map(([k, t, ic]) => `<button role="tab" class="${k === kind ? 'sel' : ''}" data-xt-tab="${k}" aria-label="${t}"><img src="${ic}" alt="">${t}</button>`).join('')}</div><button class="xt-search" data-push="search" aria-label="${merchant ? '搜索主题与玩法模板' : '搜索主题与玩法'}"><span><img src="assets/xcx/tpl-search.svg" alt="">${merchant ? '搜索主题与玩法模板' : '搜索主题与玩法'}</span></button></div>`;
      const note = state === 'merchant-error' ? `<button class="xt-note" data-busy data-busy-then='{"state":"merchant"}'>岗位权限没加载出来，点此重试</button>`
        : state === 'publish-error' ? `<button class="xt-note" data-busy data-busy-then='{"state":"merchant"}'>发布信息没加载出来，点此重试</button>`
          : state === 'merchant-locked' ? '<div class="xt-note" style="cursor:default">仅店主、店长可发布和复制</div>' : '';
      let pane;
      if (state === 'loading') pane = `<div style="min-height:240px;padding-top:12px">${X.skList(3)}</div>`;
      else if (state === 'error') pane = `<div style="min-height:240px">${X.error({ size: 'lg', title: '模板加载失败' })}</div>`;
      else if (state === 'empty') pane = `<div style="min-height:240px">${X.empty({ size: 'lg', glyph: 'tray', title: '还没有主题' })}</div>`;
      else pane = kind === 'game' ? gamePane('') : topicPane(tag);
      const fab = state === 'merchant' || state === 'publish-error' ? `<button class="xt-fab dk" data-sheet="xtPub" aria-label="发布">${I('plus', 22)}</button>` : state === 'normal' ? `<button class="xt-fab" data-sheet="xtPub" aria-label="发布">${I('plus', 22)}</button>` : '';
      return `${note}<div class="xt" data-kind="${kind}" data-tag="${tag}">${top}<div data-xt="pane">${pane}</div></div>${fab}`;
    },
  });

  /* 主页 = pages/member/index/index → subpackageMember/components/cy/profile (viewer="self", 玩家深色):
     模糊封面 → 顶栏(设置 · 主页)→ 身份头(头像环/编辑/在线点 · 昵称 · Lv · 城市 · 连续探索)→ 关注/粉丝 → 票夹 →
     cy-tabs fill 我的 / 帖文 / 成就 / 关于;积分任务半屏(如何获取积分). */
  X.css('xcx-me', `
.screen[data-page="me"]{background:#000}
.screen[data-page="me"]>.nav .xm-t{font:700 18px var(--sysd);letter-spacing:.5px}
.xm-set{width:44px;height:44px;display:grid;place-items:center;border:0;background:none;padding:0;cursor:pointer}
.xm-set img{width:18px;height:18px;filter:brightness(0) invert(1)}
.xm-hero{position:sticky;top:0;height:0;z-index:-1;pointer-events:none}
.xm-hero>div{position:absolute;left:0;right:0;top:0;height:440px;overflow:hidden}
.xm-hero img{width:110%;height:110%;margin:-5%;object-fit:cover;filter:blur(5px);opacity:.92;transform:scale(1.02)}
.xm-hero>i{position:absolute;left:0;right:0;top:0;height:450px;background:linear-gradient(180deg,rgba(2,1,4,0) 0%,rgba(2,1,4,0) 56%,rgba(2,1,4,.1) 66%,rgba(2,1,4,.26) 75%,rgba(2,1,4,.46) 82%,rgba(2,1,4,.66) 88%,rgba(2,1,4,.84) 93%,rgba(2,1,4,.95) 97%,#000 100%)}
.xm-body{padding:4px 16px 96px;color:#F8F8F8}
.xm-id{margin-bottom:16px;padding-top:4px}
.xm-gamer{display:flex;gap:12px;padding:10px 4px 14px;align-items:flex-start}
.xm-avw{position:relative;flex:none;cursor:pointer}
.xm-ring{width:66px;height:66px;border-radius:50%;padding:2px;box-sizing:border-box;background:#7A5CFF}
.xm-ring img{width:100%;height:100%;border-radius:50%;border:1.5px solid #000;box-sizing:border-box;display:block;object-fit:cover;background:#141416}
.xm-edit{position:absolute;top:0;right:0;width:18px;height:18px;border-radius:50%;background:#0A0A0B;border:1px solid rgba(255,255,255,.16);display:grid;place-items:center}
.xm-edit img{width:9px;height:9px;filter:invert(1)}
.xm-dot{position:absolute;bottom:3px;right:3px;width:11px;height:11px;border-radius:50%;background:#E8E8E8;border:2px solid #000}
.xm-main{flex:1;min-width:0}
.xm-name{font:700 18px/1.2 var(--sysd)}
.xm-lv{margin-top:4px;font:600 12px var(--sys);color:#C7C7C7}
.xm-meta{margin-top:5px;display:flex;flex-wrap:wrap;gap:8px;font-size:11px;color:#F8F8F8}
.xm-meta span{display:inline-flex;align-items:center;gap:4px}
.xm-stats{display:flex;align-items:center;padding:12px 0}
.xm-stats>div{flex:1;display:flex;flex-direction:column;align-items:center;gap:4px;cursor:pointer}
.xm-stats b{font:700 18px var(--sysd)}.xm-stats span{font-size:11px}
.xm-stats i{width:0;height:26px;border-left:1px solid #A8A8A8}
.xm-act{display:flex;gap:8px;margin:6px 0 10px}
.xm-pri{flex:1;height:44px;border:0;border-radius:16px;background:rgba(255,255,255,.8);color:#000;font:700 14px var(--sys);display:flex;align-items:center;justify-content:center;gap:4px;cursor:pointer}
.xm-pri:active{opacity:.88}
.xm-tabs{margin:0 0 16px}
.xm-tabs .cyt-fill{border-bottom:0}
.xm-tabs .cyt-fill button{color:rgba(255,255,255,.82);text-shadow:0 1px 6px rgba(0,0,0,.75)}
.xm-tabs .cyt-fill button.sel{color:#F8F8F8}
.xm-sh{display:flex;align-items:center;justify-content:space-between;margin:4px 0 7px}
.xm-sh b{font:700 16px var(--sysd)}
.xm-link{min-height:44px;display:inline-flex;align-items:center;gap:4px;font-size:12px;color:#C7C7C7;border:0;background:none;padding:0;cursor:pointer}
.xm-st{font:700 18px var(--sysd);margin:14px 0 8px}
.xm-st.flush{margin-top:0}
.xm-hs{display:flex;gap:10px;overflow-x:auto;margin-bottom:12px;padding-bottom:4px;scrollbar-width:none}
.xm-ord{position:relative;flex:none;width:250px;height:150px;border-radius:20px;overflow:hidden;background:linear-gradient(160deg,#5B6670,#2A2F35);cursor:pointer;box-shadow:0 2px 8px rgba(0,0,0,.25)}
.xm-ord img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.xm-ord .sh{position:absolute;left:0;right:0;bottom:0;height:88%;background:linear-gradient(180deg,rgba(48,48,48,0),rgba(48,48,48,.5) 45%,rgba(58,58,58,.85))}
.xm-ord .tg{position:absolute;left:12px;top:12px;padding:3px 8px;border-radius:999px;font:700 11px/1.5 var(--sys);background:rgba(255,255,255,.92);color:#141414}
.xm-ord .bd{position:absolute;left:0;right:0;bottom:0;padding:0 16px 16px;display:flex;flex-direction:column;gap:3px}
.xm-ord .bd b{font:800 20px/1.25 var(--sysd);color:#fff;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xm-ord .bd small{font-size:11px;color:rgba(255,255,255,.72)}
.xm-proj{display:flex;align-items:center;gap:10px;flex:none;width:320px;box-sizing:border-box;padding:12px;background:#0A0A0B;border-radius:12px;cursor:pointer}
.xm-proj img{width:60px;height:60px;border-radius:8px;object-fit:cover;flex:none;background:#141416}
.xm-proj div{flex:1;min-width:0;display:flex;flex-direction:column}
.xm-proj b{font:700 14px/1.3 var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.xm-proj small{margin-top:4px;font-size:11px;color:#A8A8A8}
.xm-proj span{flex:none;padding:4px 10px;border-radius:999px;background:#141416;font:600 12px var(--sys);color:#C7C7C7}
.xm-cell{margin-top:12px;border-radius:12px;background:#0A0A0B;overflow:hidden}
.xm-cell button{width:100%;min-height:48px;display:flex;align-items:center;justify-content:space-between;padding:0 16px;border:0;background:none;color:#F8F8F8;font:400 14px var(--sys);cursor:pointer}
.xm-cell svg{color:#A8A8A8}
.xm-assets{display:flex;gap:10px;margin:0 0 12px}
.xm-asset{flex:1;min-width:0;min-height:88px;display:flex;flex-direction:column;justify-content:space-between;padding:14px 12px;border-radius:16px;background:#141416;border:.5px solid rgba(255,255,255,.08);box-sizing:border-box;cursor:pointer}
.xm-asset .h{display:flex;align-items:center;justify-content:space-between;font-size:12px;color:#A8A8A8}
.xm-asset .v{margin-top:8px;font:700 32px/1.1 var(--sysd);color:#F8F8F8;font-variant-numeric:tabular-nums}
.xm-gs{display:flex;align-items:center;justify-content:space-between;padding:4px 4px 10px}
.xm-gs .xm-m{display:flex;align-items:center;gap:6px;cursor:pointer}
.xm-gs .g{width:22px;height:22px;border-radius:50%;background:#141416;border:1px solid rgba(255,255,255,.16);font:600 11px var(--sys);display:grid;place-items:center}
.xm-gs .n{font:600 28px/1 var(--sysd)}
.xm-gs button{min-height:44px;font-size:12px;color:#A8A8A8;background:none;border:0;cursor:pointer;padding:0 4px}
.xm-rank{border-radius:12px;padding:14px 16px;margin-bottom:12px;background:#1C1C1E;cursor:pointer}
.xm-rank .tt{display:block;margin-bottom:9px;font-size:12px;color:rgba(255,255,255,.92)}
.xm-rank .bd{display:flex;align-items:center}
.xm-rank .xm-l{flex:1}.xm-rank .xm-l b{font:600 22px/1.1 var(--sysd)}.xm-rank .xm-l small,.xm-rank .xm-r em{display:block;margin-top:3px;font-size:12px;color:#B8F5D8;font-style:normal}
.xm-rank .sp{width:1px;height:32px;background:rgba(255,255,255,.25);margin:0 12px}
.xm-rank .xm-r{flex:1;text-align:right}.xm-rank .xm-r small{display:block;font-size:11px;color:rgba(255,255,255,.8)}.xm-rank .xm-r b{display:block;margin-top:3px;font:600 14px var(--sys)}
.xm-rank .cmp{margin-top:10px;height:36px;border-radius:999px;background:rgba(0,0,0,.22);font:600 12px var(--sys);display:flex;align-items:center;justify-content:center;gap:4px}
.xm-album{margin-top:8px;padding:8px 0 16px}
.xm-album .xm-hd{display:flex;align-items:center;justify-content:space-between;min-height:44px;font-size:12px;color:#C7C7C7;cursor:pointer}
.xm-album .xm-row{display:flex;gap:8px;margin-top:8px}
.xm-pile{position:relative;flex:1;height:118px;perspective:320px;cursor:pointer}
.xm-pile .p3{position:absolute;left:0;right:0;top:0;height:88px;transform-style:preserve-3d;transform:rotateX(10deg) rotateY(-12deg);transition:transform .35s var(--ease)}
.xm-pile:active .p3{transform:rotateX(0) rotateY(6deg)}
.xm-pile .c{position:absolute;left:50%;top:4px;width:62px;height:76px;margin-left:-31px;display:flex;align-items:center;justify-content:center}
.xm-pile .c img{width:100%;height:100%;object-fit:contain;filter:drop-shadow(0 5px 7px rgba(0,0,0,.35))}
.xm-pile .c0{transform:translate3d(-11px,2px,-18px) rotate(-8deg);opacity:.4}.xm-pile .c1{transform:translate3d(9px,1px,-9px) rotate(6deg);opacity:.65}
.xm-pile .xm-t{position:absolute;left:0;right:0;bottom:0;text-align:center;font:600 12px var(--sys)}
.xm-pub{display:flex;gap:8px;padding:12px 0}
.xm-pub div{flex:1;min-height:80px;border-radius:16px;background:#141416;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px}
.xm-pub b{font:700 18px var(--sysd)}.xm-pub span{font-size:11px;color:#C7C7C7}
.xm-ah{display:flex;align-items:center;justify-content:space-between}
.xm-ah button{min-height:44px;padding:0 8px;display:flex;align-items:center;gap:4px;color:#0A84FF;background:none;border:0;font:400 12px var(--sys);cursor:pointer}
.xm-card{background:#141416;border:.5px solid rgba(255,255,255,.08);border-radius:12px;padding:12px 14px;margin-bottom:4px;font-size:14px;line-height:1.55;color:#C7C7C7}
.xm-tags{display:flex;flex-wrap:wrap;gap:6px;margin-bottom:8px}
.xm-tag{display:inline-flex;align-items:center;gap:4px;font:400 12px var(--sys);padding:4px 9px;border-radius:999px;background:#0A0A0B;border:1px solid rgba(255,255,255,.08);color:#F8F8F8;cursor:pointer}
.xm-bens{padding:4px 14px;margin-bottom:4px}
.xm-ben{display:flex;align-items:center;gap:8px;padding:11px 0;border-bottom:.5px solid rgba(255,255,255,.08);cursor:pointer}
.xm-ben:last-child{border-bottom:0}
.xm-ben>svg:first-child{flex:none;color:#F8F8F8}
.xm-ben span{flex:1;font-size:12px;color:#F8F8F8}
.xm-ben .ar{color:#9E9E9E}.xm-ben.lk>svg:first-child,.xm-ben.lk span,.xm-ben .lock{color:#A8A8A8}
.xm-feed{margin:4px -16px 0}
.xm-comp{display:flex;align-items:flex-start;gap:12px;padding:13px 16px;border-bottom:.5px solid rgba(255,255,255,.08);cursor:pointer}
.xm-comp img{width:36px;height:36px;border-radius:50%;object-fit:cover}
.xm-comp div{flex:1;display:flex;flex-direction:column;gap:2px}.xm-comp b{font:600 14px var(--sys)}.xm-comp span{font-size:14px;color:#9E9E9E}
.xm-comp p{margin:6px 0 0;display:flex;gap:16px;color:#C7C7C7}
.xm-pts{display:flex;align-items:center;padding:12px 0 14px}
.xm-pts>div{flex:1;text-align:center}.xm-pts small{display:block;font-size:11px;color:#A8A8A8;margin-bottom:4px}.xm-pts b{font:700 28px var(--sysd)}
.xm-pts i{width:1px;height:28px;background:rgba(255,255,255,.16)}
.xm-ptl{display:flex;flex-direction:column;gap:10px;padding-bottom:16px}
.xm-ptr{display:flex;align-items:center;padding:14px 16px;border-radius:16px;background:rgba(255,255,255,.06)}
.xm-ptr div{flex:1;min-width:0;margin-right:12px}.xm-ptr b{display:block;font:600 14px var(--sys)}.xm-ptr small{display:block;margin-top:2px;font-size:11px;color:#A8A8A8}
.xm-ptr span{display:flex;flex-direction:column;align-items:flex-end;gap:2px;font:700 14px var(--sys)}.xm-ptr span em{font:400 11px var(--sys);color:#A8A8A8;font-style:normal}
`);
  const arr = (n) => `<svg width="${n || 13}" height="${n || 13}" viewBox="0 0 24 24" aria-hidden="true"><path d="M5 12h13M13 6l6 6-6 6" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
  const coupon = (n) => `<svg width="${n || 16}" height="${n || 16}" viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M3 7.5A1.5 1.5 0 0 1 4.5 6h15A1.5 1.5 0 0 1 21 7.5V10a2 2 0 0 0 0 4v2.5a1.5 1.5 0 0 1-1.5 1.5h-15A1.5 1.5 0 0 1 3 16.5V14a2 2 0 0 0 0-4z"/><path stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M9.5 9v6M14.5 9v6"/></svg>`;
  const gps = '<svg width="12" height="12" viewBox="0 0 24 24" aria-hidden="true"><path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M20.5 3.5 3.5 10.6l7 2.1 2.1 7z"/></svg>';
  const BENEFITS = [['route', '发布路线 · 上限 不限', true], ['qr', '到店核销', false], ['route', '分支 / 条件玩法', false], ['flag', '博弈机制（竞速/对抗/协作）', false], ['house', '开放门店为城市节点', false], ['star', '勋章设计', false], ['people', '建群', false], ['ticket', '我的收益', false, true]];
  const PTS = [['完成一次漫游', '走完任意一条路线', '+10', 1], ['发布帖文', '每天前 3 条', '+5', 0], ['邀请好友', '好友完成首单', '+20', 0]];
  P.page({
    id: 'me', title: '主页', area: '核心', route: '/pages/member/index/index', large: false,
    states: ['normal', 'empty', 'points-loading', 'tab-post', 'tab-achv', 'tab-about', 'posts-empty', 'achv-empty', 'achv-error', 'error', 'loading', 'signed-out', 'denied'],
    refs: { normal: 'A32-member-home-player', empty: 'A34-member-home-empty', 'points-loading': 'A35-member-points-skeleton', 'tab-post': 'A36-member-tab-post', 'tab-achv': 'A37-member-tab-achv', 'tab-about': 'A38-member-tab-about' },
    nav: { title: '主页', keepLeft: true, left: `<button class="xm-set" data-push="settings" aria-label="打开设置"><img src="assets/xcx/icon_set.png" alt=""></button>` },
    sheets: {
      // 积分任务:双列统计头(我的积分 / 本周获得)+ 任务行
      points: (ctx) => {
        const ld = ctx.state === 'points-loading';
        return `${P.ui.sheetHead ? P.ui.sheetHead('积分任务', false) : '<h4>积分任务</h4>'}<div class="pad"><div class="xm-pts"><div><small>我的积分</small><b>${ld ? '—' : '128'}</b></div><i></i><div><small>本周获得</small><b>+${ld ? 0 : 80}</b></div></div>${ld ? X.skList(3).replace('class="xsk"', 'class="xsk" style="padding:0"') : `<div class="xm-ptl">${PTS.map(([t, d, g, n]) => `<div class="xm-ptr"><div><b>${t}</b><small>${d}</small></div><span>${g}<em>${n ? '已获 ' + n + ' 次' : '待完成'}</em></span></div>`).join('')}</div>`}</div>`;
      },
    },
    bind: (root, ctx) => { if (ctx.state === 'points-loading') setTimeout(() => P.openSheet('points'), 120); },
    render: ({ state }) => {
      const hero = `<div class="xm-hero" aria-hidden="true"><div><img src="assets/xcx/member-hero.jpg" alt=""></div><i></i></div>`;
      if (state === 'signed-out' || state === 'denied') return hero + `<div style="min-height:620px;display:flex;flex-direction:column;justify-content:center">${X.empty({ size: 'lg', glyph: 'lock', title: state === 'denied' ? '当前身份不能查看主页' : '登录后查看我的主页', cta: state === 'denied' ? '重试' : '登录', on: state === 'denied' ? { busy: '', 'busy-then': { state: 'normal' } } : { push: 'login' } })}</div>`;
      if (state === 'loading') return hero + `<div class="pad gap12" style="padding-top:12px"><div class="xm-row" style="gap:12px"><div class="sk" style="width:66px;height:66px;border-radius:50%"></div><div class="gap8" style="flex:1"><div class="sk" style="height:20px;width:50%"></div><div class="sk" style="height:12px;width:40%"></div></div></div><div class="sk" style="height:44px;border-radius:16px"></div><div class="sk" style="height:150px;border-radius:20px"></div></div>`;
      const empty = state === 'empty';
      const me = data.me;
      const tabSel = state === 'tab-post' || state === 'posts-empty' ? 1 : /tab-achv|achv-|points-loading/.test(state) ? 2 : state === 'tab-about' ? 3 : 0;
      const id = `<div class="xm-id"><div class="xm-gamer"><div class="xm-avw" data-push="profile-edit" role="button" aria-label="编辑个人资料"><div class="xm-ring"><img src="${me.avatar}" alt=""></div><span class="xm-edit"><img src="assets/xcx/icon_pen.svg" alt=""></span><span class="xm-dot"></span></div>
        <div class="xm-main"><div class="xm-name">${esc(me.name)}</div><div class="xm-lv">Lv.1 城市探索者</div><div class="xm-meta"><span>${gps}${esc(me.city || '上海')}</span>${empty ? '' : '<span>连续探索：0天</span>'}</div></div></div>
        ${empty ? '' : `<div class="xm-stats"><div data-push="follow-list"><b>${me.following}</b><span>关注</span></div><i></i><div data-push="follow-list" data-params='{"tab":1}'><b>${me.fans}</b><span>粉丝</span></div></div>`}</div>
        <div class="xm-act"><button class="xm-pri" data-push="ticket-wallet" aria-label="票夹">${coupon(16)}票夹</button></div>`;
      const tabs = `<div class="xm-tabs">${ui.seg(['我的', '帖文', '成就', '关于'], tabSel, 'mes')}</div>`;
      /* ===== TAB · 我的(项目) ===== */
      const err = state === 'error';
      const orders = empty ? '' : `<div class="xm-sh"><b>我的订单</b><button class="xm-link" data-push="order-list" aria-label="查看全部订单">${arr()}</button></div>${err ? X.error({ title: '订单加载失败' }) : `<div class="xm-hs"><div class="xm-ord" data-push="order-detail" data-params='{"id":"o1"}' role="button" aria-label="待使用：外滩夜行路线"><img src="assets/topic-template/route_city_cover.jpg" alt=""><span class="sh"></span><span class="tg">待使用</span><div class="bd"><b>外滩夜行路线</b><small>城市定向 · 夜游</small></div></div></div>`}`;
      const projects = `<div class="xm-sh"><b>我的项目</b><button class="xm-link" data-push="my-projects" aria-label="管理全部项目">管理全部${arr()}</button></div>${empty ? '' : err ? X.error({ title: '项目加载失败' }) : `<div class="xm-hs"><div class="xm-proj" data-push="project-detail" role="button"><img src="assets/topic-template/route_city_cover.jpg" alt=""><div><b>外滩夜行档案</b><small>8月1日</small></div><span>已发布</span></div></div>`}`;
      const mine = `${orders}${projects}<div class="xm-cell"><button data-push="video-bounty">视频悬赏${arr(15)}</button></div>
        <div class="xm-sh" style="margin-top:16px"><b>我的资产</b></div><div class="xm-assets"><div class="xm-asset" data-push="withdraw-history" role="button" aria-label="我的资产，账户余额0元"><div class="h"><span>账户余额</span>${arr(14)}</div><div class="v">¥0</div></div><div class="xm-asset" data-push="ticket-wallet" role="button" aria-label="通行证与礼品"><div class="h"><span>通行证与礼品</span>${arr(14)}</div><div class="v" style="font-size:0">${coupon(22)}</div></div></div>`;
      /* ===== TAB · 帖文 ===== */
      const posts = state === 'posts-empty' ? X.empty({ title: '还没有帖文' })
        : `<div class="xm-feed"><div class="xm-comp" data-push="post-compose" role="button" aria-label="发帖文"><img src="${me.avatar}" alt=""><div><b>${esc(me.name)}</b><span>有什么新鲜好玩的分享吗？</span><p>${I('image', 22)}${I('pin', 22)}</p></div></div>${data.posts.map((p) => X.post(Object.assign({}, p, { who: me.name, face: me.avatar }))).join('')}</div>`;
      /* ===== TAB · 成就 ===== */
      const achv = state === 'achv-empty' ? X.empty({ glyph: 'tray', title: '成长记录从第一次探索开始' })
        : state === 'achv-error' ? X.error({ title: '成长记录加载失败', retry: '重新加载' })
          : `<div class="xm-gs"><div class="xm-m" data-push="points-history" role="button" aria-label="城瘾积分 128"><span class="g">G</span><span class="n">128</span></div><button data-sheet="points" aria-label="如何获取积分">如何获取积分</button></div>
        <div class="xm-rank" data-push="growth" role="button" aria-label="总积分排名 12，查看成长中心详情"><span class="tt">总积分排名</span><div class="bd"><div class="xm-l"><b>12</b><small>↑ 3</small></div><span class="sp"></span><div class="xm-r"><small>累计打卡</small><b>12 处</b><em>本周 +80 EXP</em></div></div><div class="cmp">查看详情${arr(14)}</div></div>
        <div class="xm-album"><div class="xm-hd" data-push="badges" role="button" aria-label="打开收集册"><span>收集册</span>${arr(16)}</div><div class="xm-row">${[['medal', '勋章', 'badges'], ['stamp', '邮票', 'roam-passport'], ['object', '藏品', 'badges']].map(([k, t, to]) => `<div class="xm-pile" data-push="${to}" role="button" aria-label="收集册 · ${t}"><div class="p3"><span class="c c0"><img src="assets/xcx/album-${k}-3d.png" alt=""></span><span class="c c1"><img src="assets/xcx/album-${k}-3d.png" alt=""></span><span class="c"><img src="assets/xcx/album-${k}-3d.png" alt=""></span></div><span class="xm-t">${t}</span></div>`).join('')}</div></div>`;
      /* ===== TAB · 关于 ===== */
      const about = `<div class="xm-ah"><div class="xm-st flush">个人介绍</div><button data-push="profile-edit" aria-label="编辑个人介绍">${I('pencil', 14)}编辑</button></div><div class="xm-card">还没有个人介绍</div>
        <div class="xm-st">兴趣标签</div><div class="xm-tags"><span class="xm-tag" data-push="profile-edit" role="button" aria-label="添加兴趣">+ 添加兴趣</span></div>
        <div class="xm-st">探索与更多</div><div class="xm-bens"><div class="xm-ben" data-push="coupon-wallet" role="button" aria-label="我的优惠券">${coupon(22)}<span>我的优惠券</span><span class="ar" style="flex:none">${arr(16)}</span></div><div class="xm-ben" data-push="invite" role="button" aria-label="邀请好友，分享城瘾给好友">${I('gift', 22)}<span>邀请好友</span><span class="ar" style="flex:none">${arr(16)}</span></div></div>
        <div class="xm-st">当前权益</div><div class="xm-bens">${BENEFITS.map(([ic, t, on, route]) => `<div class="xm-ben${on ? '' : ' lk'}"${ui.attrs(on ? { toast: t } : route ? { push: 'withdraw-history' } : { toast: '升级后解锁' })}>${I(ic, 22)}<span>${esc(t)}</span>${on ? '' : `<span class="lock" style="flex:none">${I('lock', 15)}</span>`}</div>`).join('')}</div>`;
      return `${hero}<div class="xm-body">${id}${tabs}${ui.pane('mes', 0, mine, tabSel)}${ui.pane('mes', 1, posts, tabSel)}${ui.pane('mes', 2, achv, tabSel)}${ui.pane('mes', 3, about, tabSel)}</div>`;
    },
  });

  P.page({
    id: 'channel', title: '频道', area: '核心', route: null,
    states: ['normal', 'empty', 'signed-out'],
    nav: { left: '<span></span>', right: [{ icon: 'plus', label: '新建', on: { asheet: { items: [{ t: '新建群聊', push: 'channel-create' }, { t: '扫一扫加入', toast: '打开扫码' }] } } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看俱乐部频道和消息' });
      if (state === 'empty') return `<div class="searchf">${P.icon('search', 16)}搜索频道和消息</div>${ui.empty({ icon: 'bubble', title: '还没有频道', detail: '加入俱乐部后，这里会出现俱乐部频道', action: { label: '去发现俱乐部', on: { tab: 'clubs' } } })}`;
      const rows = [['夜', '#2F5E3A', '外滩夜行俱乐部', '21:04', '群主：今晚 19:30 老码头集合', 3], ['摄', '#3A4C7A', '苏州河摄影社', '昨天', '阿柚：第二站的照片已上传', 0], ['圣', '#7A3A3A', '圣诞颂歌 · 城市夜游', '周一', '活动通知：线索更新', 1], ['印', '#555', '城瘾官方', '12月8日', '新的城市主题上线了', 0]];
      return `<div class="searchf" style="margin-bottom:8px">${P.icon('search', 16)}<input placeholder="搜索频道和消息" aria-label="搜索频道"></div>${rows.map(([a, c, n, t, m, u]) => `<div class="lrow" data-push="channel-chat" data-params='{"name":"${n}"}'><span style="width:46px;height:46px;border-radius:12px;background:${c};display:grid;place-items:center;font:700 17px var(--sysd);flex:0 0 auto">${a}</span><div class="tx"><div class="between"><b>${n}</b><span class="tiny faint">${t}</span></div><div class="between"><span class="s">${m}</span>${u ? `<span class="badge">${u}</span>` : ''}</div></div></div>`).join('')}`;
    },
  });

  P.page({
    id: 'login', title: '登录', area: '核心', route: '/pages/login/index',
    states: ['normal', 'submitting', 'error'],
    nav: { title: '' },
    render: ({ state }) => `<div class="lt">登录城瘾</div><div class="subtitle">同步你的票夹、俱乐部和城市印记</div>
      <div class="field${state === 'error' ? ' err' : ''}"><label>手机号</label><input inputmode="tel" value="${state === 'normal' ? '' : '138 0000 0000'}" placeholder="请输入手机号"><div class="hint">${state === 'error' ? '验证码错误，请重新获取' : '我们会发送 6 位验证码'}</div></div>
      <div class="field"><label>验证码</label><div class="row"><input inputmode="numeric" placeholder="6 位验证码" style="flex:1"><button class="btn secondary small" data-busy data-busy-then='{"toast":"验证码已发送"}'>获取验证码</button></div></div>
      <div class="pad gap12" style="margin-top:20px"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-busy data-busy-then='{"tab":"me"}'>${state === 'submitting' ? '' : '登录'}</button><button class="btn secondary" data-busy data-busy-then='{"tab":"me"}'> 通过 Apple 登录</button><div class="tiny faint" style="text-align:center">登录即表示同意 <button class="link tiny" data-push="legal">用户协议</button> ${P.lang() === 'en' ? 'and' : '和'} <button class="link tiny" data-push="legal">隐私政策</button></div></div>`,
  });
})(window.Proto);
