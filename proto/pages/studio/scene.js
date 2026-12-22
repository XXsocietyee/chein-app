/* studio-scene · 场景编辑 — one scene of the story: game · prompt · items · payoff · route · hint · clueA · clueB · echo.
   Based on App/LocalStoryStudio.swift (Scene, Game, Route, Echo, scene issues, routeIssue), App/StudioSchema.swift
   (the nine required keys; v2 = 带选择回应), App/StudioKitEditor.swift (StudioSceneEditorState: unapplied changes,
   exit back / switch game, 场景设置已发生变化 → 重新载入). */
(function (P) {
  'use strict';
  const ST = P.studio; const esc = P.esc; const I = P.icon; const ui = P.ui;
  const LIM = 4096;

  const itemsLabel = (g) => ({ quiz: '选项 · 每行一项', order: '按正确顺序 · 每行一项', find: '可找的物品 · 每行一项', scratch: '刮开的内容', fork: '两条路线的选项 · 两行', shake: '动作说明' }[g] || '');
  const sceneFor = (state, params) => {
    let s = ST.byId(params.id) || ST.story.scenes[0];
    if (state === 'fork') s = ST.story.scenes.find((x) => x.game === 'fork') || s;
    if (state === 'echo') s = ST.story.scenes.find((x) => x.echo) || s;
    if (state === 'error' && s && !ST.sceneIssues(s).length) { s = Object.assign({}, s, { payoff: '', items: s.game === 'quiz' || s.game === 'find' || s.game === 'order' ? '三点\n三点' : s.items }); s.__clone = true; }
    return s;
  };
  const fieldOf = (m) => /剧情和/.test(m) ? ['prompt', 'payoff'] : /剧情/.test(m) ? ['prompt'] : /回应的来源|两段不同|选择回应/.test(m) ? ['echo'] : /回应/.test(m) ? ['payoff'] : /选项|分支需要|刮开/.test(m) ? ['items'] : /线索/.test(m) ? ['clue'] : /错支|前置/.test(m) ? ['route'] : /玩法|场景互动/.test(m) ? ['type'] : ['other'];

  const area = (key, label, val, o) => {
    const err = (o.errs[key] || [])[0];
    return `<div class="studio-field${err ? ' err' : ''}${o.ro ? ' ro' : ''}"><label>${esc(label)}<span class="cnt" data-cnt="${key}">${String(val || '').length}/${o.max || LIM}</span></label>${o.one ? `<input data-sti="sf" data-k="${key}" maxlength="${o.max || LIM}" value="${esc(val || '')}" placeholder="${esc(o.ph || '')}">` : `<textarea data-sti="sf" data-k="${key}" maxlength="${o.max || LIM}" placeholder="${esc(o.ph || '')}">${esc(val || '')}</textarea>`}${err ? `<div class="msg">${esc(err)}</div>` : ''}</div>`;
  };

  P.page({
    id: 'studio-scene', title: '场景编辑', area: '主题工作室', route: null,
    states: ['normal', 'error', 'dirty', 'saved', 'conflict', 'fork', 'echo', 'readonly', 'loading', 'missing', 'offline'],
    nav: (ctx) => {
      if (['loading', 'missing'].includes(ctx.state)) return { title: '' };
      if (ctx.state === 'readonly') return { title: '' };
      return { title: '', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [
        { t: '预览本场', sheet: 'preview' },
        { t: '复制这一场', sta: 'dupScene' },
        { t: '在路线图中查看', push: 'studio-branch' },
        { t: '删除这一场', destructive: true, dialog: { title: '删除这一场？', msg: '删除后不能恢复', ok: '删除', danger: true, then: { sta: 'delThis' } } },
      ] } } }] };
    },
    sheets: {
      games: (ctx) => { const s = sceneFor(ctx.state, ctx.params); return { title: '玩法类型', html: `<div class="group">${ST.GAMES.map((g) => `<div class="cell icon" data-sta="pickGame" data-g="${g.k}">${ST.gameIc(g.k)}<div class="tx"><b>${esc(g.t)}</b></div>${g.k === s.game ? `<span style="color:var(--accent)">${I('check', 18)}</span>` : ''}</div>`).join('')}</div><div style="height:24px"></div>` }; },
      fields: (ctx) => { const s = sceneFor(ctx.state, ctx.params); return { title: '场景互动', html: `<div class="group">${ST.FIELDS.map((f) => `<div class="cell" data-sta="pickField" data-f="${f.k}"><div class="tx"><b>${esc(f.t)}</b></div>${f.k === s.items ? `<span style="color:var(--accent)">${I('check', 18)}</span>` : ''}</div>`).join('')}</div><div style="height:24px"></div>` }; },
      echoSrc: (ctx) => { const s = sceneFor(ctx.state, ctx.params); const i = ST.story.scenes.indexOf(s); const forks = ST.story.scenes.slice(0, Math.max(0, i)).filter((x) => x.game === 'fork'); return `${ui.sheetHead('回应哪一次选择', false)}${forks.length ? `<div class="group">${forks.map((f) => `<div class="cell" data-sta="pickEcho" data-src="${f.id}"><div class="tx"><b>第 ${ST.indexOf(f.id) + 1} 场 · 分支选择</b><span>${esc(ST.lines(f.items).join(' / '))}</span></div>${s.echo && s.echo.source === f.id ? `<span style="color:var(--accent)">${I('check', 18)}</span>` : ''}</div>`).join('')}</div>` : ui.empty({ icon: 'st-branch', title: '前面没有分支选择', detail: '先在这一场之前放置分支选择' })}<div style="height:20px"></div>`; },
      preview: (ctx) => { const s = sceneFor(ctx.state, ctx.params); const opts = ST.lines(s.items); return { title: '预览本场', tall: true, html: `<div class="studio-pv"><div class="k"><span>第 ${ST.story.scenes.indexOf(s) + 1} 场 · ${esc(ST.game(s.game).t)}</span>${ST.routePill(s.route)}</div><h5>${esc(s.prompt || '（剧情未填写）')}</h5>${['quiz', 'order', 'find', 'fork'].includes(s.game) ? opts.map((o, i) => `<button class="opt" data-sta="pvPick"><span class="n">${i + 1}</span>${esc(o)}</button>`).join('') : s.game === 'kit' ? `<button class="btn secondary go" data-push="studio-kit" data-params='${JSON.stringify({ id: s.id })}'>打开玩法编辑</button>` : `<div class="note">${esc(ST.game(s.game).t)}${s.game === 'field' ? ' · ' + esc(ST.fieldT(s.items)) : ''}</div>`}<button class="btn primary go" data-sta="pvDone">完成</button><div class="note" data-pv-out hidden>${esc(s.payoff || '（完成后的回应未填写）')}</div></div><div style="height:24px"></div>` }; },
    },
    render: ({ state, params }) => {
      if (state === 'loading') return `<div class="lt">场景编辑</div>${ui.skeleton('detail')}`;
      const s = sceneFor(state, params || {});
      if (state === 'missing' || !s) return `<div class="lt">场景编辑</div>${ui.empty({ icon: 'warn', title: '这一场已被删除', detail: '草稿已更新，请重新选择场景', action: { label: '返回故事', on: { back: '' } } })}`;
      const n = ST.indexOf(s.id) + 1;
      const ro = state === 'readonly';
      const issues = state === 'error' ? ST.sceneIssues(s) : [];
      const errs = {}; issues.forEach((m) => fieldOf(m).forEach((k) => { (errs[k] = errs[k] || []).push(m); }));
      const o = { errs, ro };
      const g = ST.game(s.game);
      const canEcho = s.route === 'both' && s.game !== 'fork';
      const earlierFork = ST.story.scenes.slice(0, ST.indexOf(s.id)).some((x) => x.game === 'fork');
      const status = state === 'conflict' ? `<div class="studio-banner bad">${I('warn', 18)}<div class="tx"><b>场景设置已发生变化</b><span>另一处编辑已保存，请重新载入后再编辑</span></div></div><div class="pad" style="margin-top:10px"><button class="btn secondary" data-dialog='{"title":"重新载入当前场景？","msg":"未保存的修改会丢失","ok":"重新载入","then":{"state":"normal"}}'>重新载入场景设置</button></div>`
        : state === 'dirty' ? `<div class="studio-banner warn">${I('pencil', 18)}<div class="tx"><b>有未保存的修改</b></div></div>`
          : state === 'saved' ? `<div class="studio-banner ok">${I('check', 18)}<div class="tx"><b>已保存</b></div></div>`
            : state === 'readonly' ? `<div class="studio-banner warn">${I('clock', 18)}<div class="tx"><b>审核中 · 只能查看</b></div></div>`
              : issues.length ? `<div class="studio-banner bad">${I('warn', 18)}<div class="tx"><b>${issues.length} 项需要修改</b><span>${esc(issues[0])}</span></div></div>` : '';
      let typeRows = `<div class="cell${errs.type ? ' destructive' : ''}" data-sheet="games"><span class="ic">${I(g.ic, 18)}</span><div class="tx"><b>玩法类型</b></div><span class="val">${esc(g.t)}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
      if (s.game === 'kit') typeRows += `<div class="cell" data-push="studio-kit" data-params='${JSON.stringify({ id: s.id })}'${ST.KITS[s.items] ? '' : ' data-pstate="empty"'}><span class="ic">${I('st-grid', 18)}</span><div class="tx"><b>互动玩法</b>${errs.type ? `<span style="color:var(--red)">${esc(errs.type[0])}</span>` : ''}</div><span class="val">${esc(ST.KITS[s.items] ? ST.KITS[s.items].t : '请选择')}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
      if (s.game === 'field') {
        typeRows += `<div class="cell" data-sheet="fields"><span class="ic">${I('pin', 18)}</span><div class="tx"><b>场景互动</b></div><span class="val">${esc(ST.fieldT(s.items))}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
        if (s.items === 'site') typeRows += `<div class="cell" data-push="studio-site-puzzle" data-params='${JSON.stringify({ id: s.id })}'><span class="ic">${I('map', 18)}</span><div class="tx"><b>实地谜题</b><span>${esc(s.clueA || '未填写地标')}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`;
      }
      const routeSeg = `<div class="studio-rseg" role="tablist">${ST.ROUTES.map((r) => `<button class="${r.k === s.route ? 'sel' : ''}" data-sta="route" data-r="${r.k}"${(s.game === 'fork' && r.k !== 'both') || ro || (r.k !== 'both' && !earlierFork) ? ' disabled' : ''}>${r.t}</button>`).join('')}</div>`;
      const routeCap = errs.route ? `<div class="studio-cap bad">${esc(errs.route[0])}</div>` : `<div class="studio-cap">${s.game === 'fork' ? '分支选择只能放在共同路线' : earlierFork ? '路线一 / 路线二 只在对应选择后出现' : '要先放置分支选择'}</div>`;
      const body = ['kit', 'field', 'partners'].includes(s.game) ? '' : area('items', itemsLabel(s.game), s.items, Object.assign({ ph: s.game === 'fork' ? '路线一的选项\n路线二的选项' : '每行一项' }, o));
      const clues = s.game === 'partners' ? `${area('clueA', '玩家一的线索', s.clueA, Object.assign({ one: true, max: 300 }, { errs: { clueA: errs.clue }, ro }))}${area('clueB', '玩家二的线索', s.clueB, Object.assign({ one: true, max: 300 }, { errs: { clueB: errs.clue }, ro }))}` : '';
      const echoOn = !!s.echo;
      const echo = `<div class="studio-sec">选择回应</div><div class="group"><div class="cell"><div class="tx"><b>按之前的选择回应</b></div><button class="toggle${echoOn ? ' on' : ''}" data-sta="echoToggle" aria-label="按之前的选择回应"${canEcho && !ro ? '' : ' disabled style="opacity:.35"'}></button></div>${echoOn ? `<div class="cell" data-sheet="echoSrc"><div class="tx"><b>来源</b></div><span class="val">${s.echo.source && ST.byId(s.echo.source) ? '第 ' + (ST.indexOf(s.echo.source) + 1) + ' 场' : '请选择'}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>` : ''}</div>
        ${echoOn ? `<div style="height:10px"></div>${area('echo1', '选了路线一时', s.echo.first, { one: true, max: 300, errs: { echo1: errs.echo }, ro, ph: '一行回应' })}${area('echo2', '选了路线二时', s.echo.second, { one: true, max: 300, errs: {}, ro, ph: '一行回应' })}` : `<div class="studio-cap">${canEcho ? '让后面的共同场景根据玩家的分支选择说不同的话' : '选择回应只能放在共同的非分支场景'}</div>`}`;
      return `<div class="studio"><div class="lt">第 ${n} 场</div>
        <div class="studio-hd">${esc(g.t)}<i class="dot"></i>${ST.routePill(s.route)}${s.echo ? '<i class="dot"></i>带选择回应' : ''}</div>
        ${state === 'offline' ? ST.offline() : ''}${status}
        <div class="studio-sec">玩法</div><div class="group">${typeRows}</div>
        <div class="studio-sec">路线</div>${routeSeg}${routeCap}
        <div class="studio-sec">内容</div>
        ${area('prompt', '剧情', s.prompt, Object.assign({ ph: '玩家到这一场时读到的文字' }, o))}
        ${body ? '<div style="height:10px"></div>' + body : ''}${clues ? '<div style="height:10px"></div>' + clues : ''}
        <div style="height:10px"></div>${area('payoff', '完成后的回应', s.payoff, Object.assign({ ph: '完成这一场之后出现的文字' }, o))}
        <div style="height:10px"></div>${area('hint', '提示', s.hint, Object.assign({ one: true, max: 300, ph: '可选' }, o))}
        ${echo}
        ${ro ? '' : `<div class="studio-dock"><button class="btn secondary" data-sheet="preview">${I('st-eye', 18)}预览</button><button class="btn primary" data-sta="saveScene">保存</button></div>`}
      </div>`;
    },
  });

  const cur = () => { const st = P.nav.stack(); const top = st[st.length - 1] || {}; return { s: sceneFor(top.state || 'normal', top.params || {}), state: top.state }; };
  ST.inp.sf = (el) => {
    const c = cur(); const s = c.s; const k = el.dataset.k; if (!s) return;
    if (k === 'echo1' && s.echo) s.echo.first = el.value; else if (k === 'echo2' && s.echo) s.echo.second = el.value; else s[k] = el.value;
    const cnt = el.closest('.studio-field').querySelector('[data-cnt]'); if (cnt) cnt.textContent = el.value.length + '/' + el.getAttribute('maxlength');
    el.closest('.studio-field').classList.remove('err');
  };
  Object.assign(ST.act, {
    route: (el) => { const s = cur().s; if (!s || el.disabled) return; s.route = el.dataset.r; if (s.route !== 'both' && s.echo) s.echo = null; ST.rerender(); },
    pickGame: (el) => {
      const s = cur().s; const g = el.dataset.g; if (!s || g === s.game) { P.closeOverlays(); return; }
      P.openDialog({ title: `切换到「${ST.game(g).t}」？`, msg: '选项和玩法设置会被清空', ok: '确认切换', then: { sta: 'doGame', g } });
    },
    doGame: (el) => { const s = cur().s; P.closeOverlays(); s.game = el.dataset.g; s.items = ''; s.clueA = ''; s.clueB = ''; if (s.game === 'fork') { s.route = 'both'; s.echo = null; } setTimeout(ST.rerender, 220); },
    pickField: (el) => { const s = cur().s; s.items = el.dataset.f; P.closeOverlays(); setTimeout(ST.rerender, 220); },
    echoToggle: (el) => { const s = cur().s; if (!s || el.disabled) return; if (s.echo) s.echo = null; else { const f = ST.story.scenes.slice(0, ST.indexOf(s.id)).filter((x) => x.game === 'fork').pop(); s.echo = { source: f ? f.id : '', first: '', second: '' }; } ST.rerender(); },
    pickEcho: (el) => { const s = cur().s; if (s.echo) s.echo.source = el.dataset.src; P.closeOverlays(); setTimeout(ST.rerender, 220); },
    saveScene: (el) => {
      const c = cur(); const iss = ST.sceneIssues(c.s);
      if (iss.length && !c.s.__clone) { P.nav.setState('error'); return; }
      if (c.s.__clone) { P.nav.setState('error'); return; }
      el.classList.add('busy'); el.textContent = '';
      setTimeout(() => { P.nav.setState('saved'); P.toast('已保存第 ' + (ST.indexOf(c.s.id) + 1) + ' 场'); }, 700);
    },
    dupScene: () => { const s = cur().s; P.closeOverlays(); const c = JSON.parse(JSON.stringify(s)); const n = ST.mk(s.game); Object.assign(c, { id: n.id, echo: null }); ST.story.scenes.splice(ST.indexOf(s.id) + 1, 0, c); P.toast('已复制为第 ' + (ST.indexOf(c.id) + 1) + ' 场'); },
    delThis: () => { const s = cur().s; P.closeOverlays(); const i = ST.indexOf(s.id); if (i >= 0) ST.story.scenes.splice(i, 1); P.toast('已删除第 ' + (i + 1) + ' 场'); setTimeout(() => P.nav.pop(), 200); },
    pvPick: (el) => { el.parentElement.querySelectorAll('.opt').forEach((b) => b.classList.toggle('sel', b === el)); },
    pvDone: (el) => { const out = el.parentElement.querySelector('[data-pv-out]'); if (out) out.hidden = false; el.textContent = '已完成'; el.disabled = true; },
  });
})(window.Proto);
