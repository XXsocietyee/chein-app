/* studio · H4 (wave-1224) shared kit: publish application, reviewer desk, public catalog, report / takedown / appeal.
   Based on the TEST-only Swift surfaces on feature/questify-city-play-1220 (StudioPublicPanel, StudioPublisherGrant,
   StudioPublisherGrantView, StudioPublisherView, StudioVaultView, StudioDirectory, StudioDirectoryBrowser,
   StudioRevisionPanel, StudioTrialPanel). Functions / fields / states only — every story, station and comment below
   is invented sample content (旧邮局的信). No story text, answers or drafts from the repo. */
(function (P) {
  'use strict';
  const esc = P.esc;
  const H = (P.sth4 = P.sth4 || {});
  const attrs = (o) => (o ? P.ui.attrs(o) : '');
  H.attrs = attrs;
  H.I = (n, s) => P.icon(n, s || 18);

  Object.assign(P.stateNames = P.stateNames || {}, {
    'grant-missing': '资格未生效', 'in-review': '审核中', 'changes-requested': '退回修改', approved: '已通过',
    live: '已公开', withdrawn: '已撤回', revoked: '已撤销', invalidated: '已失效', unknown: '结果未知',
    claimed: '他人处理中', appeal: '申诉单', conflict: '状态已变化', 'decided-approved': '已通过（只读）',
    'decided-changes': '已退回（只读）', 'end-of-list': '已到底', 'signing-off': '无法验签', removed: '已下架',
    filled: '已填写', duplicate: '已有举报', upheld: '申诉成立', denied: '维持原决定', 'publish-live': '上架设置',
  });

  /* invented sample story — neutral, no puzzle content */
  H.story = {
    title: '旧邮局的信', sub: '沿老街寄出最后一封信', version: 3, scenes: 6, mins: 90, size: '2–5 人', region: 'CN-310101',
    regionName: '上海 · 黄浦区', cover: 'assets/fe-night.jpg', author: '纸灯工作室', submitted: '12月20日 21:14', id: '7F3A21C9',
  };
  H.stations = [
    { n: 1, t: '街角的邮筒', place: '四川中路 · 邮筒旁', kind: '找物' },
    { n: 2, t: '褪色的邮戳', place: '老邮局台阶', kind: '观察' },
    { n: 3, t: '柜台第三格', place: '街心花园入口', kind: '组队' },
    { n: 4, t: '桥上的收信人', place: '乍浦路桥北端', kind: '对话' },
    { n: 5, t: '信封里的地图', place: '滨河步道', kind: '路线' },
    { n: 6, t: '寄往明天', place: '河滨长椅', kind: '结局' },
  ];
  H.catalog = [
    { id: 'w1', title: '旧邮局的信', ver: 3, scenes: 6, region: '上海 · 黄浦区', img: 'assets/fe-night.jpg', by: '纸灯工作室' },
    { id: 'w2', title: '午后的胶片', ver: 1, scenes: 4, region: '全国', img: 'assets/shanghai-slice.jpg', by: '慢门', src: '改编自《城市相机》' },
    { id: 'w3', title: '一天里的三扇门', ver: 2, scenes: 5, region: '上海 · 徐汇区', img: 'assets/midlife-day.jpg', by: '阿梧' },
    { id: 'w4', title: '巷口那家面馆', ver: 1, scenes: 3, region: '全国', img: 'assets/flavor-tour.jpg', by: '小满' },
    { id: 'w5', title: '雨停之前', ver: 4, scenes: 7, region: '上海 · 静安区', img: 'assets/city-camera.jpg', by: '纸灯工作室' },
  ];
  H.reasons = [
    ['unsafe', '地点安全风险', '车流、施工或夜间无照明的站点'],
    ['inappropriate', '内容不当', '低俗、暴力或歧视内容'],
    ['privacy', '隐私风险', '要求拍摄或打听他人信息'],
    ['rights', '权利争议', '未经授权使用他人作品或商标'],
    ['broken', '无法游玩', '站点不存在、无法到达或流程卡住'],
  ];

  /* small result block (spinner / ok seal / warning) */
  H.res = (kind, title, sub, btns) => `<div class="sth4-res">${kind === 'wait' ? '<span class="sth4-spin" aria-hidden="true"></span>'
    : `<span class="sth4-ric ${kind}">${H.I(kind === 'ok' ? 'check' : kind === 'info' ? 'info' : 'warn', 30)}</span>`}<b>${esc(title)}</b>${sub ? `<p>${sub}</p>` : ''}</div>${btns ? `<div class="sth4-btns">${btns}</div>` : ''}`;
  H.btn = (t, on, kind) => `<button class="btn ${kind || 'primary'}"${attrs(on)}>${esc(t)}</button>`;
  H.pill = (t, tone) => `<span class="sth4-pill ${tone || ''}">${esc(t)}</span>`;
  H.kv = (rows) => `<div class="a1-list sth4-kv">${rows.map(([k, v, tone]) => `<div class="sth4-kvr"><span>${esc(k)}</span><b class="${tone || ''}">${v}</b></div>`).join('')}</div>`;
  H.head = (title, sub) => `<div class="lt">${esc(title)}</div>${sub ? `<p class="sth4-sub">${sub}</p>` : ''}`;
  H.storyCard = (o) => {
    const s = H.story;
    return `<div class="sth4-story"${attrs(o && o.on)}><img src="${s.cover}" alt=""><div class="tx"><b>${esc(s.title)}</b><span>第 ${s.version} 版 · ${s.scenes} 场 · 约 ${s.mins} 分钟 · ${s.size}</span>${o && o.status ? `<span class="st">${o.status}</span>` : ''}</div>${o && o.on ? P.icon('chev', 13).replace('<svg', '<svg class="cv"') : ''}</div>`;
  };
  /* bottom dock: primary + secondary capsules, grey terms pinned under them */
  H.dock = (btns, terms) => `<div class="sth4-sp"></div><div class="sth4-dock">${btns}${terms ? `<p class="sth4-terms">${terms}</p>` : ''}</div>`;
  /* inside a tall sheet the framework pins .dock-legal */
  H.sdock = (btns, terms) => `<div class="dock-legal">${btns}${terms ? `<p class="sth4-terms">${terms}</p>` : ''}</div>`;
  H.chips = (items, sel, k) => `<div class="sth4-chips" role="radiogroup" data-h4-chips="${esc(k || '')}">${items.map((t, i) => `<button type="button" role="radio" aria-checked="${i === sel}" class="${i === sel ? 'on' : ''}">${esc(t)}</button>`).join('')}</div>`;
  H.check = (k, label, on, sub) => `<div class="sth4-ck${on ? ' on' : ''}" role="checkbox" aria-checked="${!!on}" tabindex="0" data-h4-ck="${esc(k)}"><span class="bx">${H.I('check', 14)}</span><div class="tx"><b>${esc(label)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</div></div>`;
  H.area = (k, label, max, value, ph) => `<label class="sth4-area"><span class="l">${esc(label)}</span><textarea rows="4" maxlength="${max}" data-h4-count="${esc(k)}" placeholder="${esc(ph || '')}">${esc(value || '')}</textarea><span class="c"><i>${(value || '').length}</i>/${max}</span></label>`;
  H.input = (label, value, ph, o) => `<label class="sth4-in${o && o.err ? ' err' : ''}"><span class="l">${esc(label)}</span><input${o && o.num ? ' inputmode="numeric"' : ''} value="${esc(value || '')}" placeholder="${esc(ph || '')}" maxlength="${(o && o.max) || 40}"></label>${o && o.err ? `<p class="sth4-err">${esc(o.err)}</p>` : ''}`;

  /* delegated behaviour for chips, check rows and counters (also inside sheets) */
  if (!H.bound) {
    H.bound = true;
    document.addEventListener('click', (e) => {
      const c = e.target.closest('[data-h4-chips] > button');
      if (c) { [...c.parentElement.children].forEach((b) => { b.classList.toggle('on', b === c); b.setAttribute('aria-checked', String(b === c)); }); c.parentElement.dispatchEvent(new CustomEvent('h4change', { bubbles: true, detail: c.textContent })); }
      const k = e.target.closest('[data-h4-ck]');
      if (k) { const on = !k.classList.contains('on'); k.classList.toggle('on', on); k.setAttribute('aria-checked', String(on)); k.dispatchEvent(new CustomEvent('h4change', { bubbles: true })); }
    });
    document.addEventListener('input', (e) => {
      const t = e.target.closest('[data-h4-count]'); if (!t) return;
      const i = t.parentElement.querySelector('.c i'); if (i) i.textContent = t.value.length;
      t.dispatchEvent(new CustomEvent('h4change', { bubbles: true }));
    });
    /* a primary in a sheet with [data-h4-need] stays disabled until every required check row is on */
    document.addEventListener('h4change', (e) => {
      const box = e.target.closest('.sheet, .screen'); if (!box) return;
      box.querySelectorAll('[data-h4-need]').forEach((b) => {
        const need = b.getAttribute('data-h4-need').split(',').filter(Boolean);
        const ok = need.every((n) => { if (n === 'never') return false; const el = box.querySelector(`[data-h4-ck="${n}"]`); if (el) return el.classList.contains('on'); const ta = box.querySelector(`[data-h4-count="${n}"]`); return ta ? ta.value.trim().length >= 5 : true; });
        b.classList.toggle('dim', !ok); b.setAttribute('aria-disabled', String(!ok));
      });
    });
    /* a disabled primary explains itself instead of acting */
    document.addEventListener('click', (e) => {
      const b = e.target.closest('[data-h4-need][aria-disabled="true"]'); if (!b) return;
      e.stopPropagation(); e.preventDefault(); P.toast(b.getAttribute('data-h4-why') || '请先完成必填项');
    }, true);
  }

  if (!document.getElementById('sth4-style')) {
    const st = document.createElement('style');
    st.id = 'sth4-style';
    st.textContent = `
.sth4{padding-bottom:24px;display:flex;flex-direction:column;min-height:100%;box-sizing:border-box}
.screen:has(>.sth4){display:flex;flex-direction:column}.screen>.sth4{flex:1 0 auto}
.sth4-sub{margin:6px 16px 0;color:var(--ink2);font:400 15px/1.4 var(--sys)}
.sth4-pad{padding:0 16px}
.sth4-link{margin-left:6px;padding:0;border:0;background:none;color:var(--ink);font:600 13px var(--sys);text-decoration:underline;cursor:pointer}
.sth4-gt{margin:26px 32px 8px;color:var(--ink2);font:400 13px/1.3 var(--sys)}
.sth4-gf{margin:8px 32px 0;color:var(--ink3);font:400 13px/1.4 var(--sys)}
.sth4 .a1-list,.sheet .sth4-kv{margin-left:16px;margin-right:16px}
.sth4-story{display:flex;align-items:center;gap:14px;margin:18px 16px 0;padding:12px;border-radius:20px;background:var(--a1-card,var(--elev));cursor:pointer;transition:transform .2s var(--spring)}
.sth4-story:active{transform:scale(.98)}
.sth4-story img{width:64px;height:64px;border-radius:12px;object-fit:cover;flex:0 0 auto}
.sth4-story .tx{flex:1;min-width:0}.sth4-story b{display:block;font:600 17px/22px var(--sys);color:var(--ink)}
.sth4-story .tx span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink2)}
.sth4-story .st{margin-top:6px!important}
.sth4-story .cv,.sth4 .a1-row .cv{color:var(--ink3);flex:0 0 auto}
.sth4-pill{display:inline-flex;align-items:center;gap:5px;height:24px;padding:0 10px;border-radius:12px;background:var(--raised);color:var(--ink);font:500 12px/1 var(--sys);white-space:nowrap}
.sth4-pill.ok{color:var(--green)}.sth4-pill.warn{color:var(--orange,#FFB340)}.sth4-pill.bad{color:var(--red)}.sth4-pill.off{color:var(--ink3)}
.sth4-kvr{display:flex;justify-content:space-between;gap:12px;align-items:center;min-height:50px;padding:0 16px;position:relative;font:400 16px/1.3 var(--sys);color:var(--ink)}
.sth4-kvr+.sth4-kvr::before{content:"";position:absolute;top:0;left:16px;right:0;border-top:.5px solid var(--line)}
.sth4-kvr b{font-weight:400;color:var(--ink2);text-align:right;font-variant-numeric:tabular-nums}
.sth4-kvr b.ok{color:var(--green)}.sth4-kvr b.warn{color:var(--orange,#FFB340)}.sth4-kvr b.bad{color:var(--red)}
.sth4-banner{display:flex;gap:12px;align-items:flex-start;margin:16px 16px 0;padding:14px 16px;border-radius:20px;background:var(--a1-card,var(--elev));color:var(--ink);font:400 14px/1.45 var(--sys)}
.sth4-banner svg{flex:0 0 auto;margin-top:1px}
.sth4-banner b{display:block;font:600 16px/1.35 var(--sys);margin-bottom:2px}
.sth4-banner span{color:var(--ink2)}
.sth4-banner.warn svg{color:var(--orange,#FFB340)}.sth4-banner.bad svg{color:var(--red)}.sth4-banner.ok svg{color:var(--green)}.sth4-banner.info svg{color:var(--ink2)}
.sth4-banner .act{margin-top:10px}
.sth4-ci{display:flex;align-items:center;gap:12px;min-height:56px;padding:8px 16px;position:relative;cursor:pointer}
.sth4-ci+.sth4-ci::before{content:"";position:absolute;top:0;left:52px;right:0;border-top:.5px solid var(--line)}
.sth4-ci .mk{width:24px;height:24px;border-radius:50%;display:grid;place-items:center;flex:0 0 auto;background:var(--raised);color:var(--ink3)}
.sth4-ci.ok .mk{background:var(--green);color:var(--bg)}
.sth4-ci.miss .mk{background:transparent;box-shadow:inset 0 0 0 1.5px var(--orange,#FFB340);color:var(--orange,#FFB340)}
.sth4-ci .tx{flex:1;min-width:0}.sth4-ci b{display:block;font:400 16px/21px var(--sys);color:var(--ink)}
.sth4-ci .tx span{display:block;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth4-ci.miss .tx span{color:var(--orange,#FFB340)}
.sth4-ci .cv{color:var(--ink3)}
.sth4-meter{margin:14px 16px 0;height:6px;border-radius:3px;background:var(--raised);overflow:hidden}
.sth4-meter i{display:block;height:100%;border-radius:3px;background:var(--green);transition:width .5s var(--spring)}
.sth4-step{display:flex;gap:0;margin:18px 16px 0}
.sth4-step div{flex:1;text-align:center;font:400 12px/16px var(--sys);color:var(--ink3);position:relative;padding-top:18px}
.sth4-step div::before{content:"";position:absolute;top:4px;left:50%;width:8px;height:8px;margin-left:-4px;border-radius:50%;background:var(--raised)}
.sth4-step div::after{content:"";position:absolute;top:7.5px;left:calc(50% + 8px);right:calc(-50% + 8px);height:1px;background:var(--line)}
.sth4-step div:last-child::after{display:none}
.sth4-step div.done{color:var(--ink2)}.sth4-step div.done::before{background:var(--green)}
.sth4-step div.cur{color:var(--ink);font-weight:600}.sth4-step div.cur::before{background:var(--ink);box-shadow:0 0 0 4px color-mix(in srgb,var(--ink) 18%,transparent)}
.sth4-step div.bad::before{background:var(--red)}
.sth4-sp{flex:1 0 28px}
.sth4-dock{position:sticky;bottom:0;z-index:6;padding:16px 16px calc(14px + env(safe-area-inset-bottom,0px));display:flex;flex-direction:column;gap:10px;background:linear-gradient(color-mix(in srgb,var(--bg) 0%,transparent),var(--bg) 22px)}
.sth4-dock .btn,.dock-legal .btn{width:100%}
.sth4-terms{margin:2px 8px 0;text-align:center;color:var(--ink3);font:400 12px/1.45 var(--sys)}
.sth4-terms a{color:var(--ink2);text-decoration:underline;cursor:pointer}
.btn.dim{opacity:.4}
.sth4-res{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:56px 32px 8px}
.sth4-res b{font:700 22px/1.3 var(--sysd);color:var(--ink)}
.sth4-res p{margin:0;color:var(--ink2);font:400 15px/1.45 var(--sys)}
.sth4-ric{width:64px;height:64px;border-radius:50%;display:grid;place-items:center;background:var(--a1-card,var(--elev));margin-bottom:6px}
.sth4-ric.ok{color:var(--green)}.sth4-ric.bad{color:var(--red)}.sth4-ric.warn{color:var(--orange,#FFB340)}.sth4-ric.info{color:var(--ink2)}
.sth4-spin{width:34px;height:34px;margin:15px;border-radius:50%;border:3px solid var(--raised);border-top-color:var(--ink);animation:sth4spin .9s linear infinite}
@keyframes sth4spin{to{transform:rotate(360deg)}}
@media (prefers-reduced-motion:reduce){.sth4-spin{animation-duration:2.4s}.sth4-story,.sth4-meter i{transition:none}}
.sth4-btns{display:flex;flex-direction:column;gap:10px;padding:24px 16px 0}
.sth4-chips{display:flex;flex-wrap:wrap;gap:8px;padding:0 16px}
.sth4-chips button{height:36px;padding:0 15px;border:0;border-radius:18px;background:var(--raised);color:var(--ink);font:400 15px/1 var(--sys);cursor:pointer;transition:transform .2s var(--spring),background .2s}
.sth4-chips button:active{transform:scale(.96)}
.sth4-chips button.on{background:var(--ink);color:var(--bg);font-weight:600}
.sth4-ck{display:flex;gap:12px;align-items:flex-start;margin:0 16px;padding:14px 16px;border-radius:20px;background:var(--a1-card,var(--elev));cursor:pointer}
.sth4-ck+.sth4-ck{margin-top:10px}
.sth4-ck .bx{width:22px;height:22px;border-radius:7px;flex:0 0 auto;display:grid;place-items:center;box-shadow:inset 0 0 0 1.5px var(--ink3);color:transparent;transition:background .2s var(--spring)}
.sth4-ck.on .bx{background:var(--ink);box-shadow:none;color:var(--bg)}
.sth4-ck .tx{flex:1}.sth4-ck b{display:block;font:400 16px/1.35 var(--sys);color:var(--ink)}.sth4-ck span{display:block;margin-top:2px;font:400 13px/1.4 var(--sys);color:var(--ink3)}
.sth4-area,.sth4-in{display:block;position:relative;margin:0 16px;padding:12px 20px 30px;border-radius:24px;background:var(--fk-fill,var(--elev))}
.sth4-in{padding:10px 20px 10px;border-radius:29px}
.sheet .sth4-area,.sheet .sth4-in{background:var(--raised)}
.sth4-in.err{background:var(--fk-fill-e,#3A1714)}
.sth4-area .l,.sth4-in .l{display:block;font:400 13px/16px var(--sys);color:var(--ink2)}
.sth4-area textarea,.sth4-in input{display:block;width:100%;box-sizing:border-box;margin-top:4px;padding:0;border:0;outline:0;background:transparent;resize:none;color:var(--ink);font:400 17px/1.4 var(--sys);caret-color:var(--accent)}
.sth4-area textarea::placeholder,.sth4-in input::placeholder{color:var(--ph,var(--ink3))}
.sth4-area .c{position:absolute;right:18px;bottom:10px;font:400 12px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.sth4-area .c i{font-style:normal}
.sth4-err{margin:6px 36px 0;color:var(--red);font:400 13px/1.35 var(--sys)}
.sth4-lab{display:block;margin:20px 32px 10px;font:400 13px/16px var(--sys);color:var(--ink2)}
.sheet .sth4-lab:first-child{margin-top:4px}
.sth4-q{display:flex;gap:14px;align-items:center;min-height:76px;padding:10px 16px;position:relative;cursor:pointer;transition:background .15s}
.sth4-q:active{background:var(--a1-press)}
.sth4-q+.sth4-q::before{content:"";position:absolute;top:0;left:86px;right:0;border-top:.5px solid var(--line)}
.sth4-q img{width:56px;height:56px;border-radius:12px;object-fit:cover;flex:0 0 auto}
.sth4-q .tx{flex:1;min-width:0}.sth4-q b{display:block;font:600 16px/21px var(--sys);color:var(--ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.sth4-q .tx span{display:block;margin-top:2px;font:400 13px/18px var(--sys);color:var(--ink2)}
.sth4-q .tx .a1-dot{margin-top:4px}
.sth4-q .side{flex:0 0 auto;text-align:right;font:400 13px/18px var(--sys);color:var(--ink3);font-variant-numeric:tabular-nums}
.sth4-st{margin:0 16px;border-radius:20px;background:var(--a1-card,var(--elev));overflow:hidden}
.sth4-st+.sth4-st{margin-top:10px}
.sth4-sth{display:flex;align-items:center;gap:12px;padding:14px 16px}
.sth4-sth .no{width:30px;height:30px;border-radius:50%;display:grid;place-items:center;background:var(--raised);font:600 14px var(--sysd);color:var(--ink);flex:0 0 auto}
.sth4-sth .tx{flex:1;min-width:0}.sth4-sth b{display:block;font:600 16px/21px var(--sys);color:var(--ink)}.sth4-sth .tx span{display:block;font:400 13px/18px var(--sys);color:var(--ink3)}
.sth4-sth .cm{flex:0 0 auto;height:32px;padding:0 12px;border:0;border-radius:16px;background:var(--raised);color:var(--ink);font:500 13px var(--sys);display:inline-flex;align-items:center;gap:5px;cursor:pointer}
.sth4-sth .cm.has{background:var(--ink);color:var(--bg)}
.sth4-cmt{margin:0 16px 14px 58px;padding:10px 12px;border-radius:14px;background:var(--raised);font:400 14px/1.45 var(--sys);color:var(--ink)}
.sth4-cmt em{display:block;font-style:normal;font-size:12px;color:var(--ink3);margin-bottom:2px}
.sth4-mask{margin:0 16px 14px 58px;padding:10px 12px;border-radius:14px;border:1px dashed var(--line);color:var(--ink3);font:400 13px/1.4 var(--sys);cursor:pointer}
.sth4-mask.open{border-style:solid;color:var(--ink2)}
.sth4-card{margin:16px 16px 0;border-radius:24px;overflow:hidden;background:var(--a1-card,var(--elev));cursor:pointer;transition:transform .2s var(--spring)}
.sth4-card:active{transform:scale(.98)}
.sth4-card .im{height:168px;background:center/cover no-repeat;position:relative}
.sth4-card .im .sth4-pill{position:absolute;left:12px;top:12px;background:rgba(0,0,0,.5);color:#fff;backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px)}
.sth4-card .bd{padding:12px 16px 14px}.sth4-card b{display:block;font:600 18px/24px var(--sys);color:var(--ink)}
.sth4-card .bd span{display:block;margin-top:3px;font:400 13px/18px var(--sys);color:var(--ink2)}
.sth4-hero{height:260px;margin-top:-106px;background:linear-gradient(180deg,rgba(0,0,0,.3),rgba(0,0,0,0) 40%,var(--bg)),center/cover no-repeat}
.sth4-h1{margin:-44px 16px 0;position:relative;font:700 30px/1.2 var(--sysd);color:var(--ink)}
.sth4-meta{display:flex;flex-wrap:wrap;gap:8px;margin:12px 16px 0}
.sth4-p{margin:14px 16px 0;color:var(--ink2);font:400 15px/1.55 var(--sys)}
.sth4-seg{margin:12px 16px 4px}
.sth4-light{--a1-card:#FFFDF8}
`;
    document.head.appendChild(st);
  }
})(window.Proto);
