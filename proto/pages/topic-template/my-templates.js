/* topic-template lane · 我的模板 (my-templates) — owner 12-17: an icon next to search on the 模板 tab opens the
   templates you saved/published, favourited, or imported, and lets you manage them. Segmented 我发布的 · 收藏 · 导入的;
   each row: cover, title, status chip, ••• menu with the actions that fit that list. App only. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const ui = P.ui;
  const D = P.data.tt;
  const g = (id) => D.findGame(id);
  const S = {
    mine: [
      { id: 'g2', status: 'live', note: '128 次采用' },
      { id: 'g4', status: 'review', note: '提交于今天 10:24' },
      { id: 'g8', status: 'draft', note: '上次编辑 昨天' },
      { id: 'g5', status: 'rejected', note: '封面需更换' },
    ],
    fav: [{ id: 'g1' }, { id: 'g3' }, { id: 'g7' }],
    imported: [
      { title: '夜行外滩', cat: '解谜', cover: 'assets/fe-night.jpg', status: 'review', note: '网页游戏 · 4.2 MB' },
      { title: '弄堂寻钟', cat: '寻宝', cover: 'assets/shanghai-slice.jpg', status: 'live', note: '已用在 1 个玩法模板' },
      { title: '霓虹答题夜', cat: '答题', cover: 'assets/city-camera.jpg', status: 'rejected', note: '含外部付费入口' },
    ],
  };
  const TABS = [['normal', '我发布的', 'mine'], ['favorites', '收藏', 'fav'], ['imported', '导入的', 'imported']];
  const CHIP = { live: ['已上架', '#30D158'], review: ['审核中', '#FF9F0A'], draft: ['草稿', '#8E8E93'], rejected: ['未通过', '#FF6B6B'] };

  if (!document.getElementById('mt-css')) {
    const st = document.createElement('style'); st.id = 'mt-css';
    st.textContent = `
.mt{padding:0 20px 120px}
.mt .lt{margin:6px 2px 14px!important}
.mt-seg{display:flex;background:#1C1C1E;border-radius:14px;padding:3px;margin-bottom:24px}
.mt-seg button{flex:1;height:36px;border:0;border-radius:11px;background:none;color:#8E8E93;font-weight:600;font-size:14px;font-family:inherit;display:flex;align-items:center;justify-content:center;gap:6px;transition:background .2s,color .2s}
.mt-seg button.sel{background:#3A3A3C;color:#fff}
.mt-seg i{font-style:normal;font-size:12px;color:#8E8E93}
.mt-list{background:#161618;border-radius:22px;padding:4px 0}
.mt-row{display:flex;gap:14px;align-items:center;padding:14px 16px;min-height:72px;box-sizing:border-box}
.mt-row+.mt-row{border-top:.5px solid rgba(255,255,255,.08)}
.mt-it .c7-im{width:56px;height:56px;border-radius:14px}
.mt-list.c7-list>.c7-item+.c7-item::before{left:86px}
.mt-list.c7-list{padding:0}
.mt-it{cursor:pointer!important}
.mt-row img{width:56px;height:56px;border-radius:14px;object-fit:cover;flex:none}
.mt-row .tx{flex:1;min-width:0}
.mt-row b{display:block;color:#fff;font-weight:600;font-size:16px;font-family:inherit;line-height:1.3;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.mt-row .meta{display:flex;align-items:center;gap:6px;margin-top:4px;color:#8E8E93;font-size:14px;line-height:1.35;min-width:0}
.mt-row .meta .t{overflow:hidden;text-overflow:ellipsis;white-space:nowrap;min-width:0}
.mt-st{flex:none;display:inline-flex;align-items:center;gap:6px;color:var(--ink2,#C7C7CC)}.mt-st i{width:8px;height:8px;border-radius:50%}.mt-sep{color:#636366}
.mt-chip{flex:none;font-size:11px;font-weight:600;padding:2px 7px;border-radius:8px;background:rgba(255,255,255,.08)}
.mt-more{width:36px;height:36px;border-radius:50%;border:0;background:#2C2C2E;color:#fff;display:grid;place-items:center;flex:none}
.mt-row.tap:active{background:rgba(255,255,255,.04)}
.mt-foot{margin-top:24px}
.mt-foot .btn{width:100%;height:52px;border-radius:26px}`;
    document.head.appendChild(st);
  }

  const seg = (state, counts) => `<div class="mt-seg" role="tablist">${TABS.map(([st, t], i) => `<button role="tab" aria-selected="${state === st}" class="${state === st ? 'sel' : ''}" data-state="${st}">${t}<i>${counts[i]}</i></button>`).join('')}</div>`;
  const chip = (k) => (CHIP[k] ? `<span class="mt-st"><i style="background:${CHIP[k][1]}"></i>${CHIP[k][0]}</span><span class="mt-sep">·</span>` : '');

  function menu(kind, i) {
    if (kind === 'mine') {
      const it = S.mine[i]; const gm = g(it.id);
      const items = [{ t: '编辑', push: 'template-editor', params: { from: it.id } }, { t: '查看', push: 'template-detail', params: { id: it.id } }];
      if (it.status === 'live') items.push({ t: '下架', mtact: 'off', i });
      items.push({ t: '删除', destructive: true, dialog: { title: `删除「${gm.title}」？`, msg: '删除后不能恢复，已经用了它的主题不受影响', ok: '删除', danger: true, then: { mtact: 'del', kind, i } } });
      return { title: gm.title, items };
    }
    if (kind === 'fav') {
      const gm = g(S.fav[i].id);
      return { title: gm.title, items: [{ t: '查看', push: 'template-detail', params: { id: gm.id } }, { t: '用它发布主题', push: 'publish-topic' }, { t: '取消收藏', destructive: true, mtact: 'unfav', i }] };
    }
    const it = S.imported[i];
    const items = it.status === 'live' ? [{ t: '用它做玩法模板', push: 'template-editor', params: { game: 'import' } }] : [];
    items.push({ t: '试玩', toast: '打开试玩' }, { t: '编辑信息', push: 'game-import', state: 'filled' });
    items.push({ t: '删除', destructive: true, dialog: { title: `删除「${it.title}」？`, msg: '已经用了它的玩法模板会停用这一关', ok: '删除', danger: true, then: { mtact: 'del', kind, i } } });
    return { title: it.title, items };
  }

  // §7 · kobra Item (56 pt media, title, one-line subtitle) + Badge (dot + word); affectui Card hairlines inset past the media
  const rowHtml = (kind, i, cover, title, status, note) => P.c7.item({ cls: 'mt-it tap', data: ` data-mtopen="${kind}" data-i="${i}"`, media: cover, title, badge: CHIP[status] ? [CHIP[status][1], CHIP[status][0]] : null, sub: note, chev: false,
    trail: `<button class="mt-more" aria-label="管理" data-mtmenu="${kind}" data-i="${i}">${I('ellipsis', 16)}</button>` });

  function list(state) {
    if (state === 'normal') return S.mine.length ? `<div class="mt-list c7-list">${S.mine.map((it, i) => { const gm = g(it.id); return rowHtml('mine', i, gm.cover, gm.title, it.status, it.note); }).join('')}</div>
        <div class="mt-foot"><button class="btn secondary" style="background:#3A3A3C;color:#fff" data-push="publish-template">${I('plus', 16)} 发布玩法模板</button></div>`
      : ui.empty({ icon: 'sparkle', title: '还没有发布过玩法模板', detail: '发布后显示在这里', action: { label: '发布玩法模板', on: { push: 'publish-template' } } });
    if (state === 'favorites') return S.fav.length ? `<div class="mt-list c7-list">${S.fav.map((it, i) => { const gm = g(it.id); return rowHtml('fav', i, gm.cover, gm.title, '', `${gm.cat} · ${gm.sub}`); }).join('')}</div>`
      : ui.empty({ icon: 'heart', title: '还没有收藏的模板', detail: '收藏的模板显示在这里', action: { label: '去逛逛', on: { back: true } } });
    return S.imported.length ? `<div class="mt-list c7-list">${S.imported.map((it, i) => rowHtml('imported', i, it.cover, it.title, it.status, `${it.cat} · ${it.note}`)).join('')}</div>
        <div class="mt-foot"><button class="btn secondary" style="background:#3A3A3C;color:#fff" data-push="game-import">${I('plus', 16)} 导入游戏</button></div>`
      : ui.empty({ icon: 'play', title: '还没有导入的游戏', detail: '导入网页小游戏，做成玩法', action: { label: '导入游戏', on: { push: 'game-import' } } });
  }

  P.page({
    id: 'my-templates', title: '我的模板', area: '模板', route: '(app only) 模板 › 右上角 · 我的模板',
    states: ['normal', 'favorites', 'imported', 'empty', 'loading', 'error', 'signed-out'],
    nav: { title: '' },
    render: ({ state }) => {
      if (state === 'signed-out') return `<div style="height:20px"></div>${ui.signedOut({ detail: '登录后管理模板' })}`;
      if (state === 'error') return ui.error({ title: '我的模板没有加载出来', detail: '检查网络后重试', label: '重试' });
      const counts = [S.mine.length, S.fav.length, S.imported.length];
      const head = `<div class="mt"><div class="lt">我的模板</div>${seg(state === 'empty' || state === 'loading' ? 'normal' : state, state === 'empty' ? [0, 0, 0] : counts)}`;
      if (state === 'loading') return `${head}<div class="mt-list c7-list">${'<div class="mt-row"><div class="sk" style="width:56px;height:56px;border-radius:14px"></div><div class="tx"><div class="sk" style="height:16px;width:60%"></div><div class="sk" style="height:12px;width:40%;margin-top:8px"></div></div></div>'.repeat(4)}</div></div>`;
      if (state === 'empty') return `${head}${ui.empty({ icon: 'sparkle', title: '还没有发布过玩法模板', detail: '发布后显示在这里', action: { label: '发布玩法模板', on: { push: 'publish-template' } } })}</div>`;
      return `${head}${list(state)}</div>`;
    },
    bind: (root, { state }) => {
      root.addEventListener('click', (e) => {
        const m = e.target.closest('[data-mtmenu]');
        if (m) { e.stopPropagation(); P.openActionSheet(menu(m.dataset.mtmenu, +m.dataset.i)); return; }
        const r = e.target.closest('[data-mtopen]');
        if (r) {
          const kind = r.dataset.mtopen, i = +r.dataset.i;
          if (kind === 'imported') P.openActionSheet(menu(kind, i));
          else P.nav.push('template-detail', { id: (kind === 'mine' ? S.mine[i] : S.fav[i]).id });
        }
      });
      if (!P._mtGlobal) {
        P._mtGlobal = true;
        document.addEventListener('click', (e) => {
          const b = e.target.closest('[data-mtact]'); if (!b) return;
          const a = b.dataset.mtact; const i = +b.dataset.i; const kind = b.dataset.kind || 'fav';
          P.closeOverlays();
          if (a === 'unfav') { const gone = S.fav.splice(i, 1)[0]; P.nav.setState('favorites'); P.undoToast('已取消收藏', () => { S.fav.splice(i, 0, gone); P.nav.setState('favorites'); }); }
          else if (a === 'off') { S.mine[i].status = 'draft'; S.mine[i].note = '已下架 · 可以重新发布'; P.toast('已下架'); P.nav.setState('normal'); }
          else if (a === 'del') { const arr = kind === 'mine' ? S.mine : S.imported; arr.splice(i, 1); P.toast('已删除'); P.nav.setState(kind === 'mine' ? 'normal' : 'imported'); }
        }, true);
      }
    },
  });
})(window.Proto);
