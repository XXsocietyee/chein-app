/* meetup-album (ui2-1222, spec handoff/ui2-1222/r2-phones.html #al): the shared photo album of a club meetup after it ended.
   1 album (cover = first photo, people row filters, mosaic with large tiles, title fades into a small top title on scroll),
   2 one photo (grows out of its tile, swipe / arrow keys, pull down or × to close, who and which stop, thumbnail strip),
   3 take down (more → sheet; hidden from everybody at once, the photographer is told but never who asked; own photo → ⋯ offers
     存到手机 and 删除, host → 移除 any photo; the photographer appeals in the app, once per photo, and sees 正在看 / 不恢复 / 已恢复),
     12-22 review: no 全部存到手机 button (other people's photos can only be looked at); only the host shares, and can withdraw the link,
   4 add photos (owner 12-22: the system photo picker, then only the chosen photos — tap to leave one out, 再选几张, one
     button 加 N 张 — then per-photo upload progress with retry; no photo-library permission).
   Photos: proto/games/world/assets/xmas/img/sh-*.jpg (read by path only). xm-sh-rockbund from the spec is not on this branch,
   so those tiles reuse the other sh-* photos with a different crop. Cover of an empty album: assets/shanghai-slice.jpg. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const X = P.bcc || {};
  const IMG = (n) => `games/world/assets/xmas/img/${n}.jpg`;
  const ME = '林然';
  const MEET = { id: 'm1219', name: '老楼散步', day: '12月19日 周六', win: '12月19日 14:00–17:30', cover: 'assets/shanghai-slice.jpg' };
  const PEOPLE = ['林然', '乔乔', '周也', '小满'];
  const ph = (id, n, who, at, pos) => ({ id, src: IMG(n), who, at, pos: pos || 'center' });
  const BASE = [
    ph('p1', 'sh-bulgari', '乔乔', '第 1 站 · 老商会'), ph('p2', 'sh-xintiandi', '林然', '第 3 站 · 新天地'),
    ph('p3', 'sh-lapie', '周也', '第 2 站 · 老公寓'), ph('p4', 'sh-xtd-market', '乔乔', '第 3 站 · 新天地'),
    ph('p5', 'sh-moneyshops', '小满', '第 4 站 · 外滩源', '30% center'), ph('p6', 'sh-moneyshops', '周也', '去第 2 站的路上'),
    ph('p7', 'sh-lapie', '林然', '第 2 站 · 老公寓', '78% 78%'), ph('p8', 'sh-bulgari', '小满', '第 1 站 · 老商会', '50% 90%'),
    ph('p9', 'sh-xtd-market', '林然', '第 4 站 · 外滩源', '12% 20%'),
  ];
  /* owner 12-22: adding photos uses the system photo picker only (no photo-library permission). These are the pictures the
     plain picker sheet below stands in for; the app only ever sees the ones the author picks. */
  const DAY = [
    { id: 'd1', src: IMG('sh-moneyshops'), pos: 'center', t: '14:12', at: '去第 2 站的路上' },
    { id: 'd2', src: IMG('sh-bulgari'), pos: 'center', t: '14:20', at: '第 1 站 · 老商会' },
    { id: 'd3', src: IMG('sh-lapie'), pos: 'center', t: '15:02', at: '第 2 站 · 老公寓' },
    { id: 'd4', src: IMG('sh-xintiandi'), pos: 'center', t: '16:05', at: '第 3 站 · 新天地' },
    { id: 'd5', src: IMG('sh-xtd-market'), pos: 'center', t: '16:31', at: '第 3 站 · 新天地' },
    { id: 'd6', src: IMG('sh-lapie'), pos: '20% 30%', t: '17:14', at: '第 4 站 · 外滩源' },
  ];
  const OTHER = [
    { id: 'o1', src: 'assets/home-bg.jpg', pos: 'center', t: '12月18日', at: '' },
    { id: 'o2', src: 'assets/city-camera.jpg', pos: 'center', t: '12月17日', at: '' },
    { id: 'o3', src: 'assets/flavor-tour.jpg', pos: 'center', t: '12月15日', at: '' },
    { id: 'o4', src: 'assets/treasure-hunter.jpg', pos: 'center', t: '12月12日', at: '' },
  ];
  const PATHS = {
    back: 'M15 5l-7 7 7 7', x: 'M6 6l12 12M18 6L6 18', check: 'M5 12.5l4.5 4.5L19 7', plus: 'M12 5v14M5 12h14',
    share: 'M12 15V4M8 7.5L12 3.5l4 4M6.5 11H6a1.5 1.5 0 00-1.5 1.5V18A1.5 1.5 0 006 19.5h12a1.5 1.5 0 001.5-1.5v-5.5A1.5 1.5 0 0018 11h-.5',
    chev: 'M9 6l6 6-6 6', lock: 'M7 11V8a5 5 0 0110 0v3M6 11h12v9H6z', retry: 'M4 12a8 8 0 1 0 2.3-5.6M4 4v4h4',
  };
  const ic = (n) => n === 'dots'
    ? '<svg class="ma-i" viewBox="0 0 24 24" aria-hidden="true"><path d="M5.5 12h.01M12 12h.01M18.5 12h.01" stroke-width="3"/></svg>'
    : `<svg class="ma-i" viewBox="0 0 24 24" aria-hidden="true"><path d="${PATHS[n]}"/></svg>`;
  const bg = (p) => `background-image:url(${p.src});--p:${p.pos || 'center'}`;
  const label = (p) => `${p.who}拍的，${p.at}`;
  const RM = () => !!document.querySelector('#phone.reduce-motion, .phone.reduce-motion') || (window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches);

  /* ---------- rules (the native page has the same rules with unit tests) ---------- */
  // who may remove what: own photo → delete; host → remove any; anyone else who took part → ask for a take-down
  // 12-22 review: own photo → ⋯ offers 存到手机 and 删除 ('mine'); other people's photos can only be looked at.
  const removeKind = (p, viewer, role) => (p.who === viewer ? 'mine' : role === 'host' ? 'host' : 'take');
  const REASON = '客服看过：照片里的人不同意公开。';
  const LINK = 'chein.app/a/k7Q2';
  const people = (list) => PEOPLE.filter((n) => list.some((p) => p.who === n));

  /* ---------- one model per state (the review panel always shows the canonical state; flows then change it in place) ---------- */
  function seed(state) {
    const s = { list: BASE.slice(), flt: '', role: 'member', open: null, sheet: null, hidden: [], link: null, pick: null };
    const hide = (id, appeal) => { s.hidden = [{ p: BASE.find((x) => x.id === id), appeal: appeal || null }]; s.list = s.list.filter((x) => x.id !== id); };
    const pick = (sel, up) => ({ sel: sel || [], up: up || null });
    switch (state) {
      case 'person': s.flt = '乔乔'; break;
      case 'photo': s.open = 'p1'; break;
      case 'takedown': s.open = 'p4'; s.sheet = 'take'; break;
      case 'removed': s.list = s.list.filter((p) => p.id !== 'p4'); break;
      case 'own-photo': s.open = 'p7'; s.sheet = 'mine'; break;
      case 'host': s.role = 'host'; s.open = 'p3'; s.sheet = 'host'; break;
      case 'host-share': s.role = 'host'; s.link = { url: LINK, h: 72 }; s.sheet = 'share'; break;
      case 'notice': hide('p7'); s.sheet = 'notice'; break;
      case 'appeal': hide('p7'); s.sheet = 'appeal'; break;
      case 'appeal-pending': hide('p7', { status: 'pending' }); s.sheet = 'notice'; break;
      case 'appeal-kept': hide('p7', { status: 'kept', reason: REASON }); s.sheet = 'notice'; break;
      case 'appeal-restored': s.hidden = [{ p: BASE.find((x) => x.id === 'p7'), appeal: { status: 'restored' } }]; s.sheet = 'notice'; break;
      case 'empty': s.list = []; break;
      case 'one-person': s.list = BASE.filter((p) => p.who === ME); break;
      case 'add-none': s.sys = { tmp: [] }; break;
      case 'add-some': s.pick = pick(['d2', 'd4']); break;
      case 'uploading': s.pick = pick(['d2', 'd4'], { d2: { p: 100, st: 'done' }, d4: { p: 45, st: 'run' } }); break;
      case 'upload-failed': s.pick = pick(['d2', 'd4'], { d2: { p: 100, st: 'done' }, d4: { p: 40, st: 'fail' } }); break;
      default: break;
    }
    return s;
  }
  const vis = (s) => s.list.filter((p) => !s.flt || p.who === s.flt);
  const byId = (s, id) => s.list.find((p) => p.id === id) || null;

  /* ---------- pieces ---------- */
  const sub = (s) => {
    const n = s.list.length;
    return n ? `${MEET.day} · ${n} 张 · ${people(s.list).length} 个人拍的` : `${MEET.day} · 还没有照片`;
  };
  const hero = (s) => {
    const c = s.list[0] || { src: MEET.cover, pos: 'center' };
    return `<div class="ma-hero" style="${bg(c)}"><div class="ma-t"><b>${esc(MEET.name)}</b><small>${esc(sub(s))}</small></div></div>`;
  };
  const acts = (s) => `<div class="ma-act"><button type="button" class="ma-wb" data-ma="add">${ic('plus')}加照片</button>${s.list.length && s.role === 'host'
    ? `<button type="button" class="ma-xb ma-big" aria-label="分享相册" data-ma="share">${ic('share')}</button>` : ''}</div>`;
  const APPEAL = { pending: '申诉正在看', kept: '不恢复', restored: '已恢复' };
  /* the photographer's own hidden photos: one row each, opens the notice */
  const hid = (s) => (s.hidden.length ? `<div class="ma-hids">${s.hidden.map((h, i) => `<button type="button" class="ma-hid" data-ma="notice" data-h="${i}"><i style="background-image:url(${h.p.src});background-position:${h.p.pos}"></i><span><b>${h.appeal && h.appeal.status === 'restored' ? '照片已恢复' : '一张照片已隐藏'}</b><small>${h.appeal ? APPEAL[h.appeal.status] : '可以申诉'}</small></span>${ic('chev')}</button>`).join('')}</div>` : '');
  const avatar = (n) => (n === ME ? '<i class="ma-me"></i>' : `<i>${esc(n[0])}</i>`);
  const ppl = (s) => {
    const ps = people(s.list); if (!ps.length) return '';
    return `<div class="ma-ppl" role="group" aria-label="拍的人">${ps.map((n) => `<button type="button" data-w="${esc(n)}" class="${s.flt === n ? 'on' : ''}${s.flt && s.flt !== n ? ' dim' : ''}" aria-pressed="${s.flt === n}">${avatar(n)}${esc(n)}</button>`).join('')}</div>`;
  };
  const big = (i) => i === 0 || (i >= 4 && (i - 4) % 7 === 0);
  const mos = (s) => `<div class="ma-mos">${vis(s).map((p, i) => `<button type="button" data-i="${p.id}" class="${big(i) ? 'b2' : ''}" aria-label="${esc(label(p))}" style="${bg(p)}"></button>`).join('')}</div>`;
  const strip = (s, cur) => vis(s).map((p) => `<i data-j="${p.id}" class="${p.id === cur ? 'on' : ''}" style="background-image:url(${p.src})"></i>`).join('');
  const viewer = (s) => {
    const p = s.open && byId(s, s.open);
    return `<div class="ma-vwr${p ? ' on' : ''}${s.sheet && p ? ' op' : ''}" role="dialog" aria-modal="true" aria-label="照片" aria-hidden="${p ? 'false' : 'true'}">
      <div class="ma-tp"><button type="button" class="ma-xb" data-ma="close" aria-label="关闭">${ic('x')}</button><button type="button" class="ma-xb" data-ma="more" aria-label="更多">${ic('dots')}</button></div>
      <div class="ma-pic" role="img" tabindex="0" aria-roledescription="照片" aria-label="${p ? esc(label(p)) : ''}" style="${p ? bg(p) : ''}"></div>
      <button type="button" class="ma-sr" data-ma="prev">上一张</button><button type="button" class="ma-sr" data-ma="next">下一张</button>
      <div class="ma-wh">${p ? `${avatar(p.who)}<div><b>${esc(p.who)}</b><small>${esc(p.at)}</small></div>` : ''}</div>
      <div class="ma-strip" aria-hidden="true">${p ? strip(s, p.id) : ''}</div></div>`;
  };
  const head = (t) => `<div class="ma-hx"><b id="ma-shx-t">${t}</b><button type="button" class="ma-rb" data-ma="shut" aria-label="关闭">${ic('x')}</button></div>`;
  const ths = (p, line) => `<div class="ma-ths"><i style="background-image:url(${p.src});background-position:${p.pos}"></i><span>${line}</span></div>`;
  const sheetBody = (s) => {
    const k = s.sheet; if (!k) return '';
    if (k === 'share') {
      return s.link
        ? `${head('分享相册')}<div class="ma-link"><b>${esc(s.link.url)}</b><small>只有参加的人能打开 · ${s.link.h} 小时后失效</small></div>
          <button type="button" class="ma-wb"${X.share ? X.share({ title: MEET.name, sub: `${MEET.day} · 聚会相册`, img: (s.list[0] || {}).src || MEET.cover }) : ''}>发送</button>
          <button type="button" class="ma-tx" data-ma="share-revoke">收回链接</button>`
        : `${head('分享相册')}<p class="ma-p">只有参加的人能打开。</p><button type="button" class="ma-wb" data-ma="share-make">生成链接</button>`;
    }
    if (k === 'notice' || k === 'appeal') {
      const h = s.hidden[0]; if (!h) return '';
      if (k === 'appeal') {
        return `${head('申诉')}${ths(h.p, '说说为什么应该恢复。<br>只能提交一次。')}
          <label class="ma-ta"><textarea id="ma-appeal" maxlength="500" rows="4" aria-label="申诉理由" placeholder="写点什么">${esc(s.draft || '')}</textarea><small id="ma-appeal-n">${(s.draft || '').length} / 500</small></label>
          <button type="button" class="ma-wb${(s.draft || '').trim() ? '' : ' off'}" data-ma="appeal-send"${(s.draft || '').trim() ? '' : ' aria-disabled="true"'}>提交</button>`;
      }
      const a = h.appeal;
      const T = !a ? ['一张照片已隐藏', '有人请求撤下，大家已经看不到它。<br>申诉有结论前，它会一直隐藏。']
        : a.status === 'pending' ? ['申诉正在看', '有结论会通知你。<br>在那之前，它会一直隐藏。']
          : a.status === 'kept' ? ['不恢复', esc(a.reason || '')]
            : ['已恢复', '大家又能看到它了。'];
      return `${head(T[0])}${ths(h.p, T[1])}${!a ? '<button type="button" class="ma-wb" data-ma="appeal-open">申诉</button><button type="button" class="ma-tx" data-ma="shut">知道了</button>' : '<button type="button" class="ma-wb" data-ma="shut">知道了</button>'}`;
    }
    const p = byId(s, s.open); if (!p) return '';
    if (k === 'mine') {
      return `${head('你拍的照片')}${ths(p, esc(p.at))}<button type="button" class="ma-wb" data-ma="mine-save">存到手机</button><button type="button" class="ma-wb ma-dk" data-ma="mine-delete">删除</button>`;
    }
    const T = {
      take: ['撤下这张照片？', `大家马上看不到它。<br>${esc(p.who)}会收到通知，不会知道是谁提的。`, '照片里有我，撤下'],
      delete: ['删除这张照片？', '大家都看不到了。', '删除'],
      host: ['移除这张照片？', `大家马上看不到它。<br>${esc(p.who)}会收到通知。`, '移除'],
    }[k];
    return `${head(T[0])}${ths(p, T[1])}<button type="button" class="ma-wb" data-ma="confirm">${T[2]}</button>`;
  };
  const sheet = (s) => `<button type="button" class="ma-dim${s.sheet ? ' on' : ''}" data-ma="shut" aria-label="关闭" tabindex="-1"></button>
    <div class="ma-shx${s.sheet ? ' on' : ''}" role="dialog" aria-modal="true" aria-labelledby="ma-shx-t">${sheetBody(s)}</div>`;

  const LIB = DAY.concat(OTHER);
  const pickItem = (id) => LIB.find((x) => x.id === id);
  const pickerBody = (k) => {
    if (!k) return '';
    if (k.up) {
      const ids = k.sel; const done = ids.filter((id) => k.up[id].st === 'done').length; const fail = ids.filter((id) => k.up[id].st === 'fail').length;
      const head = fail ? `有 ${fail} 张<br>上传失败` : `正在加<br>${ids.length} 张`;
      return `<div class="ma-pscroll"><div class="ma-bigt">${head}</div><div class="ma-bigs" aria-live="polite">${done} / ${ids.length} 已添加</div>
        <div class="ma-ups">${ids.map((id) => { const it = pickItem(id); const u = k.up[id];
          const tail = u.st === 'fail' ? `<button type="button" class="ma-rb ma-retry" data-ma="retry" data-u="${id}" aria-label="重试这张">${ic('retry')}</button>`
            : u.st === 'done' ? `<span class="ma-ok" aria-label="已添加">${ic('check')}</span>` : `<em>${Math.round(u.p)}%</em>`;
          const nth = `第 ${ids.indexOf(id) + 1} 张`;
          return `<div class="ma-up${u.st === 'fail' ? ' fail' : ''}" data-u="${id}"><i style="background-image:url(${it.src});background-position:${it.pos}"></i><div class="ma-upm"><b>${nth}</b><span class="ma-bar" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="${Math.round(u.p)}" aria-label="${nth}"><u style="width:${u.p}%"></u></span><small>${u.st === 'fail' ? '上传失败' : u.st === 'done' ? '已添加' : '上传中'}</small></div>${tail}</div>`;
        }).join('')}</div></div>
        <div class="ma-bt2">${fail ? '<button type="button" class="ma-wb" data-ma="retry">重试</button>' : '<button type="button" class="ma-wb off" disabled>上传中…</button>'}</div>`;
    }
    /* only the chosen photos: tap one to leave it out, 再选几张 opens the picker again */
    const n = k.sel.length;
    return `<div class="ma-pscroll"><div class="ma-bigt">加 ${n} 张</div>
      <div class="ma-g3">${k.sel.map((id) => { const it = pickItem(id); return `<button type="button" data-k="${id}" class="on" aria-pressed="true" aria-label="选中的照片，轻点不加这张"><u style="background-image:url(${it.src});--p:${it.pos}"></u><em>${ic('check')}</em></button>`; }).join('')}</div>
      <button type="button" class="ma-tx ma-more" data-ma="pick-more">再选几张</button></div>
      <div class="ma-bt2"><button type="button" class="ma-wb${n ? '' : ' off'}" data-ma="upload"${n ? '' : ' aria-disabled="true"'}>加 ${n} 张</button></div>`;
  };
  /* the system photo picker, drawn as a plain picker sheet: 取消 / 照片 / 添加, ordered selection */
  const sysBody = (t) => `<div class="ma-syh"><button type="button" class="ma-syb" data-ma="sys-cancel">取消</button><b>照片</b><button type="button" class="ma-syb ma-sya" data-ma="sys-add"${t.length ? '' : ' disabled'}>添加${t.length ? `（${t.length}）` : ''}</button></div>
    <div class="ma-syg">${LIB.map((it) => { const n = t.indexOf(it.id) + 1; return `<button type="button" data-s="${it.id}" class="${n ? 'on' : ''}" aria-pressed="${!!n}" aria-label="照片"><u style="background-image:url(${it.src});--p:${it.pos}"></u><em>${n || ''}</em></button>`; }).join('')}</div>`;
  const sys = (s) => `<div class="ma-sys${s.sys ? ' on' : ''}" role="dialog" aria-modal="true" aria-label="照片" aria-hidden="${s.sys ? 'false' : 'true'}">${s.sys ? sysBody(s.sys.tmp) : ''}</div>`;
  const picker = (s) => `<div class="ma-pck${s.pick ? ' on' : ''}" role="dialog" aria-modal="true" aria-label="加照片" aria-hidden="${s.pick ? 'false' : 'true'}">
    <div class="ma-hd2"><button type="button" class="ma-xb ma-solid" data-ma="pclose" aria-label="关闭">${ic('x')}</button></div>
    <div class="ma-pbody">${pickerBody(s.pick)}</div></div>`;

  const album = (s) => `<button type="button" class="ma-xb ma-back" data-back aria-label="返回">${ic('back')}</button>
    <div class="ma-veil" aria-hidden="true"><b>${esc(MEET.name)}</b></div>
    <div class="ma-scroll">${hero(s)}${acts(s)}${hid(s)}${ppl(s)}${s.list.length ? mos(s) : ''}</div>
    ${viewer(s)}${picker(s)}${sys(s)}${sheet(s)}`;

  const plain = (inner) => `<button type="button" class="ma-xb ma-back" data-back aria-label="返回">${ic('back')}</button><div class="ma-plain">${inner}</div>`;
  function html(state) {
    if (state === 'loading') {
      return `<button type="button" class="ma-xb ma-back" data-back aria-label="返回">${ic('back')}</button><div class="ma-scroll" aria-busy="true" aria-label="正在加载相册"><div class="ma-sk ma-hero"></div>
        <div class="ma-act"><span class="ma-sk ma-skb"></span><span class="ma-sk ma-skc"></span><span class="ma-sk ma-skc"></span></div>
        <div class="ma-ppl">${'<span class="ma-sk ma-ska"></span>'.repeat(4)}</div><div class="ma-mos">${Array.from({ length: 9 }, (_, i) => `<span class="ma-sk${big(i) ? ' b2' : ''}"></span>`).join('')}</div></div>`;
    }
    if (state === 'error') return plain(`<b>相册没加载出来</b><small>${esc(MEET.name)} · ${esc(MEET.day)}</small><button type="button" class="ma-wb" data-ma="reload">重试</button>`);
    if (state === 'not-participant') return plain(`<span class="ma-lk">${ic('lock')}</span><b>只有参加的人能看</b><small>${esc(MEET.name)} · ${esc(MEET.day)}</small><button type="button" class="ma-wb" data-back>返回</button>`);
    if (state === 'not-open') return plain(`<b>相册还没开放</b><small>${esc(MEET.name)} · 这个功能还在准备</small><button type="button" class="ma-wb" data-back>返回</button>`);
    return album(seed(state));
  }

  P.page({
    id: 'meetup-album', title: '聚会相册', area: '俱乐部 · 聚会（新）', route: null, parent: 'club-event',
    nav: false, large: false, dockHide: true,
    states: ['normal', 'person', 'photo', 'takedown', 'removed', 'own-photo', 'host', 'host-share', 'notice', 'appeal', 'appeal-pending', 'appeal-kept', 'appeal-restored', 'add-none', 'add-some', 'uploading', 'upload-failed', 'empty', 'one-person', 'not-participant', 'loading', 'error', 'not-open'],
    render: ({ state }) => `<div class="meetup-album" tabindex="-1">${html(state)}</div>`,
    bind: (screen, ctx) => {
      const root = screen.querySelector('.meetup-album'); if (!root) return;
      const tb = document.getElementById('tabbar'); if (tb) requestAnimationFrame(() => { if (root.isConnected) tb.classList.add('hide'); });
      const $ = (q) => root.querySelector(q);
      root.addEventListener('scroll', () => { root.scrollTop = 0; root.scrollLeft = 0; }); // overlays are pinned to the root; never let focus scroll it
      if (ctx.state === 'error') { root.addEventListener('click', (e) => { const b = e.target.closest('[data-ma="reload"]'); if (!b) return; b.textContent = '正在加载'; b.disabled = true; setTimeout(() => { if (root.isConnected) P.nav.setState('normal'); }, 700); }); return; }
      if (['loading', 'not-participant', 'not-open'].includes(ctx.state)) return;
      const s = seed(ctx.state);
      if (ctx.state === 'removed') setTimeout(() => { if (root.isConnected) P.toast('已撤下，大家都看不到了'); }, 350);

      /* ----- album paint ----- */
      const paintAlbum = () => {
        const sc = $('.ma-scroll'); const y = sc.scrollTop;
        sc.innerHTML = hero(s) + acts(s) + hid(s) + ppl(s) + (s.list.length ? mos(s) : '');
        sc.scrollTop = y; onScroll();
      };
      const paintMos = () => {
        const m = $('.ma-mos'); if (!m) return paintAlbum();
        m.outerHTML = mos(s);
        const m2 = $('.ma-mos'); if (!RM()) m2.animate([{ opacity: 0.4 }, { opacity: 1 }], { duration: 260 });
        root.querySelectorAll('.ma-ppl button').forEach((b) => { const on = b.dataset.w === s.flt; b.classList.toggle('on', on); b.classList.toggle('dim', !!s.flt && !on); b.setAttribute('aria-pressed', String(on)); });
      };
      /* title fades out of the photo and appears small at the top */
      const onScroll = () => { const sc = $('.ma-scroll'); const k = Math.max(0, Math.min(1, (sc.scrollTop - 150) / 60)); $('.ma-veil').style.opacity = k; const t = $('.ma-hero .ma-t'); if (t) t.style.opacity = 1 - k; };
      $('.ma-scroll').addEventListener('scroll', onScroll, { passive: true });

      /* ----- viewer ----- */
      const V = $('.ma-vwr'); const pic = $('.ma-pic');
      const paintViewer = () => {
        const p = byId(s, s.open); if (!p) return;
        pic.setAttribute('style', bg(p)); pic.setAttribute('aria-label', label(p));
        $('.ma-wh').innerHTML = `${avatar(p.who)}<div><b>${esc(p.who)}</b><small>${esc(p.at)}</small></div>`;
        $('.ma-strip').innerHTML = strip(s, p.id);
      };
      const open = (id, tile) => {
        s.open = id; paintViewer(); V.classList.add('on'); V.setAttribute('aria-hidden', 'false');
        if (tile && !RM()) {
          const a = tile.getBoundingClientRect(); const r = pic.getBoundingClientRect();
          pic.animate([{ transform: `translate(${a.left + a.width / 2 - r.left - r.width / 2}px,${a.top + a.height / 2 - r.top - r.height / 2}px) scale(${a.width / r.width},${a.height / r.height})`, borderRadius: '8px' }, { transform: 'none', borderRadius: 0 }], { duration: 420, easing: 'cubic-bezier(.2,.9,.25,1)' });
        }
        setTimeout(() => pic.focus({ preventScroll: true }), 30);
      };
      const close = () => {
        const id = s.open; s.open = null; s.sheet = null; V.classList.remove('on', 'op'); V.setAttribute('aria-hidden', 'true'); pic.style.transform = ''; V.style.background = '';
        paintSheet(); const t = id && root.querySelector(`.ma-mos [data-i="${id}"]`); if (t) t.focus({ preventScroll: true });
      };
      const step = (k) => {
        const v = vis(s); const j = v.findIndex((p) => p.id === s.open) + k;
        if (j < 0 || j >= v.length) { if (!RM()) pic.animate([{ transform: pic.style.transform || 'none' }, { transform: 'none' }], { duration: 260, easing: 'cubic-bezier(.2,.9,.25,1.1)' }); pic.style.transform = ''; return; }
        s.open = v[j].id; pic.style.transform = ''; paintViewer();
        if (!RM()) pic.animate([{ transform: `translateX(${k * 320}px)` }, { transform: 'none' }], { duration: 320, easing: 'cubic-bezier(.2,.85,.25,1)' });
      };
      /* swipe left / right for the next photo, pull down to close */
      let x0 = null, y0 = 0, dx = 0, dy = 0, axis = '';
      pic.addEventListener('pointerdown', (e) => { if (s.sheet) return; x0 = e.clientX; y0 = e.clientY; dx = dy = 0; axis = ''; try { pic.setPointerCapture(e.pointerId); } catch (_) { /* synthetic */ } });
      pic.addEventListener('pointermove', (e) => {
        if (x0 === null) return; dx = e.clientX - x0; dy = e.clientY - y0;
        if (!axis && Math.hypot(dx, dy) > 8) axis = Math.abs(dx) > Math.abs(dy) ? 'x' : (dy > 0 ? 'y' : 'x');
        if (axis === 'x') pic.style.transform = `translateX(${dx}px)`;
        if (axis === 'y') { const d = Math.max(0, dy); pic.style.transform = `translateY(${d}px) scale(${1 - Math.min(0.25, d / 1200)})`; V.style.background = `rgba(0,0,0,${1 - Math.min(0.6, d / 400)})`; }
      });
      const up = () => {
        if (x0 === null) return; x0 = null;
        if (axis === 'y') { if (dy > 110) { close(); return; } V.style.background = ''; }
        if (axis === 'x' && Math.abs(dx) > 60) { step(dx < 0 ? 1 : -1); return; }
        if (axis && !RM()) pic.animate([{ transform: pic.style.transform || 'none' }, { transform: 'none' }], { duration: 240, easing: 'cubic-bezier(.2,.9,.25,1.1)' });
        pic.style.transform = '';
      };
      pic.addEventListener('pointerup', up); pic.addEventListener('pointercancel', up);
      root.addEventListener('keydown', (e) => {
        if (s.sheet && e.key === 'Escape') { s.sheet = null; paintSheet(); return; }
        if (s.sys && e.key === 'Escape') { closeSys(); return; }
        if (s.pick && e.key === 'Escape') { closePicker(); return; }
        if (!s.open) return;
        if (e.key === 'ArrowRight') step(1); else if (e.key === 'ArrowLeft') step(-1); else if (e.key === 'Escape') close();
      });

      /* ----- sheet (take down / delete / host remove / photographer notice) ----- */
      const paintSheet = () => {
        const on = !!s.sheet; const dim = $('.ma-dim'); const sh = $('.ma-shx');
        if (on) sh.innerHTML = sheetBody(s);
        dim.classList.toggle('on', on); sh.classList.toggle('on', on); V.classList.toggle('op', on && !!s.open);
        if (on) setTimeout(() => { const b = sh.querySelector('.ma-wb'); if (b) b.focus({ preventScroll: true }); }, 60);
      };
      const confirm = () => {
        const k = s.sheet; const id = s.open; s.list = s.list.filter((p) => p.id !== id);
        if (s.flt && !s.list.some((p) => p.who === s.flt)) s.flt = '';
        close(); paintAlbum();
        P.toast(k === 'take' ? '已撤下，大家都看不到了' : k === 'host' ? '已移除' : '已删除');
      };

      /* ----- add photos ----- */
      const Pk = $('.ma-pck');
      const paintPicker = () => {
        $('.ma-pbody').innerHTML = pickerBody(s.pick);
      };
      const openPicker = (sel) => { s.pick = { sel, up: null }; paintPicker(); Pk.classList.add('on'); Pk.setAttribute('aria-hidden', 'false'); };
      const Sy = $('.ma-sys');
      const paintSys = () => { Sy.classList.toggle('on', !!s.sys); Sy.setAttribute('aria-hidden', s.sys ? 'false' : 'true'); if (s.sys) Sy.innerHTML = sysBody(s.sys.tmp); };
      const openSys = () => { s.sys = { tmp: [] }; paintSys(); };
      const closeSys = () => { s.sys = null; paintSys(); };
      const closePicker = () => { stopUp(); s.pick = null; Pk.classList.remove('on'); Pk.setAttribute('aria-hidden', 'true'); const b = $('[data-ma="add"]'); if (b) b.focus({ preventScroll: true }); };
      let timer = null; const stopUp = () => { if (timer) clearInterval(timer); timer = null; };
      const finish = () => {
        const k = s.pick; const ids = k.sel; stopUp();
        const fresh = ids.map((id, i) => { const it = pickItem(id); return { id: `u${Date.now()}${i}`, src: it.src, pos: it.pos, who: ME, at: it.at || '聚会那天' }; });
        s.list = s.list.concat(fresh); s.flt = '';
        setTimeout(() => { if (!root.isConnected) return; closePicker(); paintAlbum(); P.toast(`已加 ${ids.length} 张`); }, 380);
      };
      const tick = () => {
        if (!root.isConnected || !s.pick || !s.pick.up) return stopUp();
        const k = s.pick; let busy = false;
        k.sel.forEach((id, i) => { const u = k.up[id]; if (u.st !== 'run') return; busy = true; u.p = Math.min(100, u.p + (i % 2 ? 4 : 6)); if (u.p >= 100) u.st = 'done'; });
        k.sel.forEach((id) => { const row = root.querySelector(`.ma-up[data-u="${id}"]`); const u = k.up[id]; if (!row) return;
          row.querySelector('.ma-bar u').style.width = u.p + '%'; row.querySelector('.ma-bar').setAttribute('aria-valuenow', Math.round(u.p));
          const em = row.querySelector('em'); if (em) em.textContent = Math.round(u.p) + '%';
          if (u.st === 'done' && !row.querySelector('.ma-ok')) paintPicker(); });
        if (!busy) { stopUp(); if (k.sel.every((id) => k.up[id].st === 'done')) finish(); }
      };
      const runUp = () => { stopUp(); timer = setInterval(tick, 110); };
      if (s.pick && s.pick.up && Object.values(s.pick.up).some((u) => u.st === 'run')) runUp();

      root.addEventListener('input', (e) => {
        if (e.target.id !== 'ma-appeal') return;
        s.draft = e.target.value; const n = s.draft.trim().length; const b = $('[data-ma="appeal-send"]');
        $('#ma-appeal-n').textContent = `${s.draft.length} / 500`; b.classList.toggle('off', !n); if (n) b.removeAttribute('aria-disabled'); else b.setAttribute('aria-disabled', 'true');
      });
      root.addEventListener('click', (e) => {
        const a = e.target.closest('[data-ma]'); const act = a && a.dataset.ma;
        const tile = e.target.closest('.ma-mos [data-i]'); if (tile) { open(tile.dataset.i, tile); return; }
        const who = e.target.closest('.ma-ppl [data-w]'); if (who) { s.flt = s.flt === who.dataset.w ? '' : who.dataset.w; paintMos(); return; }
        const th = e.target.closest('.ma-strip [data-j]'); if (th) { s.open = th.dataset.j; paintViewer(); return; }
        const k = e.target.closest('.ma-g3 [data-k]');
        if (k && s.pick && !s.pick.up) { s.pick.sel = s.pick.sel.filter((x) => x !== k.dataset.k); paintPicker(); P.haptic && P.haptic('selection'); return; }
        const sy = e.target.closest('.ma-syg [data-s]');
        if (sy && s.sys) { const id = sy.dataset.s; const t = s.sys.tmp; s.sys.tmp = t.includes(id) ? t.filter((x) => x !== id) : t.concat(id); paintSys(); return; }
        switch (act) {
          case 'add': openSys(); break;
          case 'pick-more': openSys(); break;
          case 'sys-cancel': closeSys(); break;
          case 'sys-add': { const t = s.sys ? s.sys.tmp : []; closeSys(); if (!t.length) break;
            if (s.pick && !s.pick.up) { s.pick.sel = s.pick.sel.concat(t.filter((x) => !s.pick.sel.includes(x))); paintPicker(); } else openPicker(t); break; }
          case 'share': s.sheet = 'share'; paintSheet(); break;
          case 'share-make': s.link = { url: LINK, h: 72 }; paintSheet(); P.haptic && P.haptic('success'); break;
          case 'share-revoke': s.link = null; s.sheet = null; paintSheet(); P.toast('链接已收回，打不开了'); break;
          case 'notice': s.sheet = 'notice'; paintSheet(); break;
          case 'appeal-open': s.draft = ''; s.sheet = 'appeal'; paintSheet(); setTimeout(() => { const t = $('#ma-appeal'); if (t) t.focus({ preventScroll: true }); }, 420); break;
          case 'appeal-send': { const text = (s.draft || '').trim(); if (!text) { P.toast('先写几句'); break; } a.disabled = true; a.textContent = '正在提交';
            setTimeout(() => { if (!root.isConnected) return; s.hidden[0].appeal = { status: 'pending', text }; s.draft = ''; s.sheet = 'notice'; paintSheet(); paintAlbum(); P.toast('申诉已提交'); }, 700); break; }
          case 'mine-save': { if (a.disabled) break; a.disabled = true; a.textContent = '正在存'; setTimeout(() => { if (!root.isConnected) return; s.sheet = null; paintSheet(); P.toast('已存到手机'); }, 800); break; }
          case 'mine-delete': s.sheet = 'delete'; paintSheet(); break;
          case 'close': close(); break;
          case 'prev': step(-1); break;
          case 'next': step(1); break;
          case 'more': { const p = byId(s, s.open); if (!p) break; s.sheet = removeKind(p, ME, s.role); paintSheet(); break; }
          case 'shut': s.sheet = null; paintSheet(); break;
          case 'confirm': confirm(); break;
          case 'pclose': closePicker(); break;
          case 'upload': { const n = s.pick.sel.length; if (!n) { P.toast('先选几张'); break; } s.pick.up = {}; s.pick.sel.forEach((id) => { s.pick.up[id] = { p: 0, st: 'run' }; }); paintPicker(); runUp(); break; }
          case 'retry': { const ids = a.dataset.u ? [a.dataset.u] : s.pick.sel.filter((id) => s.pick.up[id].st === 'fail'); ids.forEach((id) => { s.pick.up[id] = { p: s.pick.up[id].p, st: 'run' }; }); paintPicker(); runUp(); break; }
          default: break;
        }
      });
    },
  });

  /* review panel names for the states this page adds */
  P.stateNames = P.stateNames || {};
  Object.entries({ person: '只看一个人', photo: '一张照片', takedown: '请求撤下', removed: '已撤下', 'own-photo': '自己的照片 · 存到手机 / 删除', host: '主办 · 移除', 'host-share': '主办 · 分享链接', notice: '拍的人收到通知', appeal: '写申诉',
    'appeal-pending': '申诉 · 正在看', 'appeal-kept': '申诉 · 不恢复', 'appeal-restored': '申诉 · 已恢复',
    'add-none': '加照片 · 系统选择器', 'add-some': '加照片 · 选好的几张', uploading: '上传中', 'upload-failed': '上传失败', 'one-person': '只有一个人的照片', 'not-participant': '没参加', 'not-open': '还没开放' })
    .forEach(([k, v]) => { if (!P.stateNames[k]) P.stateNames[k] = v; });

  /* ---------- styles (ported from the spec, every rule under .meetup-album) ---------- */
  const st = document.createElement('style');
  st.textContent = `
.meetup-album{position:absolute;inset:0;background:#000;color:#fff;overflow:hidden;overflow:clip;outline:0}
.meetup-album button{font:inherit;-webkit-tap-highlight-color:transparent;transition:transform .16s cubic-bezier(.2,.8,.2,1)}
.meetup-album button:active{transform:scale(.97)}
.meetup-album :focus-visible{outline:2px solid #fff;outline-offset:2px}
.meetup-album .ma-i{width:19px;height:19px;stroke:currentColor;fill:none;stroke-width:1.7;stroke-linecap:round;stroke-linejoin:round;flex:0 0 auto}
.meetup-album .ma-sr{position:absolute;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0);white-space:nowrap;border:0;padding:0}
.meetup-album .ma-xb{width:38px;height:38px;border-radius:50%;background:rgba(30,30,32,.62);-webkit-backdrop-filter:blur(16px);backdrop-filter:blur(16px);color:#fff;border:0;display:flex;align-items:center;justify-content:center;cursor:pointer;flex:0 0 auto;padding:0}
.meetup-album .ma-back{position:absolute;left:14px;top:52px;z-index:11}
.meetup-album .ma-wb{height:54px;border-radius:27px;background:#fff;color:#000;font-weight:600;font-size:16.5px;display:flex;align-items:center;justify-content:center;gap:8px;border:0;width:100%;cursor:pointer}
.meetup-album .ma-wb.off{background:#2c2c2e;color:#a1a1a6}
.meetup-album .ma-scroll{position:absolute;inset:0;overflow-y:auto;overflow-x:hidden;scrollbar-width:none}
.meetup-album .ma-scroll::-webkit-scrollbar{display:none}
.meetup-album .ma-hero{position:relative;height:392px;background-size:cover;background-position:var(--p,center);background-color:#111}
.meetup-album .ma-hero:after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,.4) 0,rgba(0,0,0,0) 26%,rgba(0,0,0,0) 44%,rgba(0,0,0,.86) 88%,#000)}
.meetup-album .ma-t{position:absolute;left:18px;right:18px;bottom:0;z-index:2}
.meetup-album .ma-t b{font-size:40px;font-weight:800;letter-spacing:-.025em;line-height:1.1;display:block}
.meetup-album .ma-t small{color:#d0d0d4;font-size:14px;display:block;margin-top:4px;font-variant-numeric:tabular-nums}
.meetup-album .ma-veil{position:absolute;left:0;right:0;top:0;height:128px;z-index:10;pointer-events:none;opacity:0;background:linear-gradient(180deg,#000 72%,rgba(0,0,0,0))}
.meetup-album .ma-veil b{position:absolute;left:0;right:0;top:60px;text-align:center;font-size:17px;font-weight:600}
.meetup-album .ma-act{display:flex;gap:8px;padding:16px 14px 4px;position:relative;z-index:2}
.meetup-album .ma-act .ma-big{width:54px;height:54px;background:#1c1c1e}
.meetup-album .ma-act .ma-big.busy{opacity:.5}
.meetup-album .ma-ppl{display:flex;gap:14px;overflow-x:auto;scrollbar-width:none;padding:14px 16px 12px}
.meetup-album .ma-ppl::-webkit-scrollbar{display:none}
.meetup-album .ma-ppl button{border:0;background:none;color:#a1a1a6;font-size:11.5px;display:flex;flex-direction:column;align-items:center;gap:6px;cursor:pointer;padding:0;flex:0 0 auto;transition:opacity .2s,transform .16s}
.meetup-album .ma-ppl i,.meetup-album .ma-wh i{width:46px;height:46px;border-radius:50%;background:#2c2c2e;color:#fff;display:flex;align-items:center;justify-content:center;font-style:normal;font-weight:700;font-size:16px;flex:0 0 auto}
.meetup-album .ma-ppl i.ma-me,.meetup-album .ma-wh i.ma-me{background:url(assets/avatar.jpg) center/cover}
.meetup-album .ma-ppl button.on i{box-shadow:0 0 0 2.5px #000,0 0 0 4.5px #fff}
.meetup-album .ma-ppl button.on{color:#fff}
.meetup-album .ma-ppl button.dim{opacity:.45}
.meetup-album .ma-mos{display:grid;grid-template-columns:repeat(3,1fr);gap:3px;padding:0 0 40px;grid-auto-rows:104px;grid-auto-flow:dense}
.meetup-album .ma-mos button{border:0;padding:0;background-size:cover;background-position:var(--p,center);cursor:pointer;border-radius:3px;transition:opacity .3s,transform .16s}
.meetup-album .ma-mos .b2{grid-column:span 2;grid-row:span 2}
.meetup-album .ma-vwr{position:absolute;inset:0;z-index:20;background:#000;opacity:0;pointer-events:none;transition:opacity .25s;visibility:hidden}
.meetup-album .ma-vwr.on{opacity:1;pointer-events:auto;visibility:visible}
.meetup-album .ma-pic{position:absolute;left:0;right:0;top:128px;height:400px;background-size:cover;background-position:var(--p,center);cursor:grab;touch-action:none;outline-offset:-2px}
.meetup-album .ma-tp{position:absolute;left:14px;right:14px;top:52px;display:flex;align-items:center;justify-content:space-between;z-index:3}
.meetup-album .ma-tp .ma-xb{background:#1c1c1e}
.meetup-album .ma-wh{position:absolute;left:18px;right:18px;top:548px;display:flex;align-items:center;gap:11px}
.meetup-album .ma-wh i{width:38px;height:38px;font-size:15px}
.meetup-album .ma-wh b{display:block;font-size:16px;font-weight:600;line-height:1.3}
.meetup-album .ma-wh small{color:#a1a1a6;font-size:13px}
.meetup-album .ma-strip{position:absolute;left:0;right:0;bottom:34px;display:flex;gap:3px;justify-content:center}
.meetup-album .ma-strip i{width:26px;height:36px;background-size:cover;background-position:center;border-radius:4px;opacity:.5;transition:all .3s cubic-bezier(.2,.8,.2,1);cursor:pointer}
.meetup-album .ma-strip i.on{width:44px;opacity:1;margin:0 5px}
.meetup-album .ma-dim{position:absolute;inset:0;background:rgba(0,0,0,.28);z-index:38;opacity:0;pointer-events:none;transition:opacity .28s;border:0;width:100%;padding:0}
.meetup-album .ma-dim.on{opacity:1;pointer-events:auto}
.meetup-album .ma-dim:active{transform:none}
.meetup-album .ma-shx{position:absolute;left:8px;right:8px;bottom:8px;border-radius:32px 32px 36px 36px;background:#1c1c1e;color:#fff;z-index:39;padding:16px;transform:translateY(108%);visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1),visibility 0s .42s}
.meetup-album .ma-shx.on{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
.meetup-album .ma-hx{display:flex;align-items:center;justify-content:space-between;gap:10px}
.meetup-album .ma-hx b{font-size:20px;font-weight:700;letter-spacing:-.01em}
.meetup-album .ma-rb{width:34px;height:34px;border-radius:50%;background:#2c2c2e;color:#fff;border:0;display:flex;align-items:center;justify-content:center;padding:0;cursor:pointer;flex:0 0 auto}
.meetup-album .ma-rb .ma-i{width:18px;height:18px}
.meetup-album .ma-ths{display:flex;gap:12px;align-items:center;margin:12px 0 14px;font-size:14.5px;color:#d0d0d4;line-height:1.5}
.meetup-album .ma-ths i{width:64px;height:64px;border-radius:14px;background-size:cover;flex:0 0 auto}
.meetup-album .ma-tx{display:block;margin:10px auto 2px;border:0;background:none;color:#fff;font-size:15px;font-weight:600;padding:10px 14px;cursor:pointer;text-decoration:underline;text-underline-offset:3px}
.meetup-album .ma-pck{position:absolute;inset:0;z-index:30;background:#000;transform:translateY(100%);visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1),visibility 0s .42s}
.meetup-album .ma-pck.on{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
.meetup-album .ma-hd2{position:absolute;left:0;right:0;top:0;padding:52px 14px 12px;z-index:6;display:flex;align-items:center;justify-content:space-between;background:linear-gradient(180deg,#000 70%,rgba(0,0,0,0))}
.meetup-album .ma-solid{background:#1c1c1e}
.meetup-album .ma-pill{width:auto;border-radius:19px;padding:0 15px;font-size:14.5px;font-weight:600}
.meetup-album .ma-pbody{position:absolute;inset:0}
.meetup-album .ma-pscroll{position:absolute;inset:0;overflow-y:auto;scrollbar-width:none}
.meetup-album .ma-pscroll::-webkit-scrollbar{display:none}
.meetup-album .ma-bigt{font-size:33px;font-weight:800;letter-spacing:-.02em;line-height:1.15;padding:110px 18px 4px}
.meetup-album .ma-bigs{color:#8e8e93;font-size:14px;padding:0 18px 16px;font-variant-numeric:tabular-nums}
.meetup-album .ma-g3{display:grid;grid-template-columns:repeat(2,1fr);gap:4px;padding:0 0 120px}
.meetup-album .ma-g3 button{height:150px;border:0;padding:0;background:#000;position:relative;cursor:pointer;overflow:hidden}
.meetup-album .ma-g3 u{position:absolute;inset:0;background-size:cover;background-position:var(--p,center);transition:transform .28s cubic-bezier(.2,.8,.2,1),border-radius .28s}
.meetup-album .ma-g3 button.on u{transform:scale(.86);border-radius:18px}
.meetup-album .ma-g3 em{position:absolute;right:10px;top:10px;width:26px;height:26px;border-radius:50%;box-shadow:inset 0 0 0 2px #fff;background:rgba(0,0,0,.25);display:flex;align-items:center;justify-content:center;color:transparent}
.meetup-album .ma-g3 button.on em{background:#fff;color:#000}
.meetup-album .ma-g3 em .ma-i{width:16px;height:16px;stroke-width:2.4}
.meetup-album .ma-bt2{position:absolute;left:0;right:0;bottom:0;padding:40px 16px 26px;background:linear-gradient(180deg,rgba(0,0,0,0),#000 60%);z-index:6}
.meetup-album .ma-ups{display:flex;flex-direction:column;gap:10px;padding:0 16px 140px}
.meetup-album .ma-up{display:flex;align-items:center;gap:12px;background:#1c1c1e;border-radius:20px;padding:10px 12px 10px 10px}
.meetup-album .ma-up>i{width:56px;height:56px;border-radius:12px;background-size:cover;flex:0 0 auto}
.meetup-album .ma-upm{flex:1;min-width:0;display:flex;flex-direction:column;gap:6px}
.meetup-album .ma-upm b{font-size:14.5px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.meetup-album .ma-upm small{color:#a1a1a6;font-size:12.5px}
.meetup-album .ma-up.fail .ma-upm small{color:#fff}
.meetup-album .ma-bar{display:block;height:4px;border-radius:2px;background:#3a3a3c;overflow:hidden}
.meetup-album .ma-bar u{display:block;height:100%;background:#fff;border-radius:2px;transition:width .12s linear}
.meetup-album .ma-up.fail .ma-bar u{background:#8e8e93}
.meetup-album .ma-up em{font-style:normal;font-size:13px;color:#d0d0d4;width:40px;text-align:right;font-variant-numeric:tabular-nums}
.meetup-album .ma-ok{width:34px;height:34px;border-radius:50%;background:#fff;color:#000;display:flex;align-items:center;justify-content:center}
.meetup-album .ma-ok .ma-i{width:17px;height:17px;stroke-width:2.4}
.meetup-album .ma-retry{background:#fff;color:#000}
.meetup-album .ma-plain{position:absolute;inset:0;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:8px;padding:0 32px;text-align:center}
.meetup-album .ma-plain b{font-size:22px;font-weight:700}
.meetup-album .ma-plain small{color:#a1a1a6;font-size:14px}
.meetup-album .ma-plain .ma-wb{margin-top:18px;max-width:240px}
.meetup-album .ma-lk{width:56px;height:56px;border-radius:50%;background:#1c1c1e;display:flex;align-items:center;justify-content:center;margin-bottom:6px}
.meetup-album .ma-sk{display:block;background:#1c1c1e;position:relative;overflow:hidden}
.meetup-album .ma-sk:after{content:"";position:absolute;inset:0;background:linear-gradient(90deg,rgba(255,255,255,0),rgba(255,255,255,.06),rgba(255,255,255,0));transform:translateX(-100%);animation:meetup-album-sh 1.3s infinite}
.meetup-album .ma-skb{flex:1;height:54px;border-radius:27px}
.meetup-album .ma-skc{width:54px;height:54px;border-radius:50%;flex:0 0 auto}
.meetup-album .ma-ska{width:46px;height:46px;border-radius:50%;flex:0 0 auto}
.meetup-album .ma-mos .ma-sk{border-radius:3px}
.meetup-album .ma-dk{background:#2c2c2e;color:#fff;margin-top:8px}
.meetup-album .ma-p{color:#b0b0b5;font-size:14.5px;line-height:1.5;margin:10px 0 14px}
.meetup-album .ma-link{background:#2c2c2e;border-radius:18px;padding:14px 16px;margin:12px 0 14px;display:flex;flex-direction:column;gap:4px}
.meetup-album .ma-link b{font-size:16px;font-weight:600;font-variant-numeric:tabular-nums}
.meetup-album .ma-link small{color:#a1a1a6;font-size:13px}
.meetup-album .ma-ta{display:block;position:relative;margin:0 0 12px}
.meetup-album .ma-ta textarea{width:100%;box-sizing:border-box;border:0;border-radius:18px;background:#2c2c2e;color:#fff;font:inherit;font-size:15px;line-height:1.5;padding:12px 14px 26px;resize:none;outline:0}
.meetup-album .ma-ta textarea:focus-visible{box-shadow:0 0 0 2px #fff}
.meetup-album .ma-ta small{position:absolute;right:14px;bottom:8px;color:#8e8e93;font-size:12px;font-variant-numeric:tabular-nums}
.meetup-album .ma-hids{display:flex;flex-direction:column;gap:8px;padding:14px 14px 0}
.meetup-album .ma-hid{display:flex;align-items:center;gap:12px;width:100%;border:0;border-radius:20px;background:#1c1c1e;color:#fff;padding:10px 14px 10px 10px;cursor:pointer;text-align:left}
.meetup-album .ma-hid i{width:48px;height:48px;border-radius:12px;background-size:cover;flex:0 0 auto}
.meetup-album .ma-hid span{flex:1;min-width:0;display:flex;flex-direction:column;gap:2px}
.meetup-album .ma-hid b{font-size:15px;font-weight:600}
.meetup-album .ma-hid small{color:#a1a1a6;font-size:13px}
.meetup-album .ma-hid .ma-i{width:16px;height:16px;color:#8e8e93}
.meetup-album .ma-more{margin:14px auto 0}
.meetup-album .ma-sys{position:absolute;left:0;right:0;top:54px;bottom:0;z-index:36;background:#1c1c1e;border-radius:28px 28px 0 0;display:flex;flex-direction:column;transform:translateY(100%);visibility:hidden;transition:transform .42s cubic-bezier(.2,.9,.25,1),visibility 0s .42s}
.meetup-album .ma-sys.on{transform:none;visibility:visible;transition:transform .42s cubic-bezier(.2,.9,.25,1)}
.meetup-album .ma-syh{display:flex;align-items:center;justify-content:space-between;padding:14px 10px 10px}
.meetup-album .ma-syh b{font-size:17px;font-weight:600}
.meetup-album .ma-syb{border:0;background:none;color:#fff;font-size:16px;padding:10px 12px;min-height:44px;cursor:pointer}
.meetup-album .ma-sya{font-weight:600}
.meetup-album .ma-syb:disabled{color:#636366;cursor:default}
.meetup-album .ma-syg{flex:1;overflow-y:auto;display:grid;grid-template-columns:repeat(3,1fr);gap:2px;align-content:start;scrollbar-width:none}
.meetup-album .ma-syg button{aspect-ratio:1;border:0;padding:0;position:relative;background:#000;cursor:pointer}
.meetup-album .ma-syg u{position:absolute;inset:0;background-size:cover;background-position:var(--p,center)}
.meetup-album .ma-syg em{position:absolute;right:6px;bottom:6px;width:24px;height:24px;border-radius:50%;box-shadow:inset 0 0 0 1.5px #fff,0 0 2px rgba(0,0,0,.6);display:flex;align-items:center;justify-content:center;font-style:normal;font-size:13px;font-weight:700;color:#000}
.meetup-album .ma-syg button.on em{background:#fff}
.meetup-album .ma-syg button.on u{opacity:.75}
.reduce-motion .meetup-album .ma-sys{transition:visibility 0s!important}
@keyframes meetup-album-sh{to{transform:translateX(100%)}}
.reduce-motion .meetup-album .ma-shx,.reduce-motion .meetup-album .ma-pck{transition:visibility 0s!important}
.reduce-motion .meetup-album .ma-sk:after{animation:none}
@media (prefers-reduced-motion:reduce){.meetup-album .ma-sys,.meetup-album .ma-shx,.meetup-album .ma-pck{transition:visibility 0s!important}.meetup-album .ma-sk:after{animation:none}.meetup-album .ma-strip i,.meetup-album .ma-g3 u{transition:none}}
`;
  document.head.appendChild(st);
})(window.Proto);
