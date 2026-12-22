/* studio · H7 · 素材库 (studio-media) — photos, clips and audio per station; licence / source tag; replace / move / delete.
   Swift: StudioFieldAssets (closed metadata: id, sha256, size, duration, language, source, mediaType, accessibility;
   a file that fails its hash never plays — the transcript is shown instead), StudioFieldMedia (video muted, text fallback),
   StudioClipPlayer (clip ≤ 30 s, ≤ 10 MB, attribution ≤ 300 chars, no links). */
(function (P) {
  'use strict';
  const H = P.h7;
  const esc = P.esc;
  const ic = P.icon;
  const chev = () => ic('chev', 14).replace('<svg', '<svg class="chev"');

  const ADD = { title: '添加素材', items: [
    { t: '拍照', toast: '已打开相机' },
    { t: '录像（≤ 30 秒）', toast: '已打开相机 · 录像' },
    { t: '录音 / 旁白', push: 'studio-voice' },
    { t: '从相册选择', toast: '已打开相册' },
    { t: '从已审音视频选择', sheet: 'h7-refs' },
  ] };
  const REPLACE = { title: '替换素材', items: [
    { t: '重新拍摄 / 录制', toast: '已打开相机' },
    { t: '从相册选择', toast: '已打开相册' },
    { t: '从已审音视频选择', sheet: 'h7-refs' },
  ] };

  const row = (m, hl) => {
    const k = H.KIND[m.kind];
    const meta = [k.t, m.dur ? H.fmt(m.dur) : '', m.size].filter(Boolean).join(' · ');
    return `<button class="h7-row" data-kind="${m.kind}" data-station="${m.station}" data-mid="${m.id}" data-sheet="item"${hl && (m.st === 'failed' || m.st === 'rejected') ? ' style="background:rgba(255,105,97,.08)"' : ''}>
      ${H.thumb(m, 52)}<span class="tx"><b>${esc(m.title)}</b><span>${H.licTag(m)}<span>${esc(meta)}</span></span></span>${H.chip(m.st)}${chev()}</button>`;
  };
  const list = (hl) => H.STATIONS.map((s) => {
    const items = H.MEDIA.filter((m) => m.station === s.n);
    return `<div data-sgroup="${s.n}"><div class="h7-sec"><b>第 ${s.n} 站 · ${esc(s.name)}</b><span>${items.length} 项</span></div><div class="h7-card">${items.map((m) => row(m, hl)).join('')}</div></div>`;
  }).join('');

  const meter = (full) => `<div class="h7-meter${full ? ' full' : ''}">${ic('h7-cloud', 16)}<span>${full ? '500' : '186'} MB / 500 MB</span><span class="tr"><i style="width:${full ? 100 : 37}%"></i></span></div>`;
  const filters = () => `<div style="margin-top:14px">${P.ui.seg(['全部', '照片', '片段', '音频'], 0, null, 'segmented').replace('data-seg', 'data-seg data-h7-kind')}</div>
    <div class="h7-stn" style="margin-top:12px" data-h7-stn><button class="sel" data-s="0">全部站点</button>${H.STATIONS.map((s) => `<button data-s="${s.n}">第 ${s.n} 站</button>`).join('')}</div>`;
  const perm = (kind) => {
    const cam = kind === 'camera';
    return `<div class="h7-card h7-pad h7-fade-in" style="margin-top:14px;text-align:center">
      <span class="h7-th au" style="width:56px;height:56px;margin:4px auto 10px;border-radius:28px">${ic(cam ? 'camera' : 'h7-micoff', 26)}</span>
      <b style="display:block;font:600 17px var(--sysd)">${cam ? '相机权限已关闭' : '麦克风权限已关闭'}</b>
      <p class="muted small" style="margin:6px 0 14px">${cam ? '拍照和录像需要相机' : '录音和旁白需要麦克风'}</p>
      <button class="btn primary" data-toast="已打开系统设置">去设置</button>
      <button class="btn secondary" style="margin-top:10px" data-toast="已打开相册">${cam ? '从相册选择' : '从已审音频选择'}</button></div>`;
  };
  const upload = () => `<div class="h7-card h7-fade-in" style="margin-top:14px" data-h7-up>
    <div class="h7-up">${H.thumb(H.MEDIA[5], 44)}<span class="tx"><b>渡口晨雾（新版）</b><span class="faint small" data-h7-uptx>上传中 · 0%</span><div class="h7-prog"><i data-h7-upbar></i></div></span>
    <button class="h7-x" aria-label="取消上传" data-dialog='${esc(JSON.stringify({ title: '取消上传？', msg: '已上传的部分会被丢弃。', ok: '取消上传', danger: true, then: { state: 'normal' } }))}'>${ic('xmark', 14)}</button></div></div>`;

  P.page({
    id: 'studio-media',
    title: '素材库',
    area: '主题工作室',
    route: null,
    parent: 'studio-home',
    states: ['normal', 'loading', 'empty', 'error', 'offline', 'uploading', 'verify-failed', 'quota-full', 'camera-denied', 'mic-denied'],
    nav: (ctx) => ({ title: '素材库', right: [{ icon: 'plus', label: '添加素材', on: ctx.state === 'offline' ? { toast: '离线时无法上传' } : ctx.state === 'quota-full' ? { sheet: 'quota' } : { asheet: ADD } }] }),
    render: ({ state, ui }) => {
      const head = `<div class="subtitle">${esc(H.WORK)} · 4 站 · ${H.MEDIA.length} 项</div>`;
      if (state === 'loading') return `<div class="h7">${head}${ui.skeleton('list')}</div>`;
      if (state === 'error') return `<div class="h7">${head}${ui.error()}</div>`;
      if (state === 'empty') return `<div class="h7">${head}${meter(false).replace('186', '0').replace('37%', '0%')}${ui.empty({ icon: 'h7-photo', title: '还没有素材', detail: '照片、片段和音频按站点归档', action: { label: '添加素材', on: { asheet: ADD } } })}</div>`;
      let top = '';
      if (state === 'offline') top = ui.offline();
      if (state === 'uploading') top = upload();
      if (state === 'verify-failed') top = H.banner('err', 'warn', '1 项校验失败：文件与登记信息不一致', { t: '替换', on: { asheet: REPLACE } });
      if (state === 'quota-full') top = H.banner('warn', 'h7-cloud', '容量已满，删除素材后可继续上传', { t: '管理', on: { toast: '已按大小排序' } });
      if (state === 'camera-denied') top = perm('camera');
      if (state === 'mic-denied') top = perm('mic');
      return `<div class="h7">${head}${top}${meter(state === 'quota-full')}${filters()}<div data-h7-list>${list(state === 'verify-failed')}</div>
        <div class="h7-hint" style="margin:18px 16px 0">片段 ≤ 30 秒 · 单个 ≤ 10 MB · 仅原创或已授权素材</div></div>`;
    },
    sheets: {
      item: () => {
        const m = H.byId(H.sel);
        const k = H.KIND[m.kind];
        const prev = m.kind === 'photo' ? `<div class="h7-prev" style="background-image:url(${m.img})" role="img" aria-label="${esc(m.alt)}"></div>`
          : m.kind === 'clip' ? `<div class="h7-prev" data-push="studio-clip" data-params='{"id":"${m.id}"}' role="button" aria-label="播放片段">${H.silent()}<span style="position:absolute;inset:0;display:grid;place-items:center"><span class="h7-tbtn big">${ic('play', 26)}</span></span></div>`
            : `<div class="h7-prev au" data-h7="au-play" role="button" aria-label="播放音频">${H.bars(40, m.id.length * 13, '')}</div>`;
        const rows = [
          ['类型', k.t + (m.kind === 'clip' ? ' · 静音播放' : '')],
          ['站点', `第 ${m.station} 站 · ${H.STATIONS[m.station - 1].name}`],
          m.dur ? ['时长', H.fmt(m.dur)] : ['尺寸', m.dims],
          ['大小', m.size],
          ['语言', m.lang],
          ['来源', m.src],
          m.credit ? ['署名', m.credit] : null,
          ['无障碍', m.alt],
          ['状态', H.ST[m.st][0] + (m.why ? ' · ' + m.why : m.st === 'failed' ? ' · 文件与登记信息不一致' : '')],
          ['指纹', 'sha256 · 8d20…2c03'],
        ].filter(Boolean);
        return { tall: true, html: `<h4>${esc(m.title)}</h4><div class="h7-sheet">${prev}
          <div style="display:flex;gap:6px;margin:12px 16px 0">${H.licTag(m)}${H.chip(m.st)}</div>
          <div class="h7-card" style="margin-top:12px">${rows.map((r) => `<div class="h7-kv"><span>${esc(r[0])}</span><b${r[0] === '指纹' ? ' class="mono"' : ''}>${esc(r[1])}</b></div>`).join('')}</div>
          <div class="h7-acts">
            <button class="h7-act" data-asheet='${esc(JSON.stringify(REPLACE))}'>${ic('h7-swap', 22)}替换</button>
            <button class="h7-act" data-sheet="source">${ic('h7-tag', 22)}来源</button>
            <button class="h7-act" data-sheet="move">${ic('pin', 22)}换站点</button>
          </div>
          <div class="h7-pad"><button class="btn danger" data-dialog='${esc(JSON.stringify({ title: '删除「' + m.title + '」？', msg: '引用它的站点将改用文字线索。', ok: '删除', danger: true, then: { toast: '已删除', h7: 'media-del' } }))}'>${ic('trash', 18)}删除素材</button></div></div>` };
      },
      source: () => {
        const m = H.byId(H.sel);
        const opts = ['原创 · 本人拍摄', '原创 · 现场录音', '本人配音 · 已同意保存', '授权 · 合作方提供', '授权 · 图库许可'];
        return { tall: true, html: `<h4>来源与授权</h4><div class="h7-sheet">
          <div class="group-title" style="margin-top:0">来源</div>
          <div class="h7-card" data-h7-radio>${opts.map((o) => `<button class="h7-row slim" data-h7="radio" style="min-height:50px"><span class="tx"><b>${esc(o)}</b></span><span class="h7-ck" style="color:var(--accent,var(--link))${o === m.src ? '' : ';visibility:hidden'}">${ic('check', 18)}</span></button>`).join('')}</div>
          <div class="group-title">署名（选填）</div>
          <div style="margin:0 16px"><input class="h7-in" style="width:100%" maxlength="300" placeholder="例如：影像提供 · 合作摄影工作室" value="${esc(m.credit || '')}" aria-label="署名"></div>
          <div class="group-foot">≤ 300 字 · 不含链接</div>
          <div class="h7-card" style="margin-top:16px"><div class="cell"><div class="tx"><b>我确认拥有使用权</b></div><button class="toggle on" data-toggle aria-label="我确认拥有使用权"></button></div></div>
          <div class="h7-pad"><button class="btn primary" data-busy data-busy-then='{"toast":"已保存来源"}'>保存</button></div></div>` };
      },
      move: () => {
        const m = H.byId(H.sel);
        return `<h4>换到其他站点</h4><div class="h7-sheet"><div class="h7-card" data-h7-radio>${H.STATIONS.map((s) => `<button class="h7-row slim" data-close data-toast="已移到第 ${s.n} 站" style="min-height:52px"><span class="tx"><b>第 ${s.n} 站 · ${esc(s.name)}</b></span>${s.n === m.station ? `<span style="color:var(--accent,var(--link))">${ic('check', 18)}</span>` : ''}</button>`).join('')}</div></div>`;
      },
      quota: () => `<h4>容量已满</h4><div class="h7-sheet"><p class="muted" style="margin:0 16px 14px;text-align:center">500 MB 已用完</p>${meter(true)}<div class="h7-pad"><button class="btn primary" data-close data-toast="已按大小排序">管理素材</button></div></div>`,
    },
    bind: (root, ctx) => {
      // remember which row opened the sheet (row listener runs before the document-level sheet opener)
      root.addEventListener('click', (e) => { const r = e.target.closest('[data-mid]'); if (r) H.sel = r.dataset.mid; }, true);
      // kind segmented + station chips filter the list
      let kind = 'all'; let stn = '0';
      const kinds = ['all', 'photo', 'clip', 'audio'];
      const apply = () => {
        root.querySelectorAll('[data-h7-list] .h7-row').forEach((r) => { r.hidden = !((kind === 'all' || r.dataset.kind === kind) && (stn === '0' || r.dataset.station === stn)); });
        root.querySelectorAll('[data-sgroup]').forEach((g) => { g.hidden = !g.querySelector('.h7-row:not([hidden])'); });
        const box = root.querySelector('[data-h7-list]');
        if (box) { let e = box.querySelector('.h7-none'); const none = !box.querySelector('.h7-row:not([hidden])'); if (none && !e) box.insertAdjacentHTML('beforeend', `<div class="h7-none">${P.ui.empty({ icon: 'tray', title: '没有符合条件的素材' })}</div>`); if (!none && e) e.remove(); }
      };
      const seg = root.querySelector('[data-h7-kind]');
      if (seg) seg.addEventListener('click', (e) => { const b = e.target.closest('button[data-p]'); if (b) { kind = kinds[+b.dataset.p]; apply(); } });
      const chips = root.querySelector('[data-h7-stn]');
      if (chips) chips.addEventListener('click', (e) => { const b = e.target.closest('button'); if (!b) return; chips.querySelectorAll('button').forEach((x) => x.classList.toggle('sel', x === b)); stn = b.dataset.s; apply(); });
      if (ctx.state === 'uploading') {
        let p = 0;
        const t = H.alive(root, () => {
          p = Math.min(100, p + 7);
          const bar = root.querySelector('[data-h7-upbar]'); const tx = root.querySelector('[data-h7-uptx]');
          if (bar) bar.style.width = p + '%';
          if (tx) tx.textContent = p < 100 ? `上传中 · ${p}% · 8.9 MB` : '校验中 · 核对文件指纹';
          if (p >= 100) { clearInterval(t); setTimeout(() => { if (root.isConnected) { P.toast('已上传 · 等待审核'); const up = root.querySelector('[data-h7-up]'); if (up) up.remove(); } }, 1200); }
        }, 260);
      }
    },
  });

  // delegated sheet actions (sheets have no bind)
  document.addEventListener('click', (e) => {
    const t = e.target.closest('[data-h7]');
    if (!t) return;
    if (t.dataset.h7 === 'radio') {
      const box = t.closest('[data-h7-radio]');
      box.querySelectorAll('.h7-ck').forEach((c) => { c.style.visibility = c.closest('button') === t ? 'visible' : 'hidden'; });
    } else if (t.dataset.h7 === 'au-play') {
      const b = t.querySelector('.h7-bars'); b.classList.toggle('live'); P.toast(b.classList.contains('live') ? '播放中 · 静音占位' : '已暂停');
    } else if (t.dataset.h7 === 'media-del') {
      document.querySelectorAll(`#stack .screen[data-page="studio-media"] [data-mid="${H.sel}"]`).forEach((r) => { r.style.transition = 'opacity .25s, transform .3s var(--spring)'; r.style.opacity = '0'; r.style.transform = 'translateX(-24px)'; setTimeout(() => r.remove(), 280); });
    }
  });
})(window.Proto);
