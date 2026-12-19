/* member · optimisation pass (gap report #16, #21; ADA accessibility)
   - P.meExtras(ctx) → extra sections for the 我的 root (pages/core/roots.js includes it):
     level + EXP bar + streak, points/rank card, 收集册 stacks, my posts with a composer entry, invite friends with a
     player code, share profile.
   - growth: level card with EXP-to-next-level bar and a weekly streak row at the top.
   - new page collection-book (收集册): stacked decks of seals, badges, postcards and character cards.
   Colour is never the only signal: every state carries a word or a number, and every control has an aria-label. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const at = P.ui.attrs;

  // Single source of truth: P.data.me (level, lv, exp, expNext, streak). LV is a live view over it so the header
  // (pages/core/roots.js), the level card and growth never disagree (AUDIT-2 P0 #12).
  const LV = {
    get lv() { const m = P.data.me || {}; return m.lv != null ? m.lv : (parseInt(String(m.level || '').replace(/\D+/g, ''), 10) || 1); },
    get name() { const m = P.data.me || {}; return String(m.level || '城市探索者').replace(/^Lv\.?\s*\d+\s*/, '') || '城市探索者'; },
    get exp() { const m = P.data.me || {}; return m.exp != null ? m.exp : 0; },
    get next() { const m = P.data.me || {}; return m.expNext != null ? m.expNext : 100; },
    get streak() { const m = P.data.me || {}; return m.streak != null ? m.streak : 0; },
    get week() { const n = Math.min(7, this.streak); return [0, 1, 2, 3, 4, 5, 6].map((i) => (i < n ? 1 : 0)); },
    get points() { const m = P.data.me || {}; return m.points != null ? m.points : 2860; },
    get rank() { const m = P.data.me || {}; return m.rank != null ? m.rank : 2; },
    code: 'CHEIN-7Q4K',
  };
  P.data.level = LV;
  const isEn = () => !!(P.lang && P.lang() === 'en');
  const DAYS = () => (isEn() ? ['M', 'T', 'W', 'T', 'F', 'S', 'S'] : ['一', '二', '三', '四', '五', '六', '日']);

  const css = document.createElement('style');
  css.textContent = `
.om-lv{margin:0 16px 14px;padding:16px;border-radius:22px;background:linear-gradient(135deg,rgba(94,92,230,.32),rgba(10,132,255,.16));display:flex;flex-direction:column;gap:10px}
.om-lv .top{display:flex;justify-content:space-between;align-items:baseline}
.om-lv .top b{font:700 20px var(--sysd)}.om-lv .top span{font-size:13px;color:var(--ink2)}
.om-bar{height:10px;border-radius:5px;background:rgba(255,255,255,.14);overflow:hidden}
.om-bar i{display:block;height:100%;border-radius:5px;background:linear-gradient(90deg,#5E5CE6,#0A84FF)}
.om-lv small{font-size:12px;color:var(--ink2);font-variant-numeric:tabular-nums}
.om-week{display:flex;gap:6px;align-items:center}
.om-week span{flex:1;display:flex;flex-direction:column;align-items:center;gap:4px;font-size:12px;color:var(--ink3)}
.om-week span i{width:24px;height:24px;border-radius:12px;display:grid;place-items:center;background:rgba(255,255,255,.1);font-style:normal;font-size:12px}
.om-week span.on i{background:#FF9F0A;color:#000;font-weight:700}
.om-row{display:grid;grid-template-columns:1fr 1fr;gap:10px;margin:0 16px 14px}
.om-tile{padding:14px;border-radius:16px;background:rgba(255,255,255,.07);display:flex;flex-direction:column;gap:4px;cursor:pointer;border:0;color:var(--ink);text-align:left;font:inherit}
.om-tile:active{transform:scale(.97)}
.om-tile small{font-size:12px;color:var(--ink3)}.om-tile b{font:700 24px var(--sysd);font-variant-numeric:tabular-nums}.om-tile span{font-size:12px;color:var(--ink2)}
.om-stacks{display:flex;gap:14px;overflow-x:auto;padding:4px 16px 14px;scrollbar-width:none;scroll-snap-type:x mandatory}
.om-stacks::-webkit-scrollbar{display:none}
.om-stack{flex:0 0 auto;width:120px;scroll-snap-align:start;cursor:pointer;border:0;background:none;color:var(--ink);padding:0;text-align:left}
.om-stack .deck{position:relative;height:150px;margin-bottom:8px}
.om-stack .deck i{position:absolute;inset:0;border-radius:12px;background:center/cover #333;box-shadow:0 8px 18px rgba(0,0,0,.35);border:2px solid rgba(255,255,255,.85)}
.om-stack .deck i:nth-child(1){transform:rotate(-7deg) translate(-6px,4px)}.om-stack .deck i:nth-child(2){transform:rotate(5deg) translate(6px,2px)}
.om-stack b{display:block;font-size:13px}.om-stack span{font-size:12px;color:var(--ink3)}
.om-post{display:flex;gap:10px;padding:12px 16px;cursor:pointer}
.om-post img{width:64px;height:64px;border-radius:8px;object-fit:cover;flex:0 0 auto}
.om-post .tx{flex:1;min-width:0}.om-post p{margin:0 0 4px;font-size:15px;line-height:1.4;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}.om-post span{font-size:12px;color:var(--ink3)}
.om-compose{display:flex;align-items:center;gap:10px;margin:0 16px 6px;padding:10px 12px;border-radius:12px;background:rgba(255,255,255,.06);color:var(--ink3);cursor:pointer}
.om-code{display:flex;flex-direction:column;align-items:center;gap:12px;padding:0 16px 8px;text-align:center}
.om-code .qr{width:200px;height:200px;border-radius:22px;background:#fff;color:#000;display:grid;place-items:center}
.om-code b{font:700 20px var(--mono);letter-spacing:2px}
.cb-deck{margin:0 16px 22px}
.cb-deck .hd{display:flex;justify-content:space-between;align-items:baseline;margin-bottom:10px}.cb-deck .hd b{font:700 17px var(--sysd)}.cb-deck .hd span{color:var(--ink3);font-size:13px}
.cb-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.cb-card{aspect-ratio:3/4;border-radius:12px;background:center/cover #2a2a2e;position:relative;overflow:hidden;cursor:pointer;border:0;padding:0;transition:transform .3s var(--el)}
.cb-card:active{transform:scale(.95)}
.cb-card span{position:absolute;left:6px;right:6px;bottom:6px;font:600 12px var(--sys);color:#fff;text-shadow:0 1px 4px rgba(0,0,0,.7);text-align:left}
.cb-card.locked{background:repeating-linear-gradient(45deg,#1c1c20,#1c1c20 8px,#222226 8px,#222226 16px)}
.cb-card.locked span{color:var(--ink3);text-shadow:none}
.cb-seal{display:grid;place-items:center;background:#F4EEE2}
.cb-seal em{width:58%;aspect-ratio:1;border-radius:8px;background:#C8102E;color:#fff;display:grid;place-items:center;font:700 20px "Songti SC",serif;font-style:normal;transform:rotate(-6deg)}
.om-empty{margin:0 16px 14px;padding:18px;border-radius:22px;background:rgba(255,255,255,.06);border:.5px solid rgba(255,255,255,.1);display:flex;flex-direction:column;gap:8px}
.om-empty b{font:700 17px var(--sysd)}.om-empty p{margin:0;color:var(--ink2);font-size:13px;line-height:1.45}
.om-empty .btn{margin-top:6px}
/* profile-edit: 更换背景 as a full-width row (AUDIT-2 P2 #16) */
.member-bgbtn{display:flex!important;width:calc(100% - 32px);margin:14px 16px 0;min-height:44px;justify-content:center;border-radius:12px!important;font-size:15px!important;padding:0 14px!important}
`;
  document.head.appendChild(css);

  const levelCard = (compact) => `<section class="om-lv" aria-label="等级 ${LV.lv}，${LV.exp} / ${LV.next} 经验，连续探索 ${LV.streak} 天">
    <div class="top"><b>Lv.${LV.lv} ${esc(LV.name)}</b><span>再 ${LV.next - LV.exp} 经验升级</span></div>
    <div class="om-bar" role="progressbar" aria-valuemin="0" aria-valuemax="${LV.next}" aria-valuenow="${LV.exp}"><i style="width:${Math.round(LV.exp / LV.next * 100)}%"></i></div>
    <small>${LV.exp.toLocaleString()} / ${LV.next.toLocaleString()} EXP</small>
    ${compact ? '' : `<div class="om-week" aria-label="本周已探索 ${LV.week.filter(Boolean).length} 天">${DAYS().map((d, i) => `<span class="${LV.week[i] ? 'on' : ''}"><i aria-hidden="true">${LV.week[i] ? '✓' : ''}</i><em translate="no" style="font-style:normal">${d}</em><span class="sr-only" style="position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0)">${LV.week[i] ? '已探索' : '未探索'}</span></span>`).join('')}</div>
    <small>${isEn() ? `🔥 ${LV.streak}-day streak · walk 1 more stop today to keep it` : `🔥 连续探索 ${LV.streak} 天 · 今天再走 1 站就能保持`}</small>`}
  </section>`;

  /* ---------------- 我的 extras ---------------- */
  P.meExtras = (ctx) => {
    if (ctx && ['signed-out', 'loading'].includes(ctx.state)) return '';
    if (ctx && ctx.state === 'empty') {
      return `<section class="om-lv" aria-label="等级 1，0 经验，还没有开始探索"><div class="top"><b>Lv.1 新手探索者</b><span>再 100 经验升级</span></div><div class="om-bar" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="0"><i style="width:0%"></i></div><small>0 / 100 EXP</small></section>
      <div class="om-row"><button class="om-tile" ${at({ push: 'points-history' })} aria-label="积分 0"><small>积分</small><b>0</b><span>完成第一站得 20</span></button><button class="om-tile" ${at({ push: 'leaderboard' })} aria-label="还没有上榜"><small>上海总榜</small><b>未上榜</b><span>走完一站就上榜</span></button></div>
      <div class="om-empty"><b>开始第一次漫游</b><p>选一条附近的主题路线，走到第一站盖下你的第一枚印章。印章、徽章和明信片都会收进收集册。</p><button class="btn primary" ${at({ push: 'play-hub' })}>开始第一次漫游</button></div>`;
    }
    const posts = (P.data.posts || []).slice(0, 2);
    return `${levelCard(false)}
      <div class="om-row">
        <button class="om-tile" ${at({ push: 'points-history' })} aria-label="积分 ${LV.points}"><small>积分</small><b>${LV.points.toLocaleString()}</b><span>本周 +180</span></button>
        <button class="om-tile" ${at({ push: 'leaderboard' })} aria-label="总榜第 ${LV.rank} 名"><small>上海总榜</small><b>第 ${LV.rank} 名</b><span>比上周 ↑ 3</span></button>
      </div>
      <div class="sec"><h3>收集册</h3><button class="link" ${at({ push: 'collection-book' })}>全部 ${I('chev', 14)}</button></div>
      <div class="om-stacks">${[['印章', '18 枚', 'seal', ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/flavor-tour.jpg']], ['徽章', '6 枚', 'badge', ['assets/heat-escape.jpg', 'assets/midlife-day.jpg', 'assets/treasure-hunter.jpg']], ['明信片', '9 张', 'post', ['assets/shanghai-slice.jpg', 'assets/fe-night.jpg', 'assets/city-camera.jpg']], ['角色卡', '4 张', 'char', ['assets/treasure-hunter.jpg', 'assets/flavor-tour.jpg', 'assets/heat-escape.jpg']]].map(([t, n, k, imgs]) => `<button class="om-stack" ${at({ push: 'collection-book', params: { deck: k } })} aria-label="${t}，${n}"><div class="deck">${imgs.map((u) => `<i style="background-image:url(${u})"></i>`).join('')}</div><b>${t}</b><span>${n}</span></button>`).join('')}</div>
      <div class="sec"><h3>我的帖文</h3><button class="link" ${at({ tab: 'posts' })}>全部 ${I('chev', 14)}</button></div>
      <div class="om-compose" ${at({ push: 'post-compose' })} role="button" aria-label="写帖文"><img class="avatar" src="${P.data.me.avatar}" width="30" height="30" alt="">有什么新鲜事？</div>
      ${posts.map((p) => `<div class="om-post" ${at({ push: 'post-detail', params: { id: p.id } })} role="button"><img src="${p.img || 'assets/fe-night.jpg'}" alt=""><div class="tx"><p>${esc(p.text)}</p><span>${esc(p.when)} · ${p.likes} 赞 · ${p.comments} 评论</span></div></div>`).join('')}
      <div class="group" style="margin-top:12px">${ui.cell({ icon: 'gift', title: '邀请好友', sub: '好友用你的玩家码注册，你们各得 200 积分', on: { sheet: 'player-code' } })}${ui.cell({ icon: 'share', title: '分享我的主页', sub: '生成主页卡片', on: { sheet: 'share-profile' } })}</div>`;
  };
  P.sheets = P.sheets || {};
  P.sheets['player-code'] = () => `<h4>我的玩家码</h4><div class="om-code"><div class="qr" role="img" aria-label="玩家二维码">${I('qr', 160)}</div><b>${LV.code}</b><p class="muted small" style="margin:0">好友扫码或输入玩家码注册，你们各得 200 积分。已邀请 3 人。</p><div class="row" style="width:100%;gap:10px"><button class="btn secondary" data-toast="玩家码已复制">复制玩家码</button><button class="btn primary" data-sheet="share">发给好友</button></div></div>`;
  P.sheets['share-profile'] = () => `<h4>分享我的主页</h4><div class="pad"><div style="border-radius:22px;overflow:hidden;background:linear-gradient(160deg,#2b2a5a,#0b1730);padding:20px;display:flex;flex-direction:column;gap:12px" role="img" aria-label="主页分享卡片"><div class="row"><img class="avatar" src="${P.data.me.avatar}" width="54" height="54" alt=""><div><b style="font:700 20px var(--sysd)">${esc(P.data.me.name)}</b><div class="small muted">Lv.${LV.lv} ${esc(LV.name)} · 上海</div></div></div><div class="row" style="gap:18px"><div><b style="font:700 20px var(--sysd)">18</b><div class="tiny muted">印章</div></div><div><b style="font:700 20px var(--sysd)">12.9%</b><div class="tiny muted">城市点亮</div></div><div><b style="font:700 20px var(--sysd)">42.6</b><div class="tiny muted">公里</div></div></div><div class="tiny muted">${LV.code} · 城瘾 CHEIN</div></div><div class="row" style="gap:10px;margin-top:14px"><button class="btn secondary" data-toast="已保存到相册">保存图片</button><button class="btn primary" data-sheet="share">分享</button></div></div>`;

  /* Growth center is the mini-program page. It does not have this level card. */

  /* ---------------- 收集册 ---------------- */
  const DECKS = {
    seal: { t: '印章', items: ['外滩', '老码头', '豫园', '武康路', '外白渡桥', '思南公馆', '四行仓库', '新天地', '田子坊'], locked: 3, seal: true },
    badge: { t: '徽章', items: ['开始在场', '初探', '夜行者', '老建筑通', '一日三城', '雨中漫游'], locked: 4 },
    post: { t: '明信片', items: ['外滩夜色', '苏州河', '梧桐区', '老码头', '豫园灯会', '北外滩'], locked: 2 },
    char: { t: '角色卡', items: ['夜行侦探', '钟表匠老周', '林小姐', '邮差阿福'], locked: 4 },
  };
  const IMG = ['assets/fe-night.jpg', 'assets/shanghai-slice.jpg', 'assets/flavor-tour.jpg', 'assets/heat-escape.jpg', 'assets/midlife-day.jpg', 'assets/treasure-hunter.jpg', 'assets/city-camera.jpg'];
  P.page({
    id: 'collection-book', title: '收集册', area: '我的', route: '/subpackageMember/pages/profile/collection',
    states: ['normal', 'empty', 'loading', 'error', 'signed-out'],
    render: ({ state, params }) => {
      // state gap (create area): the book is the player's own collection — needs sign-in, the request can fail
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后查看你收集的印章和卡片' });
      if (state === 'error') return ui.error({ detail: ' ' });
      if (state === 'loading') return `<div class="pad gap12">${'<div class="sk" style="height:160px"></div>'.repeat(3)}</div>`;
      if (state === 'empty') return ui.empty({ icon: 'star', title: '收集册还是空的', action: { label: '开始漫游', on: { push: 'play-hub' } } });
      // R5 · A 朱印: the book opens on an NRC stat row (affectui · Stat Card), then one section per deck; seals are
      // cinnabar seals on card tiles (DESIGN-DIRECTION A signature), other decks are photo cards; locked = dashed seal
      const order = params.deck ? [params.deck].concat(Object.keys(DECKS).filter((k) => k !== params.deck)) : Object.keys(DECKS);
      const R = P.r5;
      const rots = [-6, 4, -3, 7, -5, 3, -2, 6, -4];
      return R.stats(Object.keys(DECKS).map((k) => ({ v: String(DECKS[k].items.length), l: DECKS[k].t }))) + order.map((k) => { const d = DECKS[k]; return `<section class="cb-deck r5-deck" aria-label="${d.t}，已收集 ${d.items.length} 个，未解锁 ${d.locked} 个"><div class="r5-sec"><h3>${d.t}</h3><span class="r5-iv">${d.items.length} / ${d.items.length + d.locked}</span></div><div class="cb-grid">${d.items.map((n, i) => d.seal ? `<button class="cb-card r5-cbs" aria-label="印章 ${esc(n)}" ${at(k === 'seal' ? { push: 'stamp-set' } : { toast: n })}>${R.seal(n[0], { z: 52, rot: rots[i % 9] })}<span>${esc(n)}</span></button>` : `<button class="cb-card" style="background-image:url(${IMG[i % IMG.length]})" aria-label="${d.t} ${esc(n)}" data-toast="${esc(n)}"><span>${esc(n)}</span></button>`).join('')}${Array.from({ length: d.locked }, () => d.seal ? `<button class="cb-card r5-cbs locked" aria-label="未解锁" data-toast="继续探索解锁">${R.seal('?', { z: 52, off: true })}<span>未解锁</span></button>` : '<button class="cb-card locked" aria-label="未解锁" data-toast="继续探索解锁"><span>未解锁</span></button>').join('')}</div></section>`; }).join('') + '<div style="height:40px"></div>';
    },
  });
})(window.Proto);
if (window.Proto.__dtWrap) window.Proto.__dtWrap('member');
