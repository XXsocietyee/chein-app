/* studio · H7 · 声音试录 (studio-voice) — record a narration take, trim it, try it with a chosen voice, consent to store.
   No Swift yet: proposal for the owner's review. Mirrors the app's recording rules elsewhere (IMVoiceDevice: AAC mono,
   foreground only; StudioDirectorSpeech: a permission prompt never starts the microphone). Nothing is recorded or played
   in the prototype — the meter, waveform and voices are silent placeholders. */
(function (P) {
  'use strict';
  const H = P.h7;
  const esc = P.esc;
  const ic = P.icon;

  const VOICES = [
    { id: 'me', t: '我的声音', sub: '用你的录音' },
    { id: 'a', t: '声线 A · 温和', sub: '女声 · 语速适中' },
    { id: 'b', t: '声线 B · 沉稳', sub: '男声 · 语速偏慢' },
    { id: 'c', t: '声线 C · 明快', sub: '中性 · 语速偏快' },
  ];
  const LINE = '欢迎来到这一站。先别急着找答案，看看四周，再决定往哪走。';
  H.voice = H.voice || 'me';

  const voiceRow = (v, state) => {
    const off = state === 'offline' && v.id !== 'me';
    const need = v.id === 'me' && (state === 'empty' || state === 'mic-denied');
    return `<div class="h7-row" data-h7v="pick" data-v="${v.id}"${off ? ' aria-disabled="true" style="opacity:.5"' : ''}>
      <span class="h7v-rad${H.voice === v.id ? ' on' : ''}" aria-hidden="true"></span>
      <span class="tx"><b>${esc(v.t)}</b><span>${esc(off ? '未下载 · 联网后可用' : need ? '先录一条' : v.sub)}</span></span>
      <button class="h7-tbtn" aria-label="试听 ${esc(v.t)}" data-h7v="pre"${off || need ? ' disabled' : ''}>${ic('play', 18)}</button></div>`;
  };
  const takes = (state) => state === 'empty' || state === 'mic-denied' ? '' : `<div class="h7-card" style="margin-top:12px">${[['第 1 条', '0:08', false], ['第 2 条', '0:12', true]].concat(state === 'too-short' ? [['第 3 条', '0:00.6', false]] : []).map((t) => `<button class="h7-row slim" data-state="recorded" style="min-height:52px"><span class="tx"><b>${t[0]}</b><span class="num">${t[1]}${t[2] ? ' · 当前' : ''}</span></span>${t[2] ? `<span style="color:var(--accent,var(--link))">${ic('check', 18)}</span>` : `<span class="h7v-del" role="button" aria-label="删除 ${t[0]}" data-dialog='${esc(JSON.stringify({ title: '删除' + t[0] + '？', ok: '删除', danger: true, then: { toast: '已删除' } }))}'>${ic('trash', 16)}</span>`}</button>`).join('')}</div>`;

  const recorder = (state) => {
    const rec = state === 'recording';
    if (state === 'mic-denied') {
      return `<div class="h7-card h7-pad" style="text-align:center"><span class="h7-th au" style="width:56px;height:56px;margin:4px auto 10px;border-radius:28px">${ic('h7-micoff', 26)}</span><b style="display:block;font:600 17px var(--sysd)">麦克风权限已关闭</b><p class="muted small" style="margin:6px 0 14px">仍可选用预设声线</p><button class="btn primary" data-toast="已打开系统设置">去设置</button></div>`;
    }
    return `<div class="h7-card h7-pad h7v-rec${rec ? ' on' : ''}" data-h7-rec>
      <div class="h7v-lvl" data-h7-lvl>${H.bars(36, 11, rec ? 'live' : '')}</div>
      <div class="h7v-time num"><span data-h7-rt>${rec ? '0:03' : '0:00'}</span> / 1:00</div>
      <button class="h7v-btn${rec ? ' on' : ''}" aria-label="${rec ? '停止录音' : '开始录音'}" data-h7v="rec"><i></i></button>
      <div class="h7-hint" style="text-align:center;margin:10px 0 0" data-h7-rh>${rec ? '点按停止' : state === 'empty' ? '点按开始录第一条' : '点按开始录音 · 最长 1 分钟'}</div></div>`;
  };

  const trim = (state) => `<div class="h7-sec"><b>剪辑</b><span class="num" data-h7-range>0:01.2 – 0:10.4 · 9.2 秒</span></div>
    <div class="h7-card h7-pad"><div class="h7v-trim" data-h7-trim style="--a:10%;--b:86%"><div class="h7v-wv">${H.bars(56, 23, state === 'trying' ? 'live' : '')}</div><span class="h7v-mask l"></span><span class="h7v-mask r"></span><span class="h7v-hd" data-h="a" role="slider" aria-label="起点" tabindex="0"></span><span class="h7v-hd" data-h="b" role="slider" aria-label="终点" tabindex="0"></span><span class="h7v-ph" data-h7-ph></span></div>
      <div style="display:flex;gap:10px;margin-top:14px"><button class="btn secondary" data-h7v="playsel">${ic('play', 16)}<span>播放选段</span></button><button class="btn secondary" data-h7v="auto">${ic('h7-scissors', 16)}<span>去静音</span></button></div></div>`;

  const consent = () => `<div class="h7-sec"><b>保存我的录音</b></div>
    <div class="group">${P.ui.cell({ title: '保存录音用于本作品', toggle: true })}${P.ui.cell({ title: '允许用录音生成我的声线', toggle: false })}</div>
    <div class="group-foot">生成的声线只用于你自己的作品</div>
    <div class="group-title">保存期限</div>${P.ui.seg(['作品下架时删除', '30 天', '一直保留'], 0, null, 'segmented')}
    <div class="group" style="margin-top:14px">${P.ui.cell({ icon: 'h7-shield', title: '录音与声线说明', on: { sheet: 'terms' } })}${P.ui.cell({ icon: 'trash', title: '随时在素材库删除', on: { push: 'studio-media' } })}</div>`;

  const dock = (state) => {
    if (state === 'consent') return `<button class="btn primary" data-state="saving">同意并保存</button><button class="btn secondary" data-state="recorded">暂不保存</button>`;
    if (state === 'saving') return `<button class="btn primary busy" disabled>保存中</button>`;
    if (state === 'saved') return `<button class="btn primary" data-back>完成</button>`;
    if (state === 'recording') return `<button class="btn primary" data-state="recorded">停止录音</button>`;
    if (state === 'empty' || state === 'mic-denied') return `<button class="btn primary" data-h7v="try">用所选声线试听</button>`;
    return `<button class="btn primary" data-state="consent">保存到本作品</button>`;
  };

  P.page({
    id: 'studio-voice',
    title: '声音试录',
    area: '主题工作室',
    route: null,
    parent: 'studio-director',
    states: ['normal', 'empty', 'recording', 'recorded', 'too-short', 'trying', 'consent', 'saving', 'saved', 'mic-denied', 'offline', 'error'],
    nav: { title: '声音试录' },
    render: ({ state, ui }) => {
      if (state === 'saved') {
        return `<div class="h7"><div class="h7-card h7-pad h7-fade-in" style="margin-top:20px;text-align:center"><span class="h7-th" style="width:64px;height:64px;margin:6px auto 12px;border-radius:32px;background:rgba(95,194,164,.16);color:var(--green)">${ic('check', 30)}</span>
          <b style="display:block;font:700 20px var(--sysd)">已保存</b><p class="muted" style="margin:6px 0 0">第 2 站 · 开场旁白 · 我的声音 · 0:09</p></div>
          <div class="h7-card" style="margin-top:12px"><button class="h7-row slim" data-push="studio-media"><span class="tx"><b>在素材库查看</b></span>${ic('chev', 14)}</button><button class="h7-row slim" data-push="studio-narrator"><span class="tx"><b>在旁白播放条试听</b></span>${ic('chev', 14)}</button></div>
          <div class="h7-dock">${dock(state)}</div></div>`;
      }
      let top = '';
      if (state === 'offline') top = ui.offline() + H.banner('', 'info', '录音先存本机，联网后上传');
      if (state === 'too-short') top = H.banner('warn', 'warn', '录音不足 1 秒，请重录', { t: '重录', on: { state: 'recording' } });
      if (state === 'error') top = H.banner('err', 'warn', '保存失败，录音仍在本机', { t: '重试', on: { state: 'saving' } });
      const showTrim = ['recorded', 'trying', 'consent', 'saving', 'error', 'normal', 'offline'].indexOf(state) >= 0;
      return `<div class="h7">${top}
        <div class="h7-card h7-pad" style="margin-top:14px"><div class="between"><span class="faint small">第 2 站 · 开场旁白</span><button class="link" style="border:0;background:none;color:var(--accent,var(--link));font:500 14px var(--sys);cursor:pointer" data-sheet="line">编辑</button></div>
          <p style="margin:8px 0 0;font:400 18px/27px var(--sys)" data-h7-line>${esc(LINE)}</p></div>
        ${state === 'consent' || state === 'saving' ? consent() : `
        <div class="h7-sec"><b>录音</b><span>${state === 'empty' || state === 'mic-denied' ? '0 条' : '2 条'}</span></div>${recorder(state)}${takes(state)}
        ${showTrim ? trim(state) : ''}
        <div class="h7-sec"><b>声线</b></div><div class="h7-card" data-h7-voices>${VOICES.map((v) => voiceRow(v, state)).join('')}</div>
        ${state === 'trying' ? `<div class="h7-card h7-pad h7-fade-in" style="margin-top:12px" data-h7-try><div class="between"><b style="font:600 15px var(--sys)">试听中 · ${esc((VOICES.filter((v) => v.id === H.voice)[0] || VOICES[0]).t)}</b><button class="h7-x" aria-label="停止试听" data-state="recorded">${ic('h7-stop', 12)}</button></div><div style="height:36px;margin-top:10px;color:var(--accent,#FF6F61)">${H.bars(40, 17, 'live')}</div><div class="h7-prog"><i data-h7-tp style="width:0"></i></div></div>` : ''}`}
        <div class="h7-dock">${['trying', 'recording', 'too-short', 'empty', 'mic-denied'].indexOf(state) >= 0 ? '' : state === 'consent' || state === 'saving' ? '' : `<button class="btn secondary" style="margin-bottom:10px" data-h7v="try">${ic('h7-speaker', 18)}用所选声线试听</button>`}${dock(state)}</div></div>`;
    },
    sheets: {
      line: () => ({ tall: true, html: `<h4>编辑台词</h4><div class="h7-sheet"><div style="margin:0 16px"><textarea class="h7-in" rows="4" maxlength="200" style="min-height:120px" aria-label="台词">${esc(LINE)}</textarea></div><div class="group-foot">≤ 200 字</div><div class="h7-pad"><button class="btn primary" data-close data-toast="已更新台词">完成</button></div></div>` }),
      terms: () => `<h4>录音与声线说明</h4><div class="h7-sheet"><div class="h7-card">${['只用于你自己的作品', '不用于其他作者或广告', '生成声线需单独同意', '删除录音会同时删除声线', '可随时撤回同意'].map((t) => `<div class="h7-kv"><span style="flex:0 0 22px;color:var(--green)">${ic('check', 16)}</span><b>${esc(t)}</b></div>`).join('')}</div><div class="h7-pad"><button class="btn primary" data-close>知道了</button></div></div>`,
    },
    bind: (root, ctx) => {
      const state = ctx.state;
      // voice pick + silent preview
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-h7v]');
        if (!b) return;
        const a = b.dataset.h7v;
        if (a === 'pre') {
          e.stopPropagation();
          const on = !b.classList.contains('on');
          root.querySelectorAll('[data-h7v="pre"]').forEach((x) => { x.classList.remove('on'); x.innerHTML = ic('play', 18); });
          if (on) { b.classList.add('on'); b.innerHTML = ic('h7-pause', 18); P.toast('试听中 · 静音占位'); }
        } else if (a === 'pick') {
          if (b.getAttribute('aria-disabled')) { P.toast('联网后可用'); return; }
          if (b.dataset.v === 'me' && (state === 'empty' || state === 'mic-denied')) { P.toast('先录一条'); return; }
          H.voice = b.dataset.v;
          root.querySelectorAll('.h7v-rad').forEach((r) => r.classList.toggle('on', r.closest('[data-v]') === b));
        } else if (a === 'try') {
          if (H.voice === 'me' && (state === 'empty' || state === 'mic-denied')) { P.toast('先录一条，或选预设声线'); return; }
          P.nav.setState('trying');
        } else if (a === 'rec') {
          if (state === 'recording') P.nav.setState('recorded'); else P.nav.setState('recording');
        } else if (a === 'auto') {
          const tr = root.querySelector('[data-h7-trim]'); tr.style.setProperty('--a', '14%'); tr.style.setProperty('--b', '80%'); label(); P.toast('已去掉首尾静音');
        } else if (a === 'playsel') {
          const sp = b.querySelector('span'); const on = sp.textContent === '播放选段'; sp.textContent = on ? '停止' : '播放选段'; b.firstElementChild.outerHTML = ic(on ? 'h7-stop' : 'play', 16);
          const w = root.querySelector('[data-h7-trim] .h7-bars'); if (w) w.classList.toggle('live', on);
          const ph = root.querySelector('[data-h7-ph]'); if (ph) ph.classList.toggle('run', on);
        }
      });
      // recording timer + auto-stop at 1:00 (prototype runs faster after 0:10)
      if (state === 'recording') {
        let s = 3;
        H.alive(root, () => { s += 1; const el = root.querySelector('[data-h7-rt]'); if (el) el.textContent = H.fmt(s); if (s >= 60) P.nav.setState('recorded'); }, s > 10 ? 200 : 1000);
      }
      if (state === 'saving') setTimeout(() => { if (root.isConnected) P.nav.setState('saved'); }, 1300);
      if (state === 'trying') {
        let p = 0;
        H.alive(root, () => { p = Math.min(100, p + 4); const el = root.querySelector('[data-h7-tp]'); if (el) el.style.width = p + '%'; if (p >= 100) P.nav.setState('recorded'); }, 200);
      }
      // trim handles (pointer drag, arrow keys)
      const tr = root.querySelector('[data-h7-trim]');
      const DUR = 12;
      const label = () => {
        if (!tr) return;
        const a = parseFloat(tr.style.getPropertyValue('--a')); const b = parseFloat(tr.style.getPropertyValue('--b'));
        const el = root.querySelector('[data-h7-range]');
        if (el) el.textContent = `${(a / 100 * DUR).toFixed(1)} – ${(b / 100 * DUR).toFixed(1)} 秒 · 共 ${((b - a) / 100 * DUR).toFixed(1)} 秒`;
      };
      if (!tr) return;
      label();
      const set = (h, pct) => {
        const a = parseFloat(tr.style.getPropertyValue('--a')); const b = parseFloat(tr.style.getPropertyValue('--b'));
        if (h === 'a') tr.style.setProperty('--a', Math.max(0, Math.min(b - 8, pct)) + '%');
        else tr.style.setProperty('--b', Math.min(100, Math.max(a + 8, pct)) + '%');
        label();
      };
      tr.querySelectorAll('.h7v-hd').forEach((hd) => {
        hd.addEventListener('pointerdown', (e) => {
          e.preventDefault(); hd.setPointerCapture && hd.setPointerCapture(e.pointerId); hd.classList.add('drag');
          const move = (ev) => { const r = tr.getBoundingClientRect(); set(hd.dataset.h, ((ev.clientX - r.left) / r.width) * 100); };
          const up = () => { hd.classList.remove('drag'); hd.removeEventListener('pointermove', move); hd.removeEventListener('pointerup', up); P.haptic && P.haptic('selection'); };
          hd.addEventListener('pointermove', move); hd.addEventListener('pointerup', up);
        });
        hd.addEventListener('keydown', (e) => { if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return; e.preventDefault(); const cur = parseFloat(tr.style.getPropertyValue('--' + hd.dataset.h)); set(hd.dataset.h, cur + (e.key === 'ArrowLeft' ? -2 : 2)); });
      });
    },
  });

  if (!document.getElementById('h7v-style')) {
    const st = document.createElement('style');
    st.id = 'h7v-style';
    st.textContent = `
.h7v-rad{flex:0 0 auto;width:22px;height:22px;border-radius:50%;box-shadow:inset 0 0 0 2px var(--strong);transition:box-shadow .25s var(--spring)}
.h7v-rad.on{box-shadow:inset 0 0 0 7px var(--accent,#FF6F61)}
.h7v-rec{text-align:center}
.h7v-lvl{height:44px;color:var(--ink3);opacity:.5;transition:opacity .2s,color .2s}
.h7v-rec.on .h7v-lvl{opacity:1;color:var(--accent,#FF6F61)}
.h7v-time{margin-top:10px;font:600 22px var(--sysd);color:var(--ink)}
.h7v-btn{position:relative;width:72px;height:72px;margin:12px auto 0;display:block;border-radius:50%;border:4px solid var(--ink);background:none;cursor:pointer}
.h7v-btn i{position:absolute;inset:6px;border-radius:50%;background:#FF453A;transition:inset .3s var(--spring),border-radius .3s var(--spring)}
.h7v-btn.on i{inset:20px;border-radius:6px}
.h7v-btn:active{transform:scale(.94)}
.h7v-del{display:grid;place-items:center;width:32px;height:32px;border-radius:16px;color:var(--ink3);cursor:pointer}
.h7v-trim{position:relative;height:72px;border-radius:12px;background:var(--raised);touch-action:none;user-select:none}
.h7v-wv{position:absolute;inset:10px 6px;color:var(--ink2)}
.h7v-mask{position:absolute;top:0;bottom:0;background:rgba(21,17,13,.66);pointer-events:none}
.h7v-mask.l{left:0;width:var(--a);border-radius:12px 0 0 12px}
.h7v-mask.r{right:0;width:calc(100% - var(--b));border-radius:0 12px 12px 0}
.h7v-hd{position:absolute;top:-4px;bottom:-4px;width:16px;margin-left:-8px;border-radius:6px;background:#FFD60A;cursor:ew-resize;box-shadow:0 2px 6px rgba(0,0,0,.4);transition:transform .2s var(--spring)}
.h7v-hd::after{content:"";position:absolute;left:7px;top:30%;bottom:30%;width:2px;border-radius:1px;background:rgba(0,0,0,.45)}
.h7v-hd[data-h="a"]{left:var(--a)}.h7v-hd[data-h="b"]{left:var(--b)}
.h7v-hd.drag{transform:scaleY(1.08)}
.h7v-ph{position:absolute;top:0;bottom:0;left:var(--a);width:2px;pointer-events:none;background:#fff;opacity:0}
.h7v-ph.run{opacity:1;animation:h7ph 4s linear infinite}
@keyframes h7ph{to{left:var(--b)}}
`;
    document.head.appendChild(st);
  }
})(window.Proto);
