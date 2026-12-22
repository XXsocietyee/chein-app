/* u3b · invite-resume — continue an invitation after installing (handoff/u3b/invite-resume.md, drawing invite-resume.html).
   New id. Shown once: the first sign-in after installing, after the last welcome step (onb-stamp), before home. Never for someone
   who came in through a link that already opened the app. An empty dashed card turns over into the invitation that was pasted.
   Native: the system PasteButton, so iOS asks nothing and nothing is read before the tap. The prototype stands in a sample link.
   Accepts our own links only: team /j/<code>, invitation /e/<token>, theme /t/<id>, also inside a longer text and as a bare team code.
   States: empty, reading, found-team, found-event, found-theme, not-ours, expired, full, already-joined, error.
   Motion: one card turn (0.8 s); Reduce Motion: a fade. Haptics: success on found, error on not ours. */
(function (P) {
  'use strict';
  const ID = 'invite-resume';
  const esc = P.esc;
  const S = `.screen[data-page="${ID}"]`;
  const en = () => P.lang && P.lang() === 'en';
  const L = (zh, e) => (en() ? e : zh);
  const phone = () => document.getElementById('phone');
  const reduce = () => (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches) || !!(phone() && phone().classList.contains('reduce-motion'));
  const feel = (k) => { try { if (P.haptic) P.haptic(k); } catch (_) { /* no haptics on web */ } };

  /* Sample invitations (prototype only). The sender, theme and time are what the server's invitation answer carries. */
  const KINDS = {
    team: { img: 'assets/gameplay/cover-9914401.jpg', who: ['阿柚叫你一起走', 'Ayou wants you on the team'], what: ['老建筑年份线索 · 周六 14:00', 'Old Building Years · Sat 14:00'],
      sub: ['周末小队 · 3 人已加入', 'Weekend crew · 3 joined'], go: ['加入小队', 'Join team'], push: 'team-detail', params: { id: 'tm1' } },
    event: { img: 'assets/fe-night.jpg', who: ['阿柚叫你一起去', 'Ayou invited you'], what: ['外滩夜走 · 周六 19:30', 'Bund Night Walk · Sat 19:30'],
      sub: ['俱乐部活动 · 12 人已报名', 'Club event · 12 signed up'], go: ['去看活动', 'See event'], push: 'club-event', params: { eventId: '7301', clubId: '9001' } },
    theme: { img: 'assets/midlife-day.jpg', who: ['阿柚发给你一个主题', 'Ayou sent you a theme'], what: ['老城厢半日 · 约 2 小时', 'Old Town Half-Day · about 2 h'],
      sub: ['主题 · 6 个点位', 'Theme · 6 stops'], go: ['打开主题', 'Open theme'], push: 'topic-detail', params: { id: 't1' } },
  };
  const FOUND = { 'found-team': 'team', 'found-event': 'event', 'found-theme': 'theme', full: 'team', 'already-joined': 'team', expired: 'team' };
  /* What the system paste hands over in each review state (the native app reads it only after the tap). */
  // The host is the prototype's sample share host (zz-bets-clubs/event.js); native reads it from the link configuration.
  const HOST = (P.data.linkHosts && P.data.linkHosts[0]) || 'chein.app';
  const PASTED = `阿柚邀请你加入「周末小队」https://${HOST}/j/7K3QMP 点开就能一起玩`;

  const st = P.data.inviteResume = P.data.inviteResume || { shown: false };

  const pasteBtn = (label) => `<button class="u3-pb" data-u3-paste aria-label="${esc(L('粘贴邀请链接', 'Paste invitation link'))}">
      <svg class="i" viewBox="0 0 24 24" style="width:18px;height:18px" aria-hidden="true"><rect x="8" y="8" width="11" height="12" rx="2.5"/><path d="M5 16V6.5A2.5 2.5 0 0 1 7.5 4H15"/></svg>${esc(label || L('粘贴', 'Paste'))}</button>`;
  const clipIcon = '<svg class="i" viewBox="0 0 24 24" style="width:38px;height:38px" aria-hidden="true"><rect x="6" y="5" width="12" height="15" rx="2.5"/><path d="M9.5 5V3.5h5V5M9.5 11h5M9.5 15h3"/></svg>';

  function front(state) {
    if (state === 'reading') {
      return `<div class="fc a" aria-busy="true">${clipIcon}<span class="u3-spin" role="progressbar" aria-label="${esc(L('正在读取', 'Reading'))}"></span></div>`;
    }
    if (state === 'error') {
      return `<div class="fc a"><p class="u3-kept" aria-label="${esc(L('贴进来的文字', 'Pasted text'))}">${esc(PASTED)}</p>
        <button class="u3-pb" data-u3-retry>${esc(L('重试', 'Retry'))}</button></div>`;
    }
    return `<div class="fc a">${clipIcon}${pasteBtn()}</div>`;
  }
  function back(k) {
    const d = KINDS[k];
    return `<div class="fc b" style="background-image:url(${d.img})" role="img" aria-label="${esc(L(d.who[0], d.who[1]) + '，' + L(d.what[0], d.what[1]))}">
      <div>${esc(L(d.who[0], d.who[1]))}<small>${esc(L(d.what[0], d.what[1]))}</small></div></div>`;
  }
  const head = (t, s) => `<div class="u3-head"><h1>${esc(t)}</h1><p>${esc(s)}</p></div>`;

  function view(state) {
    const k = FOUND[state] || 'team';
    const d = KINDS[k];
    const turned = !!FOUND[state];
    const card = (extra) => `<div class="u3-card3${turned ? ' f' : ''}${extra || ''}" data-u3-card>${turned ? '<span class="u3-tap" data-u3-again></span>' : ''}<div class="in">${front(state)}${back(k)}</div></div>`;
    const later = `<button class="u3-later" data-u3-later>${esc(L('以后再说', 'Not now'))}</button>`;
    const none = `<button class="wbtn u3-none" data-u3-none>${esc(L('没有邀请', 'No invitation'))}</button>`;
    switch (state) {
      case 'found-team': case 'found-event': case 'found-theme':
        return { head: head(L('找到了', 'Found it'), L(d.sub[0], d.sub[1])), card: card(),
          foot: `<button class="wbtn" data-busy data-busy-then='${JSON.stringify({ push: d.push, params: d.params })}' data-u3-go>${esc(L(d.go[0], d.go[1]))}</button>${later}` };
      case 'already-joined':
        return { head: head(L('你已经在小队里了', 'You’re already on this team'), L(d.sub[0], d.sub[1])), card: card(),
          foot: `<button class="wbtn" data-push="team-detail" data-params='{"id":"tm1"}' data-u3-go>${esc(L('进入小队', 'Open team'))}</button>${later}` };
      case 'full':
        return { head: head(L('小队满了', 'This team is full'), L('请阿柚再开一队', 'Ask Ayou to start another')), card: card(), foot: none };
      case 'expired':
        return { head: head(L('这个邀请过期了', 'This invitation has expired'), L('请阿柚再发一个', 'Ask Ayou to send a new one')), card: card(), foot: none };
      case 'not-ours':
        return { head: head(L('这不是城瘾的邀请', 'That isn’t a Chein invitation'), L('再贴一次试试', 'Try pasting again')), card: card(' u3-shake'), foot: none };
      case 'error':
        return { head: head(L('没连上网络', 'Couldn’t connect'), L('贴的内容还在，重试一下', 'Your paste is kept. Try again.')), card: card(), foot: none };
      case 'reading':
        return { head: head(L('有人邀请你吗', 'Did someone invite you?'), L('把收到的链接贴在这里', 'Paste the link you got here')), card: card(), foot: none };
      default:
        return { head: head(L('有人邀请你吗', 'Did someone invite you?'), L('把收到的链接贴在这里', 'Paste the link you got here')), card: card(), foot: none };
    }
  }

  const css = `<style>
${S}{background:#000!important;color:#fff}
${S} > .amb{display:none}
${S} .u3-ir{min-height:100%;padding-top:96px;box-sizing:border-box;display:flex;flex-direction:column}
${S} .u3-head{text-align:center;padding:0 24px}
${S} .u3-head h1{margin:0;font-size:28px;font-weight:700;letter-spacing:-.01em;line-height:1.2}
${S} .u3-head p{margin:6px 0 0;color:#8e8e93;font-size:15.5px;line-height:1.35}
${S} .u3-card3{position:relative;perspective:1100px;width:77.5%;max-width:312px;aspect-ratio:248/330;margin:30px auto 0}
${S} .u3-card3 .in{position:relative;width:100%;height:100%;transform-style:preserve-3d;transition:transform .8s cubic-bezier(.3,.9,.25,1)}
${S} .u3-card3.f .in{transform:rotateY(180deg)}
${S} .u3-card3 .fc{position:absolute;inset:0;border-radius:40px;backface-visibility:hidden;-webkit-backface-visibility:hidden;overflow:hidden}
${S} .u3-card3 .a{border:2px dashed #48484a;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:24px;color:#8e8e93;font-size:15px;box-sizing:border-box;padding:0 22px}
${S} .u3-card3 .b{transform:rotateY(180deg);background-size:cover;background-position:center;background-color:#1c1c1e}
${S} .u3-card3 .b:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.1) 30%,rgba(0,0,0,.86))}
${S} .u3-card3 .b div{position:absolute;left:22px;right:22px;bottom:22px;z-index:2;font-size:27px;font-weight:700;line-height:1.2}
${S} .u3-card3 .b small{display:block;font-size:17px;font-weight:400;color:#d1d1d6;margin-top:4px}
${S} .u3-tap{position:absolute;inset:0;z-index:3;cursor:pointer}
${S} .u3-pb{height:44px;min-width:44px;border:0;border-radius:22px;background:#fff;color:#000;padding:0 20px;font-family:inherit;font-size:16px;font-weight:600;line-height:1;display:flex;align-items:center;gap:8px;cursor:pointer}
${S} .u3-pb svg.i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round}
${S} .u3-card3 .a > svg.i{stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round}
${S} .u3-kept{margin:0;color:#8e8e93;font-size:15px;line-height:1.45;text-align:center;display:-webkit-box;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden;word-break:break-all}
${S} .u3-spin{width:28px;height:28px;border-radius:50%;border:2.5px solid #48484a;border-top-color:#fff;animation:u3-spin 0.9s linear infinite}
@keyframes u3-spin{to{transform:rotate(360deg)}}
${S} .u3-shake .in{animation:u3-shake .42s cubic-bezier(.36,.07,.19,.97) 1}
@keyframes u3-shake{0%,100%{translate:0}20%{translate:-7px}40%{translate:6px}60%{translate:-4px}80%{translate:2px}}
${S} .u3-foot{position:sticky;bottom:0;margin-top:auto;padding:40px 16px 34px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 32%);display:flex;flex-direction:column;gap:10px;z-index:8}
${S} .u3-foot .wbtn{height:52px;border:0;border-radius:26px;background:#fff;color:#000;font-family:inherit;font-size:16px;font-weight:600;line-height:1;display:flex;align-items:center;justify-content:center;gap:6px;cursor:pointer;width:100%}
${S} .u3-foot .wbtn.u3-none{background:#2c2c2e;color:#fff}
${S} .u3-later{border:0;background:none;color:#c7c7cc;font-size:16px;font-family:inherit;min-height:44px;line-height:30px;cursor:pointer}
${S} .u3-ir.u3-fade .u3-card3 .in{transition:none}
${S} .u3-ir.u3-fade .u3-card3 .fc{transition:opacity .35s ease}
${S} .u3-ir.u3-fade .u3-card3 .b{transform:none;opacity:0;pointer-events:none}
${S} .u3-ir.u3-fade .u3-card3.f .in{transform:none}
${S} .u3-ir.u3-fade .u3-card3.f .a{opacity:0;pointer-events:none}
${S} .u3-ir.u3-fade .u3-card3.f .b{opacity:1;pointer-events:auto}
${S} .u3-ir.u3-fade .u3-shake .in{animation:none}
@media (prefers-reduced-motion:reduce){${S} .u3-spin{animation-duration:2s}}
</style>`;

  P.page({
    id: ID, title: '邀请', area: '新手引导', route: null, nav: false, large: false, dockHide: true,
    states: ['empty', 'reading', 'found-team', 'found-event', 'found-theme', 'not-ours', 'expired', 'full', 'already-joined', 'error'],
    render: ({ state }) => {
      const v = view(state);
      return `${css}<div class="u3-ir${reduce() ? ' u3-fade' : ''}" data-u3-root>${v.head}${v.card}<div class="u3-foot">${v.foot}</div></div>`;
    },
    bind: (root, ctx) => {
      st.shown = true;
      const box = root.querySelector('[data-u3-root]');
      const card = root.querySelector('[data-u3-card]');
      // Arriving on a found state from a paste: start face up, then turn (the review panel opens it already turned).
      if (st.turnNext && card && card.classList.contains('f')) {
        st.turnNext = false;
        card.classList.remove('f');
        requestAnimationFrame(() => requestAnimationFrame(() => card.classList.add('f')));
        feel('success');
      }
      if (st.shakeNext && ctx.state === 'not-ours') { st.shakeNext = false; feel('error'); }
      const read = (text) => {
        st.pasted = text;
        P.nav.setState('reading');
        setTimeout(() => {
          if (!root.isConnected && !document.querySelector(`#stack > .screen[data-page="${ID}"]`)) return;
          const r = P.inviteResumeRead(text);
          if (r === 'not-ours') st.shakeNext = true; else st.turnNext = true;
          P.nav.setState(r === 'not-ours' ? 'not-ours' : 'found-' + r);
        }, 650);
      };
      root.addEventListener('click', (e) => {
        const t = e.target;
        if (t.closest('[data-u3-paste]')) { read(ctx.state === 'not-ours' ? PASTED : (st.nextPaste || PASTED)); st.nextPaste = null; return; }
        if (t.closest('[data-u3-retry]')) { read(st.pasted || PASTED); return; }
        if (t.closest('[data-u3-again]')) {
          // turn the card back over to paste another link
          if (card) card.classList.remove('f');
          setTimeout(() => P.nav.setState('empty'), reduce() ? 200 : 520);
          return;
        }
        if (t.closest('[data-u3-none]')) { st.done = true; P.nav.switchTab('home'); return; }
        if (t.closest('[data-u3-later]')) {
          st.done = true; st.keptInNotifications = true;
          P.nav.switchTab('home');
          setTimeout(() => P.toast(L('邀请在 消息 › 通知 里', 'Saved in Messages › Notifications')), 320);
          return;
        }
        if (t.closest('[data-u3-go]')) { st.done = true; }
      });
      if (box) box.classList.toggle('u3-fade', reduce());
    },
  });
  P.parents[ID] = 'onb-stamp';
  P.entryLabels[ID] = ['首次登录 · 引导之后', 'First sign-in · after the welcome'];

  /* The link reader (prototype mirror of U3InviteResumeLink in native). Hosts come from the link configuration, never written in. */
  const HOSTS = (P.data.linkHosts && P.data.linkHosts.length ? P.data.linkHosts : [HOST]).map((h) => String(h).toLowerCase());
  const SIX = /^[23456789ABCDEFGHJKMNPQRSTUVWXYZ]{6}$/;
  P.inviteResumeRead = function (text) {
    const s = String(text || '').trim();
    const urls = s.match(/https?:\/\/[^\s<>"'，。、]+/gi) || [];
    for (const raw of urls) {
      let u; try { u = new URL(raw); } catch (_) { continue; }
      if (u.protocol !== 'https:' || !HOSTS.includes(u.hostname.toLowerCase())) continue;
      const seg = u.pathname.split('/').filter(Boolean);
      if (seg.length !== 2) continue;
      if (seg[0] === 'j' && SIX.test(seg[1].toUpperCase())) return 'team';
      if (seg[0] === 'e' && /^[A-Za-z0-9_-]{1,64}$/.test(seg[1])) return 'event';
      if (seg[0] === 't' && /^\d{1,18}$/.test(seg[1])) return 'theme';
    }
    if (!urls.length && SIX.test(s.replace(/\s/g, '').toUpperCase())) return 'team';
    return 'not-ours';
  };

  P.stateNames = P.stateNames || {};
  const NAMES = { reading: '正在读取', 'found-team': '找到 · 小队', 'found-event': '找到 · 活动', 'found-theme': '找到 · 主题', 'not-ours': '不是城瘾的链接',
    full: '小队满了', 'already-joined': '已在小队里' };
  Object.keys(NAMES).forEach((k) => { if (!P.stateNames[k]) P.stateNames[k] = NAMES[k]; });
})(window.Proto);
