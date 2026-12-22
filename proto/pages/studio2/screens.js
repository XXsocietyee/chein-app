/* studio2 · the five screens of the author journey (kit: 00-kit.js).
   Owner rule 12-22: pages that exist in the mini-program are OPTIMISED from their current state (same name, structure,
   sections, order); pages that don't exist are built reference-first.
   studio2-works   我的项目      xcx-existing → optimised: B43/B44 tabs 主题/活动/模板 + card anatomy; adds grouping, bottom search + compose
   studio2-publish 发布主题      xcx-existing → optimised: publish-fabu__new hub row for row, player-dark; chapters open the editor
   studio2-editor  故事编辑器    new → reference-first: toolbar only · one flowing document · inline blocks · '/' menu + accessory bar
   studio2-place   选地点        new → reference-first: full-bleed roam map · floating Close + search · centre pin · short bottom card
   studio2-test    试玩          new → reference-first: the real play look + play kit card · tiny preview overlay */
(function (P) {
  'use strict';
  const S2 = P.s2;
  const ui = P.ui;
  const I = P.icon;
  const esc = P.esc;
  const AREA = '主题工作室 · studio2';

  /* ================= 我的项目 (xcx-existing → optimised) ================= */
  // mini-program anatomy (B43): thumbnail left · title · status top-right · hairline · footer '3 报名 · 28 浏览'
  const COVER_MAP = 'assets/topic-template/route_city_cover.jpg';
  const WORKS = {
    topic: [
      { grp: '最近', id: 'w1', title: '梧桐邮差', cover: 'assets/shanghai-slice.jpg', line: '第 2 章 · 巷口 —— 老板娘把围裙擦了擦…', when: '3 分钟前编辑', st: ['草稿', 'dim'], foot: '3 章 · 2 个地点', go: { push: 'studio2-publish', pstate: 'normal' } },
      { grp: '最近', id: 'w2', title: '苏州河的第七盏灯', cover: 'assets/fe-night.jpg', line: '5 章 · 4 个谜题', when: '昨天提交', st: ['审核中', 'warn'], foot: '0 报名 · 0 浏览', go: { push: 'studio2-publish', pstate: 'normal' } },
      { grp: '已上架', id: 'w3', title: '城市线索路线', cover: COVER_MAP, line: '上海市黄浦区', when: '12月14日上架', st: ['进行中', 'ok'], foot: '3 报名 · 28 浏览', go: { push: 'project-detail', params: { id: 'pj1' } } },
      { grp: '已上架', id: 'w4', title: '老城慢行', cover: 'assets/flavor-tour.jpg', line: '上海市黄浦区', when: '11月30日上架', st: ['进行中', 'ok'], foot: '12 报名 · 164 浏览', go: { push: 'project-detail', params: { id: 'pj1' } } },
    ],
    activity: [
      { id: 'a1', title: '周六夜游 · 外滩信号', cover: 'assets/fe-night.jpg', line: '12月27日 19:30 · 外滩', when: '', st: ['报名中', 'ok'], foot: '8 报名 · 52 浏览', go: { push: 'activity-detail', params: { id: 'a1' } } },
    ],
    template: [
      { id: 't1', title: '巷口问答', cover: COVER_MAP, line: '节点玩法 · 10 分钟', when: '未提交广场', st: ['通过', 'ok'], foot: '0 次引用', go: { push: 'template-detail', params: { id: 'g1' } } },
    ],
  };
  const card = (w) => `<div class="s2-card"${ui.attrs(w.go)} role="button" aria-label="${esc(w.title)}，${w.st[0]}，${esc(w.foot)}">
      <div class="mn"><img src="${w.cover}" alt="" loading="lazy"><div class="tx"><div class="hd"><span class="when">${esc(w.when)}</span><span class="s2-st ${w.st[1]}">${w.st[0]}</span></div><b>${esc(w.title)}</b><p>${esc(w.line)}</p></div></div>
      <div class="ft">${esc(w.foot)}<span>${I('chev', 12)}</span></div></div>`;
  const worksEmpty = (title, copy, label, go) => `<div class="s2-empty"><div class="art" aria-hidden="true"><img class="bg" src="assets/topic-template/empty_state_bg.svg" alt=""><img class="fg" src="assets/topic-template/empty_state_figure.svg" alt=""></div><b>${esc(title)}</b><p>${esc(copy)}</p>${label ? `<button class="btn primary" style="margin-top:18px;width:auto;padding:0 24px"${ui.attrs(go)}>${I('pencil', 16)}${esc(label)}</button>` : ''}</div>`;
  P.page({
    id: 'studio2-works', title: '我的项目', area: AREA, route: '/subpackageA/pages/myproject/index',
    states: ['normal', 'empty'],
    refs: { normal: 'B43-myproject-topic', empty: 'B43-myproject-topic' },
    nav: { title: '', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '按最近编辑排序', toast: '已按最近编辑排序' }, { t: '按名称排序', toast: '已按名称排序' }, { t: '账户收益', push: 'earnings' }] } } }] },
    render: ({ state }) => {
      const empty = state === 'empty';
      const head = '<div class="lt">我的项目</div>';
      const tabs = `<div class="s2-tabs">${ui.seg(['主题', '活动', '模板'], 0, 's2mp', 'wide')}</div>`;
      const topics = empty ? [] : WORKS.topic;
      const t0 = topics.length
        ? ['最近', '已上架'].map((g) => `<div class="s2-sec">${g}</div><div class="s2-cards">${topics.filter((w) => w.grp === g).map(card).join('')}</div>`).join('')
        : worksEmpty('还没有主题', '写一个发生在你城市里的故事。先起个名字，章节、地点和谜题随时加。', '发布第一个主题', { push: 'studio2-publish', pstate: 'empty' });
      const t1 = empty ? worksEmpty('还没有活动', '单场活动从主题里发起，报名和签到都在这里看。') : `<div class="s2-sec">报名中</div><div class="s2-cards">${WORKS.activity.map(card).join('')}</div>`;
      const t2 = empty ? worksEmpty('还没有模板', '把一个好用的谜题做成模板，别人也能放进自己的主题。') : `<div class="s2-sec">节点玩法</div><div class="s2-cards">${WORKS.template.map(card).join('')}</div>`;
      const bottom = empty ? '' : `<div class="s2 s2-bottom"><div class="s2-search" role="search" tabindex="0" data-toast="搜索项目标题和正文">${I('search', 17)}搜索我的项目</div><button class="s2-compose"${ui.attrs({ push: 'studio2-publish', pstate: 'empty' })} aria-label="发布新主题">${I('pencil', 20)}</button></div>`;
      return `${head}<div class="s2">${tabs}</div><div class="s2 s2-works">${ui.pane('s2mp', 0, t0, 0)}${ui.pane('s2mp', 1, t1, 0)}${ui.pane('s2mp', 2, t2, 0)}</div>${bottom}`;
    },
    // the mini-program uses plain underline tabs; the skin kits paint a track on .seg with !important, so clear it inline
    bind: (root) => { S2.mark(root); const g = root.querySelector('.s2-tabs .seg'); if (g) ['background', 'margin', 'border-radius', 'backdrop-filter'].forEach((k) => g.style.setProperty(k, k === 'margin' ? '0' : k === 'border-radius' ? '0' : 'none', 'important')); },
  });

  /* ================= 发布主题 page (xcx-existing → optimised) ================= */
  // publish-fabu__new kept row for row: title + 已存本机 · 主题详情 · 模式 / 票务 tiles · 角色 · 章节 · bottom bar list/map + 保存草稿 + 下一步
  const CAST = [{ n: '周', c: '#E3C878' }, { n: '老', c: '#9FD6C4' }, { n: '你', c: '#F2EBDF' }];
  P.page({
    id: 'studio2-publish', title: '发布主题', area: AREA, route: '/pages/publish/fabu/index',
    states: ['normal', 'empty', 'map', 'check', 'submitted'],
    refs: { normal: 'B48-fabu-step1', empty: 'B48-fabu-step1', map: 'B48-fabu-step1', check: 'B49-fabu-step2', submitted: 'B50-fabu-step3' },
    nav: false, tabbar: false,
    render: ({ state }) => {
      const empty = state === 'empty';
      const w = S2.work;
      const top = `<div class="s2-ptop"><button class="glass-btn" style="width:44px;padding:0" data-back aria-label="返回">${I('back', 18)}</button><button class="glass-btn" style="width:44px;padding:0"${ui.attrs({ asheet: { items: [{ t: '预览玩家视角', push: 'studio2-test' }, { t: '从模板开始', push: 'template' }, { t: '清空本地草稿', destructive: true, dialog: { title: '清空本地草稿？', msg: '还没发布的章节都会从本机删除。', ok: '清空', danger: true, then: { state: 'empty' } } }] } })} aria-label="更多">${I('ellipsis', 18)}</button></div>`;
      const bar = (map) => `<div class="s2-fbar"><div class="tabs" role="tablist"><button class="tab${map ? '' : ' on'}" role="tab" aria-selected="${!map}" aria-label="列表" data-state="${empty ? 'empty' : 'normal'}">${I('fabu-list', 22)}<i></i></button><button class="tab${map ? ' on' : ''}" role="tab" aria-selected="${map}" aria-label="地图" data-state="map">${I('map', 20)}<i></i></button></div>
        <button class="sec"${ui.attrs({ busy: '', 'busy-then': { toast: '草稿已保存到本机' } })}>保存草稿</button><button class="pri" data-state="${empty ? 'empty' : 'check'}"${empty ? ' data-toast="先起个名字，再加一章"' : ''}>下一步 <span aria-hidden="true">→</span></button></div>`;
      if (state === 'map') {
        const marks = w.chapters.filter((c) => c.place).map((c, i) => `<button class="s2-mk" style="left:${[44, 70][i]}%;top:${[34, 56][i]}%"${ui.attrs({ push: 'studio2-place', params: { ch: c.no } })} aria-label="第 ${c.no} 章 · ${esc(c.place.name)}">${c.no}</button>`).join('');
        return `<div class="s2 s2-pg mapv">${top}${S2.map()}${marks}${bar(true)}</div>`;
      }
      const chapters = empty
        ? `<div class="s2-chempty"><span class="ico">${I('pin', 24)}</span><b>还没有章节</b><p>每一章是城市里的一个地点和一段故事。</p><button class="btn primary" style="width:auto;padding:0 22px"${ui.attrs({ push: 'studio2-editor', pstate: 'empty' })}>${I('plus', 16)}写第一章</button></div>`
        : `<div class="s2-chs">${w.chapters.map((c) => {
            const unfinished = !c.place || c.paras[0] === '（还没写）';
            const sub = c.paras[0] === '（还没写）' ? '还没写' : c.paras[0];
            return `<div class="s2-chr"${ui.attrs({ push: 'studio2-editor', params: { ch: c.no }, pstate: c.no === 3 ? 'writing' : 'normal' })} role="button" aria-label="第 ${c.no} 章 ${esc(c.title)}，打开故事编辑器"><span class="no">${c.no}</span><div class="tx"><b>${esc(c.title)}</b><p>${esc(sub)}</p><small class="${c.place ? '' : 'no-pl'}">${I('pin', 12)}${c.place ? esc(c.place.name) + (c.puzzle ? ' · 1 个谜题' : '') : '还没放地点'}</small></div>${unfinished ? '<span class="s2-st warn">未写完</span>' : ''}${I('chev', 13)}</div>`;
          }).join('')}</div><button class="s2-pill"${ui.attrs({ push: 'studio2-editor', params: { ch: 4 }, pstate: 'writing' })}>${I('plus', 15)}添加章节</button>`;
      const roleRow = `<div class="s2-entry" style="min-height:64px"><div class="m" data-toast="角色：给玩家分配身份" role="button"><b>角色</b>${empty ? '' : `<div class="faces">${CAST.map((r) => `<span style="background:${r.c}">${r.n}</span>`).join('')}<small>3 位</small></div>`}</div><button class="toggle${empty ? '' : ' on'}" data-toggle aria-label="角色" aria-pressed="${empty ? 'false' : 'true'}"></button></div>`;
      const body = `<div class="s2-pg-sc">${top}
        <div class="s2-pt"><i aria-hidden="true">*</i><textarea rows="1" maxlength="30" placeholder="未命名主题" aria-label="主题名称">${empty ? '' : esc(w.title)}</textarea></div>
        <span class="s2-local" role="status"><i></i>已存本机</span>
        <div class="s2-entry" data-toast="打开主题详情：封面 · 简介 · 城市" role="button" aria-label="主题详情，还有 ${empty ? 3 : 1} 项未填"><div class="m"><b>主题详情</b><span class="s2-miss">* 还有 ${empty ? 3 : 1} 项未填</span></div>${I('chev', 15)}</div>
        <div class="s2-tiles">
          <button class="s2-tile"${ui.attrs({ asheet: { title: '模式', items: [{ t: '城市定向', toast: '已选城市定向' }, { t: '自由探索', toast: '已选自由探索' }] } })} aria-label="模式：城市定向，切换"><span class="ico">${I('flag', 18)}</span><span class="eb">模式</span><span class="nm">城市定向</span><span class="ac">切换${I('chev', 11)}</span></button>
          <button class="s2-tile"${ui.attrs({ push: 'topic-pricing' })} aria-label="票务设置，还有 ${empty ? 9 : 5} 项未填"><span class="ico">${I('ticket', 18)}</span><span class="eb">票务</span><span class="nm">票务设置</span><span class="ac s2-miss">* 还有 ${empty ? 9 : 5} 项未填</span></button>
        </div>
        ${roleRow}
        <div class="s2-chh"><b>章节</b>${empty ? '' : '<span>3 章 · 2 个地点 · 1 个谜题</span>'}</div>
        ${chapters}</div>`;
      const sheet = state === 'check' || state === 'submitted'
        ? `<div class="s2-scrim" data-state="normal"></div><div class="s2-sheet" role="dialog" aria-label="发布前检查" style="max-height:86%;overflow-y:auto">${S2.sheetHead(state === 'submitted' ? '发布主题' : '发布前检查', 'data-state="normal"')}${S2.publishBody(state === 'submitted')}</div>`
        : '';
      return `<div class="s2 s2-pg">${body}${bar(false)}${sheet}</div>`;
    },
    bind: (root) => {
      S2.mark(root);
      const t = root.querySelector('.s2-pt textarea');
      if (t) t.addEventListener('keydown', (e) => { if (e.key === 'Enter') e.preventDefault(); });
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-s2p="submit"]'); if (!b) return;
        b.disabled = true; b.innerHTML = '<span class="s2-spin" aria-label="提交中"></span>';
        setTimeout(() => { if (root.isConnected) P.nav.setState('submitted'); }, 900);
      });
    },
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

})(window.Proto);
