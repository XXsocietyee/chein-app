/* gameplay · /pages/play/merchant/index (store page of a play node: arrive → photo proof → redeem code) and the retired
   /pages/play/circle/index redirect shell. Layout and copy from the mini-program; controls are native iOS. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const SHOPS = [['一只猫咖啡', 'ch-9914611', '白袜团长的第一个饭碗'], ['慎成里面包房', 'ch-9914612', '红砖里弄口的老面包'], ['嘉澜庭花店', 'ch-9914613', '第 48 页的花'], ['步高里书店', 'cover-9913601', ''], ['永嘉路照相馆', 'cover-9914301', '拍一张合照'], ['老洋房茶室', 'cover-9914001', '']];
  const TAG = { normal: '待到店', arrived: '已到店', photo: '照片已记录', done: '已核销', 'receipt-unknown': '已到店', 'supply-exited': '待到店' };
  const consent = (name) => ({ title: '仅授权当前门店', msg: `为现场叫号与核销，同意向「${name}」提供你的姓名、头像、到店/核销状态和报名手机号。不会授权其他门店，可随时撤回。`, ok: '同意并继续', then: { sheet: 'code' } });

  P.page({
    id: 'play-merchant', title: '商家', area: '玩法', route: '/pages/play/merchant/index',
    states: ['normal', 'loading', 'arrived', 'photo', 'done', 'receipt-unknown', 'supply-exited', 'empty', 'signed-out'],
    
    nav: { clear: true, title: '' },
    sheets: {
      game: ({ params }) => `<div class="pad"><div class="gameplay-k">本站任务</div>${GP.kits.qa.render({ title: '店里墙上那张老照片拍的是哪一年？', options: [{ t: '1930 年', ok: true, fb: '对，步高里牌楼落成那年。' }, { t: '1943 年', ok: false, fb: '这是永嘉路改名那年。' }, { t: '1966 年', ok: false, fb: '再想想，答案就在店里。' }], hints: ['照片右下角有一行小字。'] })}<div style="height:24px"></div></div>`,
      task: () => `<h4>到店任务</h4><div class="pad" style="text-align:center"><p style="font-size:16px">拍一张能证明已到店的照片</p><p class="gameplay-sub">照片只给门店核对，不公开。</p><button class="btn primary" data-busy data-busy-then='{"state":"photo"}'>去拍照</button><button class="btn" style="background:none;color:var(--ink2);height:44px;width:100%" data-close>稍后再拍</button><div style="height:12px"></div></div>`,
      more: ({ state }) => `<h4>更多</h4>${ui.group(state === 'normal' ? [{ icon: 'qr', title: '扫描门店码', on: { busy: '', 'busy-then': { state: 'arrived' } } }] : [{ icon: 'camera', title: '拍摄到店凭证', on: { sheet: 'task' } }, { icon: 'gp-dice', title: '本站任务', on: { sheet: 'game' } }])}<div class="pad" style="margin-top:12px"><button class="btn secondary" data-close>取消</button></div><div style="height:24px"></div>`,
      code: ({ params }) => `<h4>核销码</h4><div class="pad" style="text-align:center"><div class="gameplay-qr">${I('qr', 160)}</div><b>${esc(SHOPS[+params.id || 0][0])} · 到店有礼</b><p class="gameplay-sub">出示给店员扫码 · 5 分钟内有效</p><button class="btn primary" data-busy data-busy-then='{"state":"done"}'>（演示）店员已扫码</button><button class="btn" style="background:none;color:var(--ink2);height:44px;width:100%" data-dialog='${esc(JSON.stringify({ title: '撤回授权？', msg: '已撤回当前门店授权，门店名单将不再显示你', ok: '撤回', danger: true, then: { toast: '已撤回当前门店授权' } }))}'>撤回授权</button><div style="height:16px"></div></div>`,
      rate: () => `<h4>评价这家店</h4><div class="pad"><div class="row" style="justify-content:center;gap:6px;font-size:30px" data-gp-stars>${[1, 2, 3, 4, 5].map((n) => `<button style="background:none;border:0;color:#FFD60A;cursor:pointer;font-size:30px" data-gp="star" data-n="${n}" aria-label="${n} 星">☆</button>`).join('')}</div><textarea class="gameplay-input" style="margin:12px 0" placeholder="填写本次体验（2～1000字）"></textarea><button class="btn primary" data-busy data-busy-then='{"toast":"评价已提交，审核通过后公开"}'>提交评价</button><div style="height:20px"></div></div>`,
    },
    render: ({ state, params }) => {
      const sh = SHOPS[+params.id || 0];
      if (state === 'loading') return ui.skeleton('detail');
      if (state === 'empty') return `<div style="padding-top:160px">${ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', on: { back: '' } } })}</div>`;
      if (state === 'signed-out') return `<div style="padding-top:120px">${ui.signedOut({ detail: '登录后才能到店打卡和出示核销码' })}</div>`;
      const step = { normal: 0, 'supply-exited': 0, arrived: 1, 'receipt-unknown': 1, photo: 2, done: 3 }[state];
      const steps = [['我已到店', '到门口后点下方按钮，用一次定位确认'], ['拍摄现场凭证', '拍一张能证明已到店的照片'], ['商家核销', '向店员出示核销码']];
      const main = state === 'receipt-unknown' ? `<button class="btn primary" style="background:#3a2a00;color:#FFB340" data-busy data-busy-then='{"state":"arrived"}'>结果待确认 · 点这里确认</button>`
        : state === 'supply-exited' ? `<button class="btn" style="flex:1;height:50px;background:#1A1C22;color:#5C636E;border-radius:16px" disabled>门店调整中</button>`
          : state === 'normal' ? `<button class="btn primary" style="border-radius:16px" data-dialog='${esc(JSON.stringify({ title: '用一次位置确认你到店了', ok: '确认位置', then: { state: 'arrived' } }))}'>我已到店</button>`
            : state === 'done' ? `<button class="btn secondary" style="border-radius:16px;flex:0 0 108px" data-sheet="rate">${I('star', 16)}评价</button><button class="btn" style="flex:1;height:52px;background:#1A1C22;color:#8A93A0;border-radius:16px" disabled>已核销</button>`
              : state === 'arrived' ? `<button class="btn primary" style="border-radius:16px" data-sheet="task">去拍照</button>` : `<button class="btn primary" style="border-radius:16px" data-dialog='${esc(JSON.stringify(consent(sh[0])))}'>出示核销码</button>`;
      const fb = { arrived: '已记录到店', photo: '到店照片已记录，可以向店员出示核销码', 'receipt-unknown': '原到店命令结果待确认，请稍后查询', 'supply-exited': '门店调整中，暂不能出示核销码', done: '商家已核销' }[state];
      return `<div style="background:#0D0E12;min-height:100%;margin-top:-106px"><div style="height:352px;background:url(assets/gameplay/${sh[1]}.jpg) center/cover;position:relative"><div style="position:absolute;inset:0;background:linear-gradient(rgba(0,0,0,.35),transparent 30%,#0D0E12)"></div></div>
        <div class="pad" style="margin-top:-30px;position:relative"><span class="gameplay-pill ${state === 'done' ? 'green' : ''}" style="height:24px">${TAG[state]}</span><div style="font:700 27px var(--sysd);margin:8px 0 12px">${esc(sh[0])}</div>
        <div class="row" style="gap:28px;margin-bottom:18px"><div><div class="gameplay-k">营业</div><b>10:00–21:00</b></div><div><div class="gameplay-k">现场</div><b>${+params.id === 1 ? '排队中，建议先去别家' : '可前往'}</b></div></div>
        ${fb ? `<div class="banner" role="status" style="margin:0 0 14px;${state === 'receipt-unknown' || state === 'supply-exited' ? 'background:rgba(213,131,0,.16);color:#EDA52B' : 'background:rgba(48,209,88,.12);color:#5BE584'}">${I(state === 'done' || state === 'photo' || state === 'arrived' ? 'check' : 'warn', 16)}${fb}</div>` : ''}
        <div class="gameplay-k" style="margin:6px 0 8px">现场记录</div>${steps.map(([t, s], i) => `<div class="gameplay-card" style="display:flex;gap:12px;align-items:center;margin-bottom:8px;padding:12px;border:1px solid ${i < step ? 'rgba(255,255,255,.3)' : 'transparent'}"${i === step && state !== 'supply-exited' ? GP.a(i === 1 ? { sheet: 'task' } : i === 2 ? { dialog: consent(sh[0]) } : { dialog: { title: '用一次位置确认你到店了', ok: '确认位置', then: { state: 'arrived' } } }) : ''}><span style="width:26px;height:26px;border-radius:50%;display:grid;place-items:center;background:${i < step ? '#30D158' : 'rgba(255,255,255,.1)'};color:${i < step ? '#000' : '#fff'};font:700 13px var(--sys)">${i < step ? '✓' : i + 1}</span><div style="flex:1"><b>${t}</b><div class="gameplay-sub">${s}</div></div>${i === step ? I('chev', 14) : ''}</div>`).join('')}<p class="gameplay-sub">到店、拍照、核销三步都在现场完成；本店权益每人一次。</p>
        <div class="gameplay-k" style="margin:18px 0 8px">现场参考</div><div class="between" style="text-align:center">${GP.stat(+params.id === 1 ? 6 : 2, '已到店待核销')}${GP.stat(18, '每小时接待')}${GP.stat(+params.id === 1 ? 25 : '—', '预计等待（分）')}</div>
        <div class="gameplay-k" style="margin:18px 0 8px">本店权益</div><div class="gameplay-card" style="border:1px dashed rgba(255,255,255,.2)"><b>到店有礼 · 小鱼干签一张</b><div class="gameplay-sub">凭核销码领取，每人限一次</div></div>
        ${state === 'photo' || state === 'done' ? `<div class="gameplay-k" style="margin:18px 0 8px">当前门店授权</div><p class="gameplay-sub" style="margin:0">仅 ${esc(sh[0])} 可按现场事实查看必要信息 <button class="link" style="background:none;border:0;color:var(--ink2);text-decoration:underline;cursor:pointer" data-dialog='${esc(JSON.stringify({ title: '撤回授权？', msg: '已撤回当前门店授权，门店名单将不再显示你', ok: '撤回授权', danger: true, then: { toast: '已撤回当前门店授权' } }))}'>撤回授权</button></p>` : ''}
        <div class="gameplay-k" style="margin:18px 0 8px">商家信息</div><div class="gameplay-card row"><span>${I('pin', 18)}</span><div style="flex:1"><div>上海市徐汇区永嘉路 291 弄</div><div class="gameplay-sub">今日 10:00–21:00</div></div><button class="btn secondary small" data-toast="已在地图打开步行导航">导航</button></div>
        <div style="height:20px"></div></div>
        <div class="cta" style="background:linear-gradient(transparent,#0D0E12 35%)"><button class="btn secondary" style="flex:0 0 76px;border-radius:16px" data-toast="上海市徐汇区永嘉路 291 弄 · 已复制">${I('pin', 16)}</button>${state !== 'done' && state !== 'supply-exited' ? `<button class="btn secondary" style="flex:0 0 76px;border-radius:16px" data-sheet="more">更多</button>` : ''}${main}</div></div>`;
    },
  });
  GP.on('star', (el) => { const n = +el.dataset.n; el.parentNode.querySelectorAll('button').forEach((b, i) => { b.textContent = i < n ? '★' : '☆'; }); });

  P.page({
    id: 'play-circle', title: '自由探索', area: '玩法', route: '/pages/play/circle/index',
    states: ['missing-param', 'loading', 'normal'],
    
    nav: { title: '自由探索' },
    render: ({ state }) => {
      if (state === 'missing-param') return `<div style="padding-top:120px">${ui.empty({ icon: 'warn', title: '探索链接不完整', action: { label: '返回首页', on: { tab: 'home' } } })}</div>`;
      if (state === 'loading') return `<div class="state-box"><span class="btn busy secondary small" style="width:44px"></span><b>正在准备自由探索</b></div>`;
      return `<div class="pad"><div class="banner">${I('info', 16)}旧版商圈探索已合并到「自由探索」，正在跳转…</div><button class="btn primary" style="margin-top:12px" data-push="play-session" data-pstate="free">打开自由探索</button></div>`;
    },
    bind: (root, { state }) => { if (state === 'normal') setTimeout(() => { if (GP.top() === root) P.nav.push('play-session', {}, 'free'); }, 1200); },
  });
})(window.Proto);
