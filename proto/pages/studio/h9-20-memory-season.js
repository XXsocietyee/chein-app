/* studio-memory — voluntary personal memory (StudioPersonalMemory.swift, StudioPersonalMemoryPanel.swift).
   Only the category the team achieved is kept (合作题 / 分支选择 / 地点题), never what you chose or where you went;
   only you see it, it is not sent to the team or AI, it does not change the main line, it lasts 24 hours.
   After a run: tick categories + agree to overwrite → save. A later story may show a side scene for a remembered
   category. Forget one, forget all, expiry.

   studio-season · studio-season-history — weekly place challenge (StudioSeasonPanel.swift). One application per
   person per week, ordered by when the server received it (Beijing time, resets Monday 00:00). Result: this week's
   virtual first place or not. Objection reasons 先后次序 / 参与资格 → human review → upheld / dismissed. Private
   history, paged. Virtual only: no proof of presence, no reward. */
(function (P) {
  'use strict';
  const H = P.h9, esc = P.esc, I = P.icon, at = H.at, R = P.r5;

  const CATS = [
    { k: 'coop', icon: 'people', tint: '#1F6E5A', t: '队伍完成合作题', from: '雾港来信 · 12月21日 20:40', left: '19 小时', used: '可在《夜航小站》第 2 场出现' },
    { k: 'fork', icon: 'st-branch', tint: '#5B4A2E', t: '队伍完成分支选择', from: '雾港来信 · 12月21日 20:52', left: '19 小时', used: '' },
    { k: 'site', icon: 'pin', tint: '#6B2E28', t: '队伍完成地点题', from: '旧城钟表铺 · 12月21日 15:10', left: '2 小时', used: '' },
  ];

  const memRow = (c, off) => R.item({ icon: c.icon, tint: c.tint, title: c.t, sub: c.from, value: `<span class="h9-chip${c.left === '2 小时' ? ' warn' : ''}">${c.left}</span>`, cls: 'h9-mem', on: off ? null : {
    asheet: { title: c.t, items: [{ t: '忘记这一条', destructive: true, dialog: { title: '忘记这一条？', msg: '之后的故事不会再引用。', ok: '忘记', danger: true, then: { toast: '已忘记 · 已回读确认' } } }] } } });

  P.page({
    id: 'studio-memory', title: '我的私密记忆', area: H.AREA, route: null, parent: 'me',
    states: ['normal', 'save-offer', 'loading', 'empty', 'error', 'offline', 'expired', 'unconfirmed', 'cleared'],
    nav: { title: '私密记忆', right: [{ icon: 'info', label: '说明', on: { sheet: 'about' } }] },
    sheets: {
      about: () => ({ medium: true, html: `<h4>私密记忆</h4><div class="pad gap12">${R.list([
        { icon: 'lock', tint: '#3A3129', title: '仅本人可见', sub: '不发给队伍或 AI' },
        { icon: 'st-memory', tint: '#3A3129', title: '只记类别', sub: '不记选择、不记到访' },
        { icon: 'clock', tint: '#3A3129', title: '保存 24 小时', sub: '到期自动清除' },
        { icon: 'route', tint: '#3A3129', title: '不影响主线', sub: '只多一段可选旁支' }])}<button class="btn primary" data-close>知道了</button></div>` }),
    },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="h9-head"><h2>私密记忆</h2></div>${H.skel(3)}`;
      if (state === 'error') return ui.error({ title: '暂时无法读取', label: '刷新' });
      const head = (chips) => `<div class="h9-head"><h2>私密记忆</h2><div class="row">${H.chip('lock', '仅本人可见')}${chips || ''}</div></div>`;
      if (state === 'save-offer') {
        return `${head(H.chip('clock', '保存 24 小时'))}
          ${R.sec('本局可保存')}
          <div class="r5-list" data-h9-cats>${CATS.slice(0, 2).map((c, i) => `<button type="button" class="r5-item h9-pick on" aria-pressed="true" data-i="${i}"><span class="r5-im ic" style="--t:${c.tint}">${I(c.icon, 20)}</span><span class="r5-it"><b>${esc(c.t)}</b><span class="r5-is">雾港来信 · 刚刚</span></span><span class="h9-tick">${I('check', 14)}</span></button>`).join('')}</div>
          <div class="r5-gf">地点题本局未完成</div>
          ${R.sec('同意')}${P.ui.group([{ title: '覆盖本人原有记忆', sub: '保存 24 小时', toggle: false }])}
          ${R.cta('保存本局记忆', { busy: '', 'busy-then': { state: 'normal', toast: '已回读确认，记忆已保存' } }, { second: { t: '不保存', on: { back: '' } }, two: true })}`;
      }
      if (state === 'empty' || state === 'cleared' || state === 'expired') {
        const t = state === 'cleared' ? '记忆已清除' : state === 'expired' ? '记忆已到期' : '暂无已保存的记忆';
        return `${head()}${R.empty({ icon: 'st-memory', title: t, sub: '局后可选择保存' })}`;
      }
      const off = state === 'offline';
      const banner = off ? H.offline() : state === 'unconfirmed' ? H.unconfirmed({ busy: '', 'busy-then': { state: 'normal', toast: '已回读确认' } }) : '';
      const used = CATS.filter((c) => c.used);
      return `${head(H.chip('clock', '最早 2 小时后到期', 'warn'))}${banner}
        ${R.sec('我的记忆')}<div class="r5-list" data-h9-mems>${CATS.map((c) => memRow(c, off)).join('')}</div>
        ${used.length ? `${R.sec('之后可能出现')}${R.list(used.map((c) => ({ icon: 'sparkle', tint: '#3A3129', title: c.used.replace(/^可在/, '').replace(/出现$/, ''), sub: '一段可选旁支 · 不改主线', on: { toast: '开局后可选择是否进入' } })))}` : ''}
        ${R.sec('设置')}${P.ui.group([{ title: '局后询问是否保存', toggle: true }])}
        <div class="r5-gap"></div>
        <div class="r5-list"><button type="button" class="r5-item" style="justify-content:center;color:#FF8A7F;font:600 17px var(--sys)"${off ? ' disabled' : at({ dialog: { title: '清除我的私密记忆？', msg: '全部 3 条立即清除。', ok: '确认清除', danger: true, then: { state: 'cleared', toast: '已回读确认，记忆已清除' } } })}>清除全部记忆</button></div>
        <div class="r5-gap"></div>`;
    },
    bind: (root, ctx) => {
      // save-offer: 保存 stays disabled until the consent switch is on and at least one category is ticked
      const gate = () => {
        const btn = root.querySelector('.r5-cta .btn.primary'); const tg = root.querySelector('.group .toggle');
        if (!btn || !tg || ctx.state !== 'save-offer') return;
        btn.disabled = !(tg.classList.contains('on') && root.querySelector('.h9-pick.on'));
      };
      gate();
      root.addEventListener('click', () => setTimeout(gate, 0));
      root.addEventListener('click', (e) => {
        const b = e.target.closest('.h9-pick'); if (!b) return;
        const on = !b.classList.contains('on'); b.classList.toggle('on', on); b.setAttribute('aria-pressed', String(on)); P.haptic && P.haptic('selection');
      });
    },
  });

  /* ================= weekly place challenge ================= */
  const SITES = [
    { sc: 2, label: '江边旧仓库', meta: '雾港来信 · 第 2 场' },
    { sc: 4, label: '钟楼背面小广场', meta: '雾港来信 · 第 4 场' },
    { sc: 5, label: '老邮局台阶', meta: '雾港来信 · 第 5 场' },
  ];
  const REASON = { order: '先后次序', elig: '参与资格' };
  const result = (state, off) => {
    const won = state === 'claimed-first' || state === 'appeal-upheld' || state === 'unconfirmed';
    const ap = { 'appeal-pending': ['wait', '异议待人工复核'], 'appeal-upheld': ['ok', '异议成立，原始次序不变'], 'appeal-dismissed': ['off', '异议未成立'] }[state];
    const reason = state === 'appeal-upheld' ? REASON.order : REASON.elig;
    return `<div class="h9-result h9-pop">
      <div class="h9-result-h"><span class="ic${won ? '' : ' no'}">${I('st-trophy', 26)}</span><div><b>${won ? '本周虚拟第一' : '未取得本周优先'}</b><span>江边旧仓库 · 12月21日 20:41:07</span></div></div>
      ${R.kv([['原始结果', won ? '取得本周优先' : '未取得本周优先'], ['收到时间', '20:41:07'], ...(ap ? [['异议原因', reason], ['复核', R.badge(R.tone[ap[0]], ap[1])]] : [])], { plain: true })}
      ${ap ? '' : `<button type="button" class="btn secondary"${off ? ' disabled' : at({ sheet: 'appeal' })}>提出异议</button>`}
    </div>`;
  };
  const appealSheet = () => ({ medium: true, html: `<h4>对本次记录提出异议</h4><div class="pad gap12">
    <div class="h9-opts" data-h9-radio>${Object.values(REASON).map((t, i) => `<button type="button" class="h9-opt${i ? '' : ' on'}" role="radio" aria-checked="${!i}"><span class="rd"></span><b>${t}</b></button>`).join('')}</div>
    <button class="btn primary" data-dialog='${esc(JSON.stringify({ title: '确认提交本次异议？', msg: '江边旧仓库 · 先后次序', ok: '确认提交', then: { state: 'appeal-pending', toast: '已回读确认本人的异议状态' } }))}'>提交异议</button>
    <p class="faint" style="margin:0;font-size:13px;text-align:center">人工复核 · 每条记录一次</p></div>` });

  P.page({
    id: 'studio-season', title: '本周地点挑战', area: H.AREA, route: null, parent: 'me',
    states: ['normal', 'claimed-first', 'claimed-not', 'appeal-pending', 'appeal-upheld', 'appeal-dismissed', 'loading', 'empty', 'error', 'offline', 'unconfirmed', 'week-ended'],
    nav: { title: '本周地点挑战', right: [{ icon: 'clock', label: '我的记录', on: { push: 'studio-season-history' } }] },
    sheets: { appeal: appealSheet },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="h9-head"><h2>本周地点挑战</h2></div>${H.skel(3)}`;
      if (state === 'error') return ui.error({ title: '查询失败', label: '重新查询' });
      const ended = state === 'week-ended';
      const head = `<div class="h9-head"><h2>本周地点挑战</h2><div class="row">${H.chip('calendar', '12月21日 – 12月27日')}${H.chip('clock', ended ? '本周已结束' : '周一 00:00 更新', ended ? 'bad' : '')}</div>
        <div class="row">${H.badge('info', '虚拟挑战')}${H.badge('off', '不证明到场')}${H.badge('off', '无奖励')}</div></div>`;
      if (state === 'empty') return `${head}${R.empty({ icon: 'pin', title: '本局暂无符合本周条件的地点', action: { t: '我的记录', on: { push: 'studio-season-history' } } })}`;
      const off = state === 'offline';
      const claimed = !['normal', 'empty', 'offline', 'week-ended'].includes(state);
      const banner = off ? H.offline() : state === 'unconfirmed' ? H.unconfirmed({ busy: '', 'busy-then': { state: 'claimed-first', toast: '已独立核对本人的本周记录' } }) : ended ? H.note({ tone: 'off', icon: 'lock', t: '本周已结束', sub: '下周一 00:00 开放新地点' }) : '';
      const sites = SITES.map((s, i) => {
        const mine = claimed && i === 0;
        const btn = mine ? R.badge(R.tone.ok, '已申请') : claimed || ended || off ? '' : `<button type="button" class="btn primary small"${at({ dialog: { title: '确认提交本周记录？', msg: `${s.label} · 本人本周只能在此地点申请一次。`, ok: '确认提交', then: { state: 'claimed-first', toast: '已独立核对本人的本周记录' } } })}>申请</button>`;
        return `<div class="h9-site${mine ? ' mine' : ''}"><span class="sc">${s.sc}</span><span class="t"><b>${esc(s.label)}</b><span>${esc(s.meta)}</span></span>${btn}</div>`;
      }).join('');
      return `${head}${banner}
        ${claimed ? `${R.sec('本周结果')}${result(state, off)}` : ''}
        ${R.sec('本周地点')}<div class="r5-list">${sites}</div><div class="r5-gf">${claimed ? '本周已申请' : '每周一次 · 按服务器收到顺序'}</div>
        ${R.sec('往期', { t: '全部', on: { push: 'studio-season-history' } })}
        ${R.list([{ icon: 'st-trophy', tint: '#5B4A2E', title: '12月14日 – 12月20日', sub: '钟楼背面小广场 · 未取得本周优先', on: { push: 'studio-season-history' } }])}
        <div class="r5-gap"></div>`;
    },
  });

  const HIST = [
    { wk: '12月14日 – 12月20日', site: '钟楼背面小广场', won: false },
    { wk: '12月7日 – 12月13日', site: '江边旧仓库', won: true, ap: ['wait', '异议待人工复核'] },
    { wk: '11月30日 – 12月6日', site: '老邮局台阶', won: true },
    { wk: '11月23日 – 11月29日', site: '江边旧仓库', won: false, ap: ['off', '异议未成立'] },
  ];
  P.page({
    id: 'studio-season-history', title: '我的地点挑战', area: H.AREA, route: null, parent: 'studio-season',
    states: ['normal', 'loading', 'empty', 'error', 'offline'],
    nav: { title: '我的地点挑战' },
    sheets: { appeal: appealSheet },
    render: ({ state, ui }) => {
      if (state === 'loading') return H.skel(5);
      if (state === 'error') return ui.error({ title: '查询失败' });
      if (state === 'empty') return R.empty({ icon: 'st-trophy', title: '还没有地点挑战记录', action: { t: '本周地点', on: { back: '' } } });
      const off = state === 'offline';
      const row = (h) => R.item({ icon: 'st-trophy', tint: h.won ? '#5B4A2E' : '#3A3129', title: h.wk, sub: h.site, value: h.ap ? R.badge(R.tone[h.ap[0]], h.ap[1]) : R.badge(h.won ? R.tone.ok : R.tone.off, h.won ? '本周优先' : '未优先'),
        on: { asheet: { title: `${h.wk} · ${h.site}`, items: h.ap || off ? [{ t: '查看复核状态', toast: h.ap ? h.ap[1] : '离线 · 显示缓存' }] : [{ t: '提出异议', sheet: 'appeal' }] } } });
      return `${off ? H.offline() : ''}<div class="h9-head"><div class="row">${H.chip('lock', '仅本人可见')}${H.chip('clock', '北京时间')}</div></div>
        <div style="height:16px"></div><div class="r5-list" data-h9-hist>${HIST.map(row).join('')}</div>
        <div class="r5-gap"></div><div style="display:flex;justify-content:center"><button type="button" class="btn secondary small" data-h9-more${off ? ' disabled' : ''}>加载更早记录</button></div><div class="r5-gap"></div>`;
    },
    bind: (root) => {
      const b = root.querySelector('[data-h9-more]'); if (!b) return;
      b.addEventListener('click', () => {
        b.classList.add('busy');
        setTimeout(() => {
          b.classList.remove('busy');
          const list = root.querySelector('[data-h9-hist]');
          const add = document.createElement('div');
          add.innerHTML = [{ wk: '11月16日 – 11月22日', site: '钟楼背面小广场', won: true }].map((h) => R.item({ icon: 'st-trophy', tint: '#5B4A2E', title: h.wk, sub: h.site, value: R.badge(R.tone.ok, '本周优先') })).join('');
          [...add.children].forEach((c) => { c.classList.add('h9-pop'); list.appendChild(c); });
          b.textContent = '没有更早记录'; b.disabled = true;
        }, 700);
      });
    },
  });
})(window.Proto);
