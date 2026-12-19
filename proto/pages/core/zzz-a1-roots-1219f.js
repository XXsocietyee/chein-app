/* core · R1 restyle of the tab roots (owner-1219f, handoff/PROTO-FULL-PASS-1219.md): home, clubs, template (发布),
   me, login. Direction A 朱印 (dark player canvas; merchant-role states light), NATIVE-RULES §2 patterns.
   Replaces render/nav/bind of the defs in roots.js (kept for history); channel, post-feed and roam stay with the
   channel and roam-journey lanes, which overwrite those roots.

   Class per page (NATIVE-RULES §0): home H · clubs S · template H (browse) / S (merchant) · me H · login S. */
(function (P) {
  'use strict';
  const { ui, data, esc } = P;
  const I = P.icon;
  const A1 = P.a1;
  const at = (o) => ui.attrs(o);
  Object.assign(P.icons, {
    apple: '<path fill="currentColor" d="M16.4 12.6c0-2.4 2-3.6 2.1-3.7-1.1-1.7-2.9-1.9-3.5-1.9-1.5-.2-2.9.9-3.7.9s-1.9-.9-3.2-.8A4.7 4.7 0 0 0 4.2 9.5c-1.7 3-.4 7.4 1.2 9.8.8 1.2 1.8 2.5 3 2.4 1.2 0 1.7-.8 3.2-.8s1.9.8 3.2.8c1.3 0 2.1-1.2 2.9-2.4a10 10 0 0 0 1.3-2.7 4.2 4.2 0 0 1-2.6-4M14 5.4A4.2 4.2 0 0 0 15 2.3a4.3 4.3 0 0 0-2.8 1.4 4 4 0 0 0-1 3 3.5 3.5 0 0 0 2.8-1.3"/>',
    seal: '<rect x="4" y="4" width="16" height="16" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><rect x="7.5" y="7.5" width="9" height="9" rx="1" fill="currentColor"/>',
  });

  /* 冬季·老城 stamp book (same set as design-direction A and bets-passport stamp-set) */
  const SET = [['园', '豫园', 1], ['庙', '城隍庙', 1], ['门', '老西门', 0], ['文', '文庙', 1], ['渡', '董家渡', 1], ['铺', '十六铺', 1],
    ['浜', '方浜中路', 0], ['南', '小南门', 0], ['阁', '大境阁', 0], ['香', '露香园', 0], ['乔', '乔家路', 0], ['书', '书隐楼', 0]];
  A1.passportSet = SET;
  const ROT = [-6, 4, -3, 7, -4, 3, -7, 5, -2, 6, -5, 2];
  A1.passport = (o) => {
    const signedOut = o && o.signedOut; const n = signedOut ? 0 : SET.filter((s) => s[2]).length;
    return `<div class="a1-pass a1-pressable"${at(signedOut ? { push: 'login' } : { push: 'stamp-set' })} aria-label="冬季·老城 印章册 ${n}/12">
      <div class="a1-pass-top"><span class="a1-kick">冬季 · 老城</span><span class="a1-kick">印章册</span></div>
      <div class="a1-pass-n"><b>${n}</b><span>/ 12 枚</span></div>
      <div class="a1-pass-grid">${SET.map((s, i) => A1.seal(s[0], { z: 38, rot: s[2] && !signedOut ? ROT[i] : 0, off: !s[2] || signedOut })).join('')}</div>
      <div class="a1-pass-next">${signedOut ? '<span>登录后开始收集</span>' : `<span>下一枚 · 老西门</span><span class="d">1.2 km</span>`}${I('chev', 13)}</div>
    </div>`;
  };

  A1.locAlert = () => `<div class="a1-alert-wrap" role="alertdialog" aria-label="位置权限"><div class="a1-alert"><div class="b"><b>允许“城瘾”使用你的位置？</b><p>用来确定首页城市和附近的主题。</p></div><button class="b1" data-a1-loc="yes">使用 App 时允许</button><button data-a1-loc="once">允许一次</button><button data-a1-loc="no">不允许</button></div></div>`;
  A1.bindLoc = (root) => root.querySelectorAll('[data-a1-loc]').forEach((b) => b.addEventListener('click', () => { const v = b.dataset.a1Loc; P.nav.setState('normal'); setTimeout(() => P.toast(v === 'no' ? '已使用默认城市：上海' : '已定位到上海市'), 350); }));
  A1.hideTab = (root) => { const f = () => { if (root.isConnected) { const tb = document.getElementById('tabbar'); if (tb) tb.classList.add('hide'); } }; f(); setTimeout(f, 0); setTimeout(f, 60); };
  const css = document.createElement('style');
  css.textContent = `
.screen[data-page="home"] .home-feedwrap{background:transparent;min-height:0}
.screen[data-page="home"] .a1-pass{margin-top:10px}
.a1-pass{margin:0 20px;padding:20px 20px 16px;border-radius:24px;background:radial-gradient(120% 90% at 100% 0%,rgba(184,40,31,.20),rgba(184,40,31,0) 60%),var(--a1-card);box-shadow:inset 0 0 0 .5px var(--line)}
.a1-pass-top{display:flex;justify-content:space-between}
.a1-pass-n{display:flex;align-items:baseline;gap:8px;margin:6px 0 16px}
.a1-pass-n b{font:800 64px/1 var(--sysd);font-variant-numeric:tabular-nums;letter-spacing:-1px;color:var(--ink)}
.a1-pass-n span{font:600 17px var(--sys);color:var(--ink2)}
.a1-pass-grid{display:grid;grid-template-columns:repeat(6,1fr);gap:12px 0;justify-items:center}
.a1-pass-next{display:flex;align-items:center;gap:8px;margin-top:18px;padding-top:14px;border-top:.5px solid var(--line);font:500 15px var(--sys);color:var(--ink)}
.a1-pass-next span:first-child{flex:1}.a1-pass-next .d{color:var(--ink2)}.a1-pass-next svg{color:var(--ink3)}
.a1-homebar{display:flex;gap:10px;margin:16px 20px 0}
.a1-homebar .btn.primary{flex:1}
.a1-city{height:44px;padding:0 14px 0 12px;border-radius:22px;border:0;display:inline-flex;align-items:center;gap:6px;font:600 16px var(--sys);color:var(--ink);background:var(--glass);backdrop-filter:blur(20px) saturate(160%);-webkit-backdrop-filter:blur(20px) saturate(160%);box-shadow:inset 0 0 0 .5px var(--glass-edge);cursor:pointer}
.a1-city svg{opacity:.8}
.a1-bellb{position:relative}.a1-bellb .a1-badge{position:absolute;top:-4px;right:-4px;min-width:18px;height:18px;line-height:18px;font-size:12px;padding:0 5px}
.a1-alert-wrap{position:absolute;inset:0;z-index:60;background:rgba(0,0,0,.42);display:grid;place-items:center}
.a1-alert{width:270px;border-radius:14px;background:rgba(44,38,32,.94);backdrop-filter:blur(30px);-webkit-backdrop-filter:blur(30px);text-align:center;overflow:hidden}
.a1-alert .b{padding:20px 16px 16px}.a1-alert b{display:block;font:600 17px/1.3 var(--sys);color:#F2EBDF}.a1-alert p{margin:6px 0 0;font-size:13px;line-height:1.35;color:#D8CFC2}
.a1-alert button{display:block;width:100%;height:44px;border:0;border-top:.5px solid rgba(242,235,223,.16);background:none;color:#4DA3FF;font:400 17px var(--sys);cursor:pointer}
.a1-alert button.b1{font-weight:600}
.a1-sheetov{position:absolute;inset:0;z-index:60;background:rgba(0,0,0,.45);display:flex;align-items:flex-end}
.a1-sheetcard{flex:1;min-width:0;margin:8px;border-radius:34px;background:#231D17;padding:10px 20px 20px;box-shadow:0 -10px 40px rgba(0,0,0,.4)}
.a1-sheetcard .gr{width:36px;height:5px;border-radius:3px;background:rgba(242,235,223,.3);margin:0 auto 14px}
.a1-sheetcard h3{margin:4px 0 14px;font:700 22px var(--sysd);color:var(--ink)}
.a1-sheetcard .a1-list{margin:0 0 14px;background:rgba(242,235,223,.05)}
.a1-sheetcard .legal{font-size:13px;color:var(--ink2);margin:0 0 14px;text-align:center}
.a1-sheetcard .btn+.btn{margin-top:10px}
.a1-clubcard{margin:0 20px;cursor:pointer}
.a1-clubcard .cv{position:relative;height:196px;border-radius:20px;overflow:hidden;background:var(--raised)}
.a1-clubcard .cv img{width:100%;height:100%;object-fit:cover;display:block}
.a1-clubcard .cv .a1-seal{position:absolute;right:14px;bottom:-14px;box-shadow:0 6px 14px rgba(0,0,0,.35)}
.a1-clubcard .meta{padding:14px 4px 0}
.a1-clubcard .meta b{display:block;font:700 20px/1.25 var(--sysd);color:var(--ink)}
.a1-clubcard .meta .l2{display:flex;align-items:center;gap:12px;margin-top:4px;font-size:15px;color:var(--ink2)}
.a1-clubcard+.a1-clubcard{margin-top:28px}
.a1-upd{display:flex;align-items:center;justify-content:center;gap:8px;margin:-6px 0 14px;font-size:13px;color:var(--ink2)}
.a1-upd i{width:14px;height:14px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.a1-feat{display:flex;gap:14px;overflow-x:auto;padding:6px 20px 10px;scroll-snap-type:x mandatory;scrollbar-width:none}
.a1-feat::-webkit-scrollbar{display:none}
.a1-featc{flex:none;width:252px;scroll-snap-align:start;cursor:pointer}
.a1-featc .a1-stamp{margin-bottom:12px}
.a1-featc b{display:block;font:600 17px var(--sys);color:var(--ink)}
.a1-featc span{display:block;font-size:15px;color:var(--ink2);margin-top:2px}
.a1-me-h{display:flex;flex-direction:column;align-items:center;text-align:center;margin:0 20px 22px}
.a1-me-h .av{position:relative;cursor:pointer}
.a1-me-h .av img{width:96px;height:96px;border-radius:50%;object-fit:cover;display:block;box-shadow:0 0 0 3px var(--bg),0 0 0 4.5px rgba(255,111,97,.7)}
.a1-me-h .av .a1-seal{position:absolute;right:-6px;bottom:-2px}
.a1-me-h h1{margin:14px 0 2px;font:700 28px/1.2 var(--sysd);color:var(--ink)}
.a1-me-h p{margin:0;font-size:15px;color:var(--ink2)}
.a1-me-strip{display:flex;align-items:center;gap:12px;margin:0 20px;padding:14px 16px;border-radius:20px;background:var(--a1-card);cursor:pointer}
.a1-me-strip .ss{display:flex;gap:4px;flex:1}
.a1-me-strip .tx{font:600 15px var(--sys);color:var(--ink);white-space:nowrap}
.a1-me-strip .tx small{display:block;font:400 13px var(--sys);color:var(--ink2)}
.a1-form{margin:0 20px;background:var(--a1-card);border-radius:20px;overflow:hidden}
.a1-form label{display:flex;align-items:center;gap:12px;min-height:56px;padding:0 16px;position:relative}
.a1-form label+label::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.a1-form label>span{width:64px;flex:0 0 auto;font-size:17px;color:var(--ink)}
.a1-form input{flex:1;min-width:0;border:0;background:none;color:var(--ink);font:17px var(--sys);outline:none;height:54px}
.a1-form input::placeholder{color:var(--ph)}
.a1-form .btn.small{height:32px;padding:0 12px;font-size:15px}
.a1-foot-err{margin:8px 36px 0;font-size:13px;color:#FF6961}
.a1-apple{background:#fff!important;color:#000!important}
.a1-login{display:flex;flex-direction:column;min-height:calc(100% - 106px)}
.a1-login .sp{flex:1;min-height:24px}
.a1-login .dock{padding:0 20px 34px}
.a1-login .dock .btn+.btn{margin-top:12px}
.a1-login .legal{font-size:13px;color:var(--ink2);text-align:center;margin:14px 0 0}
`;
  document.head.appendChild(css);

  const def = (id) => P.pages[id];
  const wrapRender = (id, fn) => { const d = def(id); if (d) d.render = fn; };

  /* ======================= 首页 home (H) ======================= */
  {
    const d = def('home');
    const cityBtn = `<button class="a1-city" data-push="city-picker" aria-label="切换城市：${esc(data.me.city || '上海')}">${I('pin', 14)}${esc(data.me.city || '上海')}${I('down', 13)}</button>`;
    const bell = `<button class="glass-btn a1-bellb" data-push="notifications" aria-label="通知，3 条未读">${I('bell', 21)}<span class="a1-badge">3</span></button>`;
    d.nav = { keepLeft: true, left: cityBtn, right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }, bell] };
    d.large = false;
    const bind0 = d.bind;
    d.bind = (root, ctx) => {
      // keep the feed behaviour (infinite topics, retry, splash) from the embedded home-feed
      const hf = P.pages['home-feed']; if (hf && hf.bind && !/loading|error/.test(ctx.state)) { try { hf.bind(root, Object.assign({}, ctx, { state: 'normal', embedded: true })); } catch (e) { console.error(e); } }
      root.addEventListener('scroll', () => {
        const fw = root.querySelector('[data-sec="reco"]'); const inFeed = !!fw && root.scrollTop > fw.offsetTop - root.clientHeight * 0.55;
        if (inFeed !== root.classList.contains('in-feed')) { root.classList.toggle('in-feed', inFeed); const tb = document.getElementById('tabbar'); if (tb && root === document.querySelector('#stack > .screen:last-child')) tb.classList.toggle('mp-off', !inFeed); }
      }, { passive: true });
      A1.bindLoc(root);
      if (ctx.state === 'locate' || ctx.state === 'privacy') A1.hideTab(root);
      void bind0;
    };
    d.render = ({ state }) => {
      if (state === 'loading') return `<div class="sk" style="height:300px;border-radius:24px;margin:0 20px"></div><div class="a1-homebar"><div class="sk" style="height:54px;flex:1;border-radius:27px"></div></div><div class="a1-sec">${A1.skel('rail')}</div>`;
      if (state === 'error') return A1.error({ title: '首页没有加载出来' });
      const out = state === 'signed-out';
      const hero = `${A1.passport({ signedOut: out })}
        <div class="a1-homebar">${out ? A1.cta('登录', { push: 'login' }) : A1.cta('开始探索', { tab: 'roam' }, { icon: 'compass' })}</div>
        <div class="a1-sec" style="margin-top:20px">${A1.list([out
          ? { icon: 'compass', tint: '#5A4E42', title: '先逛逛', sub: '不登录也能看主题和活动', on: { tab: 'roam' }, dense: true }
          : { icon: 'ticket', tint: '#B8281F', title: '我的票夹', value: '2 张待使用', on: { push: 'ticket-wallet' }, dense: true }])}</div>`;
      const feed = P.pages['home-feed'] ? P.pages['home-feed'].render({ state: 'normal', params: { embedded: true }, P, ui, data, icon: I, esc }) : '';
      const locate = state === 'locate' ? A1.locAlert() : '';
      const privacy = state === 'privacy' ? `<div class="a1-sheetov" role="dialog" aria-label="隐私保护"><div class="a1-sheetcard"><div class="gr"></div><h3>隐私保护</h3>${A1.list([
        { icon: 'pin', tint: '#1F6E5A', title: '位置只用于城市和漫游', dense: true, chev: false },
        { icon: 'lock', tint: '#5A4E42', title: '只在用到时收集', dense: true, chev: false },
        { icon: 'gear', tint: '#33415C', title: '随时在设置里撤回', dense: true, chev: false, on: { push: 'privacy' } }])}
        <p class="legal">继续即表示同意 <button class="link" data-push="legal">《用户服务协议》</button> ${P.lang() === 'en' ? 'and' : '和'} <button class="link" data-push="legal">《隐私保护指引》</button></p>
        <button class="btn primary a1-cta" data-state="normal">同意并继续</button><button class="btn secondary" data-state="normal" style="height:50px">不同意</button></div></div>` : '';
      return `${hero}<div class="home-feedwrap">${feed}</div>${locate}${privacy}`;
    };
  }

  /* ======================= 俱乐部 clubs (S) ======================= */
  {
    const d = def('clubs');
    d.bg = null; d.large = true;
    d.nav = (ctx) => ({ right: [{ icon: 'search', label: '搜索', on: { push: 'search' } }].concat(/merchant/.test(ctx.state) ? [] : [{ icon: 'plus', label: '新建', on: { asheet: { title: '俱乐部', items: [{ t: '创建俱乐部', push: 'club-create' }, { t: '成为主理人', push: 'club-apply' }] } } }]) });
    const card = (c, i) => `<div class="a1-clubcard"${at({ push: 'club-detail', params: { id: c.id } })} data-zoom><div class="cv"><img src="${esc(c.img)}" alt="" loading="lazy">${A1.seal(c.name.slice(0, 1), { z: 40, rot: [-6, 5, -3][i % 3] })}</div><div class="meta"><b>${esc(c.name)}</b><div class="l2"><span>${c.members} 位成员</span><span>${c.groups ? c.groups + ' 个近期活动' : '暂无活动'}</span>${A1.dot(c.free ? '免费加入' : '需申请', c.free ? 'ok' : 'warn')}</div></div></div>`;
    const row = (c, sub) => ({ img: c.img, title: esc(c.name), sub, on: { push: 'club-detail', params: { id: c.id } } });
    wrapRender('clubs', ({ state }) => {
      const merchant = /merchant/.test(state); const lm = merchant ? A1.lightMark : '';
      if (state === 'signed-out') return A1.signedOut({ icon: 'people', title: '登录后查看俱乐部' });
      if (state === 'denied') return A1.cuv({ icon: 'lock', title: '当前身份不能查看俱乐部', action: { label: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } } });
      const seg = ui.seg(merchant ? ['同城', '附近'] : ['推荐', '我加入的', '附近'], 0, 'cl', 'segmented');
      const upd = state === 'refreshing' ? '<div class="a1-upd"><i></i>更新中…</div>' : '';
      if (state === 'error') return `${seg}<div style="height:8px"></div>${A1.error({ title: '俱乐部没有加载出来' })}`;
      if (state === 'loading') return `${seg}<div style="height:20px"></div>${A1.skel('cards', 2)}`;
      const near = data.clubs.slice().reverse();
      if (merchant) {
        const cityErr = state === 'merchant-city' ? `<div class="a1-sec" style="margin-top:20px">${A1.list([{ icon: 'warn', tint: '#9A5B00', title: '同城范围未确认', sub: '点按重试', on: { busy: '', 'busy-then': { state: 'merchant' } }, dense: true }])}</div>` : '';
        const body = state === 'merchant-empty' ? A1.cuv({ icon: 'people', title: '本城还没有俱乐部' }) : `<div class="a1-sec" style="margin-top:20px">${A1.list(near.map((c) => row(c, `${c.members} 位成员 · ${c.free ? '免费加入' : '需申请'}`)))}</div>`;
        return `${lm}${upd}${seg}${cityErr}${ui.pane('cl', 0, body)}${ui.pane('cl', 1, state === 'merchant-empty' ? A1.cuv({ icon: 'pin', title: '附近还没有俱乐部' }) : `<div class="a1-sec" style="margin-top:20px">${A1.list(near.map((c, i) => row(c, `${['0.8', '1.6', '2.9'][i]} km · ${c.members} 位成员`)))}</div>`)}`;
      }
      const empty = state === 'empty';
      const p0 = empty ? A1.cuv({ icon: 'people', title: '还没有俱乐部', action: { label: '创建俱乐部', on: { push: 'club-create' } } }) : `<div style="height:24px"></div>${data.clubs.map(card).join('')}<div style="height:12px"></div>`;
      const p1 = empty ? A1.cuv({ icon: 'people', title: '还没有加入俱乐部', action: { label: '看看推荐', primary: false, on: { toast: '在「推荐」里挑一个' } } })
        : `<div class="a1-sec" style="margin-top:20px">${A1.list([row(data.clubs[0], '会员 · 3 个近期活动'), { icon: 'gear', tint: '#5A4E42', title: '管理我的俱乐部', on: { push: 'club-mine' }, dense: true }])}</div>`;
      const p2 = empty ? A1.cuv({ icon: 'pin', title: '附近还没有俱乐部' }) : `<div class="a1-sec" style="margin-top:20px">${A1.list(near.map((c, i) => row(c, `${['0.8', '1.6', '2.9'][i]} km · ${c.members} 位成员`)))}</div>`;
      return `${upd}${seg}${ui.pane('cl', 0, p0)}${ui.pane('cl', 1, p1)}${ui.pane('cl', 2, p2)}`;
    });
    if (d.states.indexOf('refreshing') >= 0) d.bind = (root, ctx) => { if (ctx.state === 'refreshing') setTimeout(() => root.isConnected && P.nav.setState('normal'), 1600); };
  }

  /* ======================= 发布 · 模板 template (H browse / S merchant) ======================= */
  {
    const d = def('template');
    d.bg = null; d.large = true;
    const pubSheet = { asheet: { title: '发布', items: [{ t: '发布主题', push: 'publish-topic' }, { t: '发布玩法模板', push: 'publish-template' }, { t: '导入游戏', push: 'game-import' }, { t: '导入 AR 模型', push: 'station-reveal' }] } };
    d.nav = (ctx) => ({ right: [{ icon: 'tray', label: '我的模板', on: { push: 'my-templates' } }, /merchant-locked/.test(ctx.state) ? { icon: 'plus', label: '发布', on: { toast: '仅店主、店长可发布' } } : /publish-error/.test(ctx.state) ? { icon: 'plus', label: '发布', on: { toast: '发布信息没加载出来' } } : { icon: 'plus', label: '发布', on: pubSheet }] });
    d.plus = pubSheet;
    // tag chips really filter both lists (sections with nothing left hide; nothing left → ContentUnavailable)
    const TAGS = [null, ['t1', 't2', 't4', 't6'], ['t3'], ['t2', 't5', 't6'], ['t1', 't2', 't6']];
    d.bind = (root) => {
      const chipRow = root.querySelector('.chips'); if (!chipRow) return;
      chipRow.addEventListener('click', (e) => {
        const b = e.target.closest('button'); if (!b) return;
        const allow = TAGS[[...chipRow.children].indexOf(b)];
        if (P.haptic) P.haptic('selection');
        root.querySelectorAll('[data-pane-for="tm"]').forEach((pn) => {
          let total = 0;
          pn.querySelectorAll('.a1-sec').forEach((sec) => { let n = 0; sec.querySelectorAll('.a1-row').forEach((r) => { let id = ''; try { id = JSON.parse(r.dataset.params || '{}').id; } catch (_) { /* none */ } const on = !allow || allow.includes(id); r.hidden = !on; if (on) n++; }); sec.hidden = !n; total += n; });
          const old = pn.querySelector('.tpl-fempty'); if (old) old.remove();
          if (!total) pn.insertAdjacentHTML('beforeend', `<div class="tpl-fempty">${A1.cuv({ icon: 'sparkle', title: '这个分类还没有模板' })}</div>`);
        });
      });
    };
    const T = data.topics;
    const row = (t) => ({ img: t.img, title: esc(t.title), sub: `${esc(t.tag)} · ${esc(t.meta)}`, value: t.price ? '¥' + t.price : '免费', on: { push: 'template-detail', params: { id: t.id } } });
    const section = (title, arr, more) => `<div class="a1-sec">${A1.head(title, more ? { more } : null)}${A1.list(arr.map(row))}</div>`;
    wrapRender('template', ({ state }) => {
      const merchant = /merchant|publish-error/.test(state); const lm = merchant ? A1.lightMark : '';
      const seg = `<div class="tgtabs a1-tgt">${ui.seg(['主题', '玩法'], 0, 'tm', 'segmented')}</div>`;
      if (state === 'loading') return seg + `<div style="height:20px"></div>${A1.skel('rail')}${A1.skel('rows', 3)}`;
      if (state === 'error') return seg + A1.error({ title: '模板没有加载出来' });
      if (state === 'empty') return seg + A1.cuv({ icon: 'sparkle', title: '还没有模板', action: { label: '发布', on: pubSheet } });
      const note = state === 'merchant-error' ? { icon: 'warn', tint: '#9A5B00', title: '岗位权限没加载出来', sub: '点按重试', on: { busy: '', 'busy-then': { state: 'merchant' } }, dense: true }
        : state === 'publish-error' ? { icon: 'warn', tint: '#9A5B00', title: '发布信息没加载出来', sub: '点按重试', on: { busy: '', 'busy-then': { toast: '已重新加载' } }, dense: true }
          : state === 'merchant-locked' ? { icon: 'lock', tint: '#7D7265', title: '仅店主、店长可发布', dense: true, chev: false } : null;
      const feat = `<div class="a1-feat">${T.slice(0, 3).map((t, i) => `<div class="a1-featc"${at({ push: 'template-detail', params: { id: t.id } })}>${A1.stamp(t.img, { w: 252, h: 168 })}<b>${esc(t.title)}</b><span>${esc(t.tag)} · ${esc(t.meta)}</span></div>`).join('')}</div>`;
      const pane0 = `${section('全部主题', T.slice(0, 5), { push: 'topic-list' })}${section('两小时内玩完', T.slice(3))}`;
      const pane1 = section('全部玩法', T.slice(5).concat(T.slice(0, 2)));
      return `${lm}${seg}${note ? `<div class="a1-sec" style="margin-top:16px">${A1.list([note])}</div>` : ''}<div style="height:18px"></div>${feat}<div style="height:6px"></div>${ui.chips(['全部', '城市探索', '生存逃脱', '怀旧', '约会'])}${ui.pane('tm', 0, pane0)}${ui.pane('tm', 1, pane1)}<div style="height:24px"></div>`;
    });
  }

  /* ======================= 我的 me (H) ======================= */
  {
    const d = def('me');
    d.large = false;
    d.nav = { left: `<button class="glass-btn" data-push="settings" aria-label="设置">${I('gear', 21)}</button>`, right: [{ icon: 'qr', label: '我的二维码', on: { sheet: 'myqr' } }] };
    d.sheets = d.sheets || {};
    d.sheets.myqr = () => `${P.ui.sheetHead ? P.ui.sheetHead('我的城瘾码', false) : '<h4>我的城瘾码</h4>'}<div class="pad gap12" style="align-items:center;text-align:center;padding-bottom:20px"><div style="width:220px;height:220px;border-radius:24px;background:#FFF7EE;display:grid;place-items:center;color:#15110D;position:relative">${P.c7 && P.c7.qr ? P.c7.qr('me-' + data.me.name, { size: 180 }) : I('qr', 160)}</div><b style="font:600 17px var(--sys)">${esc(data.me.name)}</b><span class="muted" style="font-size:15px">扫一扫，加我为好友</span><button class="btn primary" data-toast="已保存到相册">保存图片</button></div>`;
    wrapRender('me', ({ state }) => {
      if (state === 'signed-out') return `<div style="height:40px"></div>${A1.signedOut({ title: '登录后查看主页' })}`;
      if (state === 'loading') return `<div class="a1-me-h"><div class="sk" style="width:96px;height:96px;border-radius:50%"></div><div class="sk" style="width:140px;height:26px;margin-top:16px"></div><div class="sk" style="width:180px;height:15px;margin-top:8px"></div></div>${A1.skel('rows', 3)}`;
      if (state === 'error') return `<div style="height:40px"></div>${A1.error({ title: '主页没有加载出来' })}`;
      const empty = state === 'empty';
      const m = empty ? Object.assign({}, data.me, { level: 'Lv.1 新手探索者', streak: 0, following: 0, fans: 0 }) : data.me;
      const nSeal = empty ? 0 : SET.filter((s) => s[2]).length;
      const head = `<div class="a1-me-h"><div class="av" data-push="profile-edit" aria-label="编辑资料"><img src="${esc(m.avatar)}" alt="头像">${nSeal ? A1.seal('探', { z: 30, rot: -8 }) : ''}</div><h1>${esc(m.name)}</h1><p>${esc(m.level)} · ${esc(m.city)}</p></div>
        ${A1.stats([{ v: m.following, l: '关注', on: { push: 'follow-list' } }, { v: m.fans, l: '粉丝', on: { push: 'follow-list', params: { tab: 1 } } }, { v: m.streak, u: P.lang() === 'en' ? 'd' : '天', l: '连续探索', on: { push: 'growth' } }, { v: nSeal, u: P.lang() === 'en' ? '' : '枚', l: '印章', on: { push: 'stamp-set' } }], { cols: 4 })}
        <div style="height:20px"></div>
        <div class="a1-me-strip"${at({ push: 'stamp-set' })}><div class="ss">${SET.slice(0, 8).map((s, i) => A1.seal(s[0], { z: 24, rot: s[2] && !empty ? ROT[i] : 0, off: !s[2] || empty })).join('')}</div><div class="tx">冬季 · 老城<small>${nSeal} / 12</small></div>${I('chev', 13).replace('<svg', '<svg style="color:var(--ink3)"')}</div>
        <div class="a1-homebar" style="margin-top:16px">${A1.cta('票夹', { push: 'ticket-wallet' }, { icon: 'ticket' })}</div>
        <div style="height:24px"></div>`;
      const mine = empty ? A1.cuv({ icon: 'ticket', title: '还没有订单和项目', action: { label: '去逛逛', on: { tab: 'home' } } })
        : `<div class="a1-sec" style="margin-top:24px">${A1.head('订单', { more: { push: 'order-list' } })}${A1.list([{ img: 'assets/fe-night.jpg', title: '外滩夜行路线', sub: '12月12日 · ¥68', value: A1.dot('已完成', 'off'), on: { push: 'order-detail', params: { id: 'o1' } } }])}</div>
          <div class="a1-sec">${A1.head('项目', { more: { push: 'my-projects' }, moreLabel: '管理' })}${A1.list([{ img: 'assets/shanghai-slice.jpg', title: '外滩夜行档案', sub: '8月1日', value: A1.dot('已发布'), on: { push: 'project-detail' } }])}</div>`;
      const ex = P.meExtras ? P.meExtras({ state, P, ui, data }) : '';
      const iPost = ex.indexOf('<div class="sec"><h3>我的帖文'); const iAbout = ex.indexOf('<div class="group" style="margin-top:12px">');
      const achv = iPost > 0 ? ex.slice(0, iPost) : ex;
      const about = iAbout > 0 ? ex.slice(iAbout) : '';
      const pAch = `<div class="a1-sec" style="margin-top:24px">${A1.list([
        { icon: 'route', tint: '#1F6E5A', title: '本月足迹', sub: '23 km · 4 家小店', on: { push: 'impact-month' } },
        { icon: 'seal', tint: '#B8281F', title: '城市点亮', value: '12%', on: { push: 'roam-passport' } },
        { icon: 'medal', tint: '#7A5E0E', title: '徽章墙', value: '6 枚', on: { push: 'badges' } },
        { icon: 'sparkle', tint: '#33415C', title: '成长中心', value: m.level.split(' ')[0], on: { push: 'growth' } }])}</div><div class="a1-me-ex">${achv}</div>`;
      const pPosts = (() => {
        if (empty) return A1.cuv({ icon: 'bubble', title: '还没有帖文' });
        const T = P.thread; const me = data.me;
        const mineP = T ? T.all().filter((x) => x.mine) : [];
        const pubs = mineP.length >= 2 ? mineP : (T ? T.all().slice(0, 3).map((x) => Object.assign({}, x, { who: me.name, mine: true, face: me.avatar })) : []);
        return `<div class="a1-sec" style="margin-top:24px">${A1.head('草稿')}${A1.list([{ icon: 'pencil', tint: '#5A4E42', title: '外滩夜行 · 第三站的灯', sub: '昨天 22:14 · 2 张图', on: { push: 'post-compose' } }, { icon: 'pencil', tint: '#5A4E42', title: '周末胶片散步记录', sub: '12月8日', on: { push: 'post-compose' } }])}</div><div class="a1-sec">${A1.head('已发布')}<div class="me-posts">${T ? pubs.map((x) => T.post(x)).join('') : ''}</div></div>`;
      })();
      const pAbout = `<div class="a1-sec" style="margin-top:24px">${A1.list([{ title: '个人简介', sub: '喜欢在城市里慢慢走的人。', on: { push: 'profile-edit' }, dense: true }, { title: '常驻城市', value: esc(data.me.city || '上海'), on: { push: 'city-picker' }, dense: true }, { title: '加入城瘾', value: '2026 年 8 月', chev: false, dense: true }])}</div>${about}`;
      return `${head}${ui.seg(['我的', '成就', '帖文', '关于'], 0, 'mes', 'segmented')}${ui.pane('mes', 0, mine)}${ui.pane('mes', 1, pAch)}${ui.pane('mes', 2, pPosts)}${ui.pane('mes', 3, pAbout)}<div style="height:24px"></div>`;
    });
  }

  /* ======================= 登录 login (S) ======================= */
  {
    const d = def('login');
    d.large = false;
    d.nav = { title: '' };
    wrapRender('login', ({ state }) => {
      const err = state === 'error';
      return `<div class="a1-login"><div class="lt">登录城瘾</div><div class="subtitle">同步票夹、俱乐部和印章</div>
        <div class="a1-form"><label><span>手机号</span><input inputmode="tel" autocomplete="tel" value="${state === 'normal' ? '' : '138 0000 0000'}" placeholder="138 0000 0000" aria-label="手机号"></label><label><span>验证码</span><input inputmode="numeric" autocomplete="one-time-code" placeholder="6 位数字" aria-label="验证码"${err ? ' value="482913"' : ''}><button class="btn secondary small" data-busy data-busy-then='{"toast":"验证码已发送"}'>获取验证码</button></label></div>
        ${err ? '<div class="a1-foot-err">验证码错误，请重新获取</div>' : ''}
        <div class="sp"></div>
        <div class="dock"><button class="btn primary a1-cta a1-apple" data-busy data-busy-then='{"push":"age-gate"}'>${I('apple', 19)}通过 Apple 登录</button><button class="btn secondary a1-cta${state === 'submitting' ? ' busy' : ''}" data-busy data-busy-then='{"push":"age-gate"}'>${state === 'submitting' ? '' : '登录'}</button>
        <p class="legal">登录即表示同意 <button class="link" data-push="legal">用户协议</button> ${P.lang() === 'en' ? 'and' : '和'} <button class="link" data-push="legal">隐私政策</button></p></div></div>`;
    });
  }
})(window.Proto);

