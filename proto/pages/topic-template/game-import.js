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
  const S = { src: 'link', link: '', file: '', name: '夜行外滩', cover: COVER };
  const GAME = { size: '4.2 MB', age: '12+' };

  if (!document.getElementById('gi-css')) {
    const st = document.createElement('style'); st.id = 'gi-css';
    st.textContent = `
.gi{padding:0 18px 150px}
.gi .lt{margin:6px 2px 0!important;max-width:100%}
.gi-sub{color:var(--text-2,#8E8E93);font-size:15px;line-height:1.4;margin:6px 2px 22px}
.gi-src{display:flex;gap:10px;margin-bottom:12px}
.gi-src button{flex:1;height:56px;border-radius:20px;border:0;background:#1C1C1E;color:#fff;font:600 15px/1 inherit;display:flex;align-items:center;justify-content:center;gap:8px;transition:transform .18s,background .18s}
.gi-src button.sel{background:#3A3A3C}
.gi-src button:active{transform:scale(.97)}
.gi-field{display:flex;align-items:center;gap:10px;height:64px;border-radius:22px;background:#1C1C1E;padding:0 18px}
.gi-field input{flex:1;background:none;border:0;color:#fff;font:400 17px inherit;outline:none;min-width:0}
.gi-field input::placeholder{color:#636366}
.gi-field .x{width:24px;height:24px;border-radius:50%;background:#48484A;color:#1C1C1E;border:0;display:grid;place-items:center}
.gi-pick{display:flex;align-items:center;gap:14px;height:64px;border-radius:22px;background:#1C1C1E;padding:0 18px;color:#fff;font-size:17px;width:100%;border:0;text-align:left}
.gi-pick .muted{color:#636366}
.gi-pick .chev{margin-left:auto;color:#636366}
.gi-card{background:#161618;border-radius:22px;padding:6px 0;margin-top:16px}
.gi-row{display:flex;gap:16px;align-items:flex-start;padding:14px 18px;min-height:62px;box-sizing:border-box}
.gi-row .ic{width:28px;flex:none;color:#fff;padding-top:2px}
.gi-row b{display:block;font:600 17px/1.3 inherit;color:#fff}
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
.gi-hero .cap b{font:700 22px/1.2 inherit;color:#fff;display:block}
.gi-hero .cap span{color:rgba(255,255,255,.7);font-size:14px}
.gi-bar{position:absolute;left:0;right:0;bottom:0;padding:12px 18px calc(18px + env(safe-area-inset-bottom,0px));background:linear-gradient(transparent,#000 28%)}
.gi-fine{color:#8E8E93;font-size:13px;line-height:1.4;text-align:center;margin:0 6px 12px}
.gi-bar .btn{width:100%;height:56px;border-radius:28px}
.gi-bar .btn:disabled{background:#2C2C2E;color:#636366}
.gi-done{display:flex;flex-direction:column;align-items:center;text-align:center;padding-top:56px}
.gi-done .badge{width:84px;height:84px;border-radius:50%;background:#161618;display:grid;place-items:center;color:#5E9BFF;margin-bottom:22px}
.gi-done .lt{text-align:center}
.gi-mini{display:flex;gap:14px;align-items:center;background:#161618;border-radius:22px;padding:12px;margin-top:26px;width:100%;box-sizing:border-box;text-align:left}
.gi-mini img{width:64px;height:64px;border-radius:16px;object-fit:cover}
.gi-mini b{display:block;color:#fff;font:600 17px inherit}
.gi-mini span{color:#8E8E93;font-size:14px}
.gi-bar .two{display:flex;flex-direction:column;gap:10px}
.gi-bar .btn.secondary{background:#3A3A3C;color:#fff}`;
    document.head.appendChild(st);
  }

  const busyStates = ['reading', 'checking'];
  const hasInput = () => (S.src === 'link' && S.link.trim()) || (S.src === 'file' && S.file) || (S.src === 'scan' && S.link);

  const srcTiles = () => `<div class="gi-src" role="tablist">${[['link', 'route', '链接'], ['scan', 'qr', '扫码'], ['file', 'plus-doc', '文件']]
    .map(([k, ic, t]) => `<button role="tab" aria-selected="${S.src === k}" class="${S.src === k ? 'sel' : ''}" data-giact="src" data-v="${k}">${I(ic, 18)}${t}</button>`).join('')}</div>`;

  const input = (locked) => {
    if (S.src === 'file') return `<button class="gi-pick" data-giact="pickFile"${locked ? ' disabled' : ''}>${I('plus-doc', 20)}${S.file ? esc(S.file) : '<span class="muted">选择游戏文件</span>'}<span class="chev">${I('chev', 16)}</span></button>`;
    if (S.src === 'scan' && !S.link) return `<button class="gi-pick" data-giact="scan">${I('qr', 20)}<span class="muted">扫描电脑上显示的二维码</span><span class="chev">${I('chev', 16)}</span></button>`;
    return `<label class="gi-field">${I('route', 20)}<input id="gi-link" type="url" inputmode="url" autocomplete="off" placeholder="粘贴游戏链接" value="${esc(S.link)}"${locked ? ' disabled' : ''}>${S.link && !locked ? `<button class="x" data-giact="clear" aria-label="清除">${I('xmark', 12)}</button>` : ''}</label>`;
  };

  const step = (done, active, title, detail) => `<div class="gi-row${!done && !active ? ' wait' : ''}"><span class="ic">${done ? `<span class="ok">${I('check', 22)}</span>` : active ? '<span class="spin" aria-label="进行中"></span>' : I('clock', 22)}</span><div><b>${title}</b>${detail ? `<span>${detail}</span>` : ''}</div></div>`;

  const bar = (fine, btn) => `<div class="gi-bar">${fine ? `<div class="gi-fine">${fine}</div>` : ''}${btn}</div>`;

  function formPage(state) {
    const busy = busyStates.includes(state);
    const reading = state === 'reading';
    const progress = busy ? `<div class="gi-card">${step(!reading, reading, reading ? '正在读取游戏' : '读取完成', '')}${step(false, !reading, '安全检查', '确认没有外部跳转和付费入口')}${step(false, false, '适配手机', '')}</div>` : '';
    const label = state === 'reading' ? '正在读取' : state === 'checking' ? '正在检查' : '读取';
    const can = hasInput();
    return `<div class="gi"><div class="lt">导入游戏</div><div class="gi-sub">把你做好的网页小游戏放进城瘾，之后可以在玩法模板里使用</div>
      ${srcTiles()}${input(busy)}${progress}</div>
      ${bar('只能导入你有权发布的游戏', `<button class="btn primary${busy ? ' busy' : ''}" data-giact="read"${can && !busy ? '' : ' disabled'}>${busy ? '' : label}</button>`)}`;
  }

  function readyPage() {
    const row = (ic, b, s, end, on) => `<div class="gi-row${on ? ' tap' : ''}"${on ? ` data-giact="${on}"` : ''}><span class="ic">${I(ic, 22)}</span><div><b>${b}</b>${s ? `<span>${s}</span>` : ''}</div>${end ? `<span class="end">${end}</span>` : ''}</div>`;
    return `<div class="gi"><div class="lt">检查通过</div><div class="gi-sub">确认一下信息，没问题就可以导入</div>
      <div class="gi-hero"><img src="${S.cover}" alt=""><div class="cap"><b>${esc(S.name)}</b><span>网页游戏 · ${GAME.size}</span></div></div>
      <div class="gi-card">
        ${row('pencil', '游戏名称', esc(S.name), I('chev', 16), 'rename')}
        ${row('camera', '封面', '用游戏里的画面，也可以换一张', I('chev', 16), 'cover')}
        ${row('play', '试玩一下', '和玩家看到的一样', I('chev', 16), 'trial')}
      </div>
      <div class="gi-card">
        ${row('lock', '安全检查通过', '没有发现外部跳转和付费入口')}
        ${row('pin', '会用到定位', '用来判断玩家是否走到点位，玩家可以拒绝')}
        ${row('person', `适合 ${GAME.age} 玩家`, '审核时会再确认一次')}
      </div></div>
      ${bar('导入后只有你能看到。审核通过后，就能在玩法模板里选它', '<button class="btn primary" data-giact="confirm">导入游戏</button>')}`;
  }

  function donePage() {
    return `<div class="gi"><div class="gi-done"><div class="badge">${I('check', 40)}</div><div class="lt">已放进「我的游戏」</div><div class="gi-sub" style="margin-bottom:0">审核通常在 1 个工作日内完成，通过后会通知你</div>
      <div class="gi-mini"><img src="${S.cover}" alt=""><div><b>${esc(S.name)}</b><span>审核中 · 只有你能看到</span></div></div></div></div>
      ${bar('', `<div class="two"><button class="btn primary" data-push="template-editor" data-params='{"game":"import"}'>用它做玩法模板</button><button class="btn secondary" data-back>完成</button></div>`)}`;
  }

  P.page({
    id: 'game-import', title: '导入游戏', area: '发布', route: '(app only) 模板 ＋ › 导入游戏',
    states: ['normal', 'link', 'reading', 'checking', 'ready', 'confirm', 'failed', 'done', 'signed-out'],
    nav: { title: '' },
    sheets: {
      rename: () => `<h4>游戏名称</h4><div class="pad"><input class="member-in" id="gi-name" maxlength="16" value="${esc(S.name)}" placeholder="给游戏起个名字"><div class="tiny faint" style="margin:8px 2px 14px">最多 16 个字</div><button class="btn primary" data-giact="saveName">完成</button></div>`,
    },
    render: ({ state }) => {
      if (state === 'signed-out') return `<div style="height:20px"></div>${ui.signedOut({ detail: '登录后导入你自己做的游戏' })}`;
      if (state === 'link' && !S.link) S.link = 'https://games.example.com/night-walk';
      if (state === 'normal') { S.link = ''; S.file = ''; S.src = S.src || 'link'; }
      if (state === 'ready' || state === 'confirm') return readyPage();
      if (state === 'done') return donePage();
      if (state === 'failed' && !S.link) S.link = 'https://games.example.com/broken';
      return formPage(state);
    },
    bind: (root, { state }) => {
      const go = (s) => P.nav.setState(s);
      const reduce = matchMedia('(prefers-reduced-motion: reduce)').matches;
      if (state === 'reading') root._t = setTimeout(() => go(S.link.includes('broken') ? 'failed' : 'checking'), reduce ? 300 : 1200);
      if (state === 'checking') root._t = setTimeout(() => { P.haptic && P.haptic('success'); go('ready'); }, reduce ? 300 : 1400);
      if (state === 'confirm') setTimeout(() => openConfirm(), 60);
      if (state === 'failed') setTimeout(() => { P.openActionSheet({ icon: 'error', title: '这个游戏读不出来', msg: '链接打不开，或者文件已经损坏。换一个再试试', items: [{ t: '知道了', state: 'link' }] }); const g = document.querySelector('.asheet .rv-btn.ghost'); if (g) g.remove(); }, 60);
      const inp = root.querySelector('#gi-link');
      if (inp) inp.addEventListener('input', () => {
        S.link = inp.value;
        const b = root.querySelector('[data-giact="read"]'); if (b) b.disabled = !hasInput();
      });
      function openConfirm() {
        P.openDialog({ title: `导入「${S.name}」？`, msg: '会放进「我的游戏」，审核通过前只有你能看到', ok: '确认导入', cancel: '返回', then: { state: 'done' } });
      }
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-giact]'); if (!b) return;
        const a = b.dataset.giact;
        if (a === 'src') { S.src = b.dataset.v; go(hasInput() ? 'link' : 'normal'); }
        else if (a === 'clear') { e.preventDefault(); S.link = ''; go('normal'); }
        else if (a === 'pickFile') { S.file = 'night-walk.zip'; P.openActionSheet({ title: '选择游戏文件', items: [{ t: '从“文件”App 选择', state: 'link' }, { t: 'iCloud 云盘', state: 'link' }] }); }
        else if (a === 'scan') { P.toast('已识别二维码'); S.link = 'https://games.example.com/night-walk'; go('link'); }
        else if (a === 'read') { if (hasInput()) go('reading'); }
        else if (a === 'confirm') openConfirm();
        else if (a === 'rename') P.openSheet('rename');
        else if (a === 'cover') P.openActionSheet({ title: '封面', items: [{ t: '用游戏里的画面', toast: '已换成游戏画面' }, { t: '从相册选择', toast: '打开相册' }] });
        else if (a === 'trial') P.toast('打开试玩');
      });
      document.addEventListener('click', function nameSave(e) {
        const b = e.target.closest('[data-giact="saveName"]'); if (!b) return;
        const v = (document.getElementById('gi-name') || {}).value; if (v && v.trim()) S.name = v.trim();
        P.closeOverlays(); go('ready'); document.removeEventListener('click', nameSave);
      });
    },
  });
})(window.Proto);
