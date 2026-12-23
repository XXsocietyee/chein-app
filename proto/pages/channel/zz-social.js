/* Social completeness (gap #22/#25, ADA a11y): role editor, one reason-based report sheet everywhere, blocked users +
   DM/post privacy, "new message" in IM, poster from any share sheet, real notification settings links. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const CH = P.chan || {};
  const J = (o) => esc(JSON.stringify(o));
  const AREA = '频道与消息';
  const srv = (params) => (CH.convs && (CH.convs[(params && params.id) || (CH.dc && CH.dc.sel)] || CH.convs.c1)) || { name: '外滩夜行俱乐部', members: [] };

  /* ---------- 身份组编辑 (dc-roles rows and 新建身份组 land here) ---------- */
  const ROLE_COL = ['#FFB340', '#64A8FF', '#30D158', '#C7C7C7', '#BF5AF2', '#FF6961', '#5AC8FA'];
  const PERMS = [['view', '查看频道', '看到这些频道里的消息'], ['send', '发送消息', '在文字频道发言'], ['pin', '置顶消息', '把消息设为置顶'], ['event', '创建活动', '发布俱乐部活动和组队'], ['manage', '管理频道', '创建、编辑和删除频道'], ['mute', '禁言成员', '暂时阻止成员发言'], ['announce', '在 #公告 发言', '向全体成员发布公告']];
  const ROLE_DEF = { 群主: [1, 1, 1, 1, 1, 1, 1], 管理员: [1, 1, 1, 1, 1, 1, 1], 领队: [1, 1, 1, 1, 0, 0, 1], 成员: [1, 1, 0, 0, 0, 0, 0] };
  P.page({
    id: 'dc-role-edit', title: '身份组', area: AREA, route: null,
    states: ['normal', 'new', 'saving', 'owner-locked'],
    nav: ({ params }) => ({ title: params && params.cat ? params.cat + ' · 权限' : (params && params.role) || '新建身份组' }),
    render: ({ state, params }) => {
      const c = srv(params); const role = state === 'new' ? '' : (params && params.role) || '';
      const def = ROLE_DEF[role] || [1, 1, 0, 0, 0, 0, 0]; const locked = role === '群主' || state === 'owner-locked';
      const col = ROLE_COL[Math.max(0, Object.keys(ROLE_DEF).indexOf(role))] || ROLE_COL[4];
      const who = (c.members || []).slice(0, role === '成员' ? 4 : 2);
      const F = CH.f;
      return `<div class="r3e-ctx">${esc(c.name)}</div>
        ${params && params.cat ? '' : F.sec(F.input({ attrs: 'data-dre-name', value: role, ph: '例如：摄影组', max: 16, label: '身份组名称', disabled: locked }) + `<div class="dre-col" role="radiogroup" aria-label="身份组颜色">${ROLE_COL.map((x) => `<button role="radio" aria-checked="${x === col}" aria-label="颜色 ${x}" class="${x === col ? 'sel' : ''}" style="--c:${x}" data-dre-col="${x}"></button>`).join('')}</div>`, { h: '名称与颜色' })}
        <div class="group-title">权限</div><div class="group">${PERMS.map(([k, t, d], i) => ui.cell({ title: t, sub: d, toggle: !!def[i] }).replace('class="toggle', locked ? 'disabled class="toggle' : 'class="toggle')).join('')}</div>
        ${locked ? '<div class="group-foot">群主拥有全部权限</div>' : ''}
        ${params && params.cat ? '' : `<div class="group-title">成员 · ${who.length}</div><div class="group">${who.map((m) => { const nm = (CH.person ? CH.person(m).name : m) || m; return ui.cell({ title: nm, on: { asheet: { title: nm, items: [{ t: '查看主页', chanact: 'profile', chanarg: m }, { t: '移出身份组', destructive: true, dialog: { title: '把 ' + nm + ' 移出身份组？', ok: '移出', danger: true, then: { toast: '已移出' } } }] } } }); }).join('')}${ui.cell({ icon: 'plus', title: '添加成员', on: { toast: '选择成员' } })}</div>`}
        ${locked ? '' : `<div class="cta"><button class="btn primary${state === 'saving' ? ' busy' : ''}" data-busy data-busy-then='{"back":""}'>${state === 'saving' ? '' : '保存'}</button></div>`}
        ${role && !locked && !(params && params.cat) ? `<div class="pad" style="margin:4px 0 30px"><button class="btn danger" data-dialog='${J({ title: '删除身份组「' + role + '」？', msg: '成员会回到「成员」身份组。', ok: '删除', danger: true, then: { back: '' } })}'>删除身份组</button></div>` : ''}`;
    },
    bind: (root) => { root.querySelectorAll('[data-dre-col]').forEach((b) => b.addEventListener('click', () => root.querySelectorAll('[data-dre-col]').forEach((x) => { x.classList.toggle('sel', x === b); x.setAttribute('aria-checked', String(x === b)); }))); },
  });

  /* ---------- 举报: one reason-based sheet everywhere ---------- */
  const REASONS = [['spam', '垃圾广告或引流', '推广、刷屏、诱导加群'], ['abuse', '辱骂或人身攻击', '侮辱、威胁、骚扰'], ['sex', '色情或低俗', '不适合公开展示的内容'], ['fraud', '诈骗或虚假信息', '假活动、假票、索要钱款'], ['danger', '危险行为', '鼓励危险路线或违规进入场所'], ['ip', '侵犯版权或隐私', '盗用照片、泄露他人信息'], ['other', '其他', '写下具体原因']];
  let rep = { what: '内容', who: '' };
  P.sheets = P.sheets || {};
  P.sheets['report-reasons'] = () => `<h4>举报${esc(rep.what)}</h4><div class="rr-sub">24 小时内处理</div>
    <div class="group" style="margin-top:8px">${REASONS.map(([k, t, d], i) => `<label class="cell rr-row"><div class="tx"><b>${t}</b><span>${d}</span></div><input type="radio" name="rr" value="${k}" aria-label="${t}"></label>`).join('')}</div>
    <label class="field" style="margin-top:12px"><textarea data-rr-note rows="2" placeholder="补充说明（选填）" aria-label="补充说明"></textarea></label>
    ${rep.who ? `<div class="group">${ui.cell({ title: '同时拉黑 ' + rep.who, toggle: false })}</div>` : ''}
    <div class="pad" style="margin-top:14px"><button class="btn primary" data-rr-send disabled>提交举报</button><div class="tiny muted" data-rr-hint style="text-align:center;margin-top:8px">先选择一个原因</div></div>`;
  // AUDIT-5 P0-2: nothing is preselected; 提交举报 (and the header ✓ that mirrors it) stays disabled until a reason is picked
  document.addEventListener('change', (e) => {
    const r = e.target.closest && e.target.closest('input[name="rr"]'); if (!r) return;
    const sh = r.closest('.sheet'); const btn = sh && sh.querySelector('[data-rr-send]'); if (btn) btn.disabled = false;
    const h = sh && sh.querySelector('[data-rr-hint]'); if (h) h.hidden = true;
    if (P.haptic) P.haptic('selection');
  });
  P.report = (what, who) => { rep = { what: what || '内容', who: who || '' }; P.closeOverlays(); setTimeout(() => P.openSheet('report-reasons'), 60); };
  document.addEventListener('click', (e) => {
    const b = e.target.closest('.asheet button,[data-push="report"]');
    if (b && (/^举报/.test((b.textContent || '').trim()) || b.dataset.push === 'report')) {
      e.stopPropagation(); e.preventDefault();
      const t = (b.textContent || '').trim(); const what = t.replace(/^举报/, '') || ({ post: '帖文', user: '用户', activity: '活动', club: '俱乐部', message: '消息' }[(() => { try { return JSON.parse(b.dataset.params || '{}').kind; } catch (_) { return ''; } })()] || '内容');
      P.report(what);
      return;
    }
    const s = e.target.closest('[data-rr-send]');
    if (s && s.disabled) return;
    if (s) { s.classList.add('busy'); const blk = s.closest('.sheet').querySelector('.toggle.on'); setTimeout(() => { P.closeOverlays(); P.toast(blk ? '已举报并拉黑' : '已提交举报，处理结果会通知你'); }, 700); }
  }, true);

  /* ---------- 黑名单 + 私信与帖文隐私 ---------- */
  const BLOCKED = [{ n: '刷屏的小号', s: '12月3日 · 来自 #闲聊', c: '#7A3A3A' }, { n: '路线黄牛', s: '11月20日 · 来自私信', c: '#3A4C7A' }];
  P.page({
    id: 'blocked-users', title: '黑名单', area: '我的', route: null,
    states: ['normal', 'empty'],
    render: ({ state }) => (state === 'empty' || !BLOCKED.length)
      ? ui.empty({ icon: 'lock', title: '黑名单是空的' })
      : `<div class="group-title">已拉黑 ${BLOCKED.length} 人</div><div class="group">${BLOCKED.map((b, i) => `<div class="cell" role="group" aria-label="${esc(b.n)}" style="min-height:68px"><span class="lav" style="width:44px;height:44px;color:#fff;border-radius:50%;background:${b.c};display:grid;place-items:center;font:700 15px var(--sysd);flex:0 0 auto">${esc(b.n[0])}</span><div class="tx"><b>${esc(b.n)}</b><span>${esc(b.s)}</span></div><button class="btn secondary small" data-unblock="${i}">移出</button></div>`).join('')}</div><div class="group-foot">对方无法私信、评论或看到你的动态</div>`,
    bind: (root) => root.querySelectorAll('[data-unblock]').forEach((b) => b.addEventListener('click', () => { BLOCKED.splice(+b.dataset.unblock, 1); P.toast('已移出黑名单'); P.nav.setState('normal'); })),
  });
  P.page({
    id: 'social-privacy', title: '私信与帖文隐私', area: '我的', route: null,
    states: ['normal'],
    render: () => `${CH.f.sec(['所有人', '我关注的人', '同俱乐部成员', '不允许'].map((t, i) => CH.f.pick({ t, on: i === 2, attrs: 'data-group="dmp"' }).replace('r3e-pick', 'r3e-pick noic')).join(''), { h: '谁可以私信我' })}
      <div class="group-title">帖文</div><div class="group">${ui.cell({ title: '谁能评论我的帖文', value: '所有人', on: { asheet: { title: '谁能评论', items: ['所有人', '我关注的人', '关闭评论'].map((t) => ({ t, toast: '评论权限：' + t })) } } })}${ui.cell({ title: '在帖文里显示我的城市', toggle: true })}${ui.cell({ title: '允许别人改编我的玩法', sub: '注明出处', toggle: true })}</div>
      <div class="group-title">漫游</div><div class="group">${ui.cell({ title: '在地图上显示我的状态', sub: '关闭后打卡匿名', toggle: true })}${ui.cell({ title: '附近的人可以看到我', toggle: false })}</div>
      <div style="height:28px"></div><div class="group">${ui.cell({ icon: 'lock', title: '黑名单', value: String(BLOCKED.length), on: { push: 'blocked-users' } })}</div>`,
  });

  /* ---------- IM: 新消息 ---------- */
  P.page({
    id: 'im-new', title: '新消息', area: AREA, route: null,
    states: ['normal', 'empty'],
    render: ({ state }) => {
      const people = state === 'empty' ? [] : [['阿柚', '外滩夜行俱乐部', 'assets/member/memoji-2.webp', 'you'], ['林野', '常一起走', 'assets/member/memoji-1.webp', 'lin'], ['老周', '外滩夜行俱乐部 · 群主', 'assets/member/memoji-3.webp', 'host'], ['小北', '杭州', 'assets/avatar.jpg', 'bei']];
 return `<div class="searchf" style="margin:0 20px 12px">${I('search', 16)}<input placeholder="搜索好友或俱乐部成员" aria-label="搜索联系人" data-imn-q></div>
        <div class="group">${ui.cell({ icon: 'people', title: '新建群聊', on: { push: 'channel-create' } })}${ui.cell({ icon: 'qr', title: '扫码添加好友', on: { push: 'scan-entry' } })}</div>
        <div class="group-title">好友</div>${people.length ? `<div class="group" data-imn-list>${people.map(([n, s, a, id]) => `<div class="cell" style="min-height:64px" data-push="im-chat" data-params='${J({ id })}' role="button" aria-label="给 ${n} 发消息"><img class="avatar" src="${a}" width="44" height="44" alt=""><div class="tx"><b>${n}</b><span>${s}</span></div></div>`).join('')}</div>` : ui.empty({ icon: 'person', title: '还没有好友', action: { label: '去俱乐部', on: { tab: 'clubs' } } })}`;
    },
    bind: (root) => { const q = root.querySelector('[data-imn-q]'); if (q) q.addEventListener('input', () => root.querySelectorAll('[data-imn-list] .cell').forEach((c) => { c.hidden = q.value && !c.textContent.includes(q.value); })); },
  });

  /* ---------- runtime patches (after every page registered) ---------- */
  const start = P.start;
  P.start = function () {
    const im = P.pages['im-list'];
    if (im && im.nav && !im._imNew) { im._imNew = true; const n = im.nav; im.nav = Object.assign({}, n, { right: [{ icon: 'pencil', label: '新消息', on: { push: 'im-new' } }].concat(n.right || []) }); }
    const dn = P.pages['dc-notify'];
    if (dn) dn.nav = { right: [{ icon: 'gear', label: '通知设置', on: { push: 'notify-settings' } }] };
    return start.apply(this, arguments);
  };
  // "生成海报" anywhere (global share sheet) → a real poster built from the page the player is on
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-toast="生成海报"]'); if (!b || !P.poster) return;
    e.stopPropagation(); e.preventDefault();
    const scr = document.querySelector('#stack > .screen:last-child'); const id = scr && scr.dataset.page;
    const title = (scr && (scr.querySelector('[data-hero-title]') || scr.querySelector('.lt') || scr.querySelector('.nav .t')) || {}).textContent || '城瘾';
    const kind = /topic|template/.test(id) ? 'topic' : /post/.test(id) ? 'post' : /club/.test(id) ? 'club' : /roam|journey|recap/.test(id) ? 'roam' : 'topic';
    const img = scr && (scr.querySelector('.pcard,[style*="background-image"]') || {}).style;
    const m = img && img.backgroundImage && img.backgroundImage.match(/url\(["']?(.*?)["']?\)/);
    P.closeOverlays(); setTimeout(() => P.poster({ kind, title: title.trim(), sub: '城瘾 · 上海', img: m ? m[1] : 'assets/fe-night.jpg', route: kind === 'topic' || kind === 'roam', stats: kind === 'topic' ? [['3', '章'], ['6', '站'], ['3.2', '公里']] : null }), 300);
  }, true);

  const css = `.dre-col{display:flex;gap:12px;padding:12px 16px 14px;flex-wrap:wrap}
.dre-col button{width:34px;height:34px;border-radius:50%;border:3px solid transparent;background:var(--c);cursor:pointer}
.dre-col button{width:30px;height:30px}.dre-col button.sel{box-shadow:0 0 0 2px var(--r3-card,#1C1C1E),0 0 0 4px var(--ink)}
.rr-sub{margin:-8px 16px 0;text-align:center;color:var(--ink3);font-size:13px}
.rr-row input,.cell input[type=radio]{width:22px;height:22px;accent-color:var(--r3-accent,#0A84FF);flex:0 0 auto}
.toggle[disabled]{opacity:.45;pointer-events:none}`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
})(window.Proto);
