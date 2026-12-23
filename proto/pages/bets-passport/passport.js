/* Bet 1 — fair stamp passport. 12-19 owner redesign: dark and badge-led, the stamps are the mini-program's enamel
   pins (assets/badges, rendered with badge-wall enamel-pin.js). passport-sets (Garmin badges + WHOOP filter chips +
   Mindvalley recent row + Tripadvisor progress-on-badge), stamp-set (season header + Garmin Earned / Available,
   staggered pins, no cards), stamp-detail tall sheet type D (Garmin badge detail: big pin, date, related), stamp-earn cover (metro station counter → GPS + plate code; onb-stamp press), set-reward
   (Pikmin postcard tiers + metro limited book pickup). See REFERENCES.md. Base stamps are always free; the
   merchant colour version is a keepsake and never counts toward completing a set. */
(function (P) {
  'use strict';
  const BP = P.bp, esc = P.esc, I = P.icon, at = BP.at;
  // R5: English for the strings this lane added (i18n.js is shared; pages may extend window.__EN)
  Object.assign(window.__EN = window.__EN || {}, {"公平规则": "Fair rules", "基础印章永远免费": "Base stamps are always free", "到站定位 + 扫站牌码，不用消费": "Locate at the stop + scan the sign, no purchase", "到店核销解锁 · 不计入集齐": "Unlocked in store · not counted", "免费 · 每人 1 份 · 可转赠，不能交易": "Free · one each · giftable, not tradable", "还没有季节印章": "No seasonal stamps yet", "上新时通知你": "We'll tell you when one opens", "再盖 3 枚 · 领限量编号徽章": "3 more for a numbered pin", "登录后记录进度": "Sign in to track progress", "奖励已停领 · 印章一直留着": "Rewards closed · stamps stay", "商家彩色版": "Merchant colour version", "集齐 12 枚 + 它 = 金卡": "All 12 + this = gold card", "还没出现": "Not found yet", "找到前只显示剪影": "Silhouette until found", "奖励升级": "Reward upgrade", "白卡 → 金卡 · 免费": "White → gold · free", "正在定位": "Locating", "只用这一次，不记录轨迹": "Used once, no route recorded", "你到站了": "You're at the stop", "扫站牌码盖章": "Scan the sign to stamp", "对准站牌码": "Aim at the sign code", "站牌右下角": "Bottom right of the sign", "再走近一点": "Get a little closer", "50 米内可盖章": "Stamp within 50 m", "已经盖过了": "Already stamped", "每站一人一枚": "One per person per stop", "不是这一站的码": "Not this stop's code", "请扫露香园站站牌": "Scan the Luxiang Garden sign", "需要定位": "Location needed", "只在盖章时用一次": "Used once while stamping", "位置": "Where", "站牌右下角 · 夜里会亮": "Bottom right · lit at night", "站牌损坏": "Sign damaged", "附近合作商家可代盖": "A partner shop nearby can stamp", "限量": "Limited", "已领": "Claimed", "还剩": "Left", "免费 · 每人 1 份 · 可转赠 · 保留 14 天": "Free · one each · giftable · held 14 days", "找到隐藏款 · 与消费无关": "Found the hidden stamp · not spending", "找到隐藏款升级金卡": "Find the hidden stamp for gold", "取件店": "Pickup shop", "到店出示 · 保留至 1月1日": "Show in store · held until Jan 1", "你的印章和集齐记录都在": "Your stamps and record stay", "#378 超过 14 天未领": "#378 not picked up in 14 days", "待领取": "To pick up", "已领取": "Picked up", "地址": "Address", "营业": "Hours", "取件码会发给好友。": "The pickup code goes to your friend.", "号码会退回，本季不能再领。": "The number is released; no reward this season.", "选一家店自取": "Pick a shop", "最近盖到": "Recent", "印章册": "Stamp books", "隐藏款": "Hidden stamp", "全部": "All"});
  const S = BP.set;
  // R5 (owner-1219f): policy lives behind one 规则 row (DESIGN-STANDARD §1), drawn as an inset-grouped NavigationLink row
  const fair = () => `<div class="r5-gap"></div>${P.r5.list([{ icon: 'check', tint: '#1F6E5A', title: '公平规则', sub: '基础印章永远免费', on: { sheet: 'bp-rules' } }])}<div class="r5-gap"></div>`;
  // R5: filters are Picker(.segmented) (NATIVE-RULES §2), not chips
  const segBtns = (attr, items) => `<div class="seg cyt cyt-segmented bp-seg5" role="tablist" data-seg>${'<span class="thumb"></span>'}${items.map(([k, t, c], i) => `<button role="tab" aria-selected="${!i}" class="${i ? '' : 'sel on'}" data-p="${i}" ${attr}="${k}"><span class="lb">${t} ${c}</span></button>`).join('')}</div>`;
  const glyphs = () => S.stamps.map((x) => ({ g: x.g, n: x.name }));

  P.sheets['bp-rules'] = () => ({ medium: true, html: `<h4>公平规则</h4><div class="pad gap12">
    <div class="bp-rule">${BP.seal('园', 'base', 40)}<div><b>基础印章永远免费</b><span>到站定位 + 扫站牌码，不用消费</span></div></div>
    <div class="bp-rule">${BP.seal('园', 'merchant', 40, S.stamps[0].m)}<div><b>商家彩色版只是纪念</b><span>到店核销解锁 · 不计入集齐</span></div></div>
    <div class="bp-rule"><span class="bp-rule-ic">${I('gift', 20)}</span><div><b>集齐只看基础印章</b><span>免费 · 每人 1 份 · 可转赠，不能交易</span></div></div>
  </div>` });

  /* ======================= passport-sets =======================
     12-19 redesign (owner: "too rigid, the stamps look bad"): dark and badge-led. Season header with the set's
     enamel pin, time left and progress (Garmin / WHOOP challenge header); filter chips (WHOOP); a row of the stamps
     you got most recently, large (Mindvalley "recent"); then each book as a big badge with its progress on the
     badge (Tripadvisor 1/5) — no cards, no borders. Ended books are dim; a book you haven't started is a line-art
     silhouette. */
  const KIND = { limited: '限时', always: '常驻', ended: '已结束' };
  const setBadge = (s, guest, i) => {
    const started = !guest && s.got > 0;
    const on = s.id === 'winter-old' ? { push: 'stamp-set' } : s.kind === 'ended' ? { push: 'stamp-set', pstate: 'ended' } : { toast: s.name + ' · ' + s.got + ' / ' + s.total };
    const pct = s.total ? Math.round((s.got / s.total) * 100) : 0;
    return `<button class="bp-sb${s.kind === 'ended' ? ' ended' : ''}${s.done ? ' done' : ''}" data-bp-kind="${s.kind}" style="--i:${i}"${at(on)} aria-label="${esc(`${s.name}，${KIND[s.kind]}，${guest ? '' : `${s.got} / ${s.total}`}`)}">
      <span class="bp-sb-art">${BP.seal(s.glyph, started ? 'set' : 'set-l', 118)}${guest ? '' : `<span class="bp-sb-n${s.done ? ' done' : ''}">${s.done ? '已集齐' : `${s.got}/${s.total}`}</span>`}</span>
      <b>${esc(s.name)}</b><small>${esc(s.kind === 'always' && !s.done ? (s.got ? `常驻 · ${pct}%` : '常驻 · 还没开始') : (s.kind === 'limited' ? s.when.split(' · ').pop() : s.when.replace(/^常驻 · /, '')))}</small>${s.hidden ? '<em>含隐藏款</em>' : ''}</button>`;
  };
  P.page({
    id: 'passport-sets', title: '季节印章', area: BP.AREA1, route: null,
    states: ['normal', 'loading', 'empty', 'error', 'signed-out'],
    nav: { title: '季节印章', right: [{ icon: 'info', label: '公平规则', on: { sheet: 'bp-rules' } }] },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="bp-sk"><i class="hero"></i><div>${'<i></i>'.repeat(4)}</div></div>`;
      if (state === 'error') return ui.error({ title: '印章册没有读到' });
      if (state === 'empty') return `<div class="bp-empty">${BP.seal('?', 'hidden', 132)}<b>还没有季节印章</b><span>上新时通知你</span><button class="btn primary small"${at({ toggle: '已开启', toast: '上新时会提醒你' })}>开启上新提醒</button></div>${fair()}`;
      const guest = state === 'signed-out';
      const cur = BP.sets.find((s) => s.id === 'winter-old');
      // R5 hero (DESIGN-DIRECTION A · passport): enamel pin, serif moment title, big count, the 12 stops as seals
      const hero = `<div class="bp-season r5-pass${guest ? ' guest' : ''}" role="button"${at({ push: 'stamp-set' })}>
        <div class="bp-season-art">${BP.seal(cur.glyph, guest ? 'set-l' : 'set', 168)}</div>
        <small class="r5-kick">本季限定 · 上海</small><b class="r5-moment">${esc(cur.name)}</b>
        <div class="bp-season-meta"><span class="bp-chip-t">${I('clock', 13)}还剩 72 天</span><span>12月1日 – 2月28日</span></div>
        ${guest ? `<p>登录后记录进度</p><button class="btn primary small"${at({ push: 'login' })}>登录</button>`
          : `<div class="r5-pass-n"><b>${cur.got}</b><span>/ ${cur.total}</span></div>${P.r5.seals(glyphs().map((x) => x.g), cur.got, { z: 24, label: `${cur.got} / ${cur.total}` })}<p>再盖 ${cur.total - cur.got} 枚 · 领限量编号徽章</p>`}
      </div>`;
      const recent = guest ? '' : `${P.r5.sec('最近盖到', { t: '全部', on: { push: 'stamp-set' } })}<div class="bp-recent">${S.stamps.filter((x) => x.got).slice(-5).reverse().map((x) => `<button${at({ push: 'stamp-set' })} aria-label="${esc(x.name)}">${BP.seal(x.g, x.m && x.m.got ? 'merchant' : 'base', 92)}<b>${esc(x.name)}</b><small>${esc(x.got.split(' ')[0])}</small></button>`).join('')}</div>`;
      const n = (k) => BP.sets.filter((s) => s.kind === k).length;
      const chips = segBtns('data-bp-chip', [['all', '全部', BP.sets.length], ['limited', '限时', n('limited')], ['always', '常驻', n('always')], ['ended', '已结束', n('ended')]]);
      const wall = `<div class="bp-wall" data-bp-wall>${BP.sets.map((s, i) => setBadge(s, guest, i)).join('')}</div>`;
      return `${hero}${recent}${P.r5.sec('印章册')}${chips}${wall}${fair()}`;
    },
    bind: (root) => {
      root.addEventListener('click', (e) => {
        const c = e.target.closest('[data-bp-chip]'); if (!c) return;
        const k = c.dataset.bpChip;
        root.querySelectorAll('[data-bp-chip]').forEach((x) => { const on = x === c; x.classList.toggle('on', on); x.setAttribute('aria-selected', String(on)); });
        root.querySelectorAll('[data-bp-kind]').forEach((x) => { x.hidden = k !== 'all' && x.dataset.bpKind !== k; });
      });
    },
  });

  /* ======================= stamp-set =======================
     12-19 redesign: season header (big count, time left, thin progress), the reward as the numbered pin itself,
     earned / not yet chips (Garmin Earned / Available), then the 12 pins on a staggered honeycomb with no cards —
     earned pins lit, the rest dim line-art silhouettes; a gold corner dot = this stop has a merchant colour
     version you haven't unlocked. Hidden variant: a "?" silhouette until found. Tap any pin → type-D tall sheet. */
  let pick = 0; // index into S.stamps, or 'h' for the hidden variant
  const cell = (s, i, opts) => {
    const got = !!s.got && !opts.guest;
    const mv = got && s.m && s.m.got;
    return `<button class="bp-cell${got ? ' got' : ''}" data-bp-pick="${i}" data-bp-got="${got ? 1 : 0}" style="--i:${i}" aria-label="${esc(s.name + (got ? ' 已盖' : ' 未盖') + (mv ? ' · 商家彩色版' : ''))}">${BP.seal(s.g, mv ? 'merchant' : got ? 'base' : 'empty', 96)}${s.m && !mv ? '<i class="bp-mdot" aria-hidden="true"></i>' : ''}<b>${esc(s.name)}</b><small>${got ? esc(s.got.split(' ')[0]) : '未盖'}</small></button>`;
  };
  P.page({
    id: 'stamp-set', title: '冬季·老城', area: BP.AREA1, route: null,
    states: ['normal', 'complete', 'complete-hidden', 'ended', 'signed-out', 'loading', 'sheet-base', 'sheet-merchant', 'sheet-empty', 'sheet-hidden', 'sheet-hidden-found'],
    nav: { title: '冬季·老城', right: [{ icon: 'share', label: '分享', on: { sheet: 'bp-share' } }] },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="bp-sk"><i class="hero"></i><div>${'<i></i>'.repeat(6)}</div></div>`;
      const guest = state === 'signed-out';
      const complete = state === 'complete' || state === 'complete-hidden';
      const foundH = state === 'complete-hidden' || state === 'sheet-hidden-found';
      const stamps = S.stamps.map((s) => (complete && !s.got ? Object.assign({}, s, { got: '12月18日 16:20' }) : s));
      const got = guest ? 0 : stamps.filter((s) => s.got).length;
      const ended = state === 'ended';
      const left = ended ? '已结束' : S.left;
      const head = `<div class="bp-shd${ended ? ' ended' : ''}">
        <small>${ended ? '往季' : '本季限定'} · ${esc(S.city)}老城厢 12 站</small>
        <div class="bp-shd-n"><b>${got}</b><span>/ ${S.total}</span></div>
        <div class="bp-season-meta"><span class="bp-chip-t">${I('clock', 13)}${esc(left)}</span><span>${ended ? '11月30日结束' : `${esc(S.from)} – ${esc(S.to)}`}</span></div>
        <div class="r5-shd-seals">${P.r5.seals(stamps.map((x) => x.g), got, { z: 24, cur: !ended && !complete && !guest, label: `${got} / ${S.total}` })}</div>
        <p>${guest ? '登录后记录进度' : complete ? (foundH ? '集齐 12 枚 + 隐藏款 · 金卡' : '已集齐 12 枚 · 白卡') : ended ? '奖励已停领 · 印章一直留着' : `还差 ${S.total - got} 枚 · 下一站 ${esc(S.stamps[got].name)}`}</p>
      </div>`;
      const reward = ended ? '' : `<button class="bp-rwrow"${at({ push: 'set-reward', pstate: complete ? (foundH ? 'claim-gold' : 'normal') : 'locked' })}>${BP.seal('园', foundH ? 'reward-gold' : complete ? 'reward' : 'set-l', 64)}<span><b>${complete ? '免费领取限量编号珐琅徽章' : '集齐 12 枚 · 限量编号珐琅徽章'}</b><small>限量 ${S.reward.total} 枚 · 还剩 ${S.reward.left} 枚 · 到合作商家自取</small></span>${complete ? '<em>可领取</em>' : I('chev', 14)}</button>`;
      const h = S.hidden;
      const chips = segBtns('data-bp-gchip', [['all', '全部', S.total], ['1', '已盖', got], ['0', '未盖', S.total - got]]);
      return `${head}${reward}${chips}
        <div class="bp-hive">${stamps.map((s, i) => cell(s, i, { guest })).join('')}</div>
        ${P.r5.sec('隐藏款')}
        <button class="bp-hid" data-bp-pick="h">${BP.seal(h.g, foundH ? 'hidden-found' : 'hidden', 112)}<span><b>${foundH ? esc(h.name) : '还没出现'}</b><small>${foundH ? '12月18日 21:06 · 全城 37 人找到' : '线索：' + esc(h.hint)}</small></span></button>
        ${fair()}
        <p class="r5-cap"><i class="bp-mdot" aria-hidden="true"></i>商家彩色版</p>`;
    },
    sheets: {
      stamp: (ctx) => stampSheet(ctx),
    },
    bind: (root, ctx) => {
      root.addEventListener('click', (e) => {
        const c = e.target.closest('[data-bp-gchip]');
        if (c) {
          root.querySelectorAll('[data-bp-gchip]').forEach((x) => { const on = x === c; x.classList.toggle('on', on); x.setAttribute('aria-selected', String(on)); });
          root.querySelectorAll('.bp-cell').forEach((x) => { x.hidden = c.dataset.bpGchip !== 'all' && x.dataset.bpGot !== c.dataset.bpGchip; });
          root.querySelector('.bp-hive').classList.toggle('flat', c.dataset.bpGchip !== 'all');
          return;
        }
        const b = e.target.closest('[data-bp-pick]'); if (!b) return;
        pick = b.dataset.bpPick === 'h' ? 'h' : +b.dataset.bpPick; P.openSheet('stamp');
      });
      const pre = { 'sheet-base': 1, 'sheet-merchant': 0, 'sheet-empty': 10, 'sheet-hidden': 'h', 'sheet-hidden-found': 'h' }[ctx.state];
      if (pre !== undefined) setTimeout(() => { if (root.isConnected) { pick = pre; P.openSheet('stamp'); } }, 450);
    },
  });

  /* stamp detail — D tall sheet (large title, round ×, pinned dock): big pin, when / how, merchant version,
     related stamps (Garmin badge detail) */
  const related = (skip) => `<div class="bp-det-sec"><div class="bp-sh">同一册的其他印章</div><div class="bp-rel">${S.stamps.map((x, i) => (i === skip ? '' : `<span>${BP.seal(x.g, x.got ? (x.m && x.m.got ? 'merchant' : 'base') : 'empty', 58)}<small>${esc(x.name)}</small></span>`)).join('')}</div></div>`;
  function stampSheet(ctx) {
    const complete = ctx.state === 'complete' || ctx.state === 'complete-hidden';
    if (pick === 'h') {
      const h = S.hidden; const found = ctx.state === 'complete-hidden' || ctx.state === 'sheet-hidden-found';
      return { tall: true, title: found ? h.name : '隐藏款', sub: '冬季·老城 · 不计入 12 枚', html: `<div class="bp-det">
        <div class="bp-det-art">${BP.seal(h.g, found ? 'hidden-found' : 'hidden', 220)}</div>
        ${found ? `<div class="bp-det-when"><b>12月18日 21:06</b><span>九曲桥 · 夜里下雪时出现 · 全城 ${h.people} 人找到</span></div>
          <div class="bp-det-sec"><div class="bp-det-row">${I('star', 18)}<div><b>升级为金卡</b><span>集齐 12 枚 + 它 = 金卡</span></div></div></div>`
        : `<div class="bp-det-when"><b>还没出现</b><span>找到前只显示剪影</span></div>
          <div class="bp-det-sec"><div class="bp-det-row">${I('sparkle', 18)}<div><b>线索</b><span>${esc(h.hint)}</span></div></div>
          <div class="bp-det-row">${I('gift', 18)}<div><b>奖励升级</b><span>白卡 → 金卡 · 免费</span></div></div></div>`}
        ${related(-1)}
        </div>${found ? `<div class="dock-legal"><button class="btn primary"${at({ sheet: 'bp-share' })}>分享图片</button></div>` : `<div class="dock-legal"><button class="btn primary" data-close>知道了</button></div>`}` };
    }
    const s = S.stamps[pick] || S.stamps[0];
    const got = !!s.got || complete;
    const mv = got && s.m && s.m.got;
    const idx = S.stamps.indexOf(s) + 1;
    BP.share.title = s.name + ' · ' + S.name; BP.share.sub = '城瘾 · 季节印章';
    BP.share.art = BP.seal(s.g, mv ? 'merchant' : 'base', 96);
    const merchant = !s.m ? `<div class="bp-det-row">${I('info', 18)}<div><b>这一站没有商家彩色版</b><span>只有基础印章</span></div></div>`
      : mv ? `<div class="bp-det-row on">${BP.seal(s.g, 'merchant', 44)}<div><b>${esc(s.m.name)} · 已解锁</b><span>${esc(s.m.got)} 到店核销解锁</span></div></div>`
        : `<div class="bp-det-row">${BP.seal(s.g, 'empty', 44)}<div><b>${esc(s.m.name)} · 未解锁</b><span>到店核销解锁</span></div><button class="btn secondary small"${at({ push: 'poi-detail', params: { id: 'p1' } })}>看看这家店</button></div>`;
    const art = s.m ? `<div class="bp-det-art two"><figure>${BP.seal(s.g, got ? 'base' : 'empty', 150)}<figcaption>基础版${got ? '' : ' · 未盖'}</figcaption></figure><figure class="${mv ? '' : 'off'}">${BP.seal(s.g, mv ? 'merchant' : 'empty', 150)}<figcaption>商家彩色版${mv ? '' : ' · 未解锁'}</figcaption></figure></div>`
      : `<div class="bp-det-art">${BP.seal(s.g, got ? 'base' : 'empty', 220)}</div>`;
    const when = got ? `<div class="bp-det-when"><b>${esc((s.got || '12月18日 16:20'))}</b><span>${esc(s.at)} · 全城 ${esc(s.people)} 人盖到</span></div>`
      : `<div class="bp-det-when"><b>还没盖</b><span>到${esc(s.at)}扫站牌码 · 免费</span></div>`;
    return { tall: true, title: s.name, sub: `${S.name} · 第 ${idx} / ${S.total} 枚`, lead: got ? { icon: 'share', label: '分享', on: { sheet: 'bp-share' } } : null, html: `<div class="bp-det">
      ${art}${when}
      <div class="bp-det-sec"><div class="bp-sh">商家彩色版</div>${merchant}</div>
      ${related(pick)}
    </div>${got ? `<div class="dock-legal"><button class="btn primary"${at({ sheet: 'bp-share' })}>分享图片</button><button class="btn line"${at({ toast: '已在地图上标出' + s.at })}>在地图上看</button></div>`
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
          ${head('露香园站 · 12 米', '对准站牌码', '站牌右下角')}
          <div class="bp-earn-acts"><button class="btn primary" data-busy data-busy-then='{"state":"earned"}'>扫站牌码</button><button class="btn line"${at({ toast: '已打开手电筒' })}>打开手电筒</button></div></div>`;
      }
      if (state === 'earned' || state === 'merchant') {
        const m = state === 'merchant';
        const mm = S.stamps[0].m;
        return `<div class="bp-earn done">${x}<div class="bp-earn-stage">${m ? `<div class="bp-flip">${BP.seal('园', 'base', 170, null, 'face back')}${BP.seal('园', 'merchant', 170, mm, 'face front')}</div>` : `<div class="bp-press">${BP.seal(ST.g, 'base', 170)}</div>`}</div>
          ${m ? head('绿波廊 · 到店核销', '商家彩色版已解锁', '豫园 · 冬季·老城') : head('露香园 · 基础印章', '盖好了', '冬季·老城 10 / 12')}
          ${m ? '' : `<div class="r5-earn-seals">${P.r5.seals(S.stamps.map((x) => x.g), 10, { z: 24, cur: false, label: '10 / 12' }).replace(/r5-seal" style="([^"]*--i:9)"/, 'r5-seal drop" style="$1"')}</div>`}
          <div class="bp-earn-acts"><button class="btn primary"${at({ push: 'stamp-set' })}>查看印章册</button><button class="btn line" data-back>完成</button></div></div>`;
      }
      const map = `<div class="bp-earn-map" style="background-image:url(assets/gameplay/map-9914601-dark.jpg)"><span class="bp-geo${state === 'far' ? ' far' : ''}${state === 'locating' ? ' wait' : ''}"><i></i></span><span class="bp-sta">${BP.seal(ST.g, state === 'already' ? 'base' : 'empty', 44)}<b>露香园站</b></span>${BP.shenTu()}</div>`;
      const body = {
        locating: [head('冬季·老城 · 第 10 枚', '正在定位', '只用这一次，不记录轨迹'), '<div class="bp-earn-acts"><button class="btn primary" disabled>定位中…</button></div>'],
        normal: [head('露香园站 · 12 米', '你到站了', '扫站牌码盖章'), `${free}<div class="bp-earn-acts"><button class="btn primary"${at({ state: 'scan' })}>扫站牌码</button></div>`],
        far: [head('露香园站 · 340 米', '再走近一点', '50 米内可盖章'), `<div class="bp-earn-acts"><button class="btn primary"${at({ toast: '已打开步行导航' })}>步行导航</button><button class="btn line"${at({ busy: '', 'busy-then': { state: 'normal' } })}>重新定位</button></div>`],
        already: [head('露香园站', '已经盖过了', '每站一人一枚'), `<div class="bp-earn-acts"><button class="btn primary"${at({ push: 'stamp-set' })}>查看印章册</button></div>`],
        'bad-code': [head('露香园站 · 12 米', '不是这一站的码', '请扫露香园站站牌'), `<div class="bp-earn-acts"><button class="btn primary"${at({ state: 'scan' })}>重新扫码</button><button class="btn line"${at({ sheet: 'bp-plate-help' })}>找不到站牌码</button></div>`],
        'loc-denied': [head('露香园站', '需要定位', '只在盖章时用一次'), `<div class="bp-earn-acts"><button class="btn primary"${at({ dialog: { title: '去设置里开启定位？', msg: '选择“使用 App 期间”即可。', ok: '去设置', then: { state: 'normal' } } })}>去设置开启</button></div>`],
      }[state];
      return `<div class="bp-earn">${x}${map}${body[0]}${body[1]}</div>`;
    },
    sheets: {
      'bp-plate-help': () => ({ medium: true, html: `<h4>找不到站牌码</h4><div class="pad gap12">${P.r5.kv([['位置', '站牌右下角 · 夜里会亮'], ['站牌损坏', '附近合作商家可代盖']], { plain: true })}<button class="btn primary"${at({ toast: '已通知站点维护，谢谢反馈' })}>报告站牌问题</button></div>` }),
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
      const art = `<div class="bp-rw-art">${tier === 'pin' ? `<span class="bp-badge-wrap" style="position:relative">${BP.seal('园', gold ? 'reward-gold' : 'reward', 180)}<span class="bp-no">#${R.no} / ${R.total}</span></span>` : `<span class="bp-pc${gold ? ' gold' : ''}"><img src="assets/gameplay/xm-sh.jpg" alt=""><span>${BP.seal('园', gold ? 'reward-gold' : 'reward', 44)}</span><b>冬季·老城</b><small>#${R.no} / ${R.total}</small></span>`}</div>`;
      const seg = `<div class="seg cyt cyt-segmented" role="tablist" aria-label="奖励" data-seg><span class="thumb"></span>${['pin', 'card'].map((k, i) => `<button role="tab" aria-selected="${tier === k}" class="${tier === k ? 'sel on' : ''}" data-p="${i}" data-bp-tier="${k}"><span class="lb">${item(k)}</span></button>`).join('')}</div>`;
      const tierRow = `<div class="bp-tier"><span class="bp-tag ${gold ? 'gold' : ''}">${gold ? '金卡' : '白卡'}</span><div><b>${gold ? '集齐 12 枚 + 隐藏款' : '集齐 12 枚基础印章'}</b><span>${gold ? '找到隐藏款 · 与消费无关' : '找到隐藏款升级金卡'}</span></div></div>`;
      // R5: stock as an NRC stat grid (affectui · Stat Card), terms as LabeledContent rows behind the reward (kobra · Item)
      const stock = P.r5.stats([{ v: String(R.total), l: '限量' }, { v: String(R.total - R.left), l: '已领' }, { v: String(R.left), l: '还剩' }]);
      const terms = '<p class="legal-pin">免费 · 每人 1 份 · 可转赠 · 保留 14 天</p>';
      if (state === 'locked') {
        return `${art}<div class="bp-rw-tx"><b>冬季·老城 限量${item(tier)}</b><span>还差 3 枚就能免费领取</span></div>${seg}<div class="bp-set-bar"><div class="bp-prog"><i style="width:75%"></i></div></div><p class="bp-foot c">9 / 12 · 露香园、乔家路、书隐楼</p>${stock}${fair()}<div style="height:170px"></div>
          <div class="dock-legal">${terms}<button class="btn primary"${at({ push: 'stamp-set' })}>去集印章</button></div>`;
      }
      if (state === 'sold-out' || state === 'expired') {
        const so = state === 'sold-out';
        return `${art.replace('bp-rw-art', 'bp-rw-art off')}<div class="bp-rw-tx"><b>${so ? `${R.total} 份已全部领完` : '号码已过期'}</b><span>${so ? '你的印章和集齐记录都在' : '#378 超过 14 天未领'}</span></div>
          <div class="group" style="margin-top:18px"><div class="cell"><div class="tx"><b>下一季开始时提醒我</b><span>只提醒一次</span></div><button class="toggle on" data-toggle aria-label="下一季开始时提醒我"></button></div></div><div style="height:130px"></div>
          <div class="dock-legal"><button class="btn primary"${at({ push: 'passport-sets' })}>看看其他印章册</button></div>`;
      }
      if (state === 'claimed' || state === 'picked-up') {
        const sh = S.shops[shop];
        const done = state === 'picked-up';
        // R5: the pickup pass is a bencho · Ticket with a kobra · QR Code stub (NATIVE-RULES §2 QR / ticket codes)
        return `<div class="r5-tkwrap${done ? ' used' : ''}">${P.c7.ticket({ kicker: `冬季·老城 · ${item(tier)}`, title: `#${R.no} / ${R.total}`, sub: done ? P.r5.badge(P.r5.tone.ok, '已领取') : P.r5.badge(P.r5.tone.wait, '待领取'),
            rows: [['取件店', `<button type="button" class="r5-inl"${at({ push: 'poi-detail', params: { id: 'p1' } })}>${esc(sh.name)}</button>`], ['地址', esc(sh.addr)], ['营业', esc(sh.hours)]],
            stub: { code: 'CY-739201', caption: '739 201', sub: done ? '12月20日 14:32 已领取' : '到店出示 · 保留至 1月1日' } })}</div>
          ${done ? '' : `<div class="group" style="margin-top:24px"><div role="button" class="cell"${at({ toast: '已打开步行导航' })}><div class="tx"><b>导航到店</b></div>${I('chev', 14)}</div><div role="button" class="cell"${at({ asheet: { title: '换一家店领取', items: S.shops.map((x, i) => ({ t: x.name + ' · ' + x.dist, toast: '已改到 ' + x.name })) } })}><div class="tx"><b>换一家店领取</b></div>${I('chev', 14)}</div><div role="button" class="cell"${at({ dialog: { title: '转赠给好友？', msg: '取件码会发给好友。', ok: '选择好友', then: { push: 'follow-list' } } })}><div class="tx"><b>转赠给好友</b></div>${I('chev', 14)}</div></div>
          <div class="group" style="margin-top:16px"><div role="button" class="cell destructive"${at({ dialog: { title: '放弃领取？', msg: '号码会退回，本季不能再领。', ok: '放弃领取', cancel: '再想想', danger: true, alert: true, then: { state: 'normal' } } })}><div class="tx"><b>放弃领取</b></div></div></div>`}
          <div style="height:40px"></div>`;
      }
      return `${art}<div class="bp-rw-tx"><b>冬季·老城 限量${item(tier)}</b><span>你已集齐 12 枚${gold ? ' + 隐藏款' : ''}，这一份是你的</span></div>${seg}${tierRow}${stock}
        ${P.r5.sec('选一家店自取')}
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
        al.render = (ctx) => { const h = r0(ctx); if (ctx.state !== 'normal') return h; const s = BP.sets[0]; return h.replace(/(<div class="bw-fill")/, `<button class="bp-entry"${at({ push: 'passport-sets' })}>${BP.seal(s.glyph, 'set', 56)}<span><small>季节印章 · 新</small><b>${esc(s.name)}</b><span>${esc(s.when)}</span></span>${I('chev', 14)}</button>$1`); };
      }
    } catch (e) { console.error(e); }
    return start0.apply(this, arguments);
  };

  const st = document.createElement('style');
  st.textContent = `
/* R5 · direction A (owner-1219f) */
.r5a .bp-prog i{background:var(--accent)}
.r5a .bp-season.r5-pass .r5-moment{display:block;margin:4px 0 2px}
.r5-pass-n{display:flex;align-items:baseline;justify-content:center;gap:6px;margin:14px 0 10px}.r5-pass-n b{font:700 44px/1 var(--sysd);font-variant-numeric:tabular-nums}.r5-pass-n span{font-size:17px;color:var(--ink2)}
.r5a .bp-season .r5-seals,.r5-shd-seals .r5-seals,.r5-earn-seals .r5-seals{justify-content:center;gap:5px}
.r5-shd-seals{margin:14px 0 6px}
.r5-earn-seals{margin:18px 24px 0}.r5-earn-seals .r5-seals{justify-content:flex-start}
.r5a .bp-seg5{margin:0 20px 16px}
.r5-cap{display:flex;align-items:center;gap:6px;justify-content:center;margin:0 20px 36px;font-size:13px;color:var(--ink3)}.r5-cap .bp-mdot{position:static}
.r5a .bp-det-row,#sheet.r5a-sheet .bp-det-row{background:var(--card2)}
.r5a .bp-earn{background:var(--paper)}.r5a .bp-earn-map::after{background:linear-gradient(rgba(21,17,13,.2),rgba(21,17,13,0) 40%,var(--paper))}
.r5a .bp-earn-stage{background:radial-gradient(60% 50% at 50% 50%,rgba(184,40,31,.28),transparent)}
.r5a .bp-earn-free{color:var(--accent)}
.r5-tkwrap{margin:4px 20px 0}.r5-tkwrap.used{opacity:.72}
.r5-inl{all:unset;cursor:pointer;color:var(--ink);text-decoration:underline;text-decoration-color:rgba(242,235,223,.3);text-underline-offset:3px}
.r5a .bp-rw-tx b{font-family:var(--serif);font-weight:900;font-size:24px}
.bp-foot{margin:18px 20px 30px;font-size:13px;line-height:1.5;color:var(--ink3)}.bp-foot.c{text-align:center;margin:8px 20px 14px}
.bp-set-bar{margin:16px 20px 14px}
.bp-prog{height:8px;border-radius:4px;background:rgba(255,255,255,.1);overflow:hidden}.bp-prog i{display:block;height:100%;border-radius:4px;background:#C8102E;transform-origin:left;animation:bpFill .9s var(--ease) both}
@keyframes bpFill{from{transform:scaleX(0)}}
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
/* 12-19 badge-led redesign */
.screen[data-page="passport-sets"],.screen[data-page="stamp-set"]{background:radial-gradient(120% 60% at 50% 0,#1A0E10 0,#0A0A0B 55%) #0A0A0B}
.bp-season{display:flex;flex-direction:column;align-items:center;text-align:center;gap:4px;margin:0 20px 6px;cursor:pointer}
.bp-season-art{position:relative;margin:2px 0 10px;transition:transform .2s var(--spring)}
.bp-season-art::before{content:"";position:absolute;inset:-18%;border-radius:50%;background:radial-gradient(closest-side,rgba(200,16,46,.32),transparent);z-index:-1}
.bp-season.guest .bp-season-art::before{display:none}
.bp-season:active .bp-season-art{transform:scale(.96)}
.bp-season small,.bp-shd small{font:600 13px var(--sys);color:#FF8A8A}
.bp-season>b{font:800 30px/1.15 var(--sysd)}
.bp-season p,.bp-shd p{margin:6px 0 0;font-size:14px;color:var(--ink2);line-height:1.45}
.bp-season .btn{margin-top:10px;width:auto;padding:0 24px}
.bp-season-meta{display:flex;align-items:center;justify-content:center;gap:10px;margin-top:6px;font-size:13px;color:var(--ink3)}
.bp-chip-t{display:inline-flex;align-items:center;gap:5px;padding:4px 10px;border-radius:12px;background:rgba(255,255,255,.08);color:var(--ink);font:600 13px var(--sys)}
.bp-season-prog{display:flex;align-items:center;gap:12px;width:100%;max-width:300px;margin-top:12px}
.bp-season-prog .bp-prog{flex:1}.bp-season-prog span{font:600 14px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}.bp-season-prog span b{color:var(--ink);font-size:17px}
.bp-h2{display:flex;align-items:baseline;justify-content:space-between;margin:28px 20px 12px;font:700 20px var(--sysd)}.bp-h2 small{font:500 13px var(--sys);color:var(--ink3)}
.bp-recent{display:flex;gap:18px;overflow-x:auto;padding:4px 20px 6px;scrollbar-width:none;scroll-snap-type:x mandatory}
.bp-recent::-webkit-scrollbar{display:none}
.bp-recent button{flex:none;display:flex;flex-direction:column;align-items:center;gap:4px;width:96px;border:0;background:none;color:inherit;cursor:pointer;scroll-snap-align:start;padding:0}
.bp-recent b{font:600 14px var(--sys);margin-top:4px}.bp-recent small{font-size:11px;color:var(--ink3)}
.bp-chips{display:flex;gap:8px;margin:0 20px 14px;overflow-x:auto;scrollbar-width:none}
.bp-chips::-webkit-scrollbar{display:none}
.bp-chips button{flex:none;border:0;border-radius:18px;padding:8px 14px;background:rgba(255,255,255,.08);color:var(--ink2);font:600 14px var(--sys);cursor:pointer}
.bp-chips button span{color:var(--ink3);font-weight:500;margin-left:2px}
.bp-chips button.on{background:#F5F5F7;color:#000}.bp-chips button.on span{color:rgba(0,0,0,.5)}
.bp-wall{display:grid;grid-template-columns:1fr 1fr;gap:22px 10px;margin:0 16px 8px}
.bp-sb{display:flex;flex-direction:column;align-items:center;gap:3px;border:0;background:none;color:inherit;cursor:pointer;padding:0;text-align:center;animation:bpIn .5s var(--spring) calc(var(--i) * 50ms) both}
.bp-sb[hidden]{display:none}
.bp-sb-art{position:relative;margin-bottom:8px;transition:transform .2s var(--spring)}
.bp-sb:active .bp-sb-art,.bp-cell:active .bp-badge,.bp-recent button:active .bp-badge,.bp-hid:active .bp-badge{transform:scale(.94)}
.bp-sb-n{position:absolute;left:50%;bottom:-6px;transform:translateX(-50%);padding:3px 9px;border-radius:11px;background:#F5F5F7;color:#000;font:700 12px var(--sys);font-variant-numeric:tabular-nums;white-space:nowrap;box-shadow:0 2px 8px rgba(0,0,0,.4)}
.bp-sb-n.done{background:linear-gradient(140deg,#F4E7C4,#D6B25E);color:#4A300A}
.bp-sb b{font:700 16px var(--sysd)}.bp-sb small{font-size:12px;color:var(--ink3)}.bp-sb em{font-style:normal;font-size:11px;color:#D6B25E}
.bp-sb.ended{opacity:.5}.bp-sb.ended .bp-sb-n{background:#3A3A3C;color:var(--ink2)}
@keyframes bpIn{from{opacity:0;transform:translateY(10px) scale(.96)}}
.bp-shd{display:flex;flex-direction:column;align-items:center;text-align:center;margin:0 24px 8px}
.bp-shd-n{display:flex;align-items:baseline;gap:6px;margin:4px 0 2px}.bp-shd-n b{font:800 56px/1 var(--sysd);font-variant-numeric:tabular-nums}.bp-shd-n span{font:600 20px var(--sysd);color:var(--ink3)}
.bp-shd .bp-prog{width:100%;max-width:300px;margin-top:14px;height:6px}
.bp-shd.ended .bp-prog i{background:#8E8E93}
.bp-rwrow{display:flex;align-items:center;gap:12px;width:calc(100% - 40px);margin:16px 20px 18px;padding:0;border:0;background:none;color:inherit;text-align:left;cursor:pointer}
.bp-rwrow>span:not(.bp-badge){flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}.bp-rwrow b{font-size:15px}.bp-rwrow small{font-size:12px;color:var(--ink3)}
.bp-rwrow em{font-style:normal;font-size:12px;font-weight:700;color:#000;background:#30D158;border-radius:10px;padding:3px 8px}
.bp-hive{display:grid;grid-template-columns:repeat(3,1fr);gap:0 4px;margin:0 10px;padding-bottom:30px}
.bp-hive .bp-cell:nth-child(3n+2){transform:translateY(34px)}
.bp-hive.flat{padding-bottom:0}.bp-hive.flat .bp-cell{transform:none!important}
.bp-cell{position:relative;display:flex;flex-direction:column;align-items:center;gap:2px;padding:6px 2px 12px;border:0;background:none;color:inherit;cursor:pointer;animation:bpIn .5s var(--spring) calc(var(--i) * 35ms) both}
.bp-cell[hidden]{display:none}
.bp-cell .bp-badge{transition:transform .2s var(--spring)}
.bp-cell b{font:600 14px var(--sys);margin-top:6px}.bp-cell small{font-size:11px;color:var(--ink3)}
.bp-cell:not(.got) b{color:var(--ink3)}
.bp-mdot{position:absolute;top:8px;right:calc(50% - 46px);width:12px;height:12px;border-radius:50%;background:linear-gradient(140deg,#F4E7C4,#D6B25E);border:2px solid #0A0A0B}
.bp-hid{display:flex;align-items:center;gap:16px;width:calc(100% - 40px);margin:0 20px;padding:0;border:0;background:none;color:inherit;text-align:left;cursor:pointer}
.bp-hid>span:not(.bp-badge){flex:1;display:flex;flex-direction:column;gap:4px}.bp-hid b{font:700 17px var(--sysd)}.bp-hid small{font-size:13px;color:var(--ink3);line-height:1.45}
.bp-hid .bp-badge{transition:transform .2s var(--spring)}
.screen[data-page="passport-sets"] .bp-fair,.screen[data-page="stamp-set"] .bp-fair{margin-top:26px;background:none;padding:0 4px;color:var(--ink3);font-weight:500}
.bp-det-when{display:flex;flex-direction:column;align-items:center;text-align:center;gap:4px;margin:0 8px 8px}.bp-det-when b{font:700 19px var(--sysd)}.bp-det-when span{font-size:13px;color:var(--ink3);line-height:1.45}
.bp-rel{display:flex;gap:14px;overflow-x:auto;padding:2px 2px 6px;scrollbar-width:none}.bp-rel::-webkit-scrollbar{display:none}
.bp-rel>span{flex:none;display:flex;flex-direction:column;align-items:center;gap:4px;width:64px}.bp-rel small{font-size:11px;color:var(--ink3)}
.bp-empty{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:40px 30px 10px}.bp-empty b{font:700 20px var(--sysd);margin-top:12px}.bp-empty span{color:var(--ink3);font-size:14px}.bp-empty .btn{margin-top:12px;width:auto;padding:0 22px}
.bp-sk{padding:10px 20px;display:flex;flex-direction:column;align-items:center;gap:22px}.bp-sk i{display:block;border-radius:50%;background:rgba(255,255,255,.06);animation:bpSk 1.2s ease-in-out infinite alternate}
.bp-sk .hero{width:170px;height:170px}.bp-sk div{display:grid;grid-template-columns:repeat(3,1fr);gap:22px;width:100%}.bp-sk div i{aspect-ratio:1}
@keyframes bpSk{to{opacity:.45}}
.bp-rw-art .bp-badge{position:relative}.bp-rw-art .bp-no{position:absolute;left:50%;bottom:-8px;transform:translateX(-50%);padding:3px 10px;border-radius:11px;background:#F5F5F7;color:#000;font:700 12px var(--mono);white-space:nowrap}
@media (prefers-reduced-motion:reduce){.bp-sb,.bp-cell{animation:none}}
@media (prefers-reduced-motion:reduce){.bp-press,.bp-flip,.bp-prog i,.bp-scanline,.bp-geo.wait{animation:none!important}.bp-flip{transform:rotateY(180deg)}}
`;
  document.head.appendChild(st);
})(window.Proto);
