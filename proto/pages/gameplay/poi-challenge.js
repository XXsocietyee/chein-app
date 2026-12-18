/* gameplay · /pages/play/poi-challenge/index — official place challenge, one screen at a time like the mini-program:
   ① 拍照 (cy-playkit-qa mode=shot) → ② 答题 (mode=pick, server-judged) → ③ 勋章 (cy-medal-screen).
   step === 'error' is the mini-program's cy-error (挑战暂时打不开 + errorText, 重试 only when retryable) + 「返回地图」.
   Server rejections (离据点太远 / 答案不正确 / 照片…) are not error pages: they settle inside the kit as a failed verdict.
   Too far → bottom pill「还差 N 米 · 导航」(.pc-page__gap). Custom navigation: no nav bar, the page is pure black. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const POI = { name: '步高里牌楼', addr: '建国西路 170 弄', badge: '步高里 · 1930' };
  const css = `
.pc-page{position:absolute;inset:0;background:#000;color:#fff;overflow-y:auto}
.pc-state{padding:130px 16px 0}
.pc-err{display:flex;flex-direction:column;align-items:center;justify-content:center;padding:24px 16px;text-align:center}
.pc-err-t{font-size:14px;font-weight:600;color:#fff}
.pc-err-s{margin-top:4px;font-size:11px;line-height:1.5;color:#C7C7C7}
.pc-err-r{margin-top:12px;padding:0 24px;height:44px;line-height:42px;box-sizing:border-box;border:1px solid rgba(255,255,255,.4);border-radius:999px;background:none;color:#fff;font-size:14px;cursor:pointer}
.pc-exit{display:flex;align-items:center;justify-content:center;width:100%;min-height:44px;margin-top:16px;border:0;background:none;color:#C7C7C7;font-size:12px;cursor:pointer}
.pc-gap{position:absolute;left:50%;bottom:50px;z-index:8;transform:translateX(-50%);min-height:44px;padding:0 16px;display:flex;align-items:center;gap:12px;border:0;border-radius:999px;background:#181818;color:#fff;font-size:12px;font-weight:700;white-space:nowrap;cursor:pointer}
.pc-gap span:last-child{color:#fff;opacity:.72}
`;
  if (!document.getElementById('pc-css')) { const st = document.createElement('style'); st.id = 'pc-css'; st.textContent = css; document.head.appendChild(st); }
  const exit = '<button class="pc-exit" data-back aria-label="返回地图">返回地图</button>';
  // step 'error': errorText per the page JS; retryable decides whether 重试 shows
  const ERR = {
    'missing-param': ['没有找到这个地点', false],
    error: ['地点暂时打不开', true],
    offline: ['网络异常，请重试', true],
    unconfigured: ['这个地点还没有配置挑战', false],
    closed: ['这个地点的挑战暂未开放', false],
  };
  // rejections from POST /complete — the kit settles as failed with this feedback (photo step unless noted)
  const REJECT = {
    'too-far-block': '离据点太远，请到店后再完成', 'offline-poi': '据点未开放或已下线', 'node-offline': '节点未上线', 'no-location': '需要定位才能确认你到了这里',
    'photo-missing': '请上传拍照打卡照片', 'photo-addr': '照片地址不合法，请重新上传', 'photo-account': '照片未上传成功或不属于当前账号，请重新拍摄上传', 'photo-check': '照片校验暂不可用，请稍后重试',
    wrong: '答案不正确',
  };
  const photo = () => `<div class="pad" data-kit-next="quiz" style="padding-top:60px"><div class="gameplay-k">${esc(POI.addr)}</div>${GP.kits.photo.render({ title: POI.name, note: '拍下你到达这里的样子', req: '照片只作挑战凭证，不会公开' })}</div>`;
  const quiz = () => `<div class="pad" data-kit-next="done" style="padding-top:60px">${GP.kits.qa.render({ lead: '官方地点挑战', title: '抬头看看步高里牌楼正上方，这座里弄建成于哪一年？', options: [{ t: '1925', ok: false, fb: '答案不正确' }, { t: '1930', ok: true, fb: '1930 年的红瓦牌楼至今稳稳立在梧桐树影里。' }, { t: '1937', ok: false, fb: '答案不正确' }, { t: '1943', ok: false, fb: '答案不正确' }], hints: ['牌楼正中上方刻着四位数字。'] })}</div>`;
  const gap = `<button class="pc-gap" data-gp="tn-open" data-tn="poi" aria-label="还差 230 米，导航到地点"><span>还差 230 米</span><span>导航</span></button>`;
  P.page({
    id: 'poi-challenge', title: '地点挑战', area: '玩法', route: '/pages/play/poi-challenge/index',
    states: ['photo', 'quiz', 'done', 'repeat', 'too-far', 'loading', 'missing-param', 'error', 'offline', 'unconfigured', 'closed', 'wrong', 'pending', 'too-far-block', 'offline-poi', 'node-offline', 'no-location', 'photo-missing', 'photo-addr', 'photo-account', 'photo-check'],
    refs: { 'missing-param': 'F200-poi-challenge-missing' },
    nav: false,
    render: ({ state }) => {
      if (state === 'loading') return `<div class="pc-page"><div style="padding-top:110px">${ui.skeleton('detail')}</div></div>`;
      if (ERR[state]) { const [t, retry] = ERR[state]; return `<div class="pc-page"><div class="pc-state"><div class="pc-err" role="alert"><div class="pc-err-t">挑战暂时打不开</div><div class="pc-err-s">${esc(t)}</div>${retry ? `<button class="pc-err-r" data-busy data-busy-then='{"state":"photo"}'>重试</button>` : ''}</div>${exit}</div></div>`; }
      if (state === 'done' || state === 'repeat') {
        const rep = state === 'repeat';
        return `<div class="pc-page"><div class="pad" style="text-align:center;padding-top:60px"><div class="gameplay-rise" style="width:200px;height:200px;margin:20px auto;border-radius:50%;background:radial-gradient(circle at 35% 30%,#FFE38A,#DB8C1A);display:grid;place-items:center;box-shadow:0 20px 60px rgba(219,140,26,.4)">${I('medal', 90)}</div><div class="gameplay-k">${esc(POI.badge)}</div><div class="gameplay-h1">${rep ? '这枚勋章已经收藏过' : '地点挑战完成'}</div><p class="gameplay-sub">${rep ? '再完成一次不会重复发放' : '勋章已放进徽章墙'}</p><div style="height:40px"></div><button class="btn primary" data-push="city-stamp">写一张城市签</button><button class="btn secondary" style="margin-top:10px" data-push="badges">查看徽章墙</button></div></div>`;
      }
      const onQuiz = state === 'quiz' || state === 'wrong' || state === 'pending';
      return `<div class="pc-page">${onQuiz ? quiz() : photo()}${state === 'too-far' || state === 'too-far-block' ? gap : ''}</div>`;
    },
    bind: (root, { state }) => {
      if (state === 'pending') { P.toast('结果还没确认，请稍后重试'); return; }
      const msg = REJECT[state]; const kit = root.querySelector('.gameplay-kit');
      if (!msg || !kit) return;
      if (state === 'wrong') { const o = kit.querySelector('.gameplay-opt'); if (o) o.classList.add('sel', 'bad'); }
      GP.kitVerdict(kit, false, '还差一点', msg);
    },
  });
})(window.Proto);
