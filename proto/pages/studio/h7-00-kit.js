/* studio · lane H7 kit — 素材库 / 片段播放 / 导演电台 / 声音试录 / 旁白播放条.
   Shared icons, neutral sample data, styles (.h7-* only) and small live helpers. All sample content is invented for the
   prototype; nothing comes from Resources/StudioStories. Media is silent placeholder art: no <audio>/<video>, no UI sounds.
   Swift reference (structure only): StudioFieldAssets/Media/View, StudioClipPlayer/Reference, StudioDirector(+Observation,
   +Speech). Voice try/record and the narrator bar have no Swift yet — they are proposals for the owner's review. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const H = (P.h7 = P.h7 || {});
  const s = (d) => d;
  Object.assign(P.icons, {
    'h7-mic': s('<path fill="currentColor" d="M12 2.5a3.5 3.5 0 0 0-3.5 3.5v6a3.5 3.5 0 0 0 7 0V6A3.5 3.5 0 0 0 12 2.5"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M5.5 11.5a6.5 6.5 0 0 0 13 0M12 18v3.5"/>'),
    'h7-micoff': s('<path fill="currentColor" d="M12 2.5a3.5 3.5 0 0 0-3.5 3.5v6a3.5 3.5 0 0 0 7 0V6A3.5 3.5 0 0 0 12 2.5"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M5.5 11.5a6.5 6.5 0 0 0 13 0M12 18v3.5M3.5 3.5l17 17"/>'),
    'h7-wave': s('<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M3 12h1.5M7 8v8M10.5 4.5v15M14 7.5v9M17.5 10v4M21 12h0"/>'),
    'h7-film': s('<rect x="3" y="5" width="18" height="14" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><path fill="currentColor" d="M10 9.2v5.6l4.8-2.8z"/>'),
    'h7-photo': s('<rect x="3" y="5" width="18" height="14" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="9" cy="10" r="1.8" fill="currentColor"/><path fill="currentColor" d="m5 17 4.5-4.5 3 3 2.5-2.5L19 17z"/>'),
    'h7-pause': s('<rect x="6.5" y="4.5" width="4" height="15" rx="1.2" fill="currentColor"/><rect x="13.5" y="4.5" width="4" height="15" rx="1.2" fill="currentColor"/>'),
    'h7-stop': s('<rect x="6" y="6" width="12" height="12" rx="2.5" fill="currentColor"/>'),
    'h7-cc': s('<rect x="2.5" y="5" width="19" height="14" rx="3" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M10.5 10.2a2.4 2.4 0 1 0 0 3.6M17 10.2a2.4 2.4 0 1 0 0 3.6"/>'),
    'h7-back15': s('<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3"/><path fill="currentColor" d="M3.5 3.5v5h5z"/><text x="12" y="15.3" font-size="7.5" font-weight="700" text-anchor="middle" fill="currentColor" font-family="-apple-system,sans-serif">15</text>'),
    'h7-fwd15': s('<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M19.5 12a7.5 7.5 0 1 1-2.2-5.3"/><path fill="currentColor" d="M20.5 3.5v5h-5z"/><text x="12" y="15.3" font-size="7.5" font-weight="700" text-anchor="middle" fill="currentColor" font-family="-apple-system,sans-serif">15</text>'),
    'h7-scissors': s('<circle cx="6.5" cy="7" r="2.8" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="6.5" cy="17" r="2.8" fill="none" stroke="currentColor" stroke-width="2"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M8.8 8.6 20 17M8.8 15.4 20 7"/>'),
    'h7-swap': s('<path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" d="M5 9a7 7 0 0 1 12.5-3L19 7.5M19 3.5v4h-4M19 15a7 7 0 0 1-12.5 3L5 16.5M5 20.5v-4h4"/>'),
    'h7-radio': s('<rect x="3" y="8" width="18" height="12" rx="2.5" fill="none" stroke="currentColor" stroke-width="2"/><circle cx="15.5" cy="14" r="2.6" fill="currentColor"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M6.5 12h4M6.5 16h4M7 8l9-4.5"/>'),
    'h7-note': s('<path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M6 3.5h9l4 4V20a.5.5 0 0 1-.5.5h-12A.5.5 0 0 1 6 20z"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M9 11h6M9 15h4"/>'),
    'h7-eye': s('<path fill="none" stroke="currentColor" stroke-width="2" d="M2.5 12S6 5.5 12 5.5 21.5 12 21.5 12 18 18.5 12 18.5 2.5 12 2.5 12z"/><circle cx="12" cy="12" r="3" fill="currentColor"/>'),
    'h7-speaker': s('<path fill="currentColor" d="M4 9h3.5L12 5v14l-4.5-4H4z"/><path fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" d="M15.5 9a4 4 0 0 1 0 6M18 6.5a7.5 7.5 0 0 1 0 11"/>'),
    'h7-shield': s('<path fill="currentColor" d="M12 2.2 4.5 5v6.1c0 4.7 3.2 9 7.5 10.7 4.3-1.7 7.5-6 7.5-10.7V5zm-1.2 13.6-3.4-3.4 1.4-1.4 2 2 4.6-4.6 1.4 1.4z"/>'),
    'h7-up': s('<path fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" d="M12 19V5M6 11l6-6 6 6"/>'),
    'h7-cloud': s('<path fill="currentColor" d="M7 19a4.5 4.5 0 0 1-.6-9 6 6 0 0 1 11.5 1.4A3.8 3.8 0 0 1 17.5 19z"/>'),
    'h7-tag': s('<path fill="none" stroke="currentColor" stroke-width="2" stroke-linejoin="round" d="M3.5 12.5V4.5a1 1 0 0 1 1-1h8l8 8-9 9z"/><circle cx="8" cy="8" r="1.6" fill="currentColor"/>'),
  });

  P.stateNames = P.stateNames || {};
  Object.assign(P.stateNames, {
    uploading: '上传中', 'verify-failed': '校验失败', 'camera-denied': '相机未授权', 'mic-denied': '麦克风未授权', 'quota-full': '容量已满',
    paused: '已暂停', buffering: '缓冲中', 'start-timeout': '启动超时', 'buffer-timeout': '缓冲超时', transcript: '文字记录', audio: '纯音频', ended: '已播完',
    'ref-empty': '引用 · 无已审片段', 'ref-error': '引用 · 读取失败',
    listening: '按住说话中', thinking: '本机选线中', advice: '已给出建议', 'speech-unavailable': '本机听写不可用', scanning: '标牌对照中',
    recording: '录音中', recorded: '剪辑选段', trying: '声线试听', consent: '同意保存', saving: '保存中', saved: '已保存', 'too-short': '录音过短',
    arrived: '到站接续', interrupted: '被其他音频打断', captions: '字幕展开',
  });

  /* ---------------- neutral sample data ---------------- */
  const IMG = ['assets/gameplay/cover-9913301.jpg', 'assets/gameplay/cover-9913601.jpg', 'assets/gameplay/cover-9914001.jpg', 'assets/gameplay/cover-9914301.jpg', 'assets/gameplay/cover-9914401.jpg', 'assets/gameplay/cover-9914501.jpg', 'assets/fe-night.jpg', 'assets/city-camera.jpg'];
  H.IMG = IMG;
  H.WORK = '雾港旧事 · 试玩版';
  H.STATIONS = [
    { n: 1, name: '钟楼广场' },
    { n: 2, name: '旧邮局' },
    { n: 3, name: '渡口长椅' },
    { n: 4, name: '灯塔步道' },
  ];
  // kind: photo | clip | audio · lic: own | licensed | voice · st: ok | review | failed | rejected
  H.MEDIA = [
    { id: 'm1', kind: 'photo', title: '钟楼正面', station: 1, img: IMG[0], lic: 'own', src: '原创 · 本人拍摄', st: 'ok', size: '1.8 MB', dims: '3024×4032', lang: '—', alt: '一座四面钟的砖砌钟楼，正午阳光' },
    { id: 'm2', kind: 'clip', title: '广场鸽群', station: 1, img: IMG[1], lic: 'own', src: '原创 · 本人拍摄', st: 'ok', dur: 12, size: '4.2 MB', lang: '无语音', alt: '鸽群从广场地面飞起，绕钟楼一圈' },
    { id: 'm3', kind: 'audio', title: '整点钟声', station: 1, lic: 'own', src: '原创 · 现场录音', st: 'ok', dur: 20, size: '0.6 MB', lang: '无语音', alt: '三声低沉的钟响，背景有人声' },
    { id: 'm4', kind: 'photo', title: '邮筒特写', station: 2, img: IMG[2], lic: 'own', src: '原创 · 本人拍摄', st: 'review', size: '2.1 MB', dims: '4032×3024', lang: '—', alt: '墨绿色老式邮筒，投信口上方有铜牌' },
    { id: 'm5', kind: 'audio', title: '旁白 · 第 2 站开场', station: 2, lic: 'voice', src: '本人配音 · 已同意保存', st: 'ok', dur: 18, size: '0.4 MB', lang: '中文', alt: '旁白：欢迎来到旧邮局，先看看门口的告示栏。' },
    { id: 'm6', kind: 'clip', title: '渡口晨雾', station: 3, img: IMG[3], lic: 'licensed', src: '授权 · 合作方提供', credit: '影像提供 · 合作摄影工作室', st: 'ok', dur: 28, size: '8.9 MB', lang: '无语音', alt: '晨雾中的木质渡口，一艘小船缓慢靠岸' },
    { id: 'm7', kind: 'photo', title: '长椅背面', station: 3, img: IMG[4], lic: 'own', src: '原创 · 本人拍摄', st: 'failed', size: '2.4 MB', dims: '3024×4032', lang: '—', alt: '木长椅背板上的刻字' },
    { id: 'm8', kind: 'clip', title: '海风全景', station: 4, img: IMG[5], lic: 'own', src: '原创 · 本人拍摄', st: 'rejected', why: '时长 35 秒，超过 30 秒上限', dur: 35, size: '11.6 MB', lang: '无语音', alt: '灯塔步道全景，海浪拍岸' },
    { id: 'm9', kind: 'photo', title: '灯塔入口', station: 4, img: IMG[6], lic: 'licensed', src: '授权 · 图库许可', credit: '图片授权 · 站内图库', st: 'ok', size: '1.2 MB', dims: '2400×1600', lang: '—', alt: '白色灯塔底部的铁门' },
  ];
  H.KIND = { photo: { t: '照片', ic: 'h7-photo' }, clip: { t: '片段', ic: 'h7-film' }, audio: { t: '音频', ic: 'h7-wave' } };
  H.ST = { ok: ['已审', 'green'], review: ['审核中', 'orange'], failed: ['校验失败', 'red'], rejected: ['已驳回', 'red'] };
  H.LIC = { own: '原创', licensed: '授权', voice: '本人配音' };
  H.byId = (id) => H.MEDIA.filter((m) => m.id === id)[0] || H.MEDIA[1];
  H.sel = 'm2'; // item opened in a sheet / pushed into the clip player
  H.fmt = (sec) => { sec = Math.max(0, Math.round(sec)); return Math.floor(sec / 60) + ':' + String(sec % 60).padStart(2, '0'); };

  /* ---------------- markup helpers ---------------- */
  H.chip = (st) => { const v = H.ST[st] || H.ST.ok; return `<span class="chip ${v[1]}">${esc(v[0])}</span>`; };
  H.licTag = (m) => `<span class="h7-lic lic-${m.lic}">${P.icon('h7-tag', 11)}${esc(H.LIC[m.lic])}</span>`;
  H.bars = (n, seed, cls) => { let x = seed || 7; let h = ''; for (let i = 0; i < n; i++) { x = (x * 9301 + 49297) % 233280; const v = 18 + Math.round((x / 233280) * 82); h += `<i style="height:${v}%"></i>`; } return `<span class="h7-bars ${cls || ''}" aria-hidden="true">${h}</span>`; };
  H.thumb = (m, size) => {
    const k = H.KIND[m.kind];
    if (m.kind === 'audio') return `<span class="h7-th au" style="width:${size}px;height:${size}px">${P.icon(k.ic, 22)}</span>`;
    return `<span class="h7-th" style="width:${size}px;height:${size}px;background-image:url(${m.img})">${m.kind === 'clip' ? `<em>${H.fmt(m.dur)}</em>` : ''}</span>`;
  };
  H.silent = (label) => `<div class="h7-silent" aria-label="静音占位画面"><i></i><i></i><i></i><span>${esc(label || '静音占位画面')}</span></div>`;
  H.banner = (kind, icon, text, act) => `<div class="h7-banner ${kind}">${P.icon(icon, 16)}<span>${esc(text)}</span>${act ? `<button class="h7-blink"${P.ui.attrs(act.on)}>${esc(act.t)}</button>` : ''}</div>`;
  H.alive = (root, fn, ms) => { const t = setInterval(() => { if (!root.isConnected) { clearInterval(t); return; } fn(); }, ms); return t; };
  H.reduced = () => { const ph = document.getElementById('phone'); return !!(ph && ph.classList.contains('reduce-motion')) || matchMedia('(prefers-reduced-motion: reduce)').matches; };


  /* ---------------- 已审音视频 picker (StudioClipPicker) — app-wide sheet, live via delegated clicks ---------------- */
  H.REFS = [
    { id: 1042, v: 3, type: 'VIDEO', title: '渡口晨雾', dur: 28 },
    { id: 1043, v: 1, type: 'AUDIO', title: '整点钟声', dur: 20 },
    { id: 1051, v: 2, type: 'VIDEO', title: '广场鸽群', dur: 12 },
    { id: 1060, v: 1, type: 'AUDIO', title: '旁白 · 第 2 站开场', dur: 18 },
  ];
  H.refKey = 'video:1042:3';
  H.refMode = 'normal'; // normal | empty | error (set by the clip page states)
  const refRow = (r) => {
    const k = r.type.toLowerCase() + ':' + r.id + ':' + r.v;
    return `<button class="h7-row" data-h7="ref-pick" data-k="${k}"><span class="h7-th au" style="width:44px;height:44px">${P.icon(r.type === 'VIDEO' ? 'h7-film' : 'h7-wave', 20)}</span><span class="tx"><b>${esc(r.title)}</b><span>${r.type === 'VIDEO' ? '视频' : '音频'} · <span class="num">#${r.id} · v${r.v}</span> · ${H.fmt(r.dur)}</span></span>${H.refKey === k ? `<span style="color:var(--green)">${P.icon('check', 18)}</span>` : ''}</button>`;
  };
  H.refList = (mode) => {
    if (mode === 'loading') return `<div class="h7-up"><span class="h7-ring"></span><span class="tx"><b>正在读取已审音视频</b></span><button class="btn small secondary" data-h7="ref-cancel">取消加载</button></div>`;
    if (mode === 'error') return `<div class="h7-banner err">${P.icon('warn', 16)}<span>暂时无法读取片段，请稍后重试。</span></div><div class="h7-pad"><button class="btn secondary" data-h7="ref-refresh">刷新我的已审音视频</button></div>`;
    if (mode === 'empty') return `${P.ui.empty({ icon: 'h7-film', title: '暂无可选的已审音视频', detail: '素材审核通过后会出现在这里' })}<div class="h7-pad"><button class="btn secondary" data-h7="ref-refresh">刷新我的已审音视频</button></div>`;
    if (mode === 'closed') return `<div class="h7-pad"><button class="btn secondary" data-h7="ref-refresh">刷新我的已审音视频</button></div>`;
    return `<div class="h7-card">${H.REFS.map(refRow).join('')}</div><div class="h7-pad" style="display:flex;gap:10px"><button class="btn secondary" data-h7="ref-refresh">刷新</button><button class="btn secondary" data-h7="ref-close">收起列表</button></div>`;
  };
  P.sheets = P.sheets || {};
  P.sheets['h7-refs'] = () => ({ tall: true, html: `<h4>选择本场片段</h4><div class="h7-sheet" data-h7-refs>
    <div class="h7-hint" style="margin:0 16px 12px">仅本人已审的音频或视频 · 每段 ≤ 30 秒</div>
    <div data-h7-reflist>${H.refList('loading')}</div></div>`  });
  const refLoad = (box, mode) => {
    box.innerHTML = H.refList('loading');
    clearTimeout(H._refT);
    H._refT = setTimeout(() => { if (box.isConnected) box.innerHTML = H.refList(mode); }, 900);
  };
  // the sheet opens in loading; the first paint kicks off the fake fetch
  new MutationObserver(() => { const box = document.querySelector('.sheet.on [data-h7-reflist]'); if (box && !box.dataset.go) { box.dataset.go = '1'; refLoad(box, H.refMode); } })
    .observe(document.documentElement, { subtree: true, childList: true });
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-h7]');
    if (!t) return;
    const box = t.closest('[data-h7-refs]') && t.closest('[data-h7-refs]').querySelector('[data-h7-reflist]');
    const a = t.dataset.h7;
    if (a === 'ref-refresh' && box) refLoad(box, H.refMode === 'error' ? 'normal' : H.refMode);
    else if (a === 'ref-cancel' && box) { clearTimeout(H._refT); box.innerHTML = H.refList('closed'); }
    else if (a === 'ref-close' && box) box.innerHTML = H.refList('closed');
    else if (a === 'ref-removed') { H.refKey = ''; H.refresh('studio-clip', '[data-h7-refcard]', H.refCard); }
    else if (a === 'ref-pick') {
      H.refKey = t.dataset.k;
      P.closeOverlays(); P.toast('已选为本场片段');
      H.refresh('studio-clip', '[data-h7-refcard]', H.refCard);
    }
  });
  H.refresh = (page, sel, fn) => { document.querySelectorAll(`#stack .screen[data-page="${page}"] ${sel}`).forEach((n) => { n.outerHTML = fn(); }); };
  H.refCard = () => {
    const parts = H.refKey ? H.refKey.split(':') : null;
    const r = parts && H.REFS.filter((x) => String(x.id) === parts[1])[0];
    if (!r) return `<div class="h7-card" data-h7-refcard><div class="h7-row slim" data-sheet="h7-refs"><span class="h7-th au" style="width:44px;height:44px">${P.icon('plus', 20)}</span><span class="tx"><b>未引用片段</b><span>选择一段已审音视频</span></span>${P.icon('chev', 14).replace('<svg', '<svg class="chev"')}</div></div>`;
    return `<div class="h7-card" data-h7-refcard><div class="h7-row slim" data-sheet="h7-refs"><span class="h7-th au" style="width:44px;height:44px">${P.icon(r.type === 'VIDEO' ? 'h7-film' : 'h7-wave', 20)}</span><span class="tx"><b>${esc(r.title)}</b><span>${r.type === 'VIDEO' ? '视频' : '音频'} · <span class="num">#${r.id} · v${r.v}</span></span></span><span class="chip">更换</span></div><div class="h7-row slim" data-dialog='${esc(JSON.stringify({ title: '移除本场片段？', msg: '玩家将只看到文字线索。', ok: '移除', danger: true, then: { toast: '已移除本场片段', h7: 'ref-removed' } }))}'><span class="tx"><b style="color:var(--red)">移除本场片段</b></span></div></div>`;
  };

  /* ---------------- styles ---------------- */
  if (!document.getElementById('h7-style')) {
    const st = document.createElement('style');
    st.id = 'h7-style';
    st.textContent = `
.h7{padding-bottom:120px}
.h7-sec{display:flex;align-items:center;justify-content:space-between;margin:22px 16px 10px}
.h7-sec b{font:700 20px/26px var(--sysd);color:var(--ink)}
.h7-sec span{font:400 13px var(--sys);color:var(--ink3)}
.h7-sec button{border:0;background:none;color:var(--accent,var(--link));font:500 15px var(--sys);cursor:pointer;padding:6px 0}
.h7-card{margin:0 16px;border-radius:20px;background:var(--elev);overflow:hidden}
.h7-card+.h7-card{margin-top:12px}
.h7-pad{padding:16px}
.h7-row{position:relative;display:flex;align-items:center;gap:12px;width:100%;min-height:60px;padding:10px 16px;border:0;background:none;color:inherit;text-align:left;font:inherit;cursor:pointer;transition:background .2s}
.h7-row:active{background:rgba(255,255,255,.05)}
.h7-row+.h7-row::before{content:"";position:absolute;left:76px;right:0;top:0;height:.5px;background:var(--line)}
.h7-row.slim+.h7-row.slim::before{left:16px}
.h7-row .tx{flex:1;min-width:0}
.h7-row .tx b{display:block;font:500 16px/21px var(--sys);color:var(--ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.h7-row .tx span{display:flex;align-items:center;gap:6px;margin-top:3px;font:400 13px/17px var(--sys);color:var(--ink3);white-space:nowrap;overflow:hidden}
.h7-row .chev{color:var(--ink3);opacity:.6;flex:0 0 auto}
.h7-th{flex:0 0 auto;position:relative;display:grid;place-items:center;border-radius:12px;background:var(--raised) center/cover no-repeat;color:var(--ink2);overflow:hidden}
.h7-th em{position:absolute;right:4px;bottom:4px;padding:1px 5px;border-radius:6px;background:rgba(0,0,0,.55);font:600 10px/14px var(--sys);font-style:normal;color:#fff;font-variant-numeric:tabular-nums}
.h7-th.au{background:linear-gradient(135deg,var(--raised),var(--strong))}
.h7-lic{display:inline-flex;align-items:center;gap:3px;height:18px;padding:0 6px;border-radius:9px;background:var(--raised);color:var(--ink2);font:500 11px/1 var(--sys);flex:0 0 auto}
.h7-lic.lic-licensed{color:#64A8FF}.h7-lic.lic-voice{color:var(--accent,#FF6F61)}
.h7-stn{display:flex;gap:8px;overflow-x:auto;padding:2px 16px 4px;scrollbar-width:none}
.h7-stn::-webkit-scrollbar{display:none}
.h7-stn button{flex:0 0 auto;height:34px;padding:0 14px;border:0;border-radius:17px;background:var(--raised);color:var(--ink2);font:500 14px var(--sys);cursor:pointer;transition:transform .2s var(--spring)}
.h7-stn button:active{transform:scale(.96)}
.h7-stn button.sel{background:var(--ink);color:var(--bg);font-weight:600}
.h7-meter{display:flex;align-items:center;gap:10px;margin:14px 16px 0;padding:12px 14px;border-radius:16px;background:var(--elev);font:400 13px var(--sys);color:var(--ink3)}
.h7-meter .tr{flex:1;height:6px;border-radius:3px;background:var(--raised);overflow:hidden}
.h7-meter .tr i{display:block;height:100%;border-radius:3px;background:var(--ink2)}
.h7-meter.full .tr i{background:var(--red)}
.h7-banner{display:flex;align-items:center;gap:8px;margin:12px 16px 0;padding:11px 14px;border-radius:16px;background:var(--elev);font:400 14px/19px var(--sys);color:var(--ink2)}
.h7-banner svg{flex:0 0 auto}
.h7-banner span{flex:1}
.h7-banner.err{background:rgba(255,105,97,.12);color:#FF8A80}
.h7-banner.warn{background:rgba(255,159,10,.12);color:#FFB340}
.h7-banner.ok{background:rgba(95,194,164,.12);color:var(--green)}
.h7-blink{flex:0 0 auto;border:0;background:none;color:inherit;font:600 14px var(--sys);cursor:pointer;padding:4px 0;text-decoration:underline;text-underline-offset:3px}
.h7-up{display:flex;align-items:center;gap:12px;padding:12px 16px}
.h7-up .tx{flex:1;min-width:0}
.h7-up .tx b{display:block;font:500 15px var(--sys)}
.h7-prog{height:4px;margin-top:8px;border-radius:2px;background:var(--raised);overflow:hidden}
.h7-prog i{display:block;height:100%;width:0;background:var(--ink);border-radius:2px;transition:width .3s var(--ease)}
.h7-ring{width:28px;height:28px;border-radius:50%;border:2.5px solid var(--raised);border-top-color:var(--ink);animation:spin .9s linear infinite;flex:0 0 auto}
.h7-x{flex:0 0 auto;width:30px;height:30px;border-radius:50%;border:0;background:var(--raised);color:var(--ink2);display:grid;place-items:center;cursor:pointer}
/* silent placeholder media */
.h7-silent{position:absolute;inset:0;overflow:hidden;background:linear-gradient(160deg,#2E261F,#15110D 70%)}
.h7-silent i{position:absolute;border-radius:50%;filter:blur(18px);opacity:.55;animation:h7drift 9s ease-in-out infinite alternate}
.h7-silent i:nth-child(1){width:160px;height:160px;left:-20px;top:10px;background:#5A4E42}
.h7-silent i:nth-child(2){width:120px;height:120px;right:10px;top:40px;background:#3A3128;animation-duration:12s}
.h7-silent i:nth-child(3){width:90px;height:90px;left:45%;bottom:-20px;background:#7A6F62;animation-duration:7s}
.h7-silent span{position:absolute;left:12px;top:10px;font:500 11px var(--sys);color:rgba(242,235,223,.55)}
.h7-paused .h7-silent i{animation-play-state:paused}
@keyframes h7drift{to{transform:translate(40px,24px) scale(1.2)}}
.h7-bars{display:flex;align-items:center;gap:2px;height:100%}
.h7-bars i{flex:1;min-width:2px;border-radius:2px;background:currentColor;opacity:.9;transition:height .18s var(--ease)}
.h7-bars.live i{animation:h7bar .9s ease-in-out infinite alternate}
.h7-bars.live i:nth-child(3n){animation-delay:-.3s}.h7-bars.live i:nth-child(3n+1){animation-delay:-.6s}
@keyframes h7bar{from{transform:scaleY(.35)}to{transform:scaleY(1)}}
/* scrubber (native slider look) */
.h7-scrub{display:flex;align-items:center;gap:10px;font:500 12px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.h7-scrub input{flex:1;-webkit-appearance:none;appearance:none;height:28px;background:transparent;margin:0;cursor:pointer;--p:0%}
.h7-scrub input::-webkit-slider-runnable-track{height:4px;border-radius:2px;background:linear-gradient(90deg,var(--ink) var(--p),var(--raised) var(--p))}
.h7-scrub input::-moz-range-track{height:4px;border-radius:2px;background:linear-gradient(90deg,var(--ink) var(--p),var(--raised) var(--p))}
.h7-scrub input::-webkit-slider-thumb{-webkit-appearance:none;width:14px;height:14px;margin-top:-5px;border-radius:50%;background:#fff;box-shadow:0 1px 4px rgba(0,0,0,.4);transition:transform .2s var(--spring)}
.h7-scrub input:active::-webkit-slider-thumb{transform:scale(1.6)}
.h7-scrub input::-moz-range-thumb{width:14px;height:14px;border:0;border-radius:50%;background:#fff}
.h7-scrub input:disabled{opacity:.4;cursor:default}
.h7-tbtn{width:44px;height:44px;border:0;border-radius:22px;display:grid;place-items:center;background:var(--raised);color:var(--ink);cursor:pointer;transition:transform .2s var(--spring)}
.h7-tbtn:active{transform:scale(.9)}
.h7-tbtn.big{width:60px;height:60px;border-radius:30px;background:var(--ink);color:var(--bg)}
.h7-tbtn.on{background:var(--ink);color:var(--bg)}
.h7-tbtn[disabled]{opacity:.35;pointer-events:none}
.h7-dock{position:sticky;bottom:0;z-index:15;padding:14px 16px 34px;background:linear-gradient(color-mix(in srgb,var(--bg) 0%,transparent),var(--bg) 22px)}
.h7-dock .btn+.btn{margin-top:10px}
.h7-in{display:block;box-sizing:border-box;width:100%;min-height:52px;padding:14px 18px;border:0;border-radius:22px;background:var(--fk-fill,var(--elev));color:var(--ink);font:400 17px/22px var(--sys);outline:none;resize:none;transition:background .2s}
.h7-in:focus{background:var(--fk-fill-f,var(--raised))}
.h7-in::placeholder{color:var(--ph)}
textarea.h7-in{border-radius:20px}
.h7-in:disabled{opacity:.7}
.h7-hint{margin:8px 16px 0;font:400 12px/17px var(--sys);color:var(--ink3)}
.h7-sheet{padding:0 0 16px}
.h7-sheet .h7-card{margin:0 16px}
.h7-kv{display:flex;align-items:flex-start;gap:12px;padding:12px 16px;font:400 15px/20px var(--sys)}
.h7-kv+.h7-kv{box-shadow:inset 16px .5px 0 -16px var(--line),inset 0 .5px 0 var(--line)}
.h7-kv span{flex:0 0 76px;color:var(--ink3)}
.h7-kv b{flex:1;font-weight:400;color:var(--ink);word-break:break-all}
.h7-kv b.mono{font:400 13px/20px var(--mono);color:var(--ink2)}
.h7-acts{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin:14px 16px 0}
.h7-act{display:flex;flex-direction:column;align-items:center;gap:6px;padding:12px 0;border:0;border-radius:16px;background:var(--elev);color:var(--ink);font:500 13px var(--sys);cursor:pointer;transition:transform .2s var(--spring)}
.h7-act:active{transform:scale(.96)}
.h7-act.danger{color:var(--red)}
.h7-prev{position:relative;margin:0 16px;aspect-ratio:16/10;border-radius:20px;background:var(--raised) center/cover no-repeat;overflow:hidden}
.h7-prev.au{display:flex;align-items:center;padding:0 20px;color:var(--ink2);aspect-ratio:16/6}
.h7-fade-in{animation:h7in .42s var(--spring) both}
@keyframes h7in{from{opacity:0;transform:translateY(10px) scale(.98)}to{opacity:1;transform:none}}
@media (prefers-reduced-motion:reduce){.h7-silent i,.h7-bars.live i,.h7-fade-in{animation:none!important}}
.reduce-motion .h7-silent i,.reduce-motion .h7-bars.live i,.reduce-motion .h7-fade-in{animation:none!important}
`;
    document.head.appendChild(st);
  }
})(window.Proto);
