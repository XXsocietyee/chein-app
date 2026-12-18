/* Lane roam-journey · /subpackageP3: 收集册 (勋章墙 / 集邮册 / 藏品册), 集邮相机, 3D 徽章预览. Growth center belongs to lane member. */
(function (P) {
  'use strict';
  const RJ = P.rj, I = P.icon, esc = P.esc, ui = P.ui, X = RJ.X;
  const AREA = '收集册';
  const MONO = ['#C2554B', '#3F7D5C', '#4E6BB0', '#B08A2E'];

  /* ======================= p3-badge-wall ======================= */
  RJ.page({
    id: 'p3-badge-wall', title: '勋章', area: AREA, route: '/subpackageP3/pages/badge-wall/index/index',
    states: ['normal', 'loading', 'empty', 'error', 'partial', 'signed-out'],
    refs: { normal: 'B66-badge-wall-webgl-real', empty: 'B67-badge-wall-empty' },
    nav: { title: '', clear: true },
    render: ({ state }) => {
      const head = RJ.albumHead('medal');
      if (state === 'loading') return head + `<div class="pad small muted">正在加载勋章</div>` + ui.skeleton('list');
      if (state === 'signed-out') return head + RJ.err('登录后查看我的勋章', '登录', { push: 'login' });
      if (state === 'error') return head + RJ.err('勋章数据没有到达', '重试');
      if (state === 'partial') return head + RJ.err('部分勋章数据未到达，当前结果不完整', '重试');
      if (state === 'empty') return head + RJ.empty('还没有点亮勋章', '', '去探索', { push: 'roam-start' }, 'star');
      const B = RJ.badges; const lit = B.filter((b) => !b.locked).length;
      const dots = Array.from({ length: 24 }, (_, i) => { const a = (i / 24) * Math.PI * 2 - Math.PI / 2; return `<i data-i="${i}" style="left:${50 + 46 * Math.cos(a)}%;top:${50 + 46 * Math.sin(a)}%;transition-delay:${i * 40}ms"></i>`; }).join('');
      const groups = [...new Set(B.map((b) => b.g))];
      return `${head}<div class="§ring" data-lit="${Math.round(lit / B.length * 24)}">${dots}<div><b>${lit}</b><span>${P.lang() === 'en' ? `of ${B.length}` : `共 ${B.length}`}</span></div></div>
        ${groups.map((g) => `<div style="font:700 15px var(--sysd);color:var(--ink2);margin:18px 16px 10px">${g}</div><div class="§grid3">${B.map((b, i) => b.g !== g ? '' : `<div class="§rise" style="animation-delay:${i * 0.04}s"><div class="§bcard${b.locked ? ' locked' : ''}" style="background:${MONO[b.tone]}22;transform:rotate(${i % 2 ? 1.5 : -1.5}deg)" data-rjact="sheet" data-name="badge" data-arg="${i}" role="button" aria-label="${esc(b.name)}"><div class="§mono" style="background:${MONO[b.tone]}">${esc(b.glyph)}</div></div><b class="small" style="display:block;margin-top:6px">${esc(b.name)}</b><span class="tiny faint">${b.locked ? esc(b.cond) : esc(b.meta)}</span></div>`).join('')}</div>`).join('')}<div class="spacer"></div>`;
    },
    sheets: {
      badge: () => { const b = RJ.badges[+RJ.arg] || RJ.badges[0]; return `<div class="between pad" style="margin-bottom:10px"><b style="font:700 20px var(--sysd)">${esc(b.name)}</b><button class="glass-btn" data-close aria-label="关闭">${I('xmark', 16)}</button></div>
        <div class="§center" style="gap:10px"><div class="§mono" style="width:120px;background:${MONO[b.tone]};${b.locked ? 'filter:grayscale(1) brightness(.5)' : ''}">${esc(b.glyph)}</div><span class="chip" style="border:1px solid ${b.col};color:${b.col};background:none">${esc(b.rar)}</span>${b.desc ? `<p class="small muted" style="margin:0">${esc(b.desc)}</p>` : ''}</div>
        <div class="group" style="margin-top:14px">${ui.cell({ title: '获得时间', value: b.locked ? '未点亮' : b.meta, chev: false })}${b.cond ? ui.cell({ title: b.locked ? '如何点亮' : '获得条件', sub: b.cond, chev: false }) : ''}</div>
        ${b.locked ? `<div class="pad" style="margin-top:14px"><button class="btn primary" data-push="roam-start">去点亮</button></div>` : `<div class="pad" style="margin-top:14px"><button class="btn secondary" data-push="p3-badge-3d" data-params='{"i":${+RJ.arg}}'>查看 3D 徽章 ${I('chev', 14)}</button></div>`}`; },
    },
    bind: (root) => { const r = RJ.q(root, '.§ring'); if (!r) return; const n = +r.dataset.lit; setTimeout(() => r.querySelectorAll('i').forEach((d, i) => d.classList.toggle('on', i < n)), 200); },
  });

  /* ======================= p3-badge-3d ======================= */
  RJ.page({
    id: 'p3-badge-3d', title: '徽章', area: AREA, route: '/subpackageP3/pages/badge-3d/index',
    states: ['normal', 'loading', 'fallback', 'reduced', 'missing-param'],
    refs: {},
    nav: { title: '徽章' },
    render: ({ state, params }) => {
      if (state === 'missing-param') return RJ.empty('这个徽章打不开', '', '返回', { back: '' }, 'medal');
      const b = RJ.badges[+(params.i || 0)] || RJ.badges[0];
      const stage = state === 'loading' ? `<div class="§stage3d"><div class="sk" style="width:200px;height:200px;border-radius:50%"></div></div>` : state === 'fallback' ? `<div class="§stage3d" style="cursor:default"><div class="§mono" style="width:220px;background:${MONO[b.tone]};font-size:80px">${esc(b.glyph)}</div></div>` : `<div class="§stage3d" data-h="stage"><div class="§medal3d" data-h="medal"><div class="f">${esc(b.glyph)}</div><div class="b">CHEIN<br>${esc(b.meta)}</div></div></div>`;
      const hint = { loading: '正在准备 3D 徽章…', fallback: '静态预览', reduced: '已减少动态效果', normal: '点一下转一圈，左右拖动' }[state];
      return `${stage}<div style="text-align:center;font:700 20px var(--sysd)">${esc(b.name)}</div><div style="text-align:center;margin-top:5px" class="muted">${esc(b.rar)}</div><div class="tiny faint" style="text-align:center;margin:12px 0 24px">${hint}</div>
        ${state === 'normal' || state === 'reduced' ? `<div class="pad row"><button class="btn secondary" data-sheet="share">${I('share', 18)}分享</button><button class="btn secondary" data-busy data-busy-then='{"toast":"已保存到相册"}'>保存图片</button></div>` : ''}`;
    },
    bind: (root, ctx) => {
      const st = root.querySelector('[data-h="stage"]'), m = root.querySelector('[data-h="medal"]'); if (!st) return;
      let rot = 0, drag = false, sx = 0, base = 0, moved = false;
      const set = (v, anim) => { m.style.transition = anim ? '' : 'none'; m.style.transform = `rotateY(${v}deg)`; };
      if (ctx.state === 'normal' && !RJ.reduced()) { m.style.transition = 'transform 1.6s var(--spring)'; setTimeout(() => { rot = 360; set(rot, true); }, 300); }
      st.addEventListener('pointerdown', (e) => { drag = true; moved = false; sx = e.clientX; base = rot; st.setPointerCapture(e.pointerId); });
      st.addEventListener('pointermove', (e) => { if (!drag) return; const dx = e.clientX - sx; if (Math.abs(dx) > 4) moved = true; rot = base + dx * 0.8; set(rot, false); });
      st.addEventListener('pointerup', () => { drag = false; if (!moved) { rot += 360; set(rot, true); } else { rot = Math.round(rot / 180) * 180; set(rot, true); } });
    },
  });

  /* ======================= p3-stamp-album ======================= */
  const collage = (list) => list.map((s, i) => { const x = 14 + (i % 3) * 112 + ((i * 17) % 20), y = 10 + Math.floor(i / 3) * 150 + ((i * 29) % 24); return `<div class="§perf" style="position:absolute;left:${x}px;top:${y}px;width:100px;height:124px;transform:rotate(${((i * 37) % 21) - 10}deg);cursor:pointer;z-index:${i};animation:rjin .6s var(--spring) both;animation-delay:${i * 0.06}s" data-rjact="fly" data-i="${i}" role="button" aria-label="${esc(s.place)} 的邮票"><img src="${s.src}" alt=""></div>`; }).join('');
  RJ.page({
    id: 'p3-stamp-album', title: '邮票', area: AREA, route: '/subpackageP3/pages/stamp-album/index/index',
    states: ['normal', 'loading', 'empty', 'error', 'next-page', 'page-failed', 'signed-out', 'no-permission'],
    refs: { normal: 'B62-stamp-album-real', empty: 'B63-stamp-album-empty', error: 'B64-stamp-album-fail' },
    nav: { title: '', clear: true },
    render: ({ state }) => {
      const head = RJ.albumHead('stamp');
      if (state === 'signed-out') return head + RJ.empty('登录后查看自己的册子', '', '去登录', { push: 'login' }, 'person');
      if (state === 'no-permission') return head + RJ.empty('当前身份不能查看', '', '', null, 'lock');
      if (state === 'error') return head + RJ.err('集邮册无法打开', '重新载入');
      if (state === 'loading') return head + ui.skeleton('cards');
      if (state === 'empty') return head + RJ.empty('还没有邮票', '', '打开集邮相机', { push: 'p3-stamp-camera' }, 'camera');
      const list = RJ.stamps.slice(0, state === 'normal' ? 7 : 6);
      return `${head}<div style="margin:0 20px 6px"><span style="font:300 44px var(--sysd)">${list.length}</span><span class="small muted"> 枚</span></div>
        <div style="position:relative;height:${Math.ceil(list.length / 3) * 150 + 40}px" data-h="stage">${collage(list)}</div>
        ${state === 'next-page' ? '<div class="tiny faint" style="text-align:center">正在读取下一页</div>' : state === 'page-failed' ? '<div class="tiny faint" style="text-align:center;cursor:pointer" data-state="normal">这一页没读到 · 点此重试</div>' : ''}
        <div style="height:90px"></div><button class="§fab" style="position:absolute;right:20px;bottom:40px" data-push="p3-stamp-camera" aria-label="打开集邮相机">${I('plus', 24)}</button>`;
    },
  });
  RJ.act('fly', (t) => {
    const s = RJ.stamps[+t.dataset.i]; const scr = t.closest('.screen');
    const v = document.createElement('div'); v.className = X('§veil'); v.style.position = 'fixed';
    v.innerHTML = X(`<div class="gap12" style="align-items:center"><div class="§perf" style="width:260px;height:320px;transform:rotate(-3deg)"><img src="${s.src}" alt=""></div><b>${esc(s.place)}</b><span class="tiny muted">${s.date} · 点任意处返回</span></div>`);
    const phone = document.getElementById('phone'); v.style.position = 'absolute'; phone.appendChild(v);
    t.style.opacity = '0';
    requestAnimationFrame(() => v.classList.add('on'));
    v.addEventListener('click', () => { v.classList.remove('on'); setTimeout(() => { v.remove(); if (scr) t.style.opacity = ''; }, 300); });
  });

  /* ======================= p3-stamp-camera ======================= */
  RJ.page({
    id: 'p3-stamp-camera', title: '集邮相机', area: AREA, route: '/subpackageP3/pages/stamp-camera/index/index',
    states: ['normal', 'shot', 'saving', 'save-error', 'save-blocked', 'cam-denied', 'cam-fail', 'cam-noset', 'pending', 'confirm-pending', 'shutter-fail'],
    nav: false,
    render: ({ state }) => {
      const camErr = state === 'cam-denied' || state === 'cam-fail' || state === 'cam-noset';
      const shot = state !== 'normal' && state !== 'shutter-fail' && !camErr;
      const errCard = state === 'cam-denied' ? `<div style="position:absolute;inset:0;background:#111;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;padding:24px;text-align:center"><b>相机没有打开</b><span class="small muted">需要相机权限才能拍邮票</span><button class="btn primary small" data-dialog='{"title":"去设置里开启相机？","ok":"去设置","then":{"state":"normal"}}'>去设置里开启</button></div>`
        : state === 'cam-fail' ? `<div style="position:absolute;inset:0;background:#111;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;padding:24px;text-align:center"><b>相机没能启动</b><button class="btn primary small" data-dialog='{"title":"去设置里开启相机？","ok":"去设置","then":{"state":"normal"}}'>去设置里开启</button></div>`
        : state === 'cam-noset' ? `<div style="position:absolute;inset:0;background:#111;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;padding:24px;text-align:center"><b>相机没能启动</b><button class="btn secondary small" data-back>返回上一页</button></div>` : '';
      const saveBanner = state === 'save-error' ? ['没有存进去', '网络开小差了，照片还在'] : state === 'save-blocked' ? ['暂时未能存入', '暂时无法安全保存，请稍后重试'] : state === 'pending' || state === 'confirm-pending' ? ['入册结果待确认', '保存结果待确认，请重试'] : null;
      const card = `<div class="§cam" style="top:110px;height:440px;background-image:url(${RJ.covers[3]})">${errCard || (shot ? '' : '<div class="live"></div><div class="§hint">邮票比例 4 : 5 · 双指缩放</div><div class="flash" data-h="flash"></div>')}
        ${state === 'shutter-fail' ? '<div class="banner err" style="position:absolute;left:12px;right:12px;bottom:12px">拍摄失败</div>' : ''}
        ${saveBanner ? `<div style="position:absolute;left:12px;right:12px;bottom:12px;padding:12px;border-radius:12px;background:rgba(0,0,0,.75)" class="between"><div><b class="small" style="color:#FF6961">${saveBanner[0]}</b><div class="tiny muted">${saveBanner[1]}</div></div><button class="btn small secondary" data-busy data-busy-then='{"state":"saving"}'>重试</button></div>` : ''}</div>`;
      const retake = state === 'confirm-pending' ? 'data-toast="请先确认上次入册结果"' : 'data-state="normal"';
      return `<div class="§sg"></div>${card}<button class="glass-btn §camx" style="top:122px" data-back aria-label="关闭">${I('xmark', 18)}</button>
        ${state === 'normal' || state === 'shutter-fail' ? `<button class="§shutter" style="bottom:150px" data-rjact="stampShot" aria-label="拍照"></button>` : ''}
        ${shot ? `<div class="§rv" style="top:572px"><button class="btn secondary" ${retake}${state === 'saving' ? ' disabled' : ''}>重拍</button><button class="btn primary${state === 'saving' ? ' busy' : ''}" data-rjact="stampSave">${state === 'saving' ? '存入中…' : '存入集邮册'}</button></div>` : ''}`;
    },
    bind: (root, ctx) => {
      if (ctx.state === 'saving') setTimeout(() => { if (RJ.alive(root)) { P.toast('已存入集邮册'); P.nav.pop(); } }, 1200);
      if (ctx.state === 'confirm-pending') setTimeout(() => { if (RJ.alive(root)) P.toast('请先确认上次入册结果'); }, 200);
    },
  });
  RJ.act('stampShot', (t) => { const f = t.closest('.screen').querySelector('[data-h="flash"]'); if (f) f.classList.add('on'); setTimeout(() => P.nav.setState('shot'), 420); });
  RJ.act('stampSave', () => P.nav.setState('saving'));

  /* ======================= p3-object-cards ======================= */
  /* MP: subpackageP3/pages/object-cards — 收集册 · 藏品:album-aura 深色底 + album-head(收集册 / 勋章 邮票 藏品 / 右侧「筛选」药丸 + ✦)
     + 物品堆(地面线 + 右下木牌,物品掉落堆在地面)+ 状态(登录 / 无权 / 失败自动返回 / 骨架 / 空态);
     点一件 → 飞到屏幕中间(名字 + 地点)→ 再点 → 详情半屏(名称 / 分类 / 物品信息·地点 / 3D 生成中)→ 名称行 → 改名半屏。 */
  if (!document.getElementById('oc-css')) {
    const st = document.createElement('style'); st.id = 'oc-css';
    st.textContent = `
.screen[data-page="p3-object-cards"]{background:#000;overflow:hidden}
.screen[data-page="p3-object-cards"]>.amb{display:none}
.oc-aura{position:absolute;inset:0;overflow:hidden;pointer-events:none;z-index:0}
.oc-aura i{position:absolute;border-radius:50%;filter:blur(46px);opacity:.16;animation:ocDrift 16s ease-in-out infinite alternate}
.oc-aura i:nth-child(1){width:300px;height:300px;left:-60px;top:110px;background:#CFE0FF}
.oc-aura i:nth-child(2){width:280px;height:280px;left:190px;top:410px;background:#CDEFEB;animation-duration:19s;animation-delay:-6s}
.oc-aura i:nth-child(3){width:260px;height:260px;left:0;top:680px;background:#E6E0FF;animation-duration:22s;animation-delay:-11s}
@keyframes ocDrift{50%{transform:translate3d(50px,-40px,0) scale(1.18)}100%{transform:translate3d(-30px,30px,0) scale(.92)}}
@media (prefers-reduced-motion:reduce){.oc-aura i{animation:none}}
.oc-root{position:absolute;left:0;right:0;top:0;bottom:0;display:flex;flex-direction:column;padding-top:92px;z-index:1}
.oc-head{padding:0 16px}
.oc-title{padding:8px 0 12px;font:600 32px/1.15 "Songti SC","STSong","Noto Serif SC",serif;color:#F8F8F8}
.oc-bar{display:flex;align-items:center;gap:8px;padding-bottom:10px}
.oc-seg{display:flex;gap:8px;flex:none}
.oc-chip{min-width:56px;height:32px;padding:0 16px;border-radius:999px;border:0;box-sizing:border-box;display:flex;align-items:center;justify-content:center;font:600 12px var(--sys);color:#F8F8F8;background:#0A0A0B;box-shadow:0 1px 4px rgba(30,40,80,.06);cursor:pointer}
.oc-chip.on{background:#F8F8F8;color:#0A0A0A;box-shadow:none}
.oc-tools{margin-left:auto;display:flex;align-items:center;gap:8px}
.oc-filter{height:32px;padding:0 12px 0 8px;border-radius:999px;border:0;display:flex;align-items:center;gap:6px;background:#0A0A0B;box-shadow:0 1px 4px rgba(30,40,80,.06);font:600 12px var(--sys);color:#F8F8F8;white-space:nowrap;cursor:pointer}
.oc-filter.on{background:#F8F8F8;color:#0A0A0A;box-shadow:none}
.oc-filter img{width:20px;height:20px;object-fit:contain}
.oc-gather{position:relative;flex:none;width:44px;height:44px;margin-right:-6px;border:0;background:none;cursor:pointer;color:#F2F2F4}
.oc-gather span{position:absolute;left:6.5px;top:6.5px;width:31px;height:31px;border-radius:50%;background:#0A0A0B;box-shadow:0 1px 4px rgba(30,40,80,.08);display:flex;align-items:center;justify-content:center}
.oc-gather.on span{background:#F8F8F8;color:#0A0A0A}
.oc-pile{position:relative;flex:1;min-height:0}
.oc-floor{position:absolute;left:18px;right:18px;bottom:90px;height:18px;background:linear-gradient(rgba(255,255,255,.08),rgba(255,255,255,0));border-top:1px solid rgba(255,255,255,.2)}
.oc-post{position:absolute;right:88px;bottom:90px;width:5px;height:60px;background:#6b5a47}
.oc-board{position:absolute;right:62px;bottom:126px;width:56px;height:24px;background:#8a7660}
.oc-obj{position:absolute;width:76px;height:76px;cursor:pointer;transition:left .8s var(--spring),bottom .8s var(--spring),transform .8s var(--spring)}
.oc-obj img{width:100%;height:100%;object-fit:contain;filter:drop-shadow(0 6px 8px rgba(0,0,0,.55))}
.oc-obj.drop{animation:ocDrop .9s cubic-bezier(.3,1.4,.5,1) both}@keyframes ocDrop{from{transform:translateY(-560px) rotate(-40deg)}}
@media (prefers-reduced-motion:reduce){.oc-obj.drop{animation:none}}
.oc-state{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;padding:0 16px;text-align:center}
.oc-state b{font:600 18px var(--sys);color:#F8F8F8}
.oc-cta{margin-top:12px;padding:0 16px;height:44px;border-radius:999px;border:0;background:#fff;color:#0A0A0A;font:600 12px var(--sys);cursor:pointer}
.oc-sk{position:absolute;left:16px;right:16px;top:16px;display:flex;flex-direction:column;gap:12px}
.oc-fly{position:absolute;inset:0;z-index:60;cursor:pointer}
.oc-fly .veil{position:absolute;inset:0;background:rgba(12,12,14,.5);animation:ocFade .4s ease both}
.oc-fly img{position:absolute;left:15%;top:calc(42% - 35vw);width:70%;max-width:281px;aspect-ratio:1;object-fit:contain;left:calc(50% - 140px);top:calc(42% - 140px);filter:drop-shadow(0 15px 25px rgba(0,0,0,.45));animation:ocFly .6s cubic-bezier(.2,.9,.25,1.06) both}
.oc-fly .cap{position:absolute;left:0;right:0;top:68%;display:flex;flex-direction:column;align-items:center;gap:3px;animation:ocCap .3s ease .25s both}
.oc-fly .cap b{font:600 20px "Songti SC","STSong","Noto Serif SC",serif;color:#fff}.oc-fly .cap span{font:400 12px var(--sys);color:rgba(255,255,255,.7)}
@keyframes ocFade{from{opacity:0}}@keyframes ocFly{from{transform:scale(.3) rotate(-20deg);opacity:.4}}@keyframes ocCap{from{opacity:0;transform:translateY(8px)}}
.oc-cats{display:flex;flex-wrap:wrap;gap:8px;padding:0 16px 16px}
.oc-cat{width:calc((100% - 16px)/3);box-sizing:border-box;padding:12px 4px 10px;border-radius:16px;border:0;display:flex;flex-direction:column;align-items:center;gap:6px;background:#141416;font:500 12px var(--sys);color:#F8F8F8;cursor:pointer}
.oc-cat.on{background:#F8F8F8;color:#0A0A0A}
.oc-cat img{width:36px;height:36px;object-fit:contain}
.oc-big{display:flex;flex-direction:column;padding:12px 16px 24px}
.oc-big .stage{width:230px;height:192px;margin:0 auto 16px;display:flex;align-items:center;justify-content:center}
.oc-big .stage img{max-width:100%;max-height:100%;object-fit:contain}
.oc-group{background:#1C1C1E;border-radius:16px;overflow:hidden}
.oc-row{display:flex;align-items:center;height:50px;padding:0 16px;font:400 14px var(--sys);color:#F8F8F8}
.oc-row+.oc-row{border-top:.5px solid rgba(255,255,255,.08)}
.oc-row.tap{cursor:pointer}
.oc-dot{width:25px;height:25px;border-radius:50%;margin-right:10px;flex:none;display:flex;align-items:center;justify-content:center;color:#fff}
.oc-v{flex:1;min-width:0;margin-left:12px;text-align:right;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.oc-v.dim{color:#A8A8A8}
.oc-sec{padding:21px 16px 8px;font:400 12px var(--sys);color:#A8A8A8}
.oc-note{margin-top:12px;font:400 11px/1.6 var(--sys);color:#A8A8A8}
`;
    document.head.appendChild(st);
  }
  const OC_CATS = [['全部', 'all'], ['电子产品', 'electronics'], ['服饰', 'clothing'], ['鞋包', 'bags'], ['食物饮料', 'food'], ['书籍文具', 'books'], ['玩具摆件', 'toys'], ['日用杂物', 'daily'], ['其他', 'other']];
  const OC_OBJ = [
    { id: 'o1', title: '外滩夜行票根', cat: '其他', place: '外滩源', img: RJ.A('cat-other.png') },
    { id: 'o2', title: '豆浆杯', cat: '食物饮料', place: '巷口豆浆', img: RJ.A('cat-food.png') },
    { id: 'o3', title: '旧书一本', cat: '书籍文具', place: '苏州河书店', img: RJ.A('cat-books.png'), generating: 1 },
    { id: 'o4', title: '帆布包', cat: '鞋包', place: '武康路', img: RJ.A('cat-bags.png') },
    { id: 'o5', title: '胶片相机', cat: '电子产品', place: '弄堂照相馆', img: RJ.A('cat-electronics.png') },
    { id: 'o6', title: '围巾', cat: '服饰', place: '北外滩', img: RJ.A('cat-clothing.png') },
    { id: 'o7', title: '小熊挂件', cat: '玩具摆件', place: '豫园', img: RJ.A('cat-toys.png') },
  ];
  const OC = { filter: '全部', sel: 'o1', name: {} };
  const ocIcon = (label) => RJ.A('cat-' + (OC_CATS.find((c) => c[0] === label) || OC_CATS[0])[1] + '.png');
  const ocTitle = (o) => OC.name[o.id] || o.title;
  const SPARK = '<svg width="15" height="15" viewBox="0 0 16 16" fill="none" stroke="currentColor" stroke-width="1.5" stroke-linejoin="round" aria-hidden="true"><path d="M9 1.5 10.3 5.7 14.5 7 10.3 8.3 9 12.5 7.7 8.3 3.5 7 7.7 5.7z"/><path d="M3.5 11.5l.6 1.4 1.4.6-1.4.6-.6 1.4-.6-1.4-1.4-.6 1.4-.6z"/></svg>';
  RJ.page({
    id: 'p3-object-cards', title: '藏品册', area: AREA, route: '/subpackageP3/pages/object-cards/index/index',
    states: ['normal', 'gathered', 'fly', 'detail', 'rename', 'rename-fail', 'rename-net', 'filtered', 'filtered-empty', 'cat-failed', 'loading', 'empty', 'error', 'signed-out', 'no-permission'],
    refs: { empty: 'F94-object-cards-grid' },
    nav: { title: '', clear: true },
    render: ({ state }) => {
      if (OC.pick) { OC.filter = OC.pick; OC.pick = null; } else if (state === 'filtered') OC.filter = '食物饮料'; else if (state === 'filtered-empty') OC.filter = '日用杂物'; else if (!['fly', 'detail', 'rename', 'rename-fail', 'rename-net', 'cat-failed'].includes(state)) OC.filter = '全部';
      const access = state === 'signed-out' ? 'login' : state === 'no-permission' ? 'role' : '';
      const loaded = !access && !['loading', 'error'].includes(state);
      const list = loaded && state !== 'empty' ? OC_OBJ.filter((o) => OC.filter === '全部' || o.cat === OC.filter) : [];
      const ball = state === 'gathered';
      const head = `<div class="oc-head"><div class="oc-title">收集册</div><div class="oc-bar"><div class="oc-seg" role="tablist">${[['勋章', 'p3-badge-wall'], ['邮票', 'p3-stamp-album'], ['藏品', 'p3-object-cards']].map(([l, id]) => `<button class="oc-chip${id === 'p3-object-cards' ? ' on' : ''}" role="tab" aria-selected="${id === 'p3-object-cards'}" data-rjact="swap" data-id="${id}">${l}</button>`).join('')}</div>
        <div class="oc-tools"><button class="oc-filter${OC.filter !== '全部' ? ' on' : ''}" data-sheet="cats" aria-label="筛选分类，当前${OC.filter}"><img src="${ocIcon(OC.filter)}" alt=""><span>${OC.filter}</span></button>${list.length > 1 ? `<button class="oc-gather${ball ? ' on' : ''}" data-rjact="ocGather" data-to="${ball ? 'normal' : 'gathered'}" aria-label="${ball ? '让它们落下来' : '聚成一团'}"><span>${SPARK}</span></button>` : ''}</div></div></div>`;
      let body = '';
      if (access) body = `<div class="oc-state"><b>${access === 'login' ? '登录后查看自己的册子' : '当前身份不能查看'}</b>${access === 'login' ? '<button class="oc-cta" data-push="login">去登录</button>' : ''}</div>`;
      else if (state === 'error') body = '';
      else if (state === 'loading') body = `<div class="oc-sk">${'<div class="sk" style="height:180px;border-radius:16px"></div>'.repeat(2)}</div>`;
      else if (!list.length) body = `<div class="oc-state"><b>${OC.filter === '全部' ? '还没有收过东西' : '这一类还没收过东西'}</b></div>`;
      else body = list.map((o, i) => { const x = 22 + ((i * 97) % 250), b = 92 + Math.floor(i / 4) * 52 + ((i * 31) % 18), r = ((i * 53) % 50) - 25;
        const gx = 150 + ((i * 13) % 40) - 20, gb = 260 + ((i * 17) % 40) - 20;
        return `<div class="oc-obj drop" style="left:${ball ? gx : x}px;bottom:${ball ? gb : b}px;transform:rotate(${ball ? i * 51 : r}deg);animation-delay:${i * 0.12}s" data-rjact="ocFly" data-id="${o.id}" role="button" aria-label="${esc(ocTitle(o))}"><img src="${o.img}" alt=""></div>`; }).join('');
      const pile = `<div class="oc-pile" aria-label="藏品堆，共 ${list.length} 件，点一件放大看"><div class="oc-floor"></div><div class="oc-post"></div><div class="oc-board"></div>${body}</div>`;
      const o = OC_OBJ.find((x) => x.id === OC.sel) || OC_OBJ[0];
      const fly = state === 'fly' ? `<div class="oc-fly" data-rjact="ocFlyClose" role="dialog" aria-label="${esc(ocTitle(o))}"><div class="veil"></div><img src="${o.img}" alt="" data-rjact="ocFlyItem" role="button" aria-label="查看${esc(ocTitle(o))}的详情"><div class="cap"><b>${esc(ocTitle(o))}</b><span>${esc(o.place || o.cat)}</span></div></div>` : '';
      return `<div class="oc-aura" aria-hidden="true"><i></i><i></i><i></i></div><div class="oc-root">${head}${pile}</div>${fly}`;
    },
    sheets: {
      cats: () => `<h4>分类</h4><div class="oc-cats">${OC_CATS.map(([l, k]) => `<button class="oc-cat${OC.filter === l ? ' on' : ''}" data-rjact="ocCat" data-l="${l}" aria-label="${l}" aria-selected="${OC.filter === l}"><img src="${RJ.A('cat-' + k + '.png')}" alt="">${l}</button>`).join('')}</div>`,
      obj: () => { const o = OC_OBJ.find((x) => x.id === OC.sel) || OC_OBJ[0]; const t = ocTitle(o); return `<h4>${esc(t)}</h4><div class="oc-big"><div class="stage"><img src="${o.img}" alt="${esc(t)}"></div>
        <div class="oc-group"><div class="oc-row tap" data-rjact="ocRename" role="button" aria-label="给${esc(t)}改名"><span class="oc-dot" style="background:#9DBE74">${I('pencil', 12)}</span><span>名称</span><span class="oc-v">${esc(t)}</span></div><div class="oc-row"><span class="oc-dot" style="background:#4B5C57">${I('filter', 12)}</span><span>分类</span><span class="oc-v dim">${esc(o.cat)}</span></div></div>
        ${o.place ? `<div class="oc-sec">物品信息</div><div class="oc-group"><div class="oc-row"><span class="oc-dot" style="background:#7C8D58">${I('pin', 12)}</span><span>地点</span><span class="oc-v dim">${esc(o.place)}</span></div></div>` : ''}${o.generating ? '<span class="oc-note">3D 生成中</span>' : ''}</div>`; },
      rename: (ctx) => { const o = OC_OBJ.find((x) => x.id === OC.sel) || OC_OBJ[0]; const v = ocTitle(o); const err = ctx.state === 'rename-fail' ? '改名没成功，请稍后重试' : ctx.state === 'rename-net' ? '网络异常，请重试' : ''; return `<h4>改名</h4><div class="field${err ? ' err' : ''}"><label>卡名</label><input maxlength="64" value="${esc(v)}" placeholder="给这张卡起个名字" data-h="rn"><div class="hint"><span data-h="rne">${err}</span><span data-h="rnc">${v.length}/64</span></div></div><div class="pad" style="padding-bottom:16px"><button class="btn primary" data-rjact="ocRenameSave">保存</button></div>`; },
    },
    bind: (root, ctx) => {
      const s = ctx.state;
      if (s === 'detail') setTimeout(() => { if (RJ.alive(root)) P.openSheet('obj'); }, 80);
      if (s === 'rename' || s === 'rename-fail' || s === 'rename-net') setTimeout(() => { if (RJ.alive(root)) P.openSheet('rename'); }, 80);
      if (s === 'cat-failed') setTimeout(() => { if (RJ.alive(root)) P.toast('这一类没读到，再点一次试试'); }, 200);
      if (s === 'error') setTimeout(() => { if (!RJ.alive(root)) return; P.openActionSheet({ icon: 'error', title: '藏品册无法打开', items: [] }); setTimeout(() => { P.closeOverlays(); }, 2000); }, 200);
    },
  });
  RJ.act('ocFly', (t) => { OC.sel = t.dataset.id; P.nav.setState('fly'); });
  RJ.act('ocFlyClose', (t, e) => { if (e.target.closest('[data-rjact="ocFlyItem"]')) return; const f = t.closest('.oc-fly'); f.style.transition = 'opacity .35s'; f.style.opacity = '0'; setTimeout(() => P.nav.setState('normal'), 340); });
  RJ.act('ocFlyItem', () => { P.nav.setState('normal'); setTimeout(() => P.openSheet('obj'), 120); });
  RJ.act('ocCat', (t) => { OC.pick = t.dataset.l; P.closeOverlays(); setTimeout(() => P.nav.setState('normal'), 260); });
  RJ.act('ocGather', (t) => { OC.pick = OC.filter; P.nav.setState(t.dataset.to); });
  RJ.act('ocRename', () => { P.closeOverlays(); setTimeout(() => P.openSheet('rename'), 320); });
  RJ.act('ocRenameSave', (t) => { const sh = t.closest('.sheet'); const v = sh.querySelector('[data-h="rn"]').value.trim(); if (!v) { sh.querySelector('[data-h="rne"]').textContent = '名字不能为空'; sh.querySelector('.field').classList.add('err'); return; } t.classList.add('busy'); setTimeout(() => { OC.name[OC.sel] = v; P.closeOverlays(); setTimeout(() => P.openSheet('obj'), 320); }, 700); });
  document.addEventListener('input', (e) => { if (e.target.matches && e.target.matches('[data-h="rn"]')) { const c = e.target.closest('.sheet').querySelector('[data-h="rnc"]'); if (c) c.textContent = e.target.value.length + '/64'; } });
})(window.Proto);
