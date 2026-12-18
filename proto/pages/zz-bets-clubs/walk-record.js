/* Bet 5 · 边走边录: record a walk, drop stops along it, turn it into a mini template.
   Follows Pokémon GO Routes "Make a Route" (choose a start → hit record → fill out info → submit for review) and
   komoot's Record tab (big record button, live distance / time, pause / finish). Location history has its own
   consent with delete (common rule 5); in China the PIPL separate-consent line is shown. */
(function (P) {
  'use strict';
  const X = P.bcc; const { I, at } = X;
  const ui = P.ui;
  const TRACK = [[60, 230], [80, 210], [95, 180], [120, 160], [150, 140], [175, 150], [205, 175], [230, 190], [255, 200], [280, 175], [300, 150], [320, 120]];
  const DROPS = { recording: [0, 4], paused: [0, 4, 7], finished: [0, 4, 7, 11] };
  const consentText = () => (X.cn()
    ? '位置轨迹属于敏感个人信息。我们单独征得你的同意：只在你点「开始录制」后记录，轨迹只存在你的手机里，直到你把它发布成模板；随时可以在「设置 › 隐私 › 轨迹记录」里删除。'
    : '只在你点「开始录制」后记录位置。轨迹只存在你的手机里，直到你把它发布成模板；随时可以在「设置 › 隐私 › 轨迹记录」里删除。');

  P.page({
    id: 'walk-record', title: '边走边录', area: '创作者 · 迷你模板（新）', route: null,
    states: ['normal', 'recording', 'paused', 'finished', 'no-consent'],
    nav: ({ state }) => ({ title: '边走边录', right: state === 'finished' ? [{ icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '删除这段轨迹', destructive: true, dialog: { title: '删除这段轨迹？', msg: '轨迹和放下的站点会从手机里删除，不能恢复。', ok: '删除', danger: true, alert: true, then: X.then({ state: 'normal', toast: '轨迹已删除' }) } }, { t: '只保存，不做模板', toast: '已保存到「我的轨迹」' }] } } }] : [] }),
    render: ({ state }) => {
      const on = DROPS[state] || [];
      const upto = state === 'recording' ? 6 : state === 'paused' ? 9 : state === 'finished' ? 12 : 0;
      const tr = TRACK.slice(0, upto);
      const map = X.map({ track: tr.length > 1 ? tr : null, stops: on.map((i) => TRACK[i]), me: state === 'finished' ? null : (tr[tr.length - 1] || [60, 230]), h: 360, label: '录制中的路线' });
      const stat = { normal: ['0.0', '00:00', 0], 'no-consent': ['0.0', '00:00', 0], recording: ['0.9', '14:20', 2], paused: ['1.6', '26:05', 3], finished: ['2.4', '38:12', 4] }[state];
      let html = `<div class="bc-wr-map">${map}${state === 'recording' ? '<span class="bc-rec"><i></i>录制中</span>' : state === 'paused' ? '<span class="bc-rec p">已暂停</span>' : ''}</div>
        <div class="bc-tiles"><div><b>${stat[0]}</b><span>公里</span></div><div><b class="num">${stat[1]}</b><span>用时</span></div><div><b>${stat[2]}</b><span>站点</span></div></div>`;
      if (state === 'normal' || state === 'no-consent') {
        html += `<div class="bc-wr-intro"><b>走一遍你喜欢的路</b><span>边走边在想让人停下来的地方「放一站」，走完直接做成迷你模板。</span></div>
          <div class="bc-pad"><button class="bc-recbtn" data-sheet="wr-consent" aria-label="开始录制"><i></i></button></div>
          ${state === 'no-consent' ? X.note('lock', '你还没同意记录轨迹，录制不会开始。') : X.note('lock', '只在录制时记录位置，可随时删除。')}`;
      } else if (state === 'recording' || state === 'paused') {
        html += `<div class="bc-wr-ctl"><button class="bc-ctl"${at({ state: state === 'recording' ? 'paused' : 'recording' })} aria-label="${state === 'recording' ? '暂停' : '继续'}">${state === 'recording' ? '<span class="pz"></span>' : I('play', 22)}<small>${state === 'recording' ? '暂停' : '继续'}</small></button>
          <button class="bc-drop"${at({ toast: '在这里放了一站' })}>${I('pin', 22)}<b>在这里放一站</b></button>
          <button class="bc-ctl"${at({ dialog: { title: '结束录制？', msg: '结束后可以把这段路做成迷你模板。', ok: '结束', alert: true, then: { state: 'finished' } } })} aria-label="结束"><span class="sq"></span><small>结束</small></button></div>
          ${X.note('info', '锁屏也会继续录。路过让你想停下来的地方，就放一站。')}`;
      } else {
        html += `<div class="bc-hd"><b>放下的站</b><span>4 站</span></div><div class="group bc-g">${['外白渡桥', '上海大厦', '乍浦路桥', '邮政大楼'].map((n, i) => `<div class="cell"><span class="bc-num">${i + 1}</span><div class="tx"><b>${n}</b><span>${['起点', '录到 0.8 公里时', '录到 1.7 公里时', '终点'][i]}</span></div></div>`).join('')}</div>
          <div class="bc-cta col"><button class="btn primary"${at({ push: 'mini-template', pstate: 'from-walk' })}>做成迷你模板</button><button class="btn line"${at({ toast: '已保存到「我的轨迹」' })}>先保存</button></div>
          ${X.note('lock', '轨迹只在你的手机里。做成模板并通过审核后，别人只看到站点，不看到你走的每一步。')}`;
      }
      return `<div class="bc-wr">${html}<div class="spacer"></div></div>`;
    },
    sheets: {
      'wr-consent': () => ({ medium: true, html: `<h4>记录这段路的轨迹？</h4><div class="bc-pad gap12"><p class="bc-p0">${consentText()}</p>
        <button class="btn primary"${at(X.then({ state: 'recording', toast: '开始录制' }))}>同意并开始</button><button class="btn line"${at(X.then({ state: 'no-consent' }))}>不同意</button></div>` }),
    },
    bind: (root, ctx) => {
      if (ctx.state !== 'recording') return;
      const t = root.querySelector('.bc-tiles .num'); if (!t) return;
      let s = 14 * 60 + 20;
      const iv = setInterval(() => { if (!root.isConnected) { clearInterval(iv); return; } s++; t.textContent = `${String(Math.floor(s / 60)).padStart(2, '0')}:${String(s % 60).padStart(2, '0')}`; }, 1000);
    },
  });

  const st = document.createElement('style');
  st.textContent = `
.bc-wr-map{position:relative;height:340px;margin:0 16px;border-radius:24px;overflow:hidden}
.bc-rec{position:absolute;left:12px;top:12px;display:inline-flex;align-items:center;gap:6px;padding:6px 12px;border-radius:14px;background:rgba(0,0,0,.6);backdrop-filter:blur(12px);font:600 13px var(--sys)}
.bc-rec i{width:8px;height:8px;border-radius:4px;background:#FF453A;animation:bc-blink 1.2s infinite}.bc-rec.p{color:#FFD60A}
@keyframes bc-blink{50%{opacity:.25}}
.bc-wr-intro{margin:18px 20px 6px;display:flex;flex-direction:column;gap:4px}.bc-wr-intro b{font:700 20px var(--sysd)}.bc-wr-intro span{color:var(--ink2);font-size:14.5px;line-height:1.5}
.bc-recbtn{display:block;margin:10px auto 0;width:84px;height:84px;border-radius:50%;border:4px solid #fff;background:none;cursor:pointer;display:grid;place-items:center}
.bc-recbtn i{width:62px;height:62px;border-radius:50%;background:#FF453A;transition:transform .3s var(--spring)}.bc-recbtn:active i{transform:scale(.9)}
.bc-wr-ctl{display:flex;align-items:center;justify-content:space-between;gap:10px;margin:16px 16px 0}
.bc-ctl{width:64px;display:flex;flex-direction:column;align-items:center;gap:4px;background:none;border:0;color:#fff;cursor:pointer}
.bc-ctl>span,.bc-ctl>svg{width:52px;height:52px;border-radius:26px;background:#2C2C2E;display:grid;place-items:center;padding:15px;box-sizing:border-box}
.bc-ctl .pz{background:#2C2C2E linear-gradient(90deg,transparent 35%,#fff 35% 45%,transparent 45% 55%,#fff 55% 65%,transparent 65%) center/22px 20px no-repeat}
.bc-ctl .sq{background:#2C2C2E linear-gradient(#FF453A,#FF453A) center/18px 18px no-repeat}
.bc-ctl small{font-size:12px;color:#8E8E93}
.bc-drop{flex:1;height:60px;border-radius:30px;border:0;background:#fff;color:#000;display:flex;align-items:center;justify-content:center;gap:8px;font:700 16px var(--sys);cursor:pointer;transition:transform .3s var(--spring)}
.bc-drop:active{transform:scale(.96)}
.phone.reduce-motion .bc-rec i{animation:none}
@media (prefers-reduced-motion: reduce){.bc-rec i{animation:none}}
`;
  document.head.appendChild(st);
})(window.Proto);
