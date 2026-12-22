/* studio-credential · studio-credential-detail — personal completion credential (StudioCompletionCards.swift).
   Saved once per run, by a player who answered, after the run: completed scenes, partner puzzles, branches, saved
   time. Result stats only — no stamp, no proof of presence, never shared automatically. View, replace the share link,
   withdraw the link, delete (cannot be saved again).

   studio-preview-links · studio-preview-view — anonymous read-only links (share-card / revoke-card / memory preview).
   A link lasts 24 hours; anyone with it sees the three counts and can forward it; a new link kills the old one;
   copies already made cannot be recalled. studio-preview-view is what a signed-out viewer sees. */
(function (P) {
  'use strict';
  const H = P.h9, esc = P.esc, I = P.icon, at = H.at, R = P.r5;

  const CARDS = [
    { id: 'c1', title: '雾港来信', stages: 6, partners: 2, decisions: 3, saved: '12月21日 21:05', link: '18 小时' },
    { id: 'c2', title: '旧城钟表铺', stages: 4, partners: 1, decisions: 1, saved: '12月18日 16:22', link: '' },
    { id: 'c3', title: '夜航小站', stages: 3, partners: 0, decisions: 2, saved: '12月9日 19:48', link: '' },
  ];
  const linkBadge = (c) => (c.link ? H.badge('ok', `链接 · ${c.link}`) : H.badge('off', '未分享'));
  const onlyStats = () => `<div class="r5-gf" style="text-align:center">${I('lock', 12)} 仅本人可查 · 不含印章 · 不证明到场</div>`;

  P.page({
    id: 'studio-credential', title: '我的通关凭证', area: H.AREA, route: null, parent: 'me',
    states: ['normal', 'save-offer', 'saved', 'already-saved', 'loading', 'empty', 'error', 'offline', 'unconfirmed'],
    nav: { title: '通关凭证', right: [{ icon: 'st-link', label: '只读链接', on: { push: 'studio-preview-links' } }] },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="h9-head"><h2>通关凭证</h2></div>${H.skel(3)}`;
      if (state === 'error') return ui.error({ title: '凭证读取失败', label: '刷新' });
      if (state === 'empty') return `<div class="h9-head"><h2>通关凭证</h2></div>${R.empty({ icon: 'st-badge', title: '还没有保存的通关凭证', sub: '通关后可保存一次' })}`;
      if (state === 'save-offer' || state === 'saved' || state === 'already-saved') {
        const c = CARDS[0];
        const done = state !== 'save-offer';
        const card = H.statCard(c, { kicker: `《${c.title}》· 本局`, badge: done ? H.badge('ok', state === 'saved' ? '已保存' : '本局已保存') : H.badge('off', '未保存'), foot: done ? '仅本人可查' : '' });
        return `<div class="h9-head"><h2>${state === 'save-offer' ? '保存通关凭证？' : state === 'saved' ? '已保存' : '本局已保存过'}</h2></div><div style="height:18px"></div>${done ? card.replace('h9-cred', 'h9-cred h9-pop') : card}
          ${R.sec('包含')}${R.list([
            { icon: 'check', tint: '#1F6E5A', title: '完成场数 · 合作题 · 分支', sub: '本队结果' },
            { icon: 'clock', tint: '#3A3129', title: '保存时间' },
            { icon: 'xmark', tint: '#3A3129', title: '不含', sub: '印章 · 到场证明 · 作答内容' }])}
          ${state === 'save-offer' ? R.cta('同意并保存', { busy: '', 'busy-then': { state: 'saved', toast: '已回读确认' } }, { second: { t: '不保存', on: { back: '' } }, two: true })
            : R.cta('查看我的凭证', { state: 'normal' }, state === 'already-saved' ? { foot: '每局只能保存一次' } : null)}`;
      }
      const off = state === 'offline';
      const banner = off ? H.offline() : state === 'unconfirmed' ? H.unconfirmed({ busy: '', 'busy-then': { state: 'normal', toast: '已回读确认' } }) : '';
      return `<div class="h9-head"><h2>通关凭证</h2><div class="row">${H.chip('lock', '仅本人可查')}${H.chip('st-badge', `${CARDS.length} 份`)}</div></div>${banner}<div style="height:18px"></div>
        <div class="h9-creds">${CARDS.map((c) => H.statCard(c, { kicker: c.title, badge: linkBadge(c), on: { push: 'studio-credential-detail', params: { id: c.id }, pstate: c.link ? 'shared' : 'normal' } })).join('')}</div>
        <div class="r5-gap"></div><div style="display:flex;justify-content:center"><button type="button" class="btn secondary small"${off ? ' disabled' : at({ busy: '', 'busy-then': { toast: '没有更多凭证' } })}>加载更多凭证</button></div>
        ${onlyStats()}<div class="r5-gap"></div>`;
    },
  });

  const shareDialog = (replace) => ({ title: replace ? '更换分享链接？' : '确认生成分享链接', msg: replace ? '现有链接立即失效。' : '有效 24 小时 · 任何获得链接的人都能查看三项数量并转发。', ok: replace ? '更换' : '生成', then: { state: 'shared', toast: replace ? '已更换 · 旧链接已失效' : '已生成只读链接' } });
  const revokeDialog = { title: '撤回分享链接？', msg: '已被他人复制的内容无法收回。', ok: '确认撤回', danger: true, then: { state: 'normal', toast: '已确认撤回分享链接' } };
  const deleteDialog = { title: '永久删除凭证？', msg: '链接失效，本局凭证不能恢复或再次保存。', ok: '永久删除', danger: true, then: { state: 'deleted', toast: '已确认删除凭证' } };
  P.page({
    id: 'studio-credential-detail', title: '雾港来信', area: H.AREA, route: null, parent: 'studio-credential',
    states: ['normal', 'shared', 'link-expired', 'deleted', 'loading', 'error', 'offline', 'unconfirmed'],
    nav: { title: '雾港来信', right: [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '访客预览', push: 'studio-preview-view' }, { t: '删除凭证', destructive: true, dialog: deleteDialog }] } } }] },
    render: ({ state, ui }) => {
      if (state === 'loading') return H.skel(3);
      if (state === 'error') return ui.error({ title: '凭证读取失败', label: '刷新' });
      if (state === 'deleted') return R.empty({ icon: 'trash', title: '凭证已删除', sub: '链接已失效', action: { t: '返回凭证', on: { back: '' } } });
      const c = CARDS[0];
      const shared = state === 'shared' || state === 'unconfirmed';
      const off = state === 'offline';
      const badge = shared ? H.badge('ok', '链接有效') : state === 'link-expired' ? H.badge('bad', '链接已过期') : H.badge('off', '未分享');
      const banner = off ? H.offline() : state === 'unconfirmed' ? H.unconfirmed({ busy: '', 'busy-then': { state: 'shared', toast: '已回读链接状态' } }) : '';
      const link = shared ? `${R.sec('只读链接')}<div class="r5-list">
          ${R.item({ icon: 'st-link', tint: '#1F6E5A', title: 'preview/…#k7Q2·…', sub: '12月22日 21:05 到期', trail: H.chip('clock', '18 小时') })}
          ${R.item({ icon: 'st-copy', tint: '#3A3129', title: '复制链接', on: off ? null : { toast: '已复制链接' }, chev: false })}
          ${R.item({ icon: 'st-eye', tint: '#3A3129', title: '访客看到的样子', on: { push: 'studio-preview-view' } })}
          ${R.item({ icon: 'share', tint: '#3A3129', title: '更换分享链接', on: off ? null : { dialog: shareDialog(true) } })}
        </div><div class="r5-gf">只显示三项数量</div>` : '';
      const cta = off ? R.cta('生成分享链接', null, { disabled: true }) : shared
        ? H.dangerCta('撤回分享链接', { dialog: revokeDialog }, '撤回后访客打开会看到“链接已撤回”')
        : R.cta(state === 'link-expired' ? '重新生成链接' : '生成分享链接', { dialog: shareDialog(false) });
      return `${banner}<div style="height:12px"></div>${H.statCard(c, { kicker: '通关凭证', badge })}
        ${R.sec('详情')}${R.kv([['作品', c.title], ['完成场数', String(c.stages)], ['合作题', String(c.partners)], ['分支', `${c.decisions} 次`], ['保存时间', c.saved]])}
        ${link}${onlyStats()}${cta}`;
    },
  });

  /* ---------- link manager ---------- */
  const LINKS = [
    { card: CARDS[0], left: '18 小时', until: '12月22日 21:05' },
    { card: CARDS[1], left: '43 分钟', until: '今天 05:14', warn: true },
  ];
  P.page({
    id: 'studio-preview-links', title: '只读链接', area: H.AREA, route: null, parent: 'studio-credential',
    states: ['normal', 'loading', 'empty', 'error', 'offline', 'unconfirmed'],
    nav: { title: '只读链接', right: [{ icon: 'plus', label: '生成链接', on: { sheet: 'pick' } }] },
    sheets: {
      pick: () => ({ medium: true, html: `<h4>为哪份凭证生成链接？</h4><div class="pad gap12">
        <div class="h9-opts" data-h9-radio>${CARDS.map((c, i) => `<button type="button" class="h9-opt${i === 2 ? ' on' : ''}" role="radio" aria-checked="${i === 2}"><span class="rd"></span><b>${esc(c.title)}</b><small class="muted">${c.stages} 场 · ${c.saved.split(' ')[0]}</small></button>`).join('')}</div>
        <button class="btn primary" data-busy data-busy-then='{"close":"","toast":"已生成 · 24 小时内有效"}'>生成只读链接</button>
        <p class="faint" style="margin:0;font-size:13px;text-align:center">生成新链接后旧链接立即失效</p></div>` }),
    },
    render: ({ state, ui }) => {
      if (state === 'loading') return H.skel(3);
      if (state === 'error') return ui.error({ title: '链接状态读取失败', label: '刷新' });
      if (state === 'empty') return R.empty({ icon: 'st-link', title: '没有有效的只读链接', sub: '链接 24 小时后自动失效', action: { t: '生成链接', on: { sheet: 'pick' } } });
      const off = state === 'offline';
      const banner = off ? H.offline() : state === 'unconfirmed' ? H.unconfirmed() : '';
      const row = (l, i) => `<div class="h9-work" data-h9-link="${i}">
        <div class="h9-work-h"><b>${esc(l.card.title)}</b>${H.chip('clock', l.left, l.warn ? 'warn' : 'ok')}</div>
        <div class="h9-work-meta">${H.chip('st-badge', `${l.card.stages} 场 · 合作题 ${l.card.partners} · 分支 ${l.card.decisions}`)}${H.chip('calendar', `${l.until} 到期`)}</div>
        <button type="button" class="h9-add"${off ? ' aria-disabled="true"' : at({ toast: '已复制链接' })}>${I('st-copy', 16)}复制链接</button>
        <button type="button" class="h9-add" style="color:var(--ink)"${at({ push: 'studio-preview-view' })}>${I('st-eye', 16)}访客预览</button>
        <button type="button" class="h9-add" style="color:var(--ink)"${off ? ' aria-disabled="true"' : at({ dialog: shareDialog(true) })}>${I('share', 16)}更换链接</button>
        <button type="button" class="h9-add" style="color:#FF8A7F" data-h9-revoke${off ? ' aria-disabled="true" disabled' : ''}>${I('xmark', 16)}撤回</button>
      </div>`;
      return `${banner}<div class="h9-head"><div class="row">${H.chip('st-eye', '无需登录可看')}${H.chip('clock', '24 小时有效')}</div></div><div style="height:16px"></div>
        <div data-h9-links>${LINKS.map(row).join('')}</div>${onlyStats()}<div class="r5-gap"></div>`;
    },
    bind: (root) => {
      root.addEventListener('click', (e) => {
        const b = e.target.closest('[data-h9-revoke]'); if (!b || b.disabled) return;
        const card = b.closest('[data-h9-link]');
        P.openDialog({ title: '撤回分享链接？', msg: '已被他人复制的内容无法收回。', ok: '确认撤回', danger: true, then: { toast: '已撤回' } });
        const ok = document.querySelector('#dialog .rv-btn.pri');
        if (ok) ok.addEventListener('click', () => { card.classList.add('h9-gone'); setTimeout(() => { card.remove(); if (!root.querySelector('[data-h9-link]')) P.nav.setState('empty'); }, 380); }, { once: true });
      });
    },
  });

  /* ---------- what a signed-out viewer sees ---------- */
  P.page({
    id: 'studio-preview-view', title: '只读预览', area: H.AREA, route: null, parent: 'studio-preview-links', tabbar: false,
    states: ['normal', 'loading', 'expired', 'revoked', 'invalid', 'offline'],
    nav: { title: '', right: [{ icon: 'share', label: '转发', on: { toast: '已复制链接' } }] },
    render: ({ state }) => {
      const brand = `<div class="brand"><i>城</i>城瘾 · 只读预览</div>`;
      if (state === 'loading') return `<div class="h9-viewer">${brand}${H.skel(2)}</div>`;
      const dead = { expired: ['clock', '链接已过期', '有效期 24 小时'], revoked: ['xmark', '链接已撤回', '分享人已撤回'], invalid: ['warn', '链接无效', '请向分享人索取新链接'], offline: ['wifioff', '无法打开', '请联网后重试'] }[state];
      if (dead) {
        return `<div class="h9-viewer">${brand}${R.empty({ icon: dead[0], title: dead[1], sub: dead[2], action: state === 'offline' ? { t: '重试', on: { busy: '', 'busy-then': { state: 'normal' } } } : { t: '了解城瘾', on: { toast: '打开城瘾 App' } } })}</div>`;
      }
      const c = CARDS[0];
      return `<div class="h9-viewer">${brand}
        <div class="h9-head"><h2>一份通关凭证</h2><div class="row">${H.chip('st-eye', '只读')}${H.chip('clock', '18 小时后失效')}</div></div>
        ${H.statCard({ stages: c.stages, partners: c.partners, decisions: c.decisions, saved: '保存于 12月21日' }, { kicker: '本队结果', badge: '' }).replace('h9-cred', 'h9-cred h9-pop')}
        ${R.list([{ icon: 'person', tint: '#3A3129', title: '不显示分享人', sub: '无头像 · 无昵称' }, { icon: 'xmark', tint: '#3A3129', title: '不含印章和到场证明' }])}
        ${R.cta('打开城瘾', { toast: '打开城瘾 App' }, { foot: '无需登录即可查看本页' })}</div>`;
    },
  });
})(window.Proto);
