/* gameplay · /subpackageMember/free-explore/index — 自由探索权益 (bundle pass ledger): units, reservations, store
   swap, reviews, refunds. Stacked plain layout of the mini-program, drawn with inset-grouped native rows. */
(function (P) {
  'use strict';
  const GP = P.gp; const ui = P.ui; const esc = P.esc; const I = P.icon;
  const STORES = ['一只猫咖啡', '慎成里面包房', '嘉澜庭花店'];
  let pick = { store: 0, date: '12月14日 周六', time: '14:00' };
  const units = [['第一章 · 红砖街角', '可用', '一杯手冲 · 店猫陪坐'], ['第二章 · 嘉澜庭', '已预约', '一束小花 · 第 48 页'], ['第三章 · 步高里', '已使用', '一张老照片明信片']];

  P.page({
    id: 'free-explore', title: '自由探索权益', area: '玩法', route: '/subpackageMember/free-explore/index',
    states: ['normal', 'loading', 'catalog', 'reserve', 'pending', 'empty', 'error', 'signed-out', 'missing-param'],
    
    nav: { title: '' },
    sheets: {
      date: () => `<h4>选择日期和时间</h4><div class="pad"><div class="chips" style="padding:0" data-gp-pick="date">${['12月13日 周五', '12月14日 周六', '12月15日 周日', '12月16日 周一'].map((d) => `<button class="${d === pick.date ? 'sel' : ''}" data-v="${d}">${d}</button>`).join('')}</div><div class="chips" style="padding:0;margin-top:10px" data-gp-pick="time">${['10:00', '12:00', '14:00', '16:00', '18:00'].map((t) => `<button class="${t === pick.time ? 'sel' : ''}" data-v="${t}">${t}</button>`).join('')}</div><button class="btn primary" style="margin-top:16px" data-gp="pick-done">完成</button><div style="height:20px"></div></div>`,
      swap: () => `<h4>更换商家</h4><div class="pad">${['老洋房茶室', '永嘉路照相馆'].map((n) => `<div class="gameplay-kv"><b>${n}</b><button class="btn secondary small" data-dialog='${esc(JSON.stringify({ title: '更换商家？', msg: `改选${n}，有效期不变。`, ok: '确定更换', then: { toast: '已更换商家' } }))}'>改选 ${n}</button></div>`).join('')}<div style="height:24px"></div></div>`,
      review: () => `<h4>商家评价</h4><div class="pad"><div class="gameplay-card" style="margin-bottom:10px"><b>5星 · 猫真的会来陪坐</b><div class="gameplay-sub">商家回复：谢谢，领导今天心情好。</div></div><div class="between"><span>评分</span><span><input type="range" min="1" max="5" value="5" aria-label="评分" style="vertical-align:middle"></span></div><textarea class="gameplay-input" style="margin:10px 0" placeholder="填写本次体验（2～1000字）"></textarea><button class="btn primary" data-busy data-busy-then='{"toast":"评价已提交，审核通过后公开"}'>提交评价</button><button class="btn" style="background:none;color:var(--ink2);height:44px;width:100%" data-toast="没有更多评价了">加载更多评价</button><div style="height:12px"></div></div>`,
      refund: () => `<h4>查看可退金额</h4><div class="pad" style="text-align:center"><div style="font:700 40px var(--cond)">¥ 26.00</div><p class="gameplay-sub">未使用的 1 项权益可原路退回 · 尚未提交退款</p><button class="btn primary" data-push="refund">申请退款</button><div style="height:20px"></div></div>`,
    },
    render: ({ state }) => {
      if (state === 'loading') return ui.skeleton('list');
      if (state === 'missing-param') return `<div class="lt">自由探索权益</div>${ui.empty({ icon: 'warn', title: '链接已失效', action: { label: '返回', on: { back: '' } } })}`;
      if (state === 'signed-out') return `<div class="lt">自由探索权益</div>${ui.signedOut({ detail: '请登录后查看' })}`;
      if (state === 'error') return `<div class="lt">自由探索权益</div><div class="banner err" style="margin:0 16px">${I('warn', 16)}权益加载失败，请重试</div><div class="pad" style="margin-top:12px"><button class="btn secondary" data-busy data-busy-then='{"state":"normal"}'>刷新</button></div>`;
      if (state === 'empty') return `<div class="lt">自由探索权益</div>${ui.empty({ icon: 'ticket', title: '这笔订单没有套票权益', detail: '订单号 CY20261211001', action: { label: '查看订单', on: { push: 'order-detail' } } })}`;
      if (state === 'catalog') return `<div class="lt">自由探索权益</div><div class="pad"><div class="gameplay-h2">一猫三主 · 自由探索</div>${['红砖街角', '嘉澜庭', '步高里'].map((c, i) => `<div class="group-title" style="margin-left:0">${c} · 每人1次</div><div class="group" style="margin:0">${STORES.map((s, k) => ui.cell({ title: s, value: (i + k) % 3 ? '可用' : '暂不可用', chev: false })).join('')}</div>`).join('')}<div class="cta" style="padding-inline:0"><button class="btn primary" data-push="topic-pricing" data-params='{"id":"t1"}'>购买权益包</button></div></div>`;
      const reserve = state === 'reserve' ? `<div class="gameplay-card gameplay-rise" style="margin:0 16px 14px"><div class="gameplay-h2">预约 第一章 · 红砖街角</div><div class="row" style="flex-wrap:wrap;gap:8px;margin:10px 0">${STORES.map((s, i) => `<button class="btn ${i === pick.store ? 'primary' : 'secondary'} small" data-gp="pick-store" data-i="${i}">${s}</button>`).join('')}</div>${ui.group([{ title: '日期：' + pick.date, on: { sheet: 'date' } }, { title: '时间：' + pick.time, on: { sheet: 'date' } }]).replace('class="group"', 'class="group" style="margin:0;background:rgba(255,255,255,.05)"')}<div class="row" style="margin-top:12px"><button class="btn secondary" data-state="normal">取消</button><button class="btn primary" data-busy data-busy-then='{"state":"normal","toast":"预约状态：待使用"}'>确认预约</button></div></div>` : '';
      const pending = state === 'pending' ? `<div class="gameplay-card" style="margin:0 16px 14px;border:1px solid rgba(213,131,0,.5)"><b>取消结果确认中</b><p class="gameplay-sub">还没查到结果，不代表没提交成功，先别重复操作</p><button class="btn secondary small" data-busy data-busy-then='{"state":"normal","toast":"已取消预约"}'>重新确认</button></div>` : '';
      return `<div class="lt">自由探索权益</div>${reserve}${pending}
        <div class="group-title">订单</div>${ui.group([{ title: '订单号 CY20261211001', sub: '支付：已支付 · 报名：报名成功', on: { push: 'order-detail' } }])}
        <div class="group-title">权益</div><div class="pad gap8">${units.map(([n, s, c], i) => `<div class="gameplay-card"><div class="between"><b>${n}</b>${GP.pill(s, s === '可用' ? 'green' : s === '已使用' ? '' : 'gold')}</div><div class="gameplay-sub" style="margin:4px 0 10px">${c} · 有效期至 2026-12-31</div>${s === '已使用' ? '' : s === '已预约' ? `<div class="row"><button class="btn secondary small" data-state="reserve">改期</button><button class="btn secondary small" data-dialog='${esc(JSON.stringify({ title: '确认取消预约？', msg: '当前可免费取消，不扣本次权益。', ok: '取消预约', danger: true, then: { state: 'pending' } }))}'>取消预约</button></div>` : `<div class="row"><button class="btn primary small" data-state="reserve">预约</button><button class="btn secondary small" data-gp="tn-open" data-tn="story">开始导航</button><button class="btn secondary small" data-sheet="swap">更换商家</button></div>`}</div>`).join('')}</div>
        <div class="group-title">预约记录</div>${ui.group([{ title: '嘉澜庭花店 · 待使用', sub: '12月14日 14:00', on: { asheet: { title: '嘉澜庭花店 · 待使用', items: [{ t: '取消预约', destructive: true, dialog: { title: '确认取消预约？', msg: '当前可免费取消，不扣本次权益。', ok: '取消预约', danger: true, then: { state: 'pending' } } }, { t: '使用每月免费取消', dialog: { title: '使用本月豁免取消预约？', msg: '将使用 2026-12 月的免费取消机会（每月一次）。', ok: '使用', then: { toast: '已豁免取消' } } }, { t: '商家评价', sheet: 'review' }] } } }, { title: '步高里书店 · 已使用', sub: '12月8日 16:00', on: { sheet: 'review' } }])}
        <div class="group-title">售后</div>${ui.group([{ title: '已使用的商家', value: '1 家', on: { sheet: 'review' } }, { title: '查看可退金额', on: { sheet: 'refund' } }])}
        <div class="pad" style="margin-top:16px"><button class="btn secondary" data-busy data-busy-then='{"toast":"已是最新"}'>刷新</button></div><div style="height:30px"></div>`;
    },
  });
  GP.on('pick-store', (el) => { pick.store = +el.dataset.i; P.nav.setState('reserve'); });
  GP.on('pick-done', () => { const s = document.getElementById('sheet'); s.querySelectorAll('[data-gp-pick]').forEach((c) => { const b = c.querySelector('.sel'); if (b) pick[c.dataset.gpPick] = b.dataset.v; }); P.closeOverlays(); P.nav.setState('reserve'); });
})(window.Proto);
