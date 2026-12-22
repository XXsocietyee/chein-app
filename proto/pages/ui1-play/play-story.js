/* ui-1 · play-story (design/ui1-1222, ui1-play/index.html, phones A1 and A2).
   A1 岔路: a centred card over the story (title, Close leading, the server's text, the server's options, 确认选择).
   The mini-program submits the playkit action branch:choose as CHOOSE with the option id; the server decides the next
   stop. A step has title, body and 1–12 options; an option has only id and label (no picture, no lock, no score shown),
   so options are full-width text rows; one option is preselected. One submit at a time; the
   same idempotency key is kept on a retry after an unknown result; a version conflict reads again and lets the player
   choose again. Closing without choosing returns to the story and leaves an entry card there.
   A2 旁白: the chapter's audioUrl only. The bar appears only when there is a URL; it starts only on a tap (never autoplay,
   no background music); speeds 1× / 1.25× / 1.5×; it stops when the chapter closes. No sentence highlighting.
   Sample texts below are the prototype's fixture (theme 一猫三主), not app data. Black, white and grey only. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const IMG = (n) => `assets/gameplay/ch-${n}.jpg`;

  /* fixture shaped like the server's current step (PlayRouteState + the branch kit payload) */
  const FORK = {
    title: () => L('弄堂口的岔路', 'The fork at the lane'),
    body: () => L('猫在弄堂口停了一下。左边有人在树下喂它，右边那扇窗里，还有另一只在等。', 'The cat stops at the mouth of the lane. On the left someone feeds it under a tree; in the window on the right, another one is waiting.'),
    options: [
      { id: 'opt-feeder', text: () => L('跟着喂猫的人', 'Follow the feeder') },
      { id: 'opt-window', text: () => L('去窗边看看', 'Look at the window') },
    ],
  };
  const CH = {
    no: () => L('第二章', 'Chapter 2'),
    title: () => L('树下喂猫的人', 'The cat feeder under the tree'),
    paras: () => [L('每天下午三点，有人提着一只小碗，坐到这棵梧桐树下。', 'Every day at three, someone brings a small bowl and sits under this plane tree.'), L('黑猫先到，后面还跟着两只。它们不急，等碗放稳了才过来。', 'The black cat comes first, two more behind it. They wait until the bowl is set down.'), L('碗换过好几只，坐的位置一直没变。', 'The bowl has changed many times; the seat never has.')],
    cover: IMG('9914611'),
    dur: 160,
  };

  const S = { pick: null, busy: false, key: null, t: 0, on: false, rate: 1, timer: null };
  const newKey = () => 'branch-' + Math.random().toString(36).slice(2, 10);

  const css = `
.ps1{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden}
.ps1 .x{width:44px;height:44px;border-radius:50%;background:#2c2c2e;color:#fff;display:flex;align-items:center;justify-content:center;border:0}
.ps1 .x svg{width:16px;height:16px}
.ps1-bg{position:absolute;inset:0;background:center/cover}
.ps1-shd{position:absolute;inset:0;background:rgba(0,0,0,.6)}
.ps1-fk{position:absolute;left:18px;right:18px;top:150px;background:#161618;border-radius:28px;padding:12px 14px 16px;box-shadow:0 24px 60px rgba(0,0,0,.6)}
.ps1-fk .hd{display:grid;grid-template-columns:44px 1fr 44px;align-items:center;text-align:center}
.ps1-fk .hd b{font-size:18px;font-weight:700}
.ps1-fk p{font-size:16px;line-height:1.55;padding:14px 4px;color:#ececf0}
.ps1-op{display:flex;flex-direction:column;gap:10px}
.ps1-op button{min-height:52px;border:0;border-radius:18px;overflow:hidden;background:#232326;color:#fff;text-align:left;padding:0;position:relative;transition:transform .25s var(--spring,ease),opacity .2s;font:inherit;min-height:44px}
.ps1-op i{display:block;height:128px;background:center/cover}
.ps1-op b{display:block;font-size:16px;font-weight:600;padding:14px 16px;line-height:1.35}
.ps1-op small{display:block;font-size:12.5px;color:#98989d;padding:0 12px 12px;line-height:1.35}
.ps1-op button:after{content:"";position:absolute;inset:0;border-radius:18px;box-shadow:inset 0 0 0 0 #fff;transition:box-shadow .2s}
.ps1-op button.on:after{box-shadow:inset 0 0 0 3px #fff}
.ps1-op.has button:not(.on){opacity:.5}
.ps1-op button[aria-disabled=true]{opacity:.45}
.ps1-op.txt i{display:none}
.ps1-go{margin-top:14px;height:52px;width:100%;border:0;border-radius:26px;background:#fff;color:#000;font-weight:600;font-size:16px;display:flex;align-items:center;justify-content:center;gap:8px;transition:background .2s,color .2s}
.ps1-go[disabled]{background:#2c2c2e;color:#7c7c80}
.ps1-go .spin{width:18px;height:18px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:ps1spin .8s linear infinite}
@keyframes ps1spin{to{transform:rotate(360deg)}}
.ps1-note{font-size:13px;color:#98989d;text-align:center;padding:10px 6px 0}
.ps1-note.err{color:#ff453a}
.ps1-sc{position:absolute;inset:0;overflow-y:auto;padding-bottom:140px}
.ps1-chp{height:270px;background:center/cover;position:relative}
.ps1-chp:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.5),rgba(0,0,0,0) 35%,rgba(0,0,0,0) 50%,#000)}
.ps1-ctx{padding:0 20px;margin-top:-34px;position:relative}
.ps1-ctx small{font-size:13px;color:#a1a1a6;font-weight:600}
.ps1-ctx h4{font-size:28px;font-weight:800;letter-spacing:-.02em;margin:3px 0 14px;line-height:1.15}
.ps1-ctx p{font-size:18.5px;line-height:1.72;color:#ececf0;margin-bottom:14px}
.ps1-entry{margin:6px 20px 0;display:flex;align-items:center;gap:12px;width:calc(100% - 40px);border:0;border-radius:18px;background:#1c1c1e;color:#fff;padding:14px 16px;font:inherit;text-align:left;min-height:44px}
.ps1-entry b{font-size:16px;display:block}.ps1-entry span{font-size:13px;color:#98989d}
.ps1-fadeb{position:absolute;left:0;right:0;bottom:0;height:150px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 62%);pointer-events:none}
.ps1-nar{position:absolute;left:12px;right:12px;bottom:26px;min-height:66px;border-radius:33px;background:#1c1c1e;display:flex;align-items:center;gap:12px;padding:9px 16px 9px 9px;box-shadow:0 10px 30px rgba(0,0,0,.6)}
.ps1-nar .pl{width:48px;height:48px;border-radius:50%;background:#fff;color:#000;border:0;display:flex;align-items:center;justify-content:center;flex:0 0 auto}
.ps1-nar .pl svg{width:20px;height:20px;fill:#000}
.ps1-nar .md{flex:1;min-width:0}
.ps1-nar .md b{font-size:14.5px;font-weight:600;display:flex;justify-content:space-between;gap:8px}
.ps1-nar .md em{font-style:normal;font-weight:500;color:#98989d;font-size:12.5px;font-variant-numeric:tabular-nums}
.ps1-nar input{width:100%;margin:-11px 0 -15px;accent-color:#fff;height:44px} /* 44 pt tap area, same 14 px footprint */
.ps1-nar .sp{font-size:14px;font-weight:600;color:#fff;min-width:44px;min-height:44px;background:none;border:0;text-align:right}
.reduce-motion .ps1 *{transition:none!important;animation:none!important}`;
  if (!document.getElementById('ps1-css')) document.head.insertAdjacentHTML('beforeend', `<style id="ps1-css">${css}</style>`);

  const fmt = (s) => Math.floor(s / 60) + ':' + String(Math.floor(s % 60)).padStart(2, '0');
  const PLAY = '<path d="M7 4.5v15l12.5-7.5z"/>';
  const PAUSE = '<path d="M7 5h3.5v14H7zM13.5 5H17v14h-3.5z"/>';

  function forkCard(state) {
    const busy = state === 'fork-submitting';
    const frozen = state === 'fork-unknown';
    const options = state === 'fork-one' ? FORK.options.slice(0, 1) : FORK.options;
    if (options.length === 1) S.pick = options[0].id;
    const opts = options.map((o) => `<button class="${S.pick === o.id ? 'on' : ''}" data-ps1-pick="${esc(o.id)}" ${frozen ? 'aria-disabled="true"' : ''} aria-pressed="${S.pick === o.id}"><b>${esc(o.text())}</b></button>`).join('');
    const note = state === 'fork-conflict' ? `<div class="ps1-note">${L('故事已更新，请重新选择', 'The story was updated. Choose again.')}</div>`
      : state === 'fork-unknown' ? `<div class="ps1-note err">${L('结果待确认，重试不会重复选择。', 'Not confirmed yet. Trying again won’t choose twice.')}</div>` : '';
    return `<div class="ps1-fk" role="dialog" aria-modal="true" aria-label="${esc(FORK.title())}">
      <div class="hd"><button class="x" data-ps1-close aria-label="${L('稍后选择', 'Not now')}">${I('xmark', 16)}</button><b>${esc(FORK.title())}</b><span></span></div>
      <p>${esc(FORK.body())}</p>
      <div class="ps1-op${S.pick ? ' has' : ''}">${opts}</div>
      ${note}
      <button class="ps1-go" data-ps1-go ${!S.pick || busy ? 'disabled' : ''}>${busy ? `<span class="spin" aria-hidden="true"></span>${L('正在提交', 'Sending')}` : state === 'fork-unknown' ? L('重试', 'Retry') : L('确认选择', 'Confirm choice')}</button></div>`;
  }

  function chapter(state) {
    const audio = state !== 'chapter-no-audio';
    const entry = state === 'fork-closed' ? `<button class="ps1-entry" data-ps1-reopen>${I('route', 22)}<div><b>${L('岔路', 'Fork')} · ${esc(FORK.title())}</b><span>${L('待选择', 'Choose to continue')}</span></div></button>` : '';
    const bar = audio ? `<div class="ps1-nar"><button class="pl" data-ps1-play aria-label="${S.on ? L('暂停旁白', 'Pause narration') : L('播放旁白', 'Play narration')}"><svg viewBox="0 0 24 24">${S.on ? PAUSE : PLAY}</svg></button>
      <div class="md"><b>${L('听这一章', 'Listen to this chapter')}<em data-ps1-tm>${S.t ? fmt(S.t) + ' / ' + fmt(CH.dur) : fmt(CH.dur)}</em></b><input type="range" min="0" max="${CH.dur}" step="1" value="${Math.floor(S.t)}" data-ps1-seek aria-label="${L('播放位置', 'Position')}"></div>
      <button class="sp" data-ps1-rate aria-label="${L('播放速度', 'Speed')} ${S.rate}×">${S.rate}×</button></div>` : '';
    return `<div class="ps1-sc"><div class="ps1-chp" style="background-image:url(${CH.cover})"></div>
      <div class="ps1-ctx"><small>${esc(CH.no())}</small><h4>${esc(CH.title())}</h4>${CH.paras().map((p) => `<p>${esc(p)}</p>`).join('')}</div>${entry}</div>
      ${audio ? '<div class="ps1-fadeb"></div>' : ''}${bar}`;
  }

  const STATES = ['chapter', 'chapter-no-audio', 'fork', 'fork-one', 'fork-submitting', 'fork-unknown', 'fork-conflict', 'fork-closed', 'loading', 'error', 'signed-out'];
  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    chapter: '章节 · 有旁白', 'chapter-no-audio': '章节 · 没有录音', fork: '岔路', 'fork-one': '岔路 · 只有一条',
    'fork-submitting': '岔路 · 提交中', 'fork-unknown': '岔路 · 结果待确认', 'fork-conflict': '岔路 · 版本过期', 'fork-closed': '稍后选择 · 入口卡',
  });

  P.page({
    id: 'play-story', title: L('故事', 'Story'), area: '玩法', route: '/pages/play/index (branch:choose · chapter audio)',
    parent: 'play-session', states: STATES, tabbar: false,
    nav: { title: '', clear: true },
    render: ({ state, ui }) => {
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'error') return ui.error();
      if (state === 'signed-out') return ui.signedOut();
      if (state.indexOf('fork') === 0 && state !== 'fork-closed') {
        // fork-unknown keeps the choice that was sent (and its key), so 重试 resends the same option with the same key
        if ((state === 'fork-submitting' || state === 'fork-unknown') && !S.pick) S.pick = FORK.options[0].id;
        if (state === 'fork-unknown' && !S.key) S.key = newKey();
        return `<div class="ps1"><div class="ps1-bg" style="background-image:url(${IMG('9914612')})"></div><div class="ps1-shd"></div>${forkCard(state)}</div>`;
      }
      return `<div class="ps1">${chapter(state)}</div>`;
    },
    bind: (root, ctx) => {
      const stop = () => { if (S.timer) clearInterval(S.timer); S.timer = null; S.on = false; };
      /* one player at a time; leaving the chapter stops it */
      if (!S.watch) S.watch = setInterval(() => { if (!document.querySelector('.ps1-nar')) { stop(); clearInterval(S.watch); S.watch = null; } }, 500);
      root.addEventListener('click', (e) => {
        const pick = e.target.closest('[data-ps1-pick]');
        if (pick) {
          if (pick.getAttribute('aria-disabled') === 'true' || S.busy) { if (navigator.vibrate) navigator.vibrate(10); return; }
          S.pick = pick.dataset.ps1Pick; P.nav.setState(ctx.state === 'fork-conflict' ? 'fork' : ctx.state); return;
        }
        if (e.target.closest('[data-ps1-close]')) { S.pick = null; P.nav.setState('fork-closed'); return; }
        if (e.target.closest('[data-ps1-reopen]')) { stop(); P.nav.setState('fork'); return; }
        if (e.target.closest('[data-ps1-go]')) {
          if (!S.pick || S.busy) return;
          if (!S.key) S.key = newKey(); /* kept on retry after an unknown result */
          S.busy = true; P.nav.setState('fork-submitting');
          setTimeout(() => { S.busy = false; S.key = null; S.pick = null; S.t = 0; P.nav.setState('chapter'); P.toast(L('已选择', 'Chosen')); }, 900);
          return;
        }
        if (e.target.closest('[data-ps1-play]')) {
          if (S.on) { stop(); } else {
            S.on = true;
            S.timer = setInterval(() => { S.t = Math.min(CH.dur, S.t + 0.25 * S.rate); if (S.t >= CH.dur) stop(); paint(); }, 250);
          }
          P.nav.setState(ctx.state); return;
        }
        if (e.target.closest('[data-ps1-rate]')) { S.rate = S.rate === 1 ? 1.25 : S.rate === 1.25 ? 1.5 : 1; P.nav.setState(ctx.state); }
      });
      root.addEventListener('input', (e) => { if (e.target.matches('[data-ps1-seek]')) { S.t = +e.target.value; paint(); } });
      function paint() {
        const q = (s) => document.querySelector('.ps1 ' + s); const tm = q('[data-ps1-tm]'); const sk = q('[data-ps1-seek]');
        if (tm) tm.textContent = S.t ? fmt(S.t) + ' / ' + fmt(CH.dur) : fmt(CH.dur);
        if (sk && document.activeElement !== sk) sk.value = Math.floor(S.t);
        const pl = q('[data-ps1-play] svg'); if (pl) pl.innerHTML = S.on ? PAUSE : PLAY;
      }
    },
  });
})(window.Proto);
