/* ticketing-a: 结算 (/pages/activity/baoming/baoming) rebuilt 1:1 from the mini-program (baoming.wxml/.wxss,
   refs B22/B23/B25/B26): nav title 结算 · 参与人信息* → selected participant · 活动信息 · 费用明细 · (包含内容 ·
   退款规则 · 候补状态) · 优惠码 · fixed bottom bar (consent check, 合计, 付款). One ticket per order, no stepper,
   no coupon picker; payment goes through the system cashier → cy-result-sheet → order detail.
   Also here: 支付结果 (app result page) and 参与人信息 (/pages/address/address?mode=participant). */
(function (P) {
  'use strict';
  const A = P.ticketingA;
  const S = A.store;
  const { ui, esc } = P;
  const I = P.icon;
  const on = A.on;
  const CO = (A.co = { state: 'normal', key: '', wl: 'none', result: 'loading', submitError: '', promoErr: '' });

  /* the activity as the mini-program shows it in refs B22–B26 */
  const ACT = { name: '外滩夜行档案', time: '8月24日 19:30', address: '外滩源' };
  const TICKETS = [
    { id: 'std', name: '标准票', price: 68 },
    { id: 'duo', name: '双人票', price: 128 },
    { id: 'family', name: '亲子票', price: 98, family: true },
    { id: 'free', name: '免费体验票', price: 0 },
  ];
  const tk = () => TICKETS.find((t) => t.id === CO.tid) || TICKETS[0];
  const PROMO_OFF = 8;
  const POINTS = 320; // 100 积分 = ¥1

  const css = `
.bm{display:flex;flex-direction:column;min-height:calc(100% - 106px);background:#000;color:#F8F8F8}
.bm-grow{flex:1 1 auto;min-height:24px}
.bm-tap{cursor:pointer;transition:opacity .15s}.bm-tap:active{opacity:.6}
.bm-signed{display:flex;align-items:center;justify-content:space-between;margin:12px 16px 0;padding:12px 16px;border-radius:12px;background:rgba(34,197,94,.14)}
.bm-signed b{font-size:14px;color:#22C55E;font-weight:600}.bm-signed span{font-size:12px;color:#4C86FF}
.bm-set{display:flex;align-items:center;justify-content:space-between;margin:16px 16px 12px}
.bm-h{font:700 18px/20px var(--sysd);color:#F8F8F8}.bm-h i{font-style:normal;color:#E5484D;margin-left:4px}
.bm-set .ar{width:20px;height:20px;color:#A8A8A8;display:grid;place-items:center}
.bm-addr{margin:0 16px}.bm-addr span{font-size:14px;font-weight:700;color:#C7C7C7;margin-right:16px}
.bm-fielderr{margin:8px 16px 0;font-size:12px;color:#E5484D}
.bm-ie{display:flex;flex-wrap:wrap;align-items:center;gap:12px;min-height:44px;padding:8px 12px;border-radius:12px;background:rgba(76,134,255,.14);margin:8px 16px 0}
.bm-ie.net{background:rgba(213,131,0,.18)}.bm-ie.net .ic{color:#D58300}
.bm-ie .ic{width:24px;height:24px;display:grid;place-items:center;color:#4C86FF;flex:none}
.bm-ie .cp{flex:1 1 auto;min-width:120px}.bm-ie .cp b{display:block;font-size:14px;font-weight:600;line-height:1.3}.bm-ie .cp span{display:block;margin-top:4px;font-size:12px;color:#C7C7C7;line-height:1.6}
.bm-ie .ac{min-width:72px;height:44px;padding:0 12px;display:flex;align-items:center;justify-content:center;border-radius:999px;font-size:12px;font-weight:600;cursor:pointer;background:none;border:0;color:#F8F8F8}
.bm-box{margin:40px 16px 0}.bm-box .bm-h{margin-bottom:16px}
.bm-act{display:flex;gap:16px}
.bm-act .tu{width:80px;height:60px;border-radius:8px;overflow:hidden;flex:none;display:grid;place-items:center;background:linear-gradient(160deg,#2A2A2C,#141416)}
.bm-act .tu svg{width:36px;height:27px}
.bm-act .tx{min-width:0;flex:1}
.bm-act .nm{font-size:16px;font-weight:700;margin-bottom:6px;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden}
.bm-act .tm{font-size:12px;color:#C7C7C7}
.bm-act .dz{font-size:12px;line-height:14px;color:#C7C7C7;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;display:flex;align-items:center;gap:3px;margin-top:2px}
.bm-act .dz svg{color:#A8A8A8;flex:none}
.bm-sec{margin:40px 16px 16px;font:700 18px/20px var(--sysd)}
.bm-ly{margin:0 16px}
.bm-li{display:flex;align-items:center;justify-content:space-between;gap:12px;padding:12px 0;font-size:14px}
.bm-li .l{flex:none;color:#F8F8F8}.bm-li .l small{font-size:12px}
.bm-li .r{display:flex;align-items:center;gap:8px;flex:1;min-width:0;justify-content:flex-end;color:#F8F8F8;font-variant-numeric:tabular-nums}
.bm-li .r .s{color:#C7C7C7}.bm-li .r .off{color:#C7C7C7}.bm-li .r svg{color:#A8A8A8}
.bm-li.total{display:block;padding-top:16px}.bm-li.total .l{font-size:12px;color:#C7C7C7}
.bm-li.total .r{display:block;margin-top:6px;font:800 28px/1.1 var(--sysd)}
.bm-radio{width:14px;height:14px;border:2px solid rgba(255,255,255,.16);border-radius:50%;position:relative;flex:none;cursor:pointer}
.bm-radio.on::after{content:"";position:absolute;left:50%;top:50%;width:9px;height:9px;border-radius:50%;background:#F8F8F8;transform:translate(-50%,-50%)}
.bm-promo{display:flex;align-items:center;gap:8px;flex:1;justify-content:flex-end;min-width:0}
.bm-promo input{flex:1;min-width:0;max-width:150px;height:30px;padding:0 8px;border-radius:8px;background:#141416;border:0;outline:0;color:#F8F8F8;font:14px var(--sys);text-align:right}
.bm-promo input::placeholder{color:#9E9E9E}
.bm-promo button{flex:none;padding:0 12px;height:30px;border-radius:999px;background:#F8F8F8;color:#0A0A0A;font:600 12px var(--sys);border:0;cursor:pointer}
.bm-promo button.busy{opacity:.55}
.bm-perr{padding:0 0 8px;font-size:12px;color:#E5484D;text-align:right}
.bm-applied{display:flex;align-items:center;gap:10px;padding:10px 12px;margin:4px 0 8px;border-radius:12px;background:#141416}
.bm-applied .seal{width:22px;height:22px;border-radius:50%;background:#22C55E;color:#0A0A0A;display:grid;place-items:center;flex:none}
.bm-applied .mn{flex:1;min-width:0}.bm-applied b{display:block;font-size:14px;font-weight:600}.bm-applied span{display:block;margin-top:2px;font-size:12px;color:#22C55E}
.bm-applied button{width:28px;height:28px;border-radius:50%;background:#1C1C1E;border:0;color:#F8F8F8;display:grid;place-items:center;cursor:pointer;flex:none}
.bm-wl{margin:40px 16px 0}.bm-wl .bm-h{margin-bottom:16px}
.bm-wl .st{font-size:14px;font-weight:600}.bm-wl .st.ok{color:#22C55E}
.bm-wl .tx{margin-top:6px;font-size:12px;color:#C7C7C7;line-height:1.5}
.bm-wl .lk{display:inline-block;padding:12px 0;font-size:14px;color:#4C86FF;cursor:pointer;background:none;border:0}
.bm-wl .acts{display:flex;gap:24px}
.bm-btn2{display:flex;align-items:center;justify-content:center;width:100%;min-height:44px;margin-top:12px;border-radius:12px;background:#2A2A2C;color:#F8F8F8;font:600 14px var(--sys);border:0;cursor:pointer}
.bm-btn2.busy::after{content:"";width:16px;height:16px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.bm-bottom{position:sticky;bottom:0;z-index:15;background:#000;padding-bottom:calc(12px + 22px)}
.bm-closed{margin:10px 16px 0;padding:8px 12px;border-radius:12px;background:rgba(213,131,0,.18);color:#D58300;font-size:12px;text-align:center}
.bm-consent{display:flex;align-items:flex-start;margin:10px 16px 8px;cursor:pointer}
.bm-consent .ck{width:20px;height:20px;border-radius:50%;flex:none;display:grid;place-items:center}
.bm-consent .ck.on{background:#22C55E;color:#fff}.bm-consent .ck.off{border:1.5px solid #A8A8A8;box-sizing:border-box}
.bm-consent .ck.alert{border-color:#E5484D;animation:taShake .4s}
.bm-consent .t{flex:1;min-width:0;font-size:12px;line-height:1.6;margin-left:6px;padding-top:1px}
.bm-payrow{display:flex;align-items:center;justify-content:space-between;gap:16px;padding:0 16px}
.bm-sum{display:flex;flex-direction:column;flex:none}
.bm-sum b{font:800 23px/26px var(--sysd);font-variant-numeric:tabular-nums;white-space:nowrap}
.bm-sum span{font-size:12px;color:#C7C7C7;margin-top:2px}
.bm-cta{flex:1;min-width:0;min-height:44px;border-radius:12px;background:#F8F8F8;color:#0A0A0A;font:600 14px var(--sys);border:0;cursor:pointer;display:flex;align-items:center;justify-content:center;gap:6px;transition:transform .18s var(--spring)}
.bm-cta:active{transform:scale(.97)}
.bm-cta.dis{background:#141416;color:#9E9E9E}
.bm-cta.busy::before{content:"";width:16px;height:16px;border-radius:50%;border:2px solid currentColor;border-right-color:transparent;animation:spin .8s linear infinite}
.bm-sk{padding:12px 16px}.bm-sk .c{margin-bottom:16px}
.bm-sk .cv,.bm-sk .ln{background:linear-gradient(90deg,#191919,#242424,#191919);background-size:400% 100%;animation:bmSk 1.4s ease infinite}
.bm-sk .cv{height:160px;border-radius:12px;margin-bottom:12px}
.bm-sk .ln{height:14px;border-radius:7px;margin-top:8px}
@keyframes bmSk{0%{background-position:100% 0}100%{background-position:-100% 0}}
.bm-ph{margin:0 16px;min-height:44px;border-radius:12px;background:#141416}
.bm-empty{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:40px 24px 0}
.bm-empty .g{width:48px;height:48px;border-radius:50%;background:#1C1C1E;display:grid;place-items:center;color:#A8A8A8}
.bm-empty b{font-size:16px}.bm-empty p{margin:0;font-size:13px;color:#C7C7C7}
.bm-sheet{padding:0 16px 16px}
.bm-pi{display:flex;align-items:center;gap:8px;min-height:56px;padding:8px 0;border-bottom:.5px solid rgba(255,255,255,.16);cursor:pointer}
.bm-pi .c{flex:1;min-width:0;display:flex;flex-wrap:wrap;gap:4px 8px;align-items:baseline}
.bm-pi .c b{font-size:14px;font-weight:600}.bm-pi .c span{font-size:12px;color:#C7C7C7}
.bm-pi .pt{width:20px;height:20px;border-radius:50%;border:1px solid rgba(255,255,255,.16);display:grid;place-items:center;box-sizing:border-box;flex:none}
.bm-pi .pt.on{background:#F8F8F8;border-color:#F8F8F8}.bm-pi .pt.on::after{content:"";width:6px;height:6px;border-radius:50%;background:#0A0A0A}
.bm-sheet .foot{margin-top:16px}
.bm-opt{display:flex;align-items:center;justify-content:space-between;min-height:52px;padding:0 4px;border-bottom:.5px solid rgba(255,255,255,.1);cursor:pointer;font-size:15px}
.bm-opt.on{font-weight:600}.bm-opt .ck{color:#F8F8F8}
.bm-rs{display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px;padding:12px 20px 36px}
.bm-rs .bd{width:64px;height:64px;border-radius:50%;display:grid;place-items:center;margin-bottom:6px}
.bm-rs .bd.ok{background:#22C55E;color:#fff;animation:taPop .55s var(--spring)}
.bm-rs .bd.fail{background:#2A2A2C;color:#F8F8F8;animation:taPop .55s var(--spring)}
.bm-rs .bd.ld{border:3px solid rgba(255,255,255,.14);border-top-color:#F8F8F8;animation:spin .9s linear infinite}
.bm-rs b{font:700 20px var(--sysd)}.bm-rs p{margin:0;font-size:13px;color:#C7C7C7}
.bm-rs .why{margin-top:4px;font-size:12px;color:#A8A8A8}
`;
  if (!document.getElementById('bm-style')) { const st = document.createElement('style'); st.id = 'bm-style'; st.textContent = css; document.head.appendChild(st); }

  const coverArt = '<svg viewBox="0 0 160 120" fill="none" aria-hidden="true"><path d="M26 92C46 92 44 60 70 60S96 84 112 50" stroke="#fff" stroke-opacity=".6" stroke-width="4" stroke-linecap="round" stroke-dasharray="2 9"/><circle cx="26" cy="92" r="6" fill="#fff" fill-opacity=".6"/><path d="M112 22c-10 0-17 7-17 16 0 12 17 28 17 28s17-16 17-28c0-9-7-16-17-16z" fill="#fff" fill-opacity=".78"/><circle cx="112" cy="38" r="6" fill="#000" fill-opacity=".45"/></svg>';
  const arrowRight = '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12h14M13 6l6 6-6 6"/></svg>';
  const pin = '<svg width="12" height="12" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 2a7 7 0 0 0-7 7c0 5 7 13 7 13s7-8 7-13a7 7 0 0 0-7-7zm0 9.5A2.5 2.5 0 1 1 12 6.5a2.5 2.5 0 0 1 0 5z"/></svg>';
  const check = (n) => `<svg width="${n}" height="${n}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>`;
  const money = (n) => A.money(n);
  const ie = (o) => `<div class="bm-ie${o.net ? ' net' : ''}" role="alert"><span class="ic">${I(o.net ? 'wifioff' : 'info', 18)}</span><div class="cp"><b>${esc(o.title)}</b>${o.sub ? `<span>${esc(o.sub)}</span>` : ''}</div>${o.action ? `<button class="ac"${o.attrs || ''}>${esc(o.action)}</button>` : ''}</div>`;

  /* ---------- state → page data (mirrors the WXML data keys) ---------- */
  const SOLD = ['sold-out', 'waitlist', 'offered'];
  function defaults(state, params) {
    A.resetStore({ aid: 'a1', tid: 'std', picked: ['p1'], consent: true });
    CO.tid = state === 'free' ? 'free' : state === 'family' ? 'family' : 'std';
    CO.multi = state === 'multi-ticket';
    CO.childAge = null;
    CO.submitError = state === 'submit-failed' ? '报名服务暂时不可用，请稍后重试' : state === 'price-changed' ? '价格已更新，请重新确认' : state === 'failed' ? '支付失败，请重试' : '';
    CO.refusal = state === 'already' ? '你已报名这场活动' : '';
    CO.promoErr = state === 'promo-error' ? '优惠码无效或已使用' : '';
    CO.promoBusy = false;
    CO.wl = state === 'waitlist' ? 'WAITING' : state === 'offered' ? 'OFFERED' : state === 'sold-out' ? 'NONE' : '';
    CO.partErr = '';
    CO.payReady = state !== 'pay-unavailable';
    CO.nonref = state === 'nonrefundable';
    CO.confirmed = false;
    if (state === 'unchecked') S.consent = false;
    if (state === 'no-participant') { S.picked = []; CO.partErr = '请选择参与人信息'; }
    if (state === 'participant-error') S.picked = [];
    if (state === 'promo-applied') { S.promo = 'CHEIN8'; }
    S.usePoints = state === 'points';
  }
  const picked = () => A.participants.find((p) => p.id === S.picked[0]);
  function quote(state) {
    const t = tk();
    const club = state === 'member-discount' ? 10 : 0;
    const promo = S.promo ? Math.min(PROMO_OFF, t.price - club) : 0;
    const after = Math.max(0, t.price - club - promo);
    const pts = state === 'points' || state === 'member-discount' ? POINTS : 0;
    const pointsMoney = S.usePoints ? Math.min(pts / 100, after) : 0;
    return { t, club, promo, pts, pointsMoney, pointsUsed: Math.round(pointsMoney * 100), total: Math.round((after - pointsMoney) * 100) / 100 };
  }

  function cta(state, q) {
    if (state === 'unavailable') return { text: '暂不可报名：暂无可用票', dis: true };
    if (CO.refusal) return { text: '暂不可报名', dis: true };
    if (SOLD.includes(state) && CO.wl !== 'OFFERED') return { text: CO.wl === 'WAITING' ? '候补排队中' : CO.wl === 'CANCELLED' ? '已退出候补' : '等待候补名额', dis: true };
    if (state === 'closed') return { text: '报名已截止', dis: true };
    if (state === 'paying') return { text: '提交中…', dis: true, busy: true };
    if (!CO.payReady && q.total > 0) return { text: '重新检查支付服务', dis: true };
    if (!picked()) return { text: '请选择参与人信息', dis: true };
    return { text: q.total > 0 ? '付款' : '确认报名', dis: !S.consent || state === 'merchant-closed' };
  }

  function body(state) {
    const q = quote(state);
    const t = q.t;
    const p = picked();
    const out = [];
    if (state === 'already') out.push(`<div class="bm-signed bm-tap"${on({ push: 'participation-list' })} role="button" aria-label="你已报名这场活动，点击查看我的报名"><b>你已报名这场活动</b><span>查看我的报名</span></div>`);
    out.push(`<div class="bm-set bm-tap" data-ta="bm-pp" role="button"><span class="bm-h">参与人信息<i aria-hidden="true">*</i></span><span class="ar">${arrowRight}</span></div>`);
    if (state === 'participant-error') out.push(ie({ title: '参与人信息加载失败', sub: '网络异常，请稍后重试', action: '重试', attrs: ' data-ta="bm-pp-retry"' }));
    if (p) out.push(`<div class="bm-addr bm-tap" data-ta="bm-pp"><span>${esc(p.name)}</span><span>${esc(p.phone)}</span></div>`);
    if (CO.partErr) out.push(`<div class="bm-fielderr" role="alert">${esc(CO.partErr)}</div>`);
    out.push(`<div class="bm-box"><div class="bm-h">活动信息</div><div class="bm-act"><div class="tu">${coverArt}</div><div class="tx"><div class="nm">${esc(ACT.name)}</div><div class="tm">${esc(ACT.time)}</div><div class="dz bm-tap"${on({ asheet: { title: ACT.address, items: [{ t: '在地图中打开', push: 'roam-map' }, { t: '复制地址', toast: '地址已复制' }] } })} role="button" aria-label="在地图中打开 ${esc(ACT.address)}">${pin}${esc(ACT.address)}</div></div></div></div>`);
    if (state === 'unavailable') { out.push(`<div class="bm-empty"><span class="g">${I('clock', 22)}</span><b>暂无可用票</b></div>`); return out.join(''); }
    if (state === 'closed') out.push(`<div class="bm-empty"><span class="g">${I('clock', 22)}</span><b>报名已截止</b></div>`);
    // 费用明细
    const rows = [];
    rows.push(CO.multi && CO.wl !== 'OFFERED'
      ? `<div class="bm-li bm-tap" data-ta="bm-tk" role="button" aria-label="切换票种，当前 ${esc(t.name)}"><span class="l">${esc(t.name)}</span><span class="r">${money(t.price)}${I('chev', 14)}</span></div>`
      : `<div class="bm-li"><span class="l">${esc(t.name)}</span><span class="r">${money(t.price)}</span></div>`);
    if (state === 'rules') rows.push(`<div class="bm-li"><span class="l">截止日期</span><span class="r">2026-08-24 18:00</span></div>`);
    if (t.family) rows.push(`<div class="bm-li bm-tap" data-ta="bm-age" role="button" aria-label="儿童年龄，${CO.childAge !== null ? CO.childAge + ' 岁' : '请选择'}"><span class="l">儿童年龄</span><span class="r">${CO.childAge !== null ? CO.childAge + ' 岁' : '请选择'}${I('chev', 14)}</span></div>`);
    if (q.club > 0 || (q.pts && t.price > 0)) rows.push(`<div class="bm-li"><span class="l">订单金额</span><span class="r">${money(t.price)}</span></div>`);
    if (q.club > 0) rows.push(`<div class="bm-li"><span class="l">俱乐部会员权益</span><span class="r"><span class="s">-${money(q.club)}</span></span></div>`);
    if (q.promo > 0) rows.push(`<div class="bm-li"><span class="l">优惠码</span><span class="r"><span class="s">-${money(q.promo)}</span></span></div>`);
    if (q.pts && t.price > 0) rows.push(`<div class="bm-li"><span class="l">积分抵扣${S.usePoints ? `<small>（抵扣积分${q.pointsUsed}）</small>` : ''}</span><span class="r"><span class="s">-${money(q.pointsMoney)}</span><span class="bm-radio${S.usePoints ? ' on' : ''}" data-ta="bm-points" role="button" aria-label="切换优惠"></span></span></div>`);
    rows.push(`<div class="bm-li total"><div class="l">总计</div><div class="r">${money(q.total)}</div></div>`);
    out.push(`<div class="bm-sec">费用明细</div><div class="bm-ly">${rows.join('')}</div>`);
    if (state === 'rules') {
      out.push(`<div class="bm-sec">包含内容</div><div class="bm-ly"><div class="bm-li"><span class="l">票种类型</span><span class="r">单人票</span></div><div class="bm-li"><span class="l">人数</span><span class="r">1 人</span></div></div>`);
      out.push(`<div class="bm-sec">退款规则</div><div class="bm-ly">${[['集合前 24 小时以上', '全额退'], ['集合前 24 小时内', '退 50%'], ['开始后', '不退']].map(([w, r]) => `<div class="bm-li"><span class="l">${w}</span><span class="r">${r}</span></div>`).join('')}</div>`);
    }
    if (SOLD.includes(state)) out.push(waitlist());
    if (t.price > 0 && state !== 'closed') out.push(promoBlock());
    out.push('<div class="bm-grow"></div>');
    out.push(bottom(state, q));
    return out.join('');
  }

  function waitlist() {
    let inner;
    if (CO.wl === 'OFFERED') inner = `<div class="st ok">名额已为你保留</div><div class="tx">请在 <span class="bm-count">14:59</span> 内完成报名；下单后以支付结果为准。</div><button class="lk" data-ta="bm-wl-leave">放弃名额</button>`;
    else if (CO.wl === 'WAITING') inner = `<div class="st">候补排队中</div><div class="tx">有名额时系统会按加入顺序保留，请稍后回来刷新。</div><div class="acts"><button class="lk" data-ta="bm-wl-refresh">刷新状态</button><button class="lk" data-ta="bm-wl-leave">退出候补</button></div>`;
    else if (CO.wl === 'CANCELLED') inner = `<div class="st">已退出候补</div><div class="tx">本票种仍已满，如仍需参加可重新加入候补。</div><button class="bm-btn2" data-ta="bm-wl-join">重新加入候补</button>`;
    else inner = `<div class="st">本票种已满</div><div class="tx">加入后按先到先得顺序候补；名额保留有时限。</div><button class="bm-btn2" data-ta="bm-wl-join">加入候补</button>`;
    return `<div class="bm-wl"><div class="bm-h">候补状态</div>${inner}</div>`;
  }

  function promoBlock() {
    let inner;
    if (S.promo) inner = `<div class="bm-applied" role="status" aria-label="优惠码 ${esc(S.promo)} 已生效"><span class="seal">${check(14)}</span><div class="mn"><b>${esc(S.promo)} 已生效</b><span>已减免 ¥${PROMO_OFF}</span></div><button data-ta="bm-promo-clear" aria-label="清除优惠码">${I('xmark', 12)}</button></div>`;
    else inner = `<div class="bm-li"><span class="l">优惠码</span><span class="bm-promo"><input data-ta-input="bm-promo" value="${esc(S.promoDraft)}" placeholder="输入优惠码" maxlength="32" aria-label="输入优惠码"${CO.promoBusy ? ' disabled' : ''}><button class="${CO.promoBusy ? 'busy' : ''}" data-ta="bm-promo-apply" aria-label="${CO.promoBusy ? '核验中' : '使用优惠码'}">${CO.promoBusy ? '核验中…' : '使用'}</button></span></div>${CO.promoErr ? `<div class="bm-perr" role="alert">${esc(CO.promoErr)}</div>` : ''}`;
    return `<div class="bm-sec">优惠码</div><div class="bm-ly">${inner}</div>`;
  }

  function bottom(state, q) {
    const c = cta(state, q);
    const showErr = CO.submitError && !(CO.refusal && state === 'already');
    const err = showErr ? ie({ title: CO.refusal ? '暂不可报名' : '这次报名还没完成', sub: CO.submitError, action: CO.refusal ? '' : '重新提交', attrs: ' data-ta="bm-pay"' }) : '';
    const ck = S.consent ? `<span class="ck on">${check(13)}</span>` : '<span class="ck off"></span>';
    const saved = S.promo && q.promo > 0 ? `<span class="pm"> · 已省 ${money(q.promo)}</span>` : '';
    return `<div class="bm-bottom">${err}${state === 'merchant-closed' ? '<div class="bm-closed" role="alert">商家暂停营业，暂不可报名</div>' : ''}
      <div class="bm-consent" data-ta="bm-consent" role="checkbox" aria-checked="${S.consent}">${ck}<div class="t">同意将姓名、手机号提供给主办方，用于报名核验</div></div>
      <div class="bm-payrow"><div class="bm-sum"><b>${money(q.total)}</b><span>合计${saved}</span></div><button class="bm-cta${c.dis ? ' dis' : ''}${c.busy ? ' busy' : ''}" data-ta="bm-pay"${c.dis ? ' aria-disabled="true"' : ''}>${esc(c.text)}</button></div></div>`;
  }

  A.refreshCo = () => {
    const root = A.screens('checkout');
    const box = root && root.querySelector('[data-ta-root]');
    if (box) box.innerHTML = body(CO.state);
  };

  /* ---------- sheets ---------- */
  function ppSheet() {
    const rows = A.participants.length
      ? A.participants.map((p) => { const onp = S.picked[0] === p.id; return `<div class="bm-pi" data-ta="bm-pick" data-ta-id="${p.id}" role="radio" aria-checked="${onp}"><div class="c"><b>${esc(p.name)}</b><span>${esc(p.phone)}</span></div><span class="pt${onp ? ' on' : ''}" aria-hidden="true"></span></div>`; }).join('')
      : `<div class="bm-empty" style="padding-top:12px"><b>还没有参与人信息</b><button class="bm-btn2" style="width:auto;padding:0 20px"${on({ push: 'participant-pick', params: { add: 1 } })}>新增参与人信息</button></div>`;
    return `<h4>选择参与人信息</h4><div class="bm-sheet">${rows}<div class="foot"><button class="btn primary" style="border-radius:12px;height:44px;font-size:14px"${on({ push: 'participant-pick' })}>管理参与人信息</button></div></div>`;
  }
  function resultHtml(kind) {
    const paid = quote(CO.state).total > 0;
    if (kind === 'ok') return `<div class="bm-rs" role="alert"><span class="bd ok">${check(34)}</span><b>${paid ? '支付成功' : '报名成功'}</b><p>${paid ? '票已放入票夹，可随时出示入场码' : '票已放入票夹，出发前 30 分钟到集合点核验'}</p></div>`;
    if (kind === 'fail') return `<div class="bm-rs" role="alert"><span class="bd fail">${I('info', 30)}</span><b>这笔没有付成功</b><p>未扣款，可重试</p><div class="why">支付失败，请重试</div></div>`;
    return `<div class="bm-rs" role="alert"><span class="bd ld"></span><b>确认支付结果</b><p>正在确认支付</p></div>`;
  }
  const sheets = {
    participants: () => ppSheet(),
    tickets: () => `<h4>选择票种</h4><div class="bm-sheet">${TICKETS.filter((t) => !t.family).map((t) => `<div class="bm-opt${t.id === CO.tid ? ' on' : ''}" data-ta="bm-tk-set" data-ta-id="${t.id}" role="radio" aria-checked="${t.id === CO.tid}"><span>${esc(t.name)} · ${t.price ? money(t.price) : '免费'}</span>${t.id === CO.tid ? `<span class="ck">${check(18)}</span>` : ''}</div>`).join('')}</div>`,
    ages: () => `<h4>儿童年龄</h4><div class="bm-sheet">${[3, 4, 5, 6, 7, 8, 9, 10, 11, 12].map((a) => `<div class="bm-opt${CO.childAge === a ? ' on' : ''}" data-ta="bm-age-set" data-ta-id="${a}">${a} 岁${CO.childAge === a ? `<span class="ck">${check(18)}</span>` : ''}</div>`).join('')}</div>`,
    result: () => resultHtml(CO.result),
  };
  function showResult(kind) {
    CO.result = kind;
    const sh = A.sheetEl();
    if (sh.classList.contains('on')) sh.innerHTML = '<div class="grab"></div>' + resultHtml(kind); else P.openSheet('result');
  }
  function unknownDialog() { P.openDialog({ title: '支付结果待确认', msg: '请勿重复支付，稍后到订单中查看结果', ok: '查看订单', then: { push: 'order-detail', params: { id: 'o1' } } }); }

  P.page({
    id: 'checkout', title: '结算', area: '票务 · 购买', route: '/pages/activity/baoming/baoming',
    states: ['normal', 'unchecked', 'submit-failed', 'loading', 'error', 'missing-param', 'gate', 'no-participant', 'participant-error', 'free', 'points', 'promo-applied', 'promo-error', 'multi-ticket', 'family', 'member-discount', 'rules', 'already', 'closed', 'unavailable', 'sold-out', 'waitlist', 'offered', 'merchant-closed', 'pay-unavailable', 'price-changed', 'nonrefundable', 'paying', 'failed', 'pending'],
    refs: { normal: 'B26-baoming-price', unchecked: 'B22-baoming-unchecked', 'submit-failed': 'B23-baoming-submitfail', loading: 'B25-baoming-skeleton' },
    large: false,
    nav: { title: '结算' },
    sheets,
    render: ({ state, params }) => {
      const key = state + '|' + JSON.stringify(params);
      if (!A.keep && CO.key !== key) defaults(state, params);
      CO.key = key; CO.state = state;
      if (state === 'missing-param') return `<div class="bm"><div class="bm-empty" style="padding-top:120px"><span class="g">${I('info', 22)}</span><b>链接已失效</b><button class="bm-btn2" style="width:auto;padding:0 28px;background:#F8F8F8;color:#0A0A0A" data-back>返回</button></div></div>`;
      if (state === 'loading') return `<div class="bm"><div class="bm-sk" role="status" aria-label="加载中">${[0, 1].map(() => '<div class="c"><div class="cv"></div><div class="ln" style="width:60%"></div><div class="ln" style="width:35%"></div></div>').join('')}</div><div class="bm-grow"></div><div class="bm-bottom" aria-hidden="true"><div style="height:38px"></div><div class="bm-ph"></div></div></div>`;
      if (state === 'error') return `<div class="bm">${ui.error({ title: '活动信息加载失败', detail: '加载失败，请重试' })}</div>`;
      if (state === 'gate') return `<div class="bm">${ui.empty({ icon: 'lock', title: '仅俱乐部成员可报名', detail: '入会后可报名', action: { label: '去加入俱乐部', on: { push: 'club-detail', params: { id: 'c1' } } } })}</div>`;
      return `<div class="bm" data-ta-root>${body(state)}</div>`;
    },
    bind: (root, ctx) => {
      root.style.background = '#000';
      if (ctx.state === 'paying') setTimeout(() => { CO.result = 'loading'; P.openSheet('result'); }, 380);
      if (ctx.state === 'failed') setTimeout(() => showResult('fail'), 380);
      if (ctx.state === 'pending') setTimeout(unknownDialog, 380);
      if (ctx.state === 'nonrefundable') setTimeout(() => A.actions['bm-pay'](), 380);
      if (ctx.state === 'offered') {
        let left = 15 * 60 - 1;
        const tick = setInterval(() => {
          if (!document.contains(root)) return clearInterval(tick);
          const el = root.querySelector('.bm-count');
          left = Math.max(0, left - 1);
          if (el) el.textContent = `${String(Math.floor(left / 60)).padStart(2, '0')}:${String(left % 60).padStart(2, '0')}`;
        }, 1000);
      }
    },
  });

  /* ---------- actions ---------- */
  Object.assign(A.actions, {
    'bm-pp': () => P.openSheet('participants'),
    'bm-pp-retry': () => { S.picked = ['p1']; A.flowState('normal'); },
    'bm-pick': (el) => { S.picked = [el.dataset.taId]; CO.partErr = ''; CO.submitError = ''; P.closeOverlays(); A.refreshCo(); },
    // participant-pick page (multi-select manage list) keeps using this
    'pp-tick': (el) => {
      const id = el.dataset.taId;
      const need = A.need();
      if (S.picked.includes(id)) S.picked = S.picked.filter((x) => x !== id);
      else if (need === 1) S.picked = [id];
      else if (S.picked.length >= need) return P.toast(`本单最多选择 ${need} 位参与人`);
      else S.picked = S.picked.concat(id);
      A.refreshCo();
      A.refreshPick && A.refreshPick();
    },
    'bm-tk': () => P.openSheet('tickets'),
    'bm-tk-set': (el) => { CO.tid = el.dataset.taId; S.promo = ''; P.closeOverlays(); A.refreshCo(); },
    'bm-age': () => P.openSheet('ages'),
    'bm-age-set': (el) => { CO.childAge = +el.dataset.taId; P.closeOverlays(); A.refreshCo(); },
    'bm-points': () => { S.usePoints = !S.usePoints; CO.submitError = ''; A.refreshCo(); },
    'bm-consent': () => { S.consent = !S.consent; CO.submitError = ''; A.refreshCo(); },
    'input:bm-promo': (el) => { S.promoDraft = el.value; if (CO.promoErr) { CO.promoErr = ''; } },
    'bm-promo-apply': () => {
      if (CO.promoBusy) return;
      const code = (S.promoDraft || '').trim().toUpperCase();
      if (!code) { CO.promoErr = '请输入优惠码'; return A.refreshCo(); }
      CO.promoBusy = true; CO.promoErr = ''; A.refreshCo();
      setTimeout(() => {
        CO.promoBusy = false;
        if (/^CHEIN/.test(code)) { S.promo = code; S.promoDraft = ''; } else CO.promoErr = '优惠码无效或已使用';
        A.refreshCo();
      }, 850);
    },
    'bm-promo-clear': () => { S.promo = ''; S.promoDraft = ''; CO.promoErr = ''; A.refreshCo(); },
    'bm-wl-join': (el) => { el.classList.add('busy'); el.textContent = ''; setTimeout(() => { A.flowState('waitlist'); CO.wl = 'WAITING'; A.refreshCo(); }, 900); },
    'bm-wl-refresh': () => { A.flowState('offered'); CO.wl = 'OFFERED'; A.refreshCo(); },
    'bm-wl-leave': () => { CO.wl = 'CANCELLED'; A.refreshCo(); },
    'bm-pay': () => {
      const st = CO.state;
      const q = quote(st);
      if (CO.refusal) { CO.submitError = CO.refusal; A.refreshCo(); return P.toast(CO.refusal); }
      if (SOLD.includes(st) && CO.wl !== 'OFFERED') return P.toast(CO.wl === 'WAITING' ? '候补排队中，获得名额后才能报名' : CO.wl === 'CANCELLED' ? '你已退出候补，如仍需参加请重新加入' : '该票种已满，请先加入候补');
      if (st === 'closed') return P.toast('该票种报名已截止');
      if (st === 'unavailable') return P.toast('暂不可报名：暂无可用票');
      if (st === 'merchant-closed') return P.toast('商家暂停营业，暂不可报名');
      if (!CO.payReady && q.total > 0) { CO.payReady = true; A.refreshCo(); return P.toast('正在重新检查支付服务，请稍后重试'); }
      if (!picked()) { CO.partErr = '请选择参与人信息'; A.refreshCo(); return P.openSheet('participants'); }
      if (!S.consent) return P.toast('请同意向主办方提供报名信息');
      if (tk().family && CO.childAge == null) return P.toast('请选择儿童年龄');
      if (CO.nonref && !CO.confirmed && q.total > 0) return P.openDialog({ title: '本单不可退', msg: '该场次已开始，支付后不可退款。确认继续下单？', ok: '继续下单', cancel: '再想想', then: { 'ta-then': 'bm-nonref-ok' } });
      CO.submitError = '';
      const btn = A.screens('checkout').querySelector('.bm-cta');
      if (btn) { btn.classList.add('busy', 'dis'); btn.textContent = '提交中…'; }
      CO.result = 'loading'; P.openSheet('result');
      setTimeout(() => {
        showResult('ok');
        setTimeout(() => { P.closeOverlays(); setTimeout(() => P.nav.push('order-detail', { id: 'o1' }), 260); }, 2000);
      }, q.total > 0 ? 1400 : 900);
    },
    'bm-nonref-ok': () => { CO.confirmed = true; A.actions['bm-pay'](); },
  });

  /* ====================== 支付结果 ====================== */
  P.page({
    id: 'checkout-success', title: '支付成功', area: '票务 · 购买', route: null,
    states: ['normal', 'free'],
    nav: { title: '', left: '<span></span>', right: [{ text: '完成', label: '完成', on: { tab: 'home' } }] },
    render: ({ state, params }) => {
      const a = A.act(params.aid || 'a1');
      const t = a.tickets.find((x) => x.id === params.tid) || a.tickets[0];
      const qty = params.qty || 1;
      const total = params.total != null ? params.total : t.price * qty;
      const free = state === 'free' || total <= 0;
      const colors = ['#F2CF63', '#30D158', '#0A84FF', '#FF453A', '#BF5AF2', '#fff'];
      const conf = Array.from({ length: 28 }, (_, i) => `<i style="left:${8 + (i * 31) % 84}%;background:${colors[i % 6]};--dx:${((i * 47) % 120) - 60}px;animation-delay:${(i % 7) * 60}ms"></i>`).join('');
      const pnames = (A.store.picked.length ? A.store.picked : ['p1']).map((id) => (A.participants.find((p) => p.id === id) || {}).name).filter(Boolean).join('、');
      return `<div class="ticketing-a-confetti" aria-hidden="true">${conf}</div>
        <div class="ticketing-a-ok"><span class="ticketing-a-ring ok">${I('check', 44)}</span><b>${free ? '报名成功' : '支付成功'}</b><p>${free ? '票已放入票夹，出发前 30 分钟到集合点核验' : '票已放入票夹，可随时出示入场码'}</p></div>
        <div class="ticketing-a-stub"${on({ push: 'ticket-detail', params: { id: 'k1' } })} aria-label="查看入场码"><img src="${a.img}" alt=""><div class="tx"><b>${esc(a.name)}</b><span>${esc(t.name)} × ${qty}</span><span>${esc(a.dateShort)} · ${esc(a.meeting)}</span></div><div class="qr">${I('qr', 40)}</div></div>
        <div class="group-title">订单信息</div>
        <div class="group">${ui.cell({ title: '订单号', value: 'CY2026121110' + qty, on: { toast: '订单号已复制' }, chev: false })}${ui.cell({ title: free ? '费用' : '实付金额', value: free ? '免费' : A.money2(total), chev: false, on: { push: 'order-detail', params: { id: 'o1' } } })}${ui.cell({ title: '参与人', value: pnames, on: { push: 'participant-pick' } })}${ui.cell({ title: '集合点', value: a.meeting, on: { push: 'roam-map' } })}</div>
        <div class="pad gap12" style="margin-top:22px;display:flex;flex-direction:column">
          <button class="btn primary"${on({ push: 'ticket-wallet' })}>${I('ticket', 18)}查看票夹</button>
          <button class="btn secondary"${on({ push: 'team-create' })}>${I('people', 18)}和队友一起出发</button>
          <div class="row" style="gap:10px"><button class="btn secondary" data-toast="已添加到日历">${I('calendar', 18)}添加到日历</button><button class="btn secondary"${on({ push: 'order-detail', params: { id: 'o1' } })}>查看订单</button></div>
          <button class="btn secondary" data-sheet="share">${I('share', 18)}分享给朋友</button>
        </div><div style="height:30px"></div>`;
    },
  });

  /* ====================== 参与人信息 ====================== */
  const PV = { edit: null, err: {} };
  function pickBody(state) {
    if (state === 'loading') return ui.skeleton('list');
    if (state === 'error') return ui.error({ title: '参与人信息加载失败' });
    if (state === 'empty' || !A.participants.length) return ui.empty({ icon: 'person', title: '还没有参与人信息', detail: '报名活动需要参与人的姓名和手机号', action: { label: '新增参与人信息', on: { 'ta-then': 'pk-add' } } }).replace('data-ta-then', 'data-ta');
    const need = A.need();
    const full = need > 1 && S.picked.length >= need;
    return `${full ? `<div class="banner info">${I('info', 16)}已选满 ${need} 位参与人，取消一位后可换人</div>` : `<div class="group-foot" style="margin:0 32px 8px">本单需要 ${need} 位参与人 · 已选 ${S.picked.length}</div>`}
      <div class="group">${A.participants.map((p, i) => `<div class="ticketing-a-prow" style="animation-delay:${i * 40}ms" data-ta="pp-tick" data-ta-id="${p.id}" role="checkbox" aria-checked="${S.picked.includes(p.id)}"><span class="ticketing-a-radio${S.picked.includes(p.id) ? ' on' : ''}"></span><div class="tx"><b>${esc(p.name)}</b><span>${esc(p.phone)}</span></div><button class="ed" data-ta="pk-edit" data-ta-id="${p.id}" aria-label="编辑${esc(p.name)}">${I('pencil', 16)}</button></div>`).join('')}</div>
      <div class="pad" style="margin-top:14px"><button class="btn secondary" data-ta="pk-add">${I('plus', 18)}新增参与人信息</button></div>
      <div class="group-foot">参与人信息仅用于报名核验，只会提供给你报名的活动主办方。</div>
      <div class="cta" style="margin-top:20px"><button class="btn primary" data-ta="pk-confirm">确认（已选 ${S.picked.length}/${need}）</button></div>`;
  }
  A.refreshPick = () => { const r = A.screens('participant-pick'); const b = r && r.querySelector('[data-ta-pick]'); if (b) b.innerHTML = pickBody(A.state()); };
  function formSheet() {
    const p = A.participants.find((x) => x.id === PV.edit) || { name: '', phone: '' };
    const f = (k, label, v, ph, extra) => `<div class="field${PV.err[k] ? ' err' : ''}" style="margin:0 0 12px"><label>${label}</label><input id="ta-pk-${k}" value="${esc(v)}" placeholder="${ph}" ${extra || ''}><div class="hint">${PV.err[k] ? esc(PV.err[k]) : '&nbsp;'}</div></div>`;
    return `<h4>${PV.edit ? '编辑参与人' : '新增参与人'}</h4><div class="ticketing-a-sheet">${f('name', '姓名', p.name, '与证件一致的姓名', 'maxlength="20"')}${f('phone', '手机号', p.phone, '11 位手机号', 'inputmode="tel" maxlength="11"')}
      <button class="btn primary" data-ta="pk-save">保存</button>${PV.edit ? '<button class="btn danger" style="margin-top:10px" data-ta="pk-del">删除参与人</button>' : ''}</div>`;
  }
  P.page({
    id: 'participant-pick', title: '参与人信息', area: '票务 · 购买', route: '/pages/address/address?mode=participant',
    states: ['normal', 'max', 'empty', 'loading', 'error'],
    nav: { title: '参与人信息', right: [{ icon: 'plus', label: '新增', on: { 'ta-then': 'pk-add' } }] },
    sheets: { pkform: () => formSheet() },
    render: ({ state, params }) => {
      if (state === 'max') { A.store.qty = Math.max(A.store.qty, 2); S.picked = A.participants.slice(0, A.need()).map((p) => p.id); }
      if (params.add && !PV.autoAdd) { PV.autoAdd = true; setTimeout(() => A.actions['pk-add'](), 420); }
      return `<div data-ta-pick>${pickBody(state)}</div>`;
    },
  });
  Object.assign(A.actions, {
    'pk-add': () => { PV.edit = null; PV.err = {}; P.openSheet('pkform'); },
    'pk-edit': (el, e) => { e.stopPropagation(); PV.edit = el.dataset.taId; PV.err = {}; P.openSheet('pkform'); },
    'pk-save': () => {
      const name = document.getElementById('ta-pk-name').value.trim();
      const phone = document.getElementById('ta-pk-phone').value.replace(/\s/g, '');
      PV.err = {};
      if (!name) PV.err.name = '请填写姓名';
      if (!/^1\d{10}$/.test(phone)) PV.err.phone = '请输入 11 位手机号';
      if (PV.err.name || PV.err.phone) { A.sheetEl().innerHTML = '<div class="grab"></div>' + formSheet(); document.getElementById('ta-pk-name').value = name; document.getElementById('ta-pk-phone').value = phone; return; }
      if (PV.edit) Object.assign(A.participants.find((x) => x.id === PV.edit), { name, phone });
      else { const id = 'p' + Date.now(); A.participants.push({ id, name, phone }); if (S.picked.length < A.need()) S.picked.push(id); }
      P.closeOverlays(); P.toast(PV.edit ? '已保存' : '已新增参与人');
      if (A.state() === 'empty') A.flowState('normal'); else A.refreshPick();
      A.refreshCo();
    },
    'pk-del': () => P.openDialog({ title: '删除这位参与人？', msg: '删除后不影响已完成的报名。', ok: '删除', danger: true, then: { 'ta-then': 'pk-del-go' } }),
    'pk-del-go': () => { const i = A.participants.findIndex((x) => x.id === PV.edit); if (i >= 0) A.participants.splice(i, 1); S.picked = S.picked.filter((x) => x !== PV.edit); A.refreshPick(); A.refreshCo(); P.toast('已删除'); },
    'pk-confirm': () => {
      if (S.picked.length < A.need()) return P.toast(`还差 ${A.need() - S.picked.length} 位参与人`);
      P.nav.pop(); setTimeout(A.refreshCo, 50);
    },
  });
})(window.Proto);
