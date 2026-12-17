/* Lane roam-journey · /subpackageJourney: 本局战报, 推荐/赠送/同行落地, 开局大厅, 邀请与收益, 结算四步, 圣诞寻树选城 + 城市路线. */
(function (P) {
  'use strict';
  const RJ = P.rj, I = P.icon, esc = P.esc, ui = P.ui, X = RJ.X;
  const AREA = '旅程';
  const row = (b, v, o) => `<div class="cell"${o && o.on ? ui.attrs(o.on) : ''}><div class="tx"><b>${esc(b)}</b>${o && o.s ? `<span>${esc(o.s)}</span>` : ''}</div>${v != null ? `<span class="val"${o && o.strong ? ' style="color:var(--ink);font-weight:600"' : ''}${o && o.danger ? ' style="color:var(--red)"' : ''}>${esc(v)}</span>` : ''}${o && o.on ? P.icon('chev', 14).replace('<svg', '<svg class="chev"') : ''}</div>`;
  const ctitle = (t) => `<div style="text-align:center;font:700 24px var(--sysd);margin:4px 16px 14px">${esc(t)}</div>`;
  // MP jn-state: centred icon + title + optional CTA
  const jstate = (icon, title, cta, on) => `<div class="§center" style="min-height:520px;justify-content:center;gap:14px"><span class="state-box" style="border:0;margin:0;padding:0"><span class="ico">${I(icon, 28)}</span></span><b style="font:700 20px var(--sysd)">${esc(title)}</b>${cta ? `<button class="btn primary" style="width:auto;padding:0 26px;height:44px"${ui.attrs(on)}>${esc(cta)}</button>` : ''}</div>`;

  /* ---------- rank board (rank-board component): 全体 / 队内 + podium + rows + 我 ---------- */
  const PEOPLE = [['阿柚', 980, 0], ['小北', 940, 1], ['探索者', 905, 2, 1], ['Momo', 870, 0], ['老周', 820, 1], ['Kiki', 790, 2], ['大熊', 760, 0]];
  const podium = (list) => { const [a, b, c] = list; const col = (p, n, h, ring) => `<div class="§center" style="gap:6px;flex:1;padding:0"><img src="${RJ.memoji[p[2]]}" alt="" width="${n === 1 ? 72 : 58}" height="${n === 1 ? 72 : 58}" style="border-radius:50%;background:#fff;box-shadow:0 0 0 3px ${ring}"><b class="small">${esc(p[0])}</b><span class="tiny muted">${p[1]} 分</span><div style="width:100%;height:${h}px;border-radius:12px 12px 0 0;background:linear-gradient(${ring}66,transparent);display:grid;place-items:center;font:900 italic 26px var(--sysd)">${n}</div></div>`; return `<div class="row" style="align-items:flex-end;gap:8px;margin:10px 0 14px">${col(b, 2, 70, '#C7C7C7')}${col(a, 1, 100, '#FFD60A')}${col(c, 3, 54, '#C98A4B')}</div>`; };
  RJ.rankBoard = (empty) => empty ? RJ.empty('榜单还没有人', '完成这一局就能上榜', '', null, 'medal') : `${ui.seg(['全体', '队内'], 0, 'rk')}${ui.pane('rk', 0, `${podium(PEOPLE)}<div class="group" style="margin:0">${PEOPLE.slice(3).map((p, i) => `<div class="cell" data-push="friend-profile"><span style="width:22px;color:var(--ink3);font-weight:700">${i + 4}</span><img src="${RJ.memoji[p[2]]}" alt="" width="34" height="34" style="border-radius:50%;background:#fff"><div class="tx"><b>${esc(p[0])}</b></div><span class="val">${p[1]}</span></div>`).join('')}</div><div class="cell" style="margin-top:10px;border-radius:12px;background:rgba(255,255,255,.08)"><span style="width:22px;font-weight:700">3</span><img src="${RJ.memoji[2]}" alt="" width="34" height="34" style="border-radius:50%;background:#fff"><div class="tx"><b>探索者 <span class="chip" style="background:#FFD60A;color:#000">我</span></b></div><span class="val" style="color:#FFD60A">905</span></div>`)}${ui.pane('rk', 1, `<div style="height:10px"></div><div class="group" style="margin:0">${PEOPLE.slice(0, 3).map((p, i) => `<div class="cell" data-push="friend-profile"><span style="width:22px;font-weight:700">${i + 1}</span><img src="${RJ.memoji[p[2]]}" alt="" width="34" height="34" style="border-radius:50%;background:#fff"><div class="tx"><b>${esc(p[0])}</b><span>外滩夜行小队</span></div><span class="val">${p[1]}</span></div>`).join('')}</div>`)}`;

  /* ======================= journey-report ======================= */
  RJ.page({
    id: 'journey-report', title: '本局战报', area: AREA, route: '/subpackageJourney/pages/report/index',
    states: ['normal', 'in-progress', 'legacy', 'loading', 'missing-param', 'signed-out', 'gone', 'no-permission', 'error', 'memory-loading', 'memory-empty', 'memory-fail'],
    refs: { 'missing-param': 'F309-journey-report-missing-param' },
    render: ({ state }) => {
      const t = ctitle(state === 'legacy' ? '主题记录' : '本局战报');
      const st = { loading: ['clock', '加载中'], 'missing-param': ['route', '链接已失效', '返回', { back: '' }], 'signed-out': ['person', '登录后查看战报', '登录', { push: 'login' }], gone: ['route', '这一局不存在或无权查看'], 'no-permission': ['lock', '暂时不能查看'], error: ['warn', '战报暂未加载', '重新加载', { busy: '', 'busy-then': { state: 'normal' } }] }[state];
      if (st) return t + (state === 'loading' ? `<div class="§center" style="min-height:480px;justify-content:center"><span class="btn busy" style="background:none"></span><span class="muted">加载中</span></div>` : jstate(st[0], st[1], st[2], st[3]));
      const prog = state === 'in-progress';
      return `${t}<div class="§jnhead"><span class="small muted">外滩夜行 · 12月10日</span><span class="§jnpill${prog ? '' : ' win'}">${prog ? '进行中' : '已通关'}</span></div>
        <div class="§jngrid"><div><b>${prog ? '3/6' : '6/6'}</b><span>完成节点</span></div><div><b${prog ? ' style="color:var(--ink3)"' : ''}>${prog ? '—' : '1:42'}</b><span>用时</span></div><div><b>${prog ? '420' : '905'}</b><span>解谜分</span></div></div>
        <div style="height:10px"></div><div class="group">${row('名次', prog ? '—' : '第 3 名', { s: prog ? '' : '共 128 人', strong: !prog, on: { sheet: 'rank' } })}${row('提示扣减', '−30 分')}${state === 'legacy' ? '' : row('主题背包', '2 件道具 · 1 张券')}${state === 'legacy' ? '' : row('本局回忆', null, { on: { sheet: 'memory' } })}${row('同行席位', null, { on: { push: 'journey-seats' } })}</div>
        <div class="group-title">节点</div><div class="group">${['老码头', '外滩源', '老门柱', '河畔咖啡', '巷口豆浆', '十六铺'].slice(0, prog ? 3 : 6).map((n, i) => `<div class="cell"${i < 2 ? ' data-sheet="nodephoto"' : ''}>${i < 2 ? `<img src="${RJ.covers[i]}" alt="" style="width:44px;height:44px;border-radius:8px;object-fit:cover">` : ''}<div class="tx"><b>${n}</b><span>${['解谜', '拍照', '观察', '到店', '解谜', '终点'][i]}</span></div><span class="val">+${[180, 150, 120, 160, 145, 150][i]}</span></div>`).join('')}</div>
        <div class="spacer"></div>
        <div class="cta">${prog ? '<button class="btn secondary" data-busy data-busy-then=\'{"toast":"已是最新结果"}\'>刷新结果</button>' : '<button class="btn secondary" style="flex:1" data-push="journey-settle">结算</button><button class="btn primary" style="flex:1" data-sheet="share">分享</button>'}</div>`;
    },
    sheets: {
      rank: () => ({ html: `<h4>榜单</h4><div class="pad">${RJ.rankBoard()}</div>` }),
      memory: (ctx) => {
        if (ctx.state === 'memory-loading') return `<h4>本局回忆</h4><div class="pad">${ui.skeleton('list')}</div>`;
        if (ctx.state === 'memory-fail') return `<h4>本局回忆</h4><div class="pad" style="text-align:center"><b>回忆暂未加载</b><button class="btn primary" style="margin-top:16px" data-busy data-busy-then='{"state":"normal"}'>重试</button></div>`;
        if (ctx.state === 'memory-empty') return `<h4>本局回忆</h4><div class="pad" style="text-align:center;padding:28px 16px"><b>这一局还没有回忆</b></div>`;
        return `<h4>本局回忆</h4><div class="pad"><div class="small muted" style="margin-bottom:12px">探索者 · 阿柚 · 小北</div>${[['12月10日', '老码头', '19:32', '第一条线索藏在缆桩下。', RJ.covers[0]], ['', '外滩源', '19:58', '拍到了钟楼亮灯。', ''], ['', '河畔咖啡', '20:40', '', RJ.covers[2]]].map(([d, n, t, x, pic]) => `${d ? `<div class="tiny faint" style="margin:6px 0">${d}</div>` : ''}<div class="row" style="align-items:flex-start;gap:12px;margin-bottom:14px"><span style="width:10px;height:10px;border-radius:5px;background:#FFD60A;margin-top:6px;flex:0 0 auto"></span><div style="flex:1"><div class="between"><b>${n}</b><span class="tiny faint">${t}</span></div>${x ? `<div class="small muted">${x}</div>` : ''}${pic ? `<img src="${pic}" alt="" style="width:100%;height:130px;object-fit:cover;border-radius:12px;margin-top:8px">` : ''}</div></div>`).join('')}</div>`;
      },
      nodephoto: () => `<div class="pad"><img src="${RJ.covers[0]}" alt="节点照片" style="width:100%;border-radius:16px"><button class="btn secondary" style="margin-top:12px" data-close>关闭</button></div>`,
    },
    bind: (root, ctx) => { if (ctx.state === 'memory-loading' || ctx.state === 'memory-empty' || ctx.state === 'memory-fail') setTimeout(() => { if (RJ.alive(root)) P.openSheet('memory'); }, 80); },
  });

  /* ======================= journey-landing ======================= */
  const tilesHtml = (sel) => `<div class="§mtiles" data-pickgroup>${[['people', '一起玩', '同一张地图，分头找线索', 1], ['route', '各玩各的', '各自一条路线，终点会合', 1], ['flag', '竞速', '人数不足 3 人', 0]].map(([ic, n, s, ok], i) => `<div class="§mtile${i === sel ? ' on' : ''}${ok ? '' : ' off'}" style="animation-delay:${i * 0.09 + 0.12}s" data-rjact="mode" data-i="${i}">${I(ic, 22)}<b>${n}</b><span>${s}</span></div>`).join('')}</div>`;
  const RULES = [[['同一张地图', 1], ['线索共享', 1], ['分数合计', 1]], [['各自路线', 1], ['终点会合', 1], ['分数各算', 0]]];
  RJ.act('mode', (t) => { if (t.classList.contains('off')) return; const g = t.closest('[data-pickgroup]'); g.querySelectorAll('[data-rjact="mode"]').forEach((x) => x.classList.toggle('on', x === t)); const r = t.closest('.screen').querySelector('[data-h="rules"]'); if (r) r.innerHTML = X((RULES[+t.dataset.i] || []).map(([k, on], i) => `<div class="§rule §rise" style="animation-delay:${i * 0.06}s"><i class="${on ? 'on' : ''}"></i>${k}<span>${on ? '开' : '关'}</span></div>`).join('')); });
  RJ.page({
    id: 'journey-landing', title: '同行邀请', area: AREA, route: '/subpackageJourney/pages/landing/index',
    // signed-out / full: owner review pending (state-gap lane, play) — an invite link opened by a guest, or after every seat went
    states: ['normal', 'claimed', 'gift', 'gift-claimed', 'loading', 'missing-param', 'error', 'expired', 'signed-out', 'gift-signed-out', 'full', 'pending', 'claim-fail', 'closed'],
    refs: { 'missing-param': 'F310-journey-landing-missing-param' },
    render: ({ state }) => {
      const st = { loading: ['加载中'], 'missing-param': ['链接已失效', '返回', { back: '' }], error: ['链接暂未读取', '重试', { busy: '', 'busy-then': { state: 'normal' } }], expired: ['邀请已过期'], 'gift-claimed': ['礼物已被领取', '先逛逛', { tab: 'home' }], 'signed-out': ['登录后领取同行席位', '登录', { push: 'login' }, '阿柚给你留了一席，登录后回到这里领取', 'person'], 'gift-signed-out': ['登录后领取礼物', '登录', { push: 'login' }, '登录后回到这里领取', 'gift'], full: ['席位已经领完了', '先逛逛', { tab: 'home' }, '这一局的同行席位都有人了，可以请阿柚再开一局', 'people'] }[state];
      if (st) return ctitle('') + (state === 'loading' ? ui.skeleton('profile') : RJ.empty(st[0], st[3] || '', st[1], st[2], st[4] || (state === 'gift-claimed' ? 'gift' : 'route')));
      const gift = state === 'gift', claimed = state === 'claimed', pending = state === 'pending', claimFail = state === 'claim-fail';
      return `${ctitle(gift ? '朋友送你一张票' : claimed ? '已领取同行席位' : '阿柚邀请你同行')}
        <div class="§duo"><div class="§av">${gift ? I('gift', 36) : `<img src="${RJ.memoji[0]}" alt="" style="background:#fff">`}</div><div class="§link"><i></i><i></i><i></i></div><div class="§av you${claimed ? ' on' : ''}">${claimed ? '2' : I('plus', 30)}</div></div>
        ${gift ? '' : '<div style="text-align:center;font:600 15px var(--sysd)">阿柚</div>'}<div style="text-align:center;margin:8px 0 18px"><span class="§jnpill">外滩夜行 · 圣诞颂歌</span></div>
        <div style="font:700 17px var(--sysd);margin:0 20px 10px">怎么玩</div>${tilesHtml(0)}<div data-h="rules" style="margin:8px 0">${RULES[0].map(([k, on]) => `<div class="§rule"><i class="${on ? 'on' : ''}"></i>${k}<span>${on ? '开' : '关'}</span></div>`).join('')}</div>
        <div class="group">${row('时间', '12月12日 19:30', { strong: 1 })}${row('集合', '外滩源 · 圆明园路口', { strong: 1, on: { asheet: { title: '导航', items: [{ t: '开始导航', gp: 'tn-open', tn: 'meet' }, { t: '苹果地图', toast: '打开苹果地图' }, { t: '高德地图', toast: '打开高德地图' }] } } })}${row('席位', claimed ? '第 2 席 · 已领取' : '剩 2 席', { strong: 1 })}${state === 'closed' ? row('报名', '已关闭', { strong: 1 }) : ''}</div>
        <div class="spacer"></div>
        <div class="cta" style="flex-direction:column;align-items:center">${pending ? '<div class="small" style="color:var(--red);margin-bottom:8px">结果还没确认，请稍后查询</div><button class="btn primary" data-busy data-busy-then=\'{"state":"claimed"}\'>查询领取结果</button>' : claimFail ? '<div class="small" style="color:var(--red);margin-bottom:8px">领取失败</div><button class="btn secondary" data-busy data-busy-then=\'{"state":"claimed"}\'>自己购买</button>' : claimed ? '<button class="btn primary" data-push="journey-seats">去开局大厅</button>' : `<button class="btn primary" data-busy data-busy-then='{"state":"${gift ? 'gift-claimed' : 'claimed'}"}'>${gift ? '领取礼物' : '领取同行席位'}</button>`}<button class="link" style="color:var(--ink2);margin-top:6px" data-tab="home">先逛逛</button></div>`;
    },
  });

  /* ======================= journey-seats (开局大厅) ======================= */
  RJ.page({
    id: 'journey-seats', title: '开局大厅', area: AREA, route: '/subpackageJourney/pages/seats/index',
    // signed-out: owner review pending (state-gap lane, play) — the lobby link is shared, seats belong to an account
    states: ['normal', 'solo', 'loading', 'missing-param', 'no-permission', 'error', 'signed-out', 'invite-unknown', 'invite-fail', 'revoke-fail', 'transfer-pending'],
    refs: { 'missing-param': 'F311-journey-seats-missing-param' },
    render: ({ state }) => {
      const head = RJ.lt('开局大厅');
      if (state === 'loading') return head + ui.skeleton('profile');
      if (state === 'missing-param') return head + RJ.empty('链接已失效', '', '返回', { back: '' }, 'route');
      if (state === 'no-permission') return head + RJ.empty('席位管理仅购票人可看', '', '', null, 'lock');
      if (state === 'signed-out') return head + RJ.empty('登录后进入开局大厅', '席位、邀请和转赠都跟着账号走', '登录', { push: 'login' }, 'person');
      if (state === 'error') return head + RJ.err('席位暂未加载', '重新加载');
      const solo = state === 'solo';
      const actionErr = { 'invite-unknown': '结果还没确认，请稍后查询', 'invite-fail': '邀请失败', 'revoke-fail': '撤销失败' }[state] || '';
      const seat = (k, label, inner, tag, on) => `<div class="§seat ${k}"${ui.attrs(on)}><div class="c">${inner}${tag ? `<span class="tag">${tag}</span>` : ''}</div><small>${label}</small></div>`;
      return `${head}<div style="margin:0 16px 14px;border-radius:16px;overflow:hidden;position:relative;height:150px;background:url(${RJ.covers[0]}) center/cover"><div style="position:absolute;inset:0;background:linear-gradient(transparent,rgba(0,0,0,.8))"></div><b style="position:absolute;left:16px;bottom:14px;font:700 20px var(--sysd)">外滩夜行 · 圣诞颂歌</b></div>
        <div class="group" data-sheet="editme">${row('以 探索者 身份游玩', '编辑')}</div>
        ${solo ? '' : `<div class="between" style="margin:22px 16px 8px"><b style="font:700 17px var(--sysd)">一起玩的人 <span class="muted" style="font-weight:500">2/4</span></b><button class="link" data-sheet="invite">邀请</button></div>
        <div class="§seats">${seat('me', '探索者', `<img src="${RJ.memoji[2]}" alt="" style="background:#fff">`, '房主', { toast: '这是你' })}${seat('', '阿柚 · 第 2 席', `<img src="${RJ.memoji[0]}" alt="" style="background:#fff">`, '', { push: 'friend-profile' })}${seat('open', '空位', '+', '', { sheet: 'invite' })}${seat('open', '空位', '+', '', { sheet: 'invite' })}</div>
        <div style="font:700 17px var(--sysd);margin:22px 16px 10px">怎么玩</div>${tilesHtml(0)}
        <div class="group-title">已邀请</div>${actionErr ? `<div class="banner err" style="margin:0 16px 10px">${actionErr}</div>` : ''}<div class="group"><div class="cell"><span style="font-weight:700;width:18px">3</span><div class="tx"><b>小北</b><span>链接 · 24 小时后过期</span></div><button class="link" style="color:var(--red)" data-dialog='{"title":"撤回邀请？","msg":"小北将不能再用这个链接加入","ok":"撤回","danger":true,"then":{"toast":"已撤回"}}'>撤回</button></div></div>
        <div class="group" style="margin-top:12px"><div class="cell"><span style="font-weight:700;width:18px">4</span><div class="tx"><b>可转赠</b></div><button class="link" data-sheet="transfer">转赠给同伴</button></div></div>`}
        <div class="spacer"></div><div class="cta"><button class="btn primary" data-push="play-session">去起点</button></div>`;
    },
    sheets: {
      invite: () => `<h4>邀请同行</h4><div class="pad gap12"><div style="border-radius:16px;overflow:hidden;position:relative;height:180px;background:url(${RJ.covers[0]}) center/cover"><div style="position:absolute;inset:0;background:rgba(0,0,0,.55)"></div><div style="position:absolute;left:16px;bottom:14px"><b style="font:700 20px var(--sysd)">外滩夜行 · 圣诞颂歌</b><div class="small muted">探索者 邀请你 · 剩 2 席</div></div><span style="position:absolute;right:14px;top:14px;width:64px;height:64px;background:#fff;border-radius:8px;color:#000;display:grid;place-items:center">${I('qr', 52)}</span></div><button class="btn primary" data-toast="已发送给微信好友">发给微信好友</button><button class="btn secondary" data-busy data-busy-then='{"toast":"已保存到相册"}'>保存图片</button></div>`,
      transfer: (ctx) => `<h4>转赠第 4 席</h4><div class="field"><label>称呼</label><input maxlength="20" placeholder="对方怎么称呼" data-h="tn" value="${ctx.state === 'transfer-pending' ? '小北' : ''}"></div><div class="field" data-h="tpf"><label>手机号</label><input inputmode="numeric" maxlength="11" placeholder="11 位手机号" data-h="tp" value="${ctx.state === 'transfer-pending' ? '13800138000' : ''}"><div class="hint" data-h="tph"></div></div>${ctx.state === 'transfer-pending' ? '<div class="pad" style="padding-top:0"><div class="banner err">结果还没确认，请再点一次</div></div>' : ''}<div class="pad"><button class="btn primary" data-rjact="transfer">确认转赠</button></div>`,
      editme: () => `<h4>以谁的身份游玩</h4><div class="field"><label>游戏内称呼</label><input value="探索者" maxlength="12"></div><div class="pad"><button class="btn primary" data-busy data-busy-then='{"toast":"已保存"}'>保存</button></div>`,
    },
    bind: (root, ctx) => { if (ctx.state === 'transfer-pending') setTimeout(() => { if (RJ.alive(root)) P.openSheet('transfer'); }, 80); },
  });
  RJ.act('transfer', (t) => { const sh = t.closest('.sheet'); const tp = sh.querySelector('[data-h="tp"]').value.replace(/\D/g, ''); const f = sh.querySelector('[data-h="tpf"]'); const h = sh.querySelector('[data-h="tph"]'); if (!sh.querySelector('[data-h="tn"]').value.trim()) { P.toast('请填写称呼'); return; } if (!/^1\d{10}$/.test(tp)) { f.classList.add('err'); h.textContent = '手机号格式不对'; return; } f.classList.remove('err'); h.textContent = ''; t.classList.add('busy'); setTimeout(() => { P.closeOverlays(); P.toast('已转赠，对方会收到短信'); }, 900); });

  /* ======================= journey-promo (邀请与收益) ======================= */
  RJ.page({
    id: 'journey-promo', title: '邀请与收益', area: AREA, route: '/subpackageJourney/pages/promo/index',
    states: ['normal', 'empty', 'loading', 'signed-out', 'error', 'missing-param'],
    refs: { 'missing-param': 'F312-journey-promo-missing-param' },
    render: ({ state }) => {
      const head = RJ.lt('邀请与收益');
      if (state === 'loading') return head + ui.skeleton('list');
      if (state === 'signed-out') return head + RJ.empty('登录后查看', '', '登录', { push: 'login' }, 'person');
      if (state === 'error') return head + RJ.err('收益暂未加载', '重新加载');
      if (state === 'missing-param') return head + RJ.empty('链接已失效', '', '返回', { back: '' }, 'route');
      if (state === 'empty') return head + RJ.empty('暂无可核实记录', '', '', null, 'tray');
      return `${head}<div class="group">${row('已到账', '¥ 36.00', { s: P.lang() === 'en' ? '3 payouts' : '3 笔', strong: 1, on: { push: 'withdraw-history' } })}${row('待结算', '¥ 12.00', { s: P.lang() === 'en' ? '1 payout' : '1 笔', strong: 1 })}${row('待核算', '¥ 8.00')}</div>
        <div class="group-title">成交</div><div class="group">${row('外滩夜行 · 圣诞颂歌', null, { s: '来源 5 · 已付 3 · 退款 1' })}${row('街头寻味猎人', null, { s: '来源 2 · 已付 1' })}</div>
        <div class="group-title">我的邀请链接</div><div class="group">${row('外滩夜行 · 圣诞颂歌', '有效', { s: '12月20日 过期', on: { sheet: 'share' } })}${row('街头寻味猎人', '已过期', { s: '12月1日 过期' })}</div><div class="spacer"></div>`;
    },
  });

  /* ======================= journey-settle (结算四步) ======================= */
  const STEPS = ['normal', 'rank', 'rate', 'share'];
  RJ.page({
    id: 'journey-settle', title: '结算', area: AREA, route: '/subpackageJourney/pages/settle/index',
    states: ['normal', 'rank', 'rate', 'rated', 'rate-failed', 'rate-blocked', 'rate-denied', 'share', 'poster-fail', 'poster-wait', 'loading', 'missing-param', 'signed-out', 'not-ended', 'error'],
    refs: { 'missing-param': 'F313-journey-settle-missing-param' },
    nav: { title: '结算' },
    render: ({ state }) => {
      const st = { loading: ['加载中'], 'missing-param': ['链接已失效', '返回', { back: '' }, 'route'], 'signed-out': ['登录后查看结算', '登录', { push: 'login' }, 'person'], 'not-ended': ['这一局还没结束', '', null, 'clock'], error: ['结算暂未加载', '重新加载', { busy: '', 'busy-then': { state: 'normal' } }, 'warn'] }[state];
      if (st) return state === 'loading' ? ui.skeleton('detail') : RJ.empty(st[0], '', st[1], st[2], st[3]);
      const stepKey = state === 'rated' || state === 'rate-failed' || state === 'rate-blocked' || state === 'rate-denied' ? 'rate' : state === 'poster-fail' || state === 'poster-wait' ? 'share' : state;
      const idx = STEPS.indexOf(stepKey);
      const dots = `<div class="§dots">${STEPS.map((_, i) => `<i class="${i <= idx ? 'on' : ''}"></i>`).join('')}</div>`;
      if (state === 'normal') return `${dots}<div class="§center"><div class="§trophy">${I('medal', 90)}</div><span class="§rise muted" style="animation-delay:.1s">已通关</span><b class="§rise" style="font:800 28px var(--sysd);animation-delay:.2s">外滩夜行 · 圣诞颂歌</b><span class="§rise" style="animation-delay:.3s">本关 <b style="font:900 italic 30px var(--sysd)">第 3 名</b></span>
          <div class="§jngrid §rise" style="width:100%;margin:16px 0;animation-delay:.4s"><div><b data-count="905">0</b><span>分数</span></div><div><b>6/6</b><span>节点</span></div><div><b>海报</b><span>开局</span></div></div>
          <div class="§ticket §rise" style="width:200px;animation-delay:.5s;cursor:pointer" data-state="share"><div style="height:90px;background:url(${RJ.covers[0]}) center/cover"></div><div style="padding:8px;font-size:12px">点击放大 / 保存纪念票根</div></div>
          <div class="row card §rise" style="width:100%;animation-delay:.6s;cursor:pointer" data-push="market">${I('ticket', 20)}<b style="flex:1;text-align:left">城市通行证 · 30 天</b><span style="color:#FFD60A">¥ 68</span>${I('chev', 14)}</div></div>
        <div class="cta" style="flex-direction:column;align-items:center"><button class="btn primary" data-state="rate">5 秒评价与分享</button><div class="row" style="gap:30px;margin-top:6px"><button class="link" style="color:var(--ink2)" data-state="rank">看排行榜</button><button class="link" style="color:var(--ink2)" data-back>完成</button></div></div>`;
      if (state === 'rank') return `${dots}<div class="card" style="margin:0 12px;min-height:560px"><b style="font:700 20px var(--sysd)">外滩夜行 · 圣诞颂歌</b><div style="height:12px"></div>${RJ.rankBoard()}</div><div class="cta" style="flex-direction:column;align-items:center"><button class="btn primary" data-state="rate">评价与分享</button><button class="link" style="color:var(--ink2);margin-top:6px" data-back>完成</button></div>`;
      if (state === 'rate' || state === 'rated' || state === 'rate-failed' || state === 'rate-blocked' || state === 'rate-denied') {
        const picked = state === 'rated' ? 5 : state === 'rate-failed' || state === 'rate-denied' ? 4 : 0;
        const kept = state === 'rate-failed' || state === 'rate-denied' ? '钟楼亮灯那一站最好' : '';
        const rateErr = state === 'rate-failed' ? '网络异常，星级和文字已保留，请重试' : state === 'rate-blocked' ? '这一局暂时不能评价' : state === 'rate-denied' ? '评价暂时无法提交' : '';
        return `${dots}${rateErr ? `<div class="§msg" data-h="rateErr">${rateErr}</div>` : '<div class="§msg" data-h="rateErr" hidden></div>'}<div class="§center"><b style="font:800 24px var(--sysd);margin-top:10px">这一局怎么样？</b>
          <div class="§stars" data-stars data-value="${picked}">${[1, 2, 3, 4, 5].map((n) => `<button class="${n <= picked ? 'on' : ''}" data-rjact="star" data-n="${n}" aria-label="${n}星">${I('star', 42)}</button>`).join('')}</div>
          <div data-h="more" ${picked ? '' : 'hidden'} style="width:100%">${['故事氛围', '互动玩法', '路线实景'].map((k) => `<div class="§dim"><span class="small">${k}</span><div class="dd" data-pickgroup>${[1, 2, 3, 4, 5].map((n) => `<button class="${n === 4 ? 'on' : ''}" data-rjact="pick">${n}</button>`).join('')}</div></div>`).join('')}
          <div class="§tagw">${['故事好', '地点选得好', '谜题有意思', '路太远', '提示不够', '太难了'].map((t) => `<button class="§tagb" data-toggle>${t}</button>`).join('')}</div></div>
          <button class="row §spo" style="background:none;border:0;color:var(--ink2);font-size:13px;cursor:pointer;margin:6px 0" data-toggle><span style="width:20px;height:20px;border-radius:8px;border:1.5px solid var(--ink3);display:grid;place-items:center">${I('check', 12)}</span>含剧透内容（标记 [剧透] 折叠防误看）</button>
          <div class="field" style="width:100%;margin:8px 0"><textarea maxlength="500" placeholder="喜欢哪一站？" data-h="rv">${esc(kept)}</textarea><div data-h="rvc" style="margin-top:6px;text-align:right;font-size:12px;color:var(--ink3)">${kept.length} / 500</div></div></div>
        <div class="cta" style="flex-direction:column;align-items:center"><button class="btn primary" data-rjact="rateSubmit">提交</button><button class="link" style="color:var(--ink2);margin-top:6px" data-state="share">跳过</button></div>
        ${state === 'rated' ? `<div style="position:absolute;inset:0;z-index:40;background:rgba(0,0,0,.6);display:grid;place-items:center"><div class="card §center" style="width:280px;padding:28px 20px;animation:rjup .5s var(--spring)"><div style="color:#FFD60A">${I('star', 90)}</div><b style="font:800 24px var(--sysd);margin:6px 0 16px">谢谢</b><button class="btn primary" data-state="share">去分享</button></div></div>` : ''}`;
      }
      return `${dots}${ui.seg(['帖文', '故事'], 0, 'sk')}${ui.pane('sk', 0, `<div class="§ticket"><div style="height:220px;background:url(${RJ.covers[0]}) center/cover"></div><div style="padding:14px"><div style="font-size:12px;color:#777">ADMIT ONE · 城瘾</div><b style="font:800 20px var(--sysd)">外滩夜行 · 圣诞颂歌</b><div class="between" style="margin-top:10px;font-size:12px"><span>第 3 名</span><span>905 分</span><span>12.10</span></div></div></div>`)}${ui.pane('sk', 1, `<div class="§ticket" style="width:220px;height:390px;background:url(${RJ.covers[5]}) center/cover;display:flex;align-items:flex-end;padding:16px;color:#fff"><b style="font:800 20px var(--sysd);text-shadow:0 2px 8px #000">我在外滩夜行拿了第 3 名</b></div>`)}
        <div style="text-align:center">${state === 'poster-fail' ? '<button class="link" data-toast="保存失败，请重试">保存纪念海报</button>' : state === 'poster-wait' ? '<button class="link" data-toast="海报生成中，请稍候">保存纪念海报</button>' : '<button class="link" data-busy data-busy-then=\'{"toast":"纪念海报已保存"}\'>保存纪念海报</button>'}</div>
        <div class="card row" style="margin:14px 16px;cursor:pointer" data-push="template-detail" data-params='{"id":"t2"}'><span class="small muted">推荐下一程</span><b style="flex:1;text-align:right">苏州河胶片计划</b>${I('chev', 14)}</div>
        <div class="cta"><button class="btn primary" style="flex:1" data-sheet="share">分享</button><button class="btn secondary" style="flex:1" data-back>完成</button></div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'normal') { const b = root.querySelector('[data-count]'); if (b) { const to = +b.dataset.count; const t0 = performance.now(); const f = (n) => { if (!RJ.alive(b)) return; const k = Math.min(1, (n - t0) / 1200); b.textContent = Math.round(to * (1 - Math.pow(1 - k, 3))); if (k < 1) requestAnimationFrame(f); }; requestAnimationFrame(f); } }
      if (ctx.state === 'rate' || ctx.state === 'rate-failed' || ctx.state === 'rate-blocked' || ctx.state === 'rate-denied') {
        root.addEventListener('rjstar', () => { const m = root.querySelector('[data-h="more"]'); if (m) m.hidden = false; const err = root.querySelector('[data-h="rateErr"]'); if (err && err.textContent === '先选星级') err.textContent = ''; });
        const ta = root.querySelector('[data-h="rv"]'); ta.addEventListener('input', () => { root.querySelector('[data-h="rvc"]').textContent = ta.value.length + ' / 500'; const err = root.querySelector('[data-h="rateErr"]'); if (err && err.textContent === '写一句再提交') err.textContent = ''; });
      }
    },
  });
  RJ.act('rateSubmit', (t) => {
    const s = t.closest('.screen'); const v = +(s.querySelector('[data-stars]').dataset.value || 0); const text = (s.querySelector('[data-h="rv"]').value || '').trim();
    const err = s.querySelector('[data-h="rateErr"]');
    const show = (m) => { if (!err) return; err.hidden = !m; err.textContent = m; };
    if (err && err.textContent === '这一局暂时不能评价') return;
    if (!v) { show('先选星级'); return; }
    if (!text) { show('写一句再提交'); return; }
    show(''); t.classList.add('busy'); t.textContent = '正在提交'; setTimeout(() => P.nav.setState('rated'), 800);
  });

  /* ======================= journey-xmas (选一座城) ======================= */
  const cityCover = (i) => RJ.covers[i % RJ.covers.length];
  const ROUTE_KEYS = ['a', 'b', 'c', 'd'];
  RJ.page({
    id: 'journey-xmas', title: '圣诞寻树', area: AREA, route: '/subpackageJourney/pages/xmas/index',
    states: ['normal', 'cover-failed'],
    refs: { normal: 'F317-xmas-cities-normal' },
    nav: { title: '圣诞寻树', clear: true },
    render: ({ state }) => `<div style="position:absolute;inset:0 0 auto;height:320px;background:${state === 'cover-failed' ? '#1d2a4a' : `url(${RJ.covers[0]}) center/cover`};opacity:.55"></div><div style="position:absolute;inset:0 0 auto;height:320px;background:linear-gradient(transparent,#000)"></div><div class="§snow">${Array.from({ length: 24 }, (_, i) => `<i style="left:${(i * 41) % 100}%;animation-duration:${5 + (i % 6)}s;animation-delay:-${i * 0.6}s;opacity:${0.4 + (i % 4) / 6}"></i>`).join('')}</div>
      <div style="position:relative"><div style="margin:6px 16px 16px"><b style="font:800 24px var(--sysd)">选一座城</b><p class="small muted" style="margin:6px 0 0">每座城有好几条路线、好几个起点。大多数树免费看，要买票的会标出来。</p></div>
      <div class="§xgrid">${RJ.XMAS.map((c, i) => `<div class="§xc${i % 5 === 4 ? ' §knit' : ''}" style="animation-delay:${i * 0.05}s;${i % 5 === 4 ? '' : `background-image:url(${cityCover(i)})`}" data-push="journey-xmas-city" data-params='{"city":"${c.id}"}' role="button" aria-label="${c.name}">${i === 0 ? '<em>已点亮 2</em>' : ''}<b>${c.name}</b><span>${c.trees.length} 棵树 · ${c.routes.length} 条路线</span></div>`).join('')}</div>
      <p class="tiny faint" style="text-align:center;padding:0 16px 40px">本故事改编自查尔斯·狄更斯《圣诞颂歌》（1843）。</p></div>`,
  });

  /* ======================= journey-xmas-city ======================= */
  const cityOf = (params) => RJ.XMAS.find((c) => c.id === (params.city || 'sh')) || RJ.XMAS[0];
  const letter = (i) => String.fromCharCode(65 + i);
  const meta = (r) => (P.lang() === 'en' ? `Walk ${r.km} km · about ${RJ.hm(r.mins)} · ${r.stops.length} ${r.stops.length === 1 ? 'tree' : 'trees'}${r.paid.length ? ` · ${r.paid.length} paid ${r.paid.length === 1 ? 'stop' : 'stops'}` : ''}` : `走路 ${r.km} 公里 · 约 ${RJ.hm(r.mins)} · ${r.stops.length} 棵树${r.paid.length ? ' · 含 ' + r.paid.length + ' 处收费' : ''}`);
  RJ.page({
    id: 'journey-xmas-city', title: '圣诞寻树', area: AREA, route: '/subpackageJourney/pages/xmas/city/index',
    states: ['normal', 'resume', 'picked', 'chosen', 'nomap', 'notfound'],
    refs: { normal: 'F318-xmas-city-map-normal', nomap: 'F318-xmas-city-map-normal' },
    nav: ({ params, state }) => ({ title: state === 'notfound' ? '' : cityOf(params).name + ' · 圣诞寻树', clear: true }),
    render: ({ state, params }) => {
      if (state === 'notfound') return RJ.empty('没有这座城', '', '返回', { back: '' }, 'pin');
      const c = cityOf(params); const sel = state === 'picked' || state === 'chosen' ? +(RJ.st.xsel || 0) : -1;
      const routes = c.routes.slice(0, 4).map((r, i) => ({ key: ROUTE_KEYS[i], col: r.col, letter: letter(i), dim: sel >= 0 && sel !== i, on: 'xpick' }));
      const map = state === 'nomap' ? `<div class="§mapwrap" style="background:#141b2e;display:grid;place-items:center"><span class="small muted">地图加载失败，仍可直接选路线出发</span></div>` : `<div class="§mapwrap" style="background:#141b2e">${RJ.map({ routes, labels: false })}<div style="position:absolute;inset:0;background:rgba(20,40,110,.35);mix-blend-mode:multiply;pointer-events:none"></div></div>`;
      let pane;
      if (sel < 0) pane = `${state === 'resume' ? `<div class="row" style="padding:10px 12px;border-radius:16px;background:rgba(255,255,255,.08);margin-bottom:12px"><div style="flex:1"><div class="tiny faint">上次走到</div><b class="small">${esc(c.routes[0].n)} · ${esc(c.trees[c.routes[0].stops[1]][0])}</b></div><button class="btn secondary small" data-dialog='{"title":"重新开始？","msg":"上次的进度会清空","ok":"重新开始","danger":true,"then":{"state":"normal"}}'>重新开始</button><button class="btn small" style="background:#F8F8F8;color:#000" data-push="xmas-hunt">继续</button></div>` : ''}
          <b style="font:700 15px var(--sysd)">${esc(c.blurb)}</b><div class="tiny muted" style="margin:4px 0 12px">${esc(P.xmasBest ? P.xmasBest(c.best) : c.best)}</div>
          ${c.routes.map((r, i) => `<div class="§xr" style="--rc:${r.col}" data-rjact="xpick" data-i="${i}" role="button" aria-label="路线 ${letter(i)}：${esc(r.n)}"><span class="l">${letter(i)}</span><div><b>${esc(r.n)}</b><span>${meta(r)}</span><em>${esc(r.fit)}</em></div></div>`).join('')}
          <div class="row" style="margin-top:6px"><button class="§pill" data-sheet="book" style="height:44px;flex-direction:column;gap:0;padding:4px 14px"><b>2 / ${c.trees.length}</b><span class="tiny">图鉴</span></button><span class="tiny muted">点地图上的路线，或下面的一条</span></div>`;
      else {
        const r = c.routes[sel];
        const facts = [['故事约 ' + RJ.hm(r.story) + '，比走路长，可以坐下来听；中途可「今天先到这儿」，改天接着走'], r.rest ? [r.rest + ' 处可以歇脚、上洗手间、暖和一下'] : null, [(P.lang() === 'en' ? 'Tip: ' : '建议：') + (P.xmasBest ? P.xmasBest(c.best) : c.best)], r.paid.length ? ['收费：' + r.paid.join('；'), 1] : null].filter(Boolean);
        pane = `<div style="--rc:${r.col}"><div class="row" style="margin-bottom:8px"><span class="§xr" style="padding:0;margin:0;background:none;border:0"><span class="l">${letter(sel)}</span></span><div><b style="font:700 17px var(--sysd)">${esc(r.n)}</b><div class="tiny muted">走路 ${r.km} 公里 · 约 ${RJ.hm(r.mins)} · ${r.stops.length} 棵树</div></div></div>
          <div class="small" style="margin-bottom:8px">从 ${esc(r.from)} 出发</div>${facts.map(([t, paid]) => `<div class="§fact${paid ? ' paid' : ''}">${esc(t)}</div>`).join('')}
          <div style="margin-top:12px">${r.stops.map((ti, k) => { const t = c.trees[ti]; return `<div class="§xstop"><span class="n">${k + 1}</span><div><b class="small">${esc(t[0])}</b><div class="tiny muted">${esc(String(t[1]).slice(0, 20))}${t[2] ? ' · 需购票' : ''}</div></div></div>`; }).join('')}</div>
          <div class="row" style="margin-top:8px"><button class="btn secondary" style="flex:1" data-state="normal">返回</button><button class="btn primary" style="flex:1.6" data-state="chosen">选择这条路线</button></div></div>`;
      }
      const flip = state === 'chosen' ? `<div class="§flip" data-push="xmas-hunt" role="button" aria-label="出发"><div class="§flipp §knit"><div class="§snow">${Array.from({ length: 16 }, (_, i) => `<i style="left:${(i * 29) % 100}%;animation-duration:${3 + (i % 4)}s;animation-delay:-${i * 0.4}s"></i>`).join('')}</div><b style="font:800 24px var(--sysd);position:relative">${esc(c.routes[sel].n)}</b><span class="small" style="position:relative">${esc(c.name)} · ${c.routes[sel].stops.length} 棵树 · 一个狄更斯的圣诞故事</span><span class="§pill w" style="margin-top:18px;position:relative">出发</span></div></div>` : '';
      return `${map}<div class="§xsheet">${pane}</div>${flip}`;
    },
    sheets: {
      book: (ctx) => { const c = cityOf(ctx.params); return { html: `<h4>${esc(c.name)} · 圣诞树图鉴</h4><div class="small muted" style="text-align:center;margin:-8px 0 12px">2 / ${c.trees.length} 棵已点亮</div><div class="§book">${c.trees.map((t, i) => `<div class="§bk${i < 2 ? ' got' : ''}" data-toast="${esc(t[0])}${i < 2 ? ' · 已点亮' : ' · 还没去过'}"><div class="im${i % 4 === 3 ? ' §knit' : ''}" style="${i % 4 === 3 ? '' : `background-image:url(${cityCover(i + 1)})`}"></div><b>${esc(t[0])}</b><span>${i < 2 ? '已点亮' : t[2] ? '需购票' : '未点亮'}</span></div>`).join('')}</div><div class="pad" style="margin-top:14px"><button class="btn primary" data-close>好</button></div>`, full: true }; },
    },
  });
  RJ.act('xpick', (t) => { RJ.st.xsel = +(t.dataset.i || 0); P.nav.setState('picked'); });
})(window.Proto);