/* whats-new · owner-1219f rows for lane R1 (see pages/core/zz-wn-1219f.js) */
(function (P) {
  if (!P.wn1219f) return;
  P.wn1219f.add('R1', [
    ['首页 · 印章册是焦点', 'Home · the stamp book is the focal point', '顶部只留城市、搜索、通知；一张冬季·老城印章册（5/12 大数字 + 12 枚朱印，下一枚 · 老西门），一个白色「开始探索」，票夹一行。定位授权改系统提醒样式，隐私改底部弹层。', 'Toolbar keeps city, search, notifications; one Winter · Old Town stamp book (big 5/12, twelve seals, next stop), one white Start exploring, a tickets row. Location consent is a system alert; privacy is a bottom sheet.', [['home', 'normal'], ['home', 'signed-out'], ['home', 'locate'], ['home', 'privacy']]],
    ['发现 · 邮票封面、列表、季节限定', 'Discover · stamp covers, lists, seasonal', '推荐主题改齿孔邮票封面；附近改 72 pt 列表；圣诞颂歌改季节限定卡 + 城市；发起三行（发布、俱乐部、商家）；发现流改图上文下的卡片。', 'Featured themes as perforated stamps; nearby as a 72 pt list; A Christmas Carol as a seasonal card with cities; three “start something” rows; the feed as image-over-text cards.', [['home-feed', 'normal'], ['home-feed', 'splash'], ['home-feed', 'promo'], ['home-feed', 'load-more-error']]],
    ['俱乐部 · 封面卡 + 朱印，创建进工具栏', 'Clubs · cover cards with a seal; create moved to the toolbar', '系统分段控件；卡片下方名字、成员、近期活动、状态点；「创建俱乐部」从页面内容移到右上「+」。商家身份浅色。', 'System segmented control; name, members, upcoming events and a status dot under each cover; Create club moved from the content to the toolbar “+”. Merchant role is light.', [['clubs', 'normal'], ['clubs', 'refreshing'], ['clubs', 'merchant'], ['clubs', 'merchant-city']]],
    ['发布 · 模板', 'Publish · templates', '邮票精选横排、筛选标签真的过滤、列表 72 pt；发布入口在右上「+」（主题 / 玩法模板 / 导入游戏 / 导入 AR 模型）。商家身份浅色，权限提示改一行。', 'Featured stamps rail, working filter chips, 72 pt rows; publishing sits in the toolbar “+” (theme, play template, import game, import AR model). Merchant role is light; permission notes are one row.', [['template', 'normal'], ['template', 'merchant'], ['template', 'merchant-locked']]],
    ['我的 · 头像、四格数字、印章条', 'Me · avatar, four numbers, stamp strip', '居中头像 + 名字；关注 / 粉丝 / 连续 / 印章四格大数字；印章条进冬季·老城；订单、项目列表。去掉视频悬赏（负责人决定 8）。', 'Centred avatar and name; four big numbers; a seal strip into the stamp book; orders and projects lists. Video bounty removed (owner decision 8).', [['me', 'normal'], ['me', 'empty']]],
    ['登录 · Apple 在前，表单分组', 'Sign in · Apple first, grouped form', '手机号、验证码一个分组；错误写在分组下面；通过 Apple 登录（白）在前，手机号登录在后。', 'Phone and code in one inset group; the error sits under it; Sign in with Apple (white) first, phone second.', [['login', 'normal'], ['login', 'error']]],
    ['推荐主题 / 官方活动 / 搜索 / 选择城市', 'Featured themes / official events / search / city', '主题行用邮票缩略图；官方活动改分段控件 + 封面卡 + 一条进度；「我发布的 / 邀约」进右上「⋯」；搜索改最近、热门、类别分组；选择城市关闭在左上。', 'Theme rows with stamp thumbnails; events with a segmented control, cover cards and one progress bar; 我发布的 / 邀约 in the toolbar ⋯; search as recent, popular and category groups; city picker Close at the leading edge.', [['topic-list', 'normal'], ['activity-list', 'normal'], ['search', 'normal'], ['city-picker', 'normal']]],
    ['成为商家 · 浅色，申请在小程序', 'Become a merchant · light, apply in the mini-program', '负责人决定 3：介绍页 + 「在小程序中申请」（微信码弹层）；四步表单从 App 里去掉。审核中 / 未通过 / 已入驻 / 俱乐部移交只显示状态。', 'Owner decision 3: an intro plus “Apply in the mini-program” (WeChat code sheet); the four-step form is gone from the app. In review / not approved / live / club handover show status only.', [['merchant-intro', 'normal'], ['merchant-intro', 'applied'], ['merchant-intro', 'rejected'], ['merchant-intro', 'has-clubs']]],
    ['新手引导 · 朱印与衬线标题', 'First run · seals and serif titles', '去掉步骤条；暖黑底、朱砂印、衬线大标题；说明改短标签。', 'No step pills; warm black canvas, cinnabar seal, serif moment titles; explanations cut to labels.', [['onb-hero', 'normal'], ['onb-location', 'normal'], ['onb-stamp', 'stamp-done'], ['onb-account', 'normal']]],
    ['通知 / 收藏 / 通知设置 / 扫一扫 / 小组件', 'Notifications / favourites / settings / scan / widgets', '换 A 色板与系统分段；通知的「全部标为已读」只在右上「⋯」，推送提示一行；文案改短。', 'Direction A palette and system segmented controls; 全部标为已读 only in the toolbar ⋯; one-line push prompt; shorter copy.', [['notifications', 'normal'], ['my-likes', 'normal'], ['notify-settings', 'normal'], ['scan-entry', 'found'], ['widgets-gallery', 'normal']]],
  ]);
})(window.Proto);
