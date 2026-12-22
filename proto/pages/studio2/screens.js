/* studio2 · the five screens of the author journey (kit: 00-kit.js).
   studio2-works   我的作品      large collapsing title · grouped cards · bottom search + compose
   studio2-editor  故事编辑器    toolbar only · one flowing document · inline blocks · '/' menu + accessory bar
   studio2-place   选地点        full-bleed roam map · floating Close + search · centre pin · short bottom card
   studio2-test    试玩          the real play look + play kit card · tiny preview overlay
   studio2-publish 发布主题      the mini-program 发布主题 rows as a sheet over the document */
(function (P) {
  'use strict';
  const S2 = P.s2;
  const ui = P.ui;
  const I = P.icon;
  const esc = P.esc;
  const AREA = '主题工作室 · studio2';

  /* ================= 我的作品 ================= */
  const WORKS = [
    { grp: '最近', id: 'w1', title: '梧桐邮差', cover: 'assets/shanghai-slice.jpg', line: '第 2 章 · 巷口 —— 老板娘把围裙擦了擦…', when: '3 分钟前', st: ['草稿', ''] },
    { grp: '最近', id: 'w2', title: '苏州河的第七盏灯', cover: 'assets/fe-night.jpg', line: '5 章 · 4 个谜题', when: '昨天', st: ['审核中', 'warn'] },
    { grp: '已上架', id: 'w3', title: '城市线索路线', cover: 'assets/city-camera.jpg', line: '6 章 · 3 报名 · 28 浏览', when: '12月14日', st: ['已上架', 'ok'] },
    { grp: '已上架', id: 'w4', title: '老城慢行', cover: 'assets/flavor-tour.jpg', line: '4 章 · 12 报名', when: '11月30日', st: ['已上架', 'ok'] },
  ];
  const card = (w) => `<div class="s2-card"${ui.attrs({ push: 'studio2-editor', params: { id: w.id }, pstate: 'writing' })} role="button" aria-label="${esc(w.title)}，${w.st[0]}">
      <img src="${w.cover}" alt=""><div class="tx"><b>${esc(w.title)}</b><p>${esc(w.line)}</p><small><span class="s2-st ${w.st[1]}">${w.st[0]}</span>· ${w.when}</small></div></div>`;
  P.page({
    id: 'studio2-works', title: '我的作品', area: AREA, route: '/subpackageA/pages/myproject/index（主题）',
    states: ['normal', 'empty'],
    refs: { normal: 'B43-myproject-topic', empty: 'B43-myproject-topic' },
    nav: { title: '', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '按最近编辑排序', toast: '已按最近编辑排序' }, { t: '按名称排序', toast: '已按名称排序' }, { t: '我的项目（活动 · 模板）', push: 'my-projects' }] } } }] },
    render: ({ state }) => {
      const head = '<div class="lt">我的作品</div>';
      if (state === 'empty') {
        return `${head}<div class="s2 s2-works"><div class="s2-empty"><div class="art" aria-hidden="true"><img class="bg" src="assets/topic-template/empty_state_bg.svg" alt=""><img class="fg" src="assets/topic-template/empty_state_figure.svg" alt=""></div><b>还没有作品</b><p>写一个发生在你城市里的故事。先写字，地点和谜题随时插进去。</p></div></div>
          <div class="s2 s2-bottom"><button class="btn primary"${ui.attrs({ push: 'studio2-editor', pstate: 'empty' })} style="height:52px">${I('pencil', 18)}写第一个故事</button></div>`;
      }
      const groups = ['最近', '已上架'];
      return `${head}<div class="s2 s2-works">${groups.map((g) => `<div class="s2-sec">${g}</div><div class="s2-cards">${WORKS.filter((w) => w.grp === g).map(card).join('')}</div>`).join('')}</div>
        <div class="s2 s2-bottom"><div class="s2-search" role="search" tabindex="0" data-toast="搜索作品标题和正文">${I('search', 17)}搜索作品</div><button class="s2-compose"${ui.attrs({ push: 'studio2-editor', pstate: 'empty' })} aria-label="新故事">${I('pencil', 20)}</button></div>`;
    },
    bind: (root) => S2.mark(root),
  });

  /* ================= 故事编辑器 ================= */
  P.page({
    id: 'studio2-editor', title: '故事编辑器', area: AREA, route: '/pages/publish/fabu/index（章节正文）',
    states: ['writing', 'empty', 'format', 'insert', 'normal'],
    refs: { writing: 'B48-fabu-step1', empty: 'B48-fabu-step1', insert: 'B48-fabu-step1' },
    nav: false, tabbar: false,
    render: ({ state }) => {
      const st = state === 'normal' ? 'reading' : state;
      const tray = st === 'reading' ? '' : (st === 'format' ? S2.acc(true) + S2.fmt() : S2.acc(false)) + S2.keyboard();
      const doc = S2.doc({ empty: st === 'empty', slash: st === 'insert', caret: st === 'writing' || st === 'format' });
      const extra = st === 'insert' ? '<div class="s2-scrim" data-s2="close"></div>' + S2.insertSheet() : '';
      return `<div class="s2 s2-ed">${S2.docBar()}<div class="s2-doc">${doc}</div><div data-s2-tray data-kind="${st === 'reading' ? 'none' : st === 'format' ? 'fmt' : 'kb'}">${tray}</div>${st === 'reading' ? `<button class="glass-btn" style="position:absolute;right:16px;bottom:40px;width:52px;height:52px;border-radius:26px" data-s2="insert" aria-label="插入">${I('plus', 22)}</button>` : ''}${extra}</div>`;
    },
    bind: (root, ctx) => {
      S2.bindDoc(root);
      // scroll the doc so the caret line sits above the keyboard (writing / insert)
      const d = root.querySelector('.s2-doc');
      // writing/format: the puzzle block and the caret line both in view; insert: the '/' line just above the sheet
      if (d && ctx.state === 'writing') setTimeout(() => { const hs = d.querySelectorAll('.s2-h'); if (hs[1]) d.scrollTop = Math.max(0, hs[1].offsetTop - d.offsetTop - 12); }, 30);
      if (d && ctx.state === 'format') setTimeout(() => { const z = d.querySelector('.s2-pz'); if (z) d.scrollTop = Math.max(0, z.offsetTop - d.offsetTop - 60); }, 30);
      if (d && ctx.state === 'insert') setTimeout(() => { const c = d.querySelector('.s2-caret'); const sh = root.querySelector('.s2-sheet'); if (c && sh) d.scrollTop = Math.max(0, c.offsetTop - d.offsetTop - (sh.getBoundingClientRect().top - d.getBoundingClientRect().top) + 56); }, 30);
    },
  });

  /* ================= 选地点 ================= */
  const MARKS = [{ no: 1, x: 44, y: 30 }, { no: 3, x: 76, y: 62 }];
  P.page({
    id: 'studio2-place', title: '选地点', area: AREA, route: '/pages/publish/fabu/index?view=map',
    states: ['normal', 'searching'],
    refs: {},
    nav: false, tabbar: false,
    render: ({ state, params }) => {
      const ch = S2.work.chapters[((params && params.ch) || 2) - 1] || S2.work.chapters[1];
      const pl = ch.place || { name: '未命名地点', addr: '拖动地图，把大头针放到入口', r: 50 };
      const search = state === 'searching';
      const top = `<div class="s2-top"><button class="glass-btn" style="width:44px;padding:0;flex:none" data-back aria-label="关闭">${I('xmark', 18)}</button>${search ? `<label class="s2-search" style="color:var(--i)">${I('search', 17)}<input value="豆浆" aria-label="搜索地点" style="flex:1;min-width:0;background:none;border:0;color:inherit;font:inherit;outline:none"></label>` : `<div class="s2-search" role="search" tabindex="0" data-state="searching">${I('search', 17)}搜索地点或地址</div>`}</div>`;
      const marks = MARKS.filter((m) => m.no !== ch.no).map((m) => `<button class="s2-mk" style="left:${m.x}%;top:${m.y}%" data-toast="第 ${m.no} 章的地点" aria-label="第 ${m.no} 章的地点">${m.no}</button>`).join('');
      const pin = `<div class="s2-pinc" aria-hidden="true"><div class="s2-ring"></div><div class="s2-pin"><div class="hd">${I('pin', 18)}</div><div class="st"></div><div class="sh"></div></div></div>`;
      const side = `<div class="s2-side" style="top:${search ? 130 : 130}px"><button class="glass-btn" style="width:44px;padding:0" data-toast="已回到当前位置" aria-label="定位">${I('compass', 20)}</button></div>`;
      const cardBody = search
        ? `<small>搜索结果</small><div class="s2-res">${ui.group([
            { icon: 'pin', title: '巷口豆浆', sub: '黄浦区福州路 88 号 · 320 米', on: { state: 'normal' } },
            { icon: 'pin', title: '老街豆浆铺', sub: '黄浦区福佑路 12 号 · 1.2 公里', on: { state: 'normal' } },
            { icon: 'pin', title: '豆浆油条（河南中路店）', sub: '黄浦区河南中路 155 号 · 1.6 公里', on: { state: 'normal' } },
          ])}</div>`
        : `<small>第 ${ch.no} 章 · ${esc(ch.title)}</small><h3>${esc(pl.name)}</h3><p>${esc(pl.addr)}</p>
          <div class="s2-rad">到达范围${ui.seg(['30 米', '50 米', '100 米'], 1, 's2r')}</div>
          <button class="btn primary"${ui.attrs({ back: '', toast: '地点已放进第 ' + ch.no + ' 章' })}>放在这里</button>`;
      return `<div class="s2" style="position:absolute;inset:0">${S2.map()}${search ? '' : marks + pin}${top}${search ? '' : side}<div class="s2-pcard">${cardBody}</div></div>`;
    },
    bind: (root) => S2.mark(root),
  });

  /* ================= 试玩 ================= */
  P.page({
    id: 'studio2-test', title: '试玩', area: AREA, route: '/pages/play/index?preview=1',
    states: ['normal', 'gate'],
    refs: { normal: 'F42-game-text-answer', gate: 'B12-play-classic' },
    nav: false, tabbar: false,
    render: ({ state }) => {
      const GP = P.gp;
      const ch = S2.work.chapters[1];
      const look = GP && GP.lookClass ? GP.lookClass() : '';
      const lookStyle = GP && GP.lookStyle ? GP.lookStyle() : '';
      const overlay = `<div class="s2-pv" role="toolbar" aria-label="预览"><i></i>预览 · 不计分<button data-asheet='${JSON.stringify({ title: '跳到', items: S2.work.chapters.map((c) => ({ t: `第 ${c.no} 章 · ${c.title}`, state: c.no === 2 ? 'normal' : 'gate' })) })}'>第 2 章 ${I('down', 11)}</button></div>`;
      const back = `<button class="glass-btn s2-back" data-back aria-label="回到编辑">${I('pencil', 16)}回到编辑</button>`;
      const head = `<div class="chap">第 ${ch.no} 章</div><h2>${esc(ch.title)}</h2><p class="lead">${esc(ch.paras[0])}</p>`;
      let body;
      if (state === 'gate') {
        const rj = P.rj;
        const mini = rj && rj.map ? rj.X(rj.map({ lit: new Set(rj.geo.DISTRICTS.map((d) => d.id)), pins: [], labels: true })) : '';
        body = `${head}<div class="s2-gate"><div class="mini">${mini}<div class="s2-pinc" style="top:62%" aria-hidden="true"><div class="s2-ring" style="width:90px;height:90px;margin:-45px 0 0 -45px"></div><div class="s2-pin"><div class="hd">${I('pin', 18)}</div><div class="st"></div><div class="sh"></div></div></div></div><b>到巷口豆浆，这一章才会打开</b><div class="dist">320 米</div><p>预览里可以不走过去，直接模拟到达。</p><button class="btn primary" data-state="normal">${I('pin', 16)}模拟到达</button></div>`;
      } else {
        // the real 文字作答 kit; its hints come from the author's puzzle block (the kit's own sample hints are swapped out)
        const kit = GP && GP.kits && GP.kits.type ? GP.kits.type.render({ title: ch.puzzle.q, answer: '绿' }).replace(/data-hints='[^']*'/, `data-hints='${esc(JSON.stringify(ch.puzzle.hints))}'`) : '';
        body = `${head}<div class="gameplay-card" style="background:rgba(40,40,44,.55);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)">${kit}</div>`;
      }
      return `<div class="s2 ${look}" style="${lookStyle};position:absolute;inset:0;overflow-y:auto">${overlay}<div class="s2-play">${body}</div>${back}</div>`;
    },
    bind: (root) => {
      S2.mark(root);
      // the kit's verdict carries its own sample explanation; in preview show the author's line instead
      const out = root.querySelector('.gameplay-kitout');
      if (out && window.MutationObserver) new MutationObserver(() => { const k = out.closest('.gameplay-kit'); const p = out.querySelector('.gameplay-verdict p'); if (k && k.dataset.result === 'ok' && p && !p.dataset.s2) { p.dataset.s2 = '1'; p.textContent = S2.work.chapters[1].puzzle.pass; } }).observe(out, { childList: true, subtree: true });
    },
  });

  /* ================= 发布主题（弹层） ================= */
  P.page({
    id: 'studio2-publish', title: '发布主题', area: AREA, route: '/pages/publish/fabu/index（提交）',
    states: ['normal', 'submitted'],
    refs: { normal: 'B48-fabu-step1', submitted: 'B50-fabu-step3' },
    nav: false, tabbar: false,
    render: ({ state }) => `<div class="s2 s2-ed">${S2.docBar()}<div class="s2-doc">${S2.doc({})}</div>
      <div class="s2-scrim"></div><div class="s2-sheet" role="dialog" aria-label="发布主题" style="max-height:86%;overflow-y:auto">${S2.sheetHead('发布主题', 'data-back')}${S2.publishBody(state === 'submitted')}</div></div>`,
    bind: (root) => S2.bindDoc(root),
  });
})(window.Proto);
