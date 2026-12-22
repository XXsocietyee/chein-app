/* studio · H8 · studio-crew-room (免费试玩房) + studio-crew-phrases (本队短句).
   Source: App/StudioCrewPhraseRoute.swift (list · suggest(text, requestId) · send(team, conversation, phraseId);
   6 built-ins; custom ≤ 40 chars; PENDING / APPROVED / REJECTED; ≤ 12 pending+approved, ≤ 6 rejected; a receipt is not
   proof the chat shows it), App/StudioCrewPhrasePanel.swift (confirm before 送审 and before 发送; 已通过 still needs its
   own send; 429 → 操作较快; 结果待核实 → retry with the same id), App/StudioRemotePreviewChannel.swift (mute per seat:
   hides only what the other seat sends, nothing is re-delivered; report reasons 刷屏 / 骚扰 / 不当互动, once per item).
   The room is the existing crew conversation — one timeline, phrases only (no free text). */
(function (P) {
  'use strict';
  const H = P.studioH8; const esc = P.esc; const I = P.icon;

  const MSG0 = () => [
    { k: 'sys', t: '小满 加入了小队 · 19:02' },
    { k: 'sys', t: `开局 · ${H.STORY}` },
    { k: 'in', id: 'm1', t: '对一下线索', at: '19:06' },
    { k: 'out', id: 'm2', t: '等我一下', at: '19:06', st: 'ok' },
    { k: 'sys', t: '第 2 场 · 合作题' },
    { k: 'disc', id: 'm3', t: '我倾向此项', opt: 2, at: '19:12' },
    { k: 'in', id: 'm4', t: '准备去下一站', at: '19:13' },
  ];
  const room = (state) => ({
    msgs: state === 'empty' ? [{ k: 'sys', t: '小队已创建 · 等 2 号席加入' }] : MSG0().concat(
      state === 'sending' ? [{ k: 'out', id: 'm5', t: '核对顺序', at: '19:14', st: 'sending' }]
        : state === 'unverified' ? [{ k: 'out', id: 'm5', t: '核对顺序', at: '19:14', st: 'unverified' }] : []),
    dnd: state === 'dnd', reported: state === 'reported' ? { m4: '骚扰 · 待处理' } : {},
    custom: H.CUSTOM0(), input: state === 'invalid-input' ? '加我微信细聊' : '',
  });
  H.room = () => H.peek('studio-crew-room', room);

  /* ---------- 免费试玩房 ---------- */
  const RSTATES = ['normal', 'empty', 'sending', 'unverified', 'dnd', 'reported', 'rate-limited', 'partner-offline', 'expired', 'loading', 'error', 'offline', 'permission-denied'];
  P.page({
    id: 'studio-crew-room', title: '免费试玩房', area: '主题工作室', route: null, parent: 'studio-crew',
    states: RSTATES,
    nav: ({ state }) => ({
      title: '免费试玩房',
      right: ['loading', 'error', 'permission-denied'].indexOf(state) >= 0 ? [] : [{ icon: 'people', label: '小队', on: { push: 'studio-crew', pstate: state === 'expired' ? 'expired' : 'normal' } }, {
        icon: 'ellipsis', label: '更多', on: { asheet: { items: [
          { t: '本队短句', push: 'studio-crew-phrases' }, { t: '我的角色页', push: 'studio-role' },
          { t: state === 'dnd' ? '解除对 2 号席的免打扰' : '对 2 号席免打扰', state: state === 'dnd' ? 'normal' : 'dnd' },
          { t: '刷新试玩房', busy: '', 'busy-then': { toast: '已核对本队和试玩房' } },
        ] } },
      }],
    }),
    sheets: { h8Phr: () => phraseSheet(), h8Report: () => reportSheet() },
    render: ({ state }) => {
      const S = H.store('studio-crew-room', state, room);
      if (state === 'loading') return `<div class="pad gap12" style="margin-top:8px">${'<div class="sk" style="height:40px;width:60%"></div><div class="sk" style="height:40px;width:50%;align-self:flex-end"></div>'.repeat(3)}</div>`;
      if (state === 'error') return P.ui.error({ title: '暂时无法核对本队和试玩房', detail: '未确认的短句不会自动重发' });
      if (state === 'permission-denied') return H.denied('不在这支小队', '只有本队 2 个席位可以进入');
      const mateOff = state === 'partner-offline'; const dead = state === 'expired';
      const head = `<div class="h8-ban" style="margin-bottom:10px">${H.av(H.ME, 26, { on: true })}${H.av(H.MATE, 26, mateOff ? { off: true } : { on: true })}<span><b>${esc(H.STORY)}</b> · ${mateOff ? '1 人在线' : '2 人在线'}</span>${H.pill('第 2 场', 'mute')}</div>`;
      const ban = state === 'offline' ? H.banner('offline') : mateOff ? H.banner('partner-offline') : dead ? H.banner('expired') : state === 'rate-limited' ? `<div class="h8-ban warn" role="status">${I('h8timer', 16)}<span><b>操作较快</b> · 请稍后再发</span></div>` : '';
      const list = S.msgs.map((m) => msg(m, S)).join('');
      const dndRow = S.dnd ? `<div class="h8-sys" style="display:flex;gap:8px;align-items:center">${I('h8moon', 12)}已对 2 号席免打扰<button type="button" class="h8-ban-b" style="height:24px;font-size:12px"${H.cb('roomDnd')}>解除</button></div>` : '';
      const dock = `<div class="h8-dock">
          <button type="button" class="h8-cmp"${dead || state === 'offline' ? ' disabled style="opacity:.45"' : ' data-sheet="h8Phr"'}>${I('h8bubble', 16)}${dead ? '试玩房已关闭' : '发送短句'}</button>
          <button type="button" class="h8-round" aria-label="候选讨论" data-push="studio-discuss"${dead ? ' disabled' : ''}>${I('star', 18)}</button>
          <button type="button" class="h8-round" aria-label="本局搭档" data-push="studio-companion"${dead ? ' disabled' : ''}>${I('h8area', 18)}</button></div>`;
      return `${ban}${head}<div class="h8-msgs" data-h8-msgs>${list}${dndRow}</div>${dock}`;
    },
    bind: (root, { state }) => {
      const S = H.store('studio-crew-room', state, room);
      const box = root.querySelector('[data-h8-msgs]'); if (box) setTimeout(() => { root.scrollTop = root.scrollHeight; }, 30);
      const pend = S.msgs.filter((m) => m.st === 'sending' && m.live);
      pend.forEach((m) => setTimeout(() => { if (!H.live(root)) return; m.st = state === 'unverified' ? 'unverified' : 'ok'; m.live = false; H.go(); if (m.st === 'ok') H.hap('success'); }, 1000));
    },
  });
  function msg(m, S) {
    if (m.k === 'sys') return `<div class="h8-sys">${esc(m.t)}</div>`;
    if ((m.k === 'in' || m.k === 'disc') && S.dnd) return '';
    if (m.k === 'disc') {
      return `<div class="h8-m"><span>${H.av(H.MATE, 28)}</span><div class="bd"><span class="who">小满 · 2 号席 · ${m.at}</span>
        <button type="button" class="h8-bub" data-push="studio-discuss"><span class="h8-kind">${I('star', 11)}候选讨论</span><br>${esc(m.t)} · 第 ${m.opt} 项「${esc(H.CANDIDATES[m.opt - 1])}」</button></div></div>`;
    }
    if (m.k === 'in') {
      const rep = S.reported[m.id];
      return `<div class="h8-m${m.fresh ? ' new' : ''}"><span>${H.av(H.MATE, 28)}</span><div class="bd"><span class="who">小满 · 2 号席 · ${m.at}</span>
        <button type="button" class="h8-bub"${rep ? ' data-toast="已提交举报 · 待处理"' : H.cb('roomMsgMenu', m.id)}>${esc(m.t)}</button>${rep ? `<span class="h8-tick warn">${I('flag', 10)}举报 · ${esc(rep)}</span>` : ''}</div></div>`;
    }
    const tick = m.st === 'sending' ? '<span class="h8-tick"><i class="sp"></i>发送中</span>'
      : m.st === 'unverified' ? `<span class="h8-tick warn">${I('warn', 10)}已收到回执 · 未在队聊核实<button type="button" class="h8-ban-b" style="height:22px;font-size:11px;margin-left:4px"${H.cb('roomVerify', m.id)}>核对</button></span>`
        : `<span class="h8-tick">${I('check', 10)}已核对</span>`;
    return `<div class="h8-m me${m.fresh ? ' new' : ''}"><div class="bd"><span class="who">${m.at}</span><span class="h8-bub" style="cursor:default">${esc(m.t)}</span>${tick}</div></div>`;
  }
  H.fn.roomDnd = () => { const S = H.room(); S.dnd = false; H.go('normal'); P.toast('已解除免打扰'); };
  H.fn.roomMsgMenu = (id) => {
    H.roomReportId = id;
    P.openActionSheet({ items: [{ t: '举报这条短句', destructive: true, sheet: 'h8Report' }, { t: '对 2 号席免打扰', state: 'dnd' }] });
  };
  H.fn.roomVerify = (id) => { const S = H.room(); const m = S.msgs.find((x) => x.id === id); if (m) m.st = 'ok'; H.go('normal'); P.toast('已在队聊核实'); };
  function reportSheet() {
    return { medium: true, html: `<div class="h8-sheet"><h4>举报这条短句</h4><div class="h8-gf" style="margin:0 16px 10px">每条限一次 · 选择原因即提交</div>
      <div class="h8-card">${['刷屏', '骚扰', '不当互动'].map((r) => H.ci({ t: r, cb: H.cb('roomReport', r) + ' data-close', chev: false })).join('')}</div></div>` };
  }
  H.fn.roomReport = (r) => { const S = H.room(); S.reported[H.roomReportId || 'm4'] = r + ' · 待处理'; H.go(); P.toast('已提交 · 待处理'); };

  /* ---------- phrase picker sheet (room composer) ---------- */
  function sendable(S) { return H.PHRASES.concat(S.custom.filter((c) => c.st === 'approved')); }
  function phraseSheet() {
    const S = H.room();
    return { medium: true, html: `<div class="h8-sheet"><div class="between" style="padding:0 16px 10px"><h4 style="margin:0">发送短句</h4><button type="button" class="btn secondary small" data-push="studio-crew-phrases">管理</button></div>
      <div class="h8-grid">${sendable(S).map((p) => `<button type="button" class="h8-ph"${H.cb('phrPick', p.id)}>${esc(p.t)}${p.st === 'approved' ? '<small>自定义</small>' : ''}</button>`).join('')}</div>
      <div class="h8-gf" style="margin:12px 16px 0">${S.custom.filter((c) => c.st === 'pending').length} 句待审核 · 通过后才能发送</div></div>` };
  }
  H.fn.phrPick = (id) => {
    const S = H.room(); const p = sendable(S).find((x) => x.id === id); if (!p) return;
    P.closeOverlays();
    setTimeout(() => H.confirm({ title: '发到本队？', msg: `「${p.t}」· 2 号席可在试玩房里看到`, ok: '发送', fn: 'phrSend', arg: id }), 260);
  };
  H.fn.phrSend = (id) => {
    const top = H.top();
    if (top.state === 'rate-limited') { H.hap('warning'); P.toast('操作较快，请稍后重试'); return; }
    const S = H.room(); const p = sendable(S).find((x) => x.id === id); if (!p) return;
    S.msgs.push({ k: 'out', id: 'n' + Date.now(), t: p.t, at: '刚刚', st: 'sending', live: true, fresh: true });
    if (top.id === 'studio-crew-room') H.go(); else { P.toast('已发到本队'); S.msgs[S.msgs.length - 1].st = 'ok'; }
  };

  /* ---------- 本队短句 ---------- */
  const PSTATES = ['normal', 'mine', 'submitting', 'pending-review', 'rejected', 'invalid-input', 'empty-custom', 'full', 'dnd', 'rate-limited', 'unverified', 'expired', 'loading', 'error', 'offline', 'permission-denied'];
  P.page({
    id: 'studio-crew-phrases', title: '本队短句', area: '主题工作室', route: null, parent: 'studio-crew-room',
    states: PSTATES,
    nav: { title: '本队短句', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '刷新短句与审核结果', busy: '', 'busy-then': { toast: '已刷新' } }, { t: '打开试玩房', push: 'studio-crew-room' }] } } }] },
    render: ({ state }) => {
      const R = H.room();
      const S = H.store('studio-crew-phrases', state, (st) => ({
        tab: ['mine', 'submitting', 'pending-review', 'rejected', 'invalid-input', 'empty-custom', 'full'].indexOf(st) >= 0 ? 1 : 0,
        input: st === 'invalid-input' ? '加我微信细聊' : st === 'submitting' ? '路口左转见' : '',
        custom: st === 'empty-custom' ? [] : st === 'pending-review' ? H.CUSTOM0().concat([{ id: 'c4', t: '路口左转见', st: 'pending', fresh: true }])
          : st === 'full' ? H.CUSTOM0().concat(Array.from({ length: 10 }, (_, i) => ({ id: 'x' + i, t: ['先看左边', '慢慢来', '这里人多', '换个方向', '再找找', '好的收到', '我看到了', '我们汇合', '先拍下来', '休息一下'][i], st: i % 3 ? 'approved' : 'pending' }))) : H.CUSTOM0(),
        dnd: st === 'dnd',
      }));
      R.custom = S.custom;
      if (state === 'loading') return H.skel();
      if (state === 'error') return P.ui.error({ title: '暂时无法核对本队和短句', detail: '请刷新后再操作' });
      if (state === 'permission-denied') return H.denied('不在这支小队', '只有本队成员可以发送短句');
      if (state === 'expired') return `${H.banner('expired')}` + P.ui.empty({ icon: 'h8bubble', title: '小队已到期', detail: '短句无法再发送', action: { label: '返回小队', on: { push: 'studio-crew', pstate: 'expired' } } });
      const ban = state === 'offline' ? H.banner('offline') : state === 'rate-limited' ? `<div class="h8-ban warn" role="status">${I('h8timer', 16)}<span><b>操作较快</b> · 请稍后重试</span></div>`
        : state === 'unverified' ? `<div class="h8-ban warn" role="status">${I('warn', 16)}<span><b>结果待核实</b> · 「核对顺序」</span><button type="button" class="h8-ban-b"${H.cb('phrRetry')}>核对并重试</button></div>` : '';
      const send = `<div class="h8-gt">内置</div><div class="h8-grid">${H.PHRASES.map((p) => phBtn(p, state)).join('')}</div>
        <div class="h8-gt">已通过的自定义</div>${S.custom.filter((c) => c.st === 'approved').length ? `<div class="h8-grid">${S.custom.filter((c) => c.st === 'approved').map((p) => phBtn(p, state)).join('')}</div>` : '<div class="h8-gf">还没有通过的自定义短句</div>'}
        <div class="h8-gt">本队免打扰</div><div class="h8-card">${H.ci({ ic: 'h8moon', t: '对 2 号席 小满 免打扰', s: '只隐藏对方发来的短句和互动', tg: S.dnd, cb: H.cb('phrDnd') })}</div>
        <div class="h8-gf">解除后不补发期间收到的内容 · 合作答题不受影响</div>`;
      const st = { approved: ['已通过', 'jade'], pending: ['待审核', 'gold'], rejected: ['未通过', 'red'] };
      const used = S.custom.filter((c) => c.st !== 'rejected').length;
      const full = used >= 12;
      const chk = H.checkPhrase(S.input);
      const err = state === 'invalid-input' || (S.input && !chk.ok && chk.why);
      const busy = state === 'submitting';
      const mine = `${S.custom.length ? `<div class="h8-card" style="margin-top:12px">${S.custom.map((c) => `<div class="h8-ci${c.fresh ? ' h8-new' : ''}" style="cursor:default"><span class="tx"><b>${esc(c.t)}</b>${c.why ? `<span>${esc(c.why)}</span>` : ''}</span>${H.pill(st[c.st][0], st[c.st][1])}
          <button type="button" class="h8-round" style="width:34px;height:34px" aria-label="更多" data-asheet='${esc(JSON.stringify({ items: [c.st === 'approved' ? { t: '发到本队', h8: 'phrPick', h8a: JSON.stringify(c.id) } : null, { t: '删除这句', destructive: true, h8: 'phrDel', h8a: JSON.stringify(c.id) }].filter(Boolean) }))}'>${I('ellipsis', 15)}</button></div>`).join('')}</div>`
        : `<div style="margin-top:12px">${P.ui.empty({ icon: 'h8bubble', title: '还没有自定义短句', detail: '写一句，审核通过后可发送' })}</div>`}
        <div class="h8-gt">新短句 <span>${used} / 12</span></div>
        <label class="h8-field${err ? ' err' : ''}"><input data-h8-phr maxlength="40" placeholder="${full ? '已达上限，删除后再写' : '最多 40 字'}" value="${esc(S.input)}" aria-label="新短句"${full || busy ? ' disabled' : ''}><span class="cnt" data-h8-cnt>${[...S.input].length}/40</span></label>
        <div class="h8-hint${err ? ' err' : ''}" data-h8-hint>${err ? esc(chk.why || '不能含联系方式或个人信息') : '不写个人信息、短码或谜底'}</div>
        <div class="h8-cta" style="padding-top:8px"><button type="button" class="btn primary${busy ? ' busy' : ''}" data-h8-sub${H.cb('phrSuggest')}${!chk.ok || full || busy ? ' disabled' : ''}>${busy ? '' : '送审'}</button></div>
        <div class="h8-gf" style="text-align:center">通过后仍需你确认才会发送</div><div class="spacer"></div>`;
      return `${ban}<div style="margin:4px 0 4px">${P.ui.seg(['发送', '我的短句'], S.tab, 'h8phr', 'segmented')}</div>${P.ui.pane('h8phr', 0, send, S.tab)}${P.ui.pane('h8phr', 1, mine, S.tab)}`;
    },
    bind: (root, { state }) => {
      const S = H.store('studio-crew-phrases', state, () => ({}));
      root.querySelectorAll('[data-seg] button').forEach((b) => b.addEventListener('click', () => { S.tab = Number(b.dataset.p) || 0; }));
      const inp = root.querySelector('[data-h8-phr]');
      if (inp) {
        const btn = root.querySelector('[data-h8-sub]'); const hint = root.querySelector('[data-h8-hint]'); const cnt = root.querySelector('[data-h8-cnt]'); const fld = inp.closest('.h8-field');
        inp.addEventListener('input', () => {
          S.input = inp.value; const c = H.checkPhrase(inp.value);
          cnt.textContent = [...inp.value].length + '/40'; btn.disabled = !c.ok;
          const bad = !!(inp.value && !c.ok && c.why); fld.classList.toggle('err', bad); hint.classList.toggle('err', bad);
          hint.textContent = bad ? c.why : '不写个人信息、短码或谜底';
        });
      }
      if (state === 'submitting') setTimeout(() => { if (!H.live(root)) return; S.custom.push({ id: 'c' + Date.now(), t: S.input, st: 'pending', fresh: true }); S.input = ''; S.tab = 1; H.go('pending-review'); P.toast('已送审 · 未发到队聊'); }, 1000);
    },
  });
  function phBtn(p, state) { return `<button type="button" class="h8-ph"${state === 'offline' ? ' disabled' : H.cb('phrPick', p.id)}>${esc(p.t)}${p.st === 'approved' ? '<small>自定义</small>' : ''}</button>`; }
  H.fn.phrDnd = () => { const S = H.store('studio-crew-phrases', H.top().state, () => ({})); S.dnd = !S.dnd; H.go(); P.toast(S.dnd ? '已对 2 号席免打扰' : '已解除免打扰'); };
  H.fn.phrSuggest = () => {
    const S = H.store('studio-crew-phrases', H.top().state, () => ({})); const c = H.checkPhrase(S.input); if (!c.ok) return;
    H.confirm({ title: '提交审核？', msg: `「${c.t}」· 通过后仍需另行确认发送`, ok: '送审', fn: 'phrSubmit' });
  };
  H.fn.phrSubmit = () => H.go('submitting');
  H.fn.phrDel = (id) => { const S = H.store('studio-crew-phrases', H.top().state, () => ({})); S.custom = S.custom.filter((c) => c.id !== id); H.go(); P.toast('已删除'); };
  H.fn.phrRetry = () => { H.go('normal'); P.toast('已在队聊核实这条短句'); };
})(window.Proto);
