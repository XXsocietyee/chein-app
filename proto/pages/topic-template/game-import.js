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
  const S = { src: 'link', link: '', file: '', name: '', cat: '', desc: '', cover: '', shots: [] };
  const SAMPLE = { name: '夜行外滩', cat: '解谜', desc: '跟着线索走过外滩的夜色，在老建筑之间找出藏起来的钟声。适合 2–4 人边走边玩，大约 40 分钟。', cover: COVER, shots: ['assets/gameplay/cover-9914301.jpg', 'assets/gameplay/cover-9914001.jpg', 'assets/shanghai-slice.jpg'] };
  const CATS = ['解谜', '答题', '寻宝', '剧情', '动作', '休闲'];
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
.gi-bar .two{display:flex;flex-direction:column;gap:10px}
.gi-bar .btn.secondary{background:#3A3A3C;color:#fff}`;
    document.head.appendChild(st);
  }


  const busyStates = ['reading', 'checking'];
  const hasUpload = () => (S.src === 'file' && S.file) || ((S.src === 'link' || S.src === 'scan') && S.link.trim());
  const filled = () => S.name.trim() && S.cat && S.desc.trim() && S.cover;
  const counter = (n, max) => `<span>${n}/${max}</span>`;

  const srcTiles = (locked) => `<div class="gi-src" role="tablist">${[['link', 'route', '链接'], ['scan', 'qr', '扫码'], ['file', 'plus-doc', '文件']]
    .map(([k, ic, t]) => `<button role="tab" aria-selected="${S.src === k}" class="${S.src === k ? 'sel' : ''}" data-giact="src" data-v="${k}"${locked ? ' disabled' : ''}>${I(ic, 18)}${t}</button>`).join('')}</div>`;

  const input = (locked) => {
    if (S.src === 'file') return `<button class="gi-pick" data-giact="pickFile"${locked ? ' disabled' : ''}>${I('plus-doc', 20)}${S.file ? esc(S.file) : '<span class="muted">选择游戏文件</span>'}<span class="chev">${I('chev', 16)}</span></button>`;
    if (S.src === 'scan' && !S.link) return `<button class="gi-pick" data-giact="scan">${I('qr', 20)}<span class="muted">扫描电脑上显示的二维码</span><span class="chev">${I('chev', 16)}</span></button>`;
    return `<label class="gi-field">${I('route', 20)}<input id="gi-link" type="url" inputmode="url" autocomplete="off" placeholder="粘贴游戏链接" value="${esc(S.link)}"${locked ? ' disabled' : ''}>${S.link && !locked ? `<button class="x" data-giact="clear" aria-label="清除">${I('xmark', 12)}</button>` : ''}</label>`;
  };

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
    let status = '';
    if (busy) status = `<div class="gi-up">${step(!reading, reading, reading ? '正在读取游戏' : '读取完成', '')}${step(false, !reading, '安全检查', '确认没有外部跳转和付费入口')}${step(false, false, '适配手机', '')}</div>`;
    else if (ready) status = `<div class="gi-up">
        ${row('check', '可以导入', `网页游戏 · ${GAME.size}`, `<button class="link tiny" data-giact="reup">重新上传</button>`)}
        ${row('play', '试玩一下', '和玩家看到的一样', I('chev', 16), 'trial')}
        ${row('lock', '安全检查通过', '没有发现外部跳转和付费入口')}
        ${row('pin', '会用到定位', '用来判断玩家是否走到点位，玩家可以拒绝')}
        ${row('person', `适合 ${GAME.age} 玩家`, '审核时会再确认一次')}</div>`;
    const choose = ready ? '' : `${srcTiles(busy)}${input(busy)}`;
    const readBtn = !busy && !ready ? `<button class="btn secondary" style="width:100%;height:52px;border-radius:26px;margin-top:12px;background:#3A3A3C;color:#fff" data-giact="read"${hasUpload() ? '' : ' disabled'}>读取游戏</button>` : '';
    return `<div class="gi-sec"><b>上传方式</b><span>选一种方式上传游戏</span></div>${choose}${readBtn}${status}`;
  }

  function formPage(state) {
    const busy = busyStates.includes(state);
    const ready = ['ready', 'confirm'].includes(state);
    const can = ready && filled();
    const fine = ready && !filled() ? '填好上面带 * 的信息就可以导入' : '只能导入你有权发布的游戏。导入后只有你能看到，审核通过后就能在玩法模板里选它';
    return `<div class="gi"><div class="lt">导入游戏</div><div class="gi-sub" style="margin-bottom:4px">把你做好的网页小游戏放进城瘾</div>
      ${details(busy)}${upload(state)}</div>
      ${bar(fine, `<button class="btn primary" data-giact="confirm"${can ? '' : ' disabled'}>导入游戏</button>`)}`;
  }

  function donePage() {
    return `<div class="gi"><div class="gi-done"><div class="badge">${I('check', 40)}</div><div class="lt">已放进「我的游戏」</div><div class="gi-sub" style="margin-bottom:0">审核通常在 1 个工作日内完成，通过后会通知你</div>
      <div class="gi-mini"><img src="${S.cover || COVER}" alt=""><div><b>${esc(S.name || SAMPLE.name)}</b><span>${esc(S.cat || SAMPLE.cat)} · 审核中 · 只有你能看到</span></div></div></div></div>
      ${bar('', `<div class="two"><button class="btn primary" data-push="template-editor" data-params='{"game":"import"}'>用它做玩法模板</button><button class="btn secondary" data-back>完成</button></div>`)}`;
  }

  const fillSample = () => Object.assign(S, JSON.parse(JSON.stringify(SAMPLE)));

  P.page({
    id: 'game-import', title: '导入游戏', area: '发布', route: '(app only) 模板 ＋ › 导入游戏',
    states: ['normal', 'filled', 'reading', 'checking', 'ready', 'confirm', 'failed', 'done', 'signed-out'],
    nav: { title: '' },
    render: ({ state }) => {
      if (state === 'signed-out') return `<div style="height:20px"></div>${ui.signedOut({ detail: '登录后导入你自己做的游戏' })}`;
      if (state === 'normal' && !S._touched) { Object.assign(S, { src: 'link', link: '', file: '', name: '', cat: '', desc: '', cover: '', shots: [] }); }
      if (['filled', 'reading', 'checking', 'ready', 'confirm', 'done'].includes(state) && !S.name) fillSample();
      if (['filled', 'reading', 'checking', 'ready', 'confirm'].includes(state) && !hasUpload()) { S.src = 'link'; S.link = 'https://games.example.com/night-walk'; }
      if (state === 'failed') { if (!S.name) fillSample(); S.src = 'link'; S.link = 'https://games.example.com/broken'; }
      if (state === 'done') return donePage();
      return formPage(state);
    },
    bind: (root, { state }) => {
      const go = (s) => { S._touched = true; P.nav.setState(s); };
      const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
      if (state === 'reading') root._t = setTimeout(() => go(S.link.includes('broken') ? 'failed' : 'checking'), reduce ? 300 : 1200);
      if (state === 'checking') root._t = setTimeout(() => { P.haptic && P.haptic('success'); go('ready'); }, reduce ? 300 : 1400);
      if (state === 'confirm') setTimeout(() => openConfirm(), 60);
      if (state === 'failed') setTimeout(() => { P.openActionSheet({ icon: 'error', title: '这个游戏读不出来', msg: '链接打不开，或者文件已经损坏。换一个再试试', items: [{ t: '知道了', state: 'filled' }] }); const g = document.querySelector('.asheet .rv-btn.ghost'); if (g) g.remove(); }, 60);
      const btn = () => root.querySelector('[data-giact="confirm"]');
      const refresh = () => { const b = btn(); if (b) b.disabled = !(['ready', 'confirm'].includes(state) && filled()); const r = root.querySelector('[data-giact="read"]'); if (r) r.disabled = !hasUpload(); };
      const bindText = (id, key, cid, max) => { const el = root.querySelector('#' + id); if (!el) return; el.addEventListener('input', () => { S[key] = el.value; S._touched = true; const c = root.querySelector('#' + cid); if (c) c.textContent = `${el.value.length}/${max}`; refresh(); }); };
      bindText('gi-name', 'name', 'gi-name-c', 20);
      bindText('gi-desc', 'desc', 'gi-desc-c', 200);
      const inp = root.querySelector('#gi-link');
      if (inp) inp.addEventListener('input', () => { S.link = inp.value; S._touched = true; refresh(); });
      function openConfirm() {
        P.openDialog({ title: `导入「${S.name}」？`, msg: '会放进「我的游戏」，审核通过前只有你能看到', ok: '确认导入', cancel: '返回', then: { state: 'done' } });
      }
      const rer = () => go(state === 'normal' ? 'normal' : state);
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-giact]'); if (!b || b.disabled) return;
        const a = b.dataset.giact;
        if (a === 'src') { S.src = b.dataset.v; rer(); }
        else if (a === 'clear') { e.preventDefault(); S.link = ''; rer(); }
        else if (a === 'pickFile') { S.file = 'night-walk.zip'; P.openActionSheet({ title: '选择游戏文件', items: [{ t: '从“文件”App 选择', state: state === 'normal' ? 'normal' : 'filled' }, { t: 'iCloud 云盘', state: state === 'normal' ? 'normal' : 'filled' }] }); S._touched = true; }
        else if (a === 'scan') { P.toast('已识别二维码'); S.link = 'https://games.example.com/night-walk'; rer(); }
        else if (a === 'read') { if (hasUpload()) go('reading'); }
        else if (a === 'reup') { S.link = ''; S.file = ''; go('filled'); }
        else if (a === 'confirm') { if (filled()) openConfirm(); }
        else if (a === 'cover') { S.cover = S.cover ? S.cover : COVER; S._touched = true; P.toast(S.cover ? '封面已上传' : ''); rer(); }
        else if (a === 'shotadd') { const pool = SAMPLE.shots.concat(['assets/fe-night.jpg', 'assets/city-camera.jpg', 'assets/home-bg.jpg']); S.shots.push(pool[S.shots.length % pool.length]); S._touched = true; rer(); }
        else if (a === 'shotrm') { S.shots.splice(+b.dataset.i, 1); P.toast('已删除截图'); rer(); }
        else if (a === 'cat') P.openActionSheet({ title: '选择分类', items: CATS.map((c) => ({ t: c + (S.cat === c ? '  ✓' : ''), gicat: c })) });
        else if (a === 'trial') P.toast('打开试玩');
      });
      document.addEventListener('click', function catPick(e) {
        const it = e.target.closest('.asheet [data-gicat]'); if (!it) return;
        S.cat = it.dataset.gicat; S._touched = true; P.closeOverlays(); document.removeEventListener('click', catPick, true); setTimeout(rer, 250);
      }, true);
    },
  });
})(window.Proto);
