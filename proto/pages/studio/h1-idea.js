/* studio · H1 · studio-idea 一句想法 — idea capture → on-device suggestion → structured premise → story preview →
   create a local draft. Based on: StudioIdeaStudio.swift (StudioIdeaStudioSession: suggest / skip / timeout,
   Source: 本机模型建议 or 规则建议 with a reason, Plan pickers 角色 · 题材 · 风格 · 调查取向 · 动机, buildPreview with a
   validation problem, adopt → draft editor; 160-scalar limit; 取消 on the leading edge), LocalStoryStudio.swift
   (StudioStory scenes, Route 共同 / 路线一 / 路线二, Game labels). Sample premise and scenes are invented. */
(function (P) {
  'use strict';
  const S = P.studioH1;
  const esc = P.esc;
  const I = P.icon;
  const at = (o) => P.ui.attrs(o);
  const MAX = 160;
  const SAMPLE = '想当档案员，在旧邮局找回一封寄错了三十年的信';

  // Plan fields — option lists are invented placeholders for review (the app ships its own presets)
  const PLAN = [
    { k: 'role', label: '角色', opts: ['侦探', '档案员', '记者'], v: 1 },
    { k: 'theme', label: '题材', opts: ['旧邮局', '停摆的钟楼'], v: 0 },
    { k: 'style', label: '风格', opts: S.STYLES.map((s) => s[1]), v: 0 },
    { k: 'focus', label: '调查取向', opts: ['证物推理', '人物关系'], v: 0 },
    { k: 'motive', label: '动机', opts: ['把信送到', '替朋友澄清'], v: 0 },
  ];
  const plan = {}; PLAN.forEach((f) => { plan[f.k] = f.v; });
  const SOURCES = {
    model: ['本机模型建议', 'ok'],
    unavailable: ['规则建议 · 本机模型不可用', 'warn'],
    timeout: ['规则建议 · 本机模型响应超时', 'warn'],
    skipped: ['规则建议 · 已跳过本机模型', 'off'],
  };
  // invented preview scenes (author view)
  const SCENES = [
    { r: 'both', g: 'quiz', t: '柜台后的登记簿少了一页', hint: '看日期栏', pay: '你找到了寄出那天的邮戳' },
    { r: 'both', g: 'fork', t: '去分拣室，还是去问老局长？', hint: '', pay: '路线在这里分开' },
    { r: 'first', g: 'find', t: '分拣架上找出那只蓝色信封', hint: '找颜色最深的一格', pay: '信封背面有一个地址' },
    { r: 'second', g: 'partners', t: '你和搭档各看一半回忆，拼出投递员的名字', hint: '先对年份', pay: '老局长说出了投递员是谁' },
    { r: 'both', g: 'order', t: '把三张明信片按寄出顺序排好', hint: '', pay: '最后一站是街角邮筒' },
    { r: 'both', g: 'scratch', t: '刮开回信', hint: '', pay: '信终于送到了' },
  ];

  const ideaField = (o) => P.fk ? P.fk.area({ k: 'idea', label: '一句想法', value: o.value, focus: o.focus, error: o.error, max: MAX, rows: 3, help: '只在本机分析，不上传' })
    : `<textarea class="sth-id-ta" aria-label="一句想法">${esc(o.value)}</textarea>`;
  const srcBadge = (k) => `<div class="sth-id-src">${S.dot(SOURCES[k][0], SOURCES[k][1])}</div>`;
  const premiseCard = () => {
    const role = PLAN[0].opts[plan.role]; const th = PLAN[1].opts[plan.theme]; const mo = PLAN[4].opts[plan.motive];
    return `<div class="sth-id-prem sth-in">${S.cover(th, S.STYLES[plan.style][0], { z: 64 })}<div><span class="k">故事前提</span><b>${esc(role)}在${esc(th)}${esc(mo)}</b><span class="m">${esc(PLAN[2].opts[plan.style])} · ${esc(PLAN[3].opts[plan.focus])} · 两条路线 · ${SCENES.length} 场</span></div></div>`;
  };
  const planList = () => S.list(PLAN.map((f) => ({
    title: esc(f.label), value: esc(f.opts[plan[f.k]]),
    on: { asheet: { title: f.label, items: f.opts.map((o, i) => ({ t: (i === plan[f.k] ? '✓ ' : '') + o, 'sth-plan': `${f.k}:${i}` })) } },
  })), { title: '确认或修改', foot: '改任何一项都需要重新生成预览' });
  const sceneList = (open) => SCENES.map((s, i) => `<div class="sth-id-sc sth-in" style="animation-delay:${i * 0.04}s">
      <div class="hd"><span class="rt rt-${s.r}">${S.ROUTE[s.r]}</span><span class="gm">${esc(S.gameName(s.g))}</span><span class="n">第 ${i + 1} 场</span></div>
      <b>${esc(s.t)}</b>
      <details${open && i === 0 ? ' open' : ''}><summary>任务、提示和结果${I('down', 12)}</summary><div class="bd">${s.hint ? `<p><em>提示</em>${esc(s.hint)}</p>` : ''}<p><em>完成后</em>${esc(s.pay)}</p></div></details>
    </div>`).join('');

  P.page({
    id: 'studio-idea', title: '一句想法', area: '主题工作室', route: null, parent: 'studio-home',
    states: ['normal', 'typing', 'input-error', 'analyzing', 'suggested', 'suggested-rules', 'preview', 'preview-error', 'adopted', 'offline'],
    nav: { left: `<button class="glass-btn" data-back aria-label="取消">${I('xmark', 18)}</button>` },
    render: ({ state }) => {
      const typed = state !== 'normal';
      const val = state === 'input-error' ? SAMPLE + '，还要有一座钟楼、一只会说话的猫、一场大雨、一个迟到的约定，以及……'.repeat(5) : typed ? SAMPLE : '';
      const err = state === 'input-error' ? `超过 ${MAX} 个字符，请缩短` : '';
      const busy = state === 'analyzing';
      const sug = /suggested|preview|adopted/.test(state);
      const src = state === 'suggested-rules' ? 'timeout' : 'model';
      let h = '';
      if (state === 'offline') h += S.banner('wifioff', '离线 · 本机分析照常可用');
      h += `<div class="sth-pad sth-id-in sth-fk">${ideaField({ value: val, focus: state === 'typing', error: err })}</div>`;
      if (!sug) {
        h += busy
          ? `<div class="sth-id-busy sth-in"><span class="sth-spin"></span><b>正在本机分析</b><button class="sth-link" data-state="suggested-rules" data-sth-skip>跳过模型，用规则建议</button></div>`
          : `<div class="sth-dock sth-id-dock"><button class="btn primary${!val || err ? ' is-off' : ''}" ${!val || err ? 'aria-disabled="true"' : 'data-state="analyzing"'}>${I('sth-wand', 18)}分析想法</button>${!val ? `<button class="sth-link" data-sth-sample>用示例想法</button>` : ''}</div>`;
        return h;
      }
      h += `<div class="sth-pad" style="margin-top:20px">${srcBadge(src)}${premiseCard()}</div>${planList()}`;
      if (state === 'preview-error') h += `<div style="margin-top:16px">${S.banner('warn', '草稿校验失败 · 第 4 场缺少乙的线索，请调整选择后重试', 'bad')}</div>`;
      if (state === 'preview' || state === 'adopted') {
        h += `${S.sec(`预览 · ${SCENES.length} 场`, { more: { state: 'suggested' }, moreLabel: '重新生成' })}<div class="sth-pad sth-id-scs">${sceneList(true)}</div>
          <div class="sth-gf">共同场景加所选路线组成一次游玩 · 结果只给作者看</div>`;
        h += state === 'adopted'
          ? `<div class="sth-dock"><div class="sth-id-done sth-in">${I('check', 18)}已创建本机草稿</div><button class="btn primary" data-push="studio-editor" data-params='{"id":"new"}'>打开草稿</button><button class="btn secondary" data-back>回到工作室</button></div>`
          : `<div class="sth-dock"><button class="btn primary" data-busy data-busy-then='{"state":"adopted"}'>创建本机草稿</button><button class="btn secondary" data-state="suggested">返回修改</button></div>`;
      } else {
        h += `<div class="sth-dock"><button class="btn primary" data-busy data-busy-then='${state === 'preview-error' ? '{"state":"preview"}' : '{"state":"preview"}'}'>${state === 'preview-error' ? '重新生成预览' : '生成故事预览'}</button><button class="btn secondary" data-state="analyzing">重新分析想法</button></div>`;
      }
      return h;
    },
    bind: (root, ctx) => {
      if (P.fk && P.fk.bind) P.fk.bind(root);
      const ta = root.querySelector('textarea');
      const pri = root.querySelector('.sth-id-dock .btn.primary');
      if (ta && pri && ctx.state !== 'input-error') {
        const sync = () => { const v = ta.value.trim(); const ok = v.length > 0 && [...v].length <= MAX; pri.classList.toggle('is-off', !ok); if (ok) { pri.removeAttribute('aria-disabled'); pri.dataset.state = 'analyzing'; } else { pri.setAttribute('aria-disabled', 'true'); delete pri.dataset.state; } };
        ta.addEventListener('input', sync);
      }
      const smp = root.querySelector('[data-sth-sample]');
      if (smp) smp.addEventListener('click', () => P.nav.setState('typing'));
      // analyzing → model result after ~1.6 s (the skip link flips to the rules fallback first)
      if (ctx.state === 'analyzing') { const t = setTimeout(() => { if (root.isConnected) P.nav.setState('suggested'); }, 1600); root.querySelector('[data-sth-skip]').addEventListener('click', () => clearTimeout(t)); }
    },
  });

  // plan picker actions (action-sheet items carry data-sth-plan)
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-sth-plan]'); if (!b) return;
    const [k, i] = b.dataset.sthPlan.split(':'); plan[k] = +i; if (P.closeOverlays) P.closeOverlays();
    setTimeout(() => { const top = P.nav.stack().slice(-1)[0]; if (top && top.id === 'studio-idea') P.nav.setState(/preview|adopted/.test(top.state) ? 'suggested' : top.state); }, 260);
  });

  const css = document.createElement('style');
  css.textContent = `
.sth-id-in{margin-top:4px}
.sth-id-ta{width:100%;min-height:96px;border-radius:24px;border:0;padding:14px 16px;background:var(--raised);color:var(--ink);font:17px var(--sys)}
.sth-id-dock{position:static;background:none;align-items:center}
.sth-id-dock .btn.is-off{opacity:.4;pointer-events:none}
.sth-id-busy{display:flex;flex-direction:column;align-items:center;gap:10px;margin:28px 16px 0;padding:24px;border-radius:20px;background:var(--a1-card,var(--elev))}
.sth-id-busy b{font:600 17px var(--sys);color:var(--ink)}
.sth-spin{width:28px;height:28px;border-radius:50%;border:3px solid var(--raised);border-top-color:var(--ink);animation:spin .8s linear infinite}
.sth-id-src{margin-bottom:10px}
.sth-id-prem{display:flex;gap:14px;align-items:center;padding:16px;border-radius:20px;background:radial-gradient(120% 90% at 100% 0%,rgba(184,40,31,.20),rgba(184,40,31,0) 60%),var(--a1-card,var(--elev))}
.sth-id-prem .k{display:block;font:500 12px var(--sys);color:var(--ink3)}
.sth-id-prem b{display:block;margin:2px 0;font:700 19px/1.3 var(--a1-serif,var(--sysd));color:var(--ink)}
.sth-id-prem .m{font:400 13px var(--sys);color:var(--ink2)}
.sth-id-scs{display:flex;flex-direction:column;gap:10px}
.sth-id-sc{padding:14px 16px;border-radius:18px;background:var(--a1-card,var(--elev))}
.sth-id-sc .hd{display:flex;align-items:center;gap:8px;margin-bottom:6px;font:500 12px var(--sys);color:var(--ink3)}
.sth-id-sc .hd .n{margin-left:auto}
.sth-id-sc .rt{height:20px;padding:0 8px;border-radius:10px;display:inline-flex;align-items:center;font-weight:600}
.sth-id-sc .rt-both{background:var(--raised);color:var(--ink)}.sth-id-sc .rt-first{background:rgba(255,111,97,.16);color:#FF8A7E}.sth-id-sc .rt-second{background:rgba(95,194,164,.16);color:#5FC2A4}
.sth-id-sc>b{display:block;font:500 16px/1.4 var(--sys);color:var(--ink)}
.sth-id-sc summary{list-style:none;display:inline-flex;align-items:center;gap:4px;margin-top:8px;font:500 14px var(--sys);color:var(--ink2);cursor:pointer}
.sth-id-sc summary::-webkit-details-marker{display:none}
.sth-id-sc details[open] summary svg{transform:rotate(180deg)}
.sth-id-sc summary svg{transition:transform .3s var(--spring)}
.sth-id-sc .bd{margin-top:8px;padding-top:8px;border-top:.5px solid var(--line)}
.sth-id-sc .bd p{margin:4px 0 0;font:400 14px/1.45 var(--sys);color:var(--ink2)}
.sth-id-sc .bd em{font-style:normal;color:var(--ink3);margin-right:8px}
.sth-id-done{display:flex;align-items:center;justify-content:center;gap:6px;font:600 15px var(--sys);color:var(--jade,#5FC2A4)}
`;
  document.head.appendChild(css);
  if (P.review) P.review['studio-idea'] = { kind: 'new', status: 'pending', date: '12-21', note: '主题工作室 · 一句想法：输入 → 本机分析（可跳过）→ 故事前提卡 + 五项可改 → 预览各场（共同 / 路线一 / 路线二）→ 创建本机草稿' };
})(window.Proto);
