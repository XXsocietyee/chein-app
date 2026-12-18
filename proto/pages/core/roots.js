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

  P.page({
    id: 'template', title: '模板', area: '核心', route: '/pages/template/index',
    states: ['normal', 'loading', 'empty', 'error', 'merchant', 'merchant-locked', 'merchant-error', 'publish-error'],
    refs: { normal: 'B59-template-index', empty: 'B45-template-intro' },
    bg: () => data.topics[0] && data.topics[0].img,
    nav: { left: `<button class="glass-btn" data-push="im-list" aria-label="消息">${P.icon('bell', 21)}</button>`, right: [{ icon: 'tray', label: '我的模板', on: { push: 'my-templates' } }, { icon: 'search', label: '搜索', on: { push: 'search' } }] },
    dockHide: true, plus: { asheet: { title: '发布模板', msg: '选择你要发布的内容', items: [{ t: '发布主题', push: 'publish-topic' }, { t: '发布玩法模板', push: 'publish-template' }, { t: '导入游戏', push: 'game-import' }] } },
    bind: (root) => {
      const tg = root.querySelector('.tgtabs .seg');
      if (tg) {
        const n = [data.topics.length, (data.games || data.templates || []).length || 8];
        [...tg.querySelectorAll('button')].forEach((bt, i) => bt.insertAdjacentHTML('beforeend', `<i class="tgc">${n[i]}</i>`));
        const th = tg.querySelector('.thumb');
        tg.querySelectorAll('button').forEach((bt) => bt.addEventListener('click', () => { if (!th || bt.classList.contains('sel') && !th.classList.contains('moving')) return; th.classList.add('moving'); clearTimeout(th._t); th._t = setTimeout(() => th.classList.remove('moving'), 300); }, true));
      }
      // AUDIT-5 P1-9: the tag chips really filter both lists (sections with nothing left hide; an empty tag shows the empty state)
      const chipRow = root.querySelector('.chips');
      const TAGS = [null, ['t1', 't2', 't4', 't6'], ['t3'], ['t2', 't5', 't6'], ['t1', 't2', 't6']];
      if (chipRow) chipRow.addEventListener('click', (e) => {
        const b = e.target.closest('button'); if (!b) return;
        const allow = TAGS[[...chipRow.querySelectorAll('button')].indexOf(b)] || null;
        if (P.haptic) P.haptic('selection');
        root.querySelectorAll('[data-pane-for="tm"]').forEach((pn) => {
          let total = 0; let sec = null; let secN = 0;
          const close = () => { if (sec) sec.hidden = secN === 0; };
          [...pn.children].forEach((el) => {
            if (el.classList.contains('sec')) { close(); sec = el; secN = 0; return; }
            if (!el.classList.contains('lrow')) return;
            let id = ''; try { id = JSON.parse(el.dataset.params || '{}').id; } catch (_) { /* no params */ }
            const on = !allow || allow.includes(id); el.hidden = !on; if (on) { secN++; total++; }
          });
          close();
          const old = pn.querySelector('.tpl-fempty'); if (old) old.remove();
          if (!total) pn.insertAdjacentHTML('beforeend', `<div class="tpl-fempty">${ui.empty({ icon: 'sparkle', title: '这个分类还没有模板', detail: '换个分类看看，或者自己发布一个' })}</div>`);
        });
      });
      // the top carousel auto-advances every 3s and the page's blurred background follows the current cover
      const rail = root.querySelector('.hscroll'); const amb = root.querySelector('.amb > i');
      if (!rail || !amb) return;
      const cards = [...rail.children]; const dots = [...root.querySelectorAll('.dots i')]; let i = 0;
      const show = (k) => {
        i = k; dots.forEach((d, j) => d.classList.toggle('on', j === k));
        const img = (cards[k].style.backgroundImage || '').match(/url\(["']?(.*?)["']?\)/); if (!img) return;
        const b = document.createElement('b'); b.style.backgroundImage = `url("${img[1]}")`; b.style.opacity = '0'; amb.appendChild(b);
        requestAnimationFrame(() => requestAnimationFrame(() => { b.style.opacity = '1'; }));
        setTimeout(() => { [...amb.querySelectorAll('b')].slice(0, -1).forEach((x) => x.remove()); }, 950);
      };
      let paused = false; rail.addEventListener('pointerdown', () => { paused = true; setTimeout(() => { paused = false; }, 5000); });
      rail.addEventListener('scroll', () => { const k = Math.round(rail.scrollLeft / (cards[0].offsetWidth + 12)); if (k !== i && cards[k]) show(k); }, { passive: true });
      const t = setInterval(() => {
        if (!root.isConnected) { clearInterval(t); return; }
        if (paused || root.classList.contains('under')) return;
        const k = (i + 1) % cards.length; rail.scrollTo({ left: cards[k].offsetLeft - 16, behavior: 'smooth' }); show(k);
      }, 3000);
    },
    render: ({ state }) => {
      // owner 12-12: Telegram folder tabs — text in one glass capsule, count badges, a dark see-through pill that travels as a lens
      const top = `<div class="tgtabs">${ui.seg(['主题', '玩法'], 0, 'tm', 'tg')}</div>`;
      if (state === 'loading') return top + ui.skeleton('cards');
      if (state === 'error') return top + ui.error({ detail: '模板没有加载出来，检查网络后重试' });
      if (state === 'empty') return top + ui.empty({ icon: 'sparkle', title: '还没有可用的模板', detail: '换个分类看看，或者自己发布一个', action: { label: '发布模板', on: { asheet: { title: '发布模板', msg: '选择你要发布的内容', items: [{ t: '发布主题', push: 'publish-topic' }, { t: '发布玩法模板', push: 'publish-template' }] } } } });
      const quick = (toast) => ({ asheet: { title: '发布', items: toast
        ? [{ t: '自由探索', toast }, { t: '城市定向', toast }, { t: '互动', toast }]
        : [{ t: '自由探索', push: 'publish-topic' }, { t: '城市定向', push: 'publish-topic' }, { t: '互动', push: 'publish-template' }] } });
      const note = state === 'merchant-error'
        ? `<button class="banner" data-busy data-busy-then='{"state":"merchant"}' style="margin:12px 16px;width:calc(100% - 32px);text-align:left">岗位权限没加载出来，点此重试</button>`
        : state === 'publish-error'
          ? `<button class="banner" data-busy data-busy-then='{"toast":"发布信息加载失败，请重试"}' style="margin:12px 16px;width:calc(100% - 32px);text-align:left">发布信息没加载出来，点此重试</button>`
          : state === 'merchant-locked'
            ? `<div class="banner" style="margin:12px 16px">仅店主、店长可发布和复制</div>`
            : '';
      const pub = state === 'merchant' || state === 'publish-error'
        ? `<div style="margin:8px 16px 0"><button class="btn primary"${ui.attrs(quick(state === 'publish-error' ? '发布信息尚未就绪，请稍后重试' : ''))}>发布</button></div>`
        : state === 'merchant-locked'
          ? `<div style="margin:8px 16px 0"><button class="btn primary" data-toast="当前身份不能发布项目">发布</button></div>`
          : '';
      const list = (arr) => arr.map((t) => `<div class="lrow" data-push="template-detail" data-params='{"id":"${t.id}"}'><img src="${t.img}" alt=""><div class="tx"><b>${t.title}</b><div class="s">${t.sub}</div><div class="m"><span class="chip green">${t.tag}</span>${t.meta}</div></div></div>`).join('');
      return `${note}${pub}${top}<div class="hscroll">${data.topics.slice(0, 3).map((t) => `<div class="pcard" style="width:300px;height:190px;background-image:url(${t.img})" data-push="template-detail" data-params='{"id":"${t.id}"}'><div class="cap"><span class="chip green">${t.tag}</span><b style="margin-top:6px">${t.title}</b><span>${t.meta}</span></div></div>`).join('')}</div><div class="dots"><i class="on"></i><i></i><i></i></div>
        ${ui.chips(['全部', '城市探索', '生存逃脱', '怀旧', '约会'])}
        ${ui.pane('tm', 0, `<div class="sec"><h3>全部主题</h3><button class="link" data-push="topic-list">更多 ${P.icon('chev', 14)}</button></div>${list(data.topics.slice(0, 5))}<div class="sec"><h3>两小时内玩完</h3></div>${list(data.topics.slice(3))}`)}
        ${ui.pane('tm', 1, `<div class="sec"><h3>全部玩法</h3></div>${list(data.topics.slice(5).concat(data.topics.slice(0, 2)))}`)}
        `;
    },
  });

  P.page({
    id: 'me', title: '主页', area: '核心', route: '/pages/member/index/index',
    bg: 'assets/member/profile-hero.jpg',
    states: ['normal', 'empty', 'loading', 'error', 'signed-out'],
    refs: { normal: 'A32-member-home-player', empty: 'A34-member-home-empty' },
    nav: { left: `<button class="glass-btn" data-push="settings" aria-label="设置">${P.icon('gear', 21)}</button>`, right: [{ icon: 'qr', label: '我的二维码', on: { sheet: 'myqr' } }] },
    sheets: { myqr: () => `${P.ui.sheetHead ? P.ui.sheetHead('我的城瘾码', false) : '<h4>我的城瘾码</h4>'}<div class="pad gap12" style="align-items:center;text-align:center"><div style="width:200px;height:200px;border-radius:22px;background:#fff;display:grid;place-items:center;color:#000">${P.icon('qr', 150)}</div><div class="muted small">让朋友扫一扫，加你为好友</div><button class="btn primary" data-toast="已保存到相册">保存图片</button></div>` },
    render: ({ state }) => {
      if (state === 'signed-out') return ui.signedOut();
      if (state === 'loading') return ui.skeleton('profile');
      if (state === 'error') return ui.error({ detail: '主页没有加载出来，检查网络后重试' });
      const m = state === 'empty' ? Object.assign({}, data.me, { level: 'Lv.1 新手探索者', streak: 0, following: 0, fans: 0 }) : data.me;
      const mine = state === 'empty'
        ? ui.empty({ icon: 'ticket', title: '还没有订单和项目', detail: '去发现一个感兴趣的主题吧', action: { label: '去逛逛', on: { tab: 'publish' } } })
        : `<div class="sec"><h3>我的订单</h3><button class="link" data-push="order-list">${P.icon('chev', 16)}</button></div><div class="pcard" style="margin:0 16px;width:230px;height:140px;background-image:url(assets/fe-night.jpg)" data-push="order-detail" data-params='{"id":"o1"}'><div class="cap"><b>外滩夜行路线</b></div></div>
          <div class="sec"><h3>我的项目</h3><button class="link" data-push="my-projects">管理全部 ${P.icon('chev', 14)}</button></div>
          <div class="group">${ui.cell({ title: '外滩夜行档案', sub: '8月1日 · 已发布', on: { push: 'project-detail' } })}${ui.cell({ icon: 'sparkle', title: '视频悬赏', sub: '参与城市影像征集', on: { push: 'video-bounty' } })}</div>`;
      return `<div class="row" style="margin:6px 16px 18px;gap:14px"><div style="position:relative" data-push="profile-edit"><img class="avatar" src="${m.avatar}" width="74" height="74" alt="头像" style="box-shadow:0 0 0 2px var(--purple)"><span class="glass-btn" style="position:absolute;right:-6px;top:-6px;min-width:26px;height:26px;padding:0">${P.icon('pencil', 12)}</span></div><div><b style="font:700 20px var(--sysd)">${m.name}</b><div class="small muted">${m.level}</div><div class="tiny muted">${P.icon('pin', 12)} ${m.city} · 连续探索 ${m.streak} 天</div></div></div>
        <div class="stat" style="margin:0 16px 18px"><div data-push="follow-list" style="cursor:pointer"><b>${m.following}</b><span>关注</span></div><div data-push="follow-list" data-params='{"tab":1}' style="cursor:pointer"><b>${m.fans}</b><span>粉丝</span></div></div>
        <div class="pad" style="margin-bottom:18px"><button class="btn primary" data-push="ticket-wallet">${P.icon('ticket', 18)}票夹</button></div>
        ${ui.seg(['我的', '成就', '帖文', '关于'], 0, 'mes')}
        ${(() => {
          const ex = P.meExtras ? P.meExtras({ state, P, ui, data }) : '';
          const iPost = ex.indexOf('<div class="sec"><h3>我的帖文'); const iAbout = ex.indexOf('<div class="group" style="margin-top:12px">');
          const achv = iPost > 0 ? ex.slice(0, iPost) : (state === 'empty' ? ex : ex);
          const posts = iPost > 0 ? ex.slice(iPost, iAbout > 0 ? iAbout : undefined) : '';
          const about = iAbout > 0 ? ex.slice(iAbout) : '';
          return ui.pane('mes', 0, mine)
            + ui.pane('mes', 1, `<div style="height:12px"></div>${achv}<div class="group" style="margin-top:12px">${ui.cell({ icon: 'route', title: '本月足迹', sub: '23 km · 光顾 4 家独立小店 · 发现 12 个建筑年份', on: { push: 'impact-month' } })}${ui.cell({ icon: 'medal', title: '城市点亮 12%', sub: '上海 · 已点亮 38 个街区', on: { push: 'roam-passport' } })}${ui.cell({ icon: 'star', title: '徽章墙', sub: '已获得 6 枚', on: { push: 'badges' } })}${ui.cell({ icon: 'sparkle', title: '成长中心', sub: '等级、经验与连续探索', on: { push: 'growth' } })}</div>`)
            + ui.pane('mes', 2, (() => { // owner 12-12: drafts + published posts in full, right here; no composing from 我的
              if (state === 'empty') return ui.empty({ icon: 'bubble', title: '还没有帖文和草稿', detail: '在帖文里发布后，会出现在这里' });
              const T = P.thread; const me = data.me;
              const mineP = T ? T.all().filter((x) => x.mine) : [];
              const pubs = (mineP.length >= 2 ? mineP : (T ? T.all().slice(0, 3).map((x) => Object.assign({}, x, { who: me.name, mine: true, face: me.avatar })) : []));
              const drafts = `<div class="sec me-sec"><h3>草稿<span>2</span></h3></div><div class="group">${ui.cell({ icon: 'pencil', title: '外滩夜行 · 第三站的灯', sub: '草稿 · 昨天 22:14 · 2 张图', on: { push: 'post-compose' } })}${ui.cell({ icon: 'pencil', title: '周末胶片散步记录', sub: '草稿 · 12月8日', on: { push: 'post-compose' } })}</div>`;
              return `${drafts}<div class="sec me-sec"><h3>已发布<span>${pubs.length}</span></h3></div><div class="me-posts">${pubs.map((x) => T.post(x)).join('')}</div>`;
            })())
            + ui.pane('mes', 3, `<div style="height:12px"></div><div class="group">${ui.cell({ title: '个人简介', sub: '喜欢在城市里慢慢走的人。', on: { push: 'profile-edit' } })}${ui.cell({ title: '常驻城市', value: data.me.city || '上海', on: { push: 'city-picker' } })}${ui.cell({ title: '加入城瘾', value: '2026 年 8 月', chev: false })}</div>${about}`);
        })()}`;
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
