/* studio · H7 · 旁白播放条 (studio-narrator) — the in-play narrator bar that keeps narration going across stations.
   No Swift yet: proposal. Behaviour taken from the app's audio rules (StudioClipPlayer: pause when the app leaves the
   foreground or another app takes audio; NativeAudioLifecycleObservation), and from the scheduled cues on 导演电台.
   The bar floats above the play map; tapping it opens the full player sheet. Silent placeholder playback. */
(function (P) {
  'use strict';
  const H = P.h7;
  const esc = P.esc;
  const ic = P.icon;

  const SEGS = [
    { st: 1, t: '开场旁白', d: 18, s: 'done' },
    { st: 2, t: '开场旁白', d: 42, s: 'now' },
    { st: 2, t: '停留提示', d: 12, s: 'next' },
    { st: 3, t: '到站旁白', d: 30, s: 'lock' },
    { st: 4, t: '尾声', d: 26, s: 'lock' },
  ];
  const CAP = ['先别急着找答案，看看四周。', '门口的告示栏上，贴着几张新告示。', '有一张的纸色，和别的不太一样。', '想好了，就往渡口走。'];

  const map = () => `<svg class="h7n-map" viewBox="0 0 402 874" preserveAspectRatio="xMidYMid slice" aria-hidden="true">
    <defs><pattern id="h7g" width="40" height="40" patternUnits="userSpaceOnUse"><path d="M40 0H0v40" fill="none" stroke="rgba(242,235,223,.05)"/></pattern></defs>
    <rect width="402" height="874" fill="#1B1611"/><rect width="402" height="874" fill="url(#h7g)"/>
    <path d="M-20 610 C80 560 120 640 220 600 S360 520 430 560 L430 900 L-20 900Z" fill="#17222A"/>
    <path d="M70 250 C120 330 170 300 210 380 S250 520 300 560" fill="none" stroke="rgba(242,235,223,.16)" stroke-width="6" stroke-linecap="round"/>
    <path d="M70 250 C120 330 170 300 210 380" fill="none" stroke="#FF6F61" stroke-width="6" stroke-linecap="round"/>
    ${[[70, 250, 1, 'done'], [210, 380, 2, 'now'], [300, 560, 3, ''], [350, 640, 4, '']].map((p) => `<g><circle cx="${p[0]}" cy="${p[1]}" r="${p[3] === 'now' ? 16 : 12}" fill="${p[3] ? '#FF6F61' : '#3A3128'}" stroke="#15110D" stroke-width="3"/><text x="${p[0]}" y="${p[1] + 4.5}" text-anchor="middle" font-size="12" font-weight="700" fill="#F2EBDF" font-family="-apple-system,sans-serif">${p[2]}</text></g>`).join('')}
    <circle cx="214" cy="392" r="7" fill="#0A84FF" stroke="#fff" stroke-width="2.5"/>
  </svg>`;

  const bar = (state) => {
    const playing = ['normal', 'captions'].indexOf(state) >= 0;
    const buffering = state === 'buffering';
    const sub = state === 'paused' ? '已暂停' : buffering ? '缓冲中…' : state === 'interrupted' ? '已暂停 · 其他应用正在播放' : state === 'offline' ? '离线 · 播放已下载的旁白' : state === 'error' ? '这段旁白无法播放' : state === 'ended' ? '全部旁白已播完' : '第 2 站 · 旧邮局 · 2 / 5';
    const btn = buffering ? '<span class="h7-ring" style="width:22px;height:22px"></span>' : ic(state === 'ended' ? 'h7-back15' : state === 'error' ? 'h7-swap' : playing ? 'h7-pause' : 'play', 22);
    return `<div class="h7n-bar h7-fade-in" role="button" aria-label="打开旁白播放器" data-sheet="player" data-h7-bar>
      <span class="h7n-art">${ic('h7-speaker', 20)}</span>
      <span class="h7n-tx"><b>${state === 'ended' ? esc(H.WORK) : '开场旁白 · 声线 A'}</b><span data-h7-sub>${esc(sub)}</span>
        <span class="h7n-pg"><i data-h7-pg style="width:${state === 'ended' ? 100 : 38}%"></i></span></span>
      <button class="h7n-btn" aria-label="${playing ? '暂停' : '播放'}" data-h7n="toggle"${buffering ? ' disabled' : ''}>${btn}</button>
      <button class="h7n-btn" aria-label="下一段" data-h7n="next"${state === 'ended' ? ' disabled' : ''}>${ic('h7-fwd15', 22)}</button></div>`;
  };

  P.page({
    id: 'studio-narrator',
    title: '旁白播放条',
    area: '主题工作室',
    route: null,
    parent: 'studio-director',
    states: ['normal', 'paused', 'buffering', 'captions', 'arrived', 'interrupted', 'offline', 'error', 'ended'],
    nav: { title: '', clear: true, right: [{ icon: 'h7-cc', label: '字幕', on: { state: 'captions' } }] },
    render: ({ state }) => {
      let top = '';
      if (state === 'arrived') top = `<div class="h7n-pop h7-fade-in"><b>已到第 3 站 · 渡口长椅</b><span>继续播放到站旁白？</span><div style="display:flex;gap:8px;margin-top:10px"><button class="btn small primary" style="width:auto" data-state="normal">继续</button><button class="btn small secondary" data-state="paused">稍后</button></div></div>`;
      if (state === 'offline') top = `<div class="h7n-pop h7-fade-in">${ic('wifioff', 18)}<b>离线</b><span>已下载 3 / 5 段 · 第 4 站起需联网</span></div>`;
      if (state === 'error') top = `<div class="h7n-pop err h7-fade-in"><b>这段旁白无法播放</b><span>可看文字稿，或跳到下一段</span><div style="display:flex;gap:8px;margin-top:10px"><button class="btn small primary" style="width:auto" data-sheet="script">看文字稿</button><button class="btn small secondary" data-state="normal">下一段</button></div></div>`;
      if (state === 'interrupted') top = `<div class="h7n-pop h7-fade-in"><b>旁白已暂停</b><span>其他应用正在播放</span><div style="margin-top:10px"><button class="btn small primary" style="width:auto" data-state="normal">继续旁白</button></div></div>`;
      const caps = state === 'captions' ? `<div class="h7n-caps h7-fade-in" data-h7-caps>${CAP.map((c, i) => `<p class="${i === 1 ? 'on' : ''}">${esc(c)}</p>`).join('')}</div>` : '';
      return `<div class="h7n">${map()}<div class="h7n-hud"><span class="chip">${esc(H.WORK)}</span><span class="chip green">第 2 站</span></div>${top}${caps}${bar(state)}</div>`;
    },
    sheets: {
      player: () => ({ tall: true, html: `<h4>旁白</h4><div class="h7-sheet">
        <div class="h7-card h7-pad"><div class="faint small">第 2 站 · 旧邮局 · 声线 A · 温和</div><b style="display:block;margin-top:4px;font:700 20px var(--sysd)">开场旁白</b>
          <p class="muted" style="margin:10px 0 0;font:400 16px/24px var(--sys)">${esc(CAP[1])}</p>
          <div class="h7-scrub" style="margin-top:12px"><span>0:16</span><input type="range" min="0" max="42" value="16" style="--p:38%" aria-label="播放进度" data-h7="nscrub"><span>0:42</span></div>
          <div style="display:flex;align-items:center;justify-content:center;gap:22px;margin-top:8px">
            <button class="h7-tbtn" aria-label="后退 15 秒" data-toast="后退 15 秒">${ic('h7-back15', 22)}</button>
            <button class="h7-tbtn big" aria-label="暂停" data-h7="nplay">${ic('h7-pause', 26)}</button>
            <button class="h7-tbtn" aria-label="前进 15 秒" data-toast="前进 15 秒">${ic('h7-fwd15', 22)}</button></div>
          <div class="h7-stn" style="justify-content:center;margin-top:12px;padding:0">${['0.8×', '1.0×', '1.25×'].map((t, i) => `<button class="${i === 1 ? 'sel' : ''}" data-h7="chip">${t}</button>`).join('')}</div></div>
        <div class="group" style="margin-top:12px">${P.ui.cell({ title: '到站后继续播放', toggle: true })}${P.ui.cell({ title: '字幕', toggle: true })}${P.ui.cell({ title: '文字稿', on: { sheet: 'script' } })}</div>
        <div class="h7-sec"><b>全程旁白</b><span>5 段</span></div>
        <div class="h7-card">${SEGS.map((g) => `<div class="h7-row slim" style="min-height:54px${g.s === 'lock' ? ';opacity:.5' : ''}" ${g.s === 'lock' ? 'data-toast="到站后解锁"' : 'data-toast="已切到这一段"'}>
          <span class="h7n-dot ${g.s}">${g.s === 'done' ? ic('check', 12) : g.s === 'now' ? H.bars(3, 1, 'live') : g.s === 'lock' ? ic('lock', 11) : ''}</span>
          <span class="tx"><b>${esc(g.t)}</b><span>第 ${g.st} 站 · ${esc(H.STATIONS[g.st - 1].name)} · <span class="num">${H.fmt(g.d)}</span></span></span>
          ${g.s === 'lock' ? '<span class="faint small">到站解锁</span>' : g.s === 'next' ? '<span class="faint small">下一段</span>' : ''}</div>`).join('')}</div></div>` }),
      script: () => `<h4>文字稿</h4><div class="h7-sheet"><div class="h7-card h7-pad">${CAP.map((c) => `<p style="margin:0 0 10px;font:400 16px/24px var(--sys)">${esc(c)}</p>`).join('')}</div><div class="h7-pad"><button class="btn primary" data-close>完成</button></div></div>`,
    },
    bind: (root, ctx) => {
      const state = ctx.state;
      let playing = ['normal', 'captions'].indexOf(state) >= 0;
      let p = state === 'ended' ? 100 : 38;
      let line = 1;
      const pg = root.querySelector('[data-h7-pg]');
      const tog = root.querySelector('[data-h7n="toggle"]');
      const sub = root.querySelector('[data-h7-sub]');
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-h7n]');
        if (!b) return;
        e.stopPropagation(); e.preventDefault();
        if (b.dataset.h7n === 'toggle') {
          if (state === 'ended') { P.nav.setState('normal'); return; }
          if (state === 'error') { P.nav.setState('normal'); return; }
          playing = !playing;
          tog.innerHTML = ic(playing ? 'h7-pause' : 'play', 22); tog.setAttribute('aria-label', playing ? '暂停' : '播放');
          sub.textContent = playing ? '第 2 站 · 旧邮局 · 2 / 5' : '已暂停';
        } else if (b.dataset.h7n === 'next') { p = 0; P.toast('下一段 · 停留提示'); }
      }, true);
      H.alive(root, () => {
        if (!playing) return;
        p = Math.min(100, p + 0.6);
        if (pg) pg.style.width = p + '%';
        const caps = root.querySelector('[data-h7-caps]');
        if (caps && Math.round(p * 10) % 120 === 0) { line = (line + 1) % CAP.length; caps.querySelectorAll('p').forEach((x, i) => x.classList.toggle('on', i === line)); }
        if (p >= 100) { playing = false; P.nav.setState('arrived'); }
      }, 250);
      if (state === 'buffering') setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 2600);
    },
  });

  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-h7="nplay"]');
    if (!t) return;
    const on = t.getAttribute('aria-label') === '暂停';
    t.innerHTML = ic(on ? 'play' : 'h7-pause', 26); t.setAttribute('aria-label', on ? '播放' : '暂停');
  });
  document.addEventListener('input', (e) => { if (e.target.matches && e.target.matches('[data-h7="nscrub"]')) e.target.style.setProperty('--p', (e.target.value / e.target.max) * 100 + '%'); });

  if (!document.getElementById('h7n-style')) {
    const st = document.createElement('style');
    st.id = 'h7n-style';
    st.textContent = `
.screen[data-page="studio-narrator"]>.amb{display:none}
.h7n{position:absolute;inset:0;overflow:hidden}
.h7n-map{position:absolute;inset:0;width:100%;height:100%}
.h7n-hud{position:absolute;left:16px;top:112px;display:flex;gap:6px}
.h7n-hud .chip{background:rgba(35,29,23,.82);backdrop-filter:blur(12px);-webkit-backdrop-filter:blur(12px)}
.h7n-bar{position:absolute;left:16px;right:16px;bottom:34px;display:flex;align-items:center;gap:10px;padding:10px 10px 10px 10px;border-radius:24px;background:rgba(46,38,31,.78);backdrop-filter:blur(24px) saturate(160%);-webkit-backdrop-filter:blur(24px) saturate(160%);border:.5px solid rgba(242,235,223,.14);box-shadow:0 12px 32px rgba(0,0,0,.45);cursor:pointer;transition:transform .3s var(--spring)}
.h7n-bar:active{transform:scale(.98)}
.h7n-art{flex:0 0 auto;width:44px;height:44px;border-radius:12px;display:grid;place-items:center;background:var(--accent,#FF6F61);color:#fff}
.h7n-tx{flex:1;min-width:0}
.h7n-tx b{display:block;font:600 15px/20px var(--sys);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.h7n-tx>span{display:block;font:400 12px/16px var(--sys);color:var(--ink2);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.h7n-pg{display:block!important;height:3px;margin-top:6px;border-radius:2px;background:rgba(242,235,223,.18);overflow:hidden}
.h7n-pg i{display:block;height:100%;background:var(--ink);border-radius:2px;transition:width .25s linear}
.h7n-btn{flex:0 0 auto;width:44px;height:44px;border:0;border-radius:22px;display:grid;place-items:center;background:none;color:var(--ink);cursor:pointer;transition:transform .2s var(--spring)}
.h7n-btn:active{transform:scale(.88)}
.h7n-btn[disabled]{opacity:.5;pointer-events:none}
.h7n-pop{position:absolute;left:16px;right:16px;bottom:120px;padding:14px 16px;border-radius:20px;background:rgba(46,38,31,.9);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid rgba(242,235,223,.12);font:400 14px/20px var(--sys);color:var(--ink2)}
.h7n-pop b{display:block;font:600 16px/22px var(--sys);color:var(--ink)}
.h7n-pop>svg{float:left;margin:2px 8px 0 0}
.h7n-pop.err b{color:#FF8A80}
.h7n-pop .btn.small{height:34px}
.h7n-caps{position:absolute;left:16px;right:16px;bottom:120px;padding:14px 16px;border-radius:20px;background:rgba(21,17,13,.82);backdrop-filter:blur(16px);-webkit-backdrop-filter:blur(16px)}
.h7n-caps p{margin:0;padding:3px 0;font:400 16px/23px var(--sys);color:rgba(242,235,223,.45);transition:color .3s}
.h7n-caps p.on{color:var(--ink);font-weight:600}
.h7n-dot{flex:0 0 auto;width:24px;height:24px;border-radius:12px;display:grid;place-items:center;background:var(--raised);color:var(--ink2)}
.h7n-dot.done{background:rgba(95,194,164,.18);color:var(--green)}
.h7n-dot.now{background:var(--accent,#FF6F61);color:#fff;padding:0 6px}
.h7n-dot.now .h7-bars{height:12px}
`;
    document.head.appendChild(st);
  }
})(window.Proto);
