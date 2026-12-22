/* studio-review — owner review index for proto/studio-1221 (maintained by the hourly integrator, lane H11 · wave-1224).
   Lists every studio-* and review-* page grouped by area, each state as a tappable chip, the PR that brought it in,
   and a flow map (author journey + player journey). Pages are collected at render time, so a page merged later shows
   up on its own; AREA / PR below only pin the known ones. Review-only page (parent ''), dark player palette. */
(function (P) {
  'use strict';
  const esc = P.esc || ((s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c])));

  const AREAS = ['创作', '版本与试玩', '发布与审核', '数据与复测', '现场与路线', '媒体与导演', '队伍与同伴', '档案与授权', '玩家游玩', '优化提案'];

  // merged pages → area + PR (updated by the integrator each run)
  const KNOWN = {
    'studio-home': ['创作', 577], 'studio-idea': ['创作', 577], 'studio-new': ['创作', 577], 'studio-directory': ['创作', 577],
    'studio-revision': ['版本与试玩', 578], 'studio-revision-compare': ['版本与试玩', 578], 'studio-trial': ['版本与试玩', 578],
    'studio-trial-summary': ['版本与试玩', 578], 'studio-completion': ['版本与试玩', 578], 'studio-completion-end': ['版本与试玩', 578],
    'studio-performance': ['版本与试玩', 578],
    'studio-publish': ['发布与审核', 583], 'studio-review-queue': ['发布与审核', 583], 'studio-review-detail': ['发布与审核', 583],
    'studio-catalog': ['发布与审核', 583], 'studio-catalog-detail': ['发布与审核', 583], 'studio-report': ['发布与审核', 583],
    'studio-report-list': ['发布与审核', 583], 'studio-takedown': ['发布与审核', 583], 'studio-appeal': ['发布与审核', 583],
    'studio-insights': ['数据与复测', 576], 'studio-insight-topic': ['数据与复测', 576], 'studio-insight-version': ['数据与复测', 576],
    'studio-retest': ['数据与复测', 576], 'studio-scoring': ['数据与复测', 576],
    'studio-route-survey': ['现场与路线', 582], 'studio-site-binding': ['现场与路线', 582], 'studio-place-search': ['现场与路线', 582],
    'studio-site-view': ['现场与路线', 582],
    'review-o1-modes': ['优化提案', 573], 'review-o2-story': ['优化提案', 584],
    'review-o3-run-recap': ['优化提案', 581], 'review-o3-monthly': ['优化提案', 581], 'review-o3-passport': ['优化提案', 581],
  };
  // open PRs not merged yet (as of the last integrator run) — shown greyed under their area
  const PENDING = [
    ['创作', 594, 'H2 · 故事 / 场景 / 套件 / 分支图 / 现场谜题编辑器'],
    ['媒体与导演', 596, 'H7 · 素材库 · 片段播放 · 导演电台 · 声音试录 · 旁白播放条'],
    ['队伍与同伴', 588, 'H8 · 队伍、同伴、短语、讨论 / 感谢星、私密角色、同意'],
    ['玩家游玩', 597, 'H10 · 双人席位故事游玩'],
    ['优化提案', 598, 'O9 · 无定位漫游 + 队伍区域共享'],
    ['优化提案', 595, 'O10 · 俱乐部闭环 + 导演台'],
    ['优化提案', 590, 'O5 · 游戏中断恢复'],
    ['优化提案', 585, 'O4 · 套件无障碍 + 拒绝权限'],
  ];
  const guess = (id) => {
    if (/^review-/.test(id)) return '优化提案';
    const s = id.replace(/^studio-/, '');
    if (/media|clip|audio|voice|sound|director|radio|narr|asset/.test(s)) return '媒体与导演';
    if (/crew|companion|team|phrase|thank|role|discuss/.test(s)) return '队伍与同伴';
    if (/consent|archive|dossier|licen|auth|grant|privacy/.test(s)) return '档案与授权';
    if (/play|seat|player|session/.test(s)) return '玩家游玩';
    if (/site|route|place|survey|map|field/.test(s)) return '现场与路线';
    if (/insight|retest|scor|data|metric/.test(s)) return '数据与复测';
    if (/publish|review|catalog|report|takedown|appeal/.test(s)) return '发布与审核';
    if (/revision|version|trial|completion|perf/.test(s)) return '版本与试玩';
    return '创作';
  };

  const AUTHOR = [['studio-idea', '一句想法'], ['studio-new', '模板新建'], ['studio-home', '我的工作室'], ['studio-route-survey', '勘路'],
    ['studio-site-binding', '绑定站点'], ['studio-revision', '版本'], ['studio-trial', '本机试玩'], ['studio-completion', '通关凭证'],
    ['studio-publish', '送审'], ['studio-review-detail', '审核'], ['studio-catalog', '公开'], ['studio-insights', '作品数据'], ['studio-retest', '复测']];
  const PLAYER = [['studio-catalog', '发现作品'], ['studio-catalog-detail', '作品详情'], ['#597', '双人游玩'], ['review-o3-run-recap', '本局回顾'],
    ['studio-scoring', '评分'], ['studio-report', '举报']];

  const css = `<style>
  .sri{padding:0 16px 48px;color:var(--ink,#F2EBDF)}
  .sri-sum{display:flex;gap:8px;margin:4px 0 14px}
  .sri-kpi{flex:1;background:var(--elev,#231D17);border-radius:16px;padding:10px 12px}
  .sri-kpi b{display:block;font:700 22px/1.1 var(--sys);font-variant-numeric:tabular-nums}
  .sri-kpi small{font:12px var(--sys);color:var(--ink3,#9C9081)}
  .sri-jump{display:flex;gap:6px;overflow-x:auto;margin:0 -16px 6px;padding:0 16px 6px;scrollbar-width:none}
  .sri-jump a{flex:none;font:600 13px var(--sys);padding:6px 12px;border-radius:99px;background:var(--raised,#2E261F);color:var(--ink2,#B3A797);text-decoration:none}
  .sri-h{font:600 13px var(--sys);color:var(--ink3,#9C9081);margin:22px 4px 8px;display:flex;justify-content:space-between}
  .sri-g{background:var(--elev,#231D17);border-radius:20px;overflow:hidden}
  .sri-r{padding:12px 14px;border-top:.5px solid var(--line,rgba(242,235,223,.1))}
  .sri-r:first-child{border-top:0}
  .sri-t{display:flex;align-items:baseline;gap:8px}
  .sri-t button{all:unset;cursor:pointer;font:600 15px var(--sys);color:var(--ink,#F2EBDF);flex:1;min-width:0}
  .sri-t code{font:11px ui-monospace,monospace;color:var(--ink3,#9C9081)}
  .sri-pr{font:600 11px var(--sys);padding:2px 7px;border-radius:99px;background:var(--raised,#2E261F);color:var(--ink2,#B3A797);flex:none}
  .sri-c{display:flex;flex-wrap:wrap;gap:6px;margin-top:8px}
  .sri-c button{all:unset;cursor:pointer;font:500 12px var(--sys);padding:5px 10px;border-radius:99px;background:var(--raised,#2E261F);color:var(--ink2,#B3A797)}
  .sri-c button:active{background:var(--strong,#3A3128)}
  .sri-p{padding:11px 14px;border-top:.5px solid var(--line,rgba(242,235,223,.1));font:13px var(--sys);color:var(--ink3,#9C9081)}
  .sri-p:first-child{border-top:0}
  .sri-empty{padding:12px 14px;font:13px var(--sys);color:var(--ink3,#9C9081)}
  .sri-flow{background:var(--elev,#231D17);border-radius:20px;padding:14px}
  .sri-flow h4{margin:0 0 10px;font:600 14px var(--sys)}
  .sri-flow h4 + .sri-steps{margin-bottom:16px}
  .sri-steps{display:flex;flex-wrap:wrap;align-items:center;gap:6px 0}
  .sri-steps button{all:unset;cursor:pointer;font:600 12px var(--sys);padding:6px 10px;border-radius:12px;background:var(--fk-pri,#F2EBDF);color:var(--fk-on-pri,#15110D)}
  .sri-steps button.off{background:transparent;color:var(--ink3,#9C9081);box-shadow:inset 0 0 0 1px var(--line,rgba(242,235,223,.18));cursor:default}
  .sri-steps i{width:14px;height:1.5px;background:var(--ink3,#9C9081);position:relative;margin:0 2px}
  .sri-steps i:after{content:'';position:absolute;right:-1px;top:-3px;border:3.5px solid transparent;border-left-color:var(--ink3,#9C9081)}
  .sri-foot{font:12px/1.45 var(--sys);color:var(--ink3,#9C9081);margin:18px 4px 0}
  </style>`;

  const stName = (s) => (P.stateNames && P.stateNames[s]) || s;
  const collect = () => (P.order || []).filter((id) => /^(studio|review)-/.test(id) && id !== 'studio-review').map((id) => {
    const k = KNOWN[id]; return { id, def: P.pages[id], area: k ? k[0] : guess(id), pr: k ? k[1] : null };
  });

  const steps = (list) => `<div class="sri-steps">${list.map(([id, label], i) => {
    const live = P.pages[id];
    return (i ? '<i></i>' : '') + (live ? `<button data-push="${esc(id)}">${esc(label)}</button>` : `<button class="off" aria-disabled="true">${esc(label)}${/^#/.test(id) ? ' · ' + esc(id) + ' 待合并' : ''}</button>`);
  }).join('')}</div>`;

  P.page({
    id: 'studio-review',
    title: '工作室 · 评审索引',
    parent: '',
    large: true,
    states: ['normal'],
    render() {
      const all = collect();
      const nStates = all.reduce((n, x) => n + x.def.states.length, 0);
      const prs = new Set(all.map((x) => x.pr).filter(Boolean));
      const area = (a, i) => {
        const rows = all.filter((x) => x.area === a);
        const pend = PENDING.filter((p) => p[0] === a);
        return `<div class="sri-h" id="sri-a${i}"><span>${esc(a)}</span><span>${rows.length} 页</span></div><div class="sri-g">${
          rows.map((x) => `<div class="sri-r"><div class="sri-t"><button data-push="${esc(x.id)}">${esc(x.def.title || x.id)}</button><code>${esc(x.id)}</code><span class="sri-pr">${x.pr ? '#' + x.pr : '—'}</span></div>
            <div class="sri-c">${x.def.states.map((s) => `<button data-push="${esc(x.id)}" data-pstate="${esc(s)}">${esc(stName(s))}</button>`).join('')}</div></div>`).join('')
        }${pend.map((p) => `<div class="sri-p">#${p[1]} · ${esc(p[2])} · 待合并</div>`).join('')}${rows.length || pend.length ? '' : '<div class="sri-empty">还没有页面</div>'}</div>`;
      };
      return `${css}<div class="sri">
        <div class="sri-sum"><div class="sri-kpi"><b>${all.length}</b><small>页面</small></div><div class="sri-kpi"><b>${nStates}</b><small>状态</small></div><div class="sri-kpi"><b>${prs.size}</b><small>已合并 PR</small></div></div>
        <div class="sri-jump">${AREAS.map((a, i) => `<a href="javascript:void 0" onclick="var e=document.getElementById('sri-a${i}');e&&e.scrollIntoView({behavior:'smooth',block:'start'})">${esc(a)}</a>`).join('')}</div>
        <div class="sri-h"><span>流程图</span><span>轻点进入</span></div>
        <div class="sri-flow"><h4>作者</h4>${steps(AUTHOR)}<h4>玩家</h4>${steps(PLAYER)}</div>
        ${AREAS.map(area).join('')}
        <div class="sri-foot">每小时由集成器（H11）更新。灰色项为尚未合并的 PR。轻点状态直接打开该页的对应状态。</div>
      </div>`;
    },
  });
})(window.Proto);
