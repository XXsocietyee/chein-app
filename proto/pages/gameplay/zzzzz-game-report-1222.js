/* G6 · 报告游戏问题 / Report a game problem (docs/games/GAME-HOST-1222.md on ui/games-host-base-1222).
   App-only sheet over 关于 (the TestFlight games) or the game's recover-web screen (params.game set: the game is known).
   One sheet: which game, what went wrong, an optional note (required for 其他), a contact the server requires, one
   button. Sends POST /api/support/ticket (type, contact, orderId, content); the answer's ticketNo is shown.
   States: normal (choosing), note-required, sending, failed, sent. Black, white and grey; red only for the error. */
(function (P) {
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const GAMES = [['monopoly', '城市大富翁', 'City Monopoly'], ['mist', '城市迷雾', 'City Mist'], ['orienteering', '城市定向', 'City Orienteering']];
  const REASONS = [['wont-open', '打不开', "Won't open"], ['stuck', '卡住了', 'Got stuck'], ['looks-wrong', '画面不对', 'Looks wrong'],
    ['sound-wrong', '声音不对', 'Sound is wrong'], ['other', '其他', 'Something else']];
  const S = { game: '', reason: '', note: '', contact: '' };
  const SAMPLE_TICKET = 'CK20261222-000123';

  if (!document.getElementById('gr-style')) {
    const st = document.createElement('style'); st.id = 'gr-style';
    st.textContent = `
.gr .gr-k{font:600 var(--fs-13) var(--sys);color:var(--ink2);margin:18px 20px 8px}
.gr .gr-game{font:var(--fs-15) var(--sys);color:var(--ink2);margin:0 20px 4px}
.gr .gr-row{box-sizing:border-box;display:flex;align-items:center;gap:12px;min-height:48px;padding:0 16px;cursor:pointer;position:relative;background:none;border:0;width:100%;color:var(--ink);font:var(--fs-17) var(--sys);text-align:left}
.gr .gr-row+.gr-row::before{content:"";position:absolute;left:52px;right:0;top:0;height:.5px;background:var(--sep,rgba(255,255,255,.12))}
.gr .gr-dot{width:22px;height:22px;border-radius:50%;box-shadow:inset 0 0 0 1.5px var(--ink3);flex:none;display:grid;place-items:center}
.gr .gr-row[aria-checked="true"] .gr-dot{background:var(--ink);box-shadow:none}
.gr .gr-row[aria-checked="true"] .gr-dot::after{content:"";width:8px;height:8px;border-radius:50%;background:var(--bg)}
.gr .gr-row[disabled]{pointer-events:none}
.gr .field{margin:16px 16px 0!important}
.gr .field label{margin:0 4px 6px}
.gr .field .hint.need{color:var(--ink)}
.gr .cta{flex-direction:column;gap:8px}
.gr .gr-err{display:flex;gap:6px;align-items:center;justify-content:center;color:#FF6961;font:600 var(--fs-13) var(--sys)}
.gr .gr-ok{width:52px;height:52px;border-radius:50%;background:var(--ink);color:var(--bg);display:grid;place-items:center;margin-bottom:6px}
.gr .gr-done{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:72px 24px 24px}
.gr .gr-done b{font:700 var(--fs-22,22px) var(--sysd,var(--sys))}
.gr .gr-done span{font:var(--fs-15) var(--sys);color:var(--ink2);font-variant-numeric:tabular-nums;user-select:text}
.gr .gr-spin{width:18px;height:18px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:gr-spin .8s linear infinite;display:inline-block;vertical-align:-3px;margin-right:8px}
@keyframes gr-spin{to{transform:rotate(360deg)}}
@media (prefers-reduced-motion: reduce){.gr .gr-spin{animation:none}}`;
    document.head.appendChild(st);
  }

  /* The demo values each state shows, so every state can be opened straight from the review panel. */
  function seed(state, params) {
    S.game = params.game || (state === 'normal' ? '' : 'mist');
    if (state === 'normal') { S.reason = ''; S.note = ''; S.contact = ''; return; }
    if (state === 'note-required') { S.reason = 'other'; S.note = ''; S.contact = '13800000000'; return; }
    S.reason = 'stuck'; S.note = L('第二章地图一直在转圈，退出再进也一样', 'The chapter 2 map keeps spinning, even after reopening'); S.contact = '13800000000';
  }

  const missing = () => !S.game ? 'game' : !S.reason ? 'reason' : (S.reason === 'other' && !S.note.trim()) ? 'note'
    : S.note.trim().length > 500 ? 'note-long' : !S.contact.trim() ? 'contact' : S.contact.trim().length > 120 ? 'contact-long' : '';

  function rows(list, key, busy) {
    return `<div class="group" role="radiogroup">${list.map(([id, zh, en]) => `<button class="gr-row" role="radio" aria-checked="${S[key] === id}" data-gr-pick="${key}" data-v="${id}"${busy ? ' disabled' : ''}><span class="gr-dot" aria-hidden="true"></span><span>${esc(L(zh, en))}</span></button>`).join('')}</div>`;
  }

  const noteLabel = () => (S.reason === 'other' ? L('说明（必填）', 'Note (required)') : L('说明（选填）', 'Note (optional)'));
  function noteHint() {
    if (S.note.trim().length > 500) return [L('最多 500 字', 'Up to 500 characters'), 'need'];
    if (S.reason === 'other') return [L('选了「其他」时必填，最多 500 字', 'Required for Something else, up to 500 characters'), 'need'];
    return [L('选填，最多 500 字', 'Optional, up to 500 characters'), ''];
  }

  function form(state, params) {
    const busy = state === 'sending';
    const fixed = params.game && GAMES.find((g) => g[0] === params.game);
    const [hint, need] = noteHint();
    const ok = !missing();
    const label = busy ? `<span class="gr-spin" aria-hidden="true"></span>${L('发送中…', 'Sending…')}` : state === 'failed' ? L('再试一次', 'Try again') : L('发送', 'Send');
    return `<div class="gr">
      ${fixed ? `<div class="gr-game">${esc(L(fixed[1], fixed[2]))}</div>` : `<div class="gr-k">${L('哪个游戏', 'Which game')}</div>${rows(GAMES, 'game', busy)}`}
      <div class="gr-k">${L('出了什么问题', 'What went wrong')}</div>${rows(REASONS, 'reason', busy)}
      <div class="field"><label for="gr-note" id="gr-note-l">${esc(noteLabel())}</label><textarea id="gr-note" maxlength="600" placeholder="${esc(S.reason === 'other' ? L('说说发生了什么', 'Tell us what happened') : L('说说发生了什么（选填）', 'Tell us what happened (optional)'))}"${busy ? ' disabled' : ''}>${esc(S.note)}</textarea><div class="hint ${need}" id="gr-note-h"><span>${esc(hint)}</span></div></div>
      <div class="field"><input id="gr-contact" maxlength="140" placeholder="${esc(L('手机号、邮箱或微信号', 'Phone, email or WeChat ID'))}" value="${esc(S.contact)}"${busy ? ' disabled' : ''}><div class="hint"><span>${esc(L('必填：服务器收报告时需要一个联系方式，只用来回复这次问题', "Required: the server needs a way to reach you. It's only used to reply about this problem"))}</span></div></div>
      <div style="height:${state === 'failed' ? 124 : 96}px"></div>
      <div class="cta">${state === 'failed' ? `<div class="gr-err" role="alert">${P.icon ? P.icon('warn', 16) : ''}<span>${esc(L('没发出去，内容还在，可以再试一次', 'Not sent. Your text is still here; try again'))}</span></div>` : ''}<button class="btn ${ok && !busy ? 'primary' : 'secondary'}" id="gr-send" data-gr-send ${ok && !busy ? '' : 'disabled'} aria-busy="${busy}">${label}</button></div>
    </div>`;
  }

  function sent() {
    return `<div class="gr"><div class="gr-done"><span class="gr-ok" aria-hidden="true">${P.icon ? P.icon('check', 26) : ''}</span><b>${L('已发送', 'Sent')}</b><span>${L('编号 ', 'Number ')}${SAMPLE_TICKET}</span></div>
      <div style="height:96px"></div><div class="cta"><button class="btn primary" data-close>${L('完成', 'Done')}</button></div></div>`;
  }

  P.page({
    id: 'game-report', title: '报告游戏问题', area: '游戏', route: null, parent: 'about', present: 'sheet',
    // every state keeps the same tall sheet (the form has a text field, owner 12-12: forms open full height)
    sheetOpts: { tall: true },
    states: ['normal', 'note-required', 'sending', 'failed', 'sent'],
    nav: () => ({ title: L('报告游戏问题', 'Report a game problem') }),
    render: ({ state, params }) => {
      seed(state, params || {});
      return state === 'sent' ? sent() : form(state, params || {});
    },
  });

  /* Behaviour (delegated, so it works inside the sheet): pick, type, send once, then sent or failed. */
  function host(el) { return el.closest('.sheet') || el.closest('.screen') || document; }
  function repaint(root, state, params) {
    const gr = root.querySelector('.gr'); if (!gr) return;
    const keep = { note: S.note, contact: S.contact, game: S.game, reason: S.reason };
    const tmp = document.createElement('div'); tmp.innerHTML = state === 'sent' ? sent() : form(state, params);
    Object.assign(S, keep);
    gr.replaceWith(tmp.firstElementChild);
  }
  function refreshButton(root) {
    const b = root.querySelector('#gr-send'); if (!b || b.getAttribute('aria-busy') === 'true') return;
    const ok = !missing(); b.disabled = !ok; b.classList.toggle('primary', ok); b.classList.toggle('secondary', !ok);
    const h = root.querySelector('#gr-note-h'); if (h) { const [t, need] = noteHint(); h.className = 'hint ' + need; h.firstElementChild.textContent = t; }
    const nl = root.querySelector('#gr-note-l'); if (nl) nl.textContent = noteLabel();
    const n = root.querySelector('#gr-note'); if (n) n.placeholder = S.reason === 'other' ? L('说说发生了什么', 'Tell us what happened') : L('说说发生了什么（选填）', 'Tell us what happened (optional)');
  }
  const params = (root) => ({ game: (root.querySelector('.gr-game') && S.game) || '' });
  document.addEventListener('click', (e) => {
    const pick = e.target.closest('[data-gr-pick]');
    if (pick) {
      const root = host(pick); S[pick.dataset.grPick] = pick.dataset.v;
      pick.parentElement.querySelectorAll('.gr-row').forEach((r) => r.setAttribute('aria-checked', String(r === pick)));
      if (P.haptic) P.haptic('selection');
      refreshButton(root); return;
    }
    const send = e.target.closest('[data-gr-send]');
    if (send && !send.disabled && send.getAttribute('aria-busy') !== 'true') {
      const root = host(send); const p = params(root);
      repaint(root, 'sending', p);
      // demo: a note containing "失败" or "fail" shows the failed state; anything else is sent
      const fails = /失败|fail/i.test(S.note);
      setTimeout(() => { if (!root.isConnected) return; repaint(root, fails ? 'failed' : 'sent', p); if (P.haptic) P.haptic(fails ? 'error' : 'success'); }, 1100);
    }
  });
  document.addEventListener('input', (e) => {
    if (e.target.id === 'gr-note') { S.note = e.target.value; refreshButton(host(e.target)); }
    if (e.target.id === 'gr-contact') { S.contact = e.target.value; refreshButton(host(e.target)); }
  });
})(window.Proto);
