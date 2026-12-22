/* studio · H7 · 片段播放 (studio-clip) — clip player + 本场引用.
   Swift: StudioClipPlayer (chunked load with 取消加载, 90 s start deadline, stalled / failed → stop and show
   "片段无法播放，可继续使用文字线索。", attribution line, 停止播放, pauses when the app leaves the foreground),
   StudioClipReference / StudioClipPicker (刷新我的已审音视频, #id · v version, 移除本场片段, 收起列表, empty / error),
   StudioFieldMedia (muted video, 从头播放, 看逐帧记录 transcript fallback for VoiceOver / reduced motion).
   The prototype plays a silent placeholder; timeouts are shortened so the reviewer can see them. */
(function (P) {
  'use strict';
  const H = P.h7;
  const esc = P.esc;
  const ic = P.icon;

  const CAPS = [
    [0, '晨雾笼罩渡口，水面平静'],
    [6, '一艘小船从左侧驶入画面'],
    [13, '船身缓缓靠上木桩'],
    [20, '雾气渐散，对岸的屋檐露出来'],
  ];
  const capAt = (t) => { let c = CAPS[0]; CAPS.forEach((x) => { if (t >= x[0]) c = x; }); return c; };
  const ESC_DLG = { title: '退出片段？', msg: '可随时回来重新播放。', ok: '退出', then: { back: '' } };

  const overlay = (state) => {
    if (state === 'loading') return `<div class="h7c-ov"><span class="h7-ring"></span><b>正在读取片段</b><span class="num" data-h7-chunk>第 1 / 36 块 · 0.0 MB</span><button class="btn small secondary" data-state="paused">取消加载</button></div>`;
    if (state === 'buffering') return `<div class="h7c-ov"><span class="h7-ring"></span><b>缓冲中</b><span class="num" data-h7-wait>已等待 0 秒</span><div class="h7c-exit" data-h7-exit hidden><button class="btn small secondary" data-state="transcript">看文字线索</button><button class="btn small secondary" data-dialog='${esc(JSON.stringify(ESC_DLG))}'>退出片段</button></div></div>`;
    if (state === 'start-timeout' || state === 'error') return `<div class="h7c-ov solid">${ic('warn', 26)}<b>${state === 'error' ? '片段无法播放' : '片段启动超时'}</b><span>片段无法播放，可继续使用文字线索。</span><div class="h7c-exit"><button class="btn small primary" style="width:auto" data-state="transcript">看文字线索</button><button class="btn small secondary" data-busy data-busy-then='{"state":"normal"}'>重试</button></div></div>`;
    if (state === 'buffer-timeout') return `<div class="h7c-ov solid">${ic('clock', 26)}<b>缓冲超过 15 秒</b><span>网络较慢</span><div class="h7c-exit"><button class="btn small primary" style="width:auto" data-state="transcript">看文字线索</button><button class="btn small secondary" data-state="buffering">继续等待</button><button class="btn small secondary" data-dialog='${esc(JSON.stringify(ESC_DLG))}'>退出</button></div></div>`;
    if (state === 'ended') return `<div class="h7c-ov">${ic('check', 26)}<b>已播完</b><div class="h7c-exit"><button class="btn small primary" style="width:auto" data-state="normal">从头播放</button><button class="btn small secondary" data-back>完成</button></div></div>`;
    if (state === 'offline') return `<div class="h7c-ov solid">${ic('wifioff', 26)}<b>片段未缓存</b><span>联网后可播放</span><div class="h7c-exit"><button class="btn small primary" style="width:auto" data-state="transcript">看文字线索</button></div></div>`;
    return '';
  };

  P.page({
    id: 'studio-clip',
    title: '片段播放',
    area: '主题工作室',
    route: null,
    parent: 'studio-media',
    states: ['normal', 'paused', 'loading', 'buffering', 'buffer-timeout', 'start-timeout', 'error', 'offline', 'ended', 'transcript', 'audio', 'ref-empty', 'ref-error'],
    nav: { title: '片段播放', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '看逐帧记录', state: 'transcript' }, { t: '更换本场片段', sheet: 'h7-refs' }, { t: '在素材库中查看', back: '' }] } } }] },
    render: ({ state, params }) => {
      const audio = state === 'audio';
      const m = audio ? H.byId('m3') : H.byId(params.id && H.byId(params.id).kind === 'clip' ? params.id : 'm6');
      const dur = Math.min(30, m.dur || 28);
      const playing = state === 'normal' || audio;
      const t0 = state === 'ended' ? dur : state === 'paused' ? 9 : state === 'buffering' || state === 'buffer-timeout' ? 14 : 0;
      const off = ['loading', 'start-timeout', 'error', 'offline'].indexOf(state) >= 0;
      let stage;
      if (state === 'transcript') {
        stage = `<div class="h7-card h7-pad h7-fade-in" style="margin-top:4px"><div class="faint small" style="margin-bottom:8px">视频暂不可用。请阅读逐帧记录。</div>${CAPS.map((c) => `<div class="h7c-tr"><span class="num">${H.fmt(c[0])}</span><span>${esc(c[1])}</span></div>`).join('')}
          <button class="btn secondary" style="margin-top:14px" data-state="normal">${ic('h7-film', 18)}返回视频</button></div>`;
      } else if (audio) {
        stage = `<div class="h7c-stage au h7-fade-in"><span class="h7c-auic">${ic('h7-wave', 26)}</span><div class="h7c-auwave" data-h7-wave>${H.bars(48, 31, 'live')}</div></div>`;
      } else {
        stage = `<div class="h7c-stage h7-fade-in${playing ? '' : ' h7-paused'}" data-h7-stage>${H.silent()}<div class="h7c-cap" data-h7-cap${overlay(state) ? ' hidden' : ''}>${esc(capAt(t0)[1])}</div>${overlay(state)}</div>`;
      }
      const controls = state === 'transcript' ? '' : `
        <div class="h7-card h7-pad" style="margin-top:12px">
          <div class="h7-scrub"><span data-h7-cur>${H.fmt(t0)}</span><input type="range" min="0" max="${dur}" step="0.1" value="${t0}" aria-label="播放进度" data-h7-scrub${off ? ' disabled' : ''} style="--p:${(t0 / dur) * 100}%"><span>${H.fmt(dur)}</span></div>
          <div style="display:flex;align-items:center;justify-content:center;gap:22px;margin-top:8px">
            <button class="h7-tbtn" aria-label="从头播放" data-h7c="restart"${off ? ' disabled' : ''}>${ic('h7-back15', 22)}</button>
            <button class="h7-tbtn big" aria-label="${playing ? '暂停' : '播放'}" data-h7c="toggle"${off ? ' disabled' : ''}>${ic(playing ? 'h7-pause' : 'play', 26)}</button>
            <button class="h7-tbtn on" aria-label="字幕" aria-pressed="true" data-h7c="cc"${audio ? ' disabled' : ''}>${ic('h7-cc', 22)}</button>
          </div>
          ${m.credit ? `<div class="h7-hint" style="margin:12px 0 0;text-align:center">${esc(m.credit)}</div>` : ''}
          <button class="btn secondary" style="margin-top:14px" data-h7c="stop"${off ? ' disabled' : ''}>${ic('h7-stop', 16)}停止播放</button>
        </div>`;
      const caps = audio || state === 'transcript' ? '' : `<div class="h7-sec"><b>画面描述</b><span>点按跳转</span></div><div class="h7-card">${CAPS.map((c) => `<button class="h7-row slim h7c-capr" data-h7c="seek" data-t="${c[0]}" style="min-height:48px"><span class="num faint" style="width:36px">${H.fmt(c[0])}</span><span class="tx"><b style="font-size:15px">${esc(c[1])}</b></span></button>`).join('')}</div>`;
      return `<div class="h7">${state === 'offline' ? P.ui.offline() : ''}
        <div class="subtitle" style="margin-top:2px">${esc(m.title)} · 第 ${m.station} 站 · ${audio ? '音频' : '静音视频'} · ${H.fmt(dur)}</div>
        ${stage}${controls}${caps}
        <div class="h7-sec"><b>本场引用</b><span>固定到审核版本</span></div>${H.refCard()}
        <div class="h7-hint">片段无法播放时，玩家看到文字线索</div></div>`;
    },
    bind: (root, ctx) => {
      const state = ctx.state;
      H.refMode = state === 'ref-empty' ? 'empty' : state === 'ref-error' ? 'error' : 'normal';
      if (state === 'ref-empty' || state === 'ref-error') setTimeout(() => { if (root.isConnected) P.openSheet('h7-refs'); }, 450);
      const sc = root.querySelector('[data-h7-scrub]');
      const cur = root.querySelector('[data-h7-cur]');
      const cap = root.querySelector('[data-h7-cap]');
      const stage = root.querySelector('[data-h7-stage]');
      const tog = root.querySelector('[data-h7c="toggle"]');
      if (!sc) return;
      const dur = +sc.max;
      let t = +sc.value;
      let playing = state === 'normal' || state === 'audio';
      let cc = true;
      const paint = () => {
        sc.value = t; sc.style.setProperty('--p', (t / dur) * 100 + '%');
        cur.textContent = H.fmt(t);
        if (cap) { cap.textContent = capAt(t)[1]; cap.hidden = !cc || sc.disabled || !!root.querySelector('.h7c-ov'); }
        root.querySelectorAll('.h7c-capr').forEach((r) => r.classList.toggle('on', +r.dataset.t === capAt(t)[0]));
      };
      const setPlay = (v) => {
        playing = v;
        if (tog) { tog.innerHTML = ic(v ? 'h7-pause' : 'play', 26); tog.setAttribute('aria-label', v ? '暂停' : '播放'); }
        if (stage) stage.classList.toggle('h7-paused', !v);
        const w = root.querySelector('[data-h7-wave] .h7-bars'); if (w) w.classList.toggle('live', v);
      };
      paint();
      H.alive(root, () => {
        if (!playing || sc.disabled) return;
        t = Math.min(dur, t + 0.25);
        paint();
        if (t >= dur) { setPlay(false); if (state !== 'audio') P.nav.setState('ended'); }
      }, 250);
      sc.addEventListener('input', () => { t = +sc.value; paint(); });
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-h7c]');
        if (!b) return;
        const a = b.dataset.h7c;
        if (a === 'toggle') setPlay(!playing);
        else if (a === 'restart') { t = 0; paint(); setPlay(true); }
        else if (a === 'cc') { cc = !cc; b.classList.toggle('on', cc); b.setAttribute('aria-pressed', String(cc)); paint(); P.toast(cc ? '字幕已开' : '字幕已关'); }
        else if (a === 'seek') { t = +b.dataset.t; paint(); }
        else if (a === 'stop') { setPlay(false); t = 0; paint(); P.toast('已停止播放'); }
      });
      if (state === 'loading') {
        let n = 1;
        const tm = H.alive(root, () => { n += 3; const el = root.querySelector('[data-h7-chunk]'); if (el) el.textContent = `第 ${Math.min(36, n)} / 36 块 · ${(Math.min(36, n) * 0.25).toFixed(1)} MB`; if (n >= 36) { clearInterval(tm); setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 500); } }, 220);
      }
      if (state === 'buffering') {
        let w = 0;
        const tm = H.alive(root, () => { w += 1; const el = root.querySelector('[data-h7-wait]'); if (el) el.textContent = `已等待 ${w} 秒`; if (w === 6) { const ex = root.querySelector('[data-h7-exit]'); if (ex) { ex.hidden = false; ex.classList.add('h7-fade-in'); } } if (w >= 15) { clearInterval(tm); P.nav.setState('buffer-timeout'); } }, 1000);
      }
    },
  });

  if (!document.getElementById('h7c-style')) {
    const st = document.createElement('style');
    st.id = 'h7c-style';
    st.textContent = `
.h7c-stage{position:relative;margin:4px 16px 0;aspect-ratio:16/9;border-radius:20px;overflow:hidden;background:#000}
.h7c-stage.au{display:flex;align-items:center;gap:14px;padding:0 18px;aspect-ratio:16/7;background:var(--elev);color:var(--ink2)}
.h7c-auic{width:52px;height:52px;border-radius:26px;display:grid;place-items:center;background:var(--raised);flex:0 0 auto}
.h7c-auwave{flex:1;height:56px}
.h7c-cap{position:absolute;left:50%;bottom:12px;transform:translateX(-50%);max-width:86%;padding:4px 10px;border-radius:8px;background:rgba(0,0,0,.62);color:#fff;font:500 14px/19px var(--sys);text-align:center;transition:opacity .2s}
.h7c-ov{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;padding:12px;background:rgba(0,0,0,.45);color:#fff;text-align:center;font:400 13px/18px var(--sys)}
.h7c-ov.solid{background:rgba(21,17,13,.9)}
.h7c-ov b{font:600 16px var(--sysd)}
.h7c-ov span{color:rgba(242,235,223,.75)}
.h7c-exit{display:flex;flex-wrap:wrap;justify-content:center;gap:8px;margin-top:4px}
.h7c-exit .btn.small{height:34px}
.h7c-capr.on b{color:var(--accent,var(--link))!important}
.h7c-tr{display:flex;gap:12px;padding:8px 0;font:400 15px/21px var(--sys)}
.h7c-tr+.h7c-tr{border-top:.5px solid var(--line)}
.h7c-tr .num{color:var(--ink3);width:36px;flex:0 0 auto}
`;
    document.head.appendChild(st);
  }
})(window.Proto);
