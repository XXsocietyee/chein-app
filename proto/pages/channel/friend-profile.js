/* Lane proto-channel · friend-profile (/pages/userinfo/userinfo) — another player's public profile (cy-profile viewer="other"). */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan;

  P.page({
    id: 'friend-profile', title: '主页', area: '频道与消息', route: '/pages/userinfo/userinfo',
    states: ['normal', 'empty', 'loading', 'following', 'blocked', 'missing', 'signed-out', 'error'],
    refs: { normal: 'A42-userinfo-other', empty: 'A42-userinfo-other' },
    nav: { title: '主页', clear: true },
    sheets: {
      avatar: (ctx) => { const p = CH.person(ctx.params.id || 'you'); return `<h4>${esc(p.name)}</h4><div class="pad" style="display:grid;place-items:center;padding-bottom:12px">${p.avatar ? `<img src="${p.avatar}" alt="" style="width:220px;height:220px;border-radius:50%;object-fit:cover">` : `<span style="width:220px;height:220px;border-radius:50%;background:${p.color};display:grid;place-items:center;font:700 90px var(--sysd)">${esc(p.letter)}</span>`}</div>`; },
    },
    render: (ctx) => {
      const { state, params } = ctx;
      if (state === 'missing') return `<div class="lt">个人主页</div>${ui.empty({ icon: 'warn', title: '链接参数不完整', detail: '没有找到这位玩家', action: { label: '返回', on: { back: '' } } })}`;
      if (state === 'loading') return ui.skeleton('profile');
      /* State gap (account area): the player's profile request failed (network or server). */
      if (state === 'error') return `<div class="lt">个人主页</div>${ui.error({ title: '主页加载失败', detail: '网络开小差了，请稍后重试' })}`;
      const k = params.id || 'you';
      const p = CH.person(k);
      const st = CH.follow = CH.follow || {};
      const following = state === 'following' || (state !== 'normal' && state !== 'empty' ? false : !!st[k]);
      const blocked = state === 'blocked';
      const so = state === 'signed-out';
      const empty = state === 'empty';
      const posts = empty ? [] : P.data.posts.filter((x) => (p.posts || []).includes(x.id) || x.who === p.name);
      const hero = p.avatar || 'assets/shanghai-slice.jpg';
      const postsHtml = posts.length
        ? posts.map((x) => `<div class="card" style="margin:0 16px 12px" data-push="post-detail" data-params='${esc(JSON.stringify({ id: x.id }))}'><div class="tiny faint" style="margin-bottom:6px">${esc(x.where)} · ${esc(x.when)}</div><p style="margin:0 0 10px">${esc(x.text)}</p>${x.img ? `<div class="pcard" style="height:150px;background-image:url(${x.img})"></div>` : ''}<div class="row" style="margin-top:10px;gap:18px;color:var(--ink2);font-size:13px">${I('heart-o', 16)} ${x.likes}<span style="margin-left:12px">${I('comment', 16)} ${x.comments}</span></div></div>`).join('')
        : `<div style="text-align:center;font:600 15px var(--sys);padding:36px 0">还没有帖文</div>`;
      const achv = empty ? '<div style="text-align:center;font:600 15px var(--sys);padding:36px 0">还没有成就</div>' : `<div style="height:14px"></div><div class="group">${ui.cell({ icon: 'medal', title: '城市点亮 8%', sub: p.city + ' · 已点亮 21 个街区', on: { toast: '仅本人可查看详细点亮地图' } })}${ui.cell({ icon: 'star', title: '徽章', sub: '已获得 4 枚', on: { sheet: 'badgesOther' } })}</div>`;
      const about = `<div style="height:14px"></div><div class="group">${ui.cell({ title: '个人简介', sub: p.bio || '这个人很懒，什么都没写', chev: false, on: {} })}${ui.cell({ title: '常驻城市', value: p.city || '上海', chev: false, on: {} })}${ui.cell({ title: '加入城瘾', value: '2025年3月', chev: false, on: {} })}</div>`;
      return `<div class="channel-pf-hero" style="background-image:url(${hero})"></div><div class="channel-pf-fade"></div><div class="channel-pf">
        <div class="id"><div class="ring" data-sheet="avatar" role="button" aria-label="查看头像">${p.avatar ? `<img src="${p.avatar}" alt="">` : `<span style="display:grid;place-items:center;width:100%;height:100%;border-radius:50%;background:${p.color};font:700 28px var(--sysd);border:2px solid var(--bg)">${esc(p.letter)}</span>`}<i class="${blocked ? 'off' : ''}"></i></div><div class="nm"><b>${esc(p.name)}</b><span>${esc(empty ? 'Lv.1 城市探索者' : p.level || 'Lv.1 城市探索者')}</span><small>${I('compass', 13)}${esc(p.city || '上海')}</small></div></div>
        <div class="stats"><div data-push="follow-list" data-params='{"tab":0}'><b>${empty ? 0 : p.following}</b><span>关注</span></div><div data-push="follow-list" data-params='{"tab":1}'><b data-fans>${empty ? 0 : p.fans + (following ? 1 : 0)}</b><span>粉丝</span></div></div>
        ${blocked ? `<div class="banner err">${I('lock', 16)}你已拉黑对方 <button class="link" style="margin-left:auto" data-dialog='{"title":"解除拉黑？","ok":"解除","then":{"state":"normal"}}'>解除</button></div>` : ''}
        <div class="acts"><button class="btn primary${following ? ' on' : ''}" ${so ? 'data-push="login"' : blocked ? 'data-toast="已拉黑，无法关注"' : CH.act('pfFollow', k)} data-follow>${following ? `${I('check', 18)}已关注` : '关注'}</button><button class="sq" ${CH.act('pfMore', { k, blocked, so })} aria-label="更多">${I('ellipsis', 20)}</button></div>
        ${ui.seg(['帖文', '成就', '关于'], 0, 'pft')}
        <div style="height:14px"></div>
        ${ui.pane('pft', 0, postsHtml)}${ui.pane('pft', 1, achv)}${ui.pane('pft', 2, about)}
        <div style="height:40px"></div></div>`;
    },
  });
  P.pages['friend-profile'].sheets.badgesOther = () => `<h4>TA 的徽章</h4><div style="display:grid;grid-template-columns:repeat(4,1fr);gap:12px;padding:0 16px 10px">${['夜行者', '胶片人', '寻味家', '初次漫游'].map((b, i) => `<button style="border:0;background:none;color:inherit;display:flex;flex-direction:column;align-items:center;gap:6px;cursor:pointer" data-push="badge-3d" data-params='{"n":"${b}"}' aria-label="${b} · 已获得，查看徽章"><span style="width:56px;height:56px;border-radius:16px;display:grid;place-items:center;background:${['#2F5E3A', '#3A4C7A', '#8D5A2B', '#5E5CE6'][i]}">${I('medal', 26)}</span><span class="tiny">${b}</span></button>`).join('')}</div>`;

  CH.acts.pfFollow = (k, el) => {
    CH.follow = CH.follow || {};
    const on = !el.classList.contains('on');
    if (!on) return P.openDialog({ title: '不再关注 ' + CH.person(k).name + '？', ok: '不再关注', danger: true, then: { chanact: 'pfUnfollow', chanarg: k } });
    CH.follow[k] = true;
    el.classList.add('on'); el.innerHTML = `${I('check', 18)}已关注`;
    const f = CH.top().querySelector('[data-fans]'); if (f) f.textContent = Number(f.textContent) + 1;
    P.toast('已关注');
  };
  CH.acts.pfUnfollow = (k) => {
    CH.follow[k] = false;
    const top = CH.top(); const el = top.querySelector('[data-follow]');
    if (el) { el.classList.remove('on'); el.textContent = '关注'; }
    const f = top.querySelector('[data-fans]'); if (f) f.textContent = Math.max(0, Number(f.textContent) - 1);
    P.toast('已取消关注');
  };
  CH.acts.pfMore = (a) => {
    if (a.so) return P.nav.push('login');
    P.openActionSheet({ items: [{ t: '发私信', push: 'im-chat', params: { peer: a.k } }, { t: '分享主页', sheet: 'share' }, { t: '举报', push: 'report' }, a.blocked ? { t: '解除拉黑', dialog: { title: '解除拉黑？', ok: '解除', then: { state: 'normal' } } } : { t: '拉黑', destructive: true, dialog: { title: '拉黑 ' + CH.person(a.k).name + '？', msg: '拉黑后对方无法关注你、给你发消息，也看不到你的动态。', ok: '拉黑', danger: true, then: { state: 'blocked' } } }] });
  };
})(window.Proto);
