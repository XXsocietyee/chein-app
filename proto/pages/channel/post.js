/* Lane proto-channel · post-detail (/pages/square/detail/index) and post-compose (cy/post-compose, the 新建帖文
   panel opened from 发布 / 俱乐部). Publishing inserts the post at the top of the 俱乐部 → 帖文 feed. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan;
  const img = (n) => 'assets/' + n;

  /* ---------------- post store ---------------- */
  const HUB = { id: 'hub1', who: '城瘾Hub', author: 'hub', where: '城瘾广场', when: '405天前', text: '发现小程序的“路线智能规划”太懂上海了！输入外滩、豫园两个目的地，自动生成“老城厢逛吃 + 外滩夜景”一日游路线，还标了豫园里必吃的南翔小笼窗口，懒人直接抄作业～', img: img('channel/route_free_cover.jpg'), likes: 0, comments: 2 };
  const LONG = '周六跟着「苏州河胶片计划」走了一整天，记录一下。\n\n第一站四行仓库：西墙的弹孔在下午三点的斜光里特别清楚，建议用 400 度的胶卷，光圈 f/8，站在河对岸的光复路往回拍，能把整面墙和河面一起收进来。\n\n第二站：沿着河往西走到 M50，这段路有很多老厂房和涂鸦，路线里标的那家咖啡馆真的不错，二楼窗边可以看到河。\n\n第三站在长寿路桥，日落时分桥下的倒影绝了。我在这里拍完了第一卷。\n\n第四站是这次的终点，天已经黑了，河边的灯一盏盏亮起来，整条苏州河都变得很温柔。最后在终点打卡拿到了限定印章，下次想试试夜间版本！';
  CH.posts = {};
  CH.postData = (id) => {
    if (!CH.posts[id]) {
      const base = id === 'hub1' ? HUB : P.data.posts.find((p) => p.id === id) || HUB;
      const mine = base.mine || base.who === P.data.me.name;
      CH.posts[id] = {
        post: base, mine, author: base.author || (mine ? 'me' : base.who === '阿柚' ? 'you' : 'lin'),
        pics: base.pics || (base.img ? [base.img].concat(id === 'p2' ? [img('city-camera.jpg'), img('fe-night.jpg')] : []) : []),
        liked: false, faved: false, following: false, likes: base.likes || 0,
        comments: base.fresh ? [] : [
          { id: id + 'c1', who: 'lin', text: '今天沿着街区找到了一处新的城市细节。', time: '08-05 10:00', likes: 3, liked: false, follow: false },
          { id: id + 'c2', who: 'you', text: '收藏了，周末就去抄作业 🥟', time: '08-06 21:13', likes: 12, liked: true, follow: true, subs: [{ who: 'hub', text: '记得避开周末中午排队高峰～' }] },
          { id: id + 'c3', who: 'me', text: '小笼窗口在九曲桥边上，排队 20 分钟左右。', time: '昨天 18:20', likes: 1, liked: false },
          { id: id + 'c4', deleted: true },
        ],
      };
    }
    return CH.posts[id];
  };

  const cmtHtml = (pid, m, anim) => {
    if (m.deleted) return `<div class="channel-cmt del${anim ? ' channel-insert' : ''}" data-cid="${m.id}"><div class="bd"><p>该评论已删除</p></div></div>`;
    const p = CH.person(m.who);
    const av = m.who === 'me' ? P.data.me.avatar : p.avatar;
    return `<div class="channel-cmt${anim ? ' channel-insert' : ''}" data-cid="${m.id}"><div class="av">${av ? `<img src="${av}" alt="${esc(p.name)}" ${m.who === 'me' ? '' : CH.act('profile', m.who)}>` : `<span class="lav" style="background:${p.color}" ${CH.act('profile', m.who)} role="img" aria-label="${esc(p.name)}">${esc(p.letter)}</span>`}${m.who !== 'me' && !m.follow ? `<button ${CH.act('cmtFollow', { pid, id: m.id })} aria-label="关注：${esc(p.name)}">${I('plus', 10)}</button>` : ''}</div><div class="bd"><div class="hd"><b>${esc(m.who === 'me' ? P.data.me.name : p.name)}</b><span>${esc(m.time)}</span></div><p>${esc(m.text)}</p>${(m.subs || []).map((s) => `<div class="sub"><b>${esc(s.who === 'me' ? P.data.me.name : CH.person(s.who).name)}</b>：${esc(s.text)}</div>`).join('')}<div class="ln" style="margin-top:6px"><button class="${m.liked ? 'on' : ''}" ${CH.act('cmtLike', { pid, id: m.id })} aria-label="点赞评论，当前 ${m.likes}">${I(m.liked ? 'heart' : 'heart-o', 17)}<span>${m.likes || ''}</span></button><button ${CH.act('cmtReply', { pid, id: m.id })} aria-label="回复评论">${I('comment', 17)}</button>${m.who === 'me' ? `<button ${CH.act('cmtDel', { pid, id: m.id })} aria-label="删除评论">删除</button>` : `<button ${CH.act('reportOpen', m.id)} aria-label="举报评论">举报</button>`}</div></div></div>`;
  };

  /* ---------------- post-detail ---------------- */
  P.page({
    id: 'post-detail', title: '帖文', area: '频道与消息', route: '/pages/square/detail/index',
    states: ['normal', 'no-media', 'long-value', 'loading', 'error', 'gone', 'missing', 'closed', 'empty', 'comments-empty', 'comments-error', 'signed-out'],
    refs: { normal: 'A10-square-detail-normal', 'long-value': 'A11-square-detail-longtext', 'no-media': 'A12-square-detail-nomedia', loading: 'A13-square-detail-skeleton' },
    nav: { title: '' },
    sheets: {
      reply: () => { const a = CH.replyTo || {}; const d = a.pid && CH.postData(a.pid); const m = d && d.comments.find((x) => x.id === a.id); return `<h4>回复评论</h4>${m ? `<div class="pad small muted" style="margin-bottom:10px">回复 ${esc(CH.person(m.who).name)}：${esc(m.text)}</div>` : ''}<div class="pad row"><img class="avatar" src="${P.data.me.avatar}" width="34" height="34" alt=""><div class="searchf" style="flex:1;margin:0;height:40px;border-radius:20px"><input data-reply-in placeholder="回复评论" aria-label="回复内容"></div><button class="btn primary small" ${CH.act('replySend')}>完成</button></div>`; },
    },
    render: (ctx) => {
      const { state, params } = ctx;
      if (state === 'loading') return ui.skeleton('detail').replace('height:260px;border-radius:0', 'height:60px;border-radius:30px;margin:0 16px;width:70%');
      if (state === 'error') return `${ui.error({ title: '动态加载失败' })}<div class="pad"><button class="btn secondary" data-back>返回上一页</button></div>`;
      if (state === 'gone') return ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', on: { back: '' } } });
      if (state === 'missing') return ui.empty({ icon: 'warn', title: '没有找到这条帖文', action: { label: '返回上一页', on: { back: '' } } });
      if (state === 'closed') return ui.empty({ icon: 'lock', title: '社区暂未开放', action: { label: '返回上一页', on: { back: '' } } });
      if (state === 'empty') return ui.empty({ icon: 'tray', title: '这条帖文暂不可用', action: { label: '返回上一页', on: { back: '' } } });
      const pid = params.id || 'hub1';
      const d = CH.postData(pid);
      const p = d.post;
      const text = state === 'long-value' ? LONG : p.text;
      const pics = state === 'no-media' ? [] : state === 'long-value' ? [img('shanghai-slice.jpg'), img('city-camera.jpg'), img('fe-night.jpg')] : d.pics;
      const so = state === 'signed-out';
      const author = d.author;
      const avatar = author === 'me' ? P.data.me.avatar : CH.person(author).avatar || P.data.me.avatar;
      const follow = !d.mine ? `<button class="channel-follow${d.following ? ' on' : ''}" ${so ? 'data-push="login"' : CH.act('follow', pid)} aria-label="关注：${esc(p.who)}">${d.following ? '已关注' : '关注'}</button>` : '';
      let cmts;
      if (state === 'comments-empty') cmts = ui.empty({ icon: 'comment', title: '还没有评论', detail: '来说点什么吧' });
      else if (state === 'comments-error') cmts = ui.error({ title: '评论加载失败' });
      else cmts = d.comments.map((m) => cmtHtml(pid, m)).join('') + '<div class="tiny faint" style="text-align:center;padding:16px 0 8px">— 没有更多评论了 —</div>';
      const bar = so
        ? `<div class="channel-cbar"><button class="btn secondary" data-push="login">登录后参与评论</button></div>`
        : `<div class="channel-cbar"><img src="${P.data.me.avatar}" alt=""><div class="in"><input data-cmt-in placeholder="留下你的评论" enterkeyhint="send" aria-label="评论内容，输入后按发送提交"><button class="sendp" ${CH.act('cmtSend', pid)}>发送</button></div></div>`;
      return `<div class="channel-ph"><img src="${avatar}" alt="${esc(p.who)}" ${CH.act('avatarPop', pid)} role="button"><div class="mid"><b>${esc(p.who)}</b><span>${esc(p.when)}</span></div>${follow}<button class="channel-more" ${CH.act('postMore', { pid, so })} aria-label="更多操作">${I('ellipsis', 22)}</button></div>
        <div class="channel-pbody"><div class="channel-ptext">${esc(text)}</div>${pics.length ? `<div class="channel-media">${pics.map((s, i) => `<img src="${s}" alt="查看大图" ${CH.act('postImg', { pid, i, s: state })} role="button">`).join('')}</div>` : ''}
        <div class="channel-acts"><button class="channel-act like${d.liked ? ' on' : ''}" ${so ? 'data-push="login"' : CH.act('postLike', pid)} aria-label="点赞，当前 ${d.likes}">${I(d.liked ? 'heart' : 'heart-o', 22)}<span>${d.likes || ''}</span></button><button class="channel-act" ${CH.act('focusCmt')} aria-label="评论，当前 ${d.comments.filter((c) => !c.deleted).length}">${I('comment', 22)}<span data-ccount>${d.comments.filter((c) => !c.deleted).length || ''}</span></button><button class="channel-act fav${d.faved ? ' on' : ''}" ${so ? 'data-push="login"' : CH.act('postFav', pid)} aria-label="${d.faved ? '取消收藏' : '收藏帖文'}">${I(d.faved ? 'star' : 'star-o', 22)}</button><button class="channel-act" data-sheet="share" aria-label="转发帖文">${I('share', 22)}</button></div></div>
        <div class="channel-cmts" data-cmts>${cmts}</div>${bar}`;
    },
    bind: (root) => {
      const inp = root.querySelector('[data-cmt-in]');
      if (!inp) return;
      inp.addEventListener('input', () => inp.parentNode.classList.toggle('has', !!inp.value.trim()));
      inp.addEventListener('keydown', (e) => { if (e.key === 'Enter' && !e.isComposing) { e.preventDefault(); const b = root.querySelector('.sendp'); if (b) b.click(); } });
    },
  });

  CH.acts.follow = (pid, el) => { const d = CH.postData(pid); d.following = !d.following; el.classList.toggle('on', d.following); el.textContent = d.following ? '已关注' : '关注'; P.toast(d.following ? '已关注' : '已取消关注'); };
  CH.acts.avatarPop = (pid) => { const d = CH.postData(pid); const items = []; if (!d.mine && !d.following) items.push({ t: '关注', chanact: 'followFromPop', chanarg: pid }); items.push({ t: '访问个人主页', chanact: d.mine ? 'gotoMe' : 'profile', chanarg: d.author }); if (!d.mine) items.push({ t: '发私信', push: 'im-chat', params: { peer: d.author } }); P.openActionSheet({ title: d.post.who, items }); };
  CH.acts.gotoMe = () => P.nav.switchTab('me');
  CH.acts.followFromPop = (pid) => { const b = CH.top().querySelector('.channel-follow'); if (b) CH.acts.follow(pid, b); };
  CH.acts.postMore = (a) => {
    if (a.so) return P.nav.push('login');
    const d = CH.postData(a.pid);
    const items = d.mine
      ? [{ t: '编辑', push: 'post-compose', params: { edit: a.pid } }, { t: '分享', sheet: 'share' }, { t: '删除', destructive: true, dialog: { title: '删除这条帖文？', msg: '删除后无法恢复，评论和点赞也会一起清除。', ok: '删除', danger: true, then: { chanact: 'postDel', chanarg: a.pid } } }]
      : [{ t: '分享', sheet: 'share' }, { t: '复制链接', toast: '链接已复制' }, { t: '不感兴趣', toast: '将减少此类内容推荐' }, { t: '举报', destructive: true, chanact: 'reportOpen', chanarg: a.pid }];
    P.openActionSheet({ items });
  };
  CH.acts.postDel = (pid) => { const i = P.data.posts.findIndex((p) => p.id === pid); if (i >= 0) P.data.posts.splice(i, 1); P.toast('动态已删除'); P.nav.setState('empty'); };
  CH.acts.postImg = (a) => { const top = CH.top(); CH.viewer([...top.querySelectorAll('.channel-media img')].map((x) => x.getAttribute('src')), a.i); };
  CH.acts.postLike = (pid, el) => {
    const d = CH.postData(pid); d.liked = !d.liked; d.likes += d.liked ? 1 : -1;
    el.classList.toggle('on', d.liked); el.innerHTML = `${I(d.liked ? 'heart' : 'heart-o', 22)}<span>${d.likes || ''}</span>`;
    el.classList.remove('burst'); void el.offsetWidth; if (d.liked) el.classList.add('burst');
  };
  CH.acts.postFav = (pid, el) => {
    const d = CH.postData(pid); d.faved = !d.faved;
    el.classList.toggle('on', d.faved); el.innerHTML = I(d.faved ? 'star' : 'star-o', 22);
    el.classList.remove('burst'); void el.offsetWidth; if (d.faved) el.classList.add('burst');
    P.toast(d.faved ? '已收藏，可在「我的收藏」查看' : '已取消收藏');
  };
  CH.acts.focusCmt = () => { const i = CH.top().querySelector('[data-cmt-in]'); if (i) i.focus(); else P.nav.push('login'); };
  CH.acts.cmtSend = (pid, el) => {
    const top = CH.top(); const inp = top.querySelector('[data-cmt-in]'); const v = inp.value.trim();
    if (!v) return;
    inp.disabled = true; inp.placeholder = '正在发送…'; el.classList.add('busy'); el.textContent = '发送中';
    setTimeout(() => {
      const d = CH.postData(pid);
      const m = { id: 'c' + Date.now(), who: 'me', text: v, time: '刚刚', likes: 0 };
      d.comments.unshift(m);
      const box = top.querySelector('[data-cmts]');
      const sb = box.querySelector('.state-box'); if (sb) sb.remove();
      box.insertAdjacentHTML('afterbegin', cmtHtml(pid, m, true));
      inp.value = ''; inp.disabled = false; inp.placeholder = '留下你的评论'; inp.parentNode.classList.remove('has'); el.classList.remove('busy'); el.textContent = '发送';
      const cc = top.querySelector('[data-ccount]'); if (cc) cc.textContent = d.comments.filter((c) => !c.deleted).length;
      CH.scrollToEl(top, box, 'start');
      P.toast('评论已发布');
    }, 700);
  };
  const findCmt = (a) => CH.postData(a.pid).comments.find((x) => x.id === a.id);
  const redrawCmt = (a, anim) => { const el = CH.top().querySelector(`[data-cid="${a.id}"]`); if (el) el.outerHTML = cmtHtml(a.pid, findCmt(a), anim); };
  CH.acts.cmtLike = (a) => { const m = findCmt(a); m.liked = !m.liked; m.likes += m.liked ? 1 : -1; redrawCmt(a); };
  CH.acts.cmtFollow = (a) => { const m = findCmt(a); m.follow = true; redrawCmt(a); P.toast('已关注 ' + CH.person(m.who).name); };
  CH.acts.cmtReply = (a) => { CH.replyTo = a; P.openSheet('reply'); setTimeout(() => { const i = document.querySelector('[data-reply-in]'); if (i) i.focus(); }, 350); };
  CH.acts.replySend = () => {
    const a = CH.replyTo; const i = document.querySelector('[data-reply-in]'); const v = i && i.value.trim();
    if (!v) { P.toast('请输入回复内容'); return; }
    const m = findCmt(a); m.subs = (m.subs || []).concat([{ who: 'me', text: v }]); redrawCmt(a, true); P.toast('回复已发送');
  };
  CH.acts.cmtDel = (a) => P.openDialog({ title: '删除这条评论？', ok: '删除', danger: true, then: { chanact: 'cmtDelGo', chanarg: a } });
  CH.acts.cmtDelGo = (a) => { const m = findCmt(a); Object.keys(m).forEach((k) => { if (k !== 'id') delete m[k]; }); m.deleted = true; redrawCmt(a, true); const d = CH.postData(a.pid); const cc = CH.top().querySelector('[data-ccount]'); if (cc) cc.textContent = d.comments.filter((c) => !c.deleted).length || ''; P.toast('评论已删除'); };

  /* ---------------- post-compose ---------------- */
  const VIS = ['公开', '仅关注的人', '仅俱乐部成员', '仅自己可见'];
  const PICS = ['fe-night.jpg', 'shanghai-slice.jpg', 'city-camera.jpg', 'flavor-tour.jpg', 'treasure-hunter.jpg', 'heat-escape.jpg', 'midlife-day.jpg', 'home-bg.jpg', 'club_apply_hero.jpg'];
  const TOPICS = ['#外滩夜行', '#城市漫步', '#胶片计划', '#街头寻味', '#圣诞颂歌', '#周末去哪儿'];
  const blank = () => ({ text: '', pics: [], place: '', activity: '', topic: '', club: '', vis: 0 });
  CH.compose = blank();
  CH.drafts = [{ id: 'd1', text: '外滩夜行第三站的线索，我觉得在老码头附近……', when: '昨天 22:14', pics: 1 }, { id: 'd2', text: '胶片计划第二站，光线刚刚好。', when: '12月6日', pics: 0 }];
  const chip = (icon, label, k) => `<span class="channel-chip" ${CH.act('cmpChip', k)} role="button">${I(icon, 15)}${esc(label)}<button class="cx" ${CH.act('cmpClear', k)} aria-label="清除${esc(label)}">${I('xmark', 10)}</button></span>`;
  const chipsHtml = (c) => (c.place ? chip('pin', c.place, 'place') : '') + (c.activity ? chip('flag', c.activity, 'activity') : '') + (c.topic ? chip('hash', c.topic.replace('#', ''), 'topic') : '') + (c.club ? chip('people', c.club, 'club') : '');
  const picsHtml = (c) => c.pics.map((s, i) => `<div class="channel-pic"><img src="${s}" alt="" ${CH.act('cmpView', i)}><button class="channel-x" ${CH.act('cmpPicDel', i)} aria-label="删除这张图片">${I('xmark', 11)}</button></div>`).join('');

  P.page({
    id: 'post-compose', title: '新建帖文', area: '频道与消息', route: null,
    states: ['normal', 'draft', 'edit', 'submitting', 'success', 'review', 'failed', 'signed-out'],
    nav: false,
    sheets: {
      drafts: () => `<h4>草稿箱</h4>${CH.drafts.length ? `<div class="channel-sheet-list">${CH.drafts.map((d) => `<div class="channel-srow" data-did="${d.id}"><div class="tx" ${CH.act('draftPick', d.id)} role="button"><b>${esc(d.text)}</b><span>${esc(d.when)}${d.pics ? ' · ' + d.pics + ' 张图片' : ''}</span></div><button class="glass-btn" data-keep ${CH.act('draftDel', d.id)} aria-label="删除草稿">${I('trash', 18)}</button></div>`).join('')}</div>` : ui.empty({ icon: 'draft', title: '还没有草稿' })}`,
      activity: () => `<h4>选择活动</h4><div class="channel-sheet-list">${P.data.activities.map((a) => `<div class="channel-srow" ${CH.act('cmpSet', { k: 'activity', v: a.title })} role="button"><img src="${a.img}" alt=""><div class="tx"><b>${esc(a.title)}</b><span>${esc(a.when)} · 你参加过</span></div></div>`).join('')}</div><div class="small faint" style="text-align:center;padding:10px">只显示你参加过或主办的活动</div>`,
      topic: () => `<h4>添加话题</h4><div class="chips" style="flex-wrap:wrap">${TOPICS.map((t) => `<button ${CH.act('cmpSet', { k: 'topic', v: t })}>${t}</button>`).join('')}</div><div class="field" style="margin-top:14px"><input data-topic-in placeholder="自定义话题，例如：城市夜跑" maxlength="12"></div><div class="pad"><button class="btn primary" ${CH.act('cmpTopicCustom')}>添加</button></div>`,
      club: () => `<h4>发到俱乐部</h4><div class="channel-sheet-list">${P.data.clubs.map((c) => `<div class="channel-srow" ${CH.act('cmpSet', { k: 'club', v: c.name })} role="button"><img src="${c.img}" alt=""><div class="tx"><b>${esc(c.name)}</b><span>${c.members} 位成员</span></div></div>`).join('')}</div>`,
    },
    render: ({ state, params }) => {
      if (state === 'signed-out') return `<div class="channel-cmp-bar"><button class="l" data-back>取消</button><b>新建帖文</b><span style="min-width:60px"></span></div>${ui.signedOut({ detail: '登录后分享你的城市故事' })}`;
      if (state === 'success' || state === 'review') {
        const rev = state === 'review';
        return `<div class="channel-cmp-bar"><span style="min-width:60px"></span><b>${rev ? '已提交' : '已发布'}</b><button class="l" style="text-align:right" data-tab="clubs">完成</button></div><div class="channel-done"><span class="ok"${rev ? ' style="background:rgba(255,159,10,.18);color:var(--orange)"' : ''}>${I(rev ? 'clock' : 'check', 40)}</span><b>${rev ? '内容审核中' : '帖文已发布'}</b><p>${rev ? '包含图片的帖文需要审核，通常 10 分钟内完成，通过后会出现在广场。' : '已出现在俱乐部 · 帖文的最上面'}</p><div class="gap8" style="width:100%;margin-top:16px"><button class="btn primary" ${CH.act('gotoFeed')}>去广场看看</button><button class="btn secondary" ${CH.act('cmpAgain')}>再发一条</button></div></div>`;
      }
      const editId = params.edit || (state === 'edit' ? 'p1' : null);
      const c = CH.compose;
      if (state === 'draft' && !c.text) Object.assign(c, { text: CH.drafts[0].text, pics: [img('fe-night.jpg')], place: '老码头' });
      const text = editId ? (P.data.posts.find((p) => p.id === editId) || { text: '' }).text : c.text;
      const busy = state === 'submitting';
      const can = !!(text.trim() || c.pics.length);
      return `<div class="channel-cmp-bar"><button class="l" ${CH.act('cmpCancel', !!editId)}>取消</button><b>${editId ? '编辑帖文' : '新建帖文'}</b><span style="min-width:60px;text-align:right">${editId ? '' : `<button class="glass-btn" data-sheet="drafts" aria-label="草稿箱">${I('draft', 20)}</button>`}</span></div>
        ${state === 'failed' ? `<div class="banner err" style="margin-top:12px">${I('warn', 16)}发布失败：网络开小差了 <button class="link" style="margin-left:auto" ${CH.act('cmpPublish', editId)}>重试</button></div>` : ''}
        <div class="channel-editor"><div class="channel-rail"><img src="${P.data.me.avatar}" alt=""><i></i></div><div class="channel-ecol"><b>${esc(P.data.me.name)}</b><textarea data-cmp-text maxlength="8000" placeholder="有什么新鲜好玩的分享吗？" aria-label="帖文内容">${esc(text)}</textarea>
        ${editId ? '<div class="tiny faint">编辑时只能修改正文，图片、地点和关联活动保持不变</div>' : `<div class="channel-pics" data-cmp-pics>${picsHtml(c)}</div><div class="channel-chips" data-cmp-chips>${chipsHtml(c)}</div>
        <div class="channel-tools"><button ${CH.act('cmpAddPic')} aria-label="添加图片">${I('image', 23)}</button><button ${CH.act('cmpPlace')} aria-label="添加地点">${I('pin', 23)}</button><button data-sheet="activity" aria-label="选择活动">${I('flag', 23)}</button><button data-sheet="topic" aria-label="添加话题">${I('hash', 23)}</button><button data-sheet="club" aria-label="发到俱乐部">${I('people', 23)}</button></div>`}</div></div>
        <div style="height:160px"></div>
        <div class="channel-cmp-foot"><img src="${P.data.me.avatar}" alt=""><span class="cnt" data-cmp-count>${text.length}/8000</span>${editId ? '' : `<button class="vis" ${CH.act('cmpVis')} aria-label="谁可以看">${I(c.vis === 3 ? 'lock' : 'globe', 14)}<span data-vis>${VIS[c.vis]}</span></button>`}<button class="channel-pub${can ? '' : ' off'}${busy ? ' busy' : ''}" data-pub ${CH.act('cmpPublish', editId)} aria-label="${editId ? '保存' : '发布'}">${busy ? '' : editId ? '保存' : '发布'}</button></div>`;
    },
    bind: (root, ctx) => {
      const ta = root.querySelector('[data-cmp-text]');
      if (!ta) return;
      const sync = () => {
        if (!ctx.params.edit && ctx.state !== 'edit') CH.compose.text = ta.value;
        root.querySelector('[data-cmp-count]').textContent = ta.value.length + '/8000';
        root.querySelector('[data-pub]').classList.toggle('off', !(ta.value.trim() || (!ctx.params.edit && CH.compose.pics.length)));
        ta.style.height = 'auto'; ta.style.height = Math.max(96, ta.scrollHeight) + 'px';
      };
      ta.addEventListener('input', sync);
      sync();
      if (ctx.state === 'normal') setTimeout(() => ta.focus({ preventScroll: true }), 450);
      if (ctx.state === 'submitting') setTimeout(() => { if (root.isConnected) CH.acts.cmpDone(ctx.params.edit); }, 1100);
    },
  });

  const cmpRefresh = () => {
    const top = CH.top(); const c = CH.compose;
    const pics = top.querySelector('[data-cmp-pics]'); if (pics) pics.innerHTML = picsHtml(c);
    const chips = top.querySelector('[data-cmp-chips]'); if (chips) chips.innerHTML = chipsHtml(c);
    const ta = top.querySelector('[data-cmp-text]'); const pub = top.querySelector('[data-pub]');
    if (pub && ta) pub.classList.toggle('off', !(ta.value.trim() || c.pics.length));
  };
  CH.acts.cmpAddPic = () => {
    const c = CH.compose;
    if (c.pics.length >= 9) return P.toast('最多 9 张图片');
    P.openActionSheet({ items: [{ t: '从相册选择', chanact: 'cmpPicGo' }, { t: '拍摄', chanact: 'cmpPicGo' }] });
  };
  CH.acts.cmpPicGo = () => { const c = CH.compose; c.pics.push(img(PICS[c.pics.length % PICS.length])); cmpRefresh(); const s = CH.top().querySelector('[data-cmp-pics]'); if (s) s.scrollLeft = s.scrollWidth; };
  CH.acts.cmpPicDel = (i) => { CH.compose.pics.splice(i, 1); cmpRefresh(); };
  CH.acts.cmpView = (i) => CH.viewer(CH.compose.pics, i);
  CH.acts.cmpPlace = () => P.openActionSheet({ title: '添加地点', items: ['老码头', '外滩源', '四行仓库', '豫园', '武康大楼'].map((v) => ({ t: v, chanact: 'cmpSet', chanarg: { k: 'place', v } })) });
  CH.acts.cmpSet = (a) => { CH.compose[a.k] = a.v; cmpRefresh(); };
  CH.acts.cmpClear = (k) => { CH.compose[k] = ''; cmpRefresh(); };
  CH.acts.cmpChip = (k) => ({ place: CH.acts.cmpPlace, activity: () => P.openSheet('activity'), topic: () => P.openSheet('topic'), club: () => P.openSheet('club') }[k] || (() => {}))();
  CH.acts.cmpTopicCustom = () => { const i = document.querySelector('[data-topic-in]'); const v = i && i.value.trim(); if (!v) return P.toast('请输入话题'); CH.compose.topic = '#' + v.replace(/^#/, ''); cmpRefresh(); };
  CH.acts.cmpVis = () => P.openActionSheet({ title: '谁可以看', items: VIS.map((t, i) => ({ t: (CH.compose.vis === i ? '✓ ' : '') + t, chanact: 'cmpVisSet', chanarg: i })) });
  CH.acts.cmpVisSet = (i) => { CH.compose.vis = i; const top = CH.top(); const b = top.querySelector('.channel-cmp-foot .vis'); if (b) b.innerHTML = `${I(i === 3 ? 'lock' : 'globe', 14)}<span data-vis>${VIS[i]}</span>`; P.toast('可见范围：' + VIS[i]); };
  CH.acts.cmpCancel = (edit) => {
    const c = CH.compose;
    if (edit || !(c.text.trim() || c.pics.length)) return P.nav.pop();
    P.openActionSheet({ title: '要保存为草稿吗？', items: [{ t: '保存草稿', chanact: 'cmpSaveDraft' }, { t: '不保存', destructive: true, chanact: 'cmpDiscard' }] });
  };
  CH.acts.cmpSaveDraft = () => { const c = CH.compose; CH.drafts.unshift({ id: 'd' + Date.now(), text: c.text || '（图片）', when: '刚刚', pics: c.pics.length }); CH.compose = blank(); P.toast('已存入草稿箱'); P.nav.pop(); };
  CH.acts.cmpDiscard = () => { CH.compose = blank(); P.nav.pop(); };
  CH.acts.draftPick = (id) => { const d = CH.drafts.find((x) => x.id === id); if (!d) return; CH.compose = Object.assign(blank(), { text: d.text, pics: d.pics ? [img('fe-night.jpg')] : [] }); P.nav.setState('normal'); P.toast('已恢复草稿'); };
  CH.acts.draftDel = (id, el) => { CH.drafts = CH.drafts.filter((x) => x.id !== id); const r = el.closest('.channel-srow'); if (r) { r.style.maxHeight = r.offsetHeight + 'px'; r.classList.add('channel-out'); setTimeout(() => r.remove(), 400); } P.toast('草稿已删除'); };
  CH.acts.cmpPublish = (edit, el) => {
    if (P.requireAccount && !P.data.account && !CH.__acctOk) return P.requireAccount('发布帖文', () => { CH.__acctOk = true; CH.acts.cmpPublish(edit, el); });
    const top = CH.top(); const ta = top.querySelector('[data-cmp-text]');
    const text = ta ? ta.value.trim() : '';
    if (!text && !CH.compose.pics.length) return P.toast('写点什么，或者加一张图片');
    if (text.length > 8000) return P.toast('正文最多 8000 字');
    const btn = top.querySelector('[data-pub]'); btn.classList.add('busy'); btn.textContent = '';
    const willFail = CH.curState() === 'failed' && !CH.retried;
    setTimeout(() => {
      if (willFail) { CH.retried = true; btn.classList.remove('busy'); btn.textContent = edit ? '保存' : '发布'; P.toast('发布失败，请重试'); return; }
      CH.retried = false;
      CH.acts.cmpDone(edit, text);
    }, 1000);
  };
  CH.acts.cmpDone = (edit, text) => {
    if (edit) {
      const p = P.data.posts.find((x) => x.id === edit);
      if (p && text) { p.text = text; if (CH.posts[edit]) CH.posts[edit].post = p; }
      P.toast('已保存修改');
      return P.nav.pop();
    }
    const c = CH.compose;
    const t = text || c.text || '今晚的外滩真美 🌙';
    const post = { id: 'np' + Date.now().toString(36), who: P.data.me.name, mine: true, fresh: true, where: c.club || (c.place ? c.place : '城瘾广场'), when: '刚刚', text: (c.topic ? c.topic + ' ' : '') + t, img: c.pics[0] || '', pics: c.pics.slice(), likes: 0, comments: 0 };
    P.data.posts.unshift(post);
    CH.justPosted = post.id;
    const review = c.vis === 0 && c.pics.length > 3;
    CH.compose = blank();
    P.nav.setState(review ? 'review' : 'success');
    if (!review) setTimeout(() => { if (CH.top() && CH.top().dataset.page === 'post-compose') CH.acts.gotoFeed(); }, 1200);
  };
  CH.acts.gotoFeed = () => { // posts live on their own page (post-feed), separate from the 俱乐部 root
    P.nav.switchTab('posts');
    P.toast('已发布到 帖文');
  };
  CH.acts.cmpAgain = () => { CH.compose = blank(); P.nav.setState('normal'); };
})(window.Proto);
