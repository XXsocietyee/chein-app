/* studio · H7 · 导演电台 (studio-director) — 导播 (push-to-talk director line) · 旁白排期 (scheduled narration cues) ·
   观察笔记 (observation notes + camera sign comparison).
   Swift: StudioDirector (role 向导 / 见证人 / 档案员, toggles 雨天 / 只有十分钟, preference 看情况 / 沿用方向 / 换个方向,
   advice = source label + one line), StudioFieldView.StudioDirectionView (寻找线索 → 正在本机选线 → 直接看预写建议,
   收下这条线索, 朗读这段话 / 停止朗读, 换个角度), StudioDirectorSpeech (on-device dictation ≤ 12 s, first prompt never
   records, messages for denied / unavailable / stopped), StudioDirectorObservation (consent alert, 25 s scanner sheet,
   tap a sign to compare, 关闭相机, result lines; no photo kept or uploaded). Narration cues are a proposal. */
(function (P) {
  'use strict';
  const H = P.h7;
  const esc = P.esc;
  const ic = P.icon;
  const chev = () => ic('chev', 14).replace('<svg', '<svg class="chev"');
  H.dictOK = H.dictOK || false;

  const ADVICE = { source: '本机规则 · 剧本对白', text: '向导 · 先想想，谁最在意这件事？我建议先看门口的告示栏，留意最新贴上的那张。' };
  const CUES = [
    { id: 'c1', st: 1, trig: '到站时', t: '开场旁白', len: '0:18', voice: '声线 A · 温和', on: true },
    { id: 'c2', st: 2, trig: '停留 3 分钟后', t: '提示旁白', len: '0:12', voice: '我的声音', on: true },
    { id: 'c3', st: 3, trig: '离开时', t: '过渡旁白', len: '0:09', voice: '声线 B · 沉稳', on: false },
    { id: 'c4', st: 0, trig: '每 10 分钟', t: '天气与安全提醒', len: '0:06', voice: '声线 A · 温和', on: true },
  ];
  const NOTES = [
    { st: 1, t: '钟楼北侧有一块铜牌，字迹清楚', time: '14:02' },
    { st: 2, t: '邮局门口告示栏，下午有阴影', time: '14:20' },
    { st: 3, t: '长椅靠水一侧，雨天会湿', time: '14:41' },
  ];
  const SCAN_DLG = { title: '仅对照公共标牌？', msg: '请在安全处停稳，避开人脸、车牌和私人信息。不存照片，不上传，不用于判题或到访核验。', ok: '继续', cancel: '手动观察', then: { sheet: 'scan' } };
  const DICT_DLG = { title: '允许本次本机听写？', msg: '每次最多 12 秒 · 仅本机处理 · 不保存录音', ok: '继续', cancel: '改用键盘', then: { toast: '已获该项许可，再次按住说话', h7: 'dict-ok' } };

  const stnName = (n) => (n ? `第 ${n} 站 · ${H.STATIONS[n - 1].name}` : '全程');

  const direct = (state) => {
    const listening = state === 'listening';
    const thinking = state === 'thinking';
    const msg = state === 'mic-denied' ? '未获得许可，仍可键入问题。' : state === 'speech-unavailable' ? '这台设备暂不能在本机听写，请键入问题。' : listening ? '正在听 · 松开结束' : '';
    const head = `<div class="h7-card h7-pad" style="display:flex;align-items:center;gap:12px;margin-top:14px"><span class="h7-th au" style="width:44px;height:44px;border-radius:22px">${ic('h7-radio', 22)}</span><span style="flex:1;min-width:0"><b style="display:block;font:600 16px var(--sys)">第 2 站 · 旧邮局</b><span class="faint small">试玩中 · 已到站 6 分钟</span></span><span class="chip green">直播</span></div>`;
    if (state === 'advice') {
      return `${head}<div class="h7-card h7-pad h7-fade-in" style="margin-top:12px" data-h7-adv>
        <span class="chip">${esc(ADVICE.source)}</span>
        <p style="margin:12px 0 0;font:400 17px/25px var(--sys)">${esc(ADVICE.text)}</p>
        <div class="h7d-say" data-h7-say hidden>${H.bars(32, 5, 'live')}</div>
        <button class="btn primary" style="margin-top:16px" data-busy data-busy-then='{"toast":"已收下这条线索"}'>收下这条线索</button>
        <div style="display:flex;gap:10px;margin-top:10px"><button class="btn secondary" data-h7d="say">${ic('h7-speaker', 18)}<span>朗读这段话</span></button><button class="btn secondary" data-state="normal">换个角度</button></div></div>`;
    }
    if (thinking) {
      return `${head}<div class="h7-card h7-pad h7-fade-in" style="margin-top:12px;text-align:center"><span class="h7-ring" style="display:inline-block;margin:6px 0 10px"></span><b style="display:block;font:500 16px var(--sys)">正在本机选线</b>
        <button class="btn secondary" style="margin-top:14px" data-state="advice">直接看预写建议</button></div>`;
    }
    return `${head}
      <div class="group-title">叙事角色</div>${P.ui.seg(['向导', '见证人', '档案员'], 0, null, 'segmented').replace('data-seg', 'data-seg data-h7-role')}
      <div class="group" style="margin-top:14px">${P.ui.cell({ title: '雨天', toggle: false })}${P.ui.cell({ title: '只有十分钟', toggle: false })}</div>
      <div data-h7-pref><div class="group-title">上回建议人物线</div><div class="h7-stn" style="padding-left:16px" data-h7-chips><button class="sel">看情况</button><button>沿用方向</button><button>换个方向</button></div></div>
      <div data-h7-ask>
        <div class="group-title">追问</div>
        <div class="h7d-ask${listening ? ' on' : ''}">
          <input class="h7-in" maxlength="120" placeholder="想追问谁或哪件物证？" aria-label="追问" data-h7-q value="${listening ? '告示栏上最新' : ''}"${listening ? ' disabled' : ''}>
          <button class="h7d-ptt${listening ? ' on' : ''}" aria-label="按住说话" data-h7-ptt${state === 'speech-unavailable' ? ' disabled' : ''}>${ic(state === 'mic-denied' || state === 'speech-unavailable' ? 'h7-micoff' : 'h7-mic', 22)}</button>
        </div>
        <div class="h7d-live" data-h7-live${listening ? '' : ' hidden'}><span class="h7d-lv">${H.bars(24, 3, 'live')}</span><span class="num" data-h7-count>12</span></div>
        <div class="h7-hint" data-h7-msg${msg ? '' : ' hidden'}>${esc(msg)}</div>
        ${state === 'mic-denied' ? `<div style="margin:10px 16px 0"><button class="btn small secondary" data-toast="已打开系统设置">去设置</button></div>` : ''}
      </div>
      <div class="h7-pad" style="padding-top:20px"><button class="btn primary" data-state="thinking"${listening ? ' disabled' : ''}>寻找线索</button></div>`;
  };

  const cueRow = (c) => `<div class="h7-row" data-sheet="cue" data-cue="${c.id}">
    <span class="h7-th au" style="width:44px;height:44px">${ic(c.st ? 'pin' : 'clock', 20)}</span>
    <span class="tx"><b>${esc(c.t)}</b><span>${esc(stnName(c.st))} · ${esc(c.trig)} · <span class="num">${c.len}</span></span></span>
    <button class="toggle${c.on ? ' on' : ''}" data-toggle="已启用 ${esc(c.t)}" data-toggle-off="已停用 ${esc(c.t)}" aria-label="${esc(c.t)}"></button></div>`;
  const cues = (state) => {
    if (state === 'empty') return P.ui.empty({ icon: 'clock', title: '还没有旁白排期', detail: '到站、停留或定时播放', action: { label: '添加旁白', on: { sheet: 'cue' } } });
    return `<div class="h7-sec"><b>旁白排期</b><span>${CUES.length} 条</span></div><div class="h7-card">${CUES.map(cueRow).join('')}</div>
      <div class="h7-card" style="margin-top:12px"><button class="h7-row slim" data-sheet="cue"><span class="tx"><b style="color:var(--accent,var(--link))">添加旁白</b></span>${ic('plus', 18)}</button><button class="h7-row slim" data-push="studio-voice"><span class="tx"><b>录制 / 试听声线</b></span>${chev()}</button><button class="h7-row slim" data-push="studio-narrator"><span class="tx"><b>预览旁白播放条</b></span>${chev()}</button></div>`;
  };

  const notes = (state) => {
    const cam = state === 'camera-denied'
      ? H.banner('err', 'camera', '未获得相机许可，请手动对照或查档。', { t: '去设置', on: { toast: '已打开系统设置' } })
      : '';
    const list = state === 'empty' ? P.ui.empty({ icon: 'h7-note', title: '还没有观察笔记', detail: '记下每站的现场情况', action: { label: '写笔记', on: { sheet: 'note' } } })
      : `<div class="h7-card">${NOTES.map((n, i) => `<div class="h7-row slim" data-asheet='${esc(JSON.stringify({ title: stnName(n.st), items: [{ t: '编辑', sheet: 'note' }, { t: '删除', destructive: true, dialog: { title: '删除这条笔记？', ok: '删除', danger: true, then: { toast: '已删除' } } }] }))}' data-n="${i}"><span class="tx"><b style="white-space:normal">${esc(n.t)}</b><span>${esc(stnName(n.st))} · <span class="num">${n.time}</span></span></span>${ic('ellipsis', 18)}</div>`).join('')}</div>`;
    return `${cam}<div class="h7-card" style="margin-top:14px">
        <button class="h7-row slim" ${state === 'camera-denied' ? `data-toast="请先在设置中开启相机"` : `data-dialog='${esc(JSON.stringify(SCAN_DLG))}'`}><span class="h7-th au" style="width:36px;height:36px;border-radius:10px">${ic('camera', 18)}</span><span class="tx"><b>用相机对照标牌文字</b><span>仅本机实时取景</span></span>${chev()}</button>
        <button class="h7-row slim" data-sheet="note"><span class="h7-th au" style="width:36px;height:36px;border-radius:10px">${ic('h7-note', 18)}</span><span class="tx"><b>写观察笔记</b></span>${chev()}</button></div>
      <div class="h7d-res" data-h7-res hidden></div>
      <div class="h7-sec"><b>观察笔记</b><span>${state === 'empty' ? 0 : NOTES.length} 条</span></div>${list}`;
  };

  P.page({
    id: 'studio-director',
    title: '导演电台',
    area: '主题工作室',
    route: null,
    parent: 'studio-home',
    states: ['normal', 'loading', 'listening', 'thinking', 'advice', 'mic-denied', 'speech-unavailable', 'camera-denied', 'scanning', 'empty', 'offline', 'error'],
    nav: { title: '导演电台', right: [{ icon: 'h7-radio', label: '旁白播放条', on: { push: 'studio-narrator' } }] },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="h7">${ui.skeleton('detail')}</div>`;
      if (state === 'error') return `<div class="h7">${ui.error()}</div>`;
      const sel = state === 'empty' ? 1 : state === 'camera-denied' || state === 'scanning' ? 2 : 0;
      return `<div class="h7">${state === 'offline' ? ui.offline() + H.banner('', 'info', '离线时只用本机规则和预写建议') : ''}
        <div style="margin-top:8px">${ui.seg(['导播', '旁白排期', '观察笔记'], sel, 'dir', 'segmented')}</div>
        ${ui.pane('dir', 0, direct(state), sel)}${ui.pane('dir', 1, cues(state), sel)}${ui.pane('dir', 2, notes(state), sel)}</div>`;
    },
    sheets: {
      cue: () => {
        const c = CUES.filter((x) => x.id === H.cue)[0] || null;
        return { tall: true, html: `<h4>${c ? esc(c.t) : '添加旁白'}</h4><div class="h7-sheet">
          <div class="group-title" style="margin-top:0">站点</div>
          <div class="h7-stn">${['全程'].concat(H.STATIONS.map((s) => '第 ' + s.n + ' 站')).map((t, i) => `<button class="${(c ? c.st : 1) === i ? 'sel' : ''}" data-h7="chip">${t}</button>`).join('')}</div>
          <div class="group-title">触发</div>${P.ui.seg(['到站时', '停留后', '离开时', '定时'], c && /停留/.test(c.trig) ? 1 : c && /离开/.test(c.trig) ? 2 : c && /每/.test(c.trig) ? 3 : 0, null, 'segmented')}
          <div class="group" style="margin-top:14px"><div class="cell"><div class="tx"><b>延迟</b></div><div class="stepper" data-h7-step><button aria-label="减少" data-h7="step" data-d="-1">−</button><span class="num" data-v>3 分钟</span><button aria-label="增加" data-h7="step" data-d="1">+</button></div></div>
          ${P.ui.cell({ title: '声线', value: c ? c.voice : '声线 A · 温和', on: { push: 'studio-voice' } })}
          ${P.ui.cell({ title: '录音', value: c && c.voice === '我的声音' ? '第 2 条 · 0:12' : '未录制', on: { push: 'studio-voice', pstate: 'recording' } })}
          ${P.ui.cell({ title: '附加片段', value: '无', on: { sheet: 'h7-refs' } })}</div>
          <div class="group-title">朗读文字</div>
          <div style="margin:0 16px"><textarea class="h7-in" rows="3" maxlength="200" style="width:100%;min-height:88px" aria-label="朗读文字">欢迎来到这一站。先别急着找答案，看看四周。</textarea></div>
          <div class="group-foot">≤ 200 字</div>
          <div class="h7-pad" style="display:flex;gap:10px"><button class="btn secondary" data-h7="cue-try">${ic('play', 16)}<span>试听</span></button><button class="btn primary" data-busy data-busy-then='{"toast":"已保存旁白"}'>保存</button></div>
          ${c ? `<div class="h7-pad" style="padding-top:0"><button class="btn danger" data-dialog='${esc(JSON.stringify({ title: '删除「' + c.t + '」？', ok: '删除', danger: true, then: { toast: '已删除旁白' } }))}'>删除旁白</button></div>` : ''}</div>` };
      },
      note: () => ({ tall: true, html: `<h4>观察笔记</h4><div class="h7-sheet">
        <div class="h7-stn">${H.STATIONS.map((s, i) => `<button class="${i === 1 ? 'sel' : ''}" data-h7="chip">第 ${s.n} 站</button>`).join('')}</div>
        <div style="margin:14px 16px 0"><textarea class="h7-in" rows="4" maxlength="200" style="width:100%;min-height:110px" placeholder="例如：入口在背光一侧，下午偏暗" aria-label="笔记"></textarea></div>
        <div class="group-foot">只记公共场所 · 不写人名、车牌</div>
        <div class="h7-pad"><button class="btn primary" data-busy data-busy-then='{"toast":"已保存笔记"}'>保存</button></div></div>` }),
      scan: () => ({ cover: true, html: `<div class="h7d-cam" data-h7-cam>
        <div class="h7d-vf">${H.silent('相机取景 · 占位')}
          <button class="h7d-sign" style="left:14%;top:26%" data-h7="sign" data-ok="1">旧 邮 局</button>
          <button class="h7d-sign" style="left:52%;top:52%" data-h7="sign" data-ok="0">营业时间 9:00</button>
          <button class="h7d-sign" style="left:22%;top:70%" data-h7="sign" data-ok="0">请勿停车</button>
        </div>
        <p class="h7d-camtip">点按画面中的标牌文字进行对照</p>
        <div class="h7d-camres" data-h7-camres hidden></div>
        <div class="h7-pad"><button class="btn secondary" data-close>关闭相机</button></div>
        <div class="h7-hint" style="text-align:center"><span class="num" data-h7-camt>25</span> 秒后自动关闭</div></div>` }),
    },
    bind: (root, ctx) => {
      const state = ctx.state;
      root.addEventListener('click', (e) => { const r = e.target.closest('[data-cue]'); if (r) H.cue = r.dataset.cue; else if (e.target.closest('[data-sheet="cue"]')) H.cue = null; }, true);
      if (state === 'scanning') setTimeout(() => { if (root.isConnected) P.openSheet('scan', false, true); }, 400);
      // role segmented: non-guide roles have a fixed focus, so the 追问 field and preference row hide (StudioDirector)
      const role = root.querySelector('[data-h7-role]');
      if (role) role.addEventListener('click', (e) => { const b = e.target.closest('button[data-p]'); if (!b) return; const guide = b.dataset.p === '0'; ['[data-h7-ask]', '[data-h7-pref]'].forEach((s) => { const n = root.querySelector(s); if (n) n.hidden = !guide; }); });
      const chips = root.querySelector('[data-h7-chips]');
      if (chips) chips.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; chips.querySelectorAll('button').forEach((x) => x.classList.toggle('sel', x === b)); const ask = root.querySelector('[data-h7-ask]'); if (ask) ask.hidden = b !== chips.firstElementChild; });
      // 朗读这段话 / 停止朗读 (silent placeholder)
      const say = root.querySelector('[data-h7d="say"]');
      if (say) say.addEventListener('click', () => { const w = root.querySelector('[data-h7-say]'); const on = w.hidden; w.hidden = !on; say.querySelector('span').textContent = on ? '停止朗读' : '朗读这段话'; });
      // push-to-talk
      const ptt = root.querySelector('[data-h7-ptt]');
      const q = root.querySelector('[data-h7-q]');
      const live = root.querySelector('[data-h7-live]');
      const msg = root.querySelector('[data-h7-msg]');
      const count = root.querySelector('[data-h7-count]');
      if (!ptt) return;
      const WORDS = '告示栏上最新的那张是谁贴的';
      let on = false; let timer = null; let n = 0;
      const show = (m) => { msg.hidden = !m; msg.textContent = m || ''; };
      const stop = (auto) => {
        if (!on) return;
        on = false; clearInterval(timer);
        ptt.classList.remove('on'); root.querySelector('.h7d-ask').classList.remove('on');
        live.hidden = true; q.disabled = false;
        show(auto ? '已到 12 秒上限。请核对文字，再决定是否追问。' : '听写已停止。请核对文字，再决定是否追问。');
      };
      const start = () => {
        if (state === 'mic-denied') { show('未获得许可，仍可键入问题。'); P.toast('麦克风未授权'); return; }
        if (!H.dictOK && state !== 'listening') { P.openDialog(DICT_DLG); return; }
        on = true; n = 0; q.value = ''; q.disabled = true;
        ptt.classList.add('on'); root.querySelector('.h7d-ask').classList.add('on');
        live.hidden = false; show('正在听 · 松开结束'); P.haptic && P.haptic('light');
        let left = 12; count.textContent = left;
        timer = H.alive(root, () => {
          n += 1; q.value = WORDS.slice(0, Math.min(WORDS.length, n * 2));
          if (n % 4 === 0) { left -= 1; count.textContent = left; }
          if (left <= 0) stop(true);
        }, 250);
      };
      ptt.addEventListener('pointerdown', (e) => { e.preventDefault(); start(); });
      ['pointerup', 'pointerleave', 'pointercancel'].forEach((ev) => ptt.addEventListener(ev, () => stop(false)));
      ptt.addEventListener('keydown', (e) => { if (e.key === ' ' || e.key === 'Enter') { e.preventDefault(); if (!on) start(); } });
      ptt.addEventListener('keyup', (e) => { if (e.key === ' ' || e.key === 'Enter') stop(false); });
      if (state === 'listening') {
        H.dictOK = true; on = true; let left = 12; n = 3;
        timer = H.alive(root, () => { n += 1; q.value = WORDS.slice(0, Math.min(WORDS.length, n * 2)); if (n % 4 === 0) { left -= 1; count.textContent = left; } if (left <= 0) stop(true); }, 250);
      }
    },
  });

  // delegated: sheet chips, stepper, cue try, sign scan, dictation consent
  let camT = null;
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-h7]');
    if (!t) return;
    const a = t.dataset.h7;
    if (a === 'chip') t.parentNode.querySelectorAll('button').forEach((x) => x.classList.toggle('sel', x === t));
    else if (a === 'step') { const v = t.parentNode.querySelector('[data-v]'); const n = Math.max(0, Math.min(30, parseInt(v.textContent, 10) + +t.dataset.d)); v.textContent = n + ' 分钟'; }
    else if (a === 'cue-try') { const sp = t.querySelector('span'); const on = sp.textContent === '试听'; sp.textContent = on ? '停止' : '试听'; t.firstElementChild.outerHTML = ic(on ? 'h7-stop' : 'play', 16); }
    else if (a === 'dict-ok') H.dictOK = true;
    else if (a === 'sign') {
      const res = document.querySelector('[data-h7-camres]');
      const ok = t.dataset.ok === '1';
      const line = ok ? '字样与地标相符，仍需自行观察。这不能证明到访。' : '未匹配到地标字样，请手动对照或查档。';
      res.hidden = false; res.className = 'h7d-camres h7-fade-in ' + (ok ? 'ok' : 'warn'); res.textContent = line;
      clearInterval(camT);
      setTimeout(() => {
        P.closeOverlays();
        document.querySelectorAll('#stack .screen[data-page="studio-director"] [data-h7-res]').forEach((r) => { r.hidden = false; r.innerHTML = H.banner(ok ? 'ok' : 'warn', ok ? 'check' : 'info', line); });
      }, 1400);
    }
  });
  new MutationObserver(() => {
    const c = document.querySelector('.sheet.on [data-h7-cam]');
    if (c && !c.dataset.go) {
      c.dataset.go = '1'; let n = 25; clearInterval(camT);
      camT = setInterval(() => { if (!c.isConnected) { clearInterval(camT); return; } n -= 1; const el = c.querySelector('[data-h7-camt]'); if (el) el.textContent = n; if (n <= 0) { clearInterval(camT); P.closeOverlays(); P.toast('相机已自动关闭'); } }, 1000);
    }
  }).observe(document.documentElement, { subtree: true, childList: true });

  if (!document.getElementById('h7d-style')) {
    const st = document.createElement('style');
    st.id = 'h7d-style';
    st.textContent = `
.h7d-ask{display:flex;align-items:center;gap:10px;margin:0 16px}
.h7d-ask .field{flex:1;min-width:0}
.h7d-ptt{flex:0 0 auto;width:52px;height:52px;border-radius:26px;border:0;display:grid;place-items:center;background:var(--raised);color:var(--ink);cursor:pointer;touch-action:none;transition:transform .25s var(--spring),background .2s}
.h7d-ptt.on{transform:scale(1.14);background:var(--accent,#FF6F61);color:#fff;box-shadow:0 0 0 8px rgba(255,111,97,.18)}
.h7d-ptt[disabled]{opacity:.4;pointer-events:none}
.h7d-live{display:flex;align-items:center;gap:10px;margin:10px 16px 0;padding:8px 14px;border-radius:14px;background:var(--elev);color:var(--accent,#FF6F61);font:600 15px var(--sys)}
.h7d-lv{flex:1;height:22px}
.h7d-say{height:28px;margin-top:12px;color:var(--ink2)}
.h7d-res{margin-top:0}
.h7d-cam{padding:56px 0 20px}
.h7d-vf{position:relative;margin:0 16px;height:420px;border-radius:24px;overflow:hidden}
.h7d-vf .h7-silent span{left:auto;right:12px}
.h7d-sign{position:absolute;padding:8px 12px;border-radius:8px;border:1.5px solid rgba(255,214,10,.9);background:rgba(255,214,10,.14);color:#fff;font:600 15px var(--sys);cursor:pointer;transition:transform .2s var(--spring)}
.h7d-sign:active{transform:scale(.94)}
.h7d-camtip{margin:14px 16px 0;text-align:center;color:var(--ink2);font:400 15px var(--sys)}
.h7d-camres{margin:12px 16px 0;padding:12px 14px;border-radius:16px;font:500 15px/21px var(--sys)}
.h7d-camres.ok{background:rgba(95,194,164,.14);color:var(--green)}
.h7d-camres.warn{background:rgba(255,159,10,.14);color:#FFB340}
`;
    document.head.appendChild(st);
  }
})(window.Proto);
