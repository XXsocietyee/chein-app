/* home-search lane: square (/pages/square/detail/index), my-likes (/pages/mylike/mylike), notifications (app). */
(function (P) {
  'use strict';
  const H = P.hs; const K = H.K; const a = H.attrs; const esc = P.esc; const I = P.icon; const me = P.data.me;
  const st = document.createElement('style');
  st.id = K + 'style-social';
  st.textContent = `.${K}rsn .ck{visibility:hidden;color:var(--link)}.${K}rsn.on .ck{visibility:visible}
.${K}nrow .more{background:none;border:0;color:var(--ink3);cursor:pointer;padding:4px;margin:-4px -4px 0 0}
.${K}cm.in{animation:${K}rise .45s var(--spring) both}
@media (prefers-reduced-motion: reduce){.${K}cm.in{animation:none}}`;
  document.head.appendChild(st);

  /* ======================= square (帖文详情) ======================= */
  const HUB = { id: 'p0', who: '城瘾Hub', when: '405天前', avatar: 'assets/avatar.jpg', text: '发现小程序的"路线智能规划"太懂上海了！输入外滩、豫园两个目的地，自动生成"老城厢逛吃 + 外滩夜景"一日游路线，还标了豫园里必吃的南翔小笼窗口，懒人直接抄作业～', pics: ['assets/fe-night.jpg', 'assets/flavor-tour.jpg'], likes: 0, comments: 2 };
  const LONG = '周六跟着「苏州河胶片计划」从四行仓库一路走到外白渡桥，整整五个小时。\n\n第一站在四行仓库西墙，弹孔还在，下午三点的光斜着打过来，墙上的影子像一张旧照片。第二站是河边的老码头，现在改成了咖啡馆，老板说以前这里每天要停二十多条运煤船。第三站要找一扇绿色铁门，我们绕了三圈才发现它藏在一家修车铺后面——这是整条路线里我最喜欢的一个谜题，答案就写在门牌背面。\n\n最后一站是外白渡桥，天刚好黑下来，桥上的灯一盏一盏亮起来。整卷胶片拍完的时候，手机显示我们走了 9.4 公里。\n\n给后来的人几条建议：一定穿舒服的鞋；第三站别急着看提示；在老码头那家店点一杯热的，老板会多讲一点运煤船的故事。';
  const postFor = (params, state) => {
    const base = params.id && params.id !== 'p0' ? P.data.posts.find((p) => p.id === params.id) : null;
    const p = base ? { id: base.id, who: base.who, when: base.when, avatar: 'assets/avatar.jpg', text: base.text, pics: [base.img], likes: base.likes, comments: base.comments } : Object.assign({}, HUB);
    if (state === 'owner') Object.assign(p, { who: me.name, avatar: me.avatar, when: '2 小时前' });
    if (state === 'long-value') Object.assign(p, { text: LONG, pics: ['assets/shanghai-slice.jpg', 'assets/fe-night.jpg', 'assets/city-camera.jpg'] });
    if (state === 'no-media') p.pics = [];
    return p;
  };
  const COMMENTS = [
    { id: 'c1', who: '林野', avatar: 'assets/avatar.jpg', when: '08-05 10:00', text: '今天沿着街区找到了一处新的城市细节。', likes: 3, followed: false },
    { id: 'c2', who: '阿柚', avatar: 'assets/avatar.jpg', when: '08-06 21:13', text: '南翔小笼那个窗口真的要排很久，建议工作日去。', likes: 1, followed: true },
  ];
  const comment = (c, mine, cls) => `<div class="${K}cm${cls ? ' ' + cls : ''}" data-cid="${c.id}"><div class="u"><img src="${c.avatar}" alt=""${a({ push: 'friend-profile', params: { name: c.who } })}>${mine || c.followed ? '' : `<button class="jia" data-hs="sqFollowC" aria-label="关注：${esc(c.who)}">${I('plus', 10)}</button>`}</div>
    <div class="c"><div class="hd"><b>${esc(c.who)}</b><span>${esc(c.when)}</span></div><div class="d">${esc(c.text)}</div>
    <div class="ln"><button data-hs="sqCLike" data-n="${c.likes}" aria-label="点赞评论，当前 ${c.likes}">${I('heart-o', 15)}<span>${c.likes || ''}</span></button><button data-hs="sqReply" data-who="${esc(c.who)}" aria-label="回复评论">${I('bubble-o', 15)}</button>${mine ? `<button data-hs="sqDel" aria-label="删除评论">删除</button>` : `<button data-sheet="report" aria-label="举报评论">举报</button>`}</div></div></div>`;
  const REASONS = ['垃圾广告', '色情低俗', '违法违规', '人身攻击', '虚假信息', '侵犯隐私', '其他'];
  P.page({
    id: 'square', title: '帖文', area: '首页', route: '/pages/square/detail/index',
    states: ['normal', 'no-media', 'long-value', 'owner', 'loading', 'comments-empty', 'comments-error', 'submitting', 'error', 'gone', 'missing-param', 'closed', 'unavailable'],
    refs: { normal: 'A10-square-detail-normal', 'no-media': 'A12-square-detail-nomedia', 'long-value': 'A11-square-detail-longtext', loading: 'A13-square-detail-skeleton' },
    nav: { title: '' },
    sheets: {
      report: () => `<h4>选择举报原因</h4><div class="group">${REASONS.map((r) => `<div class="cell ${K}rsn" data-hs="sqReason"><div class="tx"><b>${r}</b></div><span class="ck">${I('check', 18)}</span></div>`).join('')}</div><div class="pad" style="padding:14px 16px 16px"><button class="btn primary" data-hs="sqReport">提交举报</button></div>`,
      reply: () => `<h4>回复评论</h4><div class="row pad" style="padding-bottom:18px"><img class="avatar" src="${me.avatar}" width="34" height="34" alt=""><div class="searchf" style="flex:1;margin:0;height:42px;border-radius:22px"><input data-hs-reply placeholder="回复 ${esc(H.replyTo || '')}" aria-label="回复内容"></div><button class="btn small" style="background:#F8F8F8;color:#000" data-hs="submit" data-then='{"toast":"回复已发送"}'>完成</button></div>`,
      viewer: () => ({ full: true, html: `<div class="between" style="padding:0 16px 10px"><span class="small muted">${(H.viewIdx || 0) + 1} / ${(H.viewPics || []).length}</span><button class="glass-btn" data-close aria-label="关闭">${I('xmark', 18)}</button></div><div class="${K}viewer"><img src="${(H.viewPics || [])[H.viewIdx || 0]}" alt="大图"></div><div class="pad row" style="margin-top:14px"><button class="btn secondary" data-toast="已保存到相册">${I('down', 18)} 保存</button><button class="btn secondary" data-sheet="share">${I('share', 18)} 分享</button></div>` }),
      edit: ({ params, state }) => ({ full: true, html: `<h4>编辑帖文</h4><div class="field"><textarea style="min-height:200px">${esc(postFor(params, state).text)}</textarea><div class="hint"><span>只改正文，图片、地点和关联保留</span><span>500</span></div></div><div class="pad"><button class="btn primary" data-hs="submit" data-then='{"toast":"已保存修改"}'>保存</button></div>` }),
    },
    render: ({ state, params }) => {
      const gone = (title, cta) => `<div class="state-box"><span class="ico">${I('tray', 26)}</span><b>${title}</b><button class="btn secondary" data-back>${cta}</button></div>`;
      if (state === 'loading') return `<div class="pad gap12"><div class="row"><div class="sk" style="width:44px;height:44px;border-radius:50%"></div><div class="gap8" style="flex:1"><div class="sk" style="height:16px;width:40%"></div><div class="sk" style="height:12px;width:25%"></div></div></div><div style="padding-left:54px" class="gap8"><div class="sk" style="height:16px"></div><div class="sk" style="height:16px;width:80%"></div><div class="sk" style="height:180px;margin-top:6px"></div></div></div>`;
      if (state === 'error') return `${P.ui.error({ title: '动态加载失败' })}<div class="pad"><button class="btn secondary" data-back>返回上一页</button></div>`;
      if (state === 'gone') return gone('链接已失效', '返回');
      if (state === 'missing-param') return gone('没有找到这条帖文', '返回上一页');
      if (state === 'closed') return gone('社区暂未开放', '返回上一页');
      if (state === 'unavailable') return gone('这条帖文暂不可用', '返回上一页');
      const p = postFor(params, state); const own = state === 'owner';
      const block = { t: '拉黑作者', destructive: true, dialog: { title: '拉黑 ' + p.who + '？', msg: '拉黑后不再显示 TA 的帖文和评论，TA 也不能给你发消息。', ok: '拉黑', danger: true, then: { toast: '已拉黑 ' + p.who } } };
      const more = own
        ? { asheet: { title: '帖文操作', items: [{ t: '编辑', sheet: 'edit', full: '' }, { t: '删除', destructive: true, dialog: { title: '删除这条帖文？', msg: '删除后其他人将看不到它，评论也会一起移除。', ok: '删除', danger: true, then: { state: 'unavailable' } } }] } }
        : { asheet: { title: '帖文操作', items: [{ t: '分享', sheet: 'share' }, { t: '举报', sheet: 'report' }, block] } };
      const cmts = state === 'comments-empty' ? P.ui.empty({ icon: 'bubble', title: '还没有评论', detail: '来说第一句吧' })
        : state === 'comments-error' ? `<div class="state-box" style="margin:20px 16px"><b>评论加载失败</b><button class="btn primary" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`
          : COMMENTS.map((c) => comment(c, false)).join('');
      const busy = state === 'submitting';
      return `<div class="${K}ph"><img class="av" src="${p.avatar}" alt=""${a({ asheet: { title: p.who, items: [{ t: '查看主页', push: 'friend-profile', params: { name: p.who } }, { t: '发私信', push: 'im-chat', params: { name: p.who } }, { t: '关注', toast: '已关注 ' + p.who }, Object.assign({}, block, { t: '拉黑' })] } })} aria-label="打开用户主页"><div class="md"><b>${esc(p.who)}</b><span>${esc(p.when)}</span></div>${own ? '' : `<button class="${K}gz" data-toggle="已关注" aria-label="关注：${esc(p.who)}"><span>关注</span></button>`}<button class="glass-btn"${a(more)} aria-label="更多操作">${I('ellipsis', 20)}</button></div>
        <div class="${K}pb"><div class="${K}pt">${esc(p.text)}</div>
          ${p.pics.length ? `<div class="${K}media">${p.pics.map((src, i) => `<img src="${src}" alt="帖文图片 ${i + 1}" data-hs="sqView" data-i="${i}" data-pics='${esc(JSON.stringify(p.pics))}'>`).join('')}</div>` : ''}
          ${state === 'long-value' ? `<div class="${K}playcard"${a({ push: 'topic-detail', params: { id: 't2' } })}><div class="im"><img src="assets/shanghai-slice.jpg" alt=""></div><div class="bd"><div><b>苏州河胶片计划</b><div class="small muted">已完成 · 4 个节点 · 9.4 km</div></div><button class="btn small secondary"${a({ push: 'template-detail', params: { id: 't2' } })}>用这个模板</button><button class="btn small" style="background:#F8F8F8;color:#000"${a({ push: 'roam-start', params: { id: 't2' } })}>去玩</button></div></div>` : ''}
          <div class="${K}acts"><button class="like" data-hs="sqLike" data-n="${p.likes}" aria-label="点赞，当前 ${p.likes}">${I('heart-o', 20)}<span>${p.likes || ''}</span></button><button data-hs="sqFocus" aria-label="评论，当前 ${p.comments}">${I('bubble-o', 20)}<span data-hs-ccount>${state === 'comments-empty' ? '' : p.comments}</span></button><button class="fav" data-hs="sqFav" aria-label="收藏帖文">${I('star-o', 20)}</button><button data-sheet="share" aria-label="转发帖文">${I('share', 19)}</button></div></div>
        <div class="${K}cl" data-hs-clist>${cmts}</div>
        <div class="${K}cbar"><img src="${me.avatar}" alt=""><div class="in${busy ? ' busy' : ''}"><input data-hs-cin placeholder="${busy ? '正在发送…' : '留下你的评论'}"${busy ? ' disabled' : ''} enterkeyhint="send" aria-label="评论内容，输入后按发送键提交">${busy ? '<span class="small muted" role="status" style="padding-right:10px">发送中</span>' : `<button class="send" data-hs="sqSend" aria-label="发送">${I('back', 14).replace('<svg', '<svg style="transform:rotate(90deg)"')}</button>`}</div></div>`;
    },
    bind: (root, ctx) => {
      const input = root.querySelector('[data-hs-cin]'); if (!input) return;
      const wrap = input.parentElement;
      input.addEventListener('input', () => wrap.classList.toggle('has', !!input.value.trim()));
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter') H.acts.sqSend(); });
      if (ctx.state === 'submitting') setTimeout(() => { if (!root.isConnected) return; P.nav.setState('normal'); P.toast('评论已发布'); }, 1500);
    },
  });
  const top = () => document.querySelector('.stack > .screen:last-child');
  Object.assign(H.acts, {
    sqLike: (el) => { const on = el.classList.toggle('on'); const n = +el.dataset.n + (on ? 1 : 0); el.innerHTML = `${I(on ? 'heart' : 'heart-o', 20)}<span>${n || ''}</span>`; el.classList.remove(K + 'burst'); void el.offsetWidth; if (on) el.classList.add(K + 'burst'); },
    sqFav: (el) => { const on = el.classList.toggle('on'); el.innerHTML = I(on ? 'star' : 'star-o', 20); el.setAttribute('aria-label', on ? '取消收藏' : '收藏帖文'); el.classList.remove(K + 'burst'); void el.offsetWidth; if (on) el.classList.add(K + 'burst'); P.toast(on ? '已收藏，可在「我的收藏」查看' : '已取消收藏'); },
    sqCLike: (el) => { const on = el.classList.toggle('on'); const n = +el.dataset.n + (on ? 1 : 0); el.innerHTML = `${I(on ? 'heart' : 'heart-o', 15)}<span>${n || ''}</span>`; },
    sqFollowC: (el) => { el.classList.add('on'); P.toast('已关注'); },
    sqFocus: () => { const i = top().querySelector('[data-hs-cin]'); if (i && !i.disabled) i.focus(); },
    sqReply: (el) => { H.replyTo = el.dataset.who; P.openSheet('reply'); setTimeout(() => { const i = document.querySelector('[data-hs-reply]'); if (i) i.focus(); }, 380); },
    sqView: (el) => { H.viewPics = JSON.parse(el.dataset.pics); H.viewIdx = +el.dataset.i; P.openSheet('viewer', true); },
    sqReason: (el) => { el.parentElement.querySelectorAll('.' + K + 'rsn').forEach((c) => c.classList.toggle('on', c === el)); },
    sqReport: (el) => { if (!document.querySelector('#sheet .' + K + 'rsn.on')) { P.toast('请选择举报原因'); return; } el.classList.add('busy'); el.textContent = ''; setTimeout(() => { P.closeOverlays(); P.toast('举报已提交，我们会尽快处理'); }, 900); },
    sqDel: (el) => { H.delEl = el.closest('.' + K + 'cm'); P.openDialog({ title: '删除这条评论？', msg: '删除后无法恢复。', ok: '删除', danger: true, then: { hs: 'sqDelGo' } }); },
    sqDelGo: () => { P.closeOverlays(); const c = H.delEl; if (c) { c.classList.add(K + 'cm', 'del'); c.querySelector('.d').textContent = '该评论已删除'; c.querySelector('.ln').remove(); } P.toast('评论已删除'); },
    sqSend: () => {
      const root = top(); const input = root.querySelector('[data-hs-cin]'); const v = input && input.value.trim();
      if (!v) { P.toast('先写点什么吧'); return; }
      const wrap = input.parentElement; wrap.classList.add('busy'); wrap.classList.remove('has'); input.disabled = true; input.value = ''; input.placeholder = '正在发送…';
      setTimeout(() => {
        const list = root.querySelector('[data-hs-clist]'); if (!list) return;
        if (!list.querySelector('.' + K + 'cm')) list.innerHTML = '';
        list.insertAdjacentHTML('afterbegin', comment({ id: 'n' + Date.now(), who: me.name, avatar: me.avatar, when: '刚刚', text: v, likes: 0 }, true, 'in'));
        const cc = root.querySelector('[data-hs-ccount]'); if (cc) cc.textContent = (+cc.textContent || 0) + 1;
        wrap.classList.remove('busy'); input.disabled = false; input.placeholder = '留下你的评论'; P.toast('评论已发布');
      }, 800);
    },
  });

  /* ======================= my-likes (我的收藏) ======================= */
  const FAV_TOPICS = [{ id: 't1', name: '街头寻味猎人', type: '自由探索 · 4 小时', img: 'assets/flavor-tour.jpg' }, { id: 't2', name: '苏州河胶片计划', type: '自由探索 · 5 小时', img: 'assets/shanghai-slice.jpg' }, { id: 't5', name: '中年的一天', type: '城市剧情 · 3 小时', img: 'assets/midlife-day.jpg' }];
  const FAV_NODES = [{ id: 'm1', name: '河畔咖啡', type: '静安区南苏州路 1247 号', img: 'assets/home-search/mer1.jpg' }, { id: 'm2', name: '梧桐书房', type: '徐汇区武康路 99 号', img: 'assets/city-camera.jpg' }];
  const favCard = (f, kind, i) => `<div class="${K}fav" style="animation-delay:${i * 50}ms" data-fid="${f.id}"><img src="${f.img}" alt=""${a({ push: kind === 'node' ? 'poi-detail' : 'topic-detail', params: { id: f.id } })} aria-label="打开${esc(f.name)}"><div class="sc"></div><div class="bd"><b>${esc(f.name)}</b><span>${esc(f.type)}</span></div><div class="ac"><button class="glass-btn" data-sheet="share" aria-label="分享${kind === 'node' ? '据点' : '主题'}">${I('share', 17)}</button><button class="glass-btn liked" data-hs="unfav" data-kind="${kind}" aria-label="取消收藏">${I('heart', 17)}</button></div></div>`;
  const postCard = (p, i) => `<div class="${K}post" style="animation-delay:${i * 50}ms" data-fid="${p.id}"${a({ push: 'square', params: { id: p.id } })} aria-label="查看收藏的动态"><div class="hd"><img src="assets/avatar.jpg" alt=""><b>${esc(p.who)}</b><button class="glass-btn" style="min-width:34px;height:34px"${a({ asheet: { title: '帖文操作', items: [{ t: '取消收藏', destructive: true, hs: 'unfavPost', fid: p.id }] } })} aria-label="更多">${I('ellipsis', 16)}</button></div><p>${esc(p.text)}</p><div class="pic" style="background-image:url(${p.img})"></div><div class="ln"><button data-hs="sqCLike" data-n="${p.likes}" aria-label="点赞">${I('heart-o', 16)}<span>${p.likes}</span></button><button${a({ push: 'square', params: { id: p.id } })} aria-label="评论">${I('bubble-o', 16)}<span>${p.comments}</span></button><button class="sh" data-sheet="share" aria-label="分享">${I('share', 16)}</button></div></div>`;
  const favPane = (state, kind) => {
    const noun = { post: '帖文', topic: '主题', node: '据点' }[kind];
    if (state === 'signed-out') return `<div class="state-box"><span class="ico">${I('lock', 26)}</span><b>登录后查看收藏</b><button class="btn primary" data-push="login">登录</button></div>`;
    if (state === 'error') return P.ui.error({ icon: 'tray', title: '收藏加载失败' });
    if (state === 'loading') return kind === 'post' ? `<div class="pad gap12">${'<div class="sk" style="height:250px;border-radius:16px"></div>'.repeat(2)}</div>` : `<div class="pad gap12">${'<div class="sk" style="height:196px;border-radius:16px"></div>'.repeat(3)}</div>`;
    if (state === 'empty') return P.ui.empty({ icon: kind === 'post' ? 'bubble' : kind === 'topic' ? 'route' : 'pin', title: `暂无收藏的${noun}`, action: { label: kind === 'post' ? '去俱乐部看看' : '去发现主题', on: kind === 'post' ? { tab: 'clubs' } : { push: 'topic-list' } } });
    const items = kind === 'post' ? P.data.posts.map(postCard) : (kind === 'topic' ? FAV_TOPICS : FAV_NODES).map((f, i) => favCard(f, kind, i));
    return `${state === 'refreshing' ? `<div class="${K}refresh"><span>正在更新收藏…</span></div>` : ''}${state === 'partial' ? `<div class="banner err">${I('warn', 16)}刷新没有成功，显示的是上次的收藏<button class="link" data-busy data-busy-then='{"state":"normal"}' style="margin-left:auto">重试</button></div>` : ''}<div data-hs-favlist="${kind}">${items.join('')}</div><div class="${K}end" data-hs-favend="${kind}">已加载全部${noun}</div>`;
  };
  P.page({
    id: 'my-likes', title: '我的收藏', area: '首页', route: '/pages/mylike/mylike',
    states: ['normal', 'loading', 'refreshing', 'partial', 'empty', 'error', 'signed-out'],
    refs: { normal: 'A45-mylike-topic', refreshing: 'A48-mylike-refreshing' },
    nav: { title: '' },
    render: ({ state, params }) => {
      const sel = params.tab != null ? +params.tab : 0;
      return `<div class="lt">我的收藏</div>${P.ui.seg(['帖文', '主题', '据点'], sel, 'fav')}<div style="height:10px"></div>${state === 'normal' || state === 'refreshing' || state === 'partial' ? `<button class="${K}note" data-dialog='{"title":"收藏与推荐","msg":"推荐会参考你的浏览、点赞等行为。取消收藏只会把内容从这里移除，不会撤回已经记录的推荐兴趣。目前还不能设置推荐偏好，也不能把某个内容排除出推荐。","ok":"知道了","cancel":false,"then":{"toast":""}}' aria-label="查看推荐说明">推荐说明 ${I('info', 12)}</button>` : ''}
        ${P.ui.pane('fav', 0, favPane(state, 'post'), sel)}${P.ui.pane('fav', 1, favPane(state, 'topic'), sel)}${P.ui.pane('fav', 2, favPane(state, 'node'), sel)}`;
    },
  });
  const removeCard = (card, kind) => {
    if (!card) return;
    const list = card.parentElement; card.classList.add('gone');
    setTimeout(() => {
      card.remove();
      if (list && !list.children.length) { const noun = { post: '帖文', topic: '主题', node: '据点' }[kind]; const end = list.parentElement.querySelector(`[data-hs-favend="${kind}"]`); if (end) end.remove(); list.outerHTML = P.ui.empty({ icon: 'tray', title: `暂无收藏的${noun}` }); }
    }, 360);
    P.toast('已取消收藏');
  };
  // G5 audit: mylike.js asks first — topics 「提示 / 确定要取消点赞吗？」 → 取消点赞成功; places 「确定要取消收藏吗？」 → 已取消收藏
  let pendingUnfav = null;
  H.acts.unfav = (el) => {
    pendingUnfav = { card: el.closest('.' + K + 'fav'), kind: el.dataset.kind };
    P.openDialog({ title: '提示', msg: el.dataset.kind === 'topic' ? '确定要取消点赞吗？' : '确定要取消收藏吗？', ok: '确定', then: { hs: 'unfavGo' } });
  };
  H.acts.unfavGo = () => {
    P.closeOverlays(); const pu = pendingUnfav; pendingUnfav = null; if (!pu) return;
    removeCard(pu.card, pu.kind);
    if (pu.kind === 'topic') setTimeout(() => P.toast('取消点赞成功'), 20);
  };
  H.acts.unfavPost = (el) => { P.closeOverlays(); removeCard(top().querySelector(`.${K}post[data-fid="${el.dataset.fid}"]`), 'post'); };

  /* ======================= notifications (通知中心, app-only) ======================= */
  const N = [
    { id: 'n1', k: 1, unread: true, ic: 'heart', tint: '#FF375F', who: '阿柚', title: '阿柚 赞了你的帖文', body: '昨晚的外滩夜行路线太好玩了，第三个线索在老码头。', when: '2 分钟前', thumb: 'assets/fe-night.jpg', on: { push: 'square', params: { id: 'p1' } } },
    { id: 'n2', k: 1, unread: true, ic: 'bubble', tint: '#0A84FF', who: '林野', title: '林野 评论了你', body: '「第三个线索我也找到了！老码头那家咖啡店门口。」', when: '18 分钟前', thumb: 'assets/fe-night.jpg', on: { push: 'square', params: { id: 'p1' } } },
    { id: 'n3', k: 2, unread: true, ic: 'ticket', tint: '#30D158', title: '外滩夜行 今晚 19:30 开始', body: '记得提前 15 分钟到老码头集合，电子票在票夹里。', when: '1 小时前', on: { push: 'ticket-detail', params: { id: 'k1' } } },
    { id: 'n4', k: 1, unread: false, ic: 'person', tint: '#7B5BD6', title: '小北 关注了你', body: '来自 苏州河摄影社', when: '昨天', on: { push: 'friend-profile', params: { name: '小北' } } },
    { id: 'n5', k: 3, unread: false, ic: 'people', tint: '#FF9F0A', title: '外滩夜行俱乐部 通过了你的加入申请', body: '现在可以在频道里和成员聊天、报名近期团了。', when: '昨天', on: { push: 'club-detail', params: { id: 'c1' } } },
    { id: 'n6', k: 2, unread: false, ic: 'calendar', tint: '#B3141D', title: '圣诞颂歌 · 城市夜游', body: '报名 12月15日 开放，先收藏不错过。', when: '周一', thumb: 'assets/home-search/fog.jpg', on: { push: 'activity-list' } },
    { id: 'n7', k: 3, unread: false, ic: 'store', tint: '#636366', title: '商家入驻申请 审核中', body: '河畔咖啡 · 资料初审预计 1–3 个工作日。', when: '12月8日', on: { push: 'merchant-intro', pstate: 'applied' } },
    { id: 'n8', k: 3, unread: false, ic: 'megaphone', tint: '#636366', title: '城瘾官方', body: '新的城市主题上线了：苏州河胶片计划。', when: '12月8日', on: { push: 'topic-detail', params: { id: 't2' } } },
  ];
  const nrow = (n) => `<div class="${K}nrow${n.unread ? ' unread' : ''}" data-hs="notif" data-nid="${n.id}"><span class="ic" style="background:${n.tint}">${I(n.ic, 20)}</span><div class="tx"><div class="between" style="align-items:flex-start"><b>${esc(n.title)}</b><span class="tm">${esc(n.when)}</span></div><div class="between" style="align-items:flex-start"><p>${esc(n.body)}</p><button class="more"${a({ asheet: { items: [{ t: '标为已读', hs: 'notifRead', nid: n.id }, { t: '删除这条通知', destructive: true, hs: 'notifDel', nid: n.id }] } })} aria-label="更多">${I('ellipsis', 16)}</button></div></div>${n.thumb ? `<img class="th" src="${n.thumb}" alt="">` : ''}</div>`;
  const nlist = (k) => { const arr = N.filter((n) => !k || n.k === k); return arr.length ? arr.map(nrow).join('') : P.ui.empty({ icon: 'bell', title: '这里还没有通知' }); };
  P.page({
    id: 'notifications', title: '通知', area: '首页', route: null,
    states: ['normal', 'loading', 'empty', 'error', 'signed-out', 'offline'],
    nav: { title: '通知', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '全部标为已读', hs: 'notifAll' }, { t: '通知设置', push: 'settings' }] } } }] },
    render: ({ state }) => {
      if (state === 'signed-out') return P.ui.signedOut({ detail: '登录后查看点赞、评论和活动提醒' });
      const seg = P.ui.seg(['全部', '互动', '活动', '系统'], 0, 'ntf');
      if (state === 'loading') return seg + `<div style="height:12px"></div><div class="pad gap12">${'<div class="row"><div class="sk" style="width:42px;height:42px;border-radius:50%"></div><div class="gap8" style="flex:1"><div class="sk" style="height:15px;width:60%"></div><div class="sk" style="height:12px;width:85%"></div></div></div>'.repeat(6)}</div>`;
      if (state === 'error') return seg + P.ui.error({ title: '通知加载失败' });
      if (state === 'empty') return seg + P.ui.empty({ icon: 'bell', title: '还没有通知', detail: '有人点赞、评论，或者你报名的活动快开始时，会在这里告诉你', action: { label: '去逛逛', on: { tab: 'home' } } });
      const unread = N.filter((n) => n.unread).length;
      return `${state === 'offline' ? P.ui.offline() : ''}${seg}<div class="between" style="margin:12px 16px 4px"><span class="small muted" data-hs-unread>${unread ? `${unread} 条未读` : '全部已读'}</span><button class="btn small secondary" data-hs="notifAll">全部标为已读</button></div>${[0, 1, 2, 3].map((k) => P.ui.pane('ntf', k, nlist(k))).join('')}`;
    },
  });
  const nroot = () => document.querySelector('.stack > .screen[data-page="notifications"]');
  const syncUnread = () => { const r = nroot(); if (!r) return; const n = N.filter((x) => x.unread).length; const el = r.querySelector('[data-hs-unread]'); if (el) el.textContent = n ? `${n} 条未读` : '全部已读'; };
  const markRead = (id) => { const n = N.find((x) => x.id === id); if (n) n.unread = false; const r = nroot(); if (r) r.querySelectorAll(`[data-nid="${id}"]`).forEach((e) => e.classList.remove('unread')); syncUnread(); };
  Object.assign(H.acts, {
    notif: (el, e) => { if (e.target.closest('.more')) { P.openActionSheet(JSON.parse(e.target.closest('.more').dataset.asheet)); return; } const n = N.find((x) => x.id === el.dataset.nid); markRead(n.id); setTimeout(() => P.nav.push(n.on.push, n.on.params || {}, n.on.pstate || 'normal'), 120); },
    notifRead: (el) => { P.closeOverlays(); markRead(el.dataset.nid); P.toast('已标为已读'); },
    notifDel: (el) => { P.closeOverlays(); const i = N.findIndex((x) => x.id === el.dataset.nid); if (i >= 0) N.splice(i, 1); const r = nroot(); if (r) r.querySelectorAll(`[data-nid="${el.dataset.nid}"]`).forEach((x) => { x.classList.add('gone'); setTimeout(() => x.remove(), 360); }); syncUnread(); P.toast('已删除'); },
    notifAll: () => { P.closeOverlays(); N.forEach((n) => { n.unread = false; }); const r = nroot(); if (r) r.querySelectorAll('.unread').forEach((x) => x.classList.remove('unread')); syncUnread(); P.toast('已全部标为已读'); },
  });
})(window.Proto);
