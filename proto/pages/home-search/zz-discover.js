/* Discovery completeness (gap #8, #23, #24): notification settings for the mini-program's subscribed reminders
   (utils/subscribe.js: 报名成功 / 活动开始 / 退款) + roam recall, push-permission prompt on the inbox, QR door-code entry and
   universal links (pages/index/index.js scan-entry), "login resumes the pending action", search-map "搜索这片区域" and a
   活动 / 店铺 layer switch (pages/searchmap/index.js 428-434, 606-644). */
(function (P) {
  'use strict';
  const { ui, esc } = P;
  const I = P.icon;
  const J = (o) => esc(JSON.stringify(o));
  let pushOn = false;

  /* ---------- 通知设置 ---------- */
  const GROUPS = [
    ['活动与订单', [['报名成功', '付款完成后告诉你集合时间和地点', true], ['活动开始提醒', '开始前 2 小时和 15 分钟', true], ['退款进度', '退款受理、到账', true], ['票即将过期', '过期前 3 天', true]]],
    ['漫游', [['漫游召回', '一周没出门时，推荐一条附近的路线', false], ['城市点亮里程碑', '点亮 10%、25%、50% 时', true], ['组队邀请', '好友邀请你一起走', true]]],
    ['社交', [['频道 @ 提及', '有人在频道里 @ 你', true], ['私信', '新的私信', true], ['点赞与评论', '你的帖文有新互动', false], ['新粉丝', '', false]]],
  ];
  P.page({
    id: 'notify-settings', title: '通知设置', area: '我的', route: null,
    states: ['normal', 'denied', 'quiet', 'loading', 'error', 'signed-out'],
    render: ({ state }) => {
      // state gap (create area): the toggles are saved to the account — guests sign in first, the read can wait or fail
      if (state === 'signed-out') return ui.signedOut({ detail: '登录后设置要接收哪些提醒' });
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'error') return ui.error({ detail: '通知设置没有加载出来，检查网络后重试' });
      const denied = state === 'denied';
      return `${denied ? `<div class="banner err" role="alert">${I('bell-slash', 16)}<span>系统通知已关闭，下面的提醒都收不到</span><button class="link" style="margin-left:auto" data-dialog='${J({ title: '在“设置”中打开通知', msg: '设置 › 城瘾 › 通知 › 允许通知', ok: '去设置', then: { state: 'normal' } })}'>去打开</button></div>` : ''}
        <div class="group">${ui.cell({ icon: 'bell', title: '允许推送通知', sub: denied ? '已在系统设置中关闭' : '锁屏、横幅和灵动岛', toggle: !denied })}${ui.cell({ icon: 'clock', title: '勿扰时段', value: state === 'quiet' ? '22:00–08:00' : '关闭', on: { asheet: { title: '勿扰时段', items: [{ t: '关闭', state: 'normal' }, { t: '22:00–08:00', state: 'quiet' }, { t: '23:00–09:00', toast: '已设为 23:00–09:00' }] } } })}</div>
        ${GROUPS.map(([g, rows]) => `<div class="group-title">${g}</div><div class="group">${rows.map(([t, d, on]) => ui.cell({ title: t, sub: d || undefined, toggle: !denied && on })).join('')}</div>`).join('')}
        <div class="group-foot">提醒和小程序的订阅消息一致；在 App 里通过推送送达，进行中的漫游会显示在灵动岛。</div>`;
    },
  });

  /* ---------- 扫码进入 / 通用链接 ---------- */
  P.page({
    id: 'scan-entry', title: '扫一扫', area: '首页', route: '/pages/index/index (scan)', nav: { clear: true, title: '' },
    states: ['normal', 'found', 'invalid', 'no-camera', 'link'],
    render: ({ state }) => {
      if (state === 'no-camera') return `<div style="height:120px"></div>${ui.noPermission({ title: '需要相机权限', detail: '扫门店、活动或主题上的城瘾码', action: { label: '去设置', on: { dialog: { title: '在“设置”中允许相机', ok: '去设置', then: { state: 'normal' } } } } })}`;
      const found = state === 'found';
      return `<div class="se-cam" role="img" aria-label="相机取景"><div class="se-frame${found ? ' ok' : ''}${state === 'invalid' ? ' bad' : ''}"><i></i><i></i><i></i><i></i><span class="se-line"></span></div>
        <p class="se-hint">${state === 'invalid' ? '这个码不是城瘾的，换一个试试' : found ? '已识别：门店码' : '把门店、活动或主题上的城瘾码放进框里'}</p></div>
        ${found ? `<div class="se-card"><img src="assets/fe-night.jpg" alt=""><div><small>门店码 · 外滩老码头</small><b>外滩夜行 · 第 3 站</b><span>你在 30 米内，可以直接开始这一站</span></div></div>
          <div class="cta"><button class="btn secondary" data-state="normal">重新扫描</button><button class="btn primary" data-push="play-session" data-pstate="leg">开始这一站</button></div>`
        : `<div class="se-row"><button class="glass-btn" data-state="found" aria-label="模拟扫到门店码">${I('qr', 20)}<span>模拟扫码</span></button><button class="glass-btn" data-toast="打开相册" aria-label="从相册识别">${I('image', 20)}<span>相册</span></button><button class="glass-btn" data-sheet="se-code" aria-label="输入编号">${I('pencil', 20)}<span>输入编号</span></button></div>`}`;
    },
    sheets: {
      'se-code': () => `<h4>输入城瘾码</h4><label class="field"><input inputmode="latin" placeholder="例如：CY-7Q2K" aria-label="城瘾码" style="text-transform:uppercase"><div class="hint">印在门店桌牌、活动海报和主题卡上</div></label><div class="pad"><button class="btn primary" data-state="found">确认</button></div>`,
    },
  });
  // universal link / door-code landing (chein.app/t/…): shown when the app is opened from a link
  P.sheets = P.sheets || {};
  P.sheets['link-open'] = () => `<h4>打开链接</h4><div class="se-card" style="margin:0 16px"><img src="assets/flavor-tour.jpg" alt=""><div><small>chein.app/t/CY-7Q2K · 来自 阿柚 的邀请</small><b>街头寻味猎人</b><span>城市定向 · 3 章 · 约 4 小时</span></div></div>
    <div class="pad gap8" style="margin-top:14px"><button class="btn primary" data-push="topic-detail">查看主题</button><button class="btn secondary" data-close>稍后</button></div><div class="group-foot" style="text-align:center">通过邀请首单立减 10 元，邀请人获得 1 枚纪念印章</div>`;

  /* ---------- 登录后继续刚才的操作 ---------- */
  let pending = null;
  document.addEventListener('click', (e) => {
    const b = e.target.closest('[data-push="login"]'); if (b) { const scr = document.querySelector('#stack > .screen:last-child'); if (scr && scr.dataset.page !== 'login') pending = { id: scr.dataset.page, label: (scr.querySelector('.lt,.nav .t') || {}).textContent || '' }; return; }
    const lg = e.target.closest('.screen[data-page="login"] [data-busy]');
    if (lg && pending && /登录|Apple/.test(lg.textContent)) { const p = pending; pending = null; setTimeout(() => { P.nav.push(p.id); P.toast('已登录，继续' + (p.label ? '「' + p.label.trim() + '」' : '刚才的操作')); }, 1000); }
  }, true);

  /* ---------- runtime patches ---------- */
  const start = P.start;
  P.start = function () {
    const nt = P.pages.notifications;
    if (nt && !nt._z) {
      nt._z = true;
      nt.nav = { title: '通知', right: [{ icon: 'gear', label: '通知设置', on: { push: 'notify-settings' } }, { icon: 'ellipsis', label: '更多', on: { asheet: { items: [{ t: '全部标为已读', hs: 'notifAll' }, { t: '通知设置', push: 'notify-settings' }] } } }] };
      const r = nt.render; nt.render = (ctx) => { const html = r(ctx); return (!pushOn && ctx.state === 'normal') ? `<div class="np-card" data-np><span class="ic">${I('bell', 20)}</span><div><b>打开推送，不错过集合时间</b><span>报名成功、活动开始和退款进度会第一时间告诉你</span></div><button class="btn small" style="background:#F8F8F8;color:#000" data-np-on>打开</button></div>` + html : html; };
    }
    const sm = P.pages['search-map'];
    if (sm && !sm._z) {
      sm._z = true; const b0 = sm.bind;
      sm.bind = (root, ctx) => {
        if (b0) b0(root, ctx);
        const map = root.querySelector('[data-hsm="map"]'); if (!map) return;
        map.insertAdjacentHTML('beforeend', `<button class="sm-area" hidden data-sm-area>${I('search', 14)}搜索这片区域</button><div class="sm-layers" role="tablist" aria-label="地图图层">${['全部', '活动', '店铺'].map((t, i) => `<button role="tab" class="${i ? '' : 'sel'}" data-sm-l="${i}">${t}</button>`).join('')}</div>`);
        let down = null;
        map.addEventListener('pointerdown', (e) => { down = { x: e.clientX, y: e.clientY }; });
        map.addEventListener('pointerup', (e) => { if (down && Math.hypot(e.clientX - down.x, e.clientY - down.y) > 24) root.querySelector('[data-sm-area]').hidden = false; down = null; });
        map.addEventListener('wheel', () => { root.querySelector('[data-sm-area]').hidden = false; }, { passive: true });
        root.querySelector('[data-sm-area]').addEventListener('click', (e) => { e.stopPropagation(); const a = e.currentTarget; a.innerHTML = '<span class="sp"></span>正在搜索…'; setTimeout(() => { a.hidden = true; a.innerHTML = I('search', 14) + '搜索这片区域'; root.querySelectorAll('[data-hsm="mk"]').forEach((m, i) => { m.classList.remove('in'); void m.offsetWidth; m.classList.add('in'); m.style.animationDelay = i * 60 + 'ms'; }); P.toast('这片区域有 ' + root.querySelectorAll('[data-hsm="mk"]').length + ' 个结果'); }, 800); });
        root.querySelectorAll('[data-sm-l]').forEach((b) => b.addEventListener('click', (e) => { e.stopPropagation(); root.querySelectorAll('[data-sm-l]').forEach((x) => x.classList.toggle('sel', x === b)); const k = +b.dataset.smL; root.querySelectorAll('[data-hsm="mk"]').forEach((m) => { m.hidden = (k === 1 && m.classList.contains('m')) || (k === 2 && !m.classList.contains('m')); }); }));
      };
    }
    // home feed: scan entry next to search
    const hf = P.pages['home-feed'];
    if (hf && !hf._z) { hf._z = true; const n0 = hf.nav; hf.nav = (ctx) => { const n = typeof n0 === 'function' ? n0(ctx) : n0; if (!n) return n; return Object.assign({}, n, { right: [{ icon: 'qr', label: '扫一扫', on: { push: 'scan-entry' } }].concat(n.right || []) }); }; }
    return start.apply(this, arguments);
  };
  document.addEventListener('click', (e) => { const b = e.target.closest('[data-np-on]'); if (!b) return; e.stopPropagation(); P.openDialog({ title: '“城瘾”想给你发送通知', msg: '通知可能包括提醒、声音和图标标记。可以在“设置”中更改。', cancel: '不允许', ok: '允许', then: { toast: '已打开推送通知' } }); pushOn = true; const c = b.closest('[data-np]'); if (c) c.remove(); }, true);

  const css = `
.np-card{display:flex;gap:12px;align-items:center;margin:4px 16px 12px;padding:14px;border-radius:16px;background:rgba(10,132,255,.14);border:.5px solid rgba(10,132,255,.3)}
.np-card .ic{width:40px;height:40px;border-radius:12px;background:#0A84FF;display:grid;place-items:center;flex:0 0 auto}
.np-card b{display:block;font:600 15px var(--sys)}.np-card span{display:block;font-size:12px;color:var(--ink2)}
.se-cam{position:relative;height:560px;margin-top:-106px;background:radial-gradient(120% 80% at 50% 40%,#2a2f3a,#0b0c10);display:flex;flex-direction:column;align-items:center;justify-content:center}
.se-frame{position:relative;width:236px;height:236px}
.se-frame i{position:absolute;width:40px;height:40px;border:4px solid #fff;border-radius:8px}
.se-frame i:nth-child(1){left:0;top:0;border-right:0;border-bottom:0}.se-frame i:nth-child(2){right:0;top:0;border-left:0;border-bottom:0}.se-frame i:nth-child(3){left:0;bottom:0;border-right:0;border-top:0}.se-frame i:nth-child(4){right:0;bottom:0;border-left:0;border-top:0}
.se-frame.ok i{border-color:#30D158}.se-frame.bad i{border-color:#FF453A}
.se-line{position:absolute;left:10px;right:10px;height:2px;background:linear-gradient(90deg,transparent,#0A84FF,transparent);animation:seScan 2s ease-in-out infinite}
.se-frame.ok .se-line{display:none}
@keyframes seScan{0%,100%{top:12px}50%{top:220px}}
.se-hint{margin:22px 24px 0;text-align:center;color:rgba(255,255,255,.85);font-size:15px}
.se-row{display:flex;justify-content:center;gap:12px;margin:18px 16px}
.se-row .glass-btn{flex-direction:column;height:72px;width:96px;border-radius:22px;font-size:12px}
.se-card{display:flex;gap:12px;align-items:center;margin:14px 16px 0;padding:12px;border-radius:16px;background:rgba(255,255,255,.08)}
.se-card img{width:64px;height:64px;border-radius:12px;object-fit:cover}
.se-card small{display:block;font-size:12px;color:var(--ink3)}.se-card b{display:block;font:700 15px var(--sysd)}.se-card span{display:block;font-size:13px;color:var(--ink2)}
.sm-area{position:absolute;left:50%;top:118px;transform:translateX(-50%);z-index:5;display:inline-flex;align-items:center;gap:6px;height:36px;padding:0 16px;border-radius:16px;border:0;background:#F8F8F8;color:#0A0A0A;font:600 13px var(--sys);box-shadow:0 6px 18px rgba(0,0,0,.35);cursor:pointer;animation:ctxIn .3s cubic-bezier(.3,1.25,.5,1)}
.sm-layers{position:absolute;right:12px;top:164px;z-index:5;display:flex;flex-direction:column;gap:2px;padding:3px;border-radius:12px;background:rgba(30,30,34,.7);backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
.sm-layers button{height:30px;padding:0 10px;border:0;border-radius:12px;background:none;color:var(--ink2);font:600 12px var(--sys);cursor:pointer}
.sm-layers button.sel{background:rgba(255,255,255,.16);color:#fff}`;
  const st = document.createElement('style'); st.textContent = css; document.head.appendChild(st);
})(window.Proto);
