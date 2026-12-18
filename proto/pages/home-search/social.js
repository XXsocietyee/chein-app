/* home-search lane: square (/pages/square/detail/index), my-likes (/pages/mylike/mylike), notifications (app).
   12-17: square + my-likes 按小程序还原 (uses H.xSearch/H.xEmpty/H.xSk helpers defined in search.js). */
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

  /* ======================= square (pages/square/detail/index) ======================= */
  // 12-17 按小程序还原: post-head(头像 40 · 昵称/时间 · 关注 · ···) → post-body(缩进 64,正文 / 媒体横滑 / 动作行)
  // → 评论列表 → 底部「头像 + 留下你的评论」条。refs A10–A13。
  const Y = 'sqx-';
  const sqCss = `
.screen[data-page="square"] .${Y}wp{padding:6px 0 0}
.${Y}head{display:flex;align-items:center;gap:12px;padding:0 12px;margin-bottom:10px}
.${Y}av{width:40px;height:40px;flex:none;border-radius:50%;object-fit:cover;cursor:pointer;display:block}
.${Y}mid{flex:1;min-width:0}
.${Y}name{font:600 15px var(--sys);color:#F8F8F8;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${Y}name.handle{min-height:40px;display:flex;align-items:center}
.${Y}time{margin-top:4px;font-size:13px;color:#A8A8A8}
.${Y}gz{flex:none;width:58px;height:28px;padding:0;font:500 12px var(--sys);color:#F8F8F8;background:transparent;border:1px solid rgba(255,255,255,.16);border-radius:999px;cursor:pointer}
.${Y}gz.on{color:#A8A8A8}
.${Y}more{flex:none;min-width:44px;min-height:44px;margin-right:-12px;display:flex;align-items:center;justify-content:center;background:none;border:0;color:#C7C7C7;cursor:pointer}
.${Y}body{display:flex;flex-direction:column;gap:10px;padding:0 12px 0 64px}
.${Y}text{font:15px/1.4 var(--sys);color:#F8F8F8;overflow-wrap:anywhere;white-space:pre-wrap}
.${Y}media{display:flex;gap:8px;overflow-x:auto;scrollbar-width:none;margin-right:-12px;padding-right:12px}
.${Y}media::-webkit-scrollbar{display:none}
.${Y}media img{flex:none;width:calc(100% - 12px);height:150px;border-radius:16px;object-fit:cover;background:#141416;cursor:pointer}
.${Y}media img:only-child{width:100%}
.${Y}play{position:relative;width:100%;height:248px;overflow:hidden;border-radius:16px;background:#141416;cursor:pointer}
.${Y}play img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.${Y}play .sc{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0),rgba(0,0,0,.55) 55%,rgba(0,0,0,.92))}
.${Y}play .bg{position:absolute;top:14px;left:14px;padding:5px 10px;border-radius:999px;font:500 11px var(--sys);color:#F8F8F8;background:rgba(0,0,0,.55)}
.${Y}play .bd{position:absolute;left:14px;right:14px;bottom:14px}
.${Y}play .t{font:700 22px/1.25 var(--sys);color:#fff;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${Y}play .s{margin-top:4px;font-size:12px;color:rgba(255,255,255,.82)}
.${Y}play .bs{display:flex;gap:10px;margin-top:12px}
.${Y}play .bs button{flex:1;min-height:44px;border:0;border-radius:999px;font:500 16px var(--sys);cursor:pointer}
.${Y}play .gh{background:rgba(255,255,255,.14);color:#F8F8F8}.${Y}play .so{background:#F8F8F8;color:#000}
.${Y}acts{display:flex;align-items:center;padding-top:4px}
.${Y}act{min-height:44px;display:flex;align-items:center;margin-right:16px;background:none;border:0;padding:0;color:#C7C7C7;cursor:pointer;font:13px var(--sys)}
.${Y}act svg{margin-right:6px}
.${Y}act.like.on{color:#E5484D}.${Y}act.fav.on{color:#F8F8F8}
.${Y}act.sh img{width:20px;height:20px;filter:invert(1);opacity:.8}
.${Y}list{border-top:1px solid rgba(255,255,255,.08);padding-top:6px}
.${Y}dl{padding:10px 12px}
.${Y}item{display:flex;align-items:flex-start}
.${Y}user{position:relative;margin-right:12px;flex:none}
.${Y}user img.a{width:32px;height:32px;border-radius:50%;display:block;object-fit:cover}
.${Y}jia{position:absolute;right:-3px;bottom:-3px;width:16px;height:16px;border-radius:50%;background:#F8F8F8;border:2px solid #000;display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer;box-sizing:border-box}
.${Y}jia img{width:7px;height:7px;filter:brightness(0)}
.${Y}col2{flex:1;min-width:0}
.${Y}tit{display:flex;justify-content:space-between;align-items:center}
.${Y}tit b{font:500 12px var(--sys);color:#F8F8F8}.${Y}tit span{font-size:11px;color:#A8A8A8}
.${Y}desc{margin:3px 0 0;font-size:12px;line-height:1.5;color:#C7C7C7}
.${Y}link{display:flex;align-items:center}
.${Y}link button{min-width:44px;min-height:44px;margin-right:14px;padding:0;background:none;border:0;color:#F8F8F8;display:flex;align-items:center;gap:4px;font:12px var(--sys);cursor:pointer}
.${Y}link button.on{color:#E5484D}
.${Y}link .rp{color:#A8A8A8;font-size:11px;margin-left:9px}
.screen[data-page="square"]{display:flex;flex-direction:column}
.screen[data-page="square"]>*{flex-shrink:0}
.${Y}kong{flex:1 0 24px}
.${Y}npl{position:sticky;bottom:0;display:flex;align-items:center;gap:10px;padding:8px 12px 30px;background:var(--bg,#000);border-top:.5px solid rgba(255,255,255,.08);z-index:5}
.${Y}npl img{width:32px;height:32px;border-radius:50%;flex:none;object-fit:cover}
.${Y}in{position:relative;flex:1;min-width:0;border-radius:999px;background:#3B3B3D;padding:8px 14px}
.${Y}in.idle{opacity:.82}
.${Y}in input{width:100%;height:20px;background:none;border:0;outline:none;color:#F8F8F8;font:14px var(--sys)}
.${Y}in input::placeholder{color:#A3A3A5}
.${Y}in .sending{position:absolute;right:12px;top:50%;transform:translateY(-50%);font-size:11px;color:#A8A8A8}
.${Y}state{display:flex;flex-direction:column;gap:16px;padding:0 16px;min-height:600px}
.${Y}rinfo{display:flex;align-items:center;justify-content:space-between;padding:8px 16px 18px}
.${Y}rinfo img{width:40px;height:40px;border-radius:50%;flex:none}
.${Y}rinfo .ip{flex:1;min-width:0;height:40px;margin:0 8px;border-radius:16px;background:#141416}
.${Y}rinfo .ip input{width:100%;height:40px;padding:0 14px;box-sizing:border-box;background:none;border:0;outline:none;color:#F8F8F8;font:12px var(--sys)}
.${Y}rinfo button{width:70px;height:40px;border-radius:16px;border:0;background:#F8F8F8;color:#000;font:700 15px var(--sys);cursor:pointer}
@keyframes ${Y}pop{0%{transform:scale(1)}40%{transform:scale(1.3)}100%{transform:scale(1)}}
.${Y}act.burst svg{animation:${Y}pop .3s cubic-bezier(.3,1.4,.5,1)}
@media (prefers-reduced-motion: reduce){.${Y}act.burst svg{animation:none}}`;
  const sqSt = document.createElement('style'); sqSt.id = Y + 'style'; sqSt.textContent = sqCss; document.head.appendChild(sqSt);

  const AV = 'assets/xcx/d_profile.png';
  const COVER = 'assets/xcx/route_city_cover.jpg';
  const HUB = { id: 'p0', who: '城瘾Hub', when: '405天前', avatar: AV, text: '发现小程序的 “路线智能规划” 太懂上海了！输入外滩、豫园两个目的地，自动生成 “老城厢逛吃 + 外滩夜景” 一日游路线，还标了豫园里必吃的南翔小笼窗口，懒人直接抄作业～', pics: [COVER], likes: 0, comments: 2 };
  // A11 实拍:昵称/时间为空的长正文帖(验证长文不越出屏幕),无评论数
  const LONG = '城市的细节不会在匆忙经过时自己出现。沿着河岸慢慢走，留意门牌、砖缝、旧招牌和夜色里仍亮着的窗，把这段足够长的文字完整排进卡片，任何一个连续片段都不应该超过屏幕边缘。';
  const postFor = (params, state) => {
    const base = params.id && params.id !== 'p0' ? P.data.posts.find((p) => p.id === params.id) : null;
    const p = base ? { id: base.id, who: base.who, when: base.when, avatar: AV, text: base.text, pics: [base.img], likes: base.likes, comments: base.comments } : Object.assign({}, HUB);
    if (state === 'owner') Object.assign(p, { who: me.name, avatar: me.avatar, when: '2小时前' });
    if (state === 'long-value') Object.assign(p, { who: '', when: '', text: LONG, pics: [COVER], comments: 0, noFollow: true });
    if (state === 'no-media') p.pics = [];
    if (state === 'play-card') Object.assign(p, { pics: [], play: { cover: 'assets/shanghai-slice.jpg', title: '苏州河胶片计划', sub: '自由探索 · 4 个节点', remix: true, id: 't2' } });
    return p;
  };
  const COMMENTS = [{ id: 'c1', who: '林野', avatar: 'assets/avatar.jpg', when: '08-05 10:00', text: '今天沿着街区找到了一处新的城市细节。', likes: 3, followed: false }];
  const fwd = `<img src="assets/xcx/icon_share.png" alt="">`;
  const comment = (c, mine, cls) => `<div class="${Y}dl${cls ? ' ' + cls : ''}" data-cid="${c.id}"><div class="${Y}item"><div class="${Y}user"><img class="a" src="${c.avatar}" alt=""${a({ push: 'friend-profile', params: { name: c.who } })}>${mine || c.followed ? '' : `<button class="${Y}jia" data-hs="sqFollowC" aria-label="关注：${esc(c.who)}"><img src="assets/xcx/icon_jia.png" alt=""></button>`}</div>
    <div class="${Y}col2"><div class="${Y}tit"><b>${esc(c.who)}</b><span>${esc(c.when)}</span></div><div class="${Y}desc">${esc(c.text)}</div>
    <div class="${Y}link"><button data-hs="sqCLike" data-n="${c.likes}" aria-label="点赞评论，当前 ${c.likes}">${I('heart-o', 16)}<span>${c.likes || ''}</span></button><button data-hs="sqReply" data-who="${esc(c.who)}" aria-label="回复评论">${I('bubble-o', 16)}</button>${mine ? `<button class="rp" data-hs="sqDel" aria-label="删除评论">删除</button>` : `<button class="rp" data-sheet="report" aria-label="举报评论">举报</button>`}</div></div></div></div>`;
  const REASONS = ['垃圾广告', '色情低俗', '违法违规', '人身攻击', '虚假信息', '侵犯隐私', '其他'];
  P.page({
    id: 'square', title: '帖文', area: '首页', route: '/pages/square/detail/index',
    states: ['normal', 'no-media', 'long-value', 'play-card', 'owner', 'loading', 'comments-loading', 'comments-empty', 'comments-error', 'submitting', 'error', 'gone', 'missing-param', 'closed', 'unavailable'],
    refs: { normal: 'A10-square-detail-normal', 'no-media': 'A12-square-detail-nomedia', 'long-value': 'A11-square-detail-longtext', loading: 'A13-square-detail-skeleton' },
    nav: { title: '' },
    sheets: {
      report: () => `<h4>选择举报原因</h4><div class="group">${REASONS.map((r) => `<div class="cell ${K}rsn" data-hs="sqReason"><div class="tx"><b>${r}</b></div><span class="ck">${I('check', 18)}</span></div>`).join('')}</div><div class="pad" style="padding:14px 16px 16px"><button class="btn primary" data-hs="sqReport">提交举报</button></div>`,
      reply: () => `<h4>回复评论</h4><div class="${Y}rinfo"><img src="${me.avatar}" alt=""><div class="ip"><input data-hs-reply placeholder="回复评论" enterkeyhint="send" aria-label="回复内容"></div><button data-hs="submit" data-then='{"toast":"回复成功"}'>完成</button></div>`,
      viewer: () => ({ full: true, html: `<div class="between" style="padding:0 16px 10px"><span class="small muted">${(H.viewIdx || 0) + 1} / ${(H.viewPics || []).length}</span><button class="glass-btn" data-close aria-label="关闭">${I('xmark', 18)}</button></div><div class="${K}viewer"><img src="${(H.viewPics || [])[H.viewIdx || 0]}" alt="大图"></div>` }),
      edit: ({ params, state }) => ({ full: true, html: `<h4>编辑帖文</h4><div class="field"><textarea style="min-height:200px">${esc(postFor(params, state).text)}</textarea></div><div class="pad"><button class="btn primary" data-hs="submit" data-then='{"toast":"已保存修改"}'>保存</button></div>` }),
    },
    render: ({ state, params }) => {
      const box = (html) => `<div class="${Y}state">${html}</div>`;
      if (state === 'loading') return H.xSk('detail');
      if (state === 'error') return box(`${H.xError({ title: '动态加载失败', sub: '网络开小差了，请稍后重试', fill: true })}<button class="hsx-ghost wide" data-back>返回上一页</button>`);
      if (state === 'gone') return box(H.xEmpty({ title: '链接已失效', glyph: 'link', cta: '返回', fill: true }));
      if (state === 'missing-param') return box(H.xEmpty({ title: '没有找到这条帖文', glyph: 'link', cta: '返回上一页', fill: true }));
      if (state === 'closed') return box(H.xEmpty({ title: '社区暂未开放', cta: '返回上一页', fill: true }));
      if (state === 'unavailable') return box(H.xEmpty({ title: '这条帖文暂不可用', cta: '返回上一页', fill: true }));
      const p = postFor(params, state); const own = state === 'owner';
      const more = own
        ? { asheet: { items: [{ t: '编辑', sheet: 'edit', full: '' }, { t: '删除', destructive: true, dialog: { title: '删除这条帖文？', msg: '删除后其他人将看不到它，评论也会一起移除。', ok: '删除', danger: true, then: { state: 'unavailable' } } }] } }
        : { asheet: { items: [{ t: '举报', destructive: true, sheet: 'report' }] } };
      const pop = { asheet: { items: (own || p.noFollow ? [] : [{ t: '关注', toast: '已关注' }]).concat([{ t: '访问个人主页', push: 'friend-profile', params: { name: p.who } }]) } };
      const cmts = state === 'comments-loading' ? H.xSk('list', 3)
        : state === 'comments-empty' ? H.xEmpty({ title: '还没有评论', lg: false })
          : state === 'comments-error' ? H.xError({ title: '评论加载失败', lg: false })
            : COMMENTS.map((c) => comment(c, false)).join('');
      const busy = state === 'submitting';
      const handle = !!p.play;
      return `<div class="${Y}wp"><div class="${Y}head"><img class="${Y}av" src="${p.avatar}" alt=""${a(pop)} role="button" aria-label="打开用户主页"><div class="${Y}mid">${handle ? `<div class="${Y}name handle">@${esc(p.who)}</div>` : `<div class="${Y}name">${esc(p.who)}</div>`}<div class="${Y}time">${esc(p.when)}</div></div>${own || handle || p.noFollow ? '' : `<button class="${Y}gz" data-hs="sqFollow" aria-label="关注：${esc(p.who)}">关注</button>`}<button class="${Y}more"${a(more)} aria-label="更多操作">${I('ellipsis', 20)}</button></div>
        <div class="${Y}body">${p.text ? `<div class="${Y}text">${esc(p.text)}</div>` : ''}
          ${p.play ? `<div class="${Y}play"${a({ push: 'topic-detail', params: { id: p.play.id } })} role="button" aria-label="${esc(p.play.title)}，看详情"><img src="${p.play.cover}" alt=""><div class="sc"></div>${p.play.remix ? '<div class="bg">可直接开局的模板</div>' : ''}<div class="bd"><div class="t">${esc(p.play.title)}</div><div class="s">${esc(p.play.sub)}</div><div class="bs"><button class="gh"${a({ push: 'template-detail', params: { id: p.play.id } })}>看看模板</button><button class="so"${a({ push: 'roam-start', params: { id: p.play.id } })}>试玩</button></div></div></div>` : ''}
          ${p.pics.length ? `<div class="${Y}media">${p.pics.map((src, i) => `<img src="${src}" alt="查看大图" data-hs="sqView" data-i="${i}" data-pics='${esc(JSON.stringify(p.pics))}'>`).join('')}</div>` : ''}
          <div class="${Y}acts"><button class="${Y}act like" data-hs="sqLike" data-n="${p.likes}" aria-label="点赞，当前 ${p.likes}">${I('heart-o', 20)}<span>${p.likes || ''}</span></button><button class="${Y}act" data-hs="sqFocus" aria-label="评论，当前 ${p.comments}">${I('bubble-o', 20)}<span data-hs-ccount>${p.comments || ''}</span></button><button class="${Y}act fav" data-hs="sqFav" aria-label="收藏帖文">${I('star-o', 20)}</button><button class="${Y}act sh" data-sheet="share" aria-label="转发帖文">${fwd}</button></div></div></div>
        <div class="${Y}list" data-hs-clist>${cmts}</div>
        <div class="${Y}kong"></div>
        <div class="${Y}npl"><img src="${me.avatar}" alt=""><div class="${Y}in${busy ? ' sending' : ' idle'}"><input data-hs-cin placeholder="${busy ? '正在发送…' : '留下你的评论'}"${busy ? ' disabled' : ''} enterkeyhint="send" aria-label="评论内容，输入后按键盘发送键提交">${busy ? '<span class="sending" role="status" aria-label="正在发送评论">发送中</span>' : ''}</div></div>`;
    },
    bind: (root, ctx) => {
      const input = root.querySelector('[data-hs-cin]'); if (!input) return;
      const wrap = input.parentElement;
      input.addEventListener('input', () => wrap.classList.toggle('idle', !input.value.trim()));
      input.addEventListener('keydown', (e) => { if (e.key === 'Enter') H.acts.sqSend(); });
      if (ctx.state === 'submitting') setTimeout(() => { if (!root.isConnected) return; P.nav.setState('normal'); P.toast('评论成功'); }, 1500);
    },
  });
  const top = () => document.querySelector('.stack > .screen:last-child');
  Object.assign(H.acts, {
    sqFollow: (el) => { el.classList.add('on'); el.textContent = '已关注'; P.toast('关注成功'); },
    sqLike: (el) => { const on = el.classList.toggle('on'); const n = +el.dataset.n + (on ? 1 : 0); el.innerHTML = `${I(on ? 'heart' : 'heart-o', 20)}<span>${n || ''}</span>`; el.classList.remove('burst'); void el.offsetWidth; if (on) el.classList.add('burst'); },
    sqFav: (el) => { const on = el.classList.toggle('on'); el.innerHTML = I(on ? 'star' : 'star-o', 20); el.setAttribute('aria-label', on ? '取消收藏' : '收藏帖文'); el.classList.remove('burst'); void el.offsetWidth; if (on) el.classList.add('burst'); P.toast(on ? '已收藏' : '已取消收藏'); },
    sqCLike: (el) => { const on = el.classList.toggle('on'); const n = +el.dataset.n + (on ? 1 : 0); el.innerHTML = `${I(on ? 'heart' : 'heart-o', 16)}<span>${n || ''}</span>`; },
    sqFollowC: (el) => { el.remove(); P.toast('关注成功'); },
    sqFocus: () => { const i = top().querySelector('[data-hs-cin]'); if (i && !i.disabled) i.focus(); },
    sqReply: (el) => { H.replyTo = el.dataset.who; P.openSheet('reply'); setTimeout(() => { const i = document.querySelector('[data-hs-reply]'); if (i) i.focus(); }, 380); },
    sqView: (el) => { H.viewPics = JSON.parse(el.dataset.pics); H.viewIdx = +el.dataset.i; P.openSheet('viewer', true); },
    sqReason: (el) => { el.parentElement.querySelectorAll('.' + K + 'rsn').forEach((c) => c.classList.toggle('on', c === el)); },
    sqReport: (el) => { if (!document.querySelector('#sheet .' + K + 'rsn.on')) { P.toast('请选择举报原因'); return; } el.classList.add('busy'); el.textContent = ''; setTimeout(() => { P.closeOverlays(); P.toast('举报已提交'); }, 900); },
    sqDel: (el) => { H.delEl = el.closest('.' + Y + 'dl'); P.openDialog({ title: '删除这条评论？', msg: '删除后无法恢复。', ok: '删除', danger: true, then: { hs: 'sqDelGo' } }); },
    sqDelGo: () => { P.closeOverlays(); const c = H.delEl; if (c) c.innerHTML = `<div class="${Y}desc" style="margin:0">该评论已删除</div>`; P.toast('删除成功'); },
    sqSend: () => {
      const root = top(); const input = root.querySelector('[data-hs-cin]'); const v = input && input.value.trim();
      if (!v) return;
      const wrap = input.parentElement; input.disabled = true; input.value = ''; input.placeholder = '正在发送…'; wrap.insertAdjacentHTML('beforeend', '<span class="sending" role="status" aria-label="正在发送评论">发送中</span>');
      setTimeout(() => {
        const list = root.querySelector('[data-hs-clist]'); if (!list) return;
        if (!list.querySelector('.' + Y + 'dl')) list.innerHTML = '';
        list.insertAdjacentHTML('afterbegin', comment({ id: 'n' + Date.now(), who: me.name, avatar: me.avatar, when: '刚刚', text: v, likes: 0 }, true, 'hsx-fly'));
        const cc = root.querySelector('[data-hs-ccount]'); if (cc) cc.textContent = (+cc.textContent || 0) + 1;
        const s = wrap.querySelector('.sending'); if (s) s.remove(); wrap.classList.add('idle'); input.disabled = false; input.placeholder = '留下你的评论'; P.toast('评论成功');
      }, 800);
    },
  });

  /* ======================= my-likes (pages/mylike/mylike) ======================= */
  // 12-17 按小程序还原: 大标题 → cy-tabs fill wide(帖文/主题/据点) → 「推荐说明」→ 列表(cy-post-card / favorite-card)。refs A45 / A48。
  const Z = 'mlx-';
  const mlCss = `
.${Z}tabs{display:flex;margin:0 16px 12px;height:44px;border-bottom:1px solid rgba(255,255,255,.08)}
.${Z}tabs button{flex:1;position:relative;background:none;border:0;color:#A8A8A8;font:600 14px var(--sys);cursor:pointer}
.${Z}tabs button.on{color:#F8F8F8}
.${Z}tabs button.on::after{content:"";position:absolute;left:0;right:0;bottom:-1px;height:2px;border-radius:1px;background:#F8F8F8}
.${Z}note{display:block;margin:0 16px 12px;color:#A8A8A8;font:12px var(--sys);background:none;border:0;padding:0;cursor:pointer;min-height:20px}
.${Z}list{position:relative;padding:0 16px;display:flex;flex-direction:column;gap:12px;min-height:560px}
.${Z}list>.hsx-empty.fill{min-height:520px}
.${Z}rf{position:absolute;left:50%;top:-6px;transform:translateX(-50%);z-index:2}
.${Z}end{padding:12px 0;text-align:center;color:#A8A8A8;font-size:12px}
.${Z}card{position:relative;width:100%;aspect-ratio:16/9;overflow:hidden;border-radius:22px;background:#1C1C1E;transition:opacity .3s,transform .3s}
.${Z}card.gone{opacity:0;transform:scale(.96)}
.${Z}card>img{display:block;width:100%;height:100%;object-fit:cover;cursor:pointer}
.${Z}card .sc{position:absolute;inset:0;pointer-events:none;background:linear-gradient(180deg,rgba(0,0,0,0),rgba(0,0,0,.55) 55%,rgba(0,0,0,.92))}
.${Z}card .bd{position:absolute;left:12px;right:104px;bottom:8px;height:44px;display:flex;flex-direction:column;justify-content:center;pointer-events:none;min-width:0}
.${Z}card .bd b{font:700 16px/1.25 var(--sys);color:#fff;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${Z}card .bd span{margin-top:4px;font-size:12px;color:rgba(255,255,255,.82);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.${Z}card .ac{position:absolute;right:8px;bottom:8px;display:flex;gap:8px}
.${Z}card .ac button{width:44px;height:44px;padding:0;background:none;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer}
.${Z}card .ac i{width:32px;height:32px;border-radius:50%;background:rgba(28,28,30,.82);display:flex;align-items:center;justify-content:center;color:#F8F8F8}
.${Z}card .ac img{width:16px;height:16px;filter:invert(1)}
.${Z}post{position:relative;padding:12px 0 4px 48px;border-bottom:1px solid rgba(255,255,255,.08);cursor:pointer;transition:opacity .3s}
.${Z}post.gone{opacity:0}
.${Z}post .av{position:absolute;left:0;top:12px;width:36px;height:36px;border-radius:50%;border:1.5px solid rgba(255,255,255,.16);box-sizing:border-box;object-fit:cover}
.${Z}post .hd{display:flex;align-items:center;min-height:20px}
.${Z}post .hd b{flex:1;min-width:0;font:600 15px var(--sys);color:#F8F8F8}
.${Z}post .mo{flex:none;min-width:44px;min-height:44px;margin:-12px -12px -12px 0;display:flex;align-items:center;justify-content:center;background:none;border:0;color:#C7C7C7;cursor:pointer}
.${Z}post .tx{margin-top:4px;font:15px/1.4 var(--sys);color:#F8F8F8}
.${Z}post .one{margin-top:8px;width:100%;border-radius:8px;display:block}
.${Z}post .acts{display:flex;align-items:center;justify-content:space-between}
.${Z}post .acts>div{display:flex}
.${Z}post .acts button{min-width:44px;min-height:44px;margin-right:16px;padding:0;background:none;border:0;color:#C7C7C7;display:flex;align-items:center;gap:6px;font:13px var(--sys);cursor:pointer}
.${Z}post .acts .sh{margin-right:-12px;justify-content:center}
.${Z}post .acts .sh img{width:20px;height:20px;filter:invert(1);opacity:.8}`;
  const mlSt = document.createElement('style'); mlSt.id = Z + 'style'; mlSt.textContent = mlCss; document.head.appendChild(mlSt);
  // A45 实拍:一条只有作者、无正文无图的收藏帖;A48 实拍:主题「外滩光影寻踪」
  const FAV_POSTS = [{ id: 'p0', who: '城瘾玩家', text: '', img: '', likes: 0, comments: 0 }];
  const FAV_TOPICS = [{ id: 't1', name: '外滩光影寻踪', type: '', img: COVER }];
  const FAV_NODES = [{ id: 'm1', name: '河畔咖啡', type: '静安区南苏州路 1247 号', img: 'assets/home-search/mer1.jpg' }];
  const favCard = (f, kind) => `<div class="${Z}card" data-fid="${f.id}"><img src="${f.img}" alt=""${a({ push: kind === 'node' ? 'poi-detail' : 'topic-detail', params: { id: f.id } })} role="button" aria-label="打开${esc(f.name)}"><div class="sc"></div><div class="bd"><b>${esc(f.name)}</b>${f.type ? `<span>${esc(f.type)}</span>` : ''}</div><div class="ac"><button data-sheet="share" aria-label="分享${kind === 'node' ? '据点' : '主题'}"><i><img src="assets/xcx/icon_up.png" alt=""></i></button><button data-hs="unfav" data-kind="${kind}" aria-label="取消收藏"><i>${I('heart-o', 16)}</i></button></div></div>`;
  const postCard = (p) => `<div class="${Z}post" data-fid="${p.id}"${a({ push: 'square', params: { id: p.id } })} role="button" aria-label="查看收藏的动态"><img class="av" src="${AV}" alt=""><div class="hd"><b>${esc(p.who || '城瘾玩家')}</b><button class="mo"${a({ asheet: { title: '帖文操作', items: [{ t: '取消收藏', hs: 'unfavPost', fid: p.id }] } })} aria-label="更多操作">${I('ellipsis', 20)}</button></div>${p.text ? `<div class="tx">${esc(p.text)}</div>` : ''}${p.img ? `<img class="one" src="${p.img}" alt="">` : ''}<div class="acts"><div><button data-hs="sqCLike" data-n="${p.likes}" aria-label="点赞，当前 ${p.likes}">${I('heart-o', 20)}<span>${p.likes || ''}</span></button><button${a({ push: 'square', params: { id: p.id } })} aria-label="查看评论，当前 ${p.comments}">${I('bubble-o', 20)}<span>${p.comments || ''}</span></button></div><button class="sh" data-sheet="share" aria-label="分享">${fwd}</button></div></div>`;
  const favPane = (state, kind) => {
    const noun = { post: '帖文', topic: '主题', node: '据点' }[kind];
    if (state === 'signed-out') return H.xEmpty({ title: '登录后查看收藏', glyph: 'lock', cta: '登录', on: { push: 'login' }, fill: true });
    if (state === 'error') return H.xError({ title: '收藏加载失败', sub: '网络开小差了，请稍后重试', art: true, fill: true });
    if (state === 'loading') return H.xSk(kind === 'post' ? 'post-card' : 'card', 3).replace('class="hsx-sk"', 'class="hsx-sk" style="padding:0"');
    if (state === 'empty') return H.xEmpty({ title: `暂无收藏的${noun}`, fill: true });
    const items = kind === 'post' ? FAV_POSTS.map(postCard) : (kind === 'topic' ? FAV_TOPICS : FAV_NODES).map((f) => favCard(f, kind));
    return `${state === 'refreshing' ? `<span class="${Z}rf hsx-spin" role="status" aria-label="正在刷新"></span>` : ''}${state === 'partial' ? H.xInline('刷新没有成功，显示的是上次的收藏', '重试') : ''}<div data-hs-favlist="${kind}" style="display:flex;flex-direction:column;gap:12px">${items.join('')}</div>${kind === 'post' || state === 'refreshing' ? '' : `<div class="${Z}end" data-hs-favend="${kind}">已加载全部${noun}</div>`}`;
  };
  P.page({
    id: 'my-likes', title: '我的收藏', area: '首页', route: '/pages/mylike/mylike',
    states: ['normal', 'loading', 'refreshing', 'partial', 'empty', 'error', 'signed-out'],
    refs: { normal: 'A45-mylike-topic', refreshing: 'A48-mylike-refreshing' },
    nav: { title: '' },
    render: ({ state, params }) => {
      const sel = params.tab != null ? +params.tab : state === 'refreshing' ? 1 : 0;
      const hasTopics = state === 'normal' || state === 'refreshing' || state === 'partial';
      return `<div class="lt">我的收藏</div><div class="${Z}tabs" role="tablist" data-mlx-tabs>${['帖文', '主题', '据点'].map((t, i) => `<button role="tab" class="${i === sel ? 'on' : ''}" data-i="${i}">${t}</button>`).join('')}</div>
        ${hasTopics ? `<button class="${Z}note" data-dialog='{"title":"收藏与推荐","msg":"推荐会参考你的浏览、点赞等行为。取消收藏只会把内容从这里移除，不会撤回已经记录的推荐兴趣。目前还不能设置推荐偏好，也不能把某个内容排除出推荐。","ok":"知道了","cancel":false,"then":{"toast":""}}' aria-label="查看推荐说明">推荐说明</button>` : ''}
        ${['post', 'topic', 'node'].map((k, i) => `<div class="${Z}list" data-mlx-pane="${i}"${i === sel ? '' : ' hidden'}>${favPane(state, k)}</div>`).join('')}`;
    },
    bind: (root, ctx) => {
      root.querySelector('[data-mlx-tabs]').addEventListener('click', (e) => {
        const b = e.target.closest('button'); if (!b) return;
        root.querySelectorAll('[data-mlx-tabs] button').forEach((x) => x.classList.toggle('on', x === b));
        root.querySelectorAll('[data-mlx-pane]').forEach((p) => { p.hidden = p.dataset.mlxPane !== b.dataset.i; });
      });
      if (ctx.state === 'refreshing') setTimeout(() => { const s = root.querySelector('.' + Z + 'rf'); if (s) s.remove(); }, 1600);
    },
  });
  const removeCard = (card, kind) => {
    if (!card) return;
    const list = card.parentElement; card.classList.add('gone');
    setTimeout(() => {
      card.remove();
      if (list && !list.children.length) { const noun = { post: '帖文', topic: '主题', node: '据点' }[kind]; const end = list.parentElement.querySelector(`[data-hs-favend="${kind}"]`); if (end) end.remove(); list.outerHTML = H.xEmpty({ title: `暂无收藏的${noun}`, fill: true }); }
    }, 320);
  };
  // mylike.js:主题「提示 / 确定要取消点赞吗？」→ 取消点赞成功;据点「确定要取消收藏吗？」→ 已取消收藏
  let pendingUnfav = null;
  H.acts.unfav = (el) => {
    pendingUnfav = { card: el.closest('.' + Z + 'card'), kind: el.dataset.kind };
    P.openDialog({ title: '提示', msg: el.dataset.kind === 'topic' ? '确定要取消点赞吗？' : '确定要取消收藏吗？', ok: '确定', then: { hs: 'unfavGo' } });
  };
  H.acts.unfavGo = () => {
    P.closeOverlays(); const pu = pendingUnfav; pendingUnfav = null; if (!pu) return;
    removeCard(pu.card, pu.kind);
    setTimeout(() => P.toast(pu.kind === 'topic' ? '取消点赞成功' : '已取消收藏'), 20);
  };
  H.acts.unfavPost = (el) => { P.closeOverlays(); removeCard(top().querySelector(`.${Z}post[data-fid="${el.dataset.fid}"]`), 'post'); P.toast('已取消收藏'); };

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
