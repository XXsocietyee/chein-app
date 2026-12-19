/* opt-play · arrival engine, QR scan, photo proof + AI score, unknown-result readback (FEATURE-GAPS #1 #3 #7).
   Thresholds follow the mini-program pages/play/utils/arrival-radius.js (arrival-policy v2):
   start: accuracy > 200 m → 定位不准; distance − min(acc, 200) ≤ 300 m passes.
   visit (free explore): radius clamp(300..500); accuracy missing → 80 m; pass if distance ≤ radius + min(acc, 100).
   50 m only lights the 「我已到达」 button; the server decides. Copy from pages/play/utils/arrival-guard-view.js. */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const reduce = () => window.matchMedia && matchMedia('(prefers-reduced-motion: reduce)').matches;
  const buzz = (p) => { try { (window.Proto && window.Proto.haptic ? window.Proto.haptic((Array.isArray(p) ? 'success' : (p >= 20 ? 'rigid' : p >= 12 ? 'medium' : 'light'))) : 0); } catch (_) { /* no haptics on web */ } };
  const OP = (P.opPlay = P.opPlay || {});
  const L = (zh, en) => (P.lang && P.lang() === 'en' ? en : zh);

  const css = `
.op-wrap{min-height:100%;padding:0 16px 140px;display:flex;flex-direction:column;gap:14px}
.op-map{position:relative;height:300px;margin:0 -16px;background:#0f1523 center/cover;overflow:hidden}
.op-map::after{content:"";position:absolute;inset:0;background:linear-gradient(180deg,rgba(10,10,11,.35),rgba(10,10,11,0) 30%,rgba(10,10,11,0) 65%,#0A0A0B)}
.op-ring{position:absolute;left:50%;top:48%;border-radius:50%;transform:translate(-50%,-50%);border:1.5px dashed rgba(255,255,255,.45);pointer-events:none}
.op-ring.hl{border:2px solid #30D158;background:rgba(48,209,88,.12);box-shadow:0 0 0 6px rgba(48,209,88,.08)}
.op-target{position:absolute;left:50%;top:48%;transform:translate(-50%,-100%);display:flex;flex-direction:column;align-items:center;gap:4px;z-index:2}
.op-target i{width:34px;height:34px;border-radius:50%;background:#C8102E;border:3px solid #fff;display:grid;place-items:center;color:#fff;font:700 13px var(--sys);font-style:normal}
.op-target b{font:600 12px var(--sys);background:rgba(0,0,0,.6);padding:2px 8px;border-radius:8px}
.op-me{position:absolute;width:16px;height:16px;margin:-8px 0 0 -8px;border-radius:50%;background:#0A84FF;box-shadow:0 0 0 3px #fff;z-index:2;transition:left 1s var(--ease),top 1s var(--ease)}
.op-me::before{content:"";position:absolute;left:50%;top:50%;width:var(--acc,40px);height:var(--acc,40px);margin:calc(var(--acc,40px)/-2) 0 0 calc(var(--acc,40px)/-2);border-radius:50%;background:rgba(10,132,255,.18);border:1px solid rgba(10,132,255,.45)}
.op-pill{display:inline-flex;align-items:center;gap:8px;align-self:center;margin-top:-34px;position:relative;z-index:3;height:36px;padding:0 14px;border-radius:16px;background:rgba(28,28,32,.82);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);border:.5px solid rgba(255,255,255,.14);font:600 13px var(--sys);font-variant-numeric:tabular-nums}
.op-pill .d{width:8px;height:8px;border-radius:50%}
.op-h{font:700 20px var(--sysd);margin:4px 0 0}
.op-p{margin:0;color:var(--ink2);line-height:1.55;font-size:15px}
.op-steps{display:flex;gap:6px}
.op-steps span{flex:1;height:4px;border-radius:2px;background:rgba(255,255,255,.14)}
.op-steps span.on{background:#30D158}
.op-card{background:rgba(28,28,32,.7);border:.5px solid rgba(255,255,255,.08);border-radius:16px;padding:16px}
.op-row{display:flex;justify-content:space-between;gap:12px;padding:8px 0;font-size:15px}
.op-row+.op-row{border-top:.5px solid rgba(255,255,255,.08)}
.op-row span{color:var(--ink2)}
.op-bar{position:sticky;bottom:0;margin:16px -16px 0;padding:12px 16px 30px;background:linear-gradient(rgba(10,10,11,0),#0A0A0B 40%);display:flex;flex-direction:column;gap:10px;z-index:5}
.op-bar .btn{height:52px}
.op-tag{display:inline-flex;align-items:center;gap:6px;font:600 12px var(--sys);padding:4px 10px;border-radius:8px;background:rgba(255,255,255,.1)}
.op-tag.ok{background:rgba(48,209,88,.16);color:#5BE584}.op-tag.warn{background:rgba(255,159,10,.16);color:#FFB340}.op-tag.err{background:rgba(255,69,58,.16);color:#FF6961}
.op-cam{position:absolute;inset:0;background:#000 center/cover;filter:saturate(.8) brightness(.7)}
.op-cam-ui{position:relative;z-index:2;min-height:100%;display:flex;flex-direction:column;align-items:center;padding:110px 24px 40px;color:#fff;text-align:center}
.op-frame{width:250px;height:250px;margin:24px 0;position:relative;border-radius:28px;box-shadow:0 0 0 2000px rgba(0,0,0,.55)}
.op-frame i{position:absolute;width:40px;height:40px;border:4px solid #fff}
.op-frame i:nth-child(1){left:0;top:0;border-right:0;border-bottom:0;border-radius:24px 0 0 0}.op-frame i:nth-child(2){right:0;top:0;border-left:0;border-bottom:0;border-radius:0 24px 0 0}
.op-frame i:nth-child(3){left:0;bottom:0;border-right:0;border-top:0;border-radius:0 0 0 24px}.op-frame i:nth-child(4){right:0;bottom:0;border-left:0;border-top:0;border-radius:0 0 24px 0}
.op-frame .scan{position:absolute;left:14px;right:14px;height:2px;top:20%;background:linear-gradient(90deg,transparent,#30D158,transparent);animation:opScan 1.8s ease-in-out infinite alternate}
@keyframes opScan{to{top:80%}}
.op-frame.ok{box-shadow:0 0 0 2000px rgba(0,0,0,.55),inset 0 0 0 3px #30D158}
.op-cam-btns{display:flex;gap:28px;margin-top:auto}
.op-cam-btns button{width:62px;height:62px;border-radius:31px;border:0;background:rgba(255,255,255,.18);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px);color:#fff;display:grid;place-items:center;cursor:pointer}
.op-cam-btns button.on{background:#FFD60A;color:#000}
.op-shutter{width:76px!important;height:76px!important;border-radius:38px!important;background:#fff!important;box-shadow:0 0 0 5px rgba(255,255,255,.35)}
.op-score{display:flex;align-items:center;gap:16px}
.op-score .ring{width:86px;height:86px;border-radius:50%;display:grid;place-items:center;background:conic-gradient(var(--c,#30D158) calc(var(--v)*3.6deg),rgba(255,255,255,.12) 0);position:relative;flex:0 0 auto}
.op-score .ring::before{content:"";position:absolute;inset:7px;border-radius:50%;background:#16161a}
.op-score .ring b{position:relative;font:800 24px var(--sysd);font-variant-numeric:tabular-nums}
.op-check{display:flex;gap:10px;align-items:flex-start;padding:7px 0;font-size:15px}
.op-check i{width:22px;height:22px;border-radius:12px;display:grid;place-items:center;flex:0 0 auto;font-style:normal;font:700 13px var(--sys)}
.op-check i.y{background:rgba(48,209,88,.2);color:#5BE584}.op-check i.n{background:rgba(255,69,58,.2);color:#FF6961}
.op-pending{display:flex;flex-direction:column;align-items:center;gap:12px;text-align:center;padding:28px 18px}
.op-spin{width:56px;height:56px;border-radius:50%;border:4px solid rgba(255,255,255,.12);border-top-color:#FFB340;animation:spin 1s linear infinite}
.op-photo{height:220px;border-radius:16px;background:center/cover;position:relative;overflow:hidden}
.op-photo .stamp{position:absolute;right:12px;bottom:12px}
@media (prefers-reduced-motion:reduce){.op-frame .scan,.op-spin{animation:none}}
`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);

  /* ---------------- shared station + arrival model ---------------- */
  const STATION = { name: '老码头 · 第 3 站', addr: '黄浦区中山南路 505 号', chapter: '第三章 · 老码头的灯' };
  const ARRIVE = {
    approaching: { d: 286, acc: 18, me: [30, 78], tag: ['warn', '还差 236 米'], ring: 160 },
    'in-range': { d: 32, acc: 9, me: [49, 52], tag: ['ok', '已在站点旁'], ring: 160, hl: true },
    'too-far': { d: 612, acc: 22, me: [14, 90], tag: ['err', '太远了'], ring: 160 },
    'weak-gps': { d: 140, acc: 260, me: [40, 60], tag: ['warn', '定位不准'], ring: 160 },
    guard: { d: 41, acc: 11, me: [48, 53], tag: ['err', '未通过平台核验'], ring: 160 },
    blocked: { d: 36, acc: 10, me: [49, 52], tag: ['err', '本次到达未记录'], ring: 160 },
    reverify: { d: 22, acc: 8, me: [50, 50], tag: ['ok', '申诉已通过'], ring: 160, hl: true },
    rejected: { d: 36, acc: 10, me: [49, 52], tag: ['err', '申诉未通过'], ring: 160 },
    appeal: { d: 41, acc: 11, me: [48, 53], tag: ['warn', '申诉中'], ring: 160 },
    'appeal-sent': { d: 41, acc: 11, me: [48, 53], tag: ['warn', '申诉已提交'], ring: 160 },
    pending: { d: 28, acc: 8, me: [49, 51], tag: ['warn', '结果待确认'], ring: 160, hl: true },
    passed: { d: 18, acc: 7, me: [50, 49], tag: ['ok', '已到达'], ring: 160, hl: true },
  };
  const dotColor = { ok: '#30D158', warn: '#FF9F0A', err: '#FF453A' };
  function mapHtml(a) {
    return `<div class="op-map" style="background-image:url(assets/gameplay/map-9914601-dark.jpg)" role="img" aria-label="站点地图：${esc(STATION.name)}，你距离 ${a.d} 米">
      <span class="op-ring${a.hl ? ' hl' : ''}" style="width:${a.ring}px;height:${a.ring}px" aria-hidden="true"></span>
      <span class="op-target" aria-hidden="true"><i>3</i><b>${esc(STATION.name)}</b></span>
      <span class="op-me" style="left:${a.me[0]}%;top:${a.me[1]}%;--acc:${Math.min(160, Math.max(24, a.acc * 1.4))}px" aria-hidden="true"></span>
    </div>
    <div class="op-pill" role="status"><i class="d" style="background:${dotColor[a.tag[0]]}" aria-hidden="true"></i>距离 ${a.d} m · 精度 ±${a.acc} m · <b>${esc(a.tag[1])}</b></div>`;
  }

  /* ---------------- play-arrive ---------------- */
  P.page({
    id: 'play-arrive', title: '到达核验', area: '玩法', route: '/pages/play/index (arrive)', large: false,
    states: ['approaching', 'in-range', 'too-far', 'weak-gps', 'guard', 'blocked', 'appeal', 'appeal-sent', 'reverify', 'rejected', 'pending', 'passed', 'offline'],
    nav: { title: '到达核验', clear: true, right: [{ icon: 'qr', label: '扫码到达', on: { push: 'play-scan' } }] },
    sheets: {
      opAppeal: () => `<h4>申诉这次到达</h4><div class="pad gap12">
        <p class="op-p">说明你当时就在现场。附一张能看出站点的照片会快很多。人工复核一般在 24 小时内完成，结果会通知你。</p>
        <div class="field"><label>发生了什么</label><textarea placeholder="例如：我站在老码头 3 号门口，定位一直漂到江对岸">我在老码头门口，手机定位漂到了江边。</textarea></div>
        <div class="op-photo" style="background-image:url(assets/fe-night.jpg)" role="img" aria-label="已附现场照片"><span class="op-tag ok stamp">已附现场照片</span></div>
        <button class="btn primary" data-state="appeal-sent">提交申诉</button></div>`,
      // 12-19 v4: 移动速度异常 → 申诉 (reason + text) → 复核 → 原局重验. Words: play/index.js appealArrivalFromSheet / reverifyGuardArrival, guard-appeal.js
      opAppealReason: () => { const R = OP.apr || (OP.apr = { r: -1, t: '' });
        const reasons = [L('定位漂移，我当时就在站点', 'GPS drifted, I was at the stop'), L('坐车 / 骑车到附近后步行到达', 'Rode nearby, then walked in'), L('手机切到后台后回来', 'Phone was in the background'), L('其他原因', 'Other')];
        return `<h4>${L('申诉这次到达', 'Appeal this arrival')}</h4><div class="pad gap12">
        <p class="op-p" style="margin:0">${L('24 小时内给出结论。', 'You get a decision within 24 hours.')} ${L('结果会显示在「我的申诉」。', 'The result shows in My appeals.')}</p>
        <div class="op-card" style="padding:10px 14px"><div class="op-row"><span>${L('站点', 'Stop')}</span><b>${esc(STATION.name)}</b></div><div class="op-row"><span>${L('拦下原因', 'Blocked for')}</span><b>${L('移动速度异常', 'Unusual movement speed')}</b></div><div class="op-row"><span>${L('时间', 'Time')}</span><b>20:14</b></div></div>
        <div><div class="small muted" style="margin-bottom:2px">${L('申诉原因', 'Reason')}</div><div class="opr-chips" role="radiogroup" aria-label="${L('申诉原因', 'Reason')}" style="display:flex;flex-wrap:wrap;gap:8px;margin-top:6px">${reasons.map((t, i) => `<button class="chip${R.r === i ? ' on' : ''}" role="radio" aria-checked="${R.r === i}" data-opr-chip="${i}" style="white-space:normal;text-align:left">${esc(t)}</button>`).join('')}</div></div>
        <div class="field" style="margin:0"><label>${L('补充说明', 'Details')}</label><textarea id="opr-t" maxlength="500" placeholder="${L('请填写申诉理由（1–500 字）', 'Describe what happened (1–500 characters)')}">${esc(R.t)}</textarea><div class="hint" id="opr-h" aria-live="polite">${L('提交成功不代表已采纳。', 'Submitting does not mean it is accepted.')}</div></div>
        <button class="btn primary" data-opr-submit>${L('提交申诉', 'Submit appeal')}</button><button class="btn secondary" data-close>${L('取消', 'Cancel')}</button></div>`; },
      opWhy: () => `<h4>为什么还不能到达</h4><div class="pad gap12">
        <div class="op-card"><div class="op-row"><span>开局判定</span><b>300 米内，精度放宽最多 200 米</b></div><div class="op-row"><span>站点提示</span><b>50 米内点亮「我已到达」</b></div><div class="op-row"><span>定位精度</span><b>超过 200 米视为定位不准</b></div></div>
        <p class="op-p">端上只做预检，最终以服务器为准。走近一点，或在开阔处重新定位；实在不行就扫现场的码。</p><button class="btn secondary" data-close>知道了</button></div>`,
    },
    render: ({ state: st0 }) => { const state = st0 === 'normal' ? 'approaching' : st0;
      const a = ARRIVE[state] || ARRIVE.approaching;
      if (state === 'offline') return `<div class="op-wrap" style="padding-top:110px">${ui.offline()}<div class="op-card"><div class="op-h">网络没连上</div><p class="op-p">到达需要联网核验。你的位置已暂存，恢复网络后点重试会自动提交，不会丢。</p></div><div class="op-bar"><button class="btn primary" data-busy data-busy-then='{"state":"in-range"}'>重试</button></div></div>`;
      const body = {
        approaching: `<div class="op-h">往老码头走</div><p class="op-p">沿中山南路向南 236 米，看到红色铸铁路灯就到了。走到站点 50 米内，「我已到达」会亮起。</p>`,
        'in-range': `<div class="op-h">你已在站点旁</div><p class="op-p">绿圈就是站点范围。确认你就在门口，再按住盖印。</p>`,
        'too-far': `<div class="op-h">离站点还太远</div><p class="op-p">现在离老码头 612 米，超出了 300 米的开局范围。到附近再试，或者换一条离你近的路线。</p>`,
        'weak-gps': `<div class="op-h">定位不准</div><p class="op-p">现在的精度是 ±260 米，超过 200 米就无法判断你在哪。到开阔处等几秒，或直接扫现场的码到达。</p>`,
        guard: `<div class="op-h">本次到达未通过平台核验</div><p class="op-p">请重新获取定位，或使用现场扫码。此结果不是作弊判定。</p>`,
        blocked: `<div class="op-h">${L('移动速度异常，本次到达未记录', 'Unusual movement speed — this arrival was not recorded')}</div><p class="op-p">${L('如有误判可申诉。此结果不是作弊判定；已到过的站和本局进度都还在。', 'If this is a mistake you can appeal. This is not a cheating verdict; your earlier stops and progress are kept.')}</p>`,
        reverify: `<div class="op-h">${L('申诉已通过，请在本节点重新确认到达', 'Appeal accepted — confirm your arrival at this stop again')}</div><p class="op-p">${L('原局重验：仅本次获取当前位置；仍执行原现场条件和速度距离守卫，不补发奖励。', 'Re-check in the original session: your location is read once; the same on-site, speed and distance checks apply, and no rewards are re-issued.')}</p>`,
        rejected: `<div class="op-h">${L('申诉未通过', 'Appeal not accepted')}</div><p class="op-p">${L('复核结论：两次定位间隔 40 秒、相距 1.2 公里，不像步行。可以在现场扫码到达。', 'Review: two fixes 40 s and 1.2 km apart — not walking speed. You can still scan the code on site.')}</p>`,
        appeal: `<div class="op-h">可以申诉</div><p class="op-p">可读取原局申诉资格并提交理由；当前尚未提交申诉。</p>`,
        'appeal-sent': `<div class="op-h">申诉已提交</div><p class="op-p">人工复核一般 24 小时内完成，结果会出现在通知里。你可以先继续下一站，这一站的进度会保留。</p><p class="op-p tiny faint" style="margin:0">${L('复核中 · 申诉已提交，等待处理', 'Under review · submitted, waiting to be handled')}</p><div class="row" style="gap:16px;flex-wrap:wrap"><button class="link small" data-state="reverify">${L('看复核结果 · 已通过（演示）', 'Review result · accepted (demo)')}</button><button class="link small" data-state="rejected">${L('看复核结果 · 未通过（演示）', 'Review result · not accepted (demo)')}</button></div>`,
        pending: `<div class="op-card op-pending" role="status" aria-live="polite"><div class="op-spin" aria-hidden="true"></div><div class="op-h">结果待确认</div><p class="op-p">网络不稳，服务器还没回复。我们不会把它当成失败，<b data-op-cd>5</b> 秒后自动重试。</p><button class="btn secondary small" data-busy data-busy-then='{"state":"passed"}'>现在重试</button></div>`,
        passed: `<div class="op-h">已到达老码头</div><p class="op-p">第三章 · 老码头的灯 已解锁。故事会告诉你下一站。</p>`,
      }[state] || '';
      const steps = ['approaching', 'in-range', 'passed'].indexOf(state);
      const ast = ['blocked', 'appeal-sent', 'reverify', 'rejected'].includes(state) ? { blocked: 0, 'appeal-sent': 2, reverify: 3, rejected: 2 }[state] : -1;
      const apSteps = ast < 0 ? '' : `<div class="opr-steps" aria-label="${L('申诉进度', 'Appeal progress')}" style="display:grid;grid-template-columns:repeat(4,1fr);gap:6px">${[L('被拦下', 'Blocked'), L('申诉', 'Appeal'), L('复核', 'Review'), L('原局重验', 'Re-check')].map((t, i) => `<div style="text-align:center"><span style="display:block;height:4px;border-radius:2px;background:${i < ast ? '#30D158' : i === ast ? ({ blocked: '#FF453A', 'appeal-sent': '#FF9F0A', reverify: '#30D158', rejected: '#FF453A' })[state] : 'rgba(255,255,255,.16)'}"></span><span class="tiny${i <= ast ? '' : ' faint'}" style="display:block;margin-top:4px">${t}</span></div>`).join('')}</div>`;
      const bar = {
        approaching: `<button class="btn primary" disabled>我已到达 · 走近后点亮</button><button class="btn secondary" data-gp="tn-open" data-tn="station">开始导航</button><button class="btn secondary" data-sheet="opWhy">为什么还不能到达</button>`,
        'in-range': `<button class="btn primary" data-op-arrive>按住盖印 · 我已到达</button><button class="btn secondary" data-push="play-scan">扫现场的码</button>`,
        'too-far': `<button class="btn primary" data-push="play-hub">换一条近的路线</button><button class="btn secondary" data-gp="tn-open" data-tn="station">开始导航</button><button class="btn secondary" data-sheet="opWhy">判定规则</button>`,
        'weak-gps': `<button class="btn primary" data-push="play-scan">扫码到达</button><button class="btn secondary" data-busy data-busy-then='{"state":"in-range"}'>重新定位</button>`,
        guard: `<button class="btn primary" data-push="play-scan">现场扫码</button><button class="btn secondary" data-state="appeal">申诉</button>`,
        blocked: `<button class="btn primary" data-opr-open>${L('申诉', 'Appeal')}</button><button class="btn secondary" data-push="play-scan">${L('扫码到达', 'Scan to arrive')}</button><button class="btn secondary" data-push="play-session" data-pstate="leg">${L('先去下一站', 'Go to the next stop')}</button>`,
        reverify: `<button class="btn primary" data-dialog='${esc(JSON.stringify({ title: L('重新现场核验', 'Re-check on site'), msg: L('仅本次获取当前位置；仍执行原现场条件和速度距离守卫，不补发奖励。', 'Your location is read once; the same on-site, speed and distance checks apply, and no rewards are re-issued.'), ok: L('确定', 'OK'), then: { state: 'passed', toast: L('已到达', 'Arrived') } }))}'>${L('我已到达此站', 'I am at this stop')}</button><button class="btn secondary" data-push="appeal">${L('查看我的申诉', 'My appeals')}</button>`,
        rejected: `<button class="btn primary" data-push="play-scan">${L('扫码到达', 'Scan to arrive')}</button><button class="btn secondary" data-push="appeal">${L('查看我的申诉', 'My appeals')}</button>`,
        appeal: `<button class="btn primary" data-sheet="opAppeal">填写申诉</button><button class="btn secondary" data-back>先不申诉</button>`,
        'appeal-sent': `<button class="btn primary" data-push="play-session" data-pstate="leg">继续下一站</button><button class="btn secondary" data-push="appeal">${L('查看我的申诉', 'My appeals')}</button>`,
        pending: `<button class="btn secondary" data-back>稍后再看</button>`,
        passed: `<button class="btn primary" data-push="play-session" data-pstate="story">看故事</button>`,
      }[state];
      return `<div class="op-wrap">${mapHtml(a)}${steps >= 0 ? `<div class="op-steps" aria-label="到达进度">${[0, 1, 2].map((i) => `<span class="${i <= steps ? 'on' : ''}"></span>`).join('')}</div>` : ''}
        ${apSteps}<div><span class="op-tag ${a.tag[0]}">${esc(L(a.tag[1], ({ '本次到达未记录': 'Arrival not recorded', '申诉已通过': 'Appeal accepted', '申诉未通过': 'Appeal not accepted' })[a.tag[1]] || a.tag[1]))}</span></div>${body}
        <div class="op-card"><div class="op-row"><span>站点</span><b>${esc(STATION.name)}</b></div><div class="op-row"><span>地址</span><b>${esc(STATION.addr)}</b></div><div class="op-row"><span>章节</span><b>${esc(STATION.chapter)}</b></div></div>
        <div class="op-bar">${bar}</div></div>`;
    },
    bind: (root, ctx) => {
      const b = root.querySelector('[data-op-arrive]');
      if (b) { const go = () => { buzz(30); P.nav.setState(Math.random() < 0.35 ? 'pending' : 'passed'); }; if (P.sealHold) P.sealHold(b, { glyph: '码', title: '老码头', sub: '第 3 站 · 已到达' }); b.addEventListener('click', go); }
      const ob = root.querySelector('[data-opr-open]'); if (ob) ob.addEventListener('click', () => { OP.apr = { r: -1, t: '' }; P.openSheet('opAppealReason'); });
      const cd = root.querySelector('[data-op-cd]');
      if (cd && ctx.state === 'pending') { let n = 5; const t = setInterval(() => { if (!root.isConnected) { clearInterval(t); return; } n -= 1; cd.textContent = String(n); if (n <= 0) { clearInterval(t); P.nav.setState('passed'); } }, 1000); }
    },
  });

  if (!OP.aprBound) { OP.aprBound = true;
    document.addEventListener('click', (e) => {
      const c = e.target.closest('[data-opr-chip]');
      if (c) { const R = OP.apr || (OP.apr = { r: -1, t: '' }); R.r = +c.dataset.oprChip; c.parentNode.querySelectorAll('[data-opr-chip]').forEach((b) => { const on = b === c; b.classList.toggle('on', on); b.setAttribute('aria-checked', String(on)); }); return; }
      const s = e.target.closest('[data-opr-submit]'); if (!s) return;
      const R = OP.apr || (OP.apr = { r: -1, t: '' }); const ta = document.getElementById('opr-t'); const h = document.getElementById('opr-h');
      R.t = ta ? ta.value.trim() : '';
      if (R.r < 0) { h.textContent = L('请选择申诉原因', 'Pick a reason'); h.style.color = '#FF6961'; return; }
      if (!R.t) { h.textContent = L('请填写申诉理由', 'Please write your reason'); h.style.color = '#FF6961'; ta.focus(); return; }
      s.classList.add('busy'); s.textContent = '';
      setTimeout(() => { P.closeOverlays(); P.nav.setState('appeal-sent'); P.toast(L('申诉已提交，等待处理', 'Appeal submitted')); }, 700);
    });
  }

  /* ---------------- play-scan ---------------- */
  P.page({
    id: 'play-scan', title: '扫码到达', area: '玩法', route: '/pages/play/index (scan)', large: false,
    states: ['normal', 'torch', 'manual', 'success', 'invalid', 'denied'],
    nav: { title: '', clear: true },
    render: ({ state }) => {
      if (state === 'denied') return `<div class="op-wrap" style="padding-top:120px">${ui.noPermission({ title: '需要相机权限', detail: '扫码到达要用相机。你也可以手动输入码下方的 6 位数字。', action: { label: '手动输入', on: { state: 'manual' } } })}</div>`;
      if (state === 'manual') return `<div class="op-wrap" style="padding-top:110px"><div class="op-h">输入现场编号</div><p class="op-p">码牌下方有 6 位数字，比如 380 512。</p><div class="field"><label>现场编号</label><input inputmode="numeric" maxlength="7" placeholder="例如：380512" aria-label="现场编号" value="380512"></div><div class="op-bar"><button class="btn primary" data-busy data-busy-then='{"state":"success"}'>确认到达</button><button class="btn secondary" data-state="normal">改用扫码</button></div></div>`;
      const ok = state === 'success'; const bad = state === 'invalid';
      return `<div class="op-cam" style="background-image:url(assets/fe-night.jpg)" aria-hidden="true"></div><div class="op-cam-ui">
        <b style="font:700 20px var(--sysd)">${ok ? '已确认到达' : bad ? '这个码不属于这一站' : '对准站点的城瘾码'}</b>
        <span style="opacity:.8;margin-top:6px;font-size:13px">${ok ? '老码头 · 第 3 站' : bad ? '这是「外白渡桥」的码。走到老码头再扫一次。' : '码牌一般贴在门口或柜台上'}</span>
        <div class="op-frame${ok ? ' ok' : ''}" role="img" aria-label="扫码框"><i></i><i></i><i></i><i></i>${ok || bad ? '' : '<span class="scan"></span>'}</div>
        ${ok ? `<button class="btn primary" style="width:100%;height:52px" data-op-scanok>按住盖印</button>` : bad ? `<button class="btn primary" style="width:100%;height:52px" data-state="normal">再扫一次</button>` : ''}
        <div class="op-cam-btns"><button class="${state === 'torch' ? 'on' : ''}" data-state="${state === 'torch' ? 'normal' : 'torch'}" aria-label="手电筒" aria-pressed="${state === 'torch'}">${I('sparkle', 24)}</button><button class="op-shutter" aria-label="识别" data-busy data-busy-then='{"state":"success"}'></button><button data-state="manual" aria-label="手动输入编号">${I('pencil', 22)}</button></div>
      </div>`;
    },
    bind: (root) => { const b = root.querySelector('[data-op-scanok]'); if (b) { const go = () => { buzz(30); P.nav.push('play-arrive', {}, 'passed'); }; if (P.sealHold) P.sealHold(b, { glyph: '码', title: '老码头', sub: '扫码到达' }); b.addEventListener('click', go); } },
  });

  /* ---------------- play-proof: photo proof with consent + AI reference score ---------------- */
  P.page({
    id: 'play-proof', title: '拍照证明', area: '玩法', route: '/pages/play/index (photo)', large: false,
    states: ['consent', 'capture', 'scoring', 'pass', 'fail', 'pending'],
    nav: { title: '拍照证明' },
    render: ({ state }) => {
      const task = `<div class="op-card"><span class="op-tag">任务</span><div class="op-h" style="font-size:17px;margin-top:8px">拍下门牌上的年份</div><p class="op-p">门牌在老码头 3 号门左侧，铜色，数字要清楚。</p></div>`;
      if (state === 'consent') return `<div class="op-wrap">${task}<div class="op-card"><div class="op-h" style="font-size:17px">照片怎么用</div><p class="op-p">照片只用来判定这一站是否完成，会给你一个参考分。不公开，30 天后自动删除；你可以随时在设置里撤回。</p></div><div class="op-bar"><button class="btn primary" data-state="capture">同意并拍照</button><button class="btn secondary" data-push="play-scan">改用扫码</button></div></div>`;
      if (state === 'capture') return `<div class="op-cam" style="background-image:url(assets/fe-night.jpg)" aria-hidden="true"></div><div class="op-cam-ui"><b style="font:700 20px var(--sysd)">把门牌放进框里</b><span style="opacity:.8;margin-top:6px;font-size:13px">数字清楚、不要反光</span><div class="op-frame" style="height:180px"><i></i><i></i><i></i><i></i></div><div class="op-cam-btns"><button data-toast="已打开相册" aria-label="从相册选">${I('image', 22)}</button><button class="op-shutter" aria-label="拍照" data-state="scoring"></button><button data-toast="已切换镜头" aria-label="切换镜头">${I('camera', 22)}</button></div></div>`;
      if (state === 'scoring') return `<div class="op-wrap"><div class="op-photo" style="background-image:url(assets/fe-night.jpg)" role="img" aria-label="你拍的照片"></div><div class="op-card op-pending" role="status" aria-live="polite"><div class="op-spin" aria-hidden="true"></div><div class="op-h" style="font-size:17px">正在看照片…</div><p class="op-p">一般 3 秒内出结果</p></div></div>`;
      if (state === 'pending') return `<div class="op-wrap"><div class="op-photo" style="background-image:url(assets/fe-night.jpg)"></div><div class="op-card op-pending" role="status"><div class="op-spin" aria-hidden="true"></div><div class="op-h" style="font-size:17px">结果待确认</div><p class="op-p">照片已上传，判定结果还没回来。不会算失败，回到故事里也会继续等。</p><button class="btn secondary small" data-busy data-busy-then='{"state":"pass"}'>现在重试</button></div></div>`;
      const pass = state === 'pass'; const v = pass ? 86 : 42;
      const checks = pass ? [['y', '能看出是门牌'], ['y', '年份数字清楚：1927'], ['y', '拍摄位置在站点 50 米内']] : [['y', '能看出是门牌'], ['n', '数字反光，看不清年份'], ['n', '画面太暗']];
      return `<div class="op-wrap"><div class="op-photo" style="background-image:url(assets/fe-night.jpg)" role="img" aria-label="你拍的照片">${pass ? '<span class="op-tag ok stamp">已通过</span>' : ''}</div>
        <div class="op-card"><div class="op-score"><div class="ring" style="--v:${v};--c:${pass ? '#30D158' : '#FF9F0A'}" role="img" aria-label="参考分 ${v} 分，满分 100"><b>${v}</b></div><div><div class="op-h" style="font-size:17px">${pass ? '参考分 86 · 通过' : '参考分 42 · 再拍一张'}</div><p class="op-p">${pass ? '70 分以上就算完成这一站' : '70 分以上算完成。换个角度避开反光试试。'}</p></div></div>
        <div style="margin-top:10px">${checks.map(([k, t]) => `<div class="op-check"><i class="${k}" aria-hidden="true">${k === 'y' ? '✓' : '!'}</i><span>${k === 'y' ? '' : '<span class="sr">未通过：</span>'}${esc(t)}</span></div>`).join('')}</div></div>
        <div class="op-bar">${pass ? '<button class="btn primary" data-op-proof>按住盖印</button>' : '<button class="btn primary" data-state="capture">重拍</button><button class="btn secondary" data-sheet="opAppealPhoto">认为判错了？申诉</button>'}</div></div>`;
    },
    sheets: { opAppealPhoto: () => `<h4>申诉这次判定</h4><div class="pad gap12"><p class="op-p">我们会请人工再看一次照片，24 小时内给结果。</p><div class="field"><label>补充说明（选填）</label><textarea placeholder="例如：年份在门牌最下面一行"></textarea></div><button class="btn primary" data-toast="已提交申诉 · 结果会通知你">提交</button></div>` },
    bind: (root, ctx) => {
      if (ctx.state === 'scoring') setTimeout(() => { if (root.isConnected) P.nav.setState(Math.random() < 0.7 ? 'pass' : 'fail'); }, 2200);
      const b = root.querySelector('[data-op-proof]'); if (b) { const go = () => { buzz(30); P.nav.push('play-session', {}, 'story'); }; if (P.sealHold) P.sealHold(b, { glyph: '证', title: '门牌上的年份', sub: '照片证明 · 参考分 86' }); b.addEventListener('click', go); }
    },
  });

  /* ---------------- hook into play-session tools + orienteering ---------------- */
  OP.wrapSheet = (pageId, name, extra) => { const d = P.pages[pageId]; if (!d || !d.sheets || !d.sheets[name]) return; const orig = d.sheets[name]; d.sheets[name] = (c) => { const r = orig(c); return (typeof r === 'string' ? r : r.html) + extra(c); }; };
  const start = P.start;
  P.start = function () {
    OP.wrapSheet('play-session', 'tools', () => `<div style="height:12px"></div><div class="group-title">到达与核验</div>${ui.group([
      { icon: 'pin', title: '到达核验', sub: '距离、精度、申诉', on: { push: 'play-arrive', pstate: 'approaching' } },
      { icon: 'qr', title: '扫码到达', sub: '定位不准时用现场的码', on: { push: 'play-scan' } },
      { icon: 'camera', title: '拍照证明', sub: '拍照 + 参考分', on: { push: 'play-proof', pstate: 'consent' } },
      { icon: 'people', title: '领队台', sub: '开局、解锁章节、核销、广播', on: { push: 'play-lead' } },
      { icon: 'sparkle', title: '体感小游戏', sub: '指南针、摇一摇、静默、步数…', on: { push: 'play-sensor' } },
    ])}`);
    return start.apply(this, arguments);
  };
})(window.Proto);
