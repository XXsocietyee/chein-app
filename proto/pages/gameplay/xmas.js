/* gameplay · 圣诞寻树: /subpackageJourney/pages/xmas/index (choose a city) and /subpackageJourney/pages/xmas/city/index
   (route map + glass sheet: list → detail → sweater flip → hunt → Christmas card). Navy token set (xm-tokens.wxss), data
   from the game prototype's src/data/xmas/trees.json; no network. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const RC = ['#F2A0A4', '#9BE8CF', '#F2CC6B', '#8FB8FF', '#C9A7FF'];
  const X = { lit: { sh: 2, hk: 5 }, resume: true, route: 0, got: {}, step: 0 };
  const cities = () => P.data.gpXmas || [];
  const city = (id) => cities().find((c) => c.id === id);
  const back = (title) => `<div class="gameplay-hud" style="background:linear-gradient(#1A2550 40%,transparent)"><button class="glass-btn" data-back aria-label="返回">${I('back', 21)}</button><span class="t" style="text-align:left;padding-left:4px">${esc(title)}</span><span style="width:44px"></span></div>`;

  P.page({
    id: 'xmas-intro', title: '圣诞寻树', area: '玩法', route: '/subpackageJourney/pages/xmas/index',
    states: ['normal', 'loading', 'empty'],
    refs: { normal: 'F317-xmas-cities-normal' },
    nav: false,
    render: ({ state }) => {
      const film = `<div style="position:absolute;inset:-20px;background:url(assets/gameplay/xm-sh.jpg) center/cover;filter:blur(3px) saturate(.75)"></div><div style="position:absolute;inset:0;background:linear-gradient(rgba(10,14,34,.6),rgba(10,14,34,.86) 38%,rgba(10,14,34,.95))"></div>`;
      const body = state === 'loading' ? `<div class="gameplay-g2">${'<div class="sk" style="height:150px;border-radius:16px"></div>'.repeat(6)}</div>`
        : state === 'empty' ? ui.empty({ icon: 'gp-tree', title: '今年的树还在路上', detail: '各城确认 5 棵以上今年的树后再放出', action: { label: '返回', on: { back: '' } } })
          : `${X.resume ? `<div class="gameplay-card" style="background:rgba(242,204,107,.12);margin-bottom:14px;display:flex;align-items:center;gap:10px"><div style="flex:1"><div class="gameplay-k" style="color:var(--xm-gold)">上次走到</div><b>北外滩到外滩源 · 第二节</b></div><button class="btn secondary small" data-gp="xm-restart">重新开始</button><button class="btn primary small" style="background:var(--xm-cream);color:#1A2550" data-push="xmas-hunt" data-params='{"city":"sh"}' data-pstate="hunting">继续</button></div>` : ''}<div class="gameplay-g2">${cities().map((c, i) => `<div class="gameplay-xmcity" style="background-image:url(${c.img});animation-delay:${i * 40}ms" data-push="xmas-hunt" data-params='{"city":"${c.id}"}' role="button" aria-label="${esc(c.name)}">${X.lit[c.id] ? `<span class="lit">已点亮 ${X.lit[c.id]}</span>` : ''}<b>${esc(c.name)}</b><span>${c.trees} 棵树 · ${c.routes.length} 条路线</span></div>`).join('')}</div><p class="gameplay-sub" style="color:var(--xm-mute);font-size:12px;margin-top:16px">本故事改编自查尔斯·狄更斯《圣诞颂歌》（1843）。</p>`;
      return `<div class="gameplay-xm" style="position:relative;min-height:100%;overflow:hidden">${film}<div style="position:relative">${back('圣诞寻树')}<div style="padding:0 16px 40px"><div style="font:700 20px var(--sysd)">选一座城</div><p style="color:var(--xm-mute);font-size:13px;margin:6px 0 16px">每座城有好几条路线、好几个起点。大多数树免费看，要买票的会标出来。</p>${body}${state === 'normal' ? `<div style="font:700 17px var(--sysd);margin:26px 0 10px">和朋友一起走</div><div class="group" style="margin:0">${ui.cell({ icon: 'people', title: '同行邀请', sub: '阿柚邀请你今晚一起走外滩', on: { push: 'journey-landing' } })}${ui.cell({ icon: 'gift', title: '邀请与收益', sub: '邀请朋友同行，查看奖励到账', on: { push: 'journey-promo' } })}</div>` : ''}</div></div></div>`;
    },
  });
  GP.on('xm-restart', () => P.openDialog({ title: '重新开始？', msg: '上次的进度会清掉。', ok: '重新开始', danger: true, then: { toast: '已清除上次进度' } }));

  /* project lng/lat of a city into a 400×400 svg */
  function cityMap(c, sel) {
    const pts = c.routes.flatMap((r) => r.path.concat(r.stops.map((s) => [s.lng, s.lat])));
    if (!pts.length) return '';
    const xs = pts.map((p) => p[0]), ys = pts.map((p) => p[1]);
    const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys);
    const sc = 300 / Math.max(x1 - x0, y1 - y0, 0.002);
    const pr = (p) => [50 + (p[0] - x0) * sc + (300 - (x1 - x0) * sc) / 2, 330 - (p[1] - y0) * sc - (300 - (y1 - y0) * sc) / 2];
    const lines = c.routes.map((r, i) => { const d = (r.path.length ? r.path : r.stops.map((s) => [s.lng, s.lat])).map(pr).map((p) => p.map((v) => v.toFixed(1)).join(',')).join(' '); return `<polyline points="${d}" fill="none" stroke="#0b1230" stroke-width="10" stroke-linejoin="round" stroke-linecap="round" opacity="${sel == null || sel === i ? 1 : 0.3}"/><polyline class="${sel === i ? 'gameplay-route' : ''}" points="${d}" fill="none" stroke="${RC[i % 5]}" stroke-width="6" stroke-linejoin="round" stroke-linecap="round" opacity="${sel == null || sel === i ? 1 : 0.3}" data-gp="xm-route" data-i="${i}" style="cursor:pointer"/>`; }).join('');
    const trees = c.routes.map((r, i) => r.stops.map((s, k) => { const [x, y] = pr([s.lng, s.lat]); return `<g transform="translate(${x.toFixed(1)} ${y.toFixed(1)})" data-gp="xm-tree" data-r="${i}" data-k="${k}" style="cursor:pointer;opacity:${sel == null || sel === i ? 1 : 0.35}"><circle r="${sel === i ? 11 : 6}" fill="${sel === i ? RC[i % 5] : '#F4F6FC'}" stroke="#101633" stroke-width="2"/>${sel === i ? `<text y="4" text-anchor="middle" font-size="11" font-weight="800" fill="#101633">${k + 1}</text>` : ''}</g>`; }).join('')).join('');
    const starts = c.routes.map((r, i) => { const s = r.stops[0]; if (!s) return ''; const [x, y] = pr([s.lng, s.lat]); return `<g transform="translate(${(x - 16).toFixed(1)} ${(y - 18).toFixed(1)})"><circle r="10" fill="${RC[i % 5]}"/><text y="4" text-anchor="middle" font-size="11" font-weight="800" fill="#101633">${'ABCDE'[i]}</text></g>`; }).join('');
    const grid = `<g stroke="rgba(255,255,255,.05)" stroke-width="2">${[60, 130, 200, 270, 340].map((v) => `<path d="M0 ${v} L400 ${v - 20}"/><path d="M${v} 0 L${v + 15} 400"/>`).join('')}</g><path d="M-10 120 C120 160 240 60 410 110" stroke="#2a3a7a" stroke-width="26" fill="none" opacity=".7"/>`;
    return `<svg class="gameplay-map" viewBox="0 0 400 400" preserveAspectRatio="xMidYMid meet"><rect x="-200" y="-200" width="800" height="800" fill="#141d44"/>${grid}${lines}${trees}${starts}</svg>`;
  }

  P.page({
    id: 'xmas-hunt', title: '圣诞寻树', area: '玩法', route: '/subpackageJourney/pages/xmas/city/index',
    states: ['normal', 'detail', 'book', 'flip', 'hunting', 'xmas-finale', 'map-failed', 'not-found'],
    refs: { normal: 'F318-xmas-city-map-normal', 'map-failed': 'F318-xmas-city-map-normal' },
    nav: false,
    sheets: {
      card: () => `<h4>我的圣诞卡</h4><div class="pad" style="text-align:center"><div class="gameplay-knit" style="height:240px;display:grid;place-items:center"><div style="position:relative;background:#F7F1E3;color:#B8333A;border-radius:12px;padding:16px 20px;font:800 20px var(--sysd)">圣诞快乐</div></div><div class="row" style="margin-top:14px"><button class="btn secondary" data-toast="已保存到相册">保存到相册</button><button class="btn primary" style="background:var(--xm-cream,#F2E6CF);color:#1A2550" data-sheet="share">发给朋友</button></div><div style="height:16px"></div></div>`,
    },
    render: ({ state, params }) => {
      const c = city(params.city || 'sh');
      if (state === 'not-found' || !c) return `<div class="gameplay-xm">${back('圣诞寻树')}${ui.empty({ icon: 'gp-tree', title: '没有这座城', action: { label: '返回', on: { back: '' } } })}</div>`;
      X.city = c.id;
      const r = c.routes[Math.min(X.route, c.routes.length - 1)]; const ri = c.routes.indexOf(r);
      const got = X.got[c.id] || 0;
      const head = back(`${c.name} · 圣诞寻树`);
      const mapLayer = state === 'map-failed' ? `<div class="gameplay-full" style="display:grid;place-items:center;color:var(--xm-mute);font-size:13px;padding-bottom:200px">地图加载失败，仍可直接选路线出发</div>` : `<div class="gameplay-full" style="background:#141d44"><div style="position:absolute;left:0;right:0;top:70px;height:400px">${cityMap(c, state === 'normal' || state === 'map-failed' ? null : ri)}</div></div>`;
      let sheet;
      if (state === 'detail') sheet = `<div class="row"><span class="gameplay-xmroute" style="border:0;background:none;padding:0;margin:0;--rc:${RC[ri % 5]}"><span class="l">${'ABCDE'[ri]}</span></span><div><b style="font-size:17px">${esc(r.name)}</b><div style="font-size:12px;opacity:.62">走路 ${r.km} 公里 · 约 ${r.mins} 分钟 · ${r.stops.length} 棵树</div></div></div><p style="font-size:13px;margin:10px 0 4px">从 ${esc(r.from)} 出发 · ${esc(r.how)}</p><p style="font-size:13px;margin:0 0 4px;opacity:.85">故事约 40 分钟，比走路长，可以坐下来听；中途可「今天先到这儿」，改天接着走</p><p style="font-size:13px;margin:0 0 4px;opacity:.85">建议：${esc(P.xmasBest ? P.xmasBest(c.best) : c.best)}</p>${r.stops.some((s) => !s.free) ? `<p style="font-size:13px;margin:0 0 8px;color:var(--xm-pink)">收费：${esc(r.stops.filter((s) => !s.free).map((s) => s.fee).join('；'))}</p>` : ''}
        <div style="margin:10px 0">${r.stops.map((s, k) => `<div class="row" style="align-items:flex-start;padding:6px 0"><span style="width:22px;height:22px;border-radius:50%;border:2px solid ${RC[ri % 5]};display:grid;place-items:center;font:700 12px var(--sys);flex:0 0 auto">${k + 1}</span><div><b style="font-size:13px">${esc(s.name)}</b><div style="font-size:12px;opacity:.62">${esc(s.addr.slice(0, 20))}${s.free ? '' : ' · 需购票'}</div></div></div>`).join('')}</div>
        <div class="row"><button class="btn secondary" style="flex:0 0 96px;background:rgba(255,255,255,.12)" data-state="normal">返回</button><button class="btn primary" style="background:var(--xm-cream);color:#1A2550" data-state="flip">选择这条路线</button></div>`;
      else if (state === 'hunting' || state === 'xmas-finale') {
        const s = r.stops[Math.min(X.step, r.stops.length - 1)];
        sheet = state === 'xmas-finale' ? `<div style="text-align:center"><div class="gameplay-k" style="color:var(--xm-gold)">圣诞颂歌 · 完</div><div style="font:700 20px var(--sysd);margin:6px 0">这一晚，你们走过 ${r.stops.length} 棵树，拍下 ${r.stops.length} 张</div><button class="btn primary" style="background:var(--xm-cream);color:#1A2550;margin-top:8px" data-sheet="card">拼成圣诞卡</button><div class="row" style="margin-top:8px"><button class="btn secondary" style="background:rgba(255,255,255,.12)" data-state="book">${esc(c.name)}图鉴</button><button class="btn secondary" style="background:rgba(255,255,255,.12)" data-gp="xm-again">再走一条</button></div><button class="btn" style="background:none;color:var(--xm-gold);height:40px;width:100%" data-toast="已参加圣诞抽奖 · 12月25日开奖">参加圣诞抽奖</button></div>`
          : `<div class="between"><div class="gameplay-k" style="color:var(--xm-mute)">第 ${X.step + 1} 棵 / 共 ${r.stops.length} 棵</div><button class="btn secondary small" style="background:rgba(255,255,255,.12)" data-dialog='${esc(JSON.stringify({ title: '今天先到这儿？', msg: '保存进度，改天接着走', ok: '保存并离开', then: { back: '' } }))}'>今天先到这儿</button></div>${s.img ? `<div style="height:120px;border-radius:16px;background:url(${s.img}) center/cover;margin:10px 0"></div>` : ''}<b style="font-size:17px;display:block;margin-top:6px">${esc(s.name)}</b><p style="font-size:13px;opacity:.75;margin:4px 0">${esc(s.say)}</p><p style="font-size:13px;margin:4px 0;color:var(--xm-gold)">拍下这里，得徽章「${esc(s.name.split(' · ')[0])}」</p><div class="row" style="margin-top:10px"><button class="btn secondary" style="flex:0 0 96px;background:rgba(255,255,255,.12)" data-toast="已在地图打开步行导航">怎么走</button><button class="btn primary" style="background:var(--xm-cream);color:#1A2550" data-gp="xm-arrive">我已到达</button></div>`;
      } else sheet = `<div class="gameplay-card" style="background:rgba(242,204,107,.12);padding:10px 12px;margin-bottom:12px;display:flex;align-items:center;gap:8px"><div style="flex:1"><div style="font-size:12px;color:var(--xm-gold)">上次走到</div><b style="font-size:13px">${esc(c.routes[0].name)} · 第二节</b></div><button class="btn primary small" style="background:var(--xm-cream);color:#1A2550" data-state="hunting">继续</button></div><b style="font-size:13px">${esc(c.blurb)}</b><div style="font-size:12px;opacity:.66;margin:2px 0 12px">${esc(P.xmasBest ? P.xmasBest(c.best) : c.best)}</div>${c.routes.map((x, i) => `<div class="gameplay-xmroute" style="--rc:${RC[i % 5]}" data-gp="xm-route" data-i="${i}" role="button"><span class="l">${'ABCDE'[i]}</span><div style="flex:1;min-width:0"><b style="font-size:15px">${esc(x.name)}</b><div style="font-size:12px;opacity:.62">走路 ${x.km} 公里 · 约 ${x.mins} 分钟 · ${x.stops.length} 棵树${x.stops.some((s) => !s.free) ? (P.lang() === 'en' ? ` · ${x.stops.filter((s) => !s.free).length} paid ${x.stops.filter((s) => !s.free).length === 1 ? 'stop' : 'stops'}` : ` · 含 ${x.stops.filter((s) => !s.free).length} 处收费`) : ''}</div><div style="font-size:12px;color:var(--xm-mint)">${['路最短 · 适合带老人小孩', '室内多 · 好歇脚', '边逛边走', '夜景最好'][i % 4]}</div></div></div>`).join('')}<div class="row" style="margin-top:6px"><button class="btn secondary small" style="background:rgba(255,255,255,.12);height:44px" data-state="book">${got} / ${c.trees} 图鉴</button><span style="font-size:12px;opacity:.6">点地图上的路线，或下面的一条</span></div>`;
      let over = '';
      if (state === 'book') over = `<div style="position:absolute;inset:0;z-index:30;background:rgba(5,8,20,.6);display:grid;place-items:center;padding:20px"><div class="gameplay-rise" style="width:100%;border-radius:28px;background:rgba(30,40,80,.92);backdrop-filter:blur(20px);padding:18px;position:relative"><button class="gameplay-sheetx" data-state="normal" aria-label="关闭">${I('xmark', 14)}</button><b style="font-size:17px">${esc(c.name)} · 圣诞树图鉴</b><div style="font-size:12px;opacity:.7;margin-bottom:12px">${got} / ${c.trees} 棵已点亮</div><div class="gameplay-grid3">${c.routes.flatMap((x) => x.stops).slice(0, 9).map((s, k) => `<div data-toast="${esc(s.name + '　' + s.say)}" style="cursor:pointer"><div style="height:84px;border-radius:12px;background:${s.img ? `url(${s.img}) center/cover` : 'repeating-linear-gradient(90deg,#B8333A 0 8px,#EFE7D6 8px 10px)'};filter:${k < got ? 'none' : 'grayscale(1) brightness(.7)'}"></div><div style="font-size:12px;margin-top:4px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${esc(s.name.split(' · ')[0])}</div><div style="font-size:12px;color:${k < got ? 'var(--xm-mint)' : !s.free ? 'var(--xm-pink)' : 'var(--xm-mute)'}">${k < got ? '已点亮' : !s.free ? '需购票' : '未点亮'}</div></div>`).join('')}</div><button class="btn primary" style="margin-top:14px" data-state="normal">好</button></div></div>`;
      if (state === 'flip') over = `<div style="position:absolute;inset:0;z-index:30;background:#101633;display:grid;place-items:center;padding:24px" data-gp="xm-go"><div style="width:100%"><div class="gameplay-knit" style="display:grid;place-items:center"><div style="position:relative;text-align:center;background:#F7F1E3;color:#1A2550;border-radius:16px;padding:20px 24px"><div style="font:800 24px var(--sysd);color:#B8333A">圣诞颂歌</div><div style="font-size:13px;margin-top:4px">${esc(c.name)} · ${esc(r.name)}</div></div></div><button class="btn primary gameplay-rise" style="margin-top:18px;background:var(--xm-cream);color:#1A2550;animation-delay:1.1s">出发</button></div></div>`;
      return `<div class="gameplay-xm gameplay-full" style="overflow:hidden">${mapLayer}<div style="position:relative;z-index:5">${head}</div><div class="gameplay-xmsheet">${sheet}</div>${over}</div>`;
    },
    bind: (root, { state }) => { if (state === 'flip') setTimeout(() => { if (GP.top() === root && root.isConnected) { X.step = 0; P.nav.setState('hunting'); } }, 2600); },
  });
  GP.on('xm-route', (el) => { X.route = +el.dataset.i; P.nav.setState('detail'); });
  GP.on('xm-tree', (el) => { const c = city(X.city || 'sh'); X.route = +el.dataset.r; P.nav.setState('detail'); const s = c && c.routes[X.route] && c.routes[X.route].stops[+el.dataset.k]; if (s) P.toast(s.name + '　' + s.say); });
  GP.on('xm-go', () => { X.step = 0; P.nav.setState('hunting'); });
  GP.on('xm-again', () => { X.route = (X.route + 1) % city(X.city || 'sh').routes.length; X.step = 0; P.nav.setState('normal'); });
  GP.on('xm-arrive', (el) => {
    el.classList.add('busy');
    setTimeout(() => {
      P.toast('拍好了 · 收进图鉴'); GP.haptic();
      const id = X.city || 'sh'; X.got[id] = (X.got[id] || 0) + 1; X.lit[id] = (X.lit[id] || 0) + 1; X.step += 1;
      const c = city(id); const r = c.routes[Math.min(X.route, c.routes.length - 1)];
      P.nav.setState(X.step >= r.stops.length ? 'xmas-finale' : 'hunting');
    }, 800);
  });
})(window.Proto);
