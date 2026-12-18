/* Pop-ups v3 review page (owner 12-18): the six presentation types from Apple HIG (modality, sheets, alerts,
   action sheets) with a live example of each, plus one real tall sheet (type D) — the activity detail — that
   renders every publisher / run-mode / status / viewer variant. Every label in the tall sheet is the
   mini-program's wording (chengyinhub-xcx: pages/topic/index, subpackageMember/components/cy/
   scene-play-activity-detail, pages/activity/baoming, pages/play/index, pages/topic/utils/*). Sections that do
   not apply to a variant are left out, never shown empty. */
(function (P) {
  'use strict';
  const esc = P.esc || ((s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])));
  const I = (n, s) => P.icon(n, s);
  const at = (o) => Object.entries(o).map(([k, v]) => ` data-${k}='${typeof v === 'string' ? esc(v) : esc(JSON.stringify(v))}'`).join('');

  // ---------- variant axes (values are the mini-program's) ----------
  const AX = {
    pub: { label: '发布方', opts: [['platform', '平台（PLATFORM）'], ['merchant', '商家（MERCHANT）'], ['club', '俱乐部（CLUB）'], ['club-hidden', '俱乐部 · 只对成员可见'], ['member', '个人发布（MEMBER）']] },
    mode: { label: '玩法', opts: [['city', '城市定向'], ['free', '自由探索']] },
    status: { label: '状态', opts: [['open', '立即报名'], ['soldout', '已售罄'], ['waitlist', '候补排队中'], ['applied', '已报名'], ['live', '进行中'], ['ended', '已结束'], ['cancelled', '已取消'], ['closed', '报名已截止']] },
    role: { label: '查看者', opts: [['player', '玩家'], ['member', '俱乐部成员'], ['captain', '队长'], ['owner', '发起人 · 主理人'], ['merchant', '商家账号']] },
  };
  const V = { pub: 'merchant', mode: 'city', status: 'open', role: 'player' };
  const PRESETS = {
    'v-platform': { pub: 'platform' }, 'v-merchant': { pub: 'merchant' }, 'v-club': { pub: 'club' }, 'v-club-member': { pub: 'club', role: 'member' },
    'v-club-hidden': { pub: 'club-hidden' }, 'v-member': { pub: 'member' }, 'v-free': { mode: 'free' }, 'v-free-live': { mode: 'free', status: 'live' },
    'v-live': { status: 'live' }, 'v-captain': { status: 'live', role: 'captain' }, 'v-soldout': { status: 'soldout' }, 'v-waitlist': { status: 'waitlist' },
    'v-applied': { status: 'applied' }, 'v-ended': { status: 'ended' }, 'v-cancelled': { status: 'cancelled' }, 'v-closed': { status: 'closed' },
    'v-owner': { pub: 'club', role: 'owner' }, 'v-merchant-viewer': { role: 'merchant' },
  };
  const BASE = { pub: 'merchant', mode: 'city', status: 'open', role: 'player' };
  const PUB = {
    platform: { name: '城瘾', av: '' },
    merchant: { name: '老建筑咖啡', av: 'img' },
    club: { name: '外滩夜行俱乐部', av: 'char' },
    'club-hidden': { name: '外滩夜行俱乐部', av: 'char' },
    member: { name: P.data && P.data.me ? P.data.me.name : '探索者', av: 'me' },
  };
  const isClub = () => V.pub === 'club' || V.pub === 'club-hidden';

  // ---------- the tall sheet (type D) ----------
  function avatar(p) {
    if (p.av === 'img') return '<span class="pr-av" style="background-image:url(assets/flavor-tour.jpg)"></span>';
    if (p.av === 'me') return '<span class="pr-av" style="background-image:url(assets/avatar.jpg)"></span>';
    if (p.av === 'char') return `<span class="pr-av ch">${esc(p.name.slice(0, 1))}</span>`;
    return '';
  }
  function statusBadge() {
    // official events and the activity lifecycle use different tables (utils/activity-status.js, ActivityLifecycle)
    const off = { open: '报名中', soldout: '报名中', waitlist: '报名中', applied: '即将开始', closed: '即将开始', live: '进行中', ended: '已结束', cancelled: '已下线' };
    const act = { open: '未开始', soldout: '未开始', waitlist: '未开始', applied: '未开始', closed: '未开始', live: '进行中', ended: '已完成', cancelled: '已取消' };
    return (V.pub === 'platform' ? off : act)[V.status];
  }
  const sec = (title, body) => `<div class="pr-sec">${title ? `<div class="pr-sh">${title}</div>` : ''}${body}</div>`;
  function actBody() {
    const p = PUB[V.pub]; const city = V.mode === 'city';
    const member = V.role === 'member' || V.role === 'owner' || V.role === 'captain';
    // 只对成员可见: a non-member sees only the gate (scene-play-activity-detail index.wxml:10)
    if (V.pub === 'club-hidden' && !member) {
      return { gate: true, html: `<div class="pr-gate"><span class="pr-gate-ic">${I('lock', 30)}</span><b>来自俱乐部的活动，加入后查看</b></div>` };
    }
    const bought = ['applied', 'live', 'ended'].includes(V.status);
    const parts = [];
    parts.push(`<div class="pr-hero" style="background-image:url(assets/fe-night.jpg)"><div><span class="pr-pill">${city ? '城市定向' : '自由探索'}</span><span class="pr-pill">${esc(statusBadge())}</span></div></div>`);
    parts.push(`<div class="pr-by">${avatar(p)}<span>${esc(p.name)} 发布</span></div>`);
    if (V.status === 'cancelled') parts.push(`<div class="pr-banner">${I('warn', 18)}<div><b>活动已取消</b><span>该活动已被主办方取消</span><span>退款进度见对应订单详情</span></div></div>`);
    // 主办方 (activity detail): merchant → 商家 with shop logo; club → 主理人; the club leader viewing sees 发起人 · 主理人
    if (V.pub === 'merchant' || isClub()) {
      const role = V.pub === 'merchant' ? '商家' : (V.role === 'owner' ? '发起人 · 主理人' : '主理人');
      parts.push(sec('主办方', `<div class="pr-row">${avatar(p)}<div class="pr-tx"><b>${esc(p.name)}</b><span>${role}</span></div>${I('chev', 14)}</div>`));
    }
    if (city) {
      parts.push(sec(`路线 <span class="pr-tag">固定路线</span>`, `<p class="pr-p">按顺序到站，到一站解锁下一站</p><div class="pr-facts"><span>全程 6 站</span><span>步行约 3.2 公里</span><span>其中 2 站有到店礼</span></div><p class="pr-note">中途可暂停，下次接着玩</p>`));
      parts.push(sec('', `<div class="pr-row" role="button" aria-label="导航到集合点"${at({ toast: '已打开地图导航' })}><span class="pr-ic">${I('pin', 18)}</span><div class="pr-tx"><b>集合点</b><span>外白渡桥北堍</span></div><span class="pr-link">查看地图</span></div>`));
      // gather screen only exists for a led team (pages/play/index.wxml:1068, never in free explore)
      if (V.status === 'live') {
        const cap = V.role === 'captain';
        parts.push(sec('队伍集合中', `<div class="pr-gather"><b>3/5</b><span>已到集合点</span></div>${cap ? `<button class="btn primary small"${at({ toast: '队长带领中 · 工具在更多' })}>开始行程</button>` : `<button class="btn secondary small" data-toggle="已签到">我到了</button><p class="pr-note">等队长开始行程…</p>`}`));
      }
    } else {
      parts.push(sec(`路线 <span class="pr-tag">没有固定路线</span>`, `<p class="pr-p">有效期内按任意顺序去完 6 家，每家核销一次。</p><div class="pr-stats"><div><b>90</b><span>有效期 · 天</span></div><div><b>6</b><span>参与商家 · 家</span></div><div><b>不限</b><span>路线 · 任意顺序</span></div><div><b>128</b><span>已参加 · 人</span></div></div>`));
      parts.push(sec('参与商家 · 6 家', ['老建筑咖啡', '弄堂面馆', '外滩书店'].map((n, i) => `<div class="pr-row"><span class="pr-av" style="background-image:url(assets/${['flavor-tour', 'shanghai-slice', 'midlife-day'][i]}.jpg)"></span><div class="pr-tx"><b>${n}</b><span>到店礼 · ${['手冲一杯', '小菜一份', '明信片一张'][i]}</span></div><button class="btn secondary small"${at({ toast: bought ? '已打开核销码' : '已打开商家' })}>${bought ? '去核销' : '去看看'}</button></div>`).join('')));
      parts.push(sec('场次', `<div class="pr-row"><span class="pr-ic">${I('pin', 18)}</span><div class="pr-tx"><b>集合点 · 外白渡桥北堍</b><span>场次内自由顺序，不带队</span></div></div>`));
    }
    // captain tools (play-lead-tools-visible-in-free-explore: 队伍位置 hidden in free explore)
    if (V.role === 'captain' && V.status === 'live') {
      const tools = (city ? ['队伍位置'] : []).concat(['扫成员票核销', '展示整团码', '解锁下一章节', '整团结算']);
      parts.push(sec('队长带领中 · 工具在更多', `<div class="pr-chips">${tools.map((t) => `<button class="chip"${at({ toast: t })}>${t}</button>`).join('')}</div>`));
    }
    if (!['cancelled'].includes(V.status)) {
      const left = V.status === 'soldout' || V.status === 'waitlist' ? '已售罄' : '剩余 12 张';
      parts.push(sec('票种', `<div class="pr-row"><span class="pr-ic">${I('ticket', 18)}</span><div class="pr-tx"><b>标准单人票 · ¥39</b><span>场次时间 12月20日 19:30</span><span>报名截止 12月20日 18:00</span></div><span class="pr-val">${left}</span></div>${city ? '' : '<p class="pr-note">期间可随时开玩本主题/路线。请遵守安全须知，注意交通与人身安全。</p>'}`));
    }
    if (isClub()) parts.push(sec('俱乐部会员权益', `<div class="pr-row"><span class="pr-ic">${I('star', 18)}</span><div class="pr-tx"><b>${member ? '优先报名已生效' : '部分名额优先留给会员'}</b></div></div>`));
    return { html: parts.join(''), city, bought, member };
  }
  function dock(b) {
    const refund = V.mode === 'city' ? '退改 · 集合前 24 小时以上全额退；24 小时内退 50%；开始后不退' : '退改 · 开始前 24 小时以上全额退；24 小时内退 50%；开始后不退';
    const legal = (t) => `<p class="legal-pin">${esc(t)}</p>`;
    if (b.gate) return `<div class="dock-legal"><button class="btn primary"${at({ push: 'club-detail', params: { id: 'c1' } })}>去加入俱乐部</button><button class="btn line" data-close>返回活动列表</button></div>`;
    if (V.role === 'owner') return `<div class="dock-legal"><button class="btn primary danger"${at({ dialog: { title: '取消活动并退款', msg: '取消后已报名的玩家会收到退款，退款进度见对应订单详情。', ok: '取消活动并退款', danger: true, alert: true, then: { toast: '活动已取消' } } })}>取消活动并退款</button></div>`;
    const S = V.status;
    if (S === 'cancelled') return '';
    if (S === 'ended') return `<div class="dock-legal"><button class="btn primary"${at({ toast: '已打开足迹' })}>查看足迹</button></div>`;
    if (S === 'live') return `<div class="dock-legal"><button class="btn primary"${at({ toast: b.city ? '继续探索' : '到店打卡' })}>${b.city ? '继续探索' : '到店打卡'}</button></div>`;
    if (S === 'applied') return `<div class="dock-legal">${legal('你已报名这场活动')}<button class="btn primary"${at({ push: 'ticket-wallet' })}>查看我的报名</button></div>`;
    if (S === 'closed') return `<div class="dock-legal"><button class="btn primary" disabled>报名已截止</button></div>`;
    if (S === 'waitlist') return `<div class="dock-legal">${legal('候补排队中')}<button class="btn line"${at({ toast: '已退出候补' })}>退出候补</button></div>`;
    if (isClub() && !b.member) return `<div class="dock-legal">${legal('入会后可报名')}<button class="btn primary"${at({ push: 'club-detail', params: { id: 'c1' } })}>去加入俱乐部</button></div>`;
    const toastFor = V.role === 'merchant' ? '商家用户不可报名活动' : '';
    if (S === 'soldout') return `<div class="dock-legal">${legal(refund)}<button class="btn primary"${at(toastFor ? { toast: toastFor } : { toast: '候补排队中' })}>加入候补</button></div>`;
    return `<div class="dock-legal">${legal(refund)}<button class="btn primary"${at(toastFor ? { toast: toastFor } : { push: 'checkout' })}>立即报名</button></div>`;
  }
  P.sheets = P.sheets || {};
  P.sheets['act-detail'] = () => {
    const b = actBody();
    return { tall: true, title: '外滩夜行计划', sub: '12月20日 19:30 · 上海', lead: { icon: 'share', label: '分享', on: { sheet: 'share' } }, html: `<div class="pr-act">${b.html}</div>${dock(b)}` };
  };
  P.actVariant = V;

  // ---------- examples for the other types ----------
  P.sheets['pr-medium'] = () => `<h4>退改规则</h4><div class="pad"><p class="pr-p">集合前 24 小时以上全额退；24 小时内退 50%；开始后不退</p><button class="btn primary" data-close>知道了</button></div>`;
  P.sheets['pr-compose'] = () => `<h4>申诉这次判定</h4><div class="pad gap12"><p class="op-p">我们会请人工再看一次照片，24 小时内给结果。</p><div class="field"><label>补充说明（选填）</label><textarea placeholder="例如：年份在门牌最下面一行"></textarea></div><button class="btn primary" data-toast="已提交申诉 · 结果会通知你">提交</button></div>`;
  const TYPES = [
    ['A', '居中提醒', '需要马上回答的关键信息：不可撤销的删除确认、支付确认、阻断任务的错误。标题 ≤ 2 行、正文简短、≤ 2 个按钮。不滚动，不放列表，不放表单。', 'alerts.md', { dialog: { title: '退出外滩夜行俱乐部？', msg: '退出后你将看不到俱乐部频道，已报名的活动会保留。', ok: '退出俱乐部', cancel: '再想想', danger: true, alert: true } }],
    ['B', '操作菜单', '关于刚刚发起的操作的选择：分享、举报、更多、放弃/保存草稿、选择导航应用。≤ 6 行，不滚动；破坏性选项红色、在最上面。', 'action-sheets.md', { asheet: { items: ['分享到…', '复制链接', '不感兴趣', { t: '举报', destructive: true }] } }],
    ['C', '中等弹层', '约半屏的简短内容：一张说明卡（知道了）、≤ 6 项的小选择、快捷开关、一行输入。上拉或滚动展开为高弹层。', 'sheets.md', { sheet: 'pr-medium' }],
    ['D', '高弹层', '内容多的弹层：活动 / 场次 / 主题 / 票 / 商家 / 俱乐部详情，> 6 行的列表，搜索 + 列表，表单和撰写，成员列表，规则条款。只用大尺寸。', 'sheets.md', { sheet: 'act-detail' }],
    ['E', '全屏覆盖', '沉浸或多步任务，滑走会丢失上下文：扫码、照片视频查看、验证 / 支付结果、引导、多步发布、游戏内。只有 ×，不能下滑关闭。', 'modality.md', { sheet: '__glassVerify', cover: '' }],
    ['F', '推入页面', '有自己层级或继续深入的内容：完整活动详情页、俱乐部主页、个人主页。弹层里要“返回”超过一次时，应改为推入页面。', 'modality.md', { push: 'topic-detail' }],
  ];
  const chips = () => Object.entries(AX).map(([k, ax]) => `<div class="pr-axis"><span>${ax.label}</span><div class="pr-chips">${ax.opts.map(([v, t]) => `<button class="chip${V[k] === v ? ' on' : ''}" data-prv="${k}:${v}" aria-pressed="${V[k] === v}">${esc(t)}</button>`).join('')}</div></div>`).join('');

  P.page({
    id: 'popup-rules', title: '弹层规范', area: '核心 · 设计规范', route: null,
    states: ['normal'].concat(Object.keys(PRESETS)),
    nav: { title: '弹层规范' },
    render: ({ state }) => {
      if (PRESETS[state]) Object.assign(V, BASE, PRESETS[state]);
      return `<div class="pr-page">
        <p class="pr-intro">每个弹层只能是下面六种之一，按内容和任务选择（Apple HIG：modality / sheets / alerts / action sheets）。</p>
        <div class="group">${TYPES.map(([k, t, d, src, on]) => `<div class="pr-type"><span class="pr-k">${k}</span><div class="pr-tx"><b>${t}</b><span>${d}</span><small>${src}</small></div><button class="btn secondary small"${at(on)}>打开示例</button></div>`).join('')}</div>
        <div class="group-title">未保存的输入</div>
        <div class="group"><div class="pr-type"><span class="pr-k">D</span><div class="pr-tx"><b>撰写类高弹层</b><span>输入内容后下滑或点 ×，先出现操作菜单：放弃修改 / 保存草稿 / 继续编辑。</span></div><button class="btn secondary small" data-sheet="pr-compose">打开示例</button></div></div>
        <div class="group-title">高弹层 · 状态变体（活动详情）</div>
        <div class="pr-vars" data-prvars>${chips()}</div>
        <div class="pad"><button class="btn primary" data-sheet="act-detail">打开高弹层</button></div>
      </div>`;
    },
    bind: (root, ctx) => {
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-prv]'); if (!b) return;
        const [k, v] = b.dataset.prv.split(':'); V[k] = v;
        root.querySelector('[data-prvars]').innerHTML = chips();
      });
      if (PRESETS[ctx.state]) setTimeout(() => { if (root.isConnected) P.openSheet('act-detail'); }, 450);
    },
  });

  const st = document.createElement('style');
  st.textContent = `
.pr-page{padding:0 0 40px}
.pr-intro{margin:4px 20px 14px;color:#8E8E93;font-size:14px;line-height:1.5}
.pr-type{display:flex;gap:12px;align-items:flex-start;padding:14px}
.pr-type+.pr-type{border-top:.5px solid rgba(255,255,255,.08)}
.pr-k{flex:0 0 30px;height:30px;border-radius:15px;background:#2C2C2E;display:grid;place-items:center;font-weight:700}
.pr-tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.pr-tx b{font-size:16px}.pr-tx span{color:#8E8E93;font-size:13px;line-height:1.45}.pr-tx small{color:#636366;font-size:11px}
.pr-type .btn{flex:0 0 auto;align-self:center}
.pr-vars{margin:0 16px 6px}
.pr-axis{margin:0 0 12px}.pr-axis>span{display:block;color:#8E8E93;font-size:12px;margin:0 0 6px}
.pr-chips{display:flex;flex-wrap:wrap;gap:6px}
.pr-chips .chip.on{background:#fff;color:#000}
.pr-act{padding:0 16px 12px}
.pr-hero{height:170px;border-radius:22px;background-size:cover;background-position:center;display:flex;align-items:flex-end;padding:12px}
.pr-pill{display:inline-block;margin-right:6px;padding:4px 10px;border-radius:12px;background:rgba(0,0,0,.55);font-size:12px;font-weight:600;backdrop-filter:blur(10px)}
.pr-by{display:flex;align-items:center;gap:8px;margin:14px 2px 4px;color:#C7C7CC;font-size:14px}
.pr-av{flex:0 0 32px;width:32px;height:32px;border-radius:16px;background:#2C2C2E center/cover;display:grid;place-items:center;font-weight:700;font-size:14px}
.pr-by .pr-av{flex-basis:24px;width:24px;height:24px;font-size:12px}
.pr-sec{margin:18px 0 0}
.pr-sh{font:600 17px var(--sysd);margin:0 2px 10px;display:flex;align-items:center;gap:8px}
.pr-tag{font:500 12px var(--sys);color:#8E8E93;background:#2C2C2E;border-radius:10px;padding:2px 8px}
.pr-row{display:flex;align-items:center;gap:12px;padding:12px 14px;border-radius:18px;background:#2C2C2E;margin:0 0 8px}
.pr-row .pr-tx b{font-size:15px}
.pr-ic{flex:0 0 32px;height:32px;border-radius:16px;background:rgba(255,255,255,.08);display:grid;place-items:center}
.pr-link,.pr-val{color:#8E8E93;font-size:14px;white-space:nowrap}
.pr-p{margin:0 2px 8px;color:#C7C7CC;font-size:15px;line-height:1.5}
.pr-note{margin:6px 2px 0;color:#8E8E93;font-size:13px;line-height:1.45}
.pr-facts{display:flex;flex-wrap:wrap;gap:6px}.pr-facts span{font-size:13px;color:#C7C7CC;background:#2C2C2E;border-radius:12px;padding:5px 10px}
.pr-stats{display:grid;grid-template-columns:repeat(4,1fr);gap:6px}
.pr-stats div{background:#2C2C2E;border-radius:16px;padding:10px 6px;text-align:center;display:flex;flex-direction:column;gap:2px}
.pr-stats b{font-size:17px}.pr-stats span{font-size:11px;color:#8E8E93}
.pr-gather{display:flex;align-items:baseline;gap:8px;margin:0 2px 10px}.pr-gather b{font-size:28px}.pr-gather span{color:#8E8E93}
.pr-banner{display:flex;gap:10px;margin:14px 0 0;padding:12px 14px;border-radius:18px;background:rgba(255,69,58,.14);color:#FF6961}
.pr-banner div{display:flex;flex-direction:column;gap:2px}.pr-banner span{color:#C7C7CC;font-size:13px}
.pr-gate{display:flex;flex-direction:column;align-items:center;gap:14px;text-align:center;padding:70px 24px}
.pr-gate-ic{width:72px;height:72px;border-radius:36px;background:#2C2C2E;display:grid;place-items:center}
.pr-gate b{font-size:19px;line-height:1.35}
.sheet .dock-legal .legal-pin{margin:0 4px;color:#8E8E93;font-size:12px;line-height:1.4;text-align:center}
.btn.primary.danger{background:rgba(255,69,58,.18)!important;color:#FF5A5F!important}`;
  document.head.appendChild(st);
})(window.Proto);
