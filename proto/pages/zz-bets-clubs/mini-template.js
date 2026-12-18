/* Bet 5 · 迷你模板: a 3–5 stop template publishable in about 10 minutes. Pick stops on the map, give each stop a
   question, a photo task or a scan, then title / cover / difficulty, preview, publish (goes to review).
   Follows komoot "Tap the map to add a point", AllTrails "Tap two points… / Add to route" with live length + time,
   Placify km / min / places tiles and numbered stops, Geocaching Adventure Lab (5 locations, one question each,
   reviewed before it goes live). The full 玩法模板 editor (publish-topic) stays as the advanced path. */
(function (P) {
  'use strict';
  const X = P.bcc; const { esc, I, at } = X;
  const ui = P.ui;
  const POIS = [['外白渡桥', 90, 175], ['上海大厦', 150, 112], ['礼查饭店', 205, 205], ['邮政大楼', 285, 160], ['四行仓库', 335, 92], ['外滩源', 120, 250], ['乍浦路桥', 255, 248]];
  const TYPES = { q: '问题', photo: '拍照', scan: '扫码' };
  const mk = (i, type, done) => ({ poi: i, type: type || 'q', done: !!done });
  const PRE = {
    normal: { stops: [] },
    stops: { stops: [mk(0), mk(1), mk(2)] },
    tasks: { stops: [mk(0, 'q', 1), mk(1, 'photo', 1), mk(2, 'q'), mk(3, 'scan')] },
    info: { stops: [mk(0, 'q', 1), mk(1, 'photo', 1), mk(2, 'q', 1), mk(3, 'scan', 1)] },
    preview: { stops: [mk(0, 'q', 1), mk(1, 'photo', 1), mk(2, 'q', 1), mk(3, 'scan', 1)], title: '北外滩老建筑 4 站', diff: 0 },
    submitted: { stops: [mk(0, 'q', 1), mk(1, 'photo', 1), mk(2, 'q', 1), mk(3, 'scan', 1)], title: '北外滩老建筑 4 站' },
    rejected: { stops: [mk(0, 'q', 1), mk(1, 'photo', 1), mk(2, 'q', 1), mk(3, 'scan', 1)], title: '北外滩老建筑 4 站' },
    'from-walk': { stops: [mk(0), mk(2), mk(6), mk(3)], walk: true },
    'from-fork': { stops: [mk(0, 'q', 1), mk(1, 'photo', 1), mk(2, 'q', 1), mk(3, 'q', 1), mk(4, 'scan', 1)], fork: true, title: '外滩夜行档案 · 杭州版' },
  };
  const M = { applied: null, stops: [], title: '', diff: 1, cover: 0, edit: 0, walk: false, fork: false };
  X.mini = M;
  function apply(state) {
    if (M.applied === state) return;
    const p = PRE[state] || PRE.normal;
    Object.assign(M, { stops: p.stops.map((s) => Object.assign({}, s)), title: p.title || '', diff: p.diff == null ? 1 : p.diff, cover: 0, walk: !!p.walk, fork: !!p.fork, applied: state });
  }
  const go = (state) => { M.applied = state; P.nav.setState(state); };
  const pt = (s) => [POIS[s.poi][1], POIS[s.poi][2]];
  function stats() {
    let d = 0; for (let i = 1; i < M.stops.length; i++) { const a = pt(M.stops[i - 1]), b = pt(M.stops[i]); d += Math.hypot(a[0] - b[0], a[1] - b[1]); }
    const km = (d * 0.009).toFixed(1); const min = Math.round(d * 0.11 + M.stops.length * 6);
    return { km, min };
  }
  const STEPS = ['选地点', '设任务', '填信息', '预览'];
  const stepOf = (s) => ({ normal: 0, stops: 0, 'from-walk': 0, 'from-fork': 0, tasks: 1, info: 2, preview: 3 }[s]);
  const steps = (k) => `<div class="bc-steps">${STEPS.map((t, i) => `<span class="${i < k ? 'done' : i === k ? 'on' : ''}"><i>${i < k ? I('check', 11) : i + 1}</i>${t}</span>`).join('')}</div>`;

  P.page({
    id: 'mini-template', title: '迷你模板', area: '创作者 · 迷你模板（新）', route: null,
    states: ['normal', 'stops', 'tasks', 'info', 'preview', 'submitted', 'rejected', 'from-walk', 'from-fork'],
    nav: ({ state }) => ({ title: ['submitted', 'rejected'].includes(state) ? '' : '迷你模板', right: ['submitted', 'rejected'].includes(state) ? [] : [{ icon: 'pencil', label: '完整编辑器', on: { asheet: { title: '要更多章节、剧情和奖励？', items: [{ t: '打开完整编辑器', push: 'publish-topic' }, { t: '保存草稿', toast: '已保存草稿' }] } } }] }),
    render: ({ state }) => {
      apply(state);
      if (state === 'submitted' || state === 'rejected') return review(state);
      const k = stepOf(state);
      const n = M.stops.length; const s = stats();
      let html = `${steps(k)}`;
      if (M.fork) html += `<div class="bc-credit">${I('people', 16)}<span>基于 <b>@阿柚</b>《外滩夜行档案》· 原作者署名会一直显示在你的版本上</span></div>`;
      if (M.walk) html += `<div class="bc-credit">${I('route', 16)}<span>来自你 12月18日 录的路线 · 2.4 公里 · 放了 4 站</span></div>`;
      if (k === 0) {
        const pois = POIS.map(([name, x, y], i) => (M.stops.some((st) => st.poi === i) ? null : [x, y, name, { bcmt: 'add:' + i }])).filter(Boolean);
        html += `<div class="bc-mt-map">${n ? '' : '<div class="bc-mt-hint">点地图上的地点，加一站 · 3–5 站</div>'}${X.map({ stops: M.stops.map(pt), pois, h: 320, label: '选地点的地图' })}
          <div class="bc-mt-tools"><button class="glass-btn" aria-label="撤销"${at({ bcmt: 'undo' })}>${I('back', 16)}</button><button class="glass-btn" aria-label="搜索地点"${at({ toast: '搜索地点' })}>${I('search', 16)}</button></div></div>
          <div class="bc-tiles"><div><b>${n}</b><span>站点</span></div><div><b>${s.km}</b><span>公里</span></div><div><b>${s.min}</b><span>分钟</span></div></div>`;
        if (n) html += `<div class="group bc-g">${M.stops.map((st, i) => `<div class="cell bc-mt-row"><span class="bc-num">${i + 1}</span><div class="tx"><b>${POIS[st.poi][0]}</b></div><button class="bc-ib" aria-label="上移"${i ? at({ bcmt: 'up:' + i }) : ' disabled'}>${I('down', 14).replace('<svg', '<svg style="transform:rotate(180deg)"')}</button><button class="bc-ib" aria-label="移除"${at({ bcmt: 'rm:' + i })}>${I('xmark', 12)}</button></div>`).join('')}</div>`;
        html += `<div class="bc-cta">${n >= 3 ? `<button class="btn primary"${at({ bcmt: 'go:tasks' })}>下一步 · 设任务</button>` : `<button class="btn primary" disabled>${n ? `再加 ${3 - n} 站` : '至少 3 站'}</button>`}</div>`;
      } else if (k === 1) {
        const left = M.stops.filter((st) => !st.done).length;
        html += `<div class="bc-hd"><b>每一站做什么</b><span>${left ? `还有 ${left} 站没设` : '都设好了'}</span></div>
          <div class="group bc-g">${M.stops.map((st, i) => `<div class="cell bc-mt-row" role="button"${at({ bcmt: 'edit:' + i })}><span class="bc-num">${i + 1}</span><div class="tx"><b>${POIS[st.poi][0]}</b><span>${st.done ? taskLine(st) : '点一下设置'}</span></div><span class="bc-tag${st.done ? ' green' : ''}">${TYPES[st.type]}</span>${I('chev', 14)}</div>`).join('')}</div>
          ${X.note('info', '问题：到现场才能看到答案。拍照：告诉玩家拍什么。扫码：现场贴了城瘾码或商家码。')}
          <div class="bc-cta"><button class="btn secondary"${at({ bcmt: 'go:stops' })}>上一步</button><button class="btn primary"${left ? ' disabled' : at({ bcmt: 'go:info' })}>下一步 · 填信息</button></div>`;
      } else if (k === 2) {
        html += `<div class="bc-pad gap12" style="margin-top:12px"><div class="field"><label>标题</label><input value="${esc(M.title)}" placeholder="例如：北外滩老建筑 4 站" maxlength="20" data-bcmtf="title"></div>
          <div class="bc-f"><label>封面</label><div class="bc-covers">${['fe-night', 'shanghai-slice', 'city-camera'].map((c, i) => `<button class="${M.cover === i ? 'on' : ''}" style="background-image:url(assets/${c}.jpg)"${at({ bcmt: 'cover:' + i })} aria-label="封面 ${i + 1}"></button>`).join('')}<button class="add"${at({ toast: '打开相册' })} aria-label="从相册选">${I('camera', 20)}</button></div></div>
          <div class="bc-f"><label>难度</label><div class="bc-diff">${['轻松', '适中', '烧脑'].map((t, i) => `<button class="${M.diff === i ? 'on' : ''}"${at({ bcmt: 'diff:' + i })}>${t}</button>`).join('')}</div></div>
          <div class="group" style="margin:0">${ui.cell({ title: '城市', value: M.fork ? '杭州' : '上海', on: { push: 'city-picker' } })}${ui.cell({ title: '预计用时', value: `${stats().min} 分钟`, chev: false })}${ui.cell({ title: '允许别人复用', sub: '别人可以「用这个模板」做自己城市的版本，你的署名一直保留', toggle: true })}</div></div>
          <div class="bc-cta"><button class="btn secondary"${at({ bcmt: 'go:tasks' })}>上一步</button><button class="btn primary"${at({ bcmt: 'go:preview' })}>下一步 · 预览</button></div>`;
      } else {
        html += `<div class="bc-mt-card"><div class="cv" style="background-image:url(assets/${['fe-night', 'shanghai-slice', 'city-camera'][M.cover]}.jpg)"><span class="bc-tag">${['轻松', '适中', '烧脑'][M.diff]}</span></div>
          <div class="bd"><b>${esc(M.title || '未命名的迷你模板')}</b><span>${M.fork ? '杭州' : '上海'} · ${n} 站 · ${stats().km} 公里 · 约 ${stats().min} 分钟</span>${M.fork ? '<small>基于 @阿柚《外滩夜行档案》</small>' : ''}</div>
          <div class="mini">${X.map({ stops: M.stops.map(pt), h: 180, label: '路线' })}</div></div>
          <div class="group bc-g">${M.stops.map((st, i) => `<div class="cell"><span class="bc-num">${i + 1}</span><div class="tx"><b>${POIS[st.poi][0]}</b><span>${taskLine(st)}</span></div></div>`).join('')}</div>
          <div class="bc-pad" style="margin-top:12px"><button class="btn secondary"${at({ sheet: 'mt-play', cover: '' })}>${I('play', 16)} 试玩一遍</button></div>
          <div class="bc-cta col"><p class="legal-pin">提交后由城瘾审核，通常 1 个工作日内。上线后所有人都能玩。</p><button class="btn primary"${at({ busy: '', 'busy-then': { state: 'submitted' } })}>提交审核</button></div>`;
      }
      return `<div class="bc-mt">${html}<div class="spacer"></div><div class="spacer"></div></div>`;
    },
    sheets: {
      'mt-stop': () => {
        const st = M.stops[M.edit] || mk(0); const nm = POIS[st.poi][0];
        const body = {
          q: `<div class="field"><label>问题</label><textarea placeholder="到了现场才能答出来的问题">${st.done && st.type === 'q' ? '大楼门口的铜牌上写着哪一年？' : ''}</textarea></div><div class="field"><label>答案</label><input placeholder="玩家要输入的答案" value="${st.done && st.type === 'q' ? '1924' : ''}"></div><div class="field"><label>提示（选填）</label><input placeholder="答不出来时给的提示"></div>`,
          photo: `<div class="field"><label>拍什么</label><textarea placeholder="例如：站在桥中间，拍对岸的钟楼">${st.done && st.type === 'photo' ? '站在桥中间，拍对岸的钟楼' : ''}</textarea></div><div class="bc-f"><label>示例照片（选填）</label><button class="btn secondary small"${at({ toast: '打开相册' })}>${I('camera', 16)} 选一张</button></div><p class="legal-pin">照片只用来确认完成，不会公开。</p>`,
          scan: `<div class="group" style="margin:0">${ui.cell({ title: '现场的城瘾码', sub: '贴在据点的二维码', value: '已绑定', chev: false })}${ui.cell({ title: '商家的核销码', sub: '要先和商家确认合作', on: { push: 'merchant-intro' } })}</div>`,
        }[st.type];
        return { tall: true, title: `第 ${M.edit + 1} 站 · ${nm}`, html: `<div class="bc-pad gap12"><div class="bc-tseg">${Object.entries(TYPES).map(([k, t]) => `<button class="${st.type === k ? 'on' : ''}"${at({ bcmt: 'type:' + k })}>${t}</button>`).join('')}</div>${body}<button class="btn primary"${at({ bcmt: 'save' })}>保存这一站</button></div>` };
      },
      'mt-play': () => {
        const st = M.stops[0] || mk(0);
        return { cover: true, html: `<div class="bc-play"><div class="mapw">${X.map({ stops: M.stops.map(pt), me: [80, 190], sel: 0, h: 300, label: '试玩地图' })}</div>
          <div class="q"><small>第 1 站 · ${POIS[st.poi][0]} · 试玩</small><b>大楼门口的铜牌上写着哪一年？</b><div class="field"><input placeholder="输入答案"></div><button class="btn primary"${at({ toast: '试玩：答对了，下一站解锁' })}>提交</button><p class="legal-pin">试玩不需要到现场，也不计入数据。</p></div></div>` };
      },
    },
    bind: () => {
      if (X.mtBound) return; X.mtBound = true;
      document.addEventListener('input', (e) => { const f = e.target.closest('[data-bcmtf="title"]'); if (f) M.title = f.value; });
      document.addEventListener('click', (e) => {
        const b = e.target.closest('[data-bcmt]'); if (!b) return;
        const [cmd, arg] = b.dataset.bcmt.split(':'); const cur = X.top().state;
        if (cmd === 'add') { if (M.stops.length >= 5) { P.toast('最多 5 站。要更多，用完整编辑器'); return; } M.stops.push(mk(+arg)); P.haptic && P.haptic('light'); P.nav.setState(cur); return; }
        if (cmd === 'undo') { if (!M.stops.length) { P.toast('还没有可撤销的'); return; } M.stops.pop(); P.nav.setState(cur); return; }
        if (cmd === 'rm') { M.stops.splice(+arg, 1); P.nav.setState(cur); return; }
        if (cmd === 'up') { const i = +arg; [M.stops[i - 1], M.stops[i]] = [M.stops[i], M.stops[i - 1]]; P.nav.setState(cur); return; }
        if (cmd === 'go') { go(arg); return; }
        if (cmd === 'edit') { M.edit = +arg; P.openSheet('mt-stop'); return; }
        if (cmd === 'type') { M.stops[M.edit].type = arg; const sh = document.querySelector('.sheet.on'); if (sh) delete sh.dataset.dirty; P.closeOverlays(); setTimeout(() => P.openSheet('mt-stop'), 300); return; }
        if (cmd === 'save') { M.stops[M.edit].done = true; const sh = document.querySelector('.sheet.on'); if (sh) delete sh.dataset.dirty; P.closeOverlays(); setTimeout(() => { P.nav.setState(cur); P.toast('第 ' + (M.edit + 1) + ' 站已设好'); }, 200); return; }
        if (cmd === 'cover') { M.cover = +arg; P.nav.setState(cur); return; }
        if (cmd === 'diff') { M.diff = +arg; P.nav.setState(cur); }
      });
    },
  });
  function taskLine(st) { return { q: '问题 · 铜牌上写着哪一年？', photo: '拍照 · 拍对岸的钟楼', scan: '扫码 · 现场的城瘾码' }[st.type]; }
  function review(state) {
    const rej = state === 'rejected';
    const tl = [['提交', '刚刚', true], ['审核中', '通常 1 个工作日', !rej], [rej ? '没有通过' : '上线', rej ? '第 3 站在私人小区里，玩家进不去' : '上线后通知你', rej]];
    return `<div class="state-box" style="margin-top:8px"><span class="ico"${rej ? ' style="background:rgba(255,69,58,.18);color:#FF6961"' : ''}>${I(rej ? 'warn' : 'clock', 26)}</span><b>${rej ? '这次没有通过审核' : '已提交审核'}</b><p>${esc(M.title)} · ${M.stops.length} 站</p></div>
      <div class="bc-tl">${tl.map(([t, s, on], i) => `<div class="${on ? 'on' : ''}${rej && i === 2 ? ' bad' : ''}"><i></i><b>${t}</b><span>${s}</span></div>`).join('')}</div>
      <div class="bc-pad gap8" style="margin-top:16px">${rej ? `<button class="btn primary"${at({ bcmt: 'go:stops' })}>改一下再提交</button>` : `<button class="btn primary"${at({ push: 'creator-page' })}>去我的创作者主页</button>`}<button class="btn line" data-back>返回</button></div>`;
  }

  const st = document.createElement('style');
  st.textContent = `
.bc-mt{padding-bottom:20px}
.bc-steps{display:flex;gap:6px;margin:2px 16px 12px;overflow-x:auto}
.bc-steps span{display:inline-flex;align-items:center;gap:5px;padding:5px 10px 5px 5px;border-radius:14px;background:#1C1C1E;color:#8E8E93;font-size:12.5px;white-space:nowrap}
.bc-steps i{width:18px;height:18px;border-radius:9px;background:#2C2C2E;display:grid;place-items:center;font:700 11px var(--sys);font-style:normal}
.bc-steps .on{color:#fff}.bc-steps .on i{background:#fff;color:#000}.bc-steps .done i{background:#30D158;color:#000}
.bc-credit{display:flex;gap:8px;align-items:center;margin:0 16px 12px;padding:10px 12px;border-radius:14px;background:rgba(10,132,255,.14);color:#9ECBFF;font-size:13px;line-height:1.4}
.bc-credit svg{flex:0 0 auto}.bc-credit b{color:#fff}
.bc-mt-map{position:relative;height:320px;margin:0 16px;border-radius:24px;overflow:hidden}
.bc-mt-hint{position:absolute;left:0;right:0;top:0;z-index:2;padding:10px 14px;background:rgba(20,40,25,.92);color:#C9F2D2;font-size:13px;font-weight:600;text-align:center}
.bc-mt-tools{position:absolute;right:10px;bottom:10px;display:flex;flex-direction:column;gap:8px}
.bc-tiles{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:10px 16px 0}
.bc-tiles div{background:#1C1C1E;border-radius:16px;padding:10px 0;text-align:center}.bc-tiles b{display:block;font:700 22px var(--sysd)}.bc-tiles span{font-size:12px;color:#8E8E93}
.bc-num{flex:0 0 26px;height:26px;border-radius:13px;background:#fff;color:#000;display:grid;place-items:center;font:700 13px var(--sys)}
.bc-mt-row .tx{min-width:0}
.bc-ib{width:30px;height:30px;border-radius:15px;border:0;background:#2C2C2E;color:#fff;display:grid;place-items:center;cursor:pointer;flex:0 0 auto}.bc-ib[disabled]{opacity:.3}
.bc-cta{display:flex;gap:10px;margin:16px 16px 0}.bc-cta .btn{flex:1}.bc-cta.col{flex-direction:column}.bc-cta.col .btn{flex:none}
.bc-covers{display:flex;gap:8px}.bc-covers button{width:72px;height:72px;border-radius:14px;border:2px solid transparent;background:center/cover;cursor:pointer}
.bc-covers button.on{border-color:#fff}.bc-covers .add{background:#2C2C2E;color:#fff;display:grid;place-items:center}
.bc-diff,.bc-tseg{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
.bc-diff button,.bc-tseg button{height:40px;border-radius:20px;border:1.5px solid rgba(255,255,255,.2);background:none;color:#fff;font:600 14px var(--sys);cursor:pointer}
.bc-diff button.on,.bc-tseg button.on{background:#fff;color:#000;border-color:#fff}
.bc-mt-card{margin:4px 16px 0;border-radius:24px;overflow:hidden;background:#1C1C1E}
.bc-mt-card .cv{height:170px;background:center/cover;display:flex;align-items:flex-end;padding:12px}
.bc-mt-card .bd{padding:12px 14px;display:flex;flex-direction:column;gap:3px}.bc-mt-card .bd b{font:700 19px var(--sysd)}.bc-mt-card .bd span{font-size:13px;color:#8E8E93}.bc-mt-card .bd small{font-size:12px;color:#9ECBFF}
.bc-mt-card .mini{height:150px}
.bc-play{display:flex;flex-direction:column;height:100%}.bc-play .mapw{height:330px}
.bc-play .q{padding:18px 20px;display:flex;flex-direction:column;gap:10px}.bc-play .q small{color:#8E8E93}.bc-play .q b{font:700 22px/1.3 var(--sysd)}
.bc-tl{margin:18px 28px 0;display:flex;flex-direction:column}
.bc-tl div{position:relative;padding:0 0 18px 26px;display:flex;flex-direction:column;gap:2px}
.bc-tl div::before{content:"";position:absolute;left:6px;top:14px;bottom:-2px;width:2px;background:#2C2C2E}.bc-tl div:last-child::before{display:none}
.bc-tl i{position:absolute;left:0;top:3px;width:14px;height:14px;border-radius:7px;background:#3A3A3C}
.bc-tl .on i{background:#30D158}.bc-tl .bad i{background:#FF453A}.bc-tl b{font-size:15px}.bc-tl span{font-size:13px;color:#8E8E93}
`;
  document.head.appendChild(st);
})(window.Proto);
