/* Merchant side: "Make your signature item a collectible".
   sc-merchant-home = mini-program merchant home (pages/merchant/index: hero · 累计收入 · four round quick actions ·
   block-level to-do rows rv-aftercare-alert), with one new row for the collectible. No restyle.
   sc-make = full-screen flow (type E): intro (IKEA Kreativ) → get ready (IKEA "1 of 5") → Object Capture (Apple coaching
   capsule + dial) → flip (IKEA "How does it look?") → processing / error (IKEA) → or import → details (IKEA product
   page + grouped form) → AR preview (Apple Store placing) → submitted (CapWords sticker result). */
(function (P) {
  'use strict';
  const esc = P.esc;
  const I = P.icon;
  const at = P.ui.attrs;
  const SC = P.SC;
  const { sticker, SHOP } = SC;
  const px = (rpx) => Math.round(rpx * 402 / 750);

  if (!document.getElementById('scm-css')) {
    const st = document.createElement('style'); st.id = 'scm-css';
    st.textContent = `
.scm{padding:4px 0 140px}
.scm-hero{padding:8px ${px(32)}px 0}
.scm-top{display:flex;align-items:flex-start;justify-content:space-between}
.scm-hi{font-size:${px(38)}px;line-height:1.4;color:#fff}
.scm-biz{display:inline-flex;align-items:center;gap:6px;margin-top:8px;height:28px;padding:0 12px;border-radius:14px;background:#1C1C1E;color:#E5E5EA;font-size:13px;border:0}
.scm-biz i{width:7px;height:7px;border-radius:50%;background:#30D158}
.scm-av{width:${px(112)}px;height:${px(112)}px;border-radius:50%;background:#1C1C1E center/cover;border:0;padding:0}
.scm-rev{padding:${px(32)}px 0 ${px(40)}px;text-align:center}
.scm-rev span{display:block;color:#8E8E93;font-size:13px;letter-spacing:.3px}
.scm-rev b{display:block;margin-top:4px;font-size:${px(88)}px;line-height:1.05;font-weight:400;letter-spacing:-1.4px;color:#fff}
.scm-acts{display:flex;justify-content:space-between;padding:0 ${px(32) + 10}px ${px(64)}px}
.scm-act{display:flex;flex-direction:column;align-items:center;gap:8px;width:${px(120)}px;border:0;background:none;color:#E5E5EA;font-size:12px;padding:0}
.scm-act .c{width:${px(120)}px;height:${px(120)}px;border-radius:50%;background:#1C1C1E;display:grid;place-items:center;color:#fff}
.scm-alert{display:flex;align-items:center;gap:10px;min-height:52px;margin:0 ${px(32)}px ${px(32)}px;padding:0 16px;border-radius:20px;background:#1C1C1E;border:0;width:calc(100% - ${px(64)}px);box-sizing:border-box;color:#fff;text-align:left;font:400 15px var(--sys,inherit)}
.scm-alert .mk{width:${px(14)}px;height:${px(14)}px;border-radius:50%;background:#FF453A;flex:none}
.scm-alert .mk.blue{background:#0A84FF}.scm-alert .mk.orange{background:#FF9F0A}
.scm-alert .tx{flex:1;min-width:0}
.scm-alert .chev{color:#636366;flex:none}
.scm-alert.big{min-height:76px;padding:10px 16px 10px 10px}
.scm-alert.big .stk{flex:0 0 56px;height:56px;border-radius:14px;background:#2a2521;display:grid;place-items:center}
.scm-alert.big b{display:block;font-size:16px;font-weight:600}
.scm-alert.big .nums{display:flex;gap:16px;margin-top:4px;color:#8E8E93;font-size:13px}
.scm-alert.big .nums em{font-style:normal;color:#fff;font-weight:600;font-size:15px;margin-right:3px}
.scm-sec{display:flex;justify-content:space-between;align-items:baseline;padding:8px ${px(32)}px 10px}
.scm-sec b{font:600 19px var(--sysd,inherit)}.scm-sec button{border:0;background:none;color:#8E8E93;font-size:14px}
.scm-proj{margin:0 ${px(32)}px;border-radius:22px;overflow:hidden;background:#1C1C1E;border:0;padding:0;width:calc(100% - ${px(64)}px);text-align:left;color:#fff;display:block}
.scm-proj .im{height:120px;background:url(assets/fe-night.jpg) center/cover}
.scm-proj .tx{padding:12px 14px 14px}.scm-proj b{display:block;font-size:16px}.scm-proj span{display:block;color:#8E8E93;font-size:13px;margin-top:3px}
/* stats sheet */
.scm-stats{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:4px 0 14px}
.scm-stats div{background:#2C2C2E;border-radius:16px;padding:12px}
.scm-stats b{display:block;font:600 24px var(--sysd,inherit)}.scm-stats span{display:block;color:#8E8E93;font-size:12px;margin-top:2px}
.scm-bars{display:flex;align-items:flex-end;gap:8px;height:90px;padding:10px 12px 0;background:#2C2C2E;border-radius:16px}
.scm-bars i{flex:1;background:#8E8E93;border-radius:4px 4px 0 0}.scm-bars i.today{background:#fff}
.scm-days{display:flex;gap:8px;padding:6px 12px 0;color:#8E8E93;font-size:11px}.scm-days span{flex:1;text-align:center}
/* make flow: header for the form states of the full-screen flow */
.scf{min-height:100%;background:#0A0A0B;padding-top:calc(env(safe-area-inset-top,0px) + 54px)}
.scf-hd{position:sticky;top:0;z-index:6;display:grid;grid-template-columns:44px 1fr 44px;align-items:center;padding:0 16px 8px;background:linear-gradient(#0A0A0B 70%,rgba(10,10,11,0))}
.scf-hd .t{text-align:center;display:flex;flex-direction:column;gap:1px}.scf-hd .t b{font:600 17px var(--sysd,inherit)}.scf-hd .t span{color:#8E8E93;font-size:12px}
.scf-intro{padding:8px 18px 150px}
.scf-intro .card{border-radius:26px;overflow:hidden;background:#1C1C1E}
.scf-intro .card .im{height:250px;display:grid;place-items:center;background:radial-gradient(80% 80% at 50% 50%,#3a2e25,#14110f 75%)}
.scf-intro .card .tx{padding:18px 18px 20px}
.scf-intro h2{font:700 26px var(--sysd,inherit);margin:0 0 6px;letter-spacing:-.3px}
.scf-intro .p{color:#C7C7CC;font-size:15px;line-height:1.5;margin:0}
.scf-pts{margin:18px 0 0;padding:0;list-style:none;display:flex;flex-direction:column;gap:12px}
.scf-pts li{display:flex;gap:12px;align-items:flex-start;color:#E5E5EA;font-size:15px;line-height:1.45}
.scf-pts li .ic{flex:0 0 30px;height:30px;border-radius:10px;background:#2C2C2E;display:grid;place-items:center;color:#fff}
.scf-help{color:#8E8E93;font-size:14px;margin:20px 4px 0;line-height:1.5}
.scf-help button{border:0;background:none;color:#64A8FF;font:inherit;padding:0}
.scf-pv{background:#1C1C1E;border-radius:24px;overflow:hidden}
.scf-stage{position:relative;height:240px;display:grid;place-items:center;background:radial-gradient(100% 90% at 50% 40%,#2e2925,#121110 72%);touch-action:pan-y;cursor:grab}
.scf-stage .who{position:absolute;left:12px;top:12px;background:rgba(0,0,0,.45);color:#C7C7CC;font-size:12px;padding:4px 10px;border-radius:12px}
.scf-stage .pills{position:absolute;left:0;right:0;bottom:12px;display:flex;justify-content:center;gap:8px}
.scf-stage .pills button{height:34px;padding:0 14px;border-radius:17px;border:.5px solid rgba(255,255,255,.2);background:rgba(40,40,42,.66);color:#fff;font:600 13px var(--sys,inherit);display:flex;align-items:center;gap:6px}
.scf-rot{transition:transform .4s cubic-bezier(.2,.8,.2,1);transform:perspective(500px) rotateY(var(--a,0deg))}
.scf-meta{display:flex;align-items:center;gap:10px;padding:14px 16px}
.scf-meta .tx{flex:1;min-width:0}.scf-meta b{display:block;font-size:16px;font-weight:600;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}.scf-meta span{display:block;color:#8E8E93;font-size:13px;margin-top:2px}
.scf-chip{flex:none;font-size:12px;font-weight:600;padding:4px 10px;border-radius:12px;background:#2C2C2E;color:#C7C7CC;display:inline-flex;align-items:center;gap:4px}
.scf-chip.orange{background:rgba(255,159,10,.16);color:#FFB340}.scf-chip.red{background:rgba(255,69,58,.16);color:#FF6961}.scf-chip.green{background:rgba(48,209,88,.16);color:#5BE584}
.scf-pv .sc-banner{margin:0 16px 14px}
.scf-done{min-height:100%;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:10px;padding:0 28px 160px;text-align:center;background:radial-gradient(70% 50% at 50% 38%,#2a2420,#0A0A0B 70%)}
.scf-done h2{font:700 26px var(--sysd,inherit);margin:34px 0 0}
.scf-done p{color:#C7C7CC;font-size:15px;line-height:1.5;margin:0}
.scf-opt{display:flex;align-items:center;gap:14px;width:100%;padding:12px 16px;min-height:64px;box-sizing:border-box;border:0;background:none;color:#fff;text-align:left;font-family:inherit}
.scf-opt+.scf-opt{border-top:.5px solid rgba(255,255,255,.08)}
.scf-opt .tx{flex:1}.scf-opt b{display:block;font-size:16px;font-weight:600}.scf-opt span{display:block;color:#8E8E93;font-size:13px;margin-top:2px;line-height:1.4}
.scf-opt .ck{width:22px;height:22px;border-radius:50%;border:1.5px solid #48484A;flex:none;display:grid;place-items:center}
.scf-opt.on .ck{background:#fff;border-color:#fff;color:#000}`;
    document.head.appendChild(st);
  }

  // ---------- merchant home (mini-program layout) + the collectible row ----------
  const ROW = {
    none: () => `<button class="scm-alert"${at({ push: 'sc-make', pstate: 'intro' })}><span class="mk blue"></span><span class="tx">把招牌做成收藏品，玩家到店才能收下</span><span class="chev">${I('chev', 14)}</span></button>`,
    review: () => `<button class="scm-alert"${at({ push: 'sc-make', pstate: 'submitted' })}><span class="mk orange"></span><span class="tx">招牌收藏品「河畔铜壶」待审核</span><span class="chev">${I('chev', 14)}</span></button>`,
    rejected: () => `<button class="scm-alert"${at({ push: 'sc-make', pstate: 'rejected' })}><span class="mk"></span><span class="tx">招牌收藏品未通过，看看原因</span><span class="chev">${I('chev', 14)}</span></button>`,
    live: () => `<button class="scm-alert big" aria-label="河畔铜壶，本周被找到 23 次，收藏者 118 人"${at({ sheet: 'scm-stats' })}><span class="stk">${sticker('kettle', 40)}</span><span class="tx"><b>河畔铜壶</b><span class="nums"><span><em>23</em>本周被找到</span><span><em>118</em>收藏者</span></span></span><span class="chev">${I('chev', 14)}</span></button>`,
    paused: () => `<button class="scm-alert big"${at({ sheet: 'scm-stats' })}><span class="stk" style="opacity:.45">${sticker('kettle', 40)}</span><span class="tx"><b>河畔铜壶 · 已暂停</b><span class="nums"><span>玩家暂时找不到它，已收下的不受影响</span></span></span><span class="chev">${I('chev', 14)}</span></button>`,
  };
  P.page({
    id: 'sc-merchant-home', title: '商家', area: '收藏品 · 商家', route: '/pages/merchant/index/index（新增一行）',
    states: Object.keys(ROW),
    nav: { title: '' },
    render: ({ state }) => `<div class="scm">
      <div class="scm-hero"><div class="scm-top"><div><div class="scm-hi">Hi，${esc(SHOP.name)}</div><button class="scm-biz"${at({ toast: '已打烊' })}><i></i>营业中</button></div><button class="scm-av" style="background-image:url(${SHOP.img})" aria-label="管理品牌资料"${at({ toast: '品牌资料' })}></button></div>
      <div class="scm-rev"><span>累计收入</span><b>¥12,840.50</b></div></div>
      <div class="scm-acts">${[['qr', '扫码'], ['people', '客户'], ['bag', '财务'], ['ellipsis', '更多']].map(([ic, t]) => `<button class="scm-act"${at(t === '更多' ? { asheet: { items: ['协作邀请', '退款售后', '核销记录', '手输码', '品牌资料'].map((x) => ({ t: x, toast: x })) } } : { toast: t })}><span class="c">${I(ic, 24)}</span>${t}</button>`).join('')}</div>
      ${(ROW[state] || ROW.none)()}
      <div class="scm-sec"><b>项目</b><button${at({ toast: '全部项目' })}>全部</button></div>
      <button class="scm-proj"${at({ toast: '外滩夜行计划' })}><div class="im"></div><div class="tx"><b>外滩夜行计划</b><span>承接第 3 站 · 今日 6 人到店</span></div></button>
    </div>`,
  });

  // C · collectible stats for the merchant (finds this week, collectors)
  P.sheets['scm-stats'] = () => {
    const bars = [6, 2, 4, 3, 1, 3, 4];
    return `<h4>河畔铜壶</h4><div class="sc-sh" style="padding:0 18px 10px">
      <div style="display:flex;gap:6px;margin:0 0 12px">${SC.rarChip('common')}<span class="sc-rar" style="background:rgba(48,209,88,.16);color:#5BE584">已上线</span></div>
      <div class="scm-stats"><div><b>23</b><span>本周被找到</span></div><div><b>118</b><span>收藏者</span></div><div><b>412</b><span>上线以来</span></div></div>
      <div class="scm-bars" aria-label="最近 7 天被找到的次数">${bars.map((n, i) => `<i class="${i === 6 ? 'today' : ''}" style="height:${n * 13}px"></i>`).join('')}</div>
      <div class="scm-days">${['五', '六', '日', '一', '二', '三', '今天'].map((d) => `<span>${d === '今天' ? d : '周' + d}</span>`).join('')}</div>
      <p class="sc-foot">只统计在店里收下的次数。收藏品不能买卖或转让，所以这里没有成交数据</p>
      <div style="display:flex;gap:10px;margin-top:14px"><button class="btn secondary"${at({ push: 'sc-make', pstate: 'details' })}>编辑故事</button><button class="btn secondary"${at({ asheet: { title: '河畔铜壶', items: [{ t: '下架', destructive: true, dialog: { title: '下架这个收藏品？', msg: '玩家再也找不到它，已经收下的人还会留着', ok: '下架', danger: true, alert: true, then: { state: 'none' } } }, { t: '暂停展示', state: 'paused' }, { t: '更换模型', push: 'sc-make', pstate: 'import' }, { t: '看看玩家看到的样子', push: 'sc-find', pstate: 'placed' }] } })}>更多</button></div>
    </div>`;
  };

  // ---------- make flow ----------
  const MODEL = {
    scan: { name: '河畔铜壶 · 物体扫描', meta: 'USDZ · 8.2 MB · 6.1 万个面 · 贴图 2048', chip: ['在 iPhone 上生成', ''] },
    glb: { name: 'riverside-kettle.glb', meta: 'USDZ · 12.4 MB · 8.7 万个面 · 贴图 2048', chip: ['已从 GLB 转成 USDZ', 'green'] },
    heavy: { name: 'riverside-kettle-hd.usdz', meta: 'USDZ · 31.6 MB · 16.4 万个面 · 贴图 3072', chip: ['偏大', 'orange'] },
    blocked: { name: 'riverside-kettle-raw.usdz', meta: 'USDZ · 58.3 MB · 34.0 万个面 · 贴图 4096', chip: ['不能用', 'red'] },
  };
  const RARITY = [
    { k: 'common', t: '常驻', s: '一直都在，营业时间里到店就能收下' },
    { k: 'limited', t: '限时', s: '只在你定的日子里出现，过了就收不到了' },
    { k: 'hidden', t: '隐藏款', s: '满足一个条件才出现，例如晚上 8 点以后。所有到店玩家机会一样，不靠抽奖' },
  ];
  const M = { from: '', cur: 'intro', model: 'scan', rar: 'common', angle: 0, pass: 1 };
  const STATES = ['intro', 'no-lidar', 'ready', 'capturing', 'low-light', 'flip', 'processing', 'process-error', 'import', 'heavy', 'blocked', 'details', 'rejected', 'preview', 'submitted'];
  const close = `<button class="sc-rb" aria-label="关闭"${at({ back: '' })}>${I('xmark', 18)}</button>`;
  const head = (t, step) => `<div class="scf-hd">${close}<div class="t"><b>${t}</b>${step ? `<span>${step}</span>` : ''}</div><span></span></div>`;

  function intro(noLidar) {
    return `<div class="scf">${head('招牌收藏品')}<div class="scf-intro">
      <div class="card"><div class="im"><span class="sc-glow">${sticker('kettle', 150, { cls: 'sc-sway' })}</span></div><div class="tx">
        <h2>把招牌做成收藏品</h2><p class="p">把店里最有故事的一件东西扫成 3D。玩家到店，用 AR 在店里找到它、收下它，收进自己的城市收藏。</p></div></div>
      <ul class="scf-pts">
        <li><span class="ic">${I('pin', 16)}</span><span>只在你店里能收下，玩家得真的走进来</span></li>
        <li><span class="ic">${I('lock', 16)}</span><span>不能买卖、不能转让，也不靠抽奖</span></li>
        <li><span class="ic">${I('check', 16)}</span><span>审核通过后上线，商家首页能看到每周被找到几次</span></li>
      </ul>
      ${noLidar ? `<div class="sc-banner warn">${I('warn', 18)}<div><b>这台 iPhone 不能直接扫物体</b><span>物体扫描需要带激光雷达（LiDAR）的 Pro 机型。可以先用 Polycam、KIRI Engine 扫好，再导入</span></div></div>` : ''}
      <p class="scf-help">想先了解规则？<button${at({ sheet: 'scm-rules' })}>收藏品怎么运作</button></p>
    </div>
    <div class="sc-dock">${noLidar ? `<button class="btn primary"${at({ sc: 'import' })}>导入已有模型</button>` : `<button class="btn primary"${at({ state: 'ready' })}>开始扫描</button><button class="btn line"${at({ sc: 'import' })}>导入已有模型</button>`}</div></div>`;
  }
  function ready() {
    return `<div class="sc-cam shop dim"><div class="sc-top">${close}<span></span><span></span></div>
      <div class="sc-card"><div class="k">第 1 步，共 4 步</div><h3>准备好</h3>
        <ul><li>把它放在桌上，四周留出一圈空地</li><li>光线要均匀，别对着窗户逆光</li><li>镜头里别拍到客人的脸</li><li>绕着它慢慢走一圈，大概 2 分钟</li></ul>
        <button class="btn primary"${at({ state: 'capturing' })}>下一步</button></div></div>`;
  }
  function capturing(low) {
    const ticks = Array.from({ length: 60 }, (_, i) => { const a = (i / 60) * Math.PI * 2; const on = i < (low ? 14 : (M.pass === 2 ? 60 : 38)); const r1 = 112, r2 = on ? 124 : 120; return `<line x1="${125 + Math.sin(a) * r1}" y1="${125 - Math.cos(a) * r1}" x2="${125 + Math.sin(a) * r2}" y2="${125 - Math.cos(a) * r2}" stroke="${on ? '#fff' : 'rgba(255,255,255,.35)'}" stroke-width="3" stroke-linecap="round"/>`; }).join('');
    return `<div class="sc-cam shop">
      <div class="sc-top">${close}<span></span><button class="sc-rb" aria-label="帮助"${at({ sheet: 'scm-rules' })}>${I('info', 18)}</button></div>
      ${low ? '<div class="sc-cap">需要更多光线</div>' : `<div class="sc-cap">${M.pass === 2 ? '第 2 圈 · 翻过来以后' : '第 1 圈'}</div>`}
      <div class="sc-dial"><svg viewBox="0 0 250 250">${ticks}</svg><div class="obj">${sticker('kettle', 118)}</div></div>
      <div class="sc-count">${low ? '先停一下，开灯或者挪到亮一点的地方' : '绕着它慢慢走一圈'}<span>${low ? '已拍 14 张' : `已拍 ${M.pass === 2 ? 96 : 61} 张`}</span></div>
      <button class="sc-shutter rec" aria-label="停止扫描"${at({ state: low ? 'capturing' : 'flip' })}><i></i></button></div>`;
  }
  function flip() {
    return `<div class="sc-cam shop dim"><div class="sc-top">${close}<span></span><span></span></div>
      <div class="sc-dial" style="top:34%"><div class="obj">${sticker('kettle', 130)}</div></div>
      <div class="sc-card"><div class="k">第 2 步完成</div><h3>要不要翻过来再扫一圈？</h3>
        <p>把它侧放或倒过来再走一圈，底部也能扫到，玩家转着看时不会有空洞。底部不重要的话可以跳过。</p>
        <div class="row2"><button class="btn line"${at({ sc: 'skipFlip' })}>跳过</button><button class="btn primary"${at({ sc: 'flip' })}>翻过来再扫</button></div></div></div>`;
  }
  function processing(err) {
    if (err) return `<div class="sc-cam dark"><div class="sc-top">${close}<span></span><span></span></div>
      <div class="sc-card"><div class="k" style="color:#FF3B30">第 3 步</div><h3>没能生成模型</h3>
        <p>照片里的光线太暗，有一半看不清边缘。开灯后重新扫一次，或者导入在别的 App 里扫好的模型。</p>
        <div class="row2"><button class="btn line"${at({ sc: 'import' })}>导入已有模型</button><button class="btn primary"${at({ state: 'ready' })}>重新扫描</button></div></div></div>`;
    return `<div class="sc-cam stage"><div class="sc-top">${close}<span></span><span></span></div>
      <div class="sc-coach"><span class="sc-spin" aria-label="正在生成"></span><span>正在 iPhone 上生成模型</span><span class="sc-prog"><b></b></span><span style="font-weight:400;font-size:14px;color:rgba(255,255,255,.7)">大约 2 分钟。可以离开这一页，好了会通知你</span></div></div>`;
  }
  function modelCard(kind, opts) {
    const m = MODEL[kind] || MODEL.scan; opts = opts || {};
    const banner = kind === 'heavy' ? `<div class="sc-banner warn">${I('warn', 18)}<div><b>模型偏大，部分手机会卡</b><span>16.4 万个面，建议 10 万个面以内</span><span>贴图 3072，建议 2048 以内</span><span>可以继续；跑不动的手机会改成镜头叠图</span></div></div>`
      : kind === 'blocked' ? `<div class="sc-banner err">${I('error', 18)}<div><b>这个模型太大，不能用</b><span>34.0 万个面，最多 30 万</span><span>贴图 4096，要小于 4096</span><span>58.3 MB，最大 50 MB</span><span>在扫描 App 里降低精度后重新导出</span></div></div>` : '';
    return `<div class="scf-pv"><div class="scf-stage" data-scf-stage role="img" aria-label="3D 模型预览，左右拖动可转动"><span class="who">只有你能看到</span><span class="scf-rot">${sticker('kettle', 150)}</span>
      ${opts.pills ? `<div class="pills"><button${at({ sc: 'rotate' })}>${I('sparkle', 14)}转一转</button><button${at({ state: 'preview' })}>${I('camera', 14)}在 AR 里看看</button></div>` : ''}</div>
      <div class="scf-meta"><span class="tx"><b>${esc(m.name)}</b><span>${m.meta}</span></span><span class="scf-chip ${m.chip[1]}">${m.chip[1] === 'green' ? I('check', 12) : ''}${m.chip[0]}</span></div>${banner}</div>`;
  }
  function importStep(kind) {
    const blocked = kind === 'blocked';
    return `<div class="scf">${head('导入模型', '第 3 步，共 4 步')}<div class="sc-pad">
      ${modelCard(kind)}
      <p class="sc-foot">${kind === 'glb' ? 'GLB 已经转成 USDZ，在 iPhone 上看效果最好。' : ''}USDZ 或 GLB，最大 50 MB；超过 10 万个面或 2048 贴图会提醒，超过 30 万个面、4096 贴图或 50 MB 不能用。暂不接受用 AI 从图片生成的模型</p>
    </div><div class="sc-dock">${blocked ? `<button class="btn primary" disabled aria-disabled="true" style="opacity:.4">下一步</button>` : `<button class="btn primary"${at({ sc: 'details' })}>下一步</button>`}<button class="btn line"${at({ sc: 'import' })}>换一个文件</button></div></div>`;
  }
  function details(rejected) {
    const r = RARITY.find((x) => x.k === M.rar);
    const extra = M.rar === 'limited' ? `<button class="sc-row"${at({ toast: '选择日期' })}><span class="tx"><b>出现的日子</b></span><span class="v">12月20日 – 1月5日</span><span class="chev">${I('chev', 14)}</span></button>`
      : M.rar === 'hidden' ? `<button class="sc-row"${at({ asheet: { title: '什么时候出现', items: ['晚上 8 点以后', '下雨天', '每周五', '店里有活动时'].map((t) => ({ t, toast: '已选：' + t })) } })}><span class="tx"><b>什么时候出现</b></span><span class="v">晚上 8 点以后</span><span class="chev">${I('chev', 14)}</span></button>` : '';
    return `<div class="scf">${head(rejected ? '修改后重新提交' : '名字和故事', '第 4 步，共 4 步')}<div class="sc-pad">
      ${rejected ? `<div class="sc-banner err" style="margin:0 0 12px">${I('error', 18)}<div><b>未通过</b><span>故事里写了价格和优惠。收藏品不带促销信息，改成这件东西本身的故事再提交</span></div></div>` : ''}
      ${modelCard(M.model, { pills: true })}
      <div class="sc-lbl"><span>玩家看到的</span></div>
      <div class="sc-grp">
        <label class="sc-row"><span class="tx"><b>名字</b></span><input value="河畔铜壶" maxlength="12" aria-label="名字"></label>
        <label class="sc-row" style="align-items:flex-start;flex-direction:column;gap:6px"><b style="font-size:16px;font-weight:500">一句故事</b><textarea rows="2" maxlength="40" aria-label="一句故事">${rejected ? '每天第一壶用它冲，周三全场饮品 8 折！' : '老板从苏州河边的旧货摊淘来的手冲壶，每天第一壶都用它。'}</textarea></label>
      </div>
      <p class="sc-foot">最多 40 个字。写这件东西本身的来历，不写价格和优惠</p>
      <div class="sc-lbl"><span>怎么出现</span></div>
      <div class="sc-grp">
        <button class="sc-row"${at({ sheet: 'scm-rarity' })}><span class="tx"><b>稀有度</b></span><span class="v">${r.t}</span><span class="chev">${I('chev', 14)}</span></button>
        ${extra}
        <div class="sc-row"><span class="tx"><b>在哪能找到</b><span class="s">${esc(SHOP.name)} · ${esc(SHOP.addr)}</span></span><span class="v">只在本店</span></div>
      </div>
      <p class="sc-foot">玩家要在店里、营业时间内才能收下。第一版只支持本店</p>
    </div><div class="sc-dock"><button class="btn primary"${at({ state: 'preview' })}>预览</button></div></div>`;
  }
  function preview() {
    return `<div class="sc-cam shop">
      <div class="sc-top"><button class="sc-rb" aria-label="返回修改"${at({ state: 'details' })}>${I('xmark', 18)}</button><div class="sc-seg" role="tablist"><button class="on" role="tab" aria-selected="true">AR</button><button role="tab" aria-selected="false"${at({ toast: '物体模式' })}>物体</button></div><span></span></div>
      <div class="sc-cap">这是玩家在店里看到的样子</div>
      <div class="sc-placed" style="top:52%"><div class="sc-tag">${sticker('kettle', 26)}河畔铜壶 · ${RARITY.find((x) => x.k === M.rar).t}</div><span class="sc-sway">${sticker('kettle', 170)}</span><span class="sh"></span></div>
      <div class="sc-bot"><p class="fine">提交即表示这件东西是你店里的，你有权使用它的样子</p><div style="display:flex;gap:10px"><button class="btn line" style="flex:1"${at({ state: 'details' })}>返回修改</button><button class="btn primary" style="flex:1.4"${at({ sc: 'submit' })}>提交审核</button></div></div></div>`;
  }
  function submitted() {
    return `<div class="scf" style="padding-top:0;height:100%"><div class="scf-done">
      <span class="sc-glow sc-pop">${sticker('kettle', 150)}</span>
      <h2>河畔铜壶</h2><span class="scf-chip orange">待审核</span>
      <p>通常 1 个工作日内有结果，会发到商家首页的「我的消息」。通过后，到店的玩家就能找到它。</p></div>
      <div class="sc-dock"><button class="btn primary"${at({ push: 'sc-merchant-home', pstate: 'review' })}>回到商家首页</button></div></div>`;
  }

  P.page({
    id: 'sc-make', title: '招牌收藏品', area: '收藏品 · 商家', route: null,
    states: STATES, nav: false, large: false, dockHide: true,
    render: ({ state }) => {
      M.cur = state;
      if (M.from !== state) {
        if (state === 'import' || state === 'details' || state === 'preview' || state === 'submitted') M.model = M.model === 'scan' && state === 'import' ? 'glb' : M.model;
        if (state === 'heavy' || state === 'blocked') M.model = state;
        if (state === 'capturing' && M.from !== 'flip') M.pass = 1;
        M.from = state;
      }
      switch (state) {
        case 'no-lidar': return intro(true);
        case 'ready': return ready();
        case 'capturing': return capturing(false);
        case 'low-light': return capturing(true);
        case 'flip': return flip();
        case 'processing': return processing(false);
        case 'process-error': return processing(true);
        case 'import': return importStep(M.model === 'scan' ? 'glb' : M.model);
        case 'heavy': return importStep('heavy');
        case 'blocked': return importStep('blocked');
        case 'details': return details(false);
        case 'rejected': return details(true);
        case 'preview': return preview();
        case 'submitted': return submitted();
        default: return intro(false);
      }
    },
    bind: (root, { state }) => {
      if (state === 'capturing') root._t = setTimeout(() => { if (root.isConnected) { P.haptic && P.haptic('selection'); P.nav.setState(M.pass === 2 ? 'processing' : 'flip'); } }, SC.reduce() ? 600 : 2600);
      if (state === 'processing') root._t = setTimeout(() => { if (root.isConnected) { P.haptic && P.haptic('success'); M.model = 'scan'; P.nav.setState('details'); } }, SC.reduce() ? 500 : 2400);
      if (state === 'submitted') P.haptic && P.haptic('success');
      const stage = root.querySelector('[data-scf-stage]');
      if (stage) {
        const rot = stage.querySelector('.scf-rot');
        const set = () => rot.style.setProperty('--a', M.angle + 'deg');
        set();
        let x0 = null, a0 = 0;
        stage.addEventListener('pointerdown', (e) => { if (e.target.closest('button')) return; x0 = e.clientX; a0 = M.angle; rot.style.transition = 'none'; stage.setPointerCapture(e.pointerId); });
        stage.addEventListener('pointermove', (e) => { if (x0 == null) return; M.angle = Math.max(-70, Math.min(70, a0 + (e.clientX - x0) * 0.6)); set(); });
        const end = () => { x0 = null; rot.style.transition = ''; };
        stage.addEventListener('pointerup', end); stage.addEventListener('pointercancel', end);
        P._scRotate = () => { M.angle = M.angle >= 50 ? -50 : M.angle + 50; set(); };
      }
    },
  });

  // C · rarity picker (3 options)
  P.sheets['scm-rarity'] = () => `<h4>稀有度</h4><div class="sc-sh" style="padding:0 18px 8px"><div class="sc-grp" style="background:#2C2C2E">${RARITY.map((r) => `<button class="scf-opt${M.rar === r.k ? ' on' : ''}" role="radio" aria-checked="${M.rar === r.k}"${at({ sc: 'rarity', v: r.k })}><span class="tx"><b>${r.t}</b><span>${r.s}</span></span><span class="ck">${M.rar === r.k ? I('check', 14) : ''}</span></button>`).join('')}</div>
    <p class="sc-foot">不卖、不抽：没有付费抽取，也没有花钱提高机会</p></div>`;
  // C · short steps for importing from a scanning app's share sheet
  P.sheets['scm-fromapp'] = () => `<h4>从扫描 App 导入</h4><div class="sc-sh" style="padding:0 18px 8px">
    <div class="sc-grp" style="background:#2C2C2E">${[['1', '在 Scaniverse、Polycam 或 KIRI Engine 里打开扫好的模型'], ['2', '点「分享」或「导出」，格式选 USDZ 或 GLB'], ['3', '在分享面板里选「城瘾」，回到这里就能继续']].map(([n, t]) => `<div class="sc-row"><span class="ic" style="font-weight:700">${n}</span><span class="tx"><b style="font-size:15px">${t}</b></span></div>`).join('')}</div>
    <button class="btn primary" style="margin-top:14px" data-close>知道了</button></div>`;
  // D · the rules, content-heavy
  P.sheets['scm-rules'] = () => ({ tall: true, title: '收藏品怎么运作', sub: '给商家看的规则，玩家看到的只有收藏品本身',
    html: `<div class="sc-sh" style="padding:0 18px 8px">
      <div class="sc-lbl" style="margin-top:6px"><span>玩家怎么拿到</span></div>
      <div class="sc-grp" style="background:#2C2C2E">
        <div class="sc-row"><span class="ic">${I('pin', 18)}</span><span class="tx"><b>到店，在 AR 里找到它</b><span class="s">营业时间内、人在店里才能收下，每人每件一次</span></span></div>
        <div class="sc-row"><span class="ic">${I('lock', 18)}</span><span class="tx"><b>不能买卖，不能转让</b><span class="s">不是数字藏品，没有区块链，也没有二手市场</span></span></div>
        <div class="sc-row"><span class="ic">${I('gift', 18)}</span><span class="tx"><b>没有付费抽取</b><span class="s">隐藏款靠条件出现，不靠抽奖，也不能花钱提高机会</span></span></div>
      </div>
      <div class="sc-lbl"><span>模型要求</span></div>
      <div class="sc-grp" style="background:#2C2C2E">
        <div class="sc-row"><span class="ic">${I('camera', 18)}</span><span class="tx"><b>用 iPhone 直接扫</b><span class="s">需要带激光雷达（LiDAR）的 Pro 机型，在 iPhone 上生成，大约 2 分钟</span></span></div>
        <div class="sc-row"><span class="ic">${I('down', 18)}</span><span class="tx"><b>或导入 USDZ / GLB</b><span class="s">GLB 会自动转成 USDZ。Scaniverse、Polycam、KIRI Engine 扫好后都能导出</span></span></div>
        <div class="sc-row"><span class="ic">${I('warn', 18)}</span><span class="tx"><b>超过 10 万个面或 2048 贴图会提醒</b><span class="s">可以继续，跑不动的手机会改成镜头叠图</span></span></div>
        <div class="sc-row"><span class="ic">${I('error', 18)}</span><span class="tx"><b>超过 30 万个面、4096 贴图或 50 MB 不能用</b><span class="s">在扫描 App 里降低精度后重新导出</span></span></div>
      </div>
      <div class="sc-lbl"><span>暂不接受</span></div>
      <div class="sc-banner err" style="margin-top:0">${I('error', 18)}<div><b>用 AI 从图片生成的 3D 模型</b><span>第一版只收实物扫描的模型</span></div></div>
      <div class="sc-lbl"><span>审核</span></div>
      <p class="sc-foot" style="margin-top:0;font-size:14px;color:#C7C7CC">通常 1 个工作日。名字和故事里不写价格、优惠和联系方式；扫的必须是你店里的东西，别人的作品、带商标或人像的东西要先取得授权。</p>
    </div>
    <div class="dock-legal"><p class="legal-pin">提交即表示你有权使用这件东西的样子</p><button class="btn primary" data-close>知道了</button></div>` });

  Object.assign(SC.on, {
    import: (b, inSheet) => { const go = () => P.openActionSheet({ title: '导入已有模型', items: [{ t: '从「文件」导入', state: 'import' }, { t: '从扫描 App 导入', sheet: 'scm-fromapp' }, { t: '收藏品怎么运作', sheet: 'scm-rules' }] }); if (inSheet) { P.closeOverlays(); setTimeout(go, 280); } else go(); },
    details: () => P.nav.setState('details'),
    skipFlip: () => P.nav.setState('processing'),
    flip: () => { M.pass = 2; M.from = 'flip'; P.nav.setState('capturing'); },
    rotate: () => P._scRotate && P._scRotate(),
    rarity: (b) => { M.rar = b.dataset.v; P.haptic && P.haptic('selection'); P.closeOverlays(); setTimeout(() => { M.from = ''; P.nav.setState(M.cur === 'rejected' ? 'rejected' : 'details'); }, 280); },
    submit: () => { P.haptic && P.haptic('success'); P.nav.setState('submitted'); },
  });
})(window.Proto);
