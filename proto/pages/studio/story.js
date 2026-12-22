/* studio-story · 故事编辑 — App/LocalStoryStudio.swift (StudioStory: title · style · scenes 1…128),
   App/StudioStoryFile.swift (import / export chein.studio/1 · /2, 512 KB .json, one "file invalid" error),
   App/StudioSchema.swift (format versions v1 / v2 and the 9-field scene shape). */
(function (P) {
  'use strict';
  const ST = P.studio; const esc = P.esc; const I = P.icon; const ui = P.ui;
  const MAX = 128;

  const fmt = (st) => (st.scenes.some((s) => s.echo) ? 'chein.studio/2' : 'chein.studio/1');
  const broken = () => { // the 'issues' state: the same story with three common authoring mistakes
    const st = JSON.parse(JSON.stringify(ST.story));
    if (st.scenes[1]) st.scenes[1].payoff = '';
    if (st.scenes[3]) st.scenes[3].items = '';
    if (st.scenes[5]) { st.scenes[5].route = 'first'; }
    return st;
  };
  const storyFor = (state) => (state === 'issues' ? broken() : ST.story);

  const row = (s, i, st, mode) => {
    const g = ST.game(s.game); const iss = ST.sceneIssues(s, st);
    const sub = s.game === 'kit' ? (ST.KITS[s.items] ? '玩法 · ' + ST.KITS[s.items].t : '未选择玩法') : s.game === 'field' ? '互动 · ' + ST.fieldT(s.items) : (s.prompt || '未填写剧情');
    if (mode === 'reorder') {
      return `<div class="studio-row" style="animation-delay:${i * 20}ms"><button class="del" data-sta="delScene" data-id="${s.id}" aria-label="删除第 ${i + 1} 场">${I('st-minus', 22)}</button><div class="tx"><b><em>${i + 1}</em>${esc(g.t)}${ST.routePill(s.route)}</b><span>${esc(sub)}</span></div><button class="mv" data-sta="mv" data-id="${s.id}" data-d="-1" aria-label="上移"${i === 0 ? ' disabled' : ''}>${I('st-up', 16)}</button><button class="mv" data-sta="mv" data-id="${s.id}" data-d="1" aria-label="下移"${i === st.scenes.length - 1 ? ' disabled' : ''}>${I('st-down', 16)}</button></div>`;
    }
    const ro = mode === 'review';
    return `<button class="studio-row" style="animation-delay:${i * 20}ms" data-push="studio-scene" data-params='${JSON.stringify({ id: s.id })}'${ro ? ' data-pstate="readonly"' : ''}>${ST.gameIc(s.game)}<div class="tx"><b><em>${i + 1}</em>${esc(g.t)}${ST.routePill(s.route)}${s.echo ? '<span class="studio-rt">回应</span>' : ''}</b><span>${esc(sub)}</span></div>${iss.length ? `<span class="warn" aria-label="${iss.length} 项问题">${I('warn', 18)}</span>` : ''}${I('chev', 14).replace('<svg', '<svg class="chev"')}</button>`;
  };

  P.page({
    id: 'studio-story', title: '故事编辑', area: '主题工作室', route: null,
    states: ['normal', 'issues', 'reorder', 'empty', 'loading', 'error', 'offline', 'no-permission', 'review', 'file-invalid', 'exported'],
    nav: (ctx) => {
      if (ctx.state === 'reorder') return { title: '调整顺序', right: [{ text: '完成', label: '完成', on: { state: 'normal' } }] };
      if (['loading', 'error', 'no-permission'].includes(ctx.state)) return { title: '' };
      return {
        title: '', right: [
          { icon: 'plus', label: '添加场景', on: ctx.state === 'review' ? { toast: '审核中，暂不能修改' } : { sheet: 'addScene' } },
          { icon: 'ellipsis', label: '更多', on: { asheet: { items: [
            { t: '剧情路线图', push: 'studio-branch' },
            { t: '调整顺序', state: 'reorder' },
            { t: '导入故事文件', sheet: 'importFile' },
            { t: '导出故事文件', sheet: 'exportFile' },
            { t: '载入样例故事', dialog: { title: '载入样例故事？', msg: '当前草稿会被样例替换', ok: '载入', danger: true, then: { sta: 'loadSample' } } },
          ] } } },
        ],
      };
    },
    sheets: {
      addScene: () => `${ui.sheetHead('添加场景', false)}<div class="studio-kgrid">${ST.GAMES.map((g) => `<button data-sta="addScene" data-g="${g.k}">${ST.gameIc(g.k, 16)}${esc(g.t)}</button>`).join('')}</div><div class="studio-cap" style="margin:12px 16px 16px">${ST.story.scenes.length} / ${MAX} 场</div>`,
      rename: () => `${ui.sheetHead('主题名称', ' data-sta="saveTitle"')}<div class="studio-field"><label>名称<span class="cnt" id="st-tc">${ST.story.title.length}/96</span></label><input id="st-title" maxlength="96" value="${esc(ST.story.title)}" data-sti="title" placeholder="给故事起个名字"></div><div class="pad" style="margin-top:16px"><button class="btn primary" data-sta="saveTitle">保存</button></div>`,
      issues: (ctx) => {
        const list = ST.storyIssues(storyFor(ctx.state));
        return { html: ui.sheetHead(list.length ? list.length + ' 项需要修改' : '检查结果', false) + (list.length ? `<div class="group">${list.map((x) => `<div class="cell" ${x.id ? `data-push="studio-scene" data-params='${JSON.stringify({ id: x.id })}' data-pstate="error"` : 'data-close'}><span class="ic" style="color:var(--orange)">${I('warn', 18)}</span><div class="tx"><b>${x.n ? '第 ' + x.n + ' 场' : '故事'}</b><span>${esc(x.m)}</span></div>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>`).join('')}</div><div style="height:24px"></div>` : ui.empty({ icon: 'check', title: '未发现结构冲突' })) };
      },
      importFile: () => `${ui.sheetHead('导入故事文件', false)}<div class="pad"><button class="btn primary" data-busy data-busy-then='{"toast":"已导入「旧邮局的信」· 8 场"}'>${I('st-in', 18)}从「文件」选择</button><div style="height:10px"></div><button class="btn secondary" data-state="file-invalid">模拟文件无法读取</button></div><div class="studio-cap" style="margin:14px 16px 16px">.json · 不超过 512 KB · chein.studio/1 或 /2</div>`,
      exportFile: (ctx) => {
        const st = storyFor(ctx.state); const n = ST.storyIssues(st).length;
        if (n) return { alert: { title: '暂不能导出', msg: `还有 ${n} 项需要修改`, ok: '查看问题', danger: false, then: { sheet: 'issues' } } };
        return `${ui.sheetHead('导出故事文件', false)}<div class="group"><div class="cell"><span class="ic">${I('plus-doc', 18)}</span><div class="tx"><b>${esc(st.title || '未命名')}.json</b><span>${fmt(st)} · ${st.scenes.length} 场</span></div></div></div><div class="pad" style="margin-top:16px"><button class="btn primary" data-busy data-busy-then='{"state":"exported"}'>${I('st-out', 18)}存储到「文件」</button><div style="height:10px"></div><button class="btn secondary" data-sheet="share">分享</button></div><div style="height:16px"></div>`;
      },
    },
    render: ({ state }) => {
      if (state === 'loading') return `<div class="lt">故事编辑</div>${ui.skeleton('list')}`;
      if (state === 'error') return `<div class="lt">故事编辑</div>${ui.error({ title: '草稿读取失败', detail: '本机草稿暂时无法打开' })}`;
      if (state === 'no-permission') return `<div class="lt">故事编辑</div>${ui.noPermission({ title: '暂无编辑权限', detail: '只有作者和协作者可以编辑这个故事' })}`;
      const st = state === 'empty' ? { title: '未命名故事', style: 'paper', scenes: [] } : storyFor(state);
      const iss = ST.storyIssues(st); const forks = st.scenes.filter((s) => s.game === 'fork').length;
      const mode = state === 'reorder' ? 'reorder' : state === 'review' ? 'review' : '';
      const banner = state === 'file-invalid'
        ? `<button class="studio-banner bad" data-sheet="importFile">${I('warn', 18)}<div class="tx"><b>文件无法读取</b><span>请选择 512 KB 以内、未被修改的 .json 故事文件</span></div></button>`
        : state === 'exported' ? `<button class="studio-banner ok" data-toast="已在「文件」中显示">${I('check', 18)}<div class="tx"><b>已导出 ${esc(st.title)}.json</b><span>${fmt(st)} · ${st.scenes.length} 场</span></div></button>`
          : state === 'review' ? `<div class="studio-banner warn">${I('clock', 18)}<div class="tx"><b>审核中</b><span>审核结束前只能查看</span></div></div>`
            : st.scenes.length ? (iss.length ? `<button class="studio-banner warn" data-sheet="issues">${I('warn', 18)}<div class="tx"><b>${iss.length} 项需要修改</b><span>${esc(iss[0].n ? '第 ' + iss[0].n + ' 场 · ' + iss[0].m : iss[0].m)}</span></div>${I('chev', 14)}</button>` : `<button class="studio-banner ok" data-sheet="issues">${I('check', 18)}<div class="tx"><b>未发现结构冲突</b><span>可以导出或进入试玩</span></div>${I('chev', 14)}</button>`) : '';
      const head = `<div class="lt">${esc(st.title || '未命名故事')}</div>
        <div class="studio-hd"><span>${st.scenes.length} 场</span><i class="dot"></i><span>${forks} 处分支</span><i class="dot"></i><span>${fmt(st)}</span></div>
        ${state === 'offline' ? ST.offline() : ''}${banner}`;
      const info = mode === 'reorder' ? '' : `<div class="studio-sec">故事</div><div class="group">
        ${ui.cell({ title: '主题名称', value: st.title || '未填写', on: mode === 'review' ? { toast: '审核中，暂不能修改' } : { sheet: 'rename' } })}
        <div class="cell" data-asheet='${JSON.stringify({ title: '风格', items: ST.STYLES.map((s) => ({ t: (s.k === st.style ? '✓ ' : '') + s.t, toast: '风格：' + s.t })) })}'><div class="tx"><b>风格</b></div><span class="val">${esc(ST.styleT(st.style))}</span>${I('chev', 14).replace('<svg', '<svg class="chev"')}</div>
        ${ui.cell({ title: '剧情路线图', value: forks ? forks + ' 处分叉' : '单线', on: { push: 'studio-branch' } })}
      </div>`;
      if (!st.scenes.length) {
        return `<div class="studio">${head}${info}<div class="studio-sec">场景 0 / ${MAX}</div>${ui.empty({ icon: 'plus-doc', title: '还没有场景', detail: '每个故事 1～128 场', action: { label: '添加第一场', on: { sheet: 'addScene' } } })}<div class="pad" style="margin-top:12px"><button class="btn secondary" data-sheet="importFile">导入故事文件</button></div></div>`;
      }
      return `<div class="studio">${head}${info}
        <div class="studio-sec"><span>场景 ${st.scenes.length} / ${MAX}</span>${mode ? '' : '<button data-state="reorder">调整顺序</button>'}</div>
        <div class="group studio-list">${st.scenes.map((s, i) => row(s, i, st, mode)).join('')}</div>
        ${mode === 'reorder' ? '<div class="studio-cap">分支选择之后的场景顺序决定两条路线各自经过哪些场</div>' : mode ? '' : `<div class="studio-dock"><button class="btn secondary" data-sheet="addScene">${I('plus', 18)}添加场景</button><button class="btn primary" data-sheet="exportFile">导出</button></div>`}
      </div>`;
    },
  });

  Object.assign(ST.act, {
    addScene: (el) => {
      if (ST.story.scenes.length >= MAX) { P.toast('最多 128 场'); return; }
      const s = ST.mk(el.dataset.g); ST.story.scenes.push(s); P.closeOverlays();
      setTimeout(() => P.nav.push('studio-scene', { id: s.id, fresh: 1 }), 260);
    },
    mv: (el) => {
      const a = ST.story.scenes; const i = ST.indexOf(el.dataset.id); const j = i + (+el.dataset.d);
      if (i < 0 || j < 0 || j >= a.length) return; const t = a[i]; a[i] = a[j]; a[j] = t; ST.rerender(); if (P.haptic) P.haptic('selection');
    },
    delScene: (el) => {
      const i = ST.indexOf(el.dataset.id); if (i < 0) return;
      P.openDialog({ title: `删除第 ${i + 1} 场？`, msg: '删除后不能恢复', ok: '删除', danger: true, then: { sta: 'doDelete', id: el.dataset.id } });
    },
    saveTitle: () => {
      const v = (document.getElementById('st-title') || {}).value || '';
      if (!v.trim()) { P.toast('请填写主题名称'); return; }
      ST.story.title = v.trim().slice(0, 96); P.closeOverlays(); setTimeout(ST.rerender, 260);
    },
  });
  ST.inp.title = (el) => { const c = document.getElementById('st-tc'); if (c) c.textContent = el.value.length + '/96'; };
  Object.assign(ST.act, {
    doDelete: (el) => { const i = ST.indexOf(el.dataset.id); P.closeOverlays(); if (i < 0) return; ST.story.scenes.splice(i, 1); P.toast('已删除第 ' + (i + 1) + ' 场'); setTimeout(ST.rerender, 200); },
    loadSample: () => { P.closeOverlays(); ST.reset(); P.toast('已载入样例'); setTimeout(() => P.nav.setState('normal'), 200); },
  });
})(window.Proto);
