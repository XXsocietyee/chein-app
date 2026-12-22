/* studio · H8 · studio-discuss (候选讨论 · 感谢星) + studio-role (私密角色页).
   Source: App/StudioRemotePreviewChannel.swift — signals READY 准备好 / HELP 求助 / HINT 请提示 / THANKS 送感谢星;
   on a partners scene with discussion on, a candidate can be sent with 我倾向此项 / 我对此项有疑问 / 请帮我核对此项
   ("双方仍须独立作答，过场后不再显示选项讨论"); remainingSignals (本局互动次数已用完); cool-down after a send;
   finished → only 感谢星 ("感谢星不能消费或兑换"); 我的互动记录 (last 24 for me); mute per seat; report once per
   received item (刷屏 / 骚扰 / 不当互动 → 待处理 / 举报成立 / 举报未成立). Role page: room.clue shown only to its own
   seat (kind .partners), 正在等待另一角色作答, privacySensitive (hidden in the app switcher), 本机暂不能保护答题记录.
   Candidates and clues are invented neutral samples — not from any story. */
(function (P) {
  'use strict';
  const H = P.studioH8; const esc = P.esc; const I = P.icon;

  /* ======================= 候选讨论 · 感谢星 ======================= */
  const DSTATES = ['normal', 'cooldown', 'used-up', 'scene-passed', 'finished', 'thanks-sent', 'empty', 'muted', 'report-sent', 'partner-offline', 'loading', 'error', 'offline'];
  const REC0 = () => [
    { id: 'r1', out: false, kind: '我倾向此项', opt: 2, scene: '第 2 场' },
    { id: 'r2', out: true, kind: '准备好', scene: '第 2 场' },
    { id: 'r3', out: true, kind: '我对此项有疑问', opt: 4, scene: '第 2 场' },
    { id: 'r4', out: false, kind: '求助', scene: '第 1 场' },
  ];
  const dinit = (st) => ({
    left: st === 'used-up' ? 0 : st === 'cooldown' ? 7 : 8, cool: st === 'cooldown',
    rec: st === 'empty' ? [] : st === 'thanks-sent' ? [{ id: 't1', out: true, kind: '送感谢星', scene: '结束后' }].concat(REC0()) : REC0(),
    stars: st === 'thanks-sent' ? 1 : 0, got: 2, muted: st === 'muted', report: st === 'report-sent' ? { r4: '骚扰 · 待处理' } : {},
    tab: st === 'finished' || st === 'thanks-sent' ? 1 : 0, pick: null,
  });
  P.page({
    id: 'studio-discuss', title: '候选讨论', area: '主题工作室', route: null, parent: 'studio-crew-room',
    states: DSTATES,
    nav: ({ state }) => ({ title: state === 'finished' || state === 'thanks-sent' ? '感谢星' : '候选讨论', right: ['loading', 'error'].indexOf(state) >= 0 ? [] : [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [
      { t: state === 'muted' ? '解除对 2 号席的免打扰' : '对 2 号席免打扰', state: state === 'muted' ? 'normal' : 'muted' },
      { t: '刷新', busy: '', 'busy-then': { toast: '已刷新' } }] } } }] }),
    sheets: { h8DReport: () => ({ medium: true, html: `<div class="h8-sheet"><h4>举报这条互动</h4><div class="h8-gf" style="margin:0 16px 10px">每条限一次 · 选择原因即提交</div><div class="h8-card">${['刷屏', '骚扰', '不当互动'].map((r) => H.ci({ t: r, cb: H.cb('dReport', r) + ' data-close', chev: false })).join('')}</div></div>` }) },
    render: ({ state }) => {
      const S = H.store('studio-discuss', state, dinit);
      if (state === 'loading') return H.skel();
      if (state === 'error') return P.ui.error({ title: '暂时无法读取本局互动', detail: '未确认的互动不会自动重发' });
      const fin = state === 'finished' || state === 'thanks-sent';
      const off = state === 'partner-offline'; const net = state === 'offline';
      const ban = net ? H.banner('offline') : off ? H.banner('partner-offline') : S.muted ? `<div class="h8-ban" role="status">${I('h8moon', 16)}<span><b>已对 2 号席免打扰</b> · 对方发来的互动已隐藏</span><button type="button" class="h8-ban-b" data-state="normal">解除</button></div>` : '';
      const head = `<div class="h8-card"><div class="h8-ci" style="cursor:default">${H.av(H.MATE, 40, off ? { off: true } : { on: true })}<span class="tx"><b>发给 小满</b><span>2 号席 · 角色 B</span></span>${fin ? H.pill('本局已结束', 'mute') : H.pill(`还可互动 ${S.left} 次`, S.left ? 'jade' : 'red')}</div></div>`;
      const dis = fin || S.left === 0 || S.cool || net;
      const cand = state === 'scene-passed'
        ? `<div class="h8-gt">候选 · 第 2 场</div><div class="h8-card">${H.ci({ ic: 'check', t: '已过场', s: '过场后不再显示选项讨论', chev: false })}</div>`
        : `<div class="h8-gt">候选 · 第 2 场 ${H.pill('各自独立作答', 'mute')}</div><div class="h8-card">${H.CANDIDATES.map((c, i) => `<button type="button" class="h8-cand"${dis ? ' disabled style="opacity:.5"' : H.cb('dPick', i)}><span class="n">${i + 1}</span><span class="tx">${esc(c)}</span>${S.rec.some((r) => r.opt === i + 1 && r.out) ? `<span class="tag">${H.pill('已发', 'jade')}</span>` : ''}${I('chev', 14).replace('<svg', '<svg class="chev" style="color:var(--ink3)"')}</button>`).join('')}</div>`;
      const sig = `<div class="h8-gt">信号</div><div class="h8-sig">
          <button type="button"${dis ? ' disabled' : H.cb('dSig', '准备好')}>${I('check', 20)}准备好</button>
          <button type="button"${dis ? ' disabled' : H.cb('dSig', '求助')}>${I('h8hand', 20)}求助</button>
          <button type="button"${dis ? ' disabled' : H.cb('dSig', '请提示')}>${I('info', 20)}请提示</button></div>
        ${S.cool ? '<div class="h8-hint" style="text-align:center;margin-left:16px;margin-right:16px">刚发送 · 稍等几秒</div>' : S.left === 0 ? '<div class="h8-hint err" style="text-align:center">本局互动次数已用完</div>' : '<div class="h8-hint" style="text-align:center">求助和请提示不会代替队友作答</div>'}`;
      const star = `<button type="button" class="h8-star${state === 'thanks-sent' ? ' sent' : ''}" data-h8-star${S.stars ? ' disabled aria-disabled="true"' : H.cb('dStar')} aria-label="送感谢星给小满">${I('star', 84)}</button>
        <div style="text-align:center"><b style="font:700 20px var(--sysd)">${S.stars ? '已送出感谢星' : '送一颗感谢星给小满'}</b><div class="small muted" style="margin-top:4px">每人每局 1 颗 · 不能消费或兑换</div></div>
        <div class="h8-card" style="margin-top:18px">${H.ci({ ic: 'star', tint: 'var(--gold,#D9B54A)', t: '本局收到', v: `${S.got} 颗`, chev: false })}</div>`;
      const recs = S.rec.filter((r) => r.out || !S.muted);
      const log = `<div class="h8-gt">我的互动记录 <span>最近 24 条</span></div>${recs.length ? `<div class="h8-card">${recs.map((r) => rec(r, S)).join('')}</div>` : `<div class="h8-card">${H.ci({ ic: 'tray', t: '暂无收发记录', chev: false })}</div>`}`;
      if (fin) return `${ban}${head}${star}${log}<div class="spacer"></div>`;
      return `${ban}${head}<div style="margin-top:14px">${P.ui.seg(['讨论', '感谢星'], S.tab, 'h8d', 'segmented')}</div>
        ${P.ui.pane('h8d', 0, cand + sig + log, S.tab)}${P.ui.pane('h8d', 1, `<div class="h8-card" style="margin-top:16px">${H.ci({ ic: 'lock', t: '本局结束后可送感谢星', chev: false })}</div>`, S.tab)}<div class="spacer"></div>`;
    },
    bind: (root, { state }) => {
      const S = H.store('studio-discuss', state, dinit);
      root.querySelectorAll('[data-seg] button').forEach((b) => b.addEventListener('click', () => { S.tab = Number(b.dataset.p) || 0; }));
      if (S.cool) setTimeout(() => { if (!H.live(root)) return; S.cool = false; H.go(state === 'cooldown' ? 'normal' : undefined); }, 3000);
      if (state === 'thanks-sent' && S.burst) { S.burst = false; H.burst(root.querySelector('[data-h8-star]')); }
    },
  });
  function rec(r, S) {
    const rep = S.report[r.id];
    const line = `${r.out ? '我 → 2 号' : '2 号 → 我'} · ${r.kind}`;
    return `<div class="h8-ci" style="cursor:default"><span class="ic">${I(r.kind === '送感谢星' ? 'star' : r.opt ? 'h8bubble' : 'h8hand', 15)}</span><span class="tx"><b>${esc(line)}</b><span>${r.opt ? `第 ${r.opt} 项「${esc(H.CANDIDATES[r.opt - 1])}」 · ` : ''}${esc(r.scene)}${rep ? ` · 举报 · ${esc(rep)}` : ''}</span></span>
      ${r.out ? '' : rep ? H.pill('已举报', 'gold') : `<button type="button" class="h8-round" style="width:34px;height:34px" aria-label="更多"${H.cb('dRecMenu', r.id)}>${I('ellipsis', 15)}</button>`}</div>`;
  }
  H.fn.dPick = (i) => {
    P.openActionSheet({ title: `第 ${i + 1} 项「${H.CANDIDATES[i]}」· 发给 2 号`, items: ['我倾向此项', '我对此项有疑问', '请帮我核对此项'].map((k) => ({ t: k, h8: 'dSend', h8a: JSON.stringify([k, i + 1]) })) });
  };
  H.fn.dSig = (k) => H.fn.dSend([k, null]);
  H.fn.dSend = (a) => {
    const S = H.store('studio-discuss', H.top().state, dinit);
    if (S.left <= 0) return;
    S.left -= 1; S.cool = true; S.rec.unshift({ id: 'n' + Date.now(), out: true, kind: a[0], opt: a[1], scene: '第 2 场' });
    H.hap('light'); H.go(S.left === 0 ? 'used-up' : 'cooldown'); P.toast(`已发给 2 号 · ${a[0]}`);
  };
  H.fn.dStar = () => { const S = H.store('studio-discuss', H.top().state, dinit); S.stars = 1; S.burst = true; S.rec.unshift({ id: 't' + Date.now(), out: true, kind: '送感谢星', scene: '结束后' }); H.hap('success'); H.go('thanks-sent'); };
  H.fn.dRecMenu = (id) => { H.dRep = id; P.openActionSheet({ items: [{ t: '举报这条互动', destructive: true, sheet: 'h8DReport' }, { t: '查举报进度', toast: '还没有举报' }] }); };
  H.fn.dReport = (r) => { const S = H.store('studio-discuss', H.top().state, dinit); S.report[H.dRep || 'r4'] = r + ' · 待处理'; H.go('report-sent'); P.toast('已提交 · 待处理'); };

  /* ======================= 私密角色页 ======================= */
  const RSTATES = ['normal', 'seat-b', 'other-seat', 'answering', 'waiting', 'answered', 'hidden', 'unprotected', 'partner-offline', 'expired', 'loading', 'error', 'offline'];
  const CLUE = {
    A: '你这一半：街角第二家店的橱窗里，有一只停住的钟。看清它指向的数字。',
    B: '你这一半：路口告示牌的最后一行，写着一种颜色。记住这个颜色。',
  };
  const ASK = '两人各看一半，合起来回答：数字 + 颜色。';
  P.page({
    id: 'studio-role', title: '我的角色页', area: '主题工作室', route: null, parent: 'studio-crew',
    states: RSTATES,
    nav: ({ state }) => ({ title: '我的角色页', right: ['loading', 'error', 'other-seat', 'expired'].indexOf(state) >= 0 ? [] : [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '打开试玩房', push: 'studio-crew-room' }, { t: '求助 2 号', push: 'studio-discuss' }, { t: '刷新本场', busy: '', 'busy-then': { toast: '已核对本场进度' } }] } } }] }),
    render: ({ state }) => {
      const S = H.store('studio-role', state, (st) => ({ ans: st === 'answering' ? '4 红' : '' }));
      if (state === 'loading') return H.skel();
      if (state === 'error') return P.ui.error({ title: '暂时无法读取本场', detail: '未确认的答案不会自动发送' });
      if (state === 'expired') return P.ui.empty({ icon: 'h8timer', title: '小队已到期', detail: '角色页已关闭', action: { label: '返回小队', on: { push: 'studio-crew', pstate: 'expired' } } });
      if (state === 'other-seat') return P.ui.noPermission({ title: '这是 2 号席的私密页', detail: '每个席位只能看到自己的线索', action: { label: '回到我的角色页', on: { state: 'normal' } } });
      const b = state === 'seat-b';
      const role = b ? 'B' : 'A'; const seat = b ? 2 : 1;
      const off = state === 'partner-offline'; const net = state === 'offline';
      const ban = net ? H.banner('offline') : off ? H.banner('partner-offline') : state === 'unprotected' ? `<div class="h8-ban warn" role="status">${I('lock', 16)}<span><b>本机暂不能保护答题记录</b> · 设置锁屏密码后刷新</span><button type="button" class="h8-ban-b" data-busy data-busy-then='{"state":"normal"}'>刷新</button></div>` : '';
      const top = `<div class="h8-role"><span class="badge${b ? ' b' : ''}">${role}</span><div style="flex:1"><b>角色 ${role}</b><span class="small muted">${seat} 号席 · 第 2 场 · 合作题</span></div>${H.lockTag()}</div>`;
      const other = `<div class="h8-card" style="margin-top:12px">${H.ci({ ic: 'lock', t: `${b ? 1 : 2} 号席的线索`, s: '只对那个席位可见', v: '不可查看', on: { state: 'other-seat' } })}</div>`;
      const clue = `<div class="h8-clue${state === 'hidden' ? ' blur' : ''}"><div class="lbl"><span>我的线索</span>${H.pill('仅本席位', 'gold', 'lock')}</div><p>${esc(CLUE[role])}</p></div>`;
      const ask = `<div class="h8-gt">共同题面</div><div class="h8-card" style="padding:14px 16px;font-size:15.5px">${esc(ASK)}</div>`;
      let act;
      if (state === 'waiting') act = `<div class="h8-card" style="margin-top:14px">${H.ci({ ic: 'clock', t: '正在等待另一角色作答', s: '你的答案已提交 · 对方看不到', chev: false })}</div><div class="h8-cta"><button type="button" class="btn secondary" data-push="studio-discuss">发信号给 2 号</button></div>`;
      else if (state === 'answered') act = `<div class="h8-card" style="margin-top:14px">${H.ci({ ic: 'check', tint: 'var(--jade,#5FC2A4)', t: '两个角色都已作答', s: '进入第 3 场', chev: false })}</div><div class="h8-cta"><button type="button" class="btn primary" data-push="studio-crew-room">回到试玩房</button></div>`;
      else {
        const dis = state === 'unprotected' || net || state === 'hidden';
        act = `<div class="h8-gt">我的答案</div><label class="h8-field"><input data-h8-ans placeholder="输入答案" value="${esc(S.ans)}" aria-label="我的答案"${dis ? ' disabled' : ''}></label>
          <div class="h8-cta" style="padding-top:12px"><button type="button" class="btn primary" data-h8-ansb${H.cb('roleSubmit')}${dis || !S.ans.trim() ? ' disabled' : ''}>提交</button></div>`;
      }
      const cover = state === 'hidden' ? `<div class="h8-cover">${I('h8eyeoff', 40)}<b style="color:var(--ink)">切到后台时隐藏</b><button type="button" class="btn secondary small" data-state="normal">返回 App</button></div>` : '';
      return `${ban}${top}${clue}${ask}${act}${other}<div class="spacer"></div>${cover}`;
    },
    bind: (root, { state }) => {
      const S = H.store('studio-role', state, () => ({ ans: '' }));
      const inp = root.querySelector('[data-h8-ans]'); const btn = root.querySelector('[data-h8-ansb]');
      if (inp && btn) inp.addEventListener('input', () => { S.ans = inp.value; btn.disabled = !inp.value.trim(); });
    },
  });
  H.fn.roleSubmit = () => {
    const S = H.store('studio-role', H.top().state, () => ({ ans: '' })); if (!S.ans.trim()) return;
    H.confirm({ title: '提交答案？', msg: '提交后不能修改 · 对方看不到你的答案', ok: '提交', fn: 'roleDone' });
  };
  H.fn.roleDone = () => { H.hap('success'); H.go('waiting'); setTimeout(() => { if (H.top().id === 'studio-role' && H.top().state === 'waiting') { H.go('answered'); H.hap('success'); } }, 2600); };
})(window.Proto);
