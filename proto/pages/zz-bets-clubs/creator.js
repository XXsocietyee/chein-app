/* Bet 5 · fork with credit + creator page.
   template-fork: a published template card with "Use this template" → copy into my city; the "based on @author"
   chain and "running in N cities" stay on every copy (Mario Maker course codes, Roblox copied places, Pokémon GO
   Routes keep the creator's name). creator-page: my templates, plays, completions, cities, forks (Mario Maker
   maker profile, Roblox creator dashboard, komoot profile stats). */
(function (P) {
  'use strict';
  const X = P.bcc; const { esc, I, at } = X;
  const ui = P.ui;
  const CITIES = [['上海', '原版'], ['杭州', '@小满'], ['苏州', '@Momo'], ['南京', '@阿哲'], ['成都', '@豆豆'], ['北京', '@Leo']];
  const TPL = { title: '外滩夜行档案', by: '阿柚', img: 'assets/fe-night.jpg', stops: 5, km: '3.2', min: 70, plays: '1,284', done: '862' };

  P.page({
    id: 'template-fork', title: '玩法模板', area: '创作者 · 迷你模板（新）', route: null,
    states: ['normal', 'forked', 'no-fork', 'own', 'copy'],
    nav: { title: '', clear: true, right: [{ icon: 'share', label: '分享', on: { bcshare: { title: TPL.title, sub: `@${TPL.by} · 正在 6 个城市运行`, img: TPL.img } } }] },
    render: ({ state }) => {
      const copy = state === 'copy';
      const chain = copy
        ? `<div class="bc-chain">${I('people', 15)}<span>基于 <b>@阿柚</b>《外滩夜行档案》</span><span class="arr">←</span><span><b>@城瘾官方</b>《城市定向入门》</span></div>`
        : `<div class="bc-chain">${I('people', 15)}<span>基于 <b>@城瘾官方</b>《城市定向入门》</span></div>`;
      const head = `<div class="bc-tf-cover" style="background-image:url(${TPL.img})"></div>
        <div class="bc-tf-id"><b>${copy ? '外滩夜行档案 · 杭州版' : TPL.title}</b><div class="by"><img src="${copy ? X.AV[2] : 'assets/avatar.jpg'}" alt=""><span>@${copy ? '小满' : TPL.by}</span>${copy ? '' : '<span class="bc-vb">认证创作者</span>'}</div>${chain}</div>
        <div class="bc-tiles"><div><b>${TPL.stops}</b><span>站点</span></div><div><b>${TPL.km}</b><span>公里</span></div><div><b>${copy ? '96' : TPL.plays}</b><span>人玩过</span></div></div>`;
      const cities = `<div class="bc-hd"><b>正在 6 个城市运行</b><span>都署着原作者</span></div><div class="bc-cities">${CITIES.map(([c, w]) => `<button${at({ toast: `${c}版 · ${w}` })}><b>${c}</b><span>${w}</span></button>`).join('')}</div>`;
      let cta;
      if (state === 'own') cta = `<div class="bc-cta col"><button class="btn primary"${at({ push: 'creator-page' })}>被复用 14 次 · 看看都在哪</button></div>`;
      else if (state === 'no-fork') cta = `<div class="bc-cta col"><button class="btn primary"${at({ push: 'topic-detail' })}>去玩</button><button class="btn secondary" disabled>作者没有开放复用</button></div>`;
      else if (state === 'forked') cta = `<div class="bc-cta col"><button class="btn primary"${at({ push: 'mini-template', pstate: 'from-fork' })}>继续编辑我的杭州版</button><button class="btn secondary"${at({ push: 'topic-detail' })}>去玩原版</button></div>`;
      else cta = `<div class="bc-cta col"><button class="btn primary" data-sheet="tf-fork">用这个模板 · 做我城市的版本</button><button class="btn secondary"${at({ push: 'topic-detail' })}>去玩</button></div>`;
      return `${head}${cta}${cities}
        <div class="bc-hd"><b>这个模板有</b></div><div class="group bc-g">${[['问题', '大楼门口的铜牌上写着哪一年？'], ['拍照', '站在桥中间，拍对岸的钟楼'], ['问题', '邮政大楼的钟有几面？'], ['扫码', '老码头的城瘾码'], ['问题', '最后一站的店名是哪三个字？']].map(([t, s], i) => `<div class="cell"><span class="bc-num">${i + 1}</span><div class="tx"><b>${t}</b><span>${s}</span></div></div>`).join('')}</div>
        ${X.note('info', '复用会复制站点结构、任务类型和文案。不会复制原作者的照片、商家合作和收入。')}<div class="spacer"></div>`;
    },
    sheets: {
      'tf-fork': () => ({ tall: true, title: '做我城市的版本', sub: `基于 @${TPL.by}《${TPL.title}》`, html: `<div class="searchf">${I('search', 15)}<input type="search" placeholder="搜索城市"></div>
        <div class="group">${['杭州', '苏州', '南京', '成都', '北京', '广州', '深圳'].map((c, i) => `<div class="cell"${at({ bccity: c })}><div class="tx"><b>${c}</b>${i < 4 ? `<span>${['已有 @小满 的杭州版 · 你也可以做一份', '已有 @Momo 的苏州版', '已有 @阿哲 的南京版', '已有 @豆豆 的成都版'][i]}</span>` : ''}</div>${i === 0 ? I('check', 18) : ''}</div>`).join('')}</div>
        <div class="bc-credit" style="margin:12px 16px">${I('people', 16)}<span>你的版本会一直显示「基于 @${TPL.by}」，不能删除。</span></div>
        <div class="dock-legal"><p class="legal-pin">复用不收费，也不分走原作者的收入。上线前同样要审核。</p><button class="btn primary"${at(X.then({ push: 'mini-template', pstate: 'from-fork', toast: '已复制到杭州 · 换成当地的站点吧' }))}>复制到杭州</button></div>` }),
    },
  });

  /* ======================= creator-page ======================= */
  const MINE = [
    ['外滩夜行档案', '已上线', 'green', '1,284 人玩 · 862 完成 · 被复用 14 次', 'own'],
    ['北外滩老建筑 4 站', '审核中', 'orange', '提交于今天 · 通常 1 个工作日', 'submitted'],
    ['苏州河胶片散步', '没通过', 'red', '第 3 站在私人小区里 · 改一下再提交', 'rejected'],
  ];
  const FORKS = [['杭州', '@小满', '96 人玩'], ['苏州', '@Momo', '41 人玩'], ['南京', '@阿哲', '23 人玩'], ['成都', '@豆豆', '18 人玩']];
  P.page({
    id: 'creator-page', title: '创作者主页', area: '创作者 · 迷你模板（新）', route: null,
    states: ['normal', 'new', 'loading'],
    nav: { title: '', right: [{ icon: 'share', label: '分享主页', on: { bcshare: { title: '探索者的城市玩法', sub: '3 个模板 · 6 个城市', img: 'assets/fe-night.jpg' } } }] },
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('profile');
      const fresh = state === 'new';
      const head = `<div class="bc-cp-hd"><img src="assets/avatar.jpg" alt=""><b>探索者</b><span>@explorer · 上海</span></div>
        <div class="bc-cp-stats">${(fresh ? [['0', '人玩过'], ['0', '完成'], ['0', '城市数'], ['0', '被复用']] : [['1,284', '人玩过'], ['862', '完成'], ['6', '城市数'], ['14', '被复用']]).map(([v, k]) => `<div><b>${v}</b><span>${k}</span></div>`).join('')}</div>`;
      const make = `<div class="bc-cp-make"><button${at({ push: 'mini-template' })}><span>${I('plus', 22)}</span><b>迷你模板</b><small>3–5 站 · 约 10 分钟</small></button><button${at({ push: 'walk-record' })}><span>${I('route', 22)}</span><b>边走边录</b><small>走完直接做成模板</small></button><button${at({ push: 'publish-topic' })}><span>${I('pencil', 22)}</span><b>完整编辑器</b><small>章节、剧情、奖励</small></button></div>`;
      if (fresh) return head + make + ui.empty({ icon: 'route', title: '做第一个模板', detail: '选 3 个你熟悉的地方，每站出一道到现场才答得出的题。10 分钟就能提交。', action: { label: '开始做迷你模板', on: { push: 'mini-template' } } });
      return `${head}${make}<div class="bc-pad" style="margin-top:16px">${ui.seg(['我的模板 · 3', '复用了我的 · ' + FORKS.length], 0, 'cp')}</div>
        ${ui.pane('cp', 0, `<div class="group bc-g">${MINE.map(([t, s, c, sub, st]) => `<div class="cell" role="button"${at(st === 'own' ? { push: 'template-fork', pstate: 'own' } : { push: 'mini-template', pstate: st })}><div class="tx"><b>${t}</b><span>${sub}</span></div><span class="bc-tag ${c}">${s}</span>${I('chev', 14)}</div>`).join('')}</div>`)}
        ${ui.pane('cp', 1, `<div class="group bc-g">${FORKS.map(([c, w, n]) => `<div class="cell" role="button"${at({ push: 'template-fork', pstate: 'copy' })}><div class="tx"><b>外滩夜行档案 · ${c}版</b><span>${w} · ${n}</span></div>${I('chev', 14)}</div>`).join('')}</div>${X.note('people', '每一份复用都署着你的名字。复用的人玩得多，你的主页也会被更多人看到。')}`)}
        <div class="spacer"></div>`;
    },
  });

  // city picker inside the fork sheet: pick one row, the dock button follows
  document.addEventListener('click', (e) => {
    const r = e.target.closest('.sheet [data-bccity]'); if (!r) return;
    const sh = r.closest('.sheet'); const c = r.dataset.bccity;
    sh.querySelectorAll('[data-bccity]').forEach((x) => { const ck = x.querySelector('svg'); if (ck) ck.remove(); });
    r.insertAdjacentHTML('beforeend', I('check', 18));
    const b = sh.querySelector('.dock-legal .btn.primary'); if (b) { b.textContent = `复制到${c}`; b.dataset.bcthen = JSON.stringify({ push: 'mini-template', pstate: 'from-fork', toast: `已复制到${c} · 换成当地的站点吧` }); }
    P.haptic && P.haptic('selection');
  });

  const st = document.createElement('style');
  st.textContent = `
.bc-tf-cover{height:240px;background:center/cover;-webkit-mask:linear-gradient(#000 55%,transparent);mask:linear-gradient(#000 55%,transparent)}
.bc-tf-id{margin:-50px 20px 0;position:relative;display:flex;flex-direction:column;gap:8px}
.bc-tf-id>b{font:700 28px/1.15 var(--sysd)}
.bc-tf-id .by{display:flex;align-items:center;gap:8px;font-size:14px;color:var(--ink2)}.bc-tf-id .by img{width:24px;height:24px;border-radius:50%;object-fit:cover}
.bc-chain{display:flex;flex-wrap:wrap;align-items:center;gap:6px;padding:8px 12px;border-radius:14px;background:rgba(10,132,255,.14);color:#9ECBFF;font-size:13px}
.bc-chain b{color:#fff}.bc-chain .arr{color:#636366}
.bc-cities{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:0 16px}
.bc-cities button{padding:12px 6px;border-radius:16px;border:0;background:#1C1C1E;color:#fff;display:flex;flex-direction:column;align-items:center;gap:2px;cursor:pointer}
.bc-cities b{font-size:15px}.bc-cities span{font-size:11.5px;color:#8E8E93}
.bc-cp-hd{display:flex;flex-direction:column;align-items:center;gap:4px;margin:4px 0 14px}
.bc-cp-hd img{width:84px;height:84px;border-radius:50%;object-fit:cover;margin-bottom:6px}.bc-cp-hd b{font:700 22px var(--sysd)}.bc-cp-hd span{font-size:13px;color:#8E8E93}
.bc-cp-stats{display:grid;grid-template-columns:repeat(4,1fr);margin:0 16px;padding:14px 0;border-radius:20px;background:#1C1C1E;text-align:center}
.bc-cp-stats b{display:block;font:700 20px var(--sysd)}.bc-cp-stats span{font-size:12px;color:#8E8E93}
.bc-cp-make{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:12px 16px 0}
.bc-cp-make button{padding:14px 8px;border-radius:18px;border:0;background:#1C1C1E;color:#fff;display:flex;flex-direction:column;align-items:center;gap:4px;cursor:pointer;text-align:center;transition:transform .3s var(--spring)}
.bc-cp-make button:active{transform:scale(.96)}
.bc-cp-make span{width:40px;height:40px;border-radius:20px;background:#2C2C2E;display:grid;place-items:center;margin-bottom:2px}.bc-cp-make b{font-size:14px}.bc-cp-make small{font-size:11px;color:#8E8E93;line-height:1.3}
`;
  document.head.appendChild(st);
})(window.Proto);
