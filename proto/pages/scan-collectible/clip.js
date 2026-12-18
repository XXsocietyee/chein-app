/* Reveal clip export after collecting (full-screen, type E).
   9:16 clip = Karen X. Cheng #3Dpunch edit: ① live push-in on the shop front → ② freeze, the scanned object punches
   out and orbits → ③ the stamp lands → ④ end card with the city and shop name. 3:4 card = CapWords sticker on a card.
   Share goes through the iOS share sheet (sc-share, targets by region). No reward for sharing anywhere. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const at = P.ui.attrs;
  const SC = P.SC;
  const { sticker, item } = SC;
  const SHOTS = [['推近店门', 2], ['定格，它冲出来', 2.5], ['盖章', 2], ['城市和店名', 1.5]];

  if (!document.getElementById('scv-css')) {
    const st = document.createElement('style'); st.id = 'scv-css';
    st.textContent = `
.scv{min-height:100%;background:#000;padding:calc(env(safe-area-inset-top,0px) + 54px) 0 170px;color:#fff}
.scv-hd{display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:0 16px}
.scv-hd b{text-align:center;font:600 17px var(--sysd,inherit)}
.scv-seg{display:flex;margin:12px auto 0;width:max-content;padding:3px;border-radius:18px;background:#1C1C1E}
.scv-seg button{border:0;background:none;color:#fff;font:600 14px var(--sys,inherit);height:32px;padding:0 16px;border-radius:15px}
.scv-seg button.on{background:#3A3A3C}
.scv-frame{position:relative;margin:16px auto 0;width:222px;height:395px;border-radius:22px;overflow:hidden;background:#111;box-shadow:0 18px 50px rgba(0,0,0,.6)}
.scv-frame.c34{width:282px;height:376px;background:#F4EFE6;color:#1a1714}
.scv-l{position:absolute;inset:0;opacity:0;animation:8s linear infinite both}
.scv-frame.paused .scv-l,.scv-frame.paused .scv-l *{animation-play-state:paused!important}
.scv-s1{background:url(assets/midlife-day.jpg) center/cover;animation-name:scv1}
.scv-s1 i{position:absolute;inset:0;background:inherit;animation:scvzoom 8s linear infinite}
.scv-s2{background:url(assets/midlife-day.jpg) center/cover;filter:saturate(.35) brightness(.55);animation-name:scv2}
.scv-s2o{display:grid;place-items:center;animation-name:scv2}
.scv-s2o .o{animation:scvpunch 8s cubic-bezier(.2,.9,.3,1) infinite}
.scv-flash{background:#fff;animation-name:scvflash}
.scv-s3{display:block;animation-name:scv3}
.scv-s3 .seal{position:absolute;right:20px;top:60px;width:74px;height:74px;border-radius:50%;border:3px solid #E2483D;color:#E2483D;display:flex;flex-direction:column;align-items:center;justify-content:center;transform:rotate(-14deg);background:rgba(255,255,255,.08);animation:scvseal 8s cubic-bezier(.3,1.6,.5,1) infinite}
.scv-s3 .seal b{font-size:20px;line-height:1}.scv-s3 .seal span{font-size:9px;margin-top:3px}
.scv-s4{background:radial-gradient(80% 50% at 50% 40%,#2b241e,#080808 75%);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:6px;animation-name:scv4;text-align:center}
.scv-s4 b{font:700 22px var(--sysd,inherit);margin-top:12px}.scv-s4 span{color:#C7C7CC;font-size:13px}
.scv-s4 em{position:absolute;bottom:18px;font-style:normal;font:600 11px var(--sys,inherit);letter-spacing:1.5px;color:rgba(255,255,255,.6)}
.scv-cap{position:absolute;left:12px;bottom:14px;font:600 12px var(--sys,inherit);padding:4px 9px;border-radius:10px;background:rgba(0,0,0,.45)}
@keyframes scv1{0%,24.9%{opacity:1}25%,100%{opacity:0}}
@keyframes scvzoom{0%{transform:scale(1)}25%,100%{transform:scale(1.22)}}
@keyframes scv2{0%,24.9%{opacity:0}25%,81.2%{opacity:1}81.3%,100%{opacity:0}}
@keyframes scvflash{0%,24.5%{opacity:0}25%{opacity:.9}29%,100%{opacity:0}}
@keyframes scvpunch{0%,25%{transform:perspective(500px) scale(.15) rotateY(0)}33%{transform:perspective(500px) scale(1.15) rotateY(140deg)}43%{transform:perspective(500px) scale(1) rotateY(300deg)}56%,100%{transform:perspective(500px) scale(1) rotateY(360deg)}}
@keyframes scv3{0%,56.1%{opacity:0}56.2%,81.2%{opacity:1}81.3%,100%{opacity:0}}
@keyframes scvseal{0%,56%{opacity:0;transform:rotate(-14deg) scale(2.4)}61%,100%{opacity:1;transform:rotate(-14deg) scale(1)}}
@keyframes scv4{0%,81.2%{opacity:0}81.3%,100%{opacity:1}}
.scv-play{position:absolute;right:10px;top:10px;z-index:5;width:36px;height:36px;border-radius:18px;border:0;background:rgba(0,0,0,.5);color:#fff;display:grid;place-items:center;padding:0}
.scv-board{display:flex;gap:8px;padding:16px 16px 0;overflow-x:auto;scrollbar-width:none}
.scv-shot{flex:1 0 78px;border:0;background:none;color:#fff;padding:0;text-align:left;font-family:inherit}
.scv-shot .th{height:96px;border-radius:12px;background:#1C1C1E center/cover;position:relative;overflow:hidden;display:grid;place-items:center;border:2px solid transparent}
.scv-shot.on .th{border-color:#fff}
.scv-shot b{display:block;font-size:12px;font-weight:600;margin-top:6px;line-height:1.3}.scv-shot span{display:block;color:#8E8E93;font-size:11px;margin-top:1px}
.scv-shot .no{position:absolute;left:6px;top:6px;width:18px;height:18px;border-radius:9px;background:rgba(0,0,0,.55);font:700 11px/18px var(--sys,inherit);text-align:center}
.scv-opts{margin:18px 16px 0}
.scv-card{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;padding:26px 22px 18px;text-align:center}
.scv-card .stk{margin-top:18px}
.scv-card b{font:700 24px var(--sysd,inherit);margin-top:22px}
.scv-card p{font-size:13px;line-height:1.5;color:#5a524a;margin:6px 4px 0}
.scv-card .meta{margin-top:auto;width:100%;display:flex;justify-content:space-between;align-items:flex-end;border-top:1px dashed #cfc5b6;padding-top:10px;font-size:11px;color:#6d6358;text-align:left}
.scv-card .meta strong{display:block;color:#1a1714;font-size:13px}
.scv-card .seal{position:absolute;right:22px;top:22px;width:58px;height:58px;border-radius:50%;border:2.5px solid #E2483D;color:#E2483D;display:flex;flex-direction:column;align-items:center;justify-content:center;transform:rotate(-14deg)}
.scv-card .seal b{font-size:17px;margin:0;line-height:1;font-family:inherit}.scv-card .seal span{font-size:8px;margin-top:2px}
.scv-make{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:14px;background:rgba(0,0,0,.72);z-index:6}
.scv-make ul{list-style:none;margin:6px 0 0;padding:0;display:flex;flex-direction:column;gap:8px;font-size:13px;color:#C7C7CC}
.scv-make li{display:flex;gap:8px;align-items:center}.scv-make li i{width:16px;height:16px;border-radius:8px;border:1.5px solid #636366;display:inline-block}.scv-make li.ok i{background:#fff;border-color:#fff}
@media (prefers-reduced-motion:reduce){.scv-l,.scv-l *{animation:none!important}.scv-s4{opacity:1}}`;
    document.head.appendChild(st);
  }

  function clip(it) {
    return `<div class="scv-l scv-s1"><i></i><span class="scv-cap">${esc(it.shop)}</span></div>
      <div class="scv-l scv-s2"></div><div class="scv-l scv-s2o"><span class="o">${sticker(it.art, 150)}</span></div>
      <div class="scv-l scv-flash"></div>
      <div class="scv-l scv-s3"><div class="seal"><b>收</b><span>12.18 · 上海</span></div></div>
      <div class="scv-l scv-s4">${sticker(it.art, 96)}<b>${esc(it.name)}</b><span>${esc(it.shop)} · 上海${esc(it.d)}</span><span>12月18日 · 第 ${it.n || 23} 位收藏者</span><em translate="no">城瘾 CHEIN</em></div>`;
  }
  function card(it) {
    return `<div class="scv-card"><span class="seal"><b>收</b><span>12.18</span></span><span class="stk">${sticker(it.art, 150)}</span><b>${esc(it.name)}</b><p>${esc(it.story)}</p>
      <div class="meta"><span><strong>${esc(it.shop)}</strong>上海${esc(it.d)} · 12月18日找到</span><span translate="no" style="font-weight:700;letter-spacing:1px">城瘾 CHEIN</span></div></div>`;
  }
  const thumb = (i, it) => [`background-image:url(assets/midlife-day.jpg)`, `background:#2a2622`, `background:#2a2622`, `background:#0c0c0c`][i];
  const thumbIn = (i, it) => [`<span class="no">1</span>`, `<span class="no">2</span>${sticker(it.art, 46)}`, `<span class="no">3</span><span style="width:34px;height:34px;border-radius:50%;border:2px solid #E2483D;color:#E2483D;display:grid;place-items:center;font-weight:700;transform:rotate(-14deg)">收</span>`, `<span class="no">4</span><span style="font-size:11px;text-align:center;line-height:1.3">${esc(it.shop)}<br>上海</span>`][i];

  P.page({
    id: 'sc-clip', title: '回顾片', area: '收藏品 · 玩家', route: null,
    states: ['making', 'video', 'card'], nav: false, large: false, dockHide: true,
    render: ({ state, params }) => {
      const it = item(params.id || 'c1');
      const isCard = state === 'card';
      const cn = SC.region() === 'cn';
      const frame = isCard ? `<div class="scv-frame c34" role="img" aria-label="3:4 卡片">${card(it)}</div>`
        : `<div class="scv-frame" data-scv role="img" aria-label="9:16 回顾片预览，8 秒循环">${clip(it)}<button class="scv-play" aria-label="暂停" data-scv-play>${I('pause', 16)}</button>
          ${state === 'making' ? `<div class="scv-make"><span class="sc-spin"></span><b style="font-size:15px">正在做回顾片</b><ul><li class="ok"><i></i>店门口的镜头</li><li class="ok"><i></i>${esc(it.name)}的 3D 模型</li><li><i></i>盖章和店名</li></ul></div>` : ''}</div>
          <div class="scv-board">${SHOTS.map(([t, s], i) => `<button class="scv-shot" data-shot="${i}"><span class="th" style="${thumb(i, it)}">${thumbIn(i, it)}</span><b>${t}</b><span>${s} 秒</span></button>`).join('')}</div>`;
      return `<div class="scv">
        <div class="scv-hd"><button class="sc-rb" aria-label="关闭"${at({ back: '' })}>${I('xmark', 18)}</button><b>${esc(it.name)}</b><span></span></div>
        <div class="scv-seg" role="tablist"><button class="${isCard ? '' : 'on'}" role="tab" aria-selected="${!isCard}"${at({ state: 'video' })}>视频 9:16</button><button class="${isCard ? 'on' : ''}" role="tab" aria-selected="${isCard}"${at({ state: 'card' })}>卡片 3:4</button></div>
        ${frame}
        <div class="scv-opts"><div class="sc-grp">
          <div class="sc-row"><span class="tx"><b>显示店名和城市</b></span><button class="toggle on" aria-label="显示店名和城市" aria-pressed="true" data-toggle=""></button></div>
          <div class="sc-row"><span class="tx"><b>显示哪天找到的</b></span><button class="toggle on" aria-label="显示哪天找到的" aria-pressed="true" data-toggle=""></button></div>
        </div>${cn && !isCard ? '<p class="sc-foot">想发朋友圈：先存储视频，再在微信里选这段视频</p>' : ''}</div>
        <div class="sc-dock"><div class="row2"><button class="btn secondary"${at({ toast: isCard ? '已存储图像' : '已存储视频' })}>${isCard ? '存储图像' : '存储视频'}</button><button class="btn primary"${at({ sc: 'share', v: isCard ? 'card' : 'video', id: it.id })}>${I('share', 18)} 分享</button></div></div>
      </div>`;
    },
    bind: (root, { state }) => {
      if (state === 'making') root._t = setTimeout(() => { if (root.isConnected) { P.haptic && P.haptic('success'); P.nav.setState('video'); } }, SC.reduce() ? 500 : 1800);
      const fr = root.querySelector('[data-scv]'); if (!fr) return;
      const pb = fr.querySelector('[data-scv-play]');
      const setPaused = (p) => { fr.classList.toggle('paused', p); pb.innerHTML = I(p ? 'play' : 'pause', 16); pb.setAttribute('aria-label', p ? '播放' : '暂停'); };
      pb.addEventListener('click', (e) => { e.stopPropagation(); setPaused(!fr.classList.contains('paused')); });
      const starts = [0.9, 3.0, 5.4, 7.2];
      root.querySelectorAll('[data-shot]').forEach((b) => b.addEventListener('click', () => {
        const i = +b.dataset.shot; P.haptic && P.haptic('selection');
        root.querySelectorAll('[data-shot]').forEach((x) => x.classList.toggle('on', x === b));
        setPaused(true);
        fr.querySelectorAll('.scv-l, .scv-l *').forEach((el) => { el.style.animationName = 'none'; el.style.animationDelay = `-${starts[i]}s`; });
        void fr.offsetWidth;
        fr.querySelectorAll('.scv-l, .scv-l *').forEach((el) => { el.style.animationName = ''; });
      }));
    },
  });

  Object.assign(SC.on, {
    share: (b) => { P._scShareKind = b.dataset.v; P._scShareItem = b.dataset.id; P.openSheet('sc-share'); },
  });
})(window.Proto);
