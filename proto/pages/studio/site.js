/* studio-site-puzzle · 实地谜题 — a 场景互动 scene with items == "site": one public landmark line (clueA), archive
   evidence lines + a private final "答案：a|b" line (clueB). Two player routes: 实地 (on-site, only when the landmark
   allows a visit) and 查档 (indoor research). Answers are matched after normalising spaces, width and case.
   Based on App/StudioSitePuzzle.swift (landmark / evidence / answers parse, allowsVisit, validation messages, the
   rule that raw clueB is never shown to players) and App/LocalStoryStudio.swift (Scene.clueA / clueB). */
(function (P) {
  'use strict';
  const ST = P.studio; const esc = P.esc; const I = P.icon; const ui = P.ui;
  const BLOCK = /虚构|仅查档|待绑定|placeholder/i;
  const norm = (t) => String(t || '').replace(/[\uFF01-\uFF5E]/g, (c) => String.fromCharCode(c.charCodeAt(0) - 0xFEE0)).replace(/\s+/g, '').toLowerCase();
  const parse = (b) => {
    const ls = String(b || '').split('\n').map((x) => x.trim()).filter(Boolean);
    const last = ls[ls.length - 1] || ''; const m = last.match(/^答案[:：](.*)$/);
    return { evidence: m ? ls.slice(0, -1) : ls, answers: m ? m[1].split(/[|｜]/).map((x) => x.trim()).filter(Boolean) : [] };
  };
  const join = (p) => p.evidence.concat(p.answers.length ? ['答案：' + p.answers.join('|')] : []).join('\n');
  const T = { route: 'field', tried: null };

  const sceneFor = (state, params) => {
    let s = ST.byId(params.id) || ST.story.scenes.find((x) => x.game === 'field' && x.items === 'site');
    if (!s) s = { id: 'x', game: 'field', items: 'site', route: 'both', prompt: '', payoff: '', hint: '', clueA: '', clueB: '' };
    if (state === 'empty') return Object.assign({}, s, { clueA: '', clueB: '', __clone: true });
    if (state === 'indoor') return Object.assign({}, s, { clueA: '示例市 · 虚构的钟楼（仅查档）', __clone: true });
    if (state === 'error') return Object.assign({}, s, { clueA: '钟楼\n在广场边', clueB: '答案：1931', __clone: true });
    return s;
  };
  const issues = (s) => {
    const out = {}; const p = parse(s.clueB);
    if (!s.clueA.trim() || /\n/.test(s.clueA) || s.clueA.trim().length < 4) out.a = '请用一行填写城市和可搜索的公共地标';
    if (!p.evidence.length || !p.answers.length) out.b = '请先写闭场可用的档案证据，再在末行写「答案：…」。只写一行答案。';
    return out;
  };

  P.page({
    id: 'studio-site-puzzle', title: '实地谜题', area: '主题工作室', route: null,
    states: ['normal', 'empty', 'error', 'indoor', 'pass', 'fail', 'archive', 'readonly', 'loading', 'offline'],
    nav: (ctx) => ({ title: '', right: ['loading'].includes(ctx.state) ? [] : [{ icon: 'info', label: '说明', on: { dialog: { title: '实地谜题', msg: '本机试局用的钥匙，不证明玩家真的到过现场', ok: '知道了', cancel: false } } }] }),
    sheets: {
      addAns: () => `${ui.sheetHead('添加答案写法', ' data-sta="saveAns"')}<div class="studio-field"><label>写法</label><input id="st-ans" maxlength="80" placeholder="例如 一九三一"></div><div class="studio-cap" style="margin:8px 32px 0">空格、全角半角和大小写不影响核对</div><div class="pad" style="margin-top:16px"><button class="btn primary" data-sta="saveAns">添加</button></div><div style="height:16px"></div>`,
    },
    render: ({ state, params }) => {
      const head = '<div class="lt">实地谜题</div>';
      if (state === 'loading') return head + ui.skeleton('detail');
      const s = sceneFor(state, params || {}); const p = parse(s.clueB);
      const iss = state === 'error' ? issues(s) : {};
      const visit = !BLOCK.test(s.clueA) && !!s.clueA.trim();
      const ro = state === 'readonly';
      if (state === 'archive') T.route = 'archive'; else if (state === 'indoor') T.route = 'archive'; else if (['normal', 'pass', 'fail'].includes(state) && !T.touched) T.route = 'field';
      const route = !visit ? 'archive' : T.route;
      const tried = state === 'pass' ? { v: (p.answers[1] || p.answers[0] || ''), ok: true } : state === 'fail' ? { v: '1930', ok: false } : T.tried;
      const n = ST.indexOf(s.id) + 1;
      const evRows = p.evidence.map((e, i) => `<div class="studio-er"><span class="lab">证据 ${i + 1}</span><input value="${esc(e)}" data-sti="ev" data-i="${i}" maxlength="300"${ro ? ' readonly' : ''}><button class="ic del" data-sta="evDel" data-i="${i}" aria-label="删除"${ro ? ' disabled' : ''}>${I('st-minus', 20)}</button></div>`).join('');
      const card = `<div class="studio-pv"><div class="k"><span>玩家看到 · ${route === 'field' ? '实地' : '查档'}</span>${I('st-eye', 14)}</div>
        <h5>${esc(s.prompt || '这一场的剧情会显示在这里')}</h5>
        ${route === 'field' ? `<div class="opt" style="cursor:default">${I('pin', 16)}${esc(s.clueA || '地标未填写')}</div><div class="note">到现场找到答案，或改用查档</div>` : `${p.evidence.length ? p.evidence.map((e, i) => `<div class="opt" style="cursor:default"><span class="n">${i + 1}</span>${esc(e)}</div>`).join('') : '<div class="note">还没有档案证据</div>'}<div class="note">闭场时也能完成</div>`}
        <div class="studio-try"><input placeholder="输入答案" data-sti="tryIn" value="${esc(tried ? tried.v : '')}"><button class="btn primary" data-sta="tryGo">试答</button></div>
        ${tried ? `<div class="studio-verdict ${tried.ok ? 'ok' : 'bad'}">${tried.ok ? '对了 · ' + esc(s.payoff || '完成后的回应') : '还不对 · 再看看证据'}</div>` : ''}
      </div>`;
      return `<div class="studio">${head}<div class="studio-hd">第 ${n} 场 · 场景互动 · ${ST.routePill(s.route)}</div>
        ${state === 'offline' ? ST.offline() : ''}
        ${ro ? `<div class="studio-banner warn">${I('clock', 18)}<div class="tx"><b>审核中 · 只能查看</b></div></div>` : ''}
        ${!visit && s.clueA.trim() ? `<div class="studio-banner warn">${I('lock', 18)}<div class="tx"><b>只能查档</b><span>地标是虚构或待绑定的，玩家不会被引导到现场</span></div></div>` : ''}
        ${state === 'error' ? `<div class="studio-banner bad">${I('warn', 18)}<div class="tx"><b>${Object.keys(iss).length} 项需要修改</b></div></div>` : ''}
        <div class="studio-sec">公共地标</div>
        <div class="studio-field${iss.a ? ' err' : ''}${ro ? ' ro' : ''}"><label>城市 · 可搜索的公共地标</label><input value="${esc(s.clueA.replace(/\n/g, ' '))}" data-sti="siteA" maxlength="300" placeholder="例如 示例市 · 中央广场钟楼">${iss.a ? `<div class="msg">${esc(iss.a)}</div>` : ''}</div>
        <div class="studio-cap">公开 · 实地路线会显示这一行</div>
        <div class="studio-sec">档案证据</div>
        <div class="group${iss.b ? ' studio-field err' : ''}" style="${iss.b ? 'padding:0' : ''}">${evRows || '<div class="studio-er"><span class="faint small">还没有证据</span></div>'}<button class="studio-add" data-sta="evAdd"${ro || p.evidence.length >= 8 ? ' disabled' : ''}>${I('plus', 18)}添加一条证据</button></div>
        ${iss.b ? `<div class="studio-cap bad">${esc(iss.b)}</div>` : '<div class="studio-cap">闭场时玩家查档用的线索，一行一条</div>'}
        <div class="studio-sec">答案</div>
        <div class="group"><div class="studio-ans">${p.answers.map((a, i) => `<span class="studio-tag">${esc(a)}<button data-sta="ansDel" data-i="${i}" aria-label="删除 ${esc(a)}"${ro ? ' disabled' : ''}>${I('xmark', 12)}</button></span>`).join('')}<button class="studio-tag" data-sheet="addAns"${ro ? ' disabled' : ''} style="color:var(--accent)">${I('plus', 12)}添加写法</button></div></div>
        <div class="studio-lock">${I('lock', 12)}答案只用于核对，不会显示给玩家</div>
        <div class="studio-sec">试玩</div>
        <div class="studio-rseg" style="margin-bottom:12px"><button class="${route === 'field' ? 'sel' : ''}" data-sta="siteRoute" data-r="field"${visit ? '' : ' disabled'}>实地</button><button class="${route === 'archive' ? 'sel' : ''}" data-sta="siteRoute" data-r="archive">查档</button></div>
        ${card}
        ${ro ? '' : `<div class="studio-dock"><button class="btn primary" data-sta="siteSave">保存</button></div>`}
      </div>`;
    },
    bind: () => { T.tried = null; },
  });

  const cur = () => { const st = P.nav.stack(); const t = st[st.length - 1] || {}; return sceneFor(t.state || 'normal', t.params || {}); };
  const write = (s, p) => { s.clueB = join(p); };
  ST.inp.siteA = (el) => { cur().clueA = el.value; el.closest('.studio-field').classList.remove('err'); };
  ST.inp.ev = (el) => { const s = cur(); const p = parse(s.clueB); p.evidence[+el.dataset.i] = el.value; write(s, p); };
  ST.inp.tryIn = () => {};
  Object.assign(ST.act, {
    evAdd: () => { const s = cur(); const p = parse(s.clueB); p.evidence.push('新的证据'); write(s, p); ST.rerender(); setTimeout(() => { const a = document.querySelectorAll('#stack .screen:last-child [data-sti="ev"]'); const l = a[a.length - 1]; if (l) { l.focus(); l.select(); } }, 80); },
    evDel: (el) => { const s = cur(); const p = parse(s.clueB); p.evidence.splice(+el.dataset.i, 1); write(s, p); ST.rerender(); },
    ansDel: (el) => { const s = cur(); const p = parse(s.clueB); if (p.answers.length <= 1) { P.toast('至少保留一种写法'); return; } p.answers.splice(+el.dataset.i, 1); write(s, p); ST.rerender(); },
    saveAns: () => { const v = ((document.getElementById('st-ans') || {}).value || '').trim(); if (!v || /[|｜\n]/.test(v)) { P.toast('请填写一种写法，不能包含竖线'); return; } const s = cur(); const p = parse(s.clueB); if (p.answers.some((a) => norm(a) === norm(v))) { P.toast('这种写法已经有了'); return; } p.answers.push(v); write(s, p); P.closeOverlays(); setTimeout(ST.rerender, 240); },
    siteRoute: (el) => { if (el.disabled) return; T.route = el.dataset.r; T.touched = true; ST.rerender(); },
    tryGo: (el) => {
      const s = cur(); const p = parse(s.clueB); const inp = el.parentElement.querySelector('input'); const v = inp.value;
      if (!v.trim()) { P.toast('先输入一个答案'); return; }
      const ok = p.answers.some((a) => norm(a) === norm(v));
      const box = el.closest('.studio-pv'); let out = box.querySelector('.studio-verdict');
      if (!out) { out = document.createElement('div'); box.appendChild(out); }
      out.className = 'studio-verdict ' + (ok ? 'ok' : 'bad'); out.textContent = ok ? '对了 · ' + (s.payoff || '完成后的回应') : '还不对 · 再看看证据';
      if (P.haptic) P.haptic(ok ? 'success' : 'error');
    },
    siteSave: (el) => {
      const s = cur(); const iss = issues(s);
      if (Object.keys(iss).length) { P.nav.setState('error'); return; }
      el.classList.add('busy'); el.textContent = ''; setTimeout(() => { el.classList.remove('busy'); el.textContent = '保存'; P.toast('已保存第 ' + (ST.indexOf(s.id) + 1) + ' 场的实地谜题'); }, 700);
    },
  });
})(window.Proto);
