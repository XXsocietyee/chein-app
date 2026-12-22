/* Member lane — account pages: profile-edit (gerenziliao), crop, user-profile (userinfo), follow-list,
   address-list (address), address-edit (addressinfo). */
(function (P) {
  const { ui } = P;
  const M = P.member;
  const I = P.icon;
  const esc = P.esc;
  const A = ui.attrs;
  const S = M.store;
  // AUDIT-5 P1-21: mirrored bottom scroll-edge band (blur + fade) behind the sticky 保存, so rows never read through the pill
  if (!document.getElementById('acct-edge-css')) { const st = document.createElement('style'); st.id = 'acct-edge-css'; st.textContent = '.screen[data-page="profile-edit"] .cta::before{content:"";position:absolute;left:0;right:0;top:-28px;bottom:0;z-index:-1;pointer-events:none;background:linear-gradient(rgba(10,10,11,0),rgba(10,10,11,.88) 55%);backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px);-webkit-mask-image:linear-gradient(transparent,#000 45%);mask-image:linear-gradient(transparent,#000 45%)}'; document.head.appendChild(st); }

  /* ============ G5 audit · three-step danger confirm (utils/danger-actions.js + components/cy/danger-confirm) ============
     1 confirm card: question title, optional line, consequence list, 取消 / red confirm pill;
     2 the confirm pill spins in place while the request runs;
     3 success → bottom result card (green tick, title, one line) that closes itself;
       failure → 「没能完成」 card with 重试 / 先不弄了, staying on the page. Copy verbatim from danger-actions.js. */
  M.DANGER = {
    'address.delete': { irreversible: true, title: '删除这条参与人信息？', content: '姓名和手机号只用于报名联系与到场核验，删除只影响之后报名时选用。', consequences: ['此操作不可撤销，删除后需要重新填写参与人资料', '已经产生的报名不会因此取消，历史报名记录仍然有效'], confirmText: '删除参与人信息', done: { title: '参与人信息已删除', text: '历史报名记录不受影响。' } },
    'account.logout': { irreversible: false, title: '退出当前账号？', content: '', consequences: ['本机登录态清除，下次进入需要重新登录', '已购通行证、订单和券都保留在账号里，不会丢'], confirmText: '退出登录', done: { title: '已退出', text: '' } },
    'account.deregister.cancel': { irreversible: false, title: '撤销注销申请？', content: '撤销后账号立即恢复正常使用。', consequences: ['账号恢复正常，登录与购买不受影响', '之后需要注销可以再次申请'], confirmText: '撤销申请', done: { title: '已撤销注销申请', text: '账号已恢复正常使用。' } },
    'ai.npc.chatData.delete': { irreversible: true, title: '清除我的对话记录？', content: '会删除你与 AI 向导、店铺形象的全部对话记录，立即生效。', consequences: ['范围是你账号下所有 AI 对话(漫游向导和店铺形象)，不只是当前这一段', '不影响你的漫游足迹、邮票、订单等其他数据', '此操作不可撤销，删除后无法恢复这些对话'], confirmText: '清除对话记录', done: { title: '对话记录已清除', text: 'AI 对话记录已从你的账号删除，当前对话也已清空。' } },
  };
  if (!document.getElementById('g5-danger-css')) { const st = document.createElement('style'); st.id = 'g5-danger-css'; st.textContent = '.g5-cons{list-style:none;margin:-8px 4px 20px;padding:0;text-align:left;display:flex;flex-direction:column;gap:8px}.g5-cons li{position:relative;padding-left:16px;color:var(--ink2);font-size:14px;line-height:1.45}.g5-cons li::before{content:"";position:absolute;left:2px;top:8px;width:6px;height:6px;border-radius:50%;background:currentColor;opacity:.7}.g5-cons li.warn{color:#FF8A80}'; document.head.appendChild(st); }
  // key: a DANGER key; o.run: what happens on success; o.fail: an error line to show once (failure path for review)
  M.danger = (key, o) => {
    const d = M.DANGER[key]; if (!d) return;
    M._dg = Object.assign({ key }, o || {});
    P.openDialog({ title: d.title, msg: d.content || '', danger: d.irreversible !== false, icon: d.irreversible !== false ? 'warn' : '', ok: d.confirmText, then: { mact: 'dangerGo', keep: '' } });
    const dl = document.getElementById('dialog'); if (!dl) return;
    const at = dl.querySelector('p') || dl.querySelector('b');
    if (at) at.insertAdjacentHTML('afterend', `<ul class="g5-cons">${d.consequences.map((t) => `<li${/不可撤销/.test(t) ? ' class="warn"' : ''}>${esc(t)}</li>`).join('')}</ul>`);
  };
  M.act.dangerGo = (el) => {
    const g = M._dg; if (!g) return; const d = M.DANGER[g.key];
    const btn = el.closest('button') || el; if (btn.classList.contains('busy')) return;
    btn.classList.add('busy'); btn.disabled = true; btn.textContent = '处理中…';
    setTimeout(() => {
      P.closeOverlays();
      if (g.fail) {
        const msg = g.fail; g.fail = null;
        if (P.haptic) P.haptic('error');
        setTimeout(() => P.openDialog({ icon: 'error', title: '没能完成', msg, ok: '重试', cancel: '先不弄了', then: { mact: 'dangerGo', keep: '' } }), 260);
        return;
      }
      M._dg = null;
      if (g.run) g.run();
      setTimeout(() => {
        if (P.haptic) P.haptic('success');
        P.openActionSheet({ icon: 'ok', title: d.done.title, msg: d.done.text, items: [] });
        setTimeout(() => { const as = document.getElementById('asheet'); if (as && as.classList.contains('on') && as.textContent.indexOf(d.done.title) > -1) P.closeOverlays(); }, 1800);
      }, 260);
    }, 900);
  };

  /* ============ profile-edit · /pages/gerenziliao/gerenziliao ============ */
  const TAKEN = ['城瘾玩家', '探索者', '城市漫游者', 'admin'];
  const suggest = (base) => { const b = (base || '城瘾玩家').slice(0, 8); return [b + '_沪', b + '2026', '夜行' + b, b + '·漫游'].sort(() => Math.random() - 0.5).slice(0, 3); };
  /* 手机号行 (storyboard frame 6): not linked → the link form as a sheet; linked → the existing menu; joining → status only.
     The number lives in P.link so the ticket checkout shows the same one. */
  const LK = P.link;
  Object.defineProperty(S.profile, 'phone', { get: () => LK.phone, set: (v) => { LK.phone = v; LK.changed(); }, configurable: true, enumerable: true });
  function phoneRow(p) {
    if (LK.joining && !p.phone) return M.rcell({ title: '手机号', right: `<span class="member-rv">${esc(LK.T.joining())}</span>`, chev: false });
    return M.rcell({ title: '手机号', right: p.phone ? `<span class="member-rv">${LK.mask(p.phone)}</span>` : '<span class="member-rv empty">未绑定</span>', on: p.phone
      ? { asheet: { title: '手机号', items: [{ t: '更换手机号', lk: 'open', host: 'profile' }, { t: '解除绑定', destructive: true, dialog: { title: '解除绑定手机号？', msg: '解绑后将无法通过短信验证注销账号', danger: true, ok: '解除绑定', then: { mact: 'unbindPhone', toast: '已解除绑定' } } }] } }
      : { lk: 'open', host: 'profile' } });
  }
  const profileAgain = () => { const top = document.querySelector('#stack>.screen:last-child'); if (top && top.dataset.page === 'profile-edit') P.nav.setState('normal'); };
  LK.hosts.profile = {
    pays: false,
    open: (start) => LK.openSheet(LK.hosts.profile, start),
    close: () => { P.closeOverlays(); if (LK.joining) profileAgain(); },
    done: () => { P.closeOverlays(); profileAgain(); },
    contact: () => LK.contactMenu(),
  };
  P.page({
    id: 'profile-edit', title: '个人资料', area: '我的', route: '/pages/gerenziliao/gerenziliao',
    bg: () => S.profile.hero || 'assets/member/profile-hero.jpg',
    states: ['normal', 'editing', 'empty', 'loading', 'error', 'offline', 'refreshing', 'submitting', 'success', 'failed', 'save-taken', 'avatar-rejected', 'nick-checking', 'nick-error', 'signed-out'].concat(LK.states(['link-owned'])),
    refs: { normal: 'A52-gerenziliao-default', editing: 'A53-gerenziliao-editing', empty: 'A52-gerenziliao-default' },
    nav: { title: '', clear: true, right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '预览我的公开主页', push: 'user-profile', params: { self: 1 } }, { t: '参与人信息', push: 'address-list' }, { t: '复制我的城瘾号', toast: '已复制城瘾号 CY208816' }] } } }] },
    sheets: {
      intro: () => `<h4>个人介绍</h4><div class="pad"><textarea class="member-ta" id="m-intro" maxlength="140" placeholder="介绍一下你自己" data-mcount="m-intro-c">${esc(S.profile.intro)}</textarea><div class="member-count" id="m-intro-c">${S.profile.intro.length}/140</div><div style="height:12px"></div><button class="btn primary" data-mact="saveIntro">完成</button></div>`,
      name: () => `<h4>昵称</h4><div class="pad"><input class="member-in" id="m-name" maxlength="24" value="${esc(S.profile.name)}" placeholder="请输入昵称" data-minput="nick" autocomplete="off"><div class="member-hint" id="m-name-h">2–24 个字，可用中英文、数字</div><div id="m-name-s"></div><div style="height:14px"></div><button class="btn primary" id="m-name-ok" data-mact="saveName">完成</button></div>`,
      pics: () => `<h4>探索作品</h4><div class="pad"><div class="member-grid3" id="m-pics">${picTiles()}</div><div class="tiny faint" style="margin:10px 2px">最多 9 张，点 × 删除</div><button class="btn primary" data-mact="savePics">完成</button></div>`,
      wechat: () => `<h4>联系二维码</h4><div class="pad"><div class="member-grid3" id="m-wx">${wxTile()}</div><div class="tiny faint" style="margin:10px 2px">仅互相关注的玩家可以看到</div><button class="btn primary" data-close data-toast="联系二维码已更新">完成</button></div>`,
      prefs: () => `<h4>路线偏好</h4><div class="member-chipsel" id="m-prefs">${M.prefOptions.map((t) => `<button class="${S.profile.prefs.includes(t) ? 'on' : ''}" data-mact="pref" data-v="${esc(t)}">${esc(t)}</button>`).join('')}</div><div class="pad" style="margin-top:16px"><div class="tiny faint" style="margin:0 2px 10px">最多选 3 个，会用于推荐主题</div><button class="btn primary" data-mact="savePrefs">完成</button></div>`,
    },
    render: (ctx) => {
      const { state } = ctx;
      if (state === 'signed-out') return `<div style="height:20px"></div>${ui.signedOut({ detail: '登录后编辑头像、昵称和路线偏好' })}`;
      if (state === 'loading') return `<div class="pad gap12" style="margin-top:10px"><div class="sk" style="width:111px;height:111px;border-radius:50%;align-self:center"></div>${'<div class="sk" style="height:52px"></div>'.repeat(5)}<div class="tiny faint" style="text-align:center">正在读取个人资料</div></div>`;
      if (state === 'error') return ui.error({ title: '资料暂时不可用', detail: '请稍后重新加载', label: '重新加载' });
      if (state === 'offline') return ui.error({ icon: 'wifioff', title: '网络没连上', detail: '检查网络连接后重试', label: '重新加载' });
      LK.prepare(ctx);
      const p = state === 'empty' ? { name: '', intro: '', phone: '', pics: [], wechat: '', prefs: [], avatar: M.img('avatar-default.webp'), hero: S.profile.hero } : S.profile;
      const rv = (v, emptyText) => v ? `<span class="member-rv">${esc(v)}</span>` : `<span class="member-rv empty">${emptyText || '未填写'}</span>`;
      const save = state === 'submitting' ? `<div class="banner info" style="margin-top:14px"><span class="member-spin" style="width:16px;height:16px;border-width:2px"></span>正在保存资料 · 请勿离开本页</div>`
        : state === 'success' ? `<div class="banner info member-celebrate-card" style="margin-top:14px;background:rgba(48,209,88,.14);color:#5BE584">${I('check', 16)}资料已保存</div>`
        : state === 'failed' ? `<div class="banner err" style="margin-top:14px">${I('warn', 16)}<span>资料没有保存<br><span class="tiny" style="opacity:.8">网络没连上，请检查后重试</span></span> <button class="link" data-state="submitting" data-mact="retrySave" style="margin-left:auto">重试保存</button></div>`
        // gerenziliao.js saveInfo: a nickname refused at save time is not retryable — the player has to pick another one
        : state === 'save-taken' ? `<div class="banner err" style="margin-top:14px">${I('warn', 16)}<span>资料没有保存<br><span class="tiny" style="opacity:.8">昵称已被占用，请换一个</span></span> <button class="link" data-sheet="name" style="margin-left:auto">改昵称</button></div>` : '';
      const refreshing = state === 'refreshing' ? '<div class="banner info" style="position:relative;z-index:2;margin:0 16px 8px" role="status">正在确认个人资料…</div>' : '';
      const review = state === 'avatar-rejected' ? '头像未通过图片安全复核，正在撤下，请换一张' : S.profile.avatarReview ? '头像已更新，图片安全复核中；未通过会被撤下' : '';
      return `${refreshing}<div class="member-hero"><img class="bg" src="${p.hero}" alt=""></div>
        <div class="member-head">
          <div class="member-ava${S.profile.uploading ? ' uploading' : ''}" role="button" tabindex="0" aria-label="修改头像" data-asheet='${esc(JSON.stringify({ title: '修改头像', items: [{ t: '拍照', push: 'crop', params: { round: 1, from: 'avatar' } }, { t: '从相册选择', push: 'crop', params: { round: 1, from: 'avatar' } }, { t: '使用微信头像', mact: 'wxAvatar' }] }))}'><img src="${p.avatar}" alt=""><span class="dot">${I('pencil', 13)}</span></div>
          <div class="member-name" data-hero-title>${esc(p.name || '城瘾玩家')}</div>
          ${review ? `<div class="member-review"${state === 'avatar-rejected' ? ' style="color:#FF8A80"' : ''}>${review}</div>` : ''}
          <button class="member-bgbtn" data-asheet='${esc(JSON.stringify({ title: '更换背景', items: [{ t: '从相册选择', push: 'crop', params: { from: 'hero' } }, { t: '恢复默认背景', toast: '已恢复默认背景' }] }))}'>${I('m-image', 14)}更换背景</button>
        </div>
        <div class="group">${M.rcell({ title: '昵称', right: rv(p.name), on: { sheet: 'name' } })}${M.rcell({ title: '个人介绍', right: p.intro ? '' : rv(''), below: p.intro ? `<span class="member-intro">${esc(p.intro)}</span>` : '', on: { sheet: 'intro' } })}</div>
        <div style="height:14px"></div>
        <div class="group">${phoneRow(p)}</div>
        <div style="height:14px"></div>
        <div class="group">
          ${M.rcell({ title: '探索作品', right: p.pics.length ? `<span class="member-thumbs">${p.pics.slice(0, 3).map((s) => `<img src="${s}" alt="">`).join('')}</span>` : rv(''), on: { sheet: 'pics' } })}
          ${M.rcell({ title: '联系二维码', right: p.wechat ? `<span class="member-thumbs"><img src="${p.wechat}" alt=""></span>` : rv(''), on: { sheet: 'wechat' } })}
          ${M.rcell({ title: '路线偏好', right: p.prefs.length ? `<span class="member-pchips">${p.prefs.map((t) => `<span>${esc(t)}</span>`).join('')}</span>` : rv(''), on: { sheet: 'prefs' } })}
        </div>
        <div class="pad">${save}</div>
        <div style="height:90px"></div>
        <div class="cta"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" data-mact="saveProfile"${state === 'submitting' ? ' disabled' : ''}>${state === 'submitting' ? '保存中…' : '保存'}</button></div>`;
    },
    bind: (root, ctx) => {
      const { state } = ctx;
      LK.run(ctx, 'profile');
      if (state === 'editing') setTimeout(() => { if (root.isConnected && !root.classList.contains('under')) P.openSheet('intro'); }, 480);
      if (state === 'refreshing') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1400);
      // gerenziliao.js checkNickname: checking → available / taken / invalid / error (重新检查, or save anyway)
      if (state === 'nick-checking' || state === 'nick-error') setTimeout(() => {
        if (!root.isConnected || root.classList.contains('under')) return;
        P.openSheet('name'); const i = document.getElementById('m-name'); if (i) i.value = '夜行城瘾玩家';
        if (state === 'nick-error') nickError(); else M.act.recheckNick();
      }, 480);
    },
  });
  function nickHint(cls, txt) { const h = document.getElementById('m-name-h'); if (h) { h.className = 'member-hint ' + cls; h.textContent = txt; } }
  function nickError() {
    nickHint('', '暂时没查到昵称是否可用，可以重试或直接保存');
    const s2 = document.getElementById('m-name-s'); if (s2) s2.innerHTML = '<div style="margin-top:10px"><button class="link small" data-mact="recheckNick">重新检查</button></div>';
  }
  M.act.recheckNick = () => {
    const s2 = document.getElementById('m-name-s'); if (s2) s2.innerHTML = '';
    nickHint('', '正在检查昵称是否可用…');
    setTimeout(() => { if (document.getElementById('m-name-h')) nickHint('ok', '这个昵称可以用'); }, 1000);
  };
  const picPool = ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/city-camera.jpg', 'assets/flavor-tour.jpg', 'assets/treasure-hunter.jpg', 'assets/midlife-day.jpg', 'assets/heat-escape.jpg', 'assets/home-bg.jpg', 'assets/club_apply_hero.jpg'];
  M.tmpPics = null;
  function picTiles() {
    if (!M.tmpPics) M.tmpPics = S.profile.pics.slice();
    return M.tmpPics.map((s, i) => `<div class="member-tile"><img src="${s}" alt=""><button class="x" data-mact="delPic" data-i="${i}" aria-label="删除这张作品图">${I('xmark', 12)}</button></div>`).join('') + (M.tmpPics.length < 9 ? `<button class="member-tile add" data-mact="addPic">${I('plus', 22)}<span>上传路线照片</span></button>` : '');
  }
  function wxTile() { return S.profile.wechat ? `<div class="member-tile"><img src="${S.profile.wechat}" alt=""><button class="x" data-mact="delWx" aria-label="清除联系二维码">${I('xmark', 12)}</button></div>` : `<button class="member-tile add" data-mact="addWx">${I('qr', 22)}<span>上传联系二维码</span></button>`; }
  Object.assign(M.act, {
    saveIntro: () => { const v = document.getElementById('m-intro').value.trim(); S.profile.intro = v; P.closeOverlays(); M.rerender('normal'); P.toast(v ? '个人介绍已更新' : '已清空个人介绍'); },
    saveName: (el) => {
      const v = document.getElementById('m-name').value.trim();
      if (v.length < 2) { M.inp.nick(document.getElementById('m-name')); P.toast('昵称至少 2 个字'); return; }
      if (TAKEN.includes(v) && v !== S.profile.name) { P.toast('这个昵称已被占用，换一个试试'); return; }
      M.busy(el, 700, () => { S.profile.name = v; P.closeOverlays(); M.rerender('normal'); P.toast('昵称已更新'); });
    },
    pickNick: (el) => { const i = document.getElementById('m-name'); i.value = el.dataset.v; M.inp.nick(i); },
    moreNick: () => { const i = document.getElementById('m-name'); M.inp.nick(i, true); },
    delPic: (el) => { M.tmpPics.splice(+el.dataset.i, 1); document.getElementById('m-pics').innerHTML = picTiles(); },
    addPic: () => { M.tmpPics.push(picPool[M.tmpPics.length % picPool.length]); document.getElementById('m-pics').innerHTML = picTiles(); P.toast('已上传 1 张'); },
    savePics: () => { S.profile.pics = M.tmpPics.slice(); M.tmpPics = null; P.closeOverlays(); M.rerender('normal'); P.toast('探索作品已更新'); },
    delWx: () => { S.profile.wechat = ''; document.getElementById('m-wx').innerHTML = wxTile(); },
    addWx: () => { S.profile.wechat = 'assets/member/logo.webp'; document.getElementById('m-wx').innerHTML = wxTile(); P.toast('已上传联系二维码'); M.rerender(); },
    pref: (el) => { const on = el.classList.contains('on'); const n = document.querySelectorAll('#m-prefs button.on').length; if (!on && n >= 3) { P.toast('最多选 3 个'); return; } el.classList.toggle('on'); },
    savePrefs: () => { S.profile.prefs = [...document.querySelectorAll('#m-prefs button.on')].map((b) => b.dataset.v); P.closeOverlays(); M.rerender('normal'); P.toast('路线偏好已更新'); },
    wxAvatar: () => { S.profile.uploading = true; M.rerender(); setTimeout(() => { S.profile.uploading = false; S.profile.avatar = M.img('memoji-2.webp'); S.profile.avatarReview = true; M.rerender(); P.toast('头像已上传，审核中'); }, 1300); },
    unbindPhone: () => { S.profile.phone = ''; setTimeout(() => M.rerender(), 50); },
    saveProfile: () => { P.nav.setState('submitting'); setTimeout(() => { if (M.curState() === 'submitting') P.nav.setState('success'); }, 1300); },
    retrySave: () => { setTimeout(() => { if (M.curState() === 'submitting') P.nav.setState('success'); }, 1300); },
  });
  M.inp.nick = (el, more) => {
    const v = el.value.trim(); const h = document.getElementById('m-name-h'); const s = document.getElementById('m-name-s'); const ok = document.getElementById('m-name-ok');
    if (!h) return;
    let cls = '', txt = '2–24 个字，可用中英文、数字', sug = '';
    if (v && v.length < 2) { cls = 'err'; txt = '昵称至少 2 个字'; }
    else if (/[<>{}\\]/.test(v)) { cls = 'err'; txt = '昵称只能用文字、数字和 _ # - . · 空格'; }
    else if (v && TAKEN.includes(v) && v !== S.profile.name) { cls = 'err'; txt = '这个昵称已被占用，换一个试试'; sug = suggest(v); }
    else if (v && v !== S.profile.name) { cls = 'ok'; txt = '这个昵称可以用'; }
    if (more) sug = suggest(v);
    h.className = 'member-hint ' + cls; h.textContent = txt; el.classList.toggle('err', cls === 'err');
    s.innerHTML = sug ? `<div class="between" style="margin-top:12px"><span class="small muted">可以用这些昵称</span><button class="link small" data-mact="moreNick">换一批</button></div><div class="member-sugg">${sug.map((t) => `<button data-mact="pickNick" data-v="${esc(t)}">${esc(t)}</button>`).join('')}</div>` : '';
    if (ok) ok.disabled = cls === 'err';
  };

  /* ============ crop · /pages/crop/index ============ */
  P.page({
    id: 'crop', title: '裁剪', area: '我的', route: '/pages/crop/index',
    states: ['normal', 'queue', 'missing-param', 'loading', 'error', 'submitting', 'failed'],
    refs: { 'missing-param': 'A54-crop-nosource' },
    nav: false,
    render: ({ state, params }) => {
      const round = !!params.round;
      // crop/index.js: several picked photos are cropped one by one and the title counts them (裁剪 2/3)
      const title = state === 'queue' ? '裁剪 2/3' : params.from === 'hero' ? '裁剪背景' : '裁剪头像';
      if (state === 'queue') state = 'normal';
      const src = params.from === 'hero' ? 'assets/home-bg.jpg' : 'assets/avatar.jpg';
      let stage;
      if (state === 'missing-param') stage = `<div class="stage">${ui.empty({ icon: 'm-image', title: '没有可裁剪的图片' })}</div>`;
      else if (state === 'error') stage = `<div class="stage">${ui.error({ title: '图片没能打开', detail: '这张图片暂时无法读取，请重试或使用原图', label: '重试' })}</div>`;
      else if (state === 'loading') stage = `<div class="stage"><div class="gap12" style="align-items:center"><span class="member-spin"></span><span class="muted">正在准备图片</span></div></div>`;
      else stage = `<div class="stage" data-crop><img src="${src}" alt="待裁剪图片" draggable="false"><div class="frame${round ? ' round' : ''}">${round ? '' : '<i class="gv"></i><i class="gh"></i>'}</div>${state === 'failed' ? `<div style="position:absolute;left:16px;right:16px;bottom:56px;z-index:4" class="banner err">${I('warn', 16)}<span>裁剪没有完成<br><span class="tiny" style="opacity:.8">裁剪结果没有生成，请重试或使用原图</span></span> <button class="link" data-mact="cropDone" data-orig="1" style="margin-left:auto">使用原图</button></div>` : ''}<div class="zoom"><div class="stepper"><button data-mact="cropZoom" data-d="-1" aria-label="缩小">−</button><button data-mact="cropZoom" data-d="1" aria-label="放大">+</button></div></div></div>`;
      const right = state === 'missing-param' ? '' : state === 'error' ? `<button class="ok" data-mact="cropDone" data-orig="1">使用原图</button>` : state === 'loading' ? '<span></span>' : `<button class="ok${state === 'submitting' ? ' busy' : ''}" data-mact="cropDone">${state === 'submitting' ? '处理中' : state === 'failed' ? '重试裁剪' : '选取'}</button>`;
      return `<div class="member-crop"><div class="title">${title}</div>${stage}<div class="bar"><button data-back>${state === 'missing-param' ? '返回上一页' : '取消'}</button>${['normal', 'failed', 'submitting'].includes(state) ? '<button data-mact="cropReset">还原</button>' : ''}${right}</div></div>`;
    },
    bind: (root, { state }) => {
      const st = root.querySelector('[data-crop]'); if (!st) return;
      const im = st.querySelector('img');
      const pose = (M.crop = { x: 0, y: 0, s: 1 });
      const apply = () => { im.style.transform = `translate(calc(-50% + ${pose.x}px), calc(-50% + ${pose.y}px)) scale(${pose.s})`; };
      M.cropApply = apply; apply();
      let drag = null;
      st.addEventListener('pointerdown', (e) => { if (e.target.closest('button')) return; drag = { x: e.clientX - pose.x, y: e.clientY - pose.y }; st.classList.remove('settle'); st.setPointerCapture(e.pointerId); });
      st.addEventListener('pointermove', (e) => { if (!drag) return; pose.x = e.clientX - drag.x; pose.y = e.clientY - drag.y; apply(); });
      const end = () => { if (!drag) return; drag = null; const lim = 110 * pose.s; st.classList.add('settle'); pose.x = Math.max(-lim, Math.min(lim, pose.x)); pose.y = Math.max(-lim, Math.min(lim, pose.y)); apply(); };
      st.addEventListener('pointerup', end); st.addEventListener('pointercancel', end);
      st.addEventListener('wheel', (e) => { e.preventDefault(); pose.s = Math.max(1, Math.min(3, pose.s - e.deltaY * 0.002)); apply(); }, { passive: false });
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) M.act.cropDone(null, null, true); }, 1000);
    },
  });
  Object.assign(M.act, {
    cropZoom: (el) => { if (!M.crop) return; M.crop.s = Math.max(1, Math.min(3, M.crop.s + 0.25 * +el.dataset.d)); M.cropApply(); },
    cropReset: () => { if (!M.crop) return; const st = document.querySelector('.screen:last-child [data-crop]'); if (st) st.classList.add('settle'); Object.assign(M.crop, { x: 0, y: 0, s: 1 }); M.cropApply(); P.toast('已还原'); },
    cropDone: (el, e, auto) => {
      const finish = () => { const hero = location.hash.indexOf('crop') > -1 && (document.querySelector('.screen:last-child .member-crop .title') || {}).textContent === '裁剪背景'; P.nav.pop(); if (hero) { S.profile.hero = 'assets/home-bg.jpg'; } else { S.profile.avatar = 'assets/avatar.jpg'; S.profile.avatarReview = true; } setTimeout(() => { M.rerender(); P.toast(hero ? '背景已更新' : '头像已上传，审核中'); }, 430); };
      if (auto || (el && el.dataset.orig)) return finish();
      P.nav.setState('submitting');
    },
  });

  /* ============ user-profile · /pages/userinfo/userinfo ============ */
  P.page({
    id: 'user-profile', title: '个人主页', area: '我的', route: '/pages/userinfo/userinfo',
    states: ['normal', 'self', 'empty', 'loading', 'error', 'missing-param', 'blocked'],
    refs: { normal: 'A42-userinfo-other', empty: 'A42-userinfo-other' },
    nav: ({ state }) => ({ title: '', right: state === 'missing-param' || state === 'self' ? [] : [{ icon: 'share', label: '分享', on: { sheet: 'share' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '举报', push: 'report', params: { target: '用户' } }, { t: '拉黑', destructive: true, dialog: { title: '拉黑阿柚？', msg: '拉黑后对方不能关注你、给你发消息，也看不到你的帖文', danger: true, ok: '拉黑', then: { state: 'blocked' } } }] } } }] }),
    render: ({ state, params }) => {
      if (state === 'missing-param') return `<div class="lt">个人主页</div>${ui.empty({ icon: 'person', title: '链接已失效', detail: '这个主页链接缺少用户信息', action: { label: '返回', on: { back: '' } } })}`;
      if (state === 'loading') return ui.skeleton('profile');
      if (state === 'error') return ui.error({ title: '资料加载失败' });
      const self = state === 'self' || params.self;
      const u = self ? { name: S.profile.name, a: S.profile.avatar, sub: 'Lv.1 城市探索者' } : (M.people.find((p) => p.id === params.id) || M.people[0]);
      const fid = u.id || 'u2';
      const on = !!S.following[fid];
      if (state === 'blocked') return `<div class="member-ptop"><img src="${u.a}" alt="" style="filter:grayscale(1)"><b style="font:700 20px var(--sysd)" data-hero-title>${esc(u.name)}</b></div>${ui.empty({ icon: 'lock', title: '你已拉黑对方', detail: '对方不能关注你或给你发消息', action: { label: '解除拉黑', on: { dialog: { title: '解除拉黑？', ok: '解除', then: { state: 'normal' } } } } })}`;
      const posts = state === 'empty' ? ui.empty({ icon: 'bubble', title: '还没有帖文' }) : P.data.posts.map((p) => `<div class="card" style="margin:0 16px 12px" data-push="post-detail" data-params='{"id":"${p.id}"}'><div class="tiny faint">${p.where} · ${p.when}</div><p style="margin:6px 0 10px">${p.text}</p><div class="pcard" style="height:150px;background-image:url(${p.img})"></div></div>`).join('');
      return `<div class="member-ptop"><img src="${u.a}" alt="头像"><b style="font:700 20px var(--sysd)" data-hero-title>${esc(u.name)}</b><span class="small muted">${esc(u.sub)}</span><span class="tiny faint">${I('pin', 12)} 上海</span></div>
        <div class="stat" style="margin:0 16px 16px"><div data-push="follow-list"${A({ params: { who: u.name } })} style="cursor:pointer"><b>${self ? M.profileStats.following : 86}</b><span>关注</span></div><div data-push="follow-list"${A({ params: { who: u.name, tab: 1 } })} style="cursor:pointer"><b>${self ? M.profileStats.fans : 212 + (on ? 1 : 0)}</b><span>粉丝</span></div><div style="cursor:default"><b>1,024</b><span>获赞</span></div></div>
        <div class="pad row" style="margin-bottom:18px">${self ? `<button class="btn primary" data-push="profile-edit">编辑资料</button>` : `<button class="btn ${on ? 'secondary' : 'primary'}" data-mact="followBig" data-id="${fid}">${on ? I('check', 16) + '已关注' : '关注'}</button><button class="btn secondary" data-push="im-chat"${A({ params: { name: u.name } })}>${I('bubble', 16)}发消息</button>`}</div>
        ${ui.seg(['帖文', '成就', '关于'], 0, 'ups')}<div style="height:14px"></div>
        ${ui.pane('ups', 0, posts)}
        ${ui.pane('ups', 1, `<div class="group">${ui.cell({ icon: 'medal', title: '徽章 6 枚', sub: '夜行者 · 初探 · 开始在场', on: { push: 'badges' } })}${ui.cell({ icon: 'm-trophy', title: '总积分榜 · 第 4 名', sub: '本周 +320 EXP', on: { push: 'leaderboard' } })}</div>`)}
        ${ui.pane('ups', 2, `<div class="group">${ui.cell({ title: '个人介绍', sub: self ? (S.profile.intro || '未填写') : '喜欢胶片和老街的人。', on: self ? { push: 'profile-edit' } : { asheet: { items: [{ t: '复制简介', toast: '已复制简介' }] } } })}${ui.cell({ title: '路线偏好', value: (self ? S.profile.prefs : ['摄影', '夜游']).join(' · '), on: { push: 'topic-list' } })}${ui.cell({ title: '加入俱乐部', value: '苏州河摄影社', on: { push: 'club-detail', params: { id: 'c2' } } })}</div>`)}`;
    },
  });
  M.act.followBig = (el) => { const id = el.dataset.id; M.busy(el, 600, () => { S.following[id] = !S.following[id]; M.rerender(); P.toast(S.following[id] ? '已关注' : '已取消关注'); }); };

  /* ============ follow-list (app-only: 关注 / 粉丝) ============ */
  P.page({
    id: 'follow-list', title: '关注与粉丝', area: '我的', route: null,
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    nav: ({ params }) => ({ title: params.who || S.profile.name }),
    render: ({ state, params }) => {
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看关注和粉丝' });
      const tab = +params.tab || 0;
      const list = (fans) => {
        if (state === 'loading') return ui.skeleton('list');
        if (state === 'error') return ui.error({ title: '列表加载失败' });
        if (state === 'empty') return ui.empty({ icon: 'people', title: fans ? '还没有粉丝' : '还没有关注任何人', detail: fans ? '多发帖文、参加活动，让更多人认识你' : '去俱乐部和广场找找有趣的人', action: { label: '去发现', on: { tab: 'clubs' } } });
        return M.people.map((u) => {
          const on = fans ? !!S.following[u.id] || u.mutual : S.following[u.id] !== false;
          return `<div class="member-urow" data-mact="openUser" data-id="${u.id}" data-name="${esc(u.name)}"><img src="${u.a}" alt=""><div class="tx"><div><b>${esc(u.name)}</b><span>${esc(u.sub)}</span></div><button class="member-fbtn${on ? ' on' : ''}" data-mact="followRow" data-id="${u.id}" data-fans="${fans ? 1 : 0}">${on ? (fans ? '互相关注' : '已关注') : (fans ? '回关' : '关注')}</button></div></div>`;
        }).join('');
      };
      return `${ui.seg(['关注 ' + M.profileStats.following, '粉丝 ' + M.profileStats.fans], tab, 'fl')}<div style="height:10px"></div><div class="searchf" style="margin-bottom:8px">${I('search', 16)}<input placeholder="搜索" aria-label="搜索关注与粉丝" data-minput="followFilter"></div>${ui.pane('fl', 0, list(false), tab)}${ui.pane('fl', 1, list(true), tab)}`;
    },
  });
  M.act.followRow = (el, e) => {
    const id = el.dataset.id; const fans = el.dataset.fans === '1'; const on = el.classList.contains('on');
    const go = () => M.busy(el, 500, () => { el.classList.toggle('on', !on); el.textContent = !on ? (fans ? '互相关注' : '已关注') : (fans ? '回关' : '关注'); S.following[id] = !on; P.toast(!on ? '已关注' : '已取消关注'); });
    if (on) P.openActionSheet({ title: '不再关注？', items: [{ t: '取消关注', destructive: true, mact: 'unfollowConfirm' }] }); else go();
    M.pendingUnfollow = go;
  };
  M.act.unfollowConfirm = () => { P.closeOverlays(); if (M.pendingUnfollow) M.pendingUnfollow(); };
  M.inp.followFilter = (el) => { const q = el.value.trim(); el.closest('.screen').querySelectorAll('.member-urow').forEach((r) => { r.hidden = q && r.dataset.name.indexOf(q) < 0; }); };
  M.act.openUser = (el) => P.nav.push('user-profile', { id: el.dataset.id });

  /* ============ address-list · /pages/address/address ============ */
  P.page({
    id: 'address-list', title: '参与人信息', area: '我的', route: '/pages/address/address',
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'refreshing', 'delete-failed'],
    refs: { normal: 'A60-address-list' },
    nav: { title: '' },
    render: ({ state, params }) => {
      const head = `<div class="lt">参与人信息</div>${params.pick ? '<div class="subtitle">选择本次报名的参与人</div>' : ''}`;
      if (state === 'signed-out') return head + ui.signedOut({ detail: '登录后管理常用参与人信息' });
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'error') return head + ui.error({ title: '参与人信息加载失败' });
      const list = state === 'empty' ? [] : S.addresses;
      const body = list.length ? `<div class="group">${list.map((a) => `<div class="member-row" data-mact="pickAddr" data-id="${a.id}"><div class="main"><b>${esc(a.name)}<span style="display:inline;margin-left:10px;color:var(--ink2);font-size:15px">${esc(a.phone)}</span></b></div><button class="btn secondary small" data-push="address-edit"${A({ params: { id: a.id } })}>编辑</button><button class="member-x" aria-label="删除${esc(a.name)}" data-mact="askDelAddr" data-id="${a.id}"${state === 'delete-failed' ? ' data-fail="网络错误，请重试"' : ''}>${I('xmark', 14)}</button></div>`).join('')}</div><div class="group-foot">报名活动时可直接选择，手机号仅用于活动联系</div>`
        : ui.empty({ icon: 'person', title: '还没有参与人信息', detail: '添加后，报名时一键填入' });
      return `${head}${state === 'refreshing' ? '<div class="banner info">正在更新参与人信息…</div>' : ''}${body}<div style="height:100px"></div><div class="cta"><button class="btn primary" data-push="address-edit">新增参与人信息</button></div>`;
    },
    bind: (root, { state }) => { if (state === 'refreshing') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 1200); },
  });
  Object.assign(M.act, {
    pickAddr: (el, e) => {
      if (e.target.closest('button')) return; const a = S.addresses.find((x) => x.id === el.dataset.id);
      el.parentElement.querySelectorAll('.member-row').forEach((r) => r.style.background = ''); el.style.background = 'rgba(10,132,255,.14)';
      // address.js selectAddress: in participant mode (报名页 ?mode=participant) the row is handed back and the page closes
      if (el.closest('.screen').querySelector('.subtitle')) { setTimeout(() => { P.nav.pop(); setTimeout(() => P.toast('已选择 ' + a.name), 380); }, 180); return; }
      P.toast('已选择 ' + a.name);
    },
    askDelAddr: (el) => { const id = el.dataset.id; M.danger('address.delete', { fail: el.dataset.fail || null, run: () => M.act.delAddr({ dataset: { id } }) }); },
    delAddr: (el) => { const id = el.dataset.id; const row = document.querySelector(`.screen:last-child [data-mact="pickAddr"][data-id="${id}"]`); if (row) row.classList.add('leaving'); setTimeout(() => { S.addresses = S.addresses.filter((a) => a.id !== id); M.rerender(); }, 300); },
  });

  /* ============ address-edit · /pages/addressinfo/addressinfo ============ */
  P.page({
    id: 'address-edit', title: '参与人信息', area: '我的', route: '/pages/addressinfo/addressinfo',
    states: ['normal', 'edit', 'invalid', 'loading', 'error', 'offline', 'submitting', 'success', 'failed', 'missing-param', 'signed-out', 'bound-phone', 'session-expired'],
    nav: ({ params, state }) => ({ title: '', right: (params.id || state === 'edit') && !['missing-param', 'signed-out'].includes(state) ? [{ icon: 'trash', label: '删除', on: { dialog: { title: '删除参与人信息？', danger: true, ok: '删除', then: { mact: 'delAddrEdit', id: params.id || 'a1' } } } }] : [] }),
    render: ({ state, params }) => {
      const head = `<div class="lt">${params.id || state === 'edit' ? '编辑参与人' : '新增参与人'}</div>`;
      if (state === 'loading') return head + `<div class="pad gap12">${'<div class="sk" style="height:76px"></div>'.repeat(2)}</div>`;
      if (state === 'error') return head + ui.error({ title: '参与人信息暂时不可用', detail: '返回内容不完整，请重新加载', label: '重新加载' });
      if (state === 'offline') return head + ui.error({ icon: 'wifioff', title: '网络没连上', detail: ' ', label: '重新加载' });
      /* State gaps (account area): the participant was deleted on another device or the link is stale;
         the session expired while checkout sent the player here. */
      if (state === 'missing-param') return head + ui.empty({ icon: 'search', title: '这位参与人已不存在', detail: '可能已在其他设备删除，可以重新新增', action: { label: '返回参与人列表', on: { back: '' } } });
      if (state === 'signed-out') return head + ui.signedOut({ title: '登录后查看', detail: '登录后管理常用参与人信息' });
      const a = (params.id || state === 'edit') ? (S.addresses.find((x) => x.id === (params.id || 'a1')) || { name: '', phone: '' }) : { name: '', phone: '' };
      const inv = state === 'invalid';
      const exp = state === 'session-expired'; // the sign-in ran out while this form was being filled in
      const name = inv ? '' : exp ? '探索者' : a.name, phone = inv ? '1380000' : exp ? LK.SAMPLE : a.phone;
      // addressinfo.wxml: once the account has a bound WeChat phone, the phone row is read-only and shows that number
      const bound = state === 'bound-phone';
      const status = state === 'submitting' ? `<div class="banner info"><span class="member-spin" style="width:16px;height:16px;border-width:2px"></span>正在保存参与人信息 · 请勿离开本页</div>`
        : state === 'success' ? `<div class="banner" style="background:rgba(48,209,88,.14);color:#5BE584">${I('check', 16)}参与人信息已保存</div>`
        : state === 'failed' ? `<div class="banner err">${I('warn', 16)}<span>参与人信息没有保存<br><span class="tiny" style="opacity:.8">网络没连上，请检查后重试</span></span> <button class="link" data-mact="saveAddr" style="margin-left:auto">重试保存</button></div>` : '';
      return `${head}<div class="field${inv ? ' err' : ''}"><label>姓名 <span style="color:var(--red)">*</span></label><input id="m-an" value="${esc(name)}" placeholder="输入姓名" maxlength="20" data-minput="addr"><div class="hint" id="m-an-h">${inv ? '请输入姓名' : ''}</div></div>
        <div class="field${inv ? ' err' : ''}"><label>手机号 <span style="color:var(--red)">*</span></label><input id="m-ap" value="${esc(bound ? '13800008001' : phone)}" placeholder="输入手机号" inputmode="tel" maxlength="11" data-minput="addr"${bound ? ' disabled aria-readonly="true"' : ''}><div class="hint" id="m-ap-h">${inv ? '请输入正确的手机号' : '仅用于活动当天联系'}</div></div>
        ${bound ? '' : `<div class="group" style="margin-top:6px">${ui.cell({ icon: 'phone', title: '使用本机号码', sub: '138****8001', on: { toast: '已填入本机号码' } })}</div>`}
        <div class="pad" style="margin-top:14px">${status}</div><div style="height:100px"></div>
        <div class="cta"><button class="btn primary${state === 'submitting' ? ' busy' : ''}" id="m-asave" data-mact="saveAddr">${state === 'submitting' ? '' : '保存参与人信息'}</button></div>`;
    },
    bind: (root, { state }) => {
      if (state === 'session-expired') {
        const page = { expired: true };
        root.addEventListener('click', (e) => { if (page.expired && e.target.closest('#m-asave')) { e.stopPropagation(); LK.askExpired(page); } }, true);
        setTimeout(() => { if (root.isConnected) LK.askExpired(page); }, 420);
      }
      const use = root.querySelector('.cell'); if (use) use.addEventListener('click', () => { root.querySelector('#m-ap').value = '13800008001'; M.inp.addr(root.querySelector('#m-ap')); });
      const n = root.querySelector('#m-an'); if (n) M.inp.addr(n, true);
      if (state === 'submitting') setTimeout(() => { if (root.isConnected) P.nav.setState('success'); }, 1200);
    },
  });
  M.inp.addr = (el, quiet) => {
    const root = el.closest('.screen'); const n = root.querySelector('#m-an'), p = root.querySelector('#m-ap'), b = root.querySelector('#m-asave');
    const okN = n.value.trim().length >= 1, okP = /^1\d{10}$/.test(p.value.trim());
    if (!quiet) {
      n.parentElement.classList.toggle('err', !okN && n.value !== ''); root.querySelector('#m-an-h').textContent = !okN && document.activeElement === n ? '请输入姓名' : '';
      p.parentElement.classList.toggle('err', !okP && p.value.length >= 11); root.querySelector('#m-ap-h').textContent = !okP && p.value.length >= 11 ? '请输入正确的手机号' : '仅用于活动当天联系';
    }
    if (b && !b.classList.contains('busy')) b.disabled = !(okN && okP);
  };
  Object.assign(M.act, {
    saveAddr: (el) => {
      const root = document.querySelector('.screen:last-child'); const n = root.querySelector('#m-an'), p = root.querySelector('#m-ap');
      if (!n || !/^1\d{10}$/.test(p.value.trim()) || !n.value.trim()) { P.nav.setState('invalid'); return; }
      const btn = root.querySelector('#m-asave'); M.busy(btn, 900, () => {
        const id = root.querySelector('.nav [aria-label="删除"]') ? (M.editingAddr || 'a1') : null;
        if (id) { const a = S.addresses.find((x) => x.id === id); if (a) { a.name = n.value.trim(); a.phone = p.value.trim(); } }
        else S.addresses.push({ id: 'a' + Date.now(), name: n.value.trim(), phone: p.value.trim() });
        P.nav.pop(); setTimeout(() => { M.rerender('normal'); P.toast('参与人信息已保存'); }, 430);
      });
    },
    delAddrEdit: (el) => { const id = el.dataset.id; S.addresses = S.addresses.filter((a) => a.id !== id); P.nav.pop(); setTimeout(() => { M.rerender('normal'); P.toast('已删除'); }, 430); },
  });
  // remember which participant the edit page is for (params are not visible to delegated handlers)
  document.addEventListener('click', (e) => { const t = e.target.closest('[data-push="address-edit"]'); if (t) { try { M.editingAddr = (JSON.parse(t.dataset.params || '{}').id) || null; } catch (_) { M.editingAddr = null; } } }, true);
})(window.Proto);
