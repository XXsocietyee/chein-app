/* studio · H3 · 故事结束 (studio-completion-end) and 通关凭证 (studio-completion).
   Based on App/StudioCompletionCards.swift — StudioCompletionSave (保存我的通关凭证 → confirm 同意并保存 → save → read
   back → 已回读确认 / 未确认保存，可重试) and StudioCompletionCards (刷新我的凭证, cards: 完成 {stages} 场 · 合作题
   {partners} 场 · 分支 {decisions} 次 + saved time, 生成 / 更换分享链接 (24 h, confirm), 分享只读链接, 链接到期时间,
   撤回分享链接, 删除凭证 (永久删除), 加载更多凭证, notices 已确认删除 / 已确认撤回 / 操作结果未确认 / 凭证读取失败),
   plus StudioRecapView in App/LocalStoryStudioView.swift (本队回顾 / 本机独自试演回顾, 分享无剧透统计).
   A card holds only the three counts and the saved time — never story text. Sample content is invented. */
(function (P) {
  'use strict';
  const H = P.sth3; const esc = P.esc; const ic = P.icon; const A = P.ui.attrs;

  const CARDS = [
    { id: 'c1', stages: 6, partners: 2, decisions: 1, at: '12-21 21:58', share: '12-22 21:58' },
    { id: 'c2', stages: 5, partners: 1, decisions: 1, at: '12-18 20:31' },
    { id: 'c3', stages: 6, partners: 3, decisions: 0, at: '12-14 16:07' },
  ];
  const MORE = [{ id: 'c4', stages: 4, partners: 0, decisions: 1, at: '12-09 19:40' }, { id: 'c5', stages: 6, partners: 2, decisions: 1, at: '12-02 15:12' }];

  const shareDialog = (active) => ({ title: '确认操作', msg: '链接有效 24 小时，任何获得链接的人都能查看三项数量并转发。生成新链接后旧链接立即失效。', ok: active ? '确认更换分享链接' : '确认生成分享链接', then: { state: 'share-ready' } });
  const revokeDialog = { title: '确认撤回？', msg: '现有链接将失效，已被他人复制的内容无法收回。', ok: '确认撤回', danger: true, then: { state: 'revoked' } };
  const removeDialog = { title: '永久删除凭证？', msg: '删除后链接失效，本局凭证不能恢复或再次保存。', ok: '永久删除', danger: true, then: { state: 'removed' } };

  function card(c, opts) {
    const o = opts || {};
    const share = o.noShare ? '' : c.share;
    const menu = { title: `${c.at} · 通关凭证`, items: [
      { t: share ? '更换分享链接' : '生成分享链接', dialog: shareDialog(!!share) },
      { t: '预览分享卡', sheet: 'share-card' },
    ].concat(share ? [{ t: '撤回分享链接', destructive: true, dialog: revokeDialog }] : []).concat([{ t: '删除凭证', destructive: true, dialog: removeDialog }]) };
    return `<button class="sth3-cc sth3-in${o.hero ? ' hero' : ''}"${o.static ? '' : A({ asheet: menu })}>
      <div class="sth3-cc-h"><span class="logo">${ic('logo', 14)}</span><span>城瘾 · 工作室通关</span><em>${esc(c.at)}</em></div>
      <div class="sth3-cc-n"><div><b>${c.stages}</b><span>完成场数</span></div><div><b>${c.partners}</b><span>合作题</span></div><div><b>${c.decisions}</b><span>分支</span></div></div>
      <div class="sth3-cc-f">${share ? `${ic('sth3-link', 13)}<span>链接有效至 ${esc(share)}</span>` : `${ic('lock', 12)}<span>仅本人可查</span>`}${o.static ? '' : ic('ellipsis', 16)}</div>
    </button>`;
  }

  if (!document.getElementById('sth3-cc-style')) {
    const st = document.createElement('style');
    st.id = 'sth3-cc-style';
    st.textContent = `
.sth3-cc{display:block;box-sizing:border-box;width:100%;padding:16px;border:0;border-radius:22px;color:var(--ink);text-align:left;font:inherit;cursor:pointer;
  background:radial-gradient(120% 90% at 100% 0%,rgba(255,111,97,.20),transparent 60%),linear-gradient(160deg,#2A221B,#1B1611);box-shadow:inset 0 0 0 .5px rgba(242,235,223,.10);transition:transform .35s var(--spring)}
.sth3-cc:active{transform:scale(.98)}
.sth3-cc+.sth3-cc{margin-top:12px}
.sth3-cc-h{display:flex;align-items:center;gap:7px;font:600 12px/16px var(--sys);color:var(--ink2)}
.sth3-cc-h .logo{width:22px;height:22px;border-radius:7px;display:grid;place-items:center;background:var(--accent)}
.sth3-cc-h em{margin-left:auto;font-style:normal;font-weight:400;color:var(--ink3);font-variant-numeric:tabular-nums}
.sth3-cc-n{display:grid;grid-template-columns:repeat(3,1fr);margin:18px 0 14px}
.sth3-cc-n b{display:block;font:800 38px/42px var(--sysd,var(--sys));letter-spacing:-.6px;font-variant-numeric:tabular-nums}
.sth3-cc-n span{display:block;margin-top:2px;font:400 12px/16px var(--sys);color:var(--ink3)}
.sth3-cc-f{display:flex;align-items:center;gap:6px;padding-top:12px;box-shadow:inset 0 .5px 0 rgba(242,235,223,.12);font:400 12px/16px var(--sys);color:var(--ink2)}
.sth3-cc-f span{flex:1}
.sth3-cc.hero{padding:20px}
.sth3-cc.hero .sth3-cc-n b{font-size:46px;line-height:50px}
.sth3-rw{display:grid;grid-template-columns:repeat(3,1fr);gap:10px}
.sth3-rw button{display:flex;flex-direction:column;align-items:center;gap:8px;padding:16px 6px 14px;border:0;border-radius:18px;background:var(--elev);color:var(--ink);font:inherit;cursor:pointer;transition:transform .35s var(--spring)}
.sth3-rw button:active{transform:scale(.95)}
.sth3-rw i{width:48px;height:48px;border-radius:50%;display:grid;place-items:center;font-style:normal}
.sth3-rw b{font:600 13px/17px var(--sys)}.sth3-rw span{font:400 11px/14px var(--sys);color:var(--ink3)}
.sth3-rw.off button{opacity:.5}
.sth3-sharecard{margin:0 auto;width:250px;transform:rotate(-2deg)}
.sth3-sharecard .sth3-cc{cursor:default}
.sth3-acts{display:grid;grid-template-columns:repeat(3,1fr);gap:10px;margin-top:22px}
.sth3-acts button{display:flex;flex-direction:column;align-items:center;gap:6px;padding:12px 0;border:0;border-radius:16px;background:var(--elev);color:var(--ink);font:500 12px/1 var(--sys);cursor:pointer}
.sth3-link{display:flex;align-items:center;gap:8px;margin-top:12px;padding:12px 14px;border-radius:14px;background:var(--elev);font:400 13px/18px var(--sys);color:var(--ink2);word-break:break-all}
.sth3-link b{flex:1;font-weight:500;color:var(--ink)}
`;
    document.head.appendChild(st);
  }

  const shareSheet = () => ({
    title: '分享卡',
    html: `<div class="sth3" style="padding:8px 16px 26px">
      <div class="sth3-sharecard">${card(CARDS[0], { static: true, noShare: true, hero: true })}</div>
      <div class="sth3-foot" style="text-align:center;margin-top:16px">无剧透 · 只含三项数量</div>
      <div class="sth3-acts">
        <button${A({ toast: '已打开系统分享' })}>${ic('share', 20)}分享</button>
        <button${A({ toast: '已存储到相册' })}>${ic('tray', 20)}存储图像</button>
        <button${A({ toast: '已拷贝链接' })}>${ic('sth3-link', 20)}拷贝链接</button>
      </div>
    </div>`,
  });

  /* ---------------- 故事结束 ---------------- */
  P.page({
    id: 'studio-completion-end',
    title: '故事结束',
    area: '主题工作室',
    route: null,
    large: false,
    states: ['normal', 'solo', 'saving', 'saved', 'save-failed', 'offline', 'loading'],
    nav: { title: '', left: `<button class="glass-btn" data-back aria-label="关闭">${ic('xmark', 18)}</button>`, right: [{ icon: 'share', label: '分享无剧透统计', on: { sheet: 'share-card' } }] },
    sheets: { 'share-card': shareSheet },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="sth3"><div class="sk" style="height:60px;width:50%;margin:20px auto"></div><div class="sk" style="height:190px;border-radius:22px"></div><div class="sk" style="height:120px;border-radius:18px;margin-top:14px"></div></div>`;
      const solo = state === 'solo';
      const c = { stages: 6, partners: 2, decisions: 1, at: '12-21 21:58' };
      let save = '';
      if (solo) save = '';
      else if (state === 'saved') save = H.banner('sth3-seal', '已回读确认', 'ok', { label: '查看凭证', on: { push: 'studio-completion' } });
      else if (state === 'saving') save = `<button class="btn primary sth3-btn busy" disabled>保存我的通关凭证</button>`;
      else if (state === 'offline') save = H.banner('wifioff', '联网后可保存通关凭证', 'warn') + `<button class="btn primary sth3-btn" disabled style="opacity:.4">保存我的通关凭证</button>`;
      else {
        save = (state === 'save-failed' ? H.banner('warn', '未确认保存，可重试或在我的通关凭证中核对。', 'bad', { label: '核对', on: { push: 'studio-completion' } }) : '')
          + `<button class="btn primary sth3-btn"${A({ dialog: { title: '确认保存到本人 TEST 账号？', msg: '本人参与作答后可保存本队完成场数、合作题数、分支次数和保存时间。仅本人可查，不会自动分享。', ok: '同意并保存', then: { state: 'saving' } } })}>${state === 'save-failed' ? '重试保存' : '保存我的通关凭证'}</button>`;
      }
      return `<div class="sth3">
        <div class="sth3-end sth3-in"><b>故事结束</b><span>${solo ? '本机独自试演回顾' : '本队回顾'} · 《${esc(H.STORY)}》</span></div>
        ${card(c, { static: true, noShare: true, hero: true })}
        ${save}
        ${H.sec('奖励', solo ? `<span class="sth3-pill">试玩不发放</span>` : '')}
        <div class="sth3-rw${solo ? ' off' : ''}">
          <button${A({ toast: solo ? '试玩不发放城市印记' : '城市印记 · 旧邮局' })}><i style="background:rgba(255,111,97,.18);color:var(--accent)">${ic('pin', 24)}</i><b>城市印记</b><span>旧邮局</span></button>
          <button${A({ toast: solo ? '试玩不发放徽章' : '徽章 · 夜班邮差' })}><i style="background:rgba(255,201,74,.16);color:#FFC94A">${ic('medal', 24)}</i><b>徽章</b><span>夜班邮差</span></button>
          <button${A({ toast: solo ? '试玩不计积分' : '积分 +30' })}><i style="background:rgba(95,194,164,.16);color:var(--green)">${ic('star', 24)}</i><b>+30</b><span>积分</span></button>
        </div>
        ${H.sec('分路回顾')}
        <div class="sth3-card"><div class="sth3-row"><div class="tx"><span>第 4 场</span><b>打开了左边的抽屉</b></div></div><div class="sth3-row"><div class="tx"><span>双席合作场次</span><b>2、5</b></div></div></div>
        <div class="sth3-btns">${H.btn('分享无剧透统计', { sheet: 'share-card' }, 'secondary')}${H.btn('完成', { back: '' })}</div>
      </div>`;
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'saving') return;
      const t = setTimeout(() => { if (root.isConnected) P.nav.setState('saved'); }, 1400);
      root.addEventListener('click', () => clearTimeout(t), { once: true });
    },
  });
  H.review('studio-completion-end', '故事结束：本队 / 本机独自试演回顾、通关卡、保存凭证（同意 → 保存中 → 已回读确认 / 未确认）、奖励（试玩不发放）、分路回顾、无剧透分享卡');

  /* ---------------- 我的通关凭证 ---------------- */
  P.page({
    id: 'studio-completion',
    title: '通关凭证',
    area: '主题工作室',
    route: null,
    states: ['normal', 'loading', 'empty', 'error', 'offline', 'signed-out', 'share-ready', 'revoked', 'removed', 'unconfirmed'],
    nav: { title: '通关凭证', right: [{ icon: 'sth3-restore', label: '刷新我的凭证', on: { busy: '', 'busy-then': { state: 'normal' } } }] },
    sheets: { 'share-card': shareSheet },
    render: ({ state, ui }) => {
      if (state === 'loading') return `<div class="sth3">${'<div class="sk" style="height:178px;border-radius:22px;margin-bottom:12px"></div>'.repeat(3)}</div>`;
      if (state === 'signed-out') return `<div class="sth3">${ui.signedOut({ title: '登录后查看通关凭证', detail: '凭证只保存在本人账号' })}</div>`;
      if (state === 'error') return `<div class="sth3">${ui.error({ title: '凭证读取失败，请刷新。', detail: '', label: '刷新' })}</div>`;
      if (state === 'empty') return `<div class="sth3">${ui.empty({ icon: 'medal', title: '还没有保存的通关凭证', detail: '通关后在故事结束页保存', action: { label: '去试玩', on: { push: 'studio-trial' } } })}</div>`;
      if (state === 'unconfirmed') return `<div class="sth3">${H.banner('warn', '操作结果未确认，请刷新后核对链接或凭证状态。', 'bad', { label: '刷新', on: { busy: '', 'busy-then': { state: 'normal' } } })}</div>`;
      let list = CARDS.slice();
      let top = state === 'offline' ? ui.offline() : '';
      if (state === 'revoked') { list[0] = Object.assign({}, list[0], { share: null }); top = H.banner('check', '已确认撤回分享链接。', 'ok'); }
      if (state === 'removed') { list = list.slice(1); top = H.banner('check', '已确认删除凭证。', 'ok'); }
      if (state === 'share-ready') {
        list[0] = Object.assign({}, list[0], { share: '12-23 04:30' });
        top = `<div class="sth3-card sth3-pad sth3-in"><b style="font:600 15px/20px var(--sys)">分享链接已生成</b>
          <div class="sth3-link">${ic('sth3-link', 16)}<b>…/studio/memory/preview#Xq3…k9A</b></div>
          <div class="sth3-btns">${H.btn('分享只读链接', { sheet: 'share-card' })}${H.btn('撤回', { dialog: revokeDialog }, 'secondary')}</div>
          <div class="sth3-foot">有效至 12-23 04:30 · 刷新后链接不再显示</div></div><div style="height:12px"></div>`;
      }
      return `<div class="sth3">${top}
        <div data-sth3-cards>${list.map((c) => card(c, { noShare: !c.share })).join('')}</div>
        ${state === 'offline' ? '' : `<button class="btn secondary sth3-btn" data-sth3-more>加载更多凭证</button>`}
        <div class="sth3-foot" style="text-align:center">仅本人可查 · 不会自动分享</div>
      </div>`;
    },
    bind: (root) => {
      const b = root.querySelector('[data-sth3-more]'); if (!b) return;
      b.addEventListener('click', () => {
        b.classList.add('busy');
        setTimeout(() => {
          b.classList.remove('busy');
          const box = root.querySelector('[data-sth3-cards]');
          box.insertAdjacentHTML('beforeend', MORE.map((c) => card(c, { noShare: true })).join(''));
          b.remove(); P.toast('已加载全部凭证');
        }, 700);
      });
    },
  });
  H.review('studio-completion', '我的通关凭证：凭证卡（三项数量 + 保存时间）、生成 / 更换 / 撤回分享链接（24 小时）、分享卡预览、删除、加载更多、已撤回 / 已删除 / 结果未确认');
})(window.Proto);
