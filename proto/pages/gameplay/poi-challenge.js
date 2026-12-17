/* gameplay · /pages/play/poi-challenge/index — official place challenge: photo proof → quiz (server-judged) → medal.
   One screen at a time, like the mini-program; the too-far pill and every error copy are kept. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const POI = { name: '步高里牌楼', addr: '建国西路 170 弄', badge: '步高里 · 1930' };
  const back = `<button class="btn" style="background:none;color:var(--ink2);height:44px;width:100%" data-back>返回地图</button>`;
  P.page({
    id: 'poi-challenge', title: '地点挑战', area: '玩法', route: '/pages/play/poi-challenge/index',
    // signed-out: owner review pending (state-gap lane, play) — the medal lands on the player's badge wall, so a guest is asked to log in first
    states: ['photo', 'quiz', 'done', 'repeat', 'too-far', 'too-far-block', 'loading', 'error', 'missing-param', 'offline', 'offline-poi', 'node-offline', 'no-location', 'unconfigured', 'pending', 'wrong', 'photo-missing', 'photo-addr', 'photo-account', 'photo-check', 'signed-out'],
    refs: { 'missing-param': 'F200-poi-challenge-missing' },
    nav: { title: '' },
    render: ({ state }) => {
      if (state === 'loading') return `<div style="padding-top:110px">${ui.skeleton('detail')}</div>`;
      if (state === 'missing-param') return `<div style="padding-top:200px;text-align:center"><b style="font-size:17px">挑战暂时打不开</b><p class="gameplay-sub">没有找到这个地点</p>${back}</div>`;
      if (state === 'error') return `<div style="padding-top:160px">${ui.error({ title: '挑战暂时打不开', detail: '这个地点的挑战暂未开放', on: { busy: '', 'busy-then': { state: 'photo' } } })}${back}</div>`;
      if (state === 'signed-out') return `<div style="padding-top:120px">${ui.signedOut({ title: '登录后开始挑战', detail: '完成挑战的勋章会放进你的徽章墙' })}${back}</div>`;
      if (state === 'offline') return `<div style="padding-top:160px">${ui.error({ title: '挑战暂时打不开', detail: '网络异常，请重试', on: { busy: '', 'busy-then': { state: 'photo' } } })}${back}</div>`;
      const block = { 'too-far-block': '离据点太远，请到店后再完成', 'offline-poi': '据点未开放或已下线', 'node-offline': '节点未上线', 'no-location': '缺少定位', pending: '结果还没确认，请稍后重试', 'photo-missing': '请上传拍照打卡照片', 'photo-addr': '照片地址不合法，请重新上传', 'photo-account': '照片未上传成功或不属于当前账号，请重新拍摄上传', 'photo-check': '照片校验暂不可用，请稍后重试' }[state];
      if (block) return `<div style="padding-top:160px">${ui.error({ title: '挑战暂时打不开', detail: block, on: { busy: '', 'busy-then': { state: 'photo' } } })}${back}</div>`;
      if (state === 'unconfigured') return `<div style="padding-top:160px">${ui.empty({ icon: 'warn', title: '这个地点还没有配置挑战', action: { label: '返回地图', on: { back: '' } } })}</div>`;
      if (state === 'done' || state === 'repeat') {
        const rep = state === 'repeat';
        return `<div class="pad" style="text-align:center;padding-top:20px"><div class="gameplay-rise" style="width:200px;height:200px;margin:20px auto;border-radius:50%;background:radial-gradient(circle at 35% 30%,#FFE38A,#DB8C1A);display:grid;place-items:center;box-shadow:0 20px 60px rgba(219,140,26,.4)">${I('medal', 90)}</div><div class="gameplay-k">${esc(POI.badge)}</div><div class="gameplay-h1">${rep ? '这枚勋章已经收藏过' : '地点挑战完成'}</div><p class="gameplay-sub">${rep ? '再完成一次不会重复发放' : '勋章已放进徽章墙'}</p><div style="height:40px"></div><button class="btn primary" data-push="city-stamp">写一张城市签</button><button class="btn secondary" style="margin-top:10px" data-push="badges">查看徽章墙</button></div>`;
      }
      const tooFar = state === 'too-far' ? `<div style="position:sticky;bottom:30px;display:flex;justify-content:center;z-index:5"><span class="gameplay-pill" style="height:44px;padding:0 18px;background:var(--elev);font-size:15px">还差 230 米 <button class="link" style="background:none;border:0;color:var(--link);font-weight:700;cursor:pointer;margin-left:8px" data-gp="tn-open" data-tn="poi">开始导航</button></span></div>` : '';
      if (state === 'quiz' || state === 'wrong') return `<div class="pad" data-kit-next="done">${state === 'wrong' ? '<div class="banner err" style="margin:0 0 12px">答案不正确</div>' : ''}${GP.kits.qa.render({ lead: '官方地点挑战', title: '抬头看看步高里牌楼正上方，这座里弄建成于哪一年？', options: [{ t: '1925', ok: false, fb: '早了几年。' }, { t: '1930', ok: true, fb: '1930 年的红瓦牌楼至今稳稳立在梧桐树影里。' }, { t: '1937', ok: false, fb: '晚了几年。' }, { t: '1943', ok: false, fb: '这是永嘉路改名那年。' }], hints: ['牌楼正中上方刻着四位数字。'] })}</div>`;
      return `<div class="pad" data-kit-next="quiz"><div class="gameplay-k">${esc(POI.addr)}</div>${GP.kits.photo.render({ title: POI.name, note: '拍下你到达这里的样子', req: '画面包含牌楼或「步高里」三个字' })}</div>${tooFar}`;
    },
  });
})(window.Proto);
