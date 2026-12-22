/* ui-1 · play-chapter (design/ui1-1222, ui1-play/index.html, phone A2 · 这一章的旁白).
   The chapter page of a live run. Everything on it comes from the server's PlayChapter (/api/play/nodes `chapters`):
   name, description, imgArr (first picture), audioUrl, chapterLocked. Nothing is invented: no picture → the page
   starts with the title; no text → only the number and the title; no recording → no narration bar.
   It opens (1) by itself when the server unlocks a chapter during the run, and (2) from 章节, the list of chapters
   already open. Opening by itself (owner review on #769): never over something the player is doing. Only when the
   play page is in front and nothing else is open (no sheet, camera, answer field, dialog, other chapter) and no
   narration is playing; otherwise the chapter waits and opens when the player is back on the free play page. If
   several unlock at once only the newest opens; the others are in 章节. After a relaunch or a resumed run, chapters
   that were already open never open again (the first read only learns what is open). Locked chapters stay in the list, dimmed, with their title only when the server sends one.
   Close is leading (full-screen cover) and returns to the play page. The reading position of every chapter is kept
   while the run is open. Narration never starts by itself and stops when the page closes.
   Sample texts below are the prototype's fixture (theme 一猫三主), not app data. Black, white and grey only. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const IMG = (n) => `assets/gameplay/ch-${n}.jpg`;
  if (!P.icons.pc1book) P.icons.pc1book = '<path fill="currentColor" d="M3 5.5C5.5 4.3 8.5 4.2 11 5.6V20c-2.5-1.3-5.5-1.2-8 0zm18 0c-2.5-1.2-5.5-1.3-8 .1V20c2.5-1.3 5.5-1.2 8 0z"/>';
  const NUM_ZH = ['一', '二', '三', '四', '五', '六', '七', '八', '九', '十'];
  const mark = (n) => L(`第${NUM_ZH[n - 1] || n}章`, `Chapter ${n}`);

  /* fixture shaped like PlayChapter: id, name?, description?, image?, audio (seconds) ?, locked */
  const CHAPTERS = () => [
    { id: 9914610, n: 1, name: L('弄堂口', 'The mouth of the lane'), locked: false, image: IMG('9914612'), audio: null,
      text: [L('猫在弄堂口停了一下，回头看了你一眼。', 'The cat stops at the mouth of the lane and looks back at you.'), L('它走得不快，好像知道你会跟上来。', 'It walks slowly, as if it knows you will follow.')] },
    { id: 9914611, n: 2, name: L('树下喂猫的人', 'The cat feeder under the tree'), locked: false, image: IMG('9914611'), audio: 160,
      text: [L('每天下午三点，有人提着一只小碗，坐到这棵梧桐树下。', 'Every day at three, someone brings a small bowl and sits under this plane tree.'), L('黑猫先到，后面还跟着两只。它们不急，等碗放稳了才过来。', 'The black cat comes first, two more behind it. They wait until the bowl is set down.'), L('碗换过好几只，坐的位置一直没变。', 'The bowl has changed many times; the seat never has.')] },
    { id: 9914613, n: 3, name: L('窗边的另一只', 'The other one at the window'), locked: true, image: IMG('9914613'), audio: null, text: [] },
    { id: 9914614, n: 4, name: null, locked: true, image: null, audio: null, text: [] },
  ];

  /* state of the open run (memory only): the open chapter, the reading position per chapter, the player */
  const S = { cur: 9914611, marks: {}, t: 0, on: false, rate: 1, timer: null, watch: null, dur: 0 };

  const css = `
.pc1{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;z-index:1;text-align:left}
.pc1 *{text-align:inherit}
.pc1-sc{position:absolute;inset:0;overflow-y:auto;-webkit-overflow-scrolling:touch;padding-bottom:40px}
.pc1-sc.has-bar{padding-bottom:140px}
.pc1-chp{height:270px;background:center/cover;position:relative}
.pc1-chp:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.5),rgba(0,0,0,0) 35%,rgba(0,0,0,0) 50%,#000)}
.pc1-ctx{padding:0 20px;margin:-34px auto 0;position:relative;max-width:calc(36em + 40px)}
.pc1-ctx.top{margin-top:0;padding-top:112px}
.pc1-ctx small{display:block;font-size:13px;color:#a1a1a6;font-weight:600}
.pc1-ctx .pc1-h{display:block;text-align:left;font-size:28px;font-weight:800;letter-spacing:-.02em;margin:3px 0 14px;line-height:1.15}
.pc1-ctx p{font-size:18.5px;line-height:1.72;color:#ececf0;margin-bottom:14px;max-width:36em}
.pc1-fadeb{position:absolute;left:0;right:0;bottom:0;height:150px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 62%);pointer-events:none}
.pc1-nar{position:absolute;left:12px;right:12px;bottom:26px;min-height:66px;border-radius:33px;background:#1c1c1e;display:flex;align-items:center;gap:12px;padding:9px 16px 9px 9px;box-shadow:0 10px 30px rgba(0,0,0,.6)}
.pc1-nar .pl{width:48px;height:48px;border-radius:50%;background:#fff;color:#000;border:0;display:flex;align-items:center;justify-content:center;flex:0 0 auto}
.pc1-nar .pl svg{width:20px;height:20px;fill:#000}
.pc1-nar .md{flex:1;min-width:0}
.pc1-nar .md b{font-size:14.5px;font-weight:600;display:flex;justify-content:space-between;gap:8px}
.pc1-nar .md em{font-style:normal;font-weight:500;color:#98989d;font-size:12.5px;font-variant-numeric:tabular-nums}
.pc1-nar input{display:block;width:100%;margin:-8px 0 -12px;accent-color:#fff;height:44px;cursor:pointer;touch-action:none}
.pc1-nar .sp{font-size:14px;font-weight:600;color:#fff;min-width:44px;min-height:44px;background:none;border:0;text-align:right}
.pc1-list{padding:112px 16px 40px}
.pc1-list .pc1-h{display:block;text-align:left;margin:0;font-size:28px;font-weight:800;letter-spacing:-.02em;padding:0 4px 14px}
.pc1-g{background:#1c1c1e;border-radius:16px;overflow:hidden}
.pc1-r{display:flex;align-items:center;gap:12px;width:100%;min-height:64px;padding:10px 14px;border:0;border-top:1px solid #2c2c2e;background:none;color:#fff;font:inherit;text-align:left}
.pc1-r:first-child{border-top:0}
.pc1-r .th{width:44px;height:44px;border-radius:10px;background:#2c2c2e center/cover;flex:0 0 auto;display:flex;align-items:center;justify-content:center;color:#8e8e93}
.pc1-r .th svg{width:18px;height:18px}
.pc1-r .tx{flex:1;min-width:0}
.pc1-r small{display:block;font-size:12px;color:#98989d;font-weight:600}
.pc1-r b{display:block;font-size:16px;font-weight:600;line-height:1.3}
.pc1-r em{font-style:normal;font-size:12.5px;color:#98989d}
.pc1-r[aria-disabled=true] b{color:#8e8e93}
.pc1-r .chev{color:#636366;font-size:20px}
.reduce-motion .pc1 *{transition:none!important;animation:none!important}`;
  if (!document.getElementById('pc1-css')) document.head.insertAdjacentHTML('beforeend', `<style id="pc1-css">${css}</style>`);

  const fmt = (s) => Math.floor(s / 60) + ':' + String(Math.floor(s % 60)).padStart(2, '0');
  const PLAY = '<path d="M7 4.5v15l12.5-7.5z"/>';
  const PAUSE = '<path d="M7 5h3.5v14H7zM13.5 5H17v14h-3.5z"/>';

  /* which chapters 章节 lists: open ones that have something to read, and every locked one (title only if sent) */
  const listed = (all) => all.filter((c) => c.locked || c.name || c.text.length || c.image || c.audio);

  function reader(ch) {
    const bar = ch.audio ? `<div class="pc1-nar"><button class="pl" data-pc1-play aria-label="${S.on ? L('暂停旁白', 'Pause narration') : L('播放旁白', 'Play narration')}"><svg viewBox="0 0 24 24">${S.on ? PAUSE : PLAY}</svg></button>
      <div class="md"><b>${L('听这一章', 'Listen to this chapter')}<em data-pc1-tm>${S.t ? fmt(S.t) + ' / ' + fmt(ch.audio) : fmt(ch.audio)}</em></b><input type="range" min="0" max="${ch.audio}" step="1" value="${Math.floor(S.t)}" data-pc1-seek aria-label="${L('播放位置', 'Position')}"></div>
      <button class="sp" data-pc1-rate aria-label="${L('播放速度', 'Playback speed')} ${S.rate}×">${S.rate}×</button></div>` : '';
    const pic = ch.image ? `<div class="pc1-chp" style="background-image:url(${ch.image})" role="img" aria-label="${esc(ch.name || mark(ch.n))}"></div>` : '';
    const title = ch.name ? `<div class="pc1-h" role="heading" aria-level="1">${esc(ch.name)}</div>` : '';
    return `<div class="pc1"><div class="pc1-sc${ch.audio ? ' has-bar' : ''}" data-pc1-scroll="${ch.id}">${pic}
      <div class="pc1-ctx${ch.image ? '' : ' top'}"><small>${esc(mark(ch.n))}</small>${title || `<div class="pc1-h" role="heading" aria-level="1">${esc(mark(ch.n))}</div>`}${ch.text.map((p) => `<p>${esc(p)}</p>`).join('')}</div></div>
      ${ch.audio ? '<div class="pc1-fadeb"></div>' : ''}${bar}</div>`;
  }

  function list(all) {
    const rows = listed(all).map((c) => {
      const lockedTitle = c.locked ? (c.name ? esc(c.name) : esc(mark(c.n))) : esc(c.name || mark(c.n));
      const th = c.locked ? `<span class="th">${I('lock', 18)}</span>` : `<span class="th" style="${c.image ? `background-image:url(${c.image})` : ''}">${c.image ? '' : I('pc1book', 18)}</span>`;
      const sub = c.locked ? L('未解锁', 'Locked') : (c.audio ? L('有旁白', 'Narrated') : '');
      return `<button class="pc1-r" ${c.locked ? 'aria-disabled="true" tabindex="-1"' : `data-pc1-open="${c.id}"`} aria-label="${esc((c.locked && !c.name ? '' : mark(c.n) + '，') + lockedTitle + (sub ? '，' + sub : ''))}">
        ${th}<span class="tx">${c.name ? `<small>${esc(mark(c.n))}</small>` : ''}<b>${c.locked && !c.name ? esc(mark(c.n)) : lockedTitle}</b>${sub ? `<em>${sub}</em>` : ''}</span>${c.locked ? '' : '<span class="chev" aria-hidden="true">›</span>'}</button>`;
    }).join('');
    return `<div class="pc1"><div class="pc1-sc"><div class="pc1-list"><div class="pc1-h" role="heading" aria-level="1">${L('章节', 'Chapters')}</div><div class="pc1-g">${rows}</div></div></div></div>`;
  }

  /* fixture variants for the states that drop a field the server did not send */
  function chapterFor(state, all) {
    const base = all.find((c) => c.id === S.cur && !c.locked) || all[1];
    if (state === 'unlocked') return Object.assign({}, all[2], { locked: false, text: [L('窗户开着一条缝。另一只猫趴在窗台上，尾巴垂下来，一动不动。', 'The window is open a crack. The other cat lies on the sill, tail hanging down, perfectly still.'), L('屋里有人在说话，声音很轻。', 'Someone is talking inside, very softly.')] });
    if (state === 'no-audio') return Object.assign({}, base, { audio: null });
    if (state === 'no-picture') return Object.assign({}, base, { image: null });
    if (state === 'no-text') return Object.assign({}, base, { text: [] });
    return base;
  }

  function stop() { if (S.timer) clearInterval(S.timer); S.timer = null; S.on = false; }
  function paint(sheet) {
    const tm = sheet.querySelector('[data-pc1-tm]'); const sk = sheet.querySelector('[data-pc1-seek]');
    if (tm) tm.textContent = S.t ? fmt(S.t) + ' / ' + fmt(S.dur) : fmt(S.dur);
    if (sk && document.activeElement !== sk) sk.value = Math.floor(S.t);
    const pl = sheet.querySelector('[data-pc1-play]');
    if (pl) { pl.querySelector('svg').innerHTML = S.on ? PAUSE : PLAY; pl.setAttribute('aria-label', S.on ? L('暂停旁白', 'Pause narration') : L('播放旁白', 'Play narration')); }
  }

  const STATES = ['normal', 'unlocked', 'list', 'no-audio', 'no-picture', 'no-text', 'loading', 'error', 'signed-out'];
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    unlocked: '刚解锁 · 自动打开', list: '章节列表', 'no-audio': '没有录音', 'no-picture': '没有图片', 'no-text': '没有文字',
  });

  P.page({
    id: 'play-chapter', title: L('章节', 'Chapter'), area: '玩法', route: '/pages/play/index (chapters · chapter audio)',
    parent: 'play-session', present: 'cover', states: STATES, tabbar: false,
    nav: { title: '', clear: true },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="pc1"><div style="padding-top:112px">${ui.skeleton('detail')}</div></div>`;
      if (state === 'error') return `<div class="pc1"><div style="padding-top:112px">${ui.error()}</div></div>`;
      if (state === 'signed-out') return `<div class="pc1"><div style="padding-top:112px">${ui.signedOut()}</div></div>`;
      const all = CHAPTERS();
      if (state === 'list') return list(all);
      return reader(chapterFor(state, all));
    },
    bind: (root, ctx) => {
      /* the framework reuses one sheet element for every pop-up: listeners go on it once and read S */
      const sheet = root.closest('.sheet') || root;
      const all = CHAPTERS();
      S.dur = (chapterFor(ctx.state, all) || {}).audio || 0;
      /* narration stops when the page closes (the cover leaves the DOM or the sheet closes) */
      if (!S.watch) S.watch = setInterval(() => { const n = document.querySelector('.pc1-nar'); if (!n || !n.closest('.sheet.on')) { stop(); S.t = 0; clearInterval(S.watch); S.watch = null; } }, 400);
      /* the reading position of this chapter, kept while the run is open */
      const sc = sheet.querySelector('[data-pc1-scroll]');
      if (sc) {
        const id = sc.dataset.pc1Scroll; const want = S.marks[id] || 0;
        const put = () => { if (sc.isConnected && want) sc.scrollTop = want; };
        requestAnimationFrame(put); setTimeout(put, 120); setTimeout(() => { put(); sc.addEventListener('scroll', () => { S.marks[id] = sc.scrollTop; }, { passive: true }); }, 400);
      }
      if (ctx.state === 'unlocked' && P.haptic) P.haptic('success');
      if (sheet.dataset.pc1Bound) return;
      sheet.dataset.pc1Bound = '1';
      sheet.addEventListener('click', (e) => {
        if (!e.target.closest('.pc1')) return;
        const open = e.target.closest('[data-pc1-open]');
        if (open) {
          /* one cover at a time: the list closes, then the chapter opens over the play page */
          S.cur = +open.dataset.pc1Open; stop(); S.t = 0; if (P.haptic) P.haptic('selection');
          if (P.closeTop) P.closeTop(true);
          setTimeout(() => P.nav.push('play-chapter', {}, 'normal'), 320); return;
        }
        if (e.target.closest('[data-pc1-play]')) {
          /* only on a tap: never autoplay */
          if (S.on) { stop(); } else {
            S.on = true;
            S.timer = setInterval(() => { S.t += 0.25 * S.rate; if (S.t >= S.dur) { S.t = 0; stop(); } paint(sheet); }, 250);
          }
          if (P.haptic) P.haptic('selection');
          paint(sheet); return;
        }
        const rb = e.target.closest('[data-pc1-rate]');
        if (rb) {
          S.rate = S.rate === 1 ? 1.25 : S.rate === 1.25 ? 1.5 : 1;
          rb.textContent = S.rate + '×'; rb.setAttribute('aria-label', L('播放速度', 'Playback speed') + ' ' + S.rate + '×');
        }
      });
      sheet.addEventListener('input', (e) => { if (e.target.matches('[data-pc1-seek]')) { S.t = +e.target.value; paint(sheet); } });
    },
  });
})(window.Proto);
