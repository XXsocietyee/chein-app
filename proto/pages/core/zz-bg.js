/* Backgrounds that follow content (owner 12-12)
   · 我的 and 帖文: the player's own background (pick a preset or upload) — same blurred ambient look.
   · 俱乐部: the blurred background is the top club of the tab you're on (推荐 / 我加入的 / 附近) and changes with the tab.
   · 频道: the blurred glass background is the selected club's image and changes when you switch club in the rail. */
(function (P) {
  const PRESETS = ['assets/member/profile-hero.jpg', 'assets/fe-night.jpg', 'assets/home-bg.jpg', 'assets/gameplay/ch-9914611.jpg', 'assets/gameplay/cover-9913601.jpg', 'assets/gameplay/cover-9914301.jpg'];
  P.setAmb = (root, url) => {
    if (!root) return; let amb = root.querySelector(':scope > .amb'); if (!amb) { amb = document.createElement('div'); amb.className = 'amb'; amb.setAttribute('aria-hidden', 'true'); root.prepend(amb); }
    let i = amb.querySelector(':scope > i'); if (!i) { i = document.createElement('i'); amb.appendChild(i); }
    if (!url) { i.className = ''; i.innerHTML = ''; return; }
    i.className = 'img'; let b = i.querySelector('b'); if (!b) { b = document.createElement('b'); i.appendChild(b); }
    if (b.dataset.u === url) return; b.dataset.u = url;
    const nb = b.cloneNode(); nb.style.backgroundImage = `url(${url})`; nb.style.opacity = '0'; nb.style.transition = 'opacity .45s'; i.insertBefore(nb, b.nextSibling);
    requestAnimationFrame(() => { nb.style.opacity = ''; setTimeout(() => b.remove(), 480); });
  };
  const own = () => P.data.userBg || '';
  P.sheets = P.sheets || {};
  P.sheets.userBg = ({ esc }) => `<h4>主页背景</h4><div class="pad"><p class="small muted" style="margin:0 0 12px">我的主页和帖文都会用这张图，保持模糊效果</p>
    <div class="ubg-grid"><button class="ubg-up" data-ubg="upload">${P.icon('camera', 22)}<span>上传图片</span></button>${PRESETS.map((u) => `<button class="ubg-it${own() === u ? ' on' : ''}" data-ubg="${u}" style="background-image:url(${u})" aria-label="选这张背景"></button>`).join('')}</div>
    <button class="rv-btn" style="margin-top:16px" data-ubg="">恢复默认</button></div>`;
  const css = document.createElement('style'); css.textContent = `.ubg-grid{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}.ubg-grid button{aspect-ratio:3/4;border-radius:18px;border:0;cursor:pointer;background:center/cover rgba(255,255,255,.08);color:#fff}.ubg-up{display:flex!important;flex-direction:column;align-items:center;justify-content:center;gap:6px;font:600 13px var(--sys)}.ubg-it.on{box-shadow:0 0 0 3px #fff}`;
  document.head.appendChild(css);
  const apply = () => { ['me', 'post-feed'].forEach((id) => document.querySelectorAll(`#stack > .screen[data-page="${id}"]`).forEach((r) => { const u = own() || 'assets/member/profile-hero.jpg'; P.setAmb(r, u); })); };
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-ubg]'); if (!b) return;
    const v = b.dataset.ubg;
    if (v === 'upload') { P.data.userBg = 'assets/gameplay/ch-9914612.jpg'; P.toast('已从相册选择 · 背景已更新'); }
    else { P.data.userBg = v; P.toast(v ? '背景已更新' : '已恢复默认背景'); }
    P.closeOverlays(); apply();
  });
  const start0 = P.start;
  P.start = function () {
    const r = start0.apply(this, arguments);
    const me = P.pages.me, pf = P.pages['post-feed'];
    if (me) { me.bg = () => own() || 'assets/member/profile-hero.jpg'; }
    if (pf) { pf.bg = () => own() || 'assets/member/profile-hero.jpg'; }
    return r;
  };
  // owner 12-12: no background button in the top bar — tapping your profile photo on 主页 offers it
  document.addEventListener('click', (e) => {
    const av = e.target.closest('.screen[data-page="me"] [data-push="profile-edit"]'); if (!av || !av.querySelector('img')) return;
    e.stopPropagation(); e.preventDefault();
    P.openActionSheet({ title: '主页', items: [{ t: '编辑资料', push: 'profile-edit' }, { t: '更换主页背景', sheet: 'userBg' }] });
  }, true);
  // per-screen hooks: clubs follows the visible tab's top club; channel follows the selected server
  const firstImg = (el) => { if (!el) return ''; const n = [...el.querySelectorAll('[style*="background-image"], img')].find((x) => x.offsetParent !== null || x.closest('[data-pane-for]:not([hidden])')); if (!n) return ''; if (n.tagName === 'IMG') return n.getAttribute('src'); const m = (n.getAttribute('style') || '').match(/url\(['"]?([^'")]+)/); return m ? m[1] : ''; };
  const hookClubs = (root) => {
    const upd = () => { const pane = root.querySelector('[data-pane-for]:not([hidden])') || root; const u = firstImg(pane); if (u) P.setAmb(root, u); };
    root.querySelectorAll('[data-seg] button').forEach((b) => b.addEventListener('click', () => setTimeout(upd, 30)));
    setTimeout(upd, 60);
  };
  const hookChannel = (root) => {
    const upd = () => { const bn = root.querySelector('.dc-banner'); const m = bn && (bn.getAttribute('style') || '').match(/url\(['"]?([^'")]+)/); if (m) P.setAmb(root, m[1]); };
    new MutationObserver(() => upd()).observe(root, { childList: true, subtree: true }); setTimeout(upd, 60);
  };
  new MutationObserver((ms) => ms.forEach((m) => m.addedNodes.forEach((n) => {
    if (n.nodeType !== 1 || !n.classList.contains('screen')) return;
    const id = n.dataset.page;
    if (id === 'clubs') hookClubs(n); else if (id === 'channel') hookChannel(n); else if (id === 'me' || id === 'post-feed') setTimeout(apply, 30);
  }))).observe(document.getElementById('stack'), { childList: true });
})(window.Proto);
