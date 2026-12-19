/* topic-template lane · 导入游戏 (game-import) — owner 12-17: importing an outside game is its OWN entry, separate
   from 发布玩法模板. Reached from 模板 → ＋ → 导入游戏. Full-screen Revolut layout (owner refs IMG_1675 / 1680 / 1706):
   large left title + grey line, rounded source tiles + field, grouped dark card of icon rows, fine print and one
   white pill pinned at the bottom; confirm = centred card (white + grey pills); failure = bottom card, red ×.
   Flow: 选来源 → 读取 → 正在读取 → 正在检查 → 预览 → 确认导入 → 已放进「我的游戏」→ (optional) 用它做玩法模板.
   No technical text on the page (owner 12-05: no code hints / formats). App only. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const ui = P.ui;
  const COVER = 'assets/fe-night.jpg';
  const S = { up: null, name: '', cat: '', desc: '', cover: '', shots: [] };
  const SAMPLE = { name: '夜行外滩', cat: '解谜 · 线索推理', desc: '跟着线索走过外滩的夜色，在老建筑之间找出藏起来的钟声。适合 2–4 人边走边玩，大约 40 分钟。', cover: COVER, shots: ['assets/gameplay/cover-9914301.jpg', 'assets/gameplay/cover-9914001.jpg', 'assets/shanghai-slice.jpg'] };
  const CAT_GROUPS = [
    { k: 'puzzle', t: '解谜', ic: 'sparkle', items: [['密室解谜', '在场景里找机关、开锁'], ['线索推理', '收集线索推出答案'], ['拼图', '拼出完整的画面']] },
    { k: 'quiz', t: '答题', ic: 'info', items: [['知识问答', '回答和地点有关的问题'], ['猜地点', '看图猜是城市哪里']] },
    { k: 'hunt', t: '寻宝', ic: 'pin', items: [['定向寻宝', '按地图走到点位'], ['拍照打卡', '在指定机位拍一张']] },
    { k: 'story', t: '剧情', ic: 'bubble', items: [['互动剧情', '每个选择走向不同结局'], ['角色扮演', '扮演角色完成任务']] },
    { k: 'casual', t: '休闲', ic: 'play', items: [['小游戏', '一两分钟就能玩一局'], ['节奏', '跟着节拍点击']] },
  ];
  const UP_GROUPS = [
    { k: 'link', t: '链接', ic: 'route' },
    { k: 'scan', t: '扫码', ic: 'qr' },
    { k: 'file', t: '文件', ic: 'plus-doc' },
  ];
  const SH = { catTab: 0, cat: '', upTab: 0, up: null, upLink: '' };
  const GAME = { size: '4.2 MB', age: '12+' };

  if (!document.getElementById('gi-css')) {
    const st = document.createElement('style'); st.id = 'gi-css';
    st.textContent = `
.gi{padding:0 18px 24px}
.gi .lt{margin:6px 2px 0!important;max-width:100%}
.gi-sub{color:var(--text-2,#8E8E93);font-size:15px;line-height:1.4;margin:6px 2px 22px}
.gi-src{display:flex;gap:10px;margin-bottom:12px}
.gi-src button{flex:1;height:56px;border-radius:20px;border:0;background:#1C1C1E;color:#fff;font-weight:600;font-size:15px;font-family:inherit;line-height:1;display:flex;align-items:center;justify-content:center;gap:8px;transition:transform .18s,background .18s}
.gi-src button.sel{background:#3A3A3C}
.gi-src button:active{transform:scale(.97)}
.gi-field{display:flex;align-items:center;gap:10px;height:64px;border-radius:22px;background:#1C1C1E;padding:0 18px}
.gi-field input{flex:1;background:none;border:0;color:#fff;font-weight:400;font-size:17px;font-family:inherit;outline:none;min-width:0}
.gi-field input::placeholder{color:#636366}
.gi-field .x{width:24px;height:24px;border-radius:50%;background:#48484A;color:#1C1C1E;border:0;display:grid;place-items:center}
.gi-pick{display:flex;align-items:center;gap:14px;height:64px;border-radius:22px;background:#1C1C1E;padding:0 18px;color:#fff;font-size:17px;width:100%;border:0;text-align:left}
.gi-pick .muted{color:#636366}
.gi-pick .chev{margin-left:auto;color:#636366}
.gi-card{background:#161618;border-radius:22px;padding:6px 0;margin-top:16px}
.gi-row{display:flex;gap:16px;align-items:flex-start;padding:14px 18px;min-height:62px;box-sizing:border-box}
.gi-row .ic{width:28px;flex:none;color:#fff;padding-top:2px}
.gi-row b{display:block;font-weight:600;font-size:17px;font-family:inherit;line-height:1.3;color:#fff}
.gi-row span{display:block;color:#8E8E93;font-size:15px;line-height:1.4;margin-top:2px}
.gi-row .end{margin-left:auto;color:#636366;align-self:center}
.gi-row.tap{cursor:pointer}
.gi-row.tap:active{background:rgba(255,255,255,.05)}
.gi-row .spin{width:20px;height:20px;border-radius:50%;border:2.5px solid #3A3A3C;border-top-color:#fff;animation:gispin .8s linear infinite}
.gi-row .ok{color:#5E9BFF}
.gi-row.wait b{color:#8E8E93}
@keyframes gispin{to{transform:rotate(360deg)}}
@media (prefers-reduced-motion:reduce){.gi-row .spin{animation:none}}
.gi-hero{position:relative;border-radius:22px;overflow:hidden;aspect-ratio:16/10;background:#1C1C1E}
.gi-hero img{width:100%;height:100%;object-fit:cover;display:block}
.gi-hero .cap{position:absolute;left:0;right:0;bottom:0;padding:40px 18px 16px;background:linear-gradient(transparent,rgba(0,0,0,.75))}
.gi-hero .cap b{font-weight:700;font-size:22px;font-family:inherit;line-height:1.2;color:#fff;display:block}
.gi-hero .cap span{color:rgba(255,255,255,.7);font-size:14px}
.gi-bar{position:sticky;bottom:0;z-index:5;padding:12px 18px calc(18px + env(safe-area-inset-bottom,0px));background:linear-gradient(rgba(0,0,0,0),rgba(0,0,0,.92) 18px,#000 40px)}
.gi-fine{color:#8E8E93;font-size:13px;line-height:1.4;text-align:center;margin:0 6px 12px}
.gi-bar .btn{width:100%;height:56px;border-radius:28px}
.gi-bar .btn:disabled{background:#2C2C2E;color:#636366}
.gi-done{display:flex;flex-direction:column;align-items:center;text-align:center;padding-top:56px}
.gi-done .badge{width:84px;height:84px;border-radius:50%;background:#161618;display:grid;place-items:center;color:#5E9BFF;margin-bottom:22px}
.gi-done .lt{text-align:center}
.gi-mini{display:flex;gap:14px;align-items:center;background:#161618;border-radius:22px;padding:12px;margin-top:26px;width:100%;box-sizing:border-box;text-align:left}
.gi-mini img{width:64px;height:64px;border-radius:16px;object-fit:cover}
.gi-mini b{display:block;color:#fff;font-weight:600;font-size:17px;font-family:inherit}
.gi-mini span{color:#8E8E93;font-size:14px}
.gi-sec{display:flex;align-items:baseline;justify-content:space-between;margin:26px 2px 10px}
.gi-sec b{font-weight:700;font-size:20px;font-family:inherit;line-height:1.2;color:#fff}
.gi-sec span{color:#8E8E93;font-size:13px}
.gi-lbl{display:flex;justify-content:space-between;color:#8E8E93;font-size:13px;margin:16px 4px 8px}
.gi-lbl .req{color:#FF6B6B;margin-left:2px}
.gi-in{width:100%;box-sizing:border-box;height:56px;border-radius:18px;background:#1C1C1E;border:0;color:#fff;font-weight:400;font-size:17px;font-family:inherit;padding:0 16px;outline:none}
.gi-ta{width:100%;box-sizing:border-box;min-height:112px;border-radius:18px;background:#1C1C1E;border:0;color:#fff;font-weight:400;font-size:16px;font-family:inherit;line-height:1.45;padding:14px 16px;outline:none;resize:none}
.gi-in::placeholder,.gi-ta::placeholder{color:#636366}
.gi-sel{display:flex;align-items:center;width:100%;height:56px;border-radius:18px;background:#1C1C1E;border:0;color:#fff;font-weight:400;font-size:17px;font-family:inherit;padding:0 16px;text-align:left}
.gi-sel .ph{color:#636366}
.gi-sel .chev{margin-left:auto;color:#636366}
.gi-media{display:block}
.gi-shots{display:flex;gap:8px;overflow-x:auto;margin-top:8px;padding-bottom:2px;scrollbar-width:none}
.gi-shots::-webkit-scrollbar{display:none}
.gi-cov{width:100%;position:relative;aspect-ratio:16/9;border-radius:22px;background:#1C1C1E;border:0;overflow:hidden;color:#8E8E93;display:grid;place-items:center;font-size:15px}
.gi-cov img,.gi-shot img{width:100%;height:100%;object-fit:cover;display:block}
.gi-cov .tag{position:absolute;left:12px;bottom:12px;background:rgba(0,0,0,.55);color:#fff;font-size:12px;padding:5px 10px;border-radius:12px;backdrop-filter:blur(10px)}
.gi-cov .add,.gi-shot.add{display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px}
.gi-shot{position:relative;flex:none;width:84px;height:112px;border-radius:16px;background:#1C1C1E;border:0;overflow:hidden;color:#8E8E93;font-size:12px;justify-content:center}
.gi-shot .x{position:absolute;top:6px;right:6px;width:22px;height:22px;border-radius:50%;background:rgba(0,0,0,.6);color:#fff;display:grid;place-items:center}
.gi-up{background:#161618;border-radius:22px;padding:6px 0;margin-top:10px}
.gi-up .gi-row{min-height:56px}
.gi-sh{padding:0 0 18px}
.gi-sh .hd{display:flex;align-items:center;justify-content:space-between;padding:2px 18px 12px}
.gi-sh .hd b{font-weight:700;font-size:17px;color:#fff}
.gi-sh .hd button{border:0;background:none;color:#8E8E93;font-size:16px;font-family:inherit;padding:6px 2px}
.gi-sh .hd .done{color:#fff;font-weight:600}
.gi-sh .hd .done:disabled{color:#48484A}
.gi-nav{display:flex;gap:8px;overflow-x:auto;padding:0 18px 14px;scrollbar-width:none}
.gi-nav::-webkit-scrollbar{display:none}
.gi-nav button{flex:none;display:flex;align-items:center;gap:6px;height:38px;padding:0 14px;border-radius:19px;border:0;background:#2C2C2E;color:#C7C7CC;font-weight:600;font-size:15px;font-family:inherit}
.gi-nav button.on{background:#fff;color:#000}
.gi-list{margin:0 16px;background:#1C1C1E;border-radius:20px;overflow:hidden}
.gi-opt{display:flex;align-items:center;gap:14px;padding:12px 16px;min-height:62px;box-sizing:border-box;width:100%;border:0;background:none;text-align:left;color:#fff;font-family:inherit}
.gi-opt+.gi-opt{border-top:.5px solid rgba(255,255,255,.08)}
.gi-opt .ti{width:40px;height:40px;border-radius:12px;background:#2C2C2E;display:grid;place-items:center;color:#fff;flex:none}
.gi-opt .tx{flex:1;min-width:0}
.gi-opt b{display:block;font-weight:600;font-size:16px}
.gi-opt span.s{display:block;color:#8E8E93;font-size:13px;margin-top:2px}
.gi-opt .ck{width:22px;height:22px;border-radius:50%;border:1.5px solid #48484A;flex:none;display:grid;place-items:center}
.gi-opt.on .ck{background:#fff;border-color:#fff;color:#000}
.gi-opt input{width:100%;background:none;border:0;outline:none;color:#fff;font-size:16px;font-family:inherit;padding:0}
.gi-opt input::placeholder{color:#636366}
.gi-sel .ic{color:#fff;margin-right:10px;display:flex}
.gi-bar .two{display:flex;flex-direction:column;gap:10px}
.gi-bar .btn.secondary{background:#3A3A3C;color:#fff}`;
    document.head.appendChild(st);
  }



  const busyStates = ['reading', 'checking'];
  const UP_LABEL = { link: '链接', scan: '扫码', file: '文件' };
  const upSummary = (u) => !u ? '' : u.kind === 'file' ? u.v : u.src === 'type' && !u.v ? '手动输入' : u.v.replace(/^https?:\/\//, '');
  const filled = () => S.name.trim() && S.cat && S.desc.trim() && S.cover;
  const step = (done, active, title, detail) => `<div class="gi-row${!done && !active ? ' wait' : ''}"><span class="ic">${done ? `<span class="ok">${I('check', 22)}</span>` : active ? '<span class="spin" aria-label="进行中"></span>' : I('clock', 22)}</span><div><b>${title}</b>${detail ? `<span>${detail}</span>` : ''}</div></div>`;
  const row = (ic, b, sub, end, on) => `<div class="gi-row${on ? ' tap' : ''}"${on ? ` data-giact="${on}"` : ''}><span class="ic">${I(ic, 22)}</span><div><b>${b}</b>${sub ? `<span>${sub}</span>` : ''}</div>${end ? `<span class="end">${end}</span>` : ''}</div>`;
  const bar = (fine, btn) => `<div class="gi-bar">${fine ? `<div class="gi-fine">${fine}</div>` : ''}${btn}</div>`;

  function details(locked) {
    const shots = S.shots.map((src, i) => `<button class="gi-shot" data-giact="shotrm" data-i="${i}" aria-label="删除截图 ${i + 1}"${locked ? ' disabled' : ''}><img src="${src}" alt=""><span class="x">${I('xmark', 10)}</span></button>`).join('');
    const addShot = S.shots.length < 6 ? `<button class="gi-shot add" data-giact="shotadd"${locked ? ' disabled' : ''}>${I('plus', 20)}截图</button>` : '';
    return `<div class="gi-sec"><b>游戏信息</b></div>
      <div class="gi-media">
        <button class="gi-cov" data-giact="cover" aria-label="${S.cover ? '更换封面' : '上传封面'}"${locked ? ' disabled' : ''}>${S.cover ? `<img src="${S.cover}" alt=""><span class="tag">${I('camera', 12)} 封面</span>` : `<span class="add">${I('camera', 26)}上传封面</span>`}</button>
        <div class="gi-shots">${shots}${addShot}</div>
      </div>
      <div class="gi-lbl"><span>游戏名称<i class="req">*</i></span><span id="gi-name-c">${S.name.length}/20</span></div>
      <input class="gi-in" id="gi-name" maxlength="20" placeholder="给游戏起个名字" value="${esc(S.name)}"${locked ? ' disabled' : ''}>
      <div class="gi-lbl"><span>分类<i class="req">*</i></span></div>
      <button class="gi-sel" data-giact="cat"${locked ? ' disabled' : ''}>${S.cat ? esc(S.cat) : '<span class="ph">选择分类</span>'}<span class="chev">${I('chev', 16)}</span></button>
      <div class="gi-lbl"><span>简介<i class="req">*</i></span><span id="gi-desc-c">${S.desc.length}/200</span></div>
      <textarea class="gi-ta" id="gi-desc" maxlength="200" placeholder="介绍一下怎么玩、适合谁、大概玩多久"${locked ? ' disabled' : ''}>${esc(S.desc)}</textarea>`;
  }

  function upload(state) {
    const busy = busyStates.includes(state);
    const ready = ['ready', 'confirm'].includes(state);
    const reading = state === 'reading';
    const u = S.up;
    const ic = u ? UP_GROUPS.find((x) => x.k === u.kind).ic : 'route';
    const sel = `<button class="gi-sel" data-giact="up"${busy ? ' disabled' : ''}>${u ? `<span class="ic">${I(ic, 18)}</span>${esc(UP_LABEL[u.kind])} · <span style="color:#8E8E93;margin-left:4px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;max-width:58%">${esc(upSummary(u))}</span>` : '<span class="ph">选择上传方式</span>'}<span class="chev">${I('chev', 16)}</span></button>`;
    let status = '';
    if (busy) status = `<div class="gi-up">${step(!reading, reading, reading ? '正在读取游戏' : '读取完成', '')}${step(false, !reading, '安全检查', '确认没有外部跳转和付费入口')}${step(false, false, '适配手机', '')}</div>`;
    else if (ready) status = `<div class="gi-up">
        ${row('check', '可以导入', `网页游戏 · ${GAME.size}`)}
        ${row('play', '试玩一下', '和玩家看到的一样', I('chev', 16), 'trial')}
        ${row('lock', '安全检查通过', '没有发现外部跳转和付费入口')}
        ${row('pin', '会用到定位', '用来判断玩家是否走到点位，玩家可以拒绝')}
        ${row('person', `适合 ${GAME.age} 玩家`, '审核时会再确认一次')}</div>`;
    const typing = u && u.kind === 'link' && u.src === 'type' && !busy && !ready;
    const typed = typing ? `<input class="gi-in" id="gi-link" type="url" inputmode="url" autocomplete="off" style="margin-top:10px" placeholder="粘贴或输入游戏链接" value="${esc(u.v)}"><button class="btn secondary" data-giact="read" style="width:100%;height:52px;border-radius:26px;margin-top:10px;background:#3A3A3C;color:#fff"${u.v.trim() ? '' : ' disabled'}>读取游戏</button>` : '';
    return `<div class="gi-lbl"><span>上传方式<i class="req">*</i></span></div>${sel}${typed}${status}`;
  }

  function formPage(state) {
    const busy = busyStates.includes(state);
    const ready = ['ready', 'confirm'].includes(state);
    const can = ready && filled();
    const fine = ready && !filled() ? '填好带 * 的信息就可以导入' : '只能导入你有权发布的游戏。导入后只有你能看到，审核通过后就能在玩法模板里选它';
    return `<div class="gi"><div class="lt">导入游戏</div><div class="gi-sub" style="margin-bottom:4px">把你做好的网页小游戏放进城瘾</div>
      ${details(busy)}${upload(state)}</div>
      ${bar(fine, `<button class="btn primary" data-giact="confirm"${can ? '' : ' disabled'}>导入游戏</button>`)}`;
  }

  function donePage() {
    return `<div class="gi"><div class="gi-done"><div class="badge">${I('check', 40)}</div><div class="lt">已放进「我的游戏」</div><div class="gi-sub" style="margin-bottom:0">审核通常在 1 个工作日内完成，通过后会通知你</div>
      <div class="gi-mini"><img src="${S.cover || COVER}" alt=""><div><b>${esc(S.name || SAMPLE.name)}</b><span>${esc((S.cat || SAMPLE.cat).split(' · ')[0])} · 审核中 · 只有你能看到</span></div></div></div></div>
      ${bar('', `<div class="two"><button class="btn primary" data-push="template-editor" data-params='{"game":"import"}'>用它做玩法模板</button><button class="btn secondary" data-back>完成</button></div>`)}`;
  }

  /* pop-ups: same pattern as the mini-program 选择玩法 sheet — 退出 · title · 完成, category tags scroll sideways
     (icon before each label), the chosen category's options listed below (icon + name + note + check). */
  // 12-19 pop-up audit: the kit's C header (round × left, centred title, blue ✓ right) instead of 退出 / 完成 text buttons
  const head = (title, can, done) => `<div class="ios-sh"><button class="ios-x" data-close aria-label="关闭">${I('xmark', 16)}</button><h4>${title}</h4><button class="ios-ok" data-giact="${done}"${can ? '' : ' disabled'} aria-label="完成">${I('check', 16)}</button></div>`;
  const nav = (groups, tab, act) => `<div class="gi-nav" role="tablist">${groups.map((g, i) => `<button role="tab" aria-selected="${i === tab}" class="${i === tab ? 'on' : ''}" data-giact="${act}" data-i="${i}">${I(g.ic, 15)}${g.t}</button>`).join('')}</div>`;
  const opt = (on, ic, name, sub, attrs) => `<button class="gi-opt${on ? ' on' : ''}" role="radio" aria-checked="${on}" ${attrs}><span class="ti">${I(ic, 20)}</span><span class="tx"><b>${name}</b>${sub ? `<span class="s">${sub}</span>` : ''}</span><span class="ck">${on ? I('check', 12) : ''}</span></button>`;
  const SHEETS = {
    cat: () => {
      const g = CAT_GROUPS[SH.catTab];
      return `<div class="gi-sh" data-gi-sheet="cat">${head('选择分类', !!SH.cat, 'catdone')}${nav(CAT_GROUPS, SH.catTab, 'cattab')}
        <div class="gi-list">${g.items.map(([n, sub]) => { const v = `${g.t} · ${n}`; return opt(SH.cat === v, g.ic, n, sub, `data-giact="catpick" data-v="${esc(v)}"`); }).join('')}</div></div>`;
    },
    up: () => {
      const g = UP_GROUPS[SH.upTab]; const u = SH.up;
      let list = '';
      if (g.k === 'link') list = opt(u && u.kind === 'link' && u.src === 'clip', 'plus-doc', '从剪贴板粘贴', '复制了链接就点这里', 'data-giact="uppick" data-kind="link" data-src="clip"')
        + opt(u && u.kind === 'link' && u.src === 'type', 'pencil', '手动输入', '回到表单里填写链接', 'data-giact="uppick" data-kind="link" data-src="type"');
      if (g.k === 'scan') list = opt(u && u.kind === 'scan', 'qr', '扫描二维码', '扫电脑上导出页面显示的二维码', 'data-giact="uppick" data-kind="scan" data-src="camera"');
      if (g.k === 'file') list = opt(u && u.kind === 'file' && u.src === 'files', 'plus-doc', '从“文件”App 选择', '支持压缩包', 'data-giact="uppick" data-kind="file" data-src="files"')
        + opt(u && u.kind === 'file' && u.src === 'icloud', 'tray', 'iCloud 云盘', '', 'data-giact="uppick" data-kind="file" data-src="icloud"')
        + opt(u && u.kind === 'file' && u.src === 'recent', 'clock', 'night-walk.zip', '最近使用 · 4.2 MB', 'data-giact="uppick" data-kind="file" data-src="recent"');
      return `<div class="gi-sh" data-gi-sheet="up">${head('上传方式', !!u, 'updone')}${nav(UP_GROUPS, SH.upTab, 'uptab')}<div class="gi-list">${list}</div></div>`;
    },
  };
  const repaint = () => { const w = document.querySelector('#sheet.on [data-gi-sheet]'); if (w) w.outerHTML = SHEETS[w.dataset.giSheet](); };
  const bindSheet = () => {};

  const fillSample = () => Object.assign(S, JSON.parse(JSON.stringify(SAMPLE)));
  const SAMPLE_UP = { kind: 'link', src: 'paste', v: 'https://games.example.com/night-walk' };

  P.page({
    id: 'game-import', title: '导入游戏', area: '发布', route: '(app only) 模板 ＋ › 导入游戏',
    states: ['normal', 'filled', 'reading', 'checking', 'ready', 'confirm', 'failed', 'done', 'signed-out'],
    nav: { title: '' },
    sheets: { cat: () => SHEETS.cat(), up: () => SHEETS.up() },
    render: ({ state }) => {
      if (state === 'signed-out') return `<div style="height:20px"></div>${ui.signedOut({ detail: '登录后导入你自己做的游戏' })}`;
      if (state === 'normal' && !S._touched) Object.assign(S, { up: null, name: '', cat: '', desc: '', cover: '', shots: [] });
      if (['filled', 'reading', 'checking', 'ready', 'confirm', 'done'].includes(state) && !S.name) fillSample();
      if (['reading', 'checking', 'ready', 'confirm'].includes(state) && !S.up) S.up = { ...SAMPLE_UP };
      if (state === 'failed') { if (!S.name) fillSample(); S.up = { kind: 'link', src: 'paste', v: 'https://games.example.com/broken' }; }
      if (state === 'done') return donePage();
      return formPage(state);
    },
    bind: (root, { state }) => {
      // keep the scroll position across state flips (owner 12-17: tapping must not jump to the top)
      if (S._scroll && state !== 'done') requestAnimationFrame(() => { root.scrollTop = S._scroll; });
      root.addEventListener('scroll', () => { S._scroll = root.scrollTop; }, { passive: true });
      const go = (s) => { S._touched = true; S._scroll = root.scrollTop; P.nav.setState(s); };
      const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
      if (state === 'reading') root._t = setTimeout(() => go(S.up && S.up.v.includes('broken') ? 'failed' : 'checking'), reduce ? 300 : 1200);
      if (state === 'checking') root._t = setTimeout(() => { P.haptic && P.haptic('success'); go('ready'); }, reduce ? 300 : 1400);
      if (state === 'confirm') setTimeout(() => openConfirm(), 60);
      if (state === 'failed') setTimeout(() => { P.openActionSheet({ icon: 'error', title: '这个游戏读不出来', msg: '链接打不开，或者文件已经损坏。换一个再试试', items: [{ t: '知道了', state: 'filled' }] }); const g = document.querySelector('.asheet .rv-btn.ghost'); if (g) g.remove(); }, 60);
      const refresh = () => { const b = root.querySelector('[data-giact="confirm"]'); if (b) b.disabled = !(['ready', 'confirm'].includes(state) && filled()); const f = root.querySelector('.gi-fine'); if (f && ['ready', 'confirm'].includes(state)) f.textContent = filled() ? '只能导入你有权发布的游戏。导入后只有你能看到，审核通过后就能在玩法模板里选它' : '填好带 * 的信息就可以导入'; };
      const bindText = (id, key, cid, max) => { const el = root.querySelector('#' + id); if (!el) return; el.addEventListener('input', () => { S[key] = el.value; S._touched = true; const c = root.querySelector('#' + cid); if (c) c.textContent = `${el.value.length}/${max}`; refresh(); }); };
      bindText('gi-name', 'name', 'gi-name-c', 20);
      bindText('gi-desc', 'desc', 'gi-desc-c', 200);
      const lk = root.querySelector('#gi-link');
      if (lk) lk.addEventListener('input', () => { S.up.v = lk.value; const r = root.querySelector('[data-giact="read"]'); if (r) r.disabled = !lk.value.trim(); });
      function openConfirm() { P.openDialog({ title: `导入「${S.name}」？`, msg: '会放进「我的游戏」，审核通过前只有你能看到', ok: '确认导入', cancel: '返回', then: { state: 'done' } }); }
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-giact]'); if (!b || b.disabled) return;
        const a = b.dataset.giact;
        if (a === 'confirm') { if (filled()) openConfirm(); }
        else if (a === 'cover') { S.cover = COVER; S._touched = true; P.toast('封面已上传'); go(state); }
        else if (a === 'shotadd') { const pool = SAMPLE.shots.concat(['assets/fe-night.jpg', 'assets/city-camera.jpg', 'assets/home-bg.jpg']); S.shots.push(pool[S.shots.length % pool.length]); go(state); }
        else if (a === 'shotrm') { S.shots.splice(+b.dataset.i, 1); P.toast('已删除截图'); go(state); }
        else if (a === 'cat') { SH.cat = S.cat; const gi = CAT_GROUPS.findIndex((g) => S.cat.startsWith(g.t)); SH.catTab = gi >= 0 ? gi : 0; P.openSheet('cat'); }
        else if (a === 'up') { SH.up = S.up ? { ...S.up } : null; SH.upLink = S.up && S.up.kind === 'link' && S.up.src === 'paste' ? S.up.v : ''; SH.upTab = S.up ? UP_GROUPS.findIndex((x) => x.k === S.up.kind) : 0; P.openSheet('up'); setTimeout(bindSheet, 50); }
        else if (a === 'trial') P.toast('打开试玩');
        else if (a === 'read') { if (S.up && S.up.v.trim()) go('reading'); }
      });
      if (!P._giSheetHooks) {
        P._giSheetHooks = true;
        document.addEventListener('click', (e) => {
          const b = e.target.closest('#sheet [data-giact]'); if (!b || b.disabled) return;
          const a = b.dataset.giact;
          if (a === 'cattab') { SH.catTab = +b.dataset.i; repaint(); }
          else if (a === 'catpick') { SH.cat = b.dataset.v; repaint(); }
          else if (a === 'catdone') { S.cat = SH.cat; S._touched = true; P.closeOverlays(); setTimeout(() => P.nav.setState(P._giState()), 260); }
          else if (a === 'uptab') { SH.upTab = +b.dataset.i; repaint(); }
          else if (a === 'uppick') {
            const kind = b.dataset.kind, src = b.dataset.src;
            const v = kind === 'file' ? 'night-walk.zip' : src === 'type' ? '' : 'https://games.example.com/night-walk';
            if (kind === 'scan') P.toast('已识别二维码');
            if (kind === 'link' && src === 'clip') { SH.upLink = v; }
            SH.up = { kind, src, v }; repaint();
          }
          else if (a === 'updone') { S.up = SH.up; S._touched = true; P.closeOverlays(); setTimeout(() => P.nav.setState(S.up && S.up.v ? 'reading' : 'filled'), 260); }
        }, true);
      }
      P._giState = () => state;
    },
  });
})(window.Proto);
