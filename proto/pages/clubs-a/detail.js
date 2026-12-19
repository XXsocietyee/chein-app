/* clubs-a: 俱乐部详情 (/pages/club/detail/index) + 成员管理 panel (club-members).
   Layout follows detail/index.wxml: cover hero → logo + name + share → meta (类型 · N 名成员 / 入会方式 + 退出) →
   tabs 帖文 · 活动 · 概览 (+ 管理 for owner/admin) → floating 加入 pill on 概览 for visitors. */
(function (P) {
  'use strict';
  const A = P.clubsA;
  const { ui, esc } = P;
  const I = P.icon;
  const at = ui.attrs;

  const MANAGE_STATES = ['manage-loading', 'manage-empty', 'manage-error', 'manage-offline'];
  A.manageStates = MANAGE_STATES;
  // ownerStage copy, verbatim from detail/index.js OWNER_STAGE_COPY. review / saleReview have no primary button.
  const OWNER_STAGE = {
    publish: { label: '发布主题', hint: '先发布一个俱乐部项目', primary: true, session: false },
    invite: { label: '邀请商家', hint: '选择一个项目，开始对接商家', primary: true, session: true },
    pending: { label: '查看邀请进度', hint: '邀请已发出，等待商家回应', primary: true, session: true },
    accepted: { label: '管理项目', hint: '商家已接受，进入项目主办视图', primary: true, session: true },
    execution: { label: '活动运营', hint: '已承接项目，可查看全部项目的场次运营', primary: true, session: true },
    coop: { label: '查看合作邀约', hint: '有 1 条合作邀约待确认', primary: true, session: true },
    review: { label: '主题审核中', hint: '', primary: false, session: false },
    // run 的主按钮已经是「开一场」,小程序里 ownerCanOpenSession 在这一档为 false,不再并排一颗同名按钮。
    run: { label: '开一场', hint: '', primary: true, session: false },
    recruit: { label: '去招商', hint: '外滩夜行档案', primary: true, session: true },
    price: { label: '确认终价', hint: '外滩夜行档案', primary: true, session: true },
    'sale-review': { label: '开售审核中', hint: '', primary: false, session: false },
    contract: { label: '发邀约', hint: '外白渡桥 还没有合作单，不能开售', primary: true, session: true },
    loading: { label: '读取管理进度…', hint: '正在确认项目与邀请状态', primary: false, session: false },
    error: { label: '重试管理进度', hint: '暂时无法确认当前阶段', primary: true, session: false },
    admin: { label: '带好眼下这一场', hint: '管理员：成员与现场执行', primary: false, session: false },
  };
  // Scoped admin presets follow the mini-program gates (scan / 团码 / 核销 / 活动 / 场次 / 角色).
  const ADMIN_PRESETS = {
    admin: { scan: 1, code: 1, checkin: 1, activities: 0, events: 1, roles: 0, director: 1, publish: 0, customers: 1, govern: 1 },
    'admin-scan': { scan: 1 },
    'admin-code': { code: 1, checkin: 1 },
    'admin-checkin': { code: 1, checkin: 1 },
    'admin-activities': { scan: 1, activities: 1, publish: 1, events: 1 },
    'admin-events': { events: 1 },
    'admin-roles': { roles: 1, members: 1 },
  };
  const OWNER_PERMS = { scan: 1, code: 1, checkin: 1, activities: 1, events: 1, roles: 1, director: 1, publish: 1, finance: 1, customers: 1, govern: 1, merchants: 1, members: 1 };
  function ctxOf(state, params) {
    const reviewStates = ['guest-review', 'pending', 'rejected'];
    const club = Object.assign({}, A.club(params && params.id ? params : (reviewStates.includes(state) ? { id: 'c2' } : params)));
    // manage-* stay the owner's 管理 tab conditions. admin-removed is a former admin, now a member.
    let role = 'member';
    let stage = null;
    let perms = {};
    let postAllowed = true;
    if (state === 'admin-removed') role = 'member';
    else if (state === 'owner' || MANAGE_STATES.includes(state) || (state && state.indexOf('owner-') === 0)) {
      role = 'owner';
      stage = state === 'owner' ? 'invite'
        : state === 'manage-loading' ? 'loading'
        : state === 'manage-error' ? 'error'
        : state === 'manage-empty' || state === 'owner-publish' ? 'publish'
        : state === 'manage-offline' ? 'invite'
        : state.slice('owner-'.length);
      perms = OWNER_PERMS;
    } else if (state === 'admin' || (state && state.indexOf('admin-') === 0)) {
      role = 'admin';
      stage = 'admin';
      perms = Object.assign({}, ADMIN_PRESETS[state] || ADMIN_PRESETS.admin);
    } else if (['guest', 'guest-review', 'rejected'].includes(state)) role = 'guest';
    else if (state === 'pending') role = 'pending';
    else if (state === 'member-nopost') { role = 'member'; postAllowed = false; }
    if (state === 'manage-empty') Object.assign(club, { members: 1, topics: 0, pending: 0 });
    if (state === 'owner-publish') Object.assign(club, { topics: 0 });
    const joined = ['owner', 'admin', 'member'].includes(role);
    const owner = role === 'owner';
    return { club, role, joined, manage: owner || role === 'admin', owner, stage, perms, postAllowed, state };
  }
  function clubParams(c, extra) {
    return Object.assign({ clubId: c.club.id, id: c.club.id }, extra || {});
  }

  /* ---------------- posts ---------------- */
  function postCard(p, c, i) {
    const mod = [];
    if (p.mine || (c.manage && p.notice)) mod.push(`<button data-ca="post-edit">编辑</button>`);
    if (c.manage && p.notice) mod.push(`<button data-ca="post-pin">${p.pinned === false ? '置顶' : '取消置顶'}</button>`);
    if (p.edited) mod.push(`<button data-ca="post-history">历史</button>`);
    if (c.manage || p.mine) mod.push(`<button data-ca="post-del">删除</button>`);
    if (!p.mine) mod.push(`<button data-ca="post-report">举报</button>`);
    if (P.thread) { // Threads-style card, same as 帖文 (owner review 3)
      const extra = `${c.joined || mod.length ? `<div class="clubs-a-mod">${mod.join('')}</div>` : ''}<div class="clubs-a-comments" hidden>${commentsHtml(p, c)}</div>`;
      return P.thread.post({ id: p.id, who: p.who, face: p.avatar, when: p.when + (p.edited ? ' · 已编辑' : ''), text: p.text, imgs: p.img ? [p.img] : [], likes: p.likes, comments: p.comments.length, reposts: Math.round(p.likes / 5), shares: Math.round(p.likes / 8), mine: p.mine, notice: p.notice },
        { club: true, cls: 'clubs-a-post', clamp: true, textAttr: 'data-ca="post-expand" style="cursor:pointer"', replyAttr: 'data-ca="comments"', extra });
    }
    return `<article class="clubs-a-post" data-post="${p.id}" style="animation-delay:${i * 70}ms">
      <div class="hd"><img class="avatar" src="${p.avatar}" width="40" height="40" alt="" ${at({ push: 'friend-profile', params: { name: p.who } })} style="cursor:pointer">
        <div class="who" ${at({ push: 'friend-profile', params: { name: p.who } })}><b>${esc(p.who)}</b>${p.notice ? ' <span class="chip orange">公告</span>' : ''}<div class="tiny faint">${esc(p.when)}${p.edited ? ' · 已编辑' : ''}</div></div>
        ${p.mine ? '' : `<button class="clubs-a-follow" data-toggle="已关注" aria-label="关注 ${esc(p.who)}"></button>`}</div>
      <p class="clamp" data-ca="post-expand" style="cursor:pointer">${esc(p.text)}</p>
      ${p.img ? `<div class="img" style="background-image:url(${p.img})" data-ca="post-img" data-img="${p.img}" role="button" aria-label="查看大图"></div>` : ''}
      <div class="clubs-a-acts">
        <button data-ca="like" aria-pressed="false">${I('heart', 17)}<span>${p.likes}</span></button>
        <button data-ca="comments">${I('bubble', 17)}<span>${p.comments.length}</span></button>
        <button data-ca="repost" aria-label="转发">${I('clubs-a-repost', 17)}</button>
        <button data-sheet="share" aria-label="分享">${I('share', 17)}</button>
        <span style="flex:1"></span>
        <button ${at({ push: 'post-detail', params: { id: p.id } })} aria-label="查看详情">${I('chev', 14)}</button>
      </div>
      ${c.joined || mod.length ? `<div class="clubs-a-mod">${mod.join('')}</div>` : ''}
      <div class="clubs-a-comments" hidden>${commentsHtml(p, c)}</div>
    </article>`;
  }
  function commentsHtml(p, c) {
    const rows = p.comments.map(([n, t]) => cmRow(n, t, n === '探索者', c)).join('');
    return `<div class="cms">${rows || '<div class="faint small cm-empty" style="text-align:center;padding:6px 0">还没有评论，来抢沙发</div>'}</div>
      ${c.joined ? `<div class="clubs-a-cbar"><input placeholder="写评论…" aria-label="写评论" enterkeyhint="send"><button class="clubs-a-mini pri" data-ca="cm-send">发送</button></div>` : '<div class="faint tiny" style="margin-top:6px">加入俱乐部后可评论</div>'}`;
  }
  function cmRow(n, t, mine, c) {
    return `<div class="clubs-a-cm clubs-a-insert"><b>${esc(n)}：</b><span>${esc(t)}</span>${mine || (c && c.manage) ? '<button data-ca="cm-del">删除</button>' : ''}${mine ? '' : '<button data-ca="cm-report">举报</button>'}</div>`;
  }
  function postsPane(state, c) {
    // memberPostAllowed == 0 hides the composer for ordinary members. Owner, admin, and moderators still post.
    const canPost = c.joined && (c.postAllowed || c.owner || c.role === 'admin');
    const composer = canPost && P.thread ? P.thread.composeRow({ clubId: c.club.id }) : canPost ? `<div class="clubs-a-composer" ${at({ push: 'post-compose', params: { clubId: c.club.id } })} role="button" aria-label="发布俱乐部动态">
        <img class="avatar" src="assets/avatar.jpg" width="40" height="40" alt=""><div style="flex:1"><b class="small">探索者</b><div class="muted small">有什么新鲜好玩的分享吗？</div>
        <div class="tools">${I('clubs-a-image', 20)}${I('pin', 20)}${I('flag', 20)}</div></div></div>` : '';
    if (state === 'loading') return ui.skeleton('cards');
    if (state === 'posts-error') return composer + ui.error({ title: '帖文加载失败', detail: '网络开小差了，请稍后重试', on: { busy: '', 'busy-then': { state: c.role === 'member' ? 'normal' : c.role } } });
    if (state === 'posts-empty' || state === 'manage-empty' || c.club.id === 'c3') return composer + ui.empty({ icon: 'bubble', title: '暂无帖文', detail: c.joined ? '' : '入会后可发布' });
    const notice = A.posts.find((p) => p.notice);
    return `${notice ? `<div class="clubs-a-notice" data-ca="goto-notice" role="button">${I('clubs-a-pin', 15)}<span>${esc(notice.text)}</span>${I('chev', 12)}</div>` : ''}${composer}${A.posts.map((p, i) => postCard(p, c, i)).join('')}`;
  }

  /* ---------------- events ---------------- */
  function eventsPane(state, c) {
    if (state === 'loading') return ui.skeleton('list');
    const head = c.perms.publish ? `<div class="clubs-a-sechead"><i></i><button data-sheet="publish" aria-label="发布主题">发布主题${I('plus', 14)}</button><button ${at({ push: 'publish-activity', params: clubParams(c) })} aria-label="发布活动">发布活动${I('plus', 14)}</button></div>` : '';
    if (state === 'events-empty' || state === 'manage-empty' || c.club.topics === 0) return head + ui.empty({ icon: 'calendar', title: '暂时俱乐部还没有活动', action: c.perms.publish ? { label: '发布主题', on: { sheet: 'publish' } } : null });
    return head + A.events.map((e, i) => `<div class="clubs-a-ev ev2" style="animation-delay:${i * 80}ms" ${at({ push: 'activity-detail', params: { id: e.id, clubId: c.club.id } })} role="button" aria-label="${esc(e.name)}">
      <div class="cv" style="background-image:url(${e.img})">
        <span class="st ${e.tone === 'live' ? 'live' : ''}"><i></i>${esc(e.tag)}</span>
        ${c.joined && !c.owner ? `<button class="more" aria-label="${esc(e.name)} 更多操作" ${at({ asheet: { title: e.name, items: [{ t: '举报活动', push: 'report', params: { kind: 'activity', id: e.id } }] } })}>${I('ellipsis', 16)}</button>` : ''}
        <i class="pb" aria-hidden="true"><i></i><i></i><i></i><i></i></i>
        <div class="cap"><div class="nm">${esc(e.name)}</div><div class="tm">${I('pin', 12)} ${esc(e.addr)} · ${esc(e.cat)}</div></div>
      </div>
      <div class="meta">${e.signup ? `<span><b>${e.signup}</b> 已报名</span>` : ''}${e.stations ? `<span><b>${e.stations}</b> 个节点</span>` : ''}${e.km ? `<span>路线 <b>${e.km}</b></span>` : ''}
        ${c.perms.code ? `<button class="clubs-a-mini" ${at({ push: 'club-group-code', params: { clubId: c.club.id, activityId: e.id, name: e.name }, pstate: 'ready' })}>出示团码</button>` : ''}</div></div>`).join('');
  }

  /* ---------------- overview ---------------- */
  function overviewPane(state, c) {
    const cl = c.club;
    const strip = A.members.slice(0, 4).map((m) => `<button ${at({ push: 'friend-profile', params: { name: m.name } })} aria-label="打开成员主页"><span class="ph" style="background-image:url(${m.avatar})"></span>${esc(m.name)}${m.role === 'owner' ? '<em>主理人</em>' : m.role === 'admin' ? '<em class="admin">管理员</em>' : ''}</button>`).join('')
      + `<button ${at({ push: 'club-members', params: { id: cl.id }, pstate: c.manage ? 'manage' : 'normal' })} aria-label="查看全部成员"><span class="ph"></span>+${cl.members - 4}</button>`;
    const lock = (what) => `<div class="clubs-a-locked">${I('lock', 22)}<span>${cl.joinPolicy === 1 ? '通过审核后可看' + what : '加入后可看' + what}</span></div>`;
    const board = A.board.map((r) => r.gap ? `<div class="gap">⋯ 中间 ${r.hidden} 人</div>` : `<div class="r${r.me ? ' me' : ''}" ${at({ push: 'friend-profile', params: { name: r.name } })}><span class="rk${r.rank <= 3 ? ' top' : ''}">${r.rank}</span><img class="avatar" src="${r.avatar}" width="34" height="34" alt=""><div class="mn"><b>${esc(r.name)}</b>${r.me ? ' <span class="chip" style="display:inline-flex">我</span>' : ''}<span>${r.n} 场 · ${r.km} · 用时 ${r.t}</span></div><span class="pts">${r.pts}</span></div>`).join('');
    const memberRows = c.manage ? A.members.slice(0, 4).map((m) => memberRow(m, c, false)).join('') : '';
    return `<div class="clubs-a-intro">${esc(cl.intro || '暂无简介')}</div>
      <div class="clubs-a-facts"><div ${at({ push: 'friend-profile', params: { name: cl.leader } })}><b>${esc(cl.leader)}</b><span>主理人</span></div><div data-toast="俱乐部类型：${esc(cl.type)}"><b>${esc(cl.type)}</b><span>俱乐部类型</span></div><div ${at({ push: 'city-picker' })}><b>${esc(cl.city)}</b><span>所在城市</span></div></div>
      ${c.joined ? `<div class="clubs-a-badgeentry" ${at({ push: 'club-badges', params: { clubId: cl.id }, pstate: c.owner ? 'normal' : 'member' })} role="button">${I('star', 18)}<span>俱乐部勋章</span>${I('chev', 13)}</div>` : ''}
      <div class="clubs-a-sechead"><span>成员 · ${cl.members}</span><i></i>${c.manage ? `<button data-sheet="share">邀请成员${I('chev', 12)}</button>` : ''}</div>
      ${c.joined ? `<div class="clubs-a-strip">${strip}</div>` : lock('成员名单')}
      ${memberRows ? `<div class="group" style="margin-top:6px">${memberRows}</div>` : ''}
      <div class="clubs-a-sechead" style="margin-top:18px"><span>本团贡献榜 · 本周</span><i></i>${c.joined ? `<button data-ca="sort" aria-label="切换榜单排序">${'<span data-sortlabel>综合</span>'}${I('down', 12)}</button>` : ''}</div>
      ${c.joined ? `<div class="clubs-a-lb">${board}</div>` : lock('贡献榜')}
      ${c.role === 'member' ? `<div class="group-title">治理与安全</div><div class="group">${ui.cell({ title: '举报俱乐部', destructive: true, on: { push: 'report', params: { kind: 'club', id: cl.id } } })}</div>` : ''}
      ${c.manage ? `<div class="group-title">治理与安全</div><div class="group">${ui.cell({ title: '封禁申诉', on: { push: 'appeal', params: { kind: 'club' } } })}${c.owner ? '' : ui.cell({ title: '举报俱乐部', destructive: true, on: { push: 'report', params: { kind: 'club', id: cl.id } } })}</div>` : ''}
      ${!c.joined && c.role !== 'pending' ? `<div style="height:40px"></div>` : ''}`;
  }
  function memberRow(m, c, managed) {
    const isMe = m.name === '探索者';
    const canRole = c.perms ? c.perms.roles : c.owner;
    const acts = managed ? `<div class="acts">${canRole ? `<button class="clubs-a-mini" ${at({ push: 'club-roles', params: { member: m.name } })}>权限</button>` : ''}${m.role === 'owner' ? '' : `<button class="glass-btn plain" style="min-width:44px;height:44px;background:none;border:0;color:var(--ink3)" aria-label="更多" data-mrow-more="${esc(m.name)}">${I('ellipsis', 18)}</button><span hidden><button data-ca="ban" data-name="${esc(m.name)}">临时封禁</button><button data-ca="remove" data-name="${esc(m.name)}">移除</button></span>`}</div>`
      : (isMe ? '' : `<button class="glass-btn plain" style="min-width:44px;height:44px;background:none;border:0;color:var(--ink3)" aria-label="更多" ${at({ asheet: { title: m.name, items: [{ t: '查看主页', push: 'friend-profile', params: { name: m.name } }, { t: '发消息', push: 'im-chat', params: { name: m.name } }, { t: '举报', destructive: true, dialog: { title: '举报 ' + m.name + '？', ok: '举报', danger: true, then: { toast: '已举报' } } }] } })}>${I('ellipsis', 18)}</button>`);
    return `<div class="clubs-a-member" data-member="${esc(m.name)}"><img class="avatar" src="${m.avatar}" width="40" height="40" alt="" ${at({ push: 'friend-profile', params: { name: m.name } })} style="cursor:pointer">
      <div class="tx" ${at({ push: 'friend-profile', params: { name: m.name } })}><b>${esc(m.name)}${m.role === 'owner' ? '<span class="role">主理人</span>' : m.role === 'admin' ? '<span class="role admin">管理员</span>' : ''}</b><span>${m.lv ? 'Lv.' + m.lv + ' · ' : ''}${esc(m.join)}</span></div>${acts}</div>`;
  }
  A.memberRow = memberRow;
  // manage rows: 临时封禁 / 移除 live in the row's ⋯ action sheet (one trailing control per row, Telegram list)
  document.addEventListener('click', (e) => {
    const more = e.target.closest('[data-mrow-more]'); if (!more) return;
    e.preventDefault(); e.stopPropagation();
    const n = more.dataset.mrowMore;
    P.openActionSheet({ title: n, items: [{ t: '查看主页', push: 'friend-profile', params: { name: n } }, { t: '临时封禁 7 天', destructive: true, mrowact: n + '|0' }, { t: '移出俱乐部', destructive: true, mrowact: n + '|1' }] });
  }, true);
  document.addEventListener('click', (e) => {
    const it = e.target.closest('[data-mrowact]'); if (!it) return;
    const [n, i] = it.dataset.mrowact.split('|');
    P.closeOverlays();
    const scr = document.querySelector('#stack > .screen:last-child');
    const row = scr && [...scr.querySelectorAll('[data-mrow-more]')].find((x) => x.dataset.mrowMore === n);
    const btn = row && row.parentNode.querySelectorAll('span[hidden] button')[+i];
    if (btn) setTimeout(() => btn.click(), 260);
  });

  /* ---------------- manage ---------------- */
  function managePane(state, c) {
    const cl = c.club;
    // 管理 tab conditions (state gap, owner review pending): loading / first use with nothing yet / failed / offline.
    if (state === 'manage-loading') return `<div role="status" aria-label="正在加载管理数据">${ui.skeleton('list')}</div>`;
    if (state === 'manage-error') return ui.error({ title: '管理数据没能加载', detail: '项目、成员和活动数据暂时取不到，请重试', label: '重新加载', on: { busy: '', 'busy-then': { state: 'owner' } } });
    const off = state === 'manage-offline';
    if (state === 'manage-empty') {
      return `<div class="clubs-a-quick">
          <button data-sheet="share" aria-label="分享俱乐部"><span>${I('share', 22)}</span>分享</button>
          <button data-ca="settings" aria-label="打开俱乐部设置"><span>${I('ellipsis', 22)}</span>设置</button></div>
        <div class="clubs-a-now"><div class="k"><i></i>现在要做</div><div class="t">发布第一个主题</div></div>
        <div class="group-title">项目</div>${ui.empty({ icon: 'calendar', title: '还没有项目', detail: '', action: { label: '发布主题', on: { sheet: 'publish' } } })}
        <div class="group-title">成员</div>${ui.empty({ icon: 'people', title: '还没有其他成员', detail: '', action: { label: '邀请成员', on: { sheet: 'share' } } })}`;
    }
    const offBanner = off ? `<div class="banner err" role="status">${I('wifioff', 16)}网络未连接 · 显示缓存</div>` : '';
    const dis = off ? ' disabled aria-disabled="true" style="opacity:.4"' : '';
    const p = c.perms;
    const fold = (key, title, body) => `<div class="clubs-a-fold" data-fold="${key}"><button data-ca="fold" aria-expanded="false">${esc(title)}${I('chev', 14)}</button><div class="panel" hidden>${body}</div></div>`;
    const tools = { asheet: { title: '场次工具', items: [{ t: '现场名册与核销', push: 'club-event-ops', params: { clubId: cl.id } }, { t: '分配领队与核销员', push: 'club-roles', params: { clubId: cl.id }, pstate: 'event-scope' }, { t: '通知本场成员', push: 'club-notify', params: { clubId: cl.id, activityId: 'a1' } }] } };
    const st = OWNER_STAGE[c.stage] || OWNER_STAGE.admin;
    const leadIdx = { publish: 0, invite: 1, pending: 2, accepted: 3 }[c.stage];
    const lead = leadIdx == null || c.stage === 'publish' ? '' : `<div class="row" style="gap:10px;margin:10px 0 14px">${P.r3 ? P.r3.seals(leadIdx + 1, 4, { glyphs: ['题', '邀', '候', '成'], label: (leadIdx + 1) + '/4 · ' + ['发布主题', '邀请商家', '等待商家回应', '商家已接受'][leadIdx], cur: false }) : ''}<span class="small muted"><span>${['发布主题', '邀请商家', '等待商家回应', '商家已接受'][leadIdx]}</span> · ${leadIdx + 1}/4</span></div>`;
    const primaryDis = (off || c.stage === 'loading') ? ' disabled aria-disabled="true"' : '';
    const nowActs = c.owner && st.primary ? `<div class="row" style="gap:10px"><button class="btn primary" style="height:44px" data-ca="owner-primary"${primaryDis}>${esc(st.label)}</button>${st.session ? `<button class="btn secondary" style="height:44px;width:auto;padding:0 18px;white-space:nowrap;flex:0 0 auto" data-ca="open-session"${dis}>开一场</button>` : ''}</div>`
      : (!c.owner && (p.events || p.activities) ? `<button class="btn secondary" style="height:44px" ${at({ push: 'club-event-ops', params: { clubId: cl.id } })}>现场名册与核销</button>` : '');
    const hideProjects = c.owner && c.stage === 'publish' && !cl.topics;
    const quick = (show, html) => (show ? html : '');
    return `${offBanner}<div class="clubs-a-quick">
        ${quick(p.scan, `<button data-ca="scan" aria-label="扫码核销"${dis}><span>${I('clubs-a-scan', 22)}</span>扫码</button>`)}
        ${quick(p.code, `<button ${at({ push: 'club-group-code', params: { clubId: cl.id } })} aria-label="出示二维码"><span>${I('qr', 22)}</span>出示二维码</button>`)}
        <button data-sheet="share" aria-label="分享俱乐部"><span>${I('share', 22)}</span>分享</button>
        ${quick(p.finance, `<button ${at({ push: 'club-settlement', params: { clubId: cl.id } })} aria-label="结算与分润"><span>${I('clubs-a-yuan', 22)}</span>结算</button>`)}
        <button data-ca="settings" aria-label="打开俱乐部设置"><span>${I('ellipsis', 22)}</span>设置</button></div>
      <div class="clubs-a-now" data-stage="${esc(c.stage || '')}"><div class="k"><i></i>现在要做</div><div class="t">${esc(st.label)}</div>${st.hint && c.stage !== 'publish' ? `<div class="h">${esc(st.hint)}</div>` : ''}${lead}${nowActs}</div>
      ${c.owner && !hideProjects ? `<div class="group-title" style="margin-top:0">成员与活动概况</div><div class="clubs-a-stats"><div data-push="club-workbench" role="button" aria-label="项目 3 个，打开俱乐部管理"><b>3</b><span>项目</span></div><div data-push="club-customers" role="button" aria-label="游玩人次 128，查看客户"><b>128</b><span>游玩人次</span></div><div data-push="club-customers" role="button" aria-label="完成人次 97，查看客户"><b>97</b><span>完成人次</span></div><div data-push="club-settlement" role="button" aria-label="完成率 75.8%，查看结算"><b>75.8%</b><span>完成率</span></div></div>
        <div class="group" style="margin-bottom:6px">${A.events.map((e) => ui.cell({ title: e.name, sub: '', value: e.id === 'a1' ? '6 / 8 · 75%' : '12 / 16 · 75%', chev: false, on: { push: 'club-topic-detail', params: { topicId: e.id, clubId: cl.id } } })).join('')}</div>` : ''}
      ${hideProjects ? '' : `<div class="group-title">项目</div>
      <div class="group">${A.events.map((e) => `<div class="clubs-a-proj" ${at({ push: 'club-topic-detail', params: { topicId: e.id, clubId: cl.id } })}><img src="${e.img}" alt=""><div class="mn"><b>${esc(e.name)}</b><span>${esc(e.tag.split(' · ')[0])} · ${e.signup.split('/')[0]} 人报名</span>
        <div class="tools">${p.director && e.game ? `<button class="clubs-a-mini" data-ca="director" data-topic="${e.id}">活动导演台</button>` : ''}${(p.events || p.activities || p.director) ? `<button class="clubs-a-mini" ${at(tools)}>场次工具</button>` : ''}</div></div>${I('chev', 14)}</div>`).join('')}
        ${p.publish ? ui.cell({ icon: 'plus', title: '发布主题', on: { sheet: 'publish' } }) + ui.cell({ icon: 'calendar', title: '发布活动', on: { push: 'publish-activity', params: clubParams(c) } }) : ''}</div>`}
      ${c.owner ? `<div style="height:14px"></div>
      ${fold('editions', '自由探索期次', `<div class="clubs-a-pool"><div class="top"><b>苏州河胶片计划</b></div><div class="foot"><span>12月20日 · 执行俱乐部期次</span><button class="clubs-a-mini pri" data-sheet="share">带票分享</button></div></div>`)}
      ${fold('merchants', '可对接商家', `<div class="cell" data-ca="coop" style="padding:8px 0"><div class="tx"><b>我的合作</b></div>${I('chev', 14)}</div><div class="searchf" style="margin:6px 0 8px">${I('search', 15)}<input placeholder="搜商家名 / 承接能力 / 地区" aria-label="搜索商家" data-ca-filter="merchant"></div>
        ${[['老码头咖啡', '外滩 · 可承接 30 人 · 营业中'], ['葱油拌面铺', '北外滩 · 可承接 12 人 · 营业中'], ['胶片冲印社', '苏州河 · 可承接 8 人 · 休息中']].map(([n, s]) => `<div class="clubs-a-clubrow" data-mname="${n}" style="padding:8px 0" ${at({ push: 'merchant-intro', params: { name: n } })}><img src="${A.img('mer1.jpg')}" alt=""><div class="mn"><b>${n}</b><span>${s}</span></div>${I('chev', 14)}</div>`).join('')}<div class="faint small" data-mempty hidden style="text-align:center;padding:10px">没有匹配的商家，换个关键词试试</div>`)}
      ${fold('coop-pool', '可对接的活动', `<div class="clubs-a-pool"><div class="top"><b>圣诞颂歌 · 城市夜游</b><span class="chip green">开放承接</span></div><div class="small muted" style="margin-top:4px">城瘾官方 发布</div><div class="foot"><span>12月18日截止</span><button class="clubs-a-mini pri" data-ca="apply-lead">申请带队</button></div></div><div class="clubs-a-pool" style="opacity:.55"><div class="top"><b>高温末日逃生</b><span class="chip">已被承接</span></div><div class="foot"><span>已截止</span></div></div>`)}
      ${fold('received', '收到的合作邀约', `<div class="cell" style="padding:10px 0" data-ca="coop"><div class="tx"><b>待你回应</b><span>老码头咖啡</span></div><span class="val">12月9日</span>${I('chev', 14)}</div>`)}
      ${fold('sent', '我发出的邀约', `<div class="cell" style="padding:10px 0" data-ca="coop"><div class="tx"><b>商家已接受</b><span>葱油拌面铺 · 外滩夜行档案</span></div><span class="val">12月6日</span>${I('chev', 14)}</div>`)}` : ''}`;
  }

  /* ---------------- settings sheet (cset) ---------------- */
  function settingsSheet(c) {
    const cl = c.club;
    const p = c.perms;
    const full = c.owner || c.state === 'admin';
    const toggleCell = (t, on) => ui.cell({ title: t, toggle: on });
    const toolItems = [];
    if (p.publish) {
      toolItems.push({ t: '发布主题', sheet: 'publish' });
      toolItems.push({ t: '发布活动', push: 'publish-activity', params: clubParams(c) });
    }
    if (c.owner) toolItems.push({ t: '开一场', push: 'club-event-ops', params: { clubId: cl.id } });
    if (full) toolItems.push({ t: 'AI 策划', push: 'club-ai-plan' });
    if (p.events || p.activities) toolItems.push({ t: '现场名册与核销', push: 'club-event-ops', params: { clubId: cl.id } });
    const project = [
      p.customers ? ui.cell({ title: '查看客户', value: '41 人', on: { push: 'club-customers', params: { clubId: cl.id } } }) : '',
      p.customers ? ui.cell({ title: '报名名册', value: String(cl.topics), on: { push: 'club-enroll', params: { clubId: cl.id } } }) : '',
      (c.owner || p.activities) ? ui.cell({ title: '活动运营', on: { push: 'club-event-ops', params: { clubId: cl.id } } }) : '',
      toolItems.length ? ui.cell({ title: '项目工具', on: { asheet: { title: '项目工具', items: toolItems } } }) : '',
      p.scan && !full ? `<div class="cell" data-cas="do-scan"><div class="tx"><b>扫码核销</b></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>` : '',
      p.code && !full ? ui.cell({ title: '出示团码', on: { push: 'club-group-code', params: { clubId: cl.id }, pstate: 'ready' } }) : '',
    ].join('');
    const members = [
      (c.owner || full) ? ui.cell({ title: '入会申请', value: cl.pending ? cl.pending + ' 条待处理' : '', on: { push: 'club-join-requests', params: { clubId: cl.id }, pstate: cl.pending ? 'normal' : 'empty' } }) : '',
      (c.owner || full || p.members || p.roles) ? ui.cell({ title: '成员管理', value: cl.members + ' 人', on: { push: 'club-members', params: { id: cl.id }, pstate: 'manage' } }) : '',
      p.roles ? ui.cell({ title: '角色与权限', value: '2', on: { push: 'club-roles', params: { clubId: cl.id } } }) : '',
      (c.owner || p.govern) ? ui.cell({ title: '成员治理', on: { push: 'club-governance', params: { clubId: cl.id } } }) : '',
      (c.owner || full) ? ui.cell({ title: '通知成员', on: { push: 'club-notify', params: { clubId: cl.id } } }) : '',
      c.owner ? ui.cell({ title: '俱乐部勋章', on: { push: 'club-badges', params: { clubId: cl.id } } }) : '',
    ].join('');
    return `<h4>俱乐部设置</h4>
      ${project ? `<div class="group-title" style="margin-top:4px">客户与项目</div><div class="group">${project}</div>` : ''}
      ${members ? `<div class="group-title">成员与权限</div><div class="group">${members}</div>` : ''}
      ${c.owner ? `<div class="group-title">开放设置</div><div class="group">${toggleCell('俱乐部公开可见', true)}${toggleCell('开放商家承接', true)}${toggleCell('允许成员发帖', c.postAllowed !== false)}
        <div class="cell" data-cas="welcome-note"><div class="tx"><b>入会欢迎语</b><span>${esc(cl.welcome || '未设置')}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div></div>
      <div class="group-title">经营</div><div class="group">${ui.cell({ title: '俱乐部分润', value: '¥1,286.00', on: { push: 'club-settlement', params: { clubId: cl.id } } })}</div>` : ''}
      ${(c.owner || full) ? `<div class="group-title">俱乐部资料</div><div class="group">${ui.cell({ title: '编辑资料', on: { push: 'club-edit', params: { id: cl.id } } })}</div>` : ''}<div style="height:12px"></div>`;
  }

  /* ---------------- page ---------------- */
  P.page({
    id: 'club-detail', title: '俱乐部', area: '俱乐部', route: '/pages/club/detail/index',
    states: ['normal', 'guest', 'guest-review', 'pending', 'rejected', 'member-nopost', 'owner', 'admin', 'loading', 'error', 'signed-out', 'gone', 'posts-empty', 'posts-error', 'events-empty', 'offline',
      'manage-loading', 'manage-empty', 'manage-error', 'manage-offline', 'admin-removed',
      'admin-scan', 'admin-code', 'admin-checkin', 'admin-activities', 'admin-events', 'admin-roles',
      'owner-publish', 'owner-review', 'owner-sale-review', 'owner-run', 'owner-pending', 'owner-accepted',
      'owner-recruit', 'owner-price', 'owner-contract', 'owner-coop', 'owner-execution', 'owner-loading', 'owner-error'],
    
    nav: ({ state, params }) => {
      const c = ctxOf(state, params);
      return { title: '', clear: true, right: c.manage && !['loading', 'error', 'gone', 'signed-out'].includes(state) ? [`<button class="glass-btn" data-ca="settings" aria-label="打开设置">${I('gear', 21)}</button>`] : [] };
    },
    render: ({ state, params }) => {
      const c = ctxOf(state, params);
      const cl = c.club;
      if (state === 'loading') return `<div style="margin-top:-106px">${ui.skeleton('detail')}</div>`;
      if (state === 'error') return ui.error({ title: '俱乐部没能打开', detail: '网络开小差了，请稍后重试', label: '返回', on: { back: '' } });
      if (state === 'signed-out') return ui.signedOut({ title: '登录后查看俱乐部', detail: '' });
      if (state === 'gone') return `<div class="state-box"><span class="ico">${I('warn', 26)}</span><b>分享链接已失效</b><p>俱乐部已解散或分享已过期</p><button class="btn primary" data-tab="clubs">看看其他俱乐部</button></div>`;
      const defTab = params && params.tab != null ? +params.tab : c.manage ? 3 : (c.joined ? 0 : 2);
      const tabs = ['帖文', '活动', '概览'].concat(c.manage ? ['管理'] : []);
      const policyText = cl.joinPolicy === 1 ? '需审核' : '公开';
      const joinFloat = c.joined ? '' : `<div class="clubs-a-joinfloat${defTab === 2 ? '' : ' hide'}" data-joinfloat>${c.role === 'pending'
        ? '<button class="clubs-a-joinbtn pending" aria-disabled="true">等待主理人审核</button>'
        : `<button class="clubs-a-joinbtn" data-ca="join" aria-label="加入俱乐部"><span class="ck">${I('check', 18)}</span><span data-jl>${cl.joinPolicy === 1 ? (state === 'rejected' ? '重新申请' : '申请加入') : '加入'}</span></button>`}</div>`;
      return `${state === 'offline' ? `<div style="position:relative;z-index:25;margin-top:-50px">${ui.offline()}</div>` : ''}
        <div class="clubs-a-cover" style="background-image:url(${cl.cover || A.img('club_cover_default.jpg')})" data-ca="img" data-img="${cl.cover || A.img('club_cover_default.jpg')}" role="img" aria-label="${esc(cl.name)} 封面"></div>
        <div class="clubs-a-profile"><div class="clubs-a-id"><img class="clubs-a-logo" src="${cl.logo || A.img('d_logo.png')}" alt="${esc(cl.name)} Logo" data-ca="img" data-img="${cl.logo || A.img('d_logo.png')}"><div class="clubs-a-name" data-hero-title>${esc(cl.name)}</div>
          <button class="glass-btn" data-sheet="share" aria-label="分享俱乐部">${I('share', 19)}</button></div>
          <div class="clubs-a-meta"><div>${I('people', 16)}<span>${esc(cl.type)} · ${cl.members} 名成员</span></div>
            <div>${I(cl.joinPolicy === 1 ? 'lock' : 'check', 16)}<span class="grow">${policyText}加入</span>${c.joined && !c.owner ? '<button class="clubs-a-quit" data-ca="quit" aria-label="退出俱乐部">退出</button>' : ''}</div></div>
          ${state === 'rejected' ? '<span class="clubs-a-reason">申请未通过：本月名额已满，下月初再来吧</span>' : ''}
          ${state === 'admin-removed' ? `<div class="banner" role="status" data-removed style="margin:12px 0 0">${I('info', 16)}<span style="flex:1">你已不是管理员</span><button class="btn secondary small" style="width:auto;padding:0 14px" data-ca="ack-removed">知道了</button></div>` : ''}</div>
        <div class="clubs-a-tabs">${ui.seg(tabs, defTab, 'cdt', 'segmented')}</div>
        <div class="clubs-a-feed">
          ${ui.pane('cdt', 0, postsPane(state, c), defTab)}
          ${ui.pane('cdt', 1, eventsPane(state, c), defTab)}
          ${ui.pane('cdt', 2, overviewPane(state, c), defTab)}
          ${c.manage ? ui.pane('cdt', 3, managePane(state, c), defTab) : ''}
        </div>${joinFloat}`;
    },
    bind: (root, ctx) => {
      const c = ctxOf(ctx.state, ctx.params);
      const cl = c.club;
      if (P.thread) P.thread.bind(root);
      const float = root.querySelector('[data-joinfloat]');
      // join pill only on 概览; hides while scrolling down, returns on scroll up (owner 2026-10-22)
      root.querySelectorAll('.clubs-a-tabs [data-seg] button').forEach((b) => b.addEventListener('click', () => { if (float) float.classList.toggle('hide', b.dataset.p !== '2'); }));
      let lastY = 0;
      root.addEventListener('scroll', () => {
        const y = root.scrollTop; const onOverview = root.querySelector('.clubs-a-tabs .sel') && root.querySelector('.clubs-a-tabs .sel').dataset.p === '2';
        if (float && onOverview) float.classList.toggle('hide', y > lastY + 4 && y > 120);
        lastY = y;
      }, { passive: true });
      const sortKeys = ['综合', '里程', '完成用时'];
      const settings = () => A.openSheet(settingsSheet(c), {
        'do-scan': () => { P.closeOverlays(); setTimeout(() => root.querySelector('[data-ca="scan"]').click(), 280); },
        'welcome-note': () => A.openSheet(`<h4>入会欢迎语</h4><div class="field"><textarea data-casf="wn" maxlength="120" placeholder="新成员加入后会先看到这句话">${esc(cl.welcome)}</textarea><div class="hint"><span>只展示给新加入的成员</span><span data-wnc>${cl.welcome.length}/120</span></div></div><div class="pad"><button class="btn primary" data-cas="wn-save">保存</button></div>`, {
          input: (t) => { const n = document.querySelector('[data-wnc]'); if (n) n.textContent = t.value.length + '/120'; },
          'wn-save': (b) => A.busy(b, 700, () => { const v = document.querySelector('[data-casf="wn"]'); cl.welcome = v ? v.value : cl.welcome; P.closeOverlays(); P.toast('欢迎语已保存'); }),
        }),
      }, true);
      A.mount(root, null, {}, () => '', {
        settings,
        img: (el) => A.openSheet(`<div style="padding:0 12px"><img src="${el.dataset.img}" alt="" style="width:100%;border-radius:22px"></div><div class="pad" style="margin-top:12px"></div>`, {}),
        'post-img': (el) => A.openSheet(`<div style="padding:0 12px"><img src="${el.dataset.img}" alt="" style="width:100%;border-radius:22px"></div><div class="row pad" style="margin-top:12px;gap:10px"><button class="btn secondary" data-toast="已保存到相册">保存图片</button></div>`, {}),
        'post-expand': (el) => el.classList.toggle('clamp'),
        like: (el) => { const on = !el.classList.contains('on'); el.classList.toggle('on', on); el.setAttribute('aria-pressed', String(on)); const s = el.querySelector('span'); s.textContent = String(+s.textContent + (on ? 1 : -1)); },
        comments: (el) => { const box = el.closest('.clubs-a-post').querySelector('.clubs-a-comments'); box.hidden = !box.hidden; if (!box.hidden) { const i = box.querySelector('input'); if (i) i.focus(); } },
        'cm-send': (el) => {
          const post = el.closest('.clubs-a-post'); const inp = post.querySelector('.clubs-a-cbar input'); const v = inp.value.trim();
          if (!v) { P.toast('先写点什么'); return; }
          const list = post.querySelector('.cms'); const em = list.querySelector('.cm-empty'); if (em) em.remove();
          list.insertAdjacentHTML('beforeend', cmRow('探索者', v, true, c)); inp.value = '';
          const cnt = post.querySelector('[data-ca="comments"] span'); cnt.textContent = String(+cnt.textContent + 1);
        },
        'cm-del': (el) => A.confirm({ title: '删除这条评论？', msg: '删除后无法恢复', ok: '删除', danger: true }, () => { const row = el.closest('.clubs-a-cm'); const post = el.closest('.clubs-a-post'); row.classList.add('clubs-a-leaving'); setTimeout(() => row.remove(), 400); const cnt = post.querySelector('[data-ca="comments"] span'); cnt.textContent = String(Math.max(0, +cnt.textContent - 1)); P.toast('已删除'); }),
        'cm-report': () => A.confirm({ title: '举报评论', msg: '确认举报？平台将尽快处理。', ok: '举报' }, () => P.toast('已举报')),
        repost: () => A.confirm({ title: '转发到我的主页？', msg: '转发后会出现在你的主页和粉丝的动态里', ok: '转发' }, () => P.toast('已转发')),
        'post-report': () => A.confirm({ title: '举报动态', msg: '确认举报？平台将尽快处理。', ok: '举报' }, () => P.toast('已举报')),
        'post-del': (el) => A.confirm({ title: '删除这条动态？', msg: '删除后成员将看不到它，评论也会一并删除。', ok: '删除', danger: true }, () => { const card = el.closest('.clubs-a-post'); card.classList.add('clubs-a-leaving'); setTimeout(() => card.remove(), 400); P.toast('已删除'); }),
        'post-pin': (el) => { const pinned = el.textContent === '取消置顶'; el.textContent = pinned ? '置顶' : '取消置顶'; const n = root.querySelector('.clubs-a-notice'); if (n) n.hidden = pinned; P.toast(pinned ? '已取消置顶' : '已置顶为公告'); },
        'post-history': () => A.openSheet(`<h4>编辑历史</h4><div class="group">${ui.cell({ title: '12月9日 21:40 · 第 2 版', sub: '昨晚的外滩夜行路线太好玩了，第三个线索在老码头。下周五换北外滩线…', chev: false })}${ui.cell({ title: '12月9日 21:12 · 第 1 版', sub: '昨晚的外滩夜行路线太好玩了。', chev: false })}</div><div style="height:12px"></div>`, {}),
        'post-edit': (el) => {
          const card = el.closest('.clubs-a-post'); const p = card.querySelector('p');
          A.openSheet(`<h4>编辑动态</h4><div class="field"><textarea data-casf="pe" maxlength="500">${esc(p.textContent)}</textarea><div class="hint"><span>编辑记录将公开</span></div></div><div class="row pad" style="gap:10px"><button class="btn secondary" data-cas="pe-cancel">放弃</button><button class="btn primary" data-cas="pe-save">保存修改</button></div>`, {
            'pe-cancel': () => A.confirm({ title: '放弃本轮修改', ok: '确认放弃', cancel: '继续编辑', danger: true }, () => P.closeOverlays()),
            'pe-save': (b) => { const v = document.querySelector('[data-casf="pe"]').value.trim(); if (!v) { P.toast('内容不能为空'); return; } A.busy(b, 700, () => { p.textContent = v; P.closeOverlays(); P.toast('已保存'); }); },
          }, true);
        },
        'goto-notice': () => { const seg = root.querySelector('.clubs-a-tabs [data-p="0"]'); if (seg) seg.click(); const n = root.querySelector('[data-post="p3"]'); if (n) { n.scrollIntoView({ behavior: 'smooth', block: 'center' }); n.animate([{ boxShadow: '0 0 0 2px #FFD60A' }, { boxShadow: '0 0 0 0 transparent' }], { duration: 1400 }); } },
        sort: (el) => A.openSheet(`<h4>榜单排序</h4><div class="group">${sortKeys.map((k) => `<div class="cell" data-cas="sort" data-k="${k}"><div class="tx"><b>${k}</b></div>${(el.querySelector('[data-sortlabel]').textContent === k) ? I('check', 18) : ''}</div>`).join('')}</div><div style="height:12px"></div>`, {
          sort: (b) => { el.querySelector('[data-sortlabel]').textContent = b.dataset.k; P.closeOverlays(); const lb = root.querySelector('.clubs-a-lb'); if (lb) { lb.classList.remove('clubs-a-insert'); void lb.offsetWidth; lb.classList.add('clubs-a-insert'); } },
        }),
        fold: (el) => { const f = el.closest('.clubs-a-fold'); const open = !f.classList.contains('open'); root.querySelectorAll('.clubs-a-fold.open').forEach((o) => { if (o !== f) { o.classList.remove('open'); o.querySelector('.panel').hidden = true; } }); f.classList.toggle('open', open); f.querySelector('.panel').hidden = !open; el.setAttribute('aria-expanded', String(open)); },
        'apply-lead': (el) => { if (el.dataset.done) { coopSheet(); return; } el.classList.add('busy'); el.textContent = '提交中…'; setTimeout(() => { el.classList.remove('busy'); el.dataset.done = '1'; el.textContent = '查看申请'; P.toast('已申请带队，等待发布方确认'); }, 900); },
        scan: () => A.confirm({ title: '允许城瘾使用相机？', msg: '用于扫描玩家的核销码', ok: '允许' }, () => setTimeout(() => P.openSheet('clubs-a-scan'), 320)),
        'invite-merchant': () => { const f = root.querySelector('[data-fold="merchants"]'); if (f && !f.classList.contains('open')) f.querySelector('[data-ca="fold"]').click(); if (f) f.scrollIntoView({ behavior: 'smooth', block: 'start' }); P.haptic('light'); P.toast('选一家商家，进主页发起合作'); },
        'owner-primary': () => {
          P.haptic('medium');
          const stage = c.stage;
          if (stage === 'loading') return;
          if (stage === 'error') { P.nav.setState('owner'); return; }
          if (stage === 'publish') { P.openSheet('publish'); return; }
          // recruit / contract 在小程序里打开 merchantinfo。原型没有那一页,落到可对接商家。
          if (stage === 'invite' || stage === 'recruit' || stage === 'contract') {
            const f = root.querySelector('[data-fold="merchants"]');
            if (f && !f.classList.contains('open')) f.querySelector('[data-ca="fold"]').click();
            if (f) f.scrollIntoView({ behavior: 'smooth', block: 'start' });
            P.toast('选一家商家，进主页发起合作');
            return;
          }
          // run 的主按钮和旁边的「开一场」都进活动运营 (goEventOps / onOpenClubSession)。
          if (stage === 'run' || stage === 'execution') { P.nav.push('club-event-ops', { clubId: cl.id }); return; }
          if (stage === 'accepted') { P.nav.push('club-topic-detail', { topicId: 'a1', clubId: cl.id }); return; }
          if (stage === 'price') { P.nav.push('topic-pricing', { id: 'a1' }); return; }
          if (stage === 'pending') {
            const f = root.querySelector('[data-fold="sent"]');
            if (f && !f.classList.contains('open')) f.querySelector('[data-ca="fold"]').click();
            if (f) f.scrollIntoView({ behavior: 'smooth', block: 'start' });
            return;
          }
          if (stage === 'coop') {
            const f = root.querySelector('[data-fold="received"]');
            if (f && !f.classList.contains('open')) f.querySelector('[data-ca="fold"]').click();
            if (f) f.scrollIntoView({ behavior: 'smooth', block: 'start' });
            return;
          }
        },
        director: (el) => {
          P.haptic('light');
          const topicId = el.dataset.topic;
          const go = (activityId, pstate) => `<div class="cell" data-push="club-director" data-pstate="${pstate}" data-params='${esc(JSON.stringify({ clubId: cl.id, topicId, activityId }))}'><div class="tx"><b>${pstate === 'live' ? '今天 14:00 · 已开始' : '12月20日 19:30 · 未开始'}</b><span>${pstate === 'live' ? '12 人在场' : '还没有人到场'}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
          A.openSheet(`<h4>选择场次</h4><div class="small muted" style="margin:-6px 20px 12px;text-align:center">这个主题有多场活动，选一场进入导演台</div><div class="group">${go('s1', 'live')}${go('s2', 'not-started')}</div><div style="height:12px"></div>`, {});
        },
        coop: () => coopSheet(),
        'open-session': () => { P.haptic('medium'); P.nav.push('club-event-ops', { clubId: cl.id }); },
        'report-member': (el) => A.confirm({ title: '举报 ' + el.dataset.name + '？', msg: '向平台举报该成员，平台将尽快处理。', ok: '举报' }, () => P.toast('已举报')),
        ban: (el) => A.confirm({ title: '临时封禁 ' + el.dataset.name + '？', msg: '封禁 7 天：期间不能发帖、评论和报名本俱乐部活动。', ok: '封禁', danger: true }, () => P.toast('已封禁 7 天')),
        remove: (el) => A.confirm({ title: '移除 ' + el.dataset.name + '？', msg: '移除后对方需要重新加入，已报名不会自动退款。', ok: '移除', danger: true }, () => { const row = el.closest('.clubs-a-member'); row.classList.add('clubs-a-leaving'); setTimeout(() => row.remove(), 400); P.toast('已移除'); }),
        join: (el) => {
          if (cl.joinPolicy === 1) return applySheet(cl);
          el.classList.add('busy');
          setTimeout(() => {
            el.classList.remove('busy'); el.classList.add('done'); el.querySelector('[data-jl]').textContent = '已加入';
            setTimeout(() => { P.nav.setState('normal'); welcomeSheet(cl); }, 900);
          }, 800);
        },
        quit: () => quitSheet(cl),
        'ack-removed': (el) => { const b = el.closest('[data-removed]'); if (b) b.remove(); },
      });
      // merchant search filter (manage › 可对接商家)
      const ms = root.querySelector('[data-ca-filter="merchant"]');
      if (ms) ms.addEventListener('input', () => { const q = ms.value.trim(); let n = 0; root.querySelectorAll('[data-mname]').forEach((r) => { const hit = !q || r.dataset.mname.includes(q) || r.textContent.includes(q); r.hidden = !hit; if (hit) n++; }); root.querySelector('[data-mempty]').hidden = n > 0; });
      // enter = send in comment boxes
      root.addEventListener('keydown', (e) => { if (e.key === 'Enter' && e.target.closest('.clubs-a-cbar')) { e.preventDefault(); e.target.closest('.clubs-a-cbar').querySelector('[data-ca="cm-send"]').click(); } });
    },
    // 发布主题 is the mini-program choice sheet (城市定向 / 自由探索), then fabu with this club locked in.
    sheets: {
      publish: ({ state, params }) => {
        const c = ctxOf(state, params);
        const id = c.club.id;
        const row = (t, mode) => `<div class="cell" data-push="publish-topic" data-params='${esc(JSON.stringify({ clubId: id, id, mode }))}'><div class="tx"><b>${t}</b></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
        return `<h4>发布主题</h4><div class="group">${row('城市定向 · 顺序探索', '1')}${row('自由探索 · 全点开放', '2')}</div><div class="group-foot">发布后归属「${esc(c.club.name)}」</div><div style="height:12px"></div>`;
      },
    },
  });
  P.sheets['clubs-a-scan'] = ({ icon }) => `<h4>扫码核销</h4><div class="pad gap12" style="align-items:center;text-align:center"><div style="width:240px;height:240px;border-radius:22px;background:#111 url(assets/fe-night.jpg) center/cover;position:relative;overflow:hidden"><div style="position:absolute;left:20px;right:20px;height:2px;background:var(--green);top:50%;box-shadow:0 0 12px var(--green);animation:clubs-a-pulse 1.2s infinite"></div></div><div class="muted small">对准玩家出示的核销码</div><button class="btn primary" data-busy data-busy-then='{"push":"club-checkin","params":{"registrationId":"1"}}'>识别核销码</button><button class="btn secondary" data-close>取消</button></div>`;

  function coopSheet() {
    const rows = [['待你回应', '老码头咖啡 · 外滩夜行档案', '12月9日'], ['商家已接受', '葱油拌面铺 · 外滩夜行档案', '12月6日'], ['等待发布方确认', '城瘾官方 · 圣诞颂歌 · 城市夜游', '刚刚']];
    A.openSheet(`<h4>我的合作</h4><div class="group">${rows.map(([t, s, d], i) => `<div class="cell" data-cas="c" data-i="${i}"><div class="tx"><b>${t}</b><span>${s}</span></div><span class="val">${d}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`).join('')}</div><div class="group-foot">接受 / 拒绝在与商家的会话里处理</div><div style="height:12px"></div>`, {
      c: (b) => { P.closeOverlays(); P.nav.push('channel-chat', { name: rows[+b.dataset.i][1].split(' · ')[0] }); },
    }, true);
  }
  function applySheet(cl) {
    const err = (v) => (!v.trim() ? '请写一句申请说明' : v.trim().length > 60 ? '最多 60 字' : '');
    A.openSheet(`<h4>申请加入</h4><div class="small muted" style="margin:-6px 20px 12px;text-align:center">给主理人说一句吧，比如你是谁、想跟哪种局（必填，60 字内）。</div>
      <div class="field" data-jfield><textarea data-casf="jm" maxlength="80" placeholder="朋友推荐来的，想跟一次夜行" style="min-height:90px"></textarea><div class="hint"><span data-jerr></span><span data-jc>0/60</span></div></div>
      <div class="row pad" style="gap:10px"><button class="btn secondary" data-close>取消</button><button class="btn primary" data-cas="submit">提交申请</button></div>`, {
      input: (t) => { document.querySelector('[data-jc]').textContent = t.value.trim().length + '/60'; document.querySelector('[data-jfield]').classList.toggle('err', t.value.trim().length > 60); document.querySelector('[data-jerr]').textContent = t.value.trim().length > 60 ? '最多 60 字' : ''; },
      submit: (b) => {
        const v = document.querySelector('[data-casf="jm"]').value; const e = err(v);
        if (e) { document.querySelector('[data-jfield]').classList.add('err'); document.querySelector('[data-jerr]').textContent = e; return; }
        A.busy(b, 800, () => { P.closeOverlays(); P.nav.setState('pending'); setTimeout(() => P.openDialog({ title: '申请已提交', msg: '等待审核。通过后才能查看成员名单和使用成员功能。', cancel: false, ok: '好的', then: { close: '' } }), 320); });
      },
    });
  }
  function welcomeSheet(cl) {
    const items = [['bubble', '发帖文和大家聊', ''], ['calendar', '报名俱乐部的局', '成员优先报名、成员价 ¥58.00'], ['people', '认识成员、攒贡献', '']];
    A.openSheet(`<h4>欢迎加入「${esc(cl.name)}」</h4><div class="clubs-a-welcome">${cl.welcome ? `<div class="note"><small>主理人说</small>${esc(cl.welcome)}</div>` : ''}${items.map(([ic, t, s], i) => `<div class="it" style="animation-delay:${i * 60}ms"><span class="ic">${I(ic, 20)}</span><div><b>${t}</b>${s ? `<span>${s}</span>` : ''}</div></div>`).join('')}</div>
      <div class="row pad" style="gap:10px;margin-top:8px"><button class="btn secondary" data-close>知道了</button><button class="btn primary" data-cas="go-events">去看活动</button></div>`, {
      'go-events': () => { P.closeOverlays(); const b = document.querySelector('.screen:last-child .clubs-a-tabs [data-p="1"]'); if (b) b.click(); },
    });
  }
  function quitSheet(cl) {
    const rejoin = cl.joinPolicy === 1 ? '需要重新申请并等待主理人审核' : '点一下「加入」就能回来';
    A.openSheet(`<h4>退出「${esc(cl.name)}」？</h4><div class="small muted" style="margin:-6px 20px 14px;text-align:center">重新进来时，${rejoin}。</div>
      <div class="clubs-a-conseq"><div>${I('clubs-a-logout', 18)}你会被移出团群，看不到成员专属内容</div><div>${I('ticket', 18)}会员专属活动的报名资格立即失效，已付款项不随退出自动退回</div><div>${I('warn', 18)}此操作不可撤销，当前的成员身份与加入时间不会保留</div></div>
      <div class="pad gap8"><button class="btn danger" data-cas="quit">退出俱乐部</button><button class="btn secondary" data-cas="mute">只关掉群聊提醒</button><div class="tiny faint" style="text-align:center">留在俱乐部，但不再收到群消息推送</div></div>`, {
      quit: (b) => A.busy(b, 800, () => { P.closeOverlays(); P.nav.setState(cl.joinPolicy === 1 ? 'guest-review' : 'guest'); setTimeout(() => P.openDialog({ title: '已退出俱乐部', msg: '想回来的话，' + (cl.joinPolicy === 1 ? '重新提交申请即可' : '在俱乐部页点「加入」') + '。', cancel: false, ok: '知道了', then: { close: '' } }), 320); }),
      mute: () => { P.closeOverlays(); P.toast('已关闭群聊提醒'); },
    });
  }

  /* ---------------- 成员 (overview strip "+N" / 设置 › 成员管理) ---------------- */
  P.page({
    id: 'club-members', title: '成员', area: '俱乐部', route: '/pages/club/detail/index (设置 › 成员管理)',
    states: ['normal', 'manage', 'loading', 'error', 'empty', 'no-permission', 'offline'],
    nav: ({ state }) => ({ title: state === 'manage' ? '成员管理' : '查看成员', right: state === 'manage' ? [{ icon: 'plus', label: '邀请成员', on: { sheet: 'share' } }] : [] }),
    render: ({ state, params }) => {
      const cl = A.club(params);
      const c = { owner: state === 'manage', manage: state === 'manage', club: cl };
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'error') return ui.error({ title: '成员列表加载失败', label: '重新加载' });
      if (state === 'no-permission') return ui.noPermission({ title: '加入俱乐部后可查看成员', detail: cl.joinPolicy === 1 ? '通过审核后可看成员名单' : '加入后可看成员名单', action: { label: '去加入', on: { back: '' } } });
      if (state === 'empty') return ui.empty({ icon: 'people', title: '暂无成员', detail: '', action: { label: '邀请成员', on: { sheet: 'share' } } });
      return `${state === 'offline' ? ui.offline() : ''}<div class="searchf" style="margin:0 20px 12px">${I('search', 15)}<input placeholder="搜索成员昵称" aria-label="搜索成员" data-msearch></div>
        <div style="margin:4px 0 6px">${ui.seg(['全部 ' + cl.members, '管理员', '本月新加入'], 0, null, 'segmented')}</div>
        <div class="group" style="margin-top:10px" data-mlist>${A.members.map((m) => A.memberRow(m, c, state === 'manage')).join('')}</div>
        <div class="faint small" data-mnone hidden style="text-align:center;padding:24px">没有找到这位成员</div>
        <div class="group-foot">${state === 'manage' ? '封禁 7 天内不能发帖与报名' : ''}</div>`;
    },
    bind: (root, ctx) => {
      const filter = () => {
        const q = (root.querySelector('[data-msearch]') || {}).value || '';
        const chip = root.querySelector('[data-seg] button.sel'); const k = chip ? +chip.dataset.p : 0;
        let n = 0;
        root.querySelectorAll('[data-member]').forEach((r, i) => { const m = A.members[i]; const hit = (!q || r.dataset.member.includes(q)) && (k === 0 || (k === 1 && m && (m.role === 'admin' || m.role === 'owner')) || (k === 2 && m && /2026-1[12]/.test(m.join))); r.hidden = !hit; if (hit) n++; });
        const none = root.querySelector('[data-mnone]'); if (none) none.hidden = n > 0;
      };
      const s = root.querySelector('[data-msearch]'); if (s) s.addEventListener('input', filter);
      const ch = root.querySelector('[data-seg]'); if (ch) ch.addEventListener('click', () => setTimeout(filter));
      A.mount(root, null, {}, () => '', {
        'report-member': (el) => A.confirm({ title: '举报 ' + el.dataset.name + '？', msg: '向平台举报该成员，平台将尽快处理。', ok: '举报' }, () => P.toast('已举报')),
        ban: (el) => A.confirm({ title: '临时封禁 ' + el.dataset.name + '？', msg: '封禁 7 天：期间不能发帖、评论和报名本俱乐部活动。', ok: '封禁', danger: true }, () => { el.textContent = '已封禁'; el.disabled = true; P.toast('已封禁 7 天'); }),
        remove: (el) => A.confirm({ title: '移除 ' + el.dataset.name + '？', msg: '移除后对方需要重新加入，已报名不会自动退款。', ok: '移除', danger: true }, () => { const row = el.closest('.clubs-a-member'); row.classList.add('clubs-a-leaving'); setTimeout(() => row.remove(), 400); P.toast('已移除'); }),
      });
    },
  });
})(window.Proto);
