/* Bet 1 — fair stamp passport. passport-sets (Apple Fitness awards + Me+ badge grid), stamp-set (Vestiaire badge
   progress + Fitness award detail + Beijing metro stamp book), stamp-detail tall sheet (Fitness award sheet +
   Imprint badge share), stamp-earn cover (metro station counter → GPS + plate code; onb-stamp press), set-reward
   (Pikmin postcard tiers + metro limited book pickup). See REFERENCES.md. Base stamps are always free; the
   merchant colour version is a keepsake and never counts toward completing a set. */
(function (P) {
  'use strict';
  const BP = P.bp, esc = P.esc, I = P.icon, at = BP.at;
  const S = BP.set;
  const fair = () => `<div class="bp-fair" role="button"${at({ sheet: 'bp-rules' })}>${I('check', 16)}<span>基础印章永远免费 · 彩色版只是纪念</span>${I('chev', 14)}</div>`;

  P.sheets['bp-rules'] = () => ({ medium: true, html: `<h4>公平规则</h4><div class="pad gap12">
    <div class="bp-rule">${BP.seal('园', 'base', 40)}<div><b>基础印章永远免费</b><span>到站点打开定位，再扫站牌上的码。不用买东西，也不用排队。</span></div></div>
    <div class="bp-rule">${BP.seal('园', 'merchant', 40, S.stamps[0].m)}<div><b>商家彩色版只是纪念</b><span>在合作商家消费任意一单、到店核销后解锁。它不计入集齐，也不影响奖励。</span></div></div>
    <div class="bp-rule"><span class="bp-rule-ic">${I('gift', 20)}</span><div><b>集齐只看基础印章</b><span>奖励免费领取，每人限 1 份，不能交易，只能转赠好友。</span></div></div>
  </div>` });

  /* ======================= passport-sets ======================= */
  const setCard = (s, guest) => `<button class="bp-setc${s.kind === 'ended' ? ' ended' : ''}"${at(s.id === 'winter-old' ? { push: 'stamp-set' } : s.kind === 'ended' ? { push: 'stamp-set', pstate: 'ended' } : { toast: s.name + ' · ' + s.got + ' / ' + s.total })}>
      ${guest ? `<span class="bp-setc-art">${BP.seal(s.glyph, 'empty', 54)}</span>` : BP.ring(s.got, s.total, 74, s.done ? '#D6B25E' : s.tone, `${s.name} ${s.got} / ${s.total}`)}
      <span class="bp-setc-tx"><b>${esc(s.name)}</b><span>${esc(s.when)}</span>${s.hidden ? '<em>含 1 枚隐藏款</em>' : ''}</span>${I('chev', 14)}</button>`;
  P.page({
    id: 'passport-sets', title: '季节印章', area: BP.AREA1, route: null,
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    nav: { title: '季节印章', right: [{ icon: 'info', label: '公平规则', on: { sheet: 'bp-rules' } }] },
    render: ({ state, ui }) => {
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'error') return ui.error({ title: '印章册没有读到' });
      if (state === 'empty') return `${fair()}${ui.empty({ icon: 'medal', title: '这座城市还没有季节印章', detail: '新的印章册上线时会通知你', action: { label: '开启上新提醒', on: { toggle: '已开启', toast: '上新时会提醒你' } } })}`;
      const guest = state === 'signed-out';
      const cur = BP.sets.find((s) => s.id === 'winter-old');
      const hero = guest ? `<div class="bp-hero guest"><b>登录后记录你的进度</b><span>不登录也可以看所有印章册</span><button class="btn primary small"${at({ push: 'login' })}>登录</button></div>`
        : `<button class="bp-hero"${at({ push: 'stamp-set' })}>${BP.ring(cur.got, cur.total, 112, '#C8102E', `冬季·老城 ${cur.got} / ${cur.total}`)}<span class="bp-hero-tx"><small>本季限定 · ${esc(cur.when)}</small><b>冬季·老城</b><span>还差 3 枚就能免费领限量珐琅徽章</span></span></button>`;
      const sec = (k, title) => { const list = BP.sets.filter((s) => s.kind === k); return `<div class="bp-sec">${title}<small>${list.length} 册</small></div><div class="bp-setl">${list.map((s) => setCard(s, guest)).join('')}</div>`; };
      return `${hero}${fair()}${sec('limited', '限时')}${sec('always', '常驻')}${sec('ended', '已结束')}<p class="bp-foot">已结束的册子不会再开放，你盖过的基础印章一直留在册子里。</p>`;
    },
  });

  /* ======================= stamp-set ======================= */
  let pick = 0; // index into S.stamps, or 'h' for the hidden variant
  const cell = (s, i, opts) => {
    const got = !!s.got && !opts.guest;
    const mv = got && s.m && s.m.got;
    return `<button class="bp-cell" data-bp-pick="${i}" aria-label="${esc(s.name + (got ? ' 已盖' : ' 未盖'))}">${BP.seal(s.g, mv ? 'merchant' : got ? 'base' : 'empty', 72, mv ? s.m : null)}${s.m && got && !mv ? '<i class="bp-mdot" aria-hidden="true"></i>' : ''}<b>${esc(s.name)}</b><small>${got ? esc(s.got.split(' ')[0]) : esc(s.at)}</small></button>`;
  };
  P.page({
    id: 'stamp-set', title: '冬季·老城', area: BP.AREA1, route: null,
    states: ['normal', 'complete', 'complete-hidden', 'ended', 'signed-out', 'loading', 'sheet-base', 'sheet-merchant', 'sheet-empty', 'sheet-hidden', 'sheet-hidden-found'],
    nav: { title: '冬季·老城', right: [{ icon: 'share', label: '分享', on: { sheet: 'bp-share' } }] },
    render: ({ state, ui }) => {
      if (state === 'loading') return ui.skeleton('cards');
      const guest = state === 'signed-out';
      const complete = state === 'complete' || state === 'complete-hidden';
      const foundH = state === 'complete-hidden' || state === 'sheet-hidden-found';
      const stamps = S.stamps.map((s) => (complete && !s.got ? Object.assign({}, s, { got: '12月18日 16:20' }) : s));
      const got = guest ? 0 : stamps.filter((s) => s.got).length;
      const ended = state === 'ended';
      const win = ended ? '已结束 · 11月30日' : `${S.from} – ${S.to} · ${S.left}`;
      const next = guest ? '登录后记录进度' : complete ? (foundH ? '集齐 12 枚 + 隐藏款 · 金卡' : '已集齐 12 枚 · 白卡') : `还差 ${S.total - got} 枚 · 下一站 ${S.stamps[got].name}`;
      const bar = `<div class="bp-prog"><i style="width:${(got / S.total) * 100}%"></i></div>`;
      const reward = ended ? `<div class="bp-reward ended"><span class="bp-pin sm">${BP.seal('梧', 'base', 34)}</span><div><b>本季奖励已停止领取</b><span>你盖过的 7 枚基础印章一直留在册子里</span></div></div>`
        : `<button class="bp-reward"${at({ push: 'set-reward', pstate: complete ? (foundH ? 'claim-gold' : 'normal') : 'locked' })}><span class="bp-pin sm">${BP.seal('园', foundH ? 'hidden-found' : 'base', 34)}</span><div><b>${complete ? '免费领取限量珐琅徽章' : '集齐 12 枚，免费领限量珐琅徽章'}</b><span>限量 ${S.reward.total} 枚 · 还剩 ${S.reward.left} 枚 · 到合作商家自取</span></div>${complete ? '<em>可领取</em>' : ''}${I('chev', 14)}</button>`;
      const h = S.hidden;
      return `<div class="bp-set-hd">${BP.ring(got, S.total, 128, ended ? '#8E8E93' : '#C8102E', `${S.name} ${got} / ${S.total}`)}<div class="bp-set-tx"><small>${ended ? '往季' : '本季限定'} · ${esc(S.city)}老城厢 12 站</small><b>${esc(next)}</b><span>${esc(win)}</span></div></div>
        <div class="bp-set-bar">${bar}</div>
        ${reward}${fair()}
        <div class="bp-sec">12 枚基础印章<small>点一枚看详情</small></div>
        <div class="bp-grid">${stamps.map((s, i) => cell(s, i, { guest })).join('')}</div>
        <div class="bp-sec">隐藏款<small>不计入 12 枚</small></div>
        <button class="bp-hid" data-bp-pick="h">${BP.seal(h.g, foundH ? 'hidden-found' : 'hidden', 72)}<span><b>${foundH ? esc(h.name) : '还没出现'}</b><small>${foundH ? '12月18日 21:06 · 全城 37 人找到' : '线索：' + esc(h.hint)}</small></span>${I('chev', 14)}</button>
        <p class="bp-foot">彩色印章：在这家合作商家消费任意一单并到店核销后解锁。红点表示这一站有商家彩色版。</p>`;
    },
    sheets: {
      stamp: (ctx) => stampSheet(ctx),
    },
    bind: (root, ctx) => {
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-bp-pick]'); if (!b) return;
        pick = b.dataset.bpPick === 'h' ? 'h' : +b.dataset.bpPick; P.openSheet('stamp');
      });
      const pre = { 'sheet-base': 1, 'sheet-merchant': 0, 'sheet-empty': 10, 'sheet-hidden': 'h', 'sheet-hidden-found': 'h' }[ctx.state];
      if (pre !== undefined) setTimeout(() => { if (root.isConnected) { pick = pre; P.openSheet('stamp'); } }, 450);
    },
  });

  /* stamp detail — D tall sheet */
  function stampSheet(ctx) {
    const complete = ctx.state === 'complete' || ctx.state === 'complete-hidden';
    if (pick === 'h') {
      const h = S.hidden; const found = ctx.state === 'complete-hidden' || ctx.state === 'sheet-hidden-found';
      return { tall: true, title: found ? h.name : '隐藏款', sub: '冬季·老城 · 不计入 12 枚', html: `<div class="bp-det">
        <div class="bp-det-art">${BP.seal(h.g, found ? 'hidden-found' : 'hidden', 150)}</div>
        ${found ? `<div class="bp-det-sec"><div class="bp-det-row">${I('pin', 18)}<div><b>九曲桥 · 夜里下雪时出现</b><span>12月18日 21:06 · 定位 + 扫站牌码 · 免费</span></div></div></div>
          <div class="bp-det-sec"><div class="bp-det-row">${I('star', 18)}<div><b>全城 ${h.people} 人找到</b><span>集齐 12 枚基础印章后，加上它可以升级为金卡</span></div></div></div>`
        : `<p class="bp-p">它只在特定的时候出现。没人知道它长什么样，找到以前只能看到剪影。</p>
          <div class="bp-det-sec"><div class="bp-det-row">${I('sparkle', 18)}<div><b>线索</b><span>${esc(h.hint)}</span></div></div></div>
          <div class="bp-det-sec"><div class="bp-det-row">${I('gift', 18)}<div><b>找到它会怎样</b><span>集齐 12 枚后，奖励从白卡升级为金卡。隐藏款也是免费的。</span></div></div></div>`}
        </div>${found ? `<div class="dock-legal"><button class="btn primary"${at({ sheet: 'bp-share' })}>分享 3:4 卡片</button></div>` : `<div class="dock-legal"><button class="btn primary" data-close>知道了</button></div>`}` };
    }
    const s = S.stamps[pick] || S.stamps[0];
    const got = !!s.got || complete;
    const mv = got && s.m && s.m.got;
    const idx = S.stamps.indexOf(s) + 1;
    BP.share.title = s.name + ' · ' + S.name; BP.share.sub = '城瘾 · 季节印章';
    BP.share.art = BP.seal(s.g, mv ? 'merchant' : 'base', 76, mv ? s.m : null);
    const merchant = !s.m ? `<div class="bp-det-row">${I('info', 18)}<div><b>这一站没有商家彩色版</b><span>只有基础印章</span></div></div>`
      : mv ? `<div class="bp-det-row on">${BP.seal(s.g, 'merchant', 36, s.m)}<div><b>${esc(s.m.name)} · 已解锁</b><span>${esc(s.m.got)} 到店核销解锁</span></div></div>`
        : `<div class="bp-det-row">${BP.seal(s.g, 'empty', 36)}<div><b>${esc(s.m.name)} · 未解锁</b><span>在这家店消费任意一单，到店核销后解锁彩色版</span></div><button class="btn secondary small"${at({ push: 'poi-detail', params: { id: 'p1' } })}>看看这家店</button></div>`;
    const art = s.m ? `<div class="bp-det-art two"><figure>${BP.seal(s.g, got ? 'base' : 'empty', 118)}<figcaption>基础版${got ? '' : ' · 未盖'}</figcaption></figure><figure class="${mv ? '' : 'off'}">${BP.seal(s.g, mv ? 'merchant' : 'empty', 118, s.m)}<figcaption>商家彩色版${mv ? '' : ' · 未解锁'}</figcaption></figure></div>`
      : `<div class="bp-det-art">${BP.seal(s.g, got ? 'base' : 'empty', 150)}</div>`;
    const earned = got ? `<div class="bp-det-row on">${I('pin', 18)}<div><b>${esc(s.at)} · 定位 + 扫站牌码</b><span>${esc(s.got || '12月18日 16:20')} · 免费</span></div></div>`
      : `<div class="bp-det-row">${I('pin', 18)}<div><b>到${esc(s.at)}盖章</b><span>打开定位，扫站牌上的码。免费，不用买东西。</span></div></div>`;
    return { tall: true, title: s.name, sub: `${S.name} · 第 ${idx} / ${S.total} 枚`, lead: got ? { icon: 'share', label: '分享', on: { sheet: 'bp-share' } } : null, html: `<div class="bp-det">
      ${art}
      <div class="bp-det-sec"><div class="bp-sh">怎么得到</div>${earned}</div>
      <div class="bp-det-sec"><div class="bp-sh">商家彩色版</div>${merchant}<p class="bp-p dim">彩色版只是纪念，不计入集齐。基础印章永远免费。</p></div>
      <div class="bp-det-sec"><div class="bp-sh">所属印章册</div><div class="bp-det-row" role="button" data-close>${BP.seal('园', 'base', 36)}<div><b>${esc(S.name)}</b><span>${esc(S.from)} – ${esc(S.to)} · 全城 ${esc(s.people)} 人盖到这一枚</span></div></div></div>
    </div>${got ? `<div class="dock-legal"><button class="btn primary"${at({ sheet: 'bp-share' })}>分享 3:4 卡片</button><button class="btn line"${at({ toast: '已在地图上标出' + s.at })}>在地图上看</button></div>`
      : `<div class="dock-legal"><button class="btn primary"${at({ push: 'stamp-earn', pstate: 'locating' })}>去${esc(s.at)}</button></div>`}` };
  }

  /* ======================= stamp-earn (E · full-screen cover) ======================= */
  const ST = S.stamps[9]; // 露香园, the next one
  P.page({
    id: 'stamp-earn', title: '盖章', area: BP.AREA1, route: null, nav: false, large: false, dockHide: true,
    states: ['locating', 'normal', 'scan', 'earned', 'merchant', 'far', 'already', 'bad-code', 'loc-denied'],
    render: ({ state }) => {
      const x = `<button class="glass-btn bp-x" data-back aria-label="关闭">${I('xmark', 18)}</button>`;
      const head = (k, t, s) => `<div class="bp-earn-hd"><small>${k}</small><b>${t}</b>${s ? `<span>${s}</span>` : ''}</div>`;
      const free = '<p class="bp-earn-free">基础印章永远免费 · 不用买东西</p>';
      if (state === 'scan') {
        return `<div class="bp-earn scan">${x}<div class="bp-cam" style="background-image:url(assets/shanghai-slice.jpg)"><div class="bp-vf"><i></i><i></i><i></i><i></i><span class="bp-scanline"></span></div></div>
          ${head('露香园站 · 12 米', '对准站牌上的码', '码在站牌右下角，晚上会亮')}
          <div class="bp-earn-acts"><button class="btn primary" data-busy data-busy-then='{"state":"earned"}'>模拟扫到站牌码</button><button class="btn line"${at({ toast: '已打开手电筒' })}>打开手电筒</button></div></div>`;
      }
      if (state === 'earned' || state === 'merchant') {
        const m = state === 'merchant';
        const mm = S.stamps[0].m;
        return `<div class="bp-earn done">${x}<div class="bp-earn-stage">${m ? `<div class="bp-flip">${BP.seal('园', 'base', 170, null, 'face back')}${BP.seal('园', 'merchant', 170, mm, 'face front')}</div>` : `<div class="bp-press">${BP.seal(ST.g, 'base', 170)}</div>`}</div>
          ${m ? head('绿波廊 · 到店核销', '商家彩色版已解锁', '豫园 · 冬季·老城') : head('露香园 · 基础印章', '盖好了', '冬季·老城 10 / 12 · 还差 2 枚')}
          ${m ? '<p class="bp-earn-free">彩色版只是纪念，不影响集齐</p>' : free}
          <div class="bp-earn-acts"><button class="btn primary"${at({ push: 'stamp-set' })}>查看印章册</button><button class="btn line" data-back>完成</button></div></div>`;
      }
      const map = `<div class="bp-earn-map" style="background-image:url(assets/gameplay/map-9914601-dark.jpg)"><span class="bp-geo${state === 'far' ? ' far' : ''}${state === 'locating' ? ' wait' : ''}"><i></i></span><span class="bp-sta">${BP.seal(ST.g, state === 'already' ? 'base' : 'empty', 44)}<b>露香园站</b></span>${BP.shenTu()}</div>`;
      const body = {
        locating: [head('冬季·老城 · 第 10 枚', '正在确认你在不在站点', '只用这一次定位，不记录轨迹'), '<div class="bp-earn-acts"><button class="btn primary" disabled>定位中…</button></div>'],
        normal: [head('露香园站 · 距离 12 米', '你已经在站点了', '下一步：扫站牌上的码'), `${free}<div class="bp-earn-acts"><button class="btn primary"${at({ state: 'scan' })}>扫站牌码</button></div>`],
        far: [head('露香园站 · 距离 340 米', '再走近一点', '进入站点 50 米内才能盖章'), `<div class="bp-earn-acts"><button class="btn primary"${at({ toast: '已打开步行导航' })}>步行导航</button><button class="btn line"${at({ busy: '', 'busy-then': { state: 'normal' } })}>重新定位</button></div>`],
        already: [head('露香园站', '今天已经盖过了', '每一站的基础印章，一人一枚'), `<div class="bp-earn-acts"><button class="btn primary"${at({ push: 'stamp-set' })}>查看印章册</button></div>`],
        'bad-code': [head('露香园站 · 12 米', '这个码不是这一站的', '请扫露香园站站牌上的码'), `<div class="bp-earn-acts"><button class="btn primary"${at({ state: 'scan' })}>重新扫码</button><button class="btn line"${at({ sheet: 'bp-plate-help' })}>找不到站牌码</button></div>`],
        'loc-denied': [head('露香园站', '需要定位才能盖章', '只在盖章这一刻用一次定位'), `<div class="bp-earn-acts"><button class="btn primary"${at({ dialog: { title: '去设置里开启定位？', msg: '选择“使用 App 期间”即可。', ok: '去设置', then: { state: 'normal' } } })}>去设置开启</button></div>`],
      }[state];
      return `<div class="bp-earn">${x}${map}${body[0]}${body[1]}</div>`;
    },
    sheets: {
      'bp-plate-help': () => ({ medium: true, html: `<h4>找不到站牌码</h4><div class="pad gap12"><p class="bp-p">站牌码在每个站点牌子的右下角，夜里会亮。站牌坏了或被挡住时，可以在定位范围内让附近的合作商家帮你盖。</p><button class="btn primary"${at({ toast: '已通知站点维护，谢谢反馈' })}>报告站牌问题</button></div>` }),
    },
    bind: (root, ctx) => {
      BP.hideDock(root);
      if (ctx.state === 'locating') setTimeout(() => { if (root.isConnected && P.nav) P.nav.setState('normal'); }, 1800);
      if (ctx.state === 'earned' && navigator.vibrate) { try { navigator.vibrate([14, 24, 18]); } catch (_) { /* haptic: .success */ } }
    },
  });

  /* ======================= set-reward (F · push) ======================= */
  let tier = 'pin';
  let shop = 0;
  P.page({
    id: 'set-reward', title: '集齐奖励', area: BP.AREA1, route: null,
    states: ['normal', 'claim-gold', 'locked', 'claimed', 'picked-up', 'sold-out', 'expired'],
    nav: { title: '集齐奖励' },
    render: ({ state }) => {
      const gold = state === 'claim-gold';
      const R = S.reward;
      const item = (k) => (k === 'pin' ? '珐琅徽章' : '明信片');
      const art = `<div class="bp-rw-art">${tier === 'pin' ? `<span class="bp-pin${gold ? ' gold' : ''}">${BP.seal('园', gold ? 'hidden-found' : 'base', 96)}<i>#${R.no}</i></span>` : `<span class="bp-pc${gold ? ' gold' : ''}"><img src="assets/gameplay/xm-sh.jpg" alt=""><span>${BP.seal('园', gold ? 'hidden-found' : 'base', 34)}</span><b>冬季·老城</b><small>#${R.no} / ${R.total}</small></span>`}</div>`;
      const seg = `<div class="bp-sh-seg" role="radiogroup" aria-label="奖励">${['pin', 'card'].map((k) => `<button role="radio" aria-checked="${tier === k}" class="${tier === k ? 'on' : ''}" data-bp-tier="${k}">${item(k)}</button>`).join('')}</div>`;
      const tierRow = `<div class="bp-tier"><span class="bp-tag ${gold ? 'gold' : ''}">${gold ? '金卡' : '白卡'}</span><div><b>${gold ? '集齐 12 枚 + 隐藏款' : '集齐 12 枚基础印章'}</b><span>${gold ? '金色款，只看你找没找到隐藏款，不看消费' : '找到隐藏款可升级为金卡'}</span></div></div>`;
      const stock = `<div class="bp-stock"><div class="bp-prog"><i style="width:${((R.total - R.left) / R.total) * 100}%"></i></div><span>限量 ${R.total} · 已领 ${R.total - R.left} · 还剩 ${R.left}</span></div>`;
      const terms = '<p class="legal-pin">免费领取 · 每人限 1 份 · 不能交易，可转赠好友 · 号码保留 14 天</p>';
      if (state === 'locked') {
        return `${art}<div class="bp-rw-tx"><b>冬季·老城 限量${item(tier)}</b><span>还差 3 枚就能免费领取</span></div>${seg}<div class="bp-set-bar"><div class="bp-prog"><i style="width:75%"></i></div></div><p class="bp-foot c">9 / 12 · 露香园、乔家路、书隐楼</p>${stock}${fair()}<div style="height:170px"></div>
          <div class="dock-legal">${terms}<button class="btn primary"${at({ push: 'stamp-set' })}>去集印章</button></div>`;
      }
      if (state === 'sold-out' || state === 'expired') {
        const so = state === 'sold-out';
        return `${art.replace('bp-rw-art', 'bp-rw-art off')}<div class="bp-rw-tx"><b>${so ? `${R.total} 份已全部领完` : '号码已过期'}</b><span>${so ? '你的 12 枚基础印章仍在册子里，集齐的记录也在' : '#378 保留了 14 天没有领取，已退回给其他人'}</span></div>
          <div class="group" style="margin-top:18px"><div class="cell"><div class="tx"><b>下一季开始时提醒我</b><span>只提醒一次</span></div><button class="toggle on" data-toggle aria-label="下一季开始时提醒我"></button></div></div><div style="height:130px"></div>
          <div class="dock-legal"><button class="btn primary"${at({ push: 'passport-sets' })}>看看其他印章册</button></div>`;
      }
      if (state === 'claimed' || state === 'picked-up') {
        const sh = S.shops[shop];
        const done = state === 'picked-up';
        return `<div class="bp-pass${done ? ' used' : ''}"><div class="bp-pass-top">${BP.seal('园', 'base', 44)}<div><small>冬季·老城 · ${item(tier)}</small><b>#${R.no} / ${R.total}</b></div>${done ? '<em>已领取</em>' : ''}</div>
          <div class="bp-pass-code"><span class="bp-qr" aria-hidden="true">${Array.from({ length: 49 }, (_, i) => `<i class="${(i * 7 + (i >> 2) * 3) % 5 < 2 || [0, 1, 7, 8, 5, 6, 12, 13, 35, 36, 42, 43].includes(i) ? 'on' : ''}"></i>`).join('')}</span><div><small>取件码</small><b translate="no">739 201</b><span>${done ? '12月20日 14:32 已在店内领取' : '到店出示给店员 · 保留至 1月1日'}</span></div></div>
          <div class="bp-pass-shop"><b>${esc(sh.name)}</b><span>${esc(sh.addr)} · ${esc(sh.dist)}</span><span>营业 ${esc(sh.hours)}</span></div></div>
          ${done ? '' : `<div class="group" style="margin-top:16px"><div role="button" class="cell"${at({ toast: '已打开步行导航' })}><div class="tx"><b>导航到店</b></div>${I('chev', 14)}</div><div role="button" class="cell"${at({ asheet: { title: '换一家店领取', items: S.shops.map((x, i) => ({ t: x.name + ' · ' + x.dist, toast: '已改到 ' + x.name })) } })}><div class="tx"><b>换一家店领取</b></div>${I('chev', 14)}</div><div role="button" class="cell"${at({ dialog: { title: '转赠给好友？', msg: '转赠后取件码会发给好友，你这一份就没有了。不能卖，也不能换。', ok: '选择好友', then: { push: 'follow-list' } } })}><div class="tx"><b>转赠给好友</b></div>${I('chev', 14)}</div></div>
          <div class="group" style="margin-top:16px"><div role="button" class="cell destructive"${at({ dialog: { title: '放弃领取？', msg: '号码会退回给其他人，之后不能再领这一季的奖励。', ok: '放弃领取', cancel: '再想想', danger: true, alert: true, then: { state: 'normal' } } })}><div class="tx"><b>放弃领取</b></div></div></div>`}
          <div style="height:40px"></div>`;
      }
      return `${art}<div class="bp-rw-tx"><b>冬季·老城 限量${item(tier)}</b><span>你已集齐 12 枚${gold ? ' + 隐藏款' : ''}，这一份是你的</span></div>${seg}${tierRow}${stock}
        <div class="bp-sec">选一家店自取<small>到店出示取件码</small></div>
        <div class="group bp-shops">${S.shops.map((x, i) => `<button class="cell" data-bp-shop="${i}" role="radio" aria-checked="${shop === i}"><span class="bp-radio${shop === i ? ' on' : ''}"></span><div class="tx"><b>${esc(x.name)}</b><span>${esc(x.addr)} · ${esc(x.dist)} · 剩 ${x.left} 份</span></div></button>`).join('')}</div>
        <div style="height:190px"></div>
        <div class="dock-legal">${terms}<button class="btn primary" data-bp-claim>免费领取 #${R.no}</button></div>`;
    },
    bind: (root, ctx) => {
      root.addEventListener('click', (e) => {
        const t = e.target.closest('[data-bp-tier]'); if (t) { tier = t.dataset.bpTier; P.nav.setState(ctx.state); return; }
        const s = e.target.closest('[data-bp-shop]'); if (s) { shop = +s.dataset.bpShop; root.querySelectorAll('[data-bp-shop]').forEach((x, i) => { x.setAttribute('aria-checked', String(i === shop)); x.querySelector('.bp-radio').classList.toggle('on', i === shop); }); return; }
        if (e.target.closest('[data-bp-claim]')) P.openDialog({ title: `领取 #${S.reward.no} / ${S.reward.total}？`, msg: `号码为你保留 14 天，到「${S.shops[shop].name}」出示取件码领取。`, ok: '领取', cancel: '取消', then: { state: 'claimed' } });
      });
    },
  });

  /* ======================= entry points in existing pages ======================= */
  const start0 = P.start;
  P.start = function () {
    try {
      const al = P.pages['p3-stamp-album'];
      if (al) {
        const r0 = al.render;
        al.render = (ctx) => { const h = r0(ctx); if (ctx.state !== 'normal') return h; const s = BP.sets[0]; return h.replace(/(<div class="bw-fill")/, `<button class="bp-entry"${at({ push: 'passport-sets' })}>${BP.ring(s.got, s.total, 52, s.tone)}<span><small>季节印章 · 新</small><b>${esc(s.name)}</b><span>${esc(s.when)}</span></span>${I('chev', 14)}</button>$1`); };
      }
    } catch (e) { console.error(e); }
    return start0.apply(this, arguments);
  };

  const st = document.createElement('style');
  st.textContent = `
.bp-hero{display:flex;align-items:center;gap:18px;width:calc(100% - 32px);margin:4px 16px 14px;padding:18px;border:0;border-radius:24px;background:linear-gradient(150deg,#2A1416,#16090A);color:inherit;text-align:left;cursor:pointer}
.bp-hero.guest{flex-direction:column;align-items:flex-start;gap:6px;background:#1C1C1E}.bp-hero.guest b{font:700 19px var(--sysd)}.bp-hero.guest span{color:var(--ink3);font-size:14px}.bp-hero.guest .btn{margin-top:8px;width:auto;padding:0 22px}
.bp-hero-tx{display:flex;flex-direction:column;gap:4px;min-width:0}.bp-hero-tx small{font-size:12px;color:#FF8A8A;font-weight:600}.bp-hero-tx b{font:800 24px var(--sysd)}.bp-hero-tx span{font-size:14px;color:var(--ink2);line-height:1.4}
.bp-setl{display:flex;flex-direction:column;gap:8px;margin:0 16px}
.bp-setc{display:flex;align-items:center;gap:14px;padding:12px 14px;border:0;border-radius:20px;background:#1C1C1E;color:inherit;text-align:left;cursor:pointer;transition:transform .18s var(--spring)}
.bp-setc:active,.bp-hero:active,.bp-cell:active,.bp-reward:active{transform:scale(.97)}
.bp-setc.ended{opacity:.62}
.bp-setc-tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}.bp-setc-tx b{font:700 17px var(--sysd)}.bp-setc-tx span{font-size:13px;color:var(--ink3)}.bp-setc-tx em{font-style:normal;font-size:12px;color:#D6B25E}
.bp-setc-art{width:74px;display:grid;place-items:center}
.bp-foot{margin:18px 20px 30px;font-size:13px;line-height:1.5;color:var(--ink3)}.bp-foot.c{text-align:center;margin:8px 20px 14px}
.bp-set-hd{display:flex;align-items:center;gap:18px;margin:0 20px}
.bp-set-tx{display:flex;flex-direction:column;gap:5px;min-width:0}.bp-set-tx small{font-size:12px;color:#FF8A8A;font-weight:600}.bp-set-tx b{font:800 21px/1.25 var(--sysd)}.bp-set-tx span{font-size:13px;color:var(--ink3)}
.bp-set-bar{margin:16px 20px 14px}
.bp-prog{height:8px;border-radius:4px;background:rgba(255,255,255,.1);overflow:hidden}.bp-prog i{display:block;height:100%;border-radius:4px;background:#C8102E;transform-origin:left;animation:bpFill .9s var(--ease) both}
@keyframes bpFill{from{transform:scaleX(0)}}
.bp-reward{display:flex;align-items:center;gap:12px;width:calc(100% - 32px);margin:0 16px 10px;padding:12px 14px;border:0;border-radius:18px;background:#1C1C1E;color:inherit;text-align:left;cursor:pointer}
.bp-reward div{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}.bp-reward b{font-size:15px}.bp-reward div span{font-size:12px;color:var(--ink3)}
.bp-reward em{font-style:normal;font-size:12px;font-weight:700;color:#000;background:#30D158;border-radius:10px;padding:3px 8px}
.bp-reward.ended{opacity:.7;cursor:default}
.bp-pin{position:relative;display:grid;place-items:center;width:150px;height:150px;border-radius:50%;background:radial-gradient(circle at 35% 30%,#3A3A3C,#141416);box-shadow:inset 0 0 0 6px #B8B8BC,inset 0 0 0 9px #6E6E73,0 18px 40px rgba(0,0,0,.55)}
.bp-pin.gold{box-shadow:inset 0 0 0 6px #E9CF8A,inset 0 0 0 9px #9C7A2E,0 18px 40px rgba(0,0,0,.55),0 0 50px rgba(214,178,94,.3)}
.bp-pin i{position:absolute;bottom:18px;font:700 11px var(--mono);font-style:normal;color:#C7C7CC}
.bp-pin.sm{width:52px;height:52px;flex:none;box-shadow:inset 0 0 0 3px #B8B8BC,inset 0 0 0 4px #6E6E73}
.bp-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:6px 4px;margin:0 12px}
.bp-cell{position:relative;display:flex;flex-direction:column;align-items:center;gap:6px;padding:10px 2px 12px;border:0;background:none;color:inherit;cursor:pointer;transition:transform .18s var(--spring)}
.bp-cell b{font:600 14px var(--sys);margin-top:4px}.bp-cell small{font-size:11px;color:var(--ink3)}
.bp-mdot{position:absolute;top:8px;right:calc(50% - 42px);width:9px;height:9px;border-radius:50%;background:#FF453A;border:2px solid #0A0A0B}
.bp-hid{display:flex;align-items:center;gap:14px;width:calc(100% - 32px);margin:0 16px;padding:12px 14px;border:0;border-radius:20px;background:#1C1C1E;color:inherit;text-align:left;cursor:pointer}
.bp-hid>span:not(.bp-seal){flex:1;display:flex;flex-direction:column;gap:3px}.bp-hid b{font:700 16px var(--sysd)}.bp-hid small{font-size:13px;color:var(--ink3);line-height:1.4}
.bp-rule{display:flex;gap:14px;align-items:flex-start}.bp-rule div{display:flex;flex-direction:column;gap:3px}.bp-rule b{font-size:16px}.bp-rule div span{font-size:14px;color:var(--ink3);line-height:1.45}
.bp-rule-ic{flex:none;width:40px;height:40px;border-radius:12px;background:#2C2C2E;display:grid;place-items:center}
.bp-det{padding:0 16px 16px}
.bp-det-art{display:flex;justify-content:center;padding:10px 0 18px}
.bp-det-art.two{gap:22px}.bp-det-art figure{margin:0;display:flex;flex-direction:column;align-items:center;gap:10px}.bp-det-art figcaption{font-size:12px;color:var(--ink3)}
.bp-det-art figure.off .bp-seal{opacity:.7}
.bp-det-sec{margin:14px 0 0}
.bp-sh{font:600 13px var(--sys);color:var(--ink3);margin:0 4px 8px}
.bp-det-row{display:flex;align-items:center;gap:12px;padding:12px 14px;border-radius:16px;background:#2C2C2E;margin:0 0 8px;color:var(--ink2)}
.bp-det-row>svg{flex:none;color:var(--ink3)}
.bp-det-row div{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}.bp-det-row b{font-size:15px;color:var(--ink)}.bp-det-row div span{font-size:13px;color:var(--ink3);line-height:1.4}
.bp-det-row .btn{flex:none}
.bp-entry{display:flex;align-items:center;gap:14px;width:calc(100% - 32px);margin:8px 16px 4px;padding:12px 14px;border:0;border-radius:20px;background:#1C1C1E;color:inherit;text-align:left;cursor:pointer}
.bp-entry>span:not(.bp-ring){flex:1;display:flex;flex-direction:column;gap:2px}.bp-entry small{font-size:12px;color:#FF8A8A;font-weight:600}.bp-entry b{font:700 17px var(--sysd)}.bp-entry>span>span{font-size:12px;color:var(--ink3)}
/* earn cover */
.bp-earn{position:absolute;inset:0;background:#000;display:flex;flex-direction:column}
.bp-x{position:absolute;left:16px;top:58px;z-index:5}
.bp-earn-map{position:relative;height:420px;background:center/cover;flex:none}
.bp-earn-map::after{content:"";position:absolute;inset:0;background:linear-gradient(rgba(0,0,0,.2),rgba(0,0,0,0) 40%,#000)}
.bp-earn-map .bp-shentu{position:absolute;right:10px;bottom:10px;z-index:2;color:#fff}
.bp-geo{position:absolute;left:46%;top:56%;z-index:1;width:18px;height:18px;border-radius:50%;background:#0A84FF;border:3px solid #fff;box-shadow:0 0 0 12px rgba(10,132,255,.22)}
.bp-geo.far{left:22%;top:78%}
.bp-geo.wait{animation:bpPulse 1.2s ease-in-out infinite}
@keyframes bpPulse{50%{box-shadow:0 0 0 26px rgba(10,132,255,.08)}}
.bp-sta{position:absolute;left:50%;top:38%;z-index:1;display:flex;flex-direction:column;align-items:center;gap:6px;transform:translateX(-30%)}
.bp-sta b{font-size:12px;background:rgba(0,0,0,.6);padding:2px 8px;border-radius:8px}
.bp-earn-hd{padding:8px 24px 0;display:flex;flex-direction:column;gap:6px}
.bp-earn-hd small{font-size:13px;color:var(--ink3);font-weight:600}.bp-earn-hd b{font:800 30px/1.15 var(--sysd)}.bp-earn-hd span{font-size:15px;color:var(--ink2)}
.bp-earn-free{margin:14px 24px 0;font-size:13px;color:#FF8A8A}
.bp-earn-acts{margin-top:auto;padding:0 20px 40px;display:flex;flex-direction:column;gap:10px}
.bp-earn.scan .bp-cam{position:relative;height:440px;flex:none;background:center/cover}
.bp-vf{position:absolute;left:50%;top:52%;width:210px;height:210px;transform:translate(-50%,-50%)}
.bp-vf i{position:absolute;width:38px;height:38px;border:4px solid #fff}
.bp-vf i:nth-child(1){left:0;top:0;border-right:0;border-bottom:0;border-radius:14px 0 0 0}.bp-vf i:nth-child(2){right:0;top:0;border-left:0;border-bottom:0;border-radius:0 14px 0 0}
.bp-vf i:nth-child(3){left:0;bottom:0;border-right:0;border-top:0;border-radius:0 0 0 14px}.bp-vf i:nth-child(4){right:0;bottom:0;border-left:0;border-top:0;border-radius:0 0 14px 0}
.bp-scanline{position:absolute;left:12px;right:12px;top:10%;height:2px;background:#fff;box-shadow:0 0 12px #fff;animation:bpScan 2s ease-in-out infinite alternate}
@keyframes bpScan{to{top:88%}}
.bp-earn-stage{height:420px;flex:none;display:grid;place-items:center;background:radial-gradient(60% 50% at 50% 50%,rgba(200,16,46,.22),transparent)}
.bp-press{animation:bpPress .7s var(--spring) .15s both}
@keyframes bpPress{0%{transform:scale(1.9);opacity:0}55%{transform:scale(.92);opacity:1}100%{transform:none}}
.bp-flip{position:relative;width:170px;height:170px;transform-style:preserve-3d;animation:bpFlip 1.1s var(--spring) .3s both}
.bp-flip .face{position:absolute;inset:0;backface-visibility:hidden;-webkit-backface-visibility:hidden}
.bp-flip .front{transform:rotateY(180deg) rotate(-4deg)}
@keyframes bpFlip{from{transform:rotateY(0)}to{transform:rotateY(180deg)}}
/* reward */
.bp-rw-art{display:flex;justify-content:center;padding:14px 0 18px}.bp-rw-art.off{opacity:.45;filter:grayscale(1)}
.bp-pc{position:relative;width:260px;height:172px;border-radius:12px;overflow:hidden;background:#F4F1EA;display:flex;box-shadow:0 18px 40px rgba(0,0,0,.5)}
.bp-pc.gold{background:linear-gradient(140deg,#F4E7C4,#D6B25E)}
.bp-pc img{width:64%;height:100%;object-fit:cover}
.bp-pc>span{position:absolute;right:12px;top:12px}
.bp-pc b{position:absolute;right:10px;bottom:30px;width:30%;font:800 14px "Songti SC",serif;color:#1B1712;text-align:center}
.bp-pc small{position:absolute;right:10px;bottom:12px;width:30%;text-align:center;font:600 10px var(--mono);color:#8A6F4C}
.bp-rw-tx{text-align:center;padding:0 24px 16px;display:flex;flex-direction:column;gap:6px}.bp-rw-tx b{font:800 22px var(--sysd)}.bp-rw-tx span{font-size:14px;color:var(--ink3)}
.bp-tier{display:flex;align-items:center;gap:12px;margin:0 16px 12px;padding:12px 14px;border-radius:16px;background:#1C1C1E}
.bp-tier div{display:flex;flex-direction:column;gap:2px}.bp-tier b{font-size:15px}.bp-tier div span{font-size:12px;color:var(--ink3)}
.bp-tag{flex:none;font:800 12px var(--sys);padding:4px 10px;border-radius:10px;background:#F4F1EA;color:#1B1712}.bp-tag.gold{background:linear-gradient(140deg,#F4E7C4,#D6B25E);color:#5A3B10}
.bp-stock{margin:0 20px 14px;display:flex;flex-direction:column;gap:8px}.bp-stock span{font-size:12px;color:var(--ink3)}
.bp-stock .bp-prog i{background:#F8F8F8}
.bp-shops .cell{width:100%;border:0;background:none;color:inherit;text-align:left;font:inherit}
.bp-radio{flex:none;width:22px;height:22px;border-radius:50%;border:2px solid #636366;margin-right:12px}.bp-radio.on{border:7px solid #0A84FF}
.bp-pass{margin:6px 16px 0;border-radius:24px;background:#F4F1EA;color:#1B1712;overflow:hidden}
.bp-pass.used{opacity:.75}
.bp-pass-top{display:flex;align-items:center;gap:12px;padding:16px 18px}.bp-pass-top div{flex:1;display:flex;flex-direction:column;gap:2px}.bp-pass-top small{font-size:12px;color:#8A6F4C;font-weight:600}.bp-pass-top b{font:900 30px var(--mono);letter-spacing:-1px}
.bp-pass-top em{font-style:normal;font-size:12px;font-weight:700;background:#1B1712;color:#F4F1EA;border-radius:10px;padding:3px 9px}
.bp-pass-code{display:flex;align-items:center;gap:16px;padding:16px 18px;border-top:1.5px dashed rgba(27,23,18,.25);border-bottom:1.5px dashed rgba(27,23,18,.25)}
.bp-pass-code div{display:flex;flex-direction:column;gap:3px}.bp-pass-code small{font-size:12px;color:#8A6F4C}.bp-pass-code b{font:800 28px var(--mono);letter-spacing:2px}.bp-pass-code span{font-size:12px;color:#6B5A44}
.bp-qr{flex:none;display:grid;grid-template-columns:repeat(7,1fr);gap:2px;width:92px;height:92px;padding:6px;background:#fff;border-radius:10px}
.bp-qr i{background:transparent;border-radius:1px}.bp-qr i.on{background:#1B1712}
.bp-pass.used .bp-qr{filter:blur(3px)}
.bp-pass-shop{padding:14px 18px 18px;display:flex;flex-direction:column;gap:3px}.bp-pass-shop b{font-size:16px}.bp-pass-shop span{font-size:13px;color:#6B5A44}
@media (prefers-reduced-motion:reduce){.bp-press,.bp-flip,.bp-prog i,.bp-scanline,.bp-geo.wait{animation:none!important}.bp-flip{transform:rotateY(180deg)}}
`;
  document.head.appendChild(st);
})(window.Proto);
