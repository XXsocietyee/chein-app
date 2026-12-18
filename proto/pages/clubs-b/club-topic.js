/* clubs-b · 俱乐部主办主题运营控台 (topic-detail, incl. the absorbed director console) and 剧情与玩法 (topic-story).
   Sources: chengyinhub-xcx/pages/club/topic-detail (index.wxml/js, director.js), pages/club/topic-story. */
(function (P) {
  'use strict';
  const B = P.clubsB;
  const { ui } = P;
  const esc = P.esc;
  const I = P.icon;
  const T = B.topic;

  /* ======================= club-topic-detail ======================= */
  /* 活动详情：theme-merchant。封面用 overlay 导航；导演台收在同一页，不是独立深色控台。 */
  const tx = (r) => Math.round(r * 402 / 750);
  const SESS = [
    { when: '8月9日 19:00', who: '外滩夜行档案', eta: '外滩信号台' },
    { when: '8月10日 20:00', who: '外滩夜行档案', eta: '外滩信号台' },
  ];
  const TD = { coop: true, pinned: false, member: false, filter: '', board: true };
  if (typeof document !== 'undefined' && !document.getElementById('ctd-css')) {
    const st = document.createElement('style');
    st.id = 'ctd-css';
    st.textContent = `
.screen[data-page="club-topic-detail"]{background:#fff;color:#000}
.screen[data-page="club-topic-detail"]>.amb{display:none}
.phone:has(#stack>.screen:last-child[data-page="club-topic-detail"]) .status{color:#000}
.screen[data-page="club-topic-detail"]>.nav{color:#000;background:transparent}
.screen[data-page="club-topic-detail"]>.nav .glass-btn{color:#000!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen[data-page="club-topic-detail"]>.nav::before,.screen[data-page="club-topic-detail"].scrolled>.nav::before{background:linear-gradient(to bottom,rgba(243,244,244,.88),rgba(243,244,244,.45) 55%,rgba(243,244,244,0))!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important}
.screen[data-page="club-topic-detail"].scrolled>.nav::after{display:none!important}
.screen[data-page="club-topic-detail"]>.ctd-scroll{position:absolute;inset:0;overflow-y:auto;background:#fff}
.screen[data-page="club-topic-detail"]>.ctd-foot{position:absolute;left:0;right:0;bottom:0;z-index:12;background:#fff;border-top:1px solid #E8E8E8;padding-bottom:28px}
.ctd-gate{padding:${tx(200)}px ${tx(32)}px 0;display:flex;flex-direction:column;align-items:center;text-align:center;gap:12px}
.ctd-gate b{font:600 15px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-gate button{min-width:120px;height:44px;border:0;border-radius:12px;background:#000;color:#fff;font:600 15px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-sk{padding:108px 17px 0;display:flex;flex-direction:column;gap:12px}
.ctd-sk i{display:block;height:16px;border-radius:8px;background:#ECEFF3}
.ctd-sk i.hero{height:220px;border-radius:0;margin:0 -17px}
.ctd-sk p{margin:8px 0 0;text-align:center;color:#6B6B6B;font:400 13px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-head{position:relative;height:${tx(1044)}px}
.ctd-head.nocover{height:${tx(1044 - 340)}px;margin-top:100px}
.ctd-head.nocover .ctd-logo,.ctd-head.nocover .ctd-status,.ctd-head.nocover .ctd-name,.ctd-head.nocover .ctd-meta,.ctd-head.nocover .ctd-chips,.ctd-head.nocover .ctd-qa{transform:translateY(-${tx(340)}px)}
.ctd-cover{position:absolute;left:0;right:0;top:0;height:${tx(480)}px;overflow:hidden}
.ctd-cover img{width:100%;height:100%;object-fit:cover;display:block}
.ctd-cover i{position:absolute;inset:0;background:linear-gradient(to bottom,rgba(0,0,0,.35),rgba(0,0,0,0) 55%,rgba(0,0,0,.6))}
.ctd-logo{position:absolute;left:${tx(32)}px;top:${tx(396)}px;width:${tx(128)}px;height:${tx(128)}px;border-radius:${tx(32)}px;background:#E6E6E6;border:${tx(6)}px solid #fff;box-sizing:border-box;overflow:hidden}
.ctd-logo img{width:100%;height:100%;object-fit:cover}
.ctd-status{position:absolute;right:${tx(32)}px;top:${tx(396)}px;height:${tx(56)}px;padding:0 ${tx(20)}px;display:flex;align-items:center;gap:${tx(10)}px;border-radius:999px;background:rgba(0,0,0,.6);color:#F8F8F8;font:500 13px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-status b{width:${tx(12)}px;height:${tx(12)}px;border-radius:50%;background:#6B6B6B}
.ctd-status b.run{background:#0B7A57}
.ctd-status b.bad{background:#D0323B}
.ctd-status b.wait{background:#96610A}
.ctd-name{position:absolute;left:${tx(32)}px;right:${tx(32)}px;top:${tx(548)}px;margin:0;font:700 ${tx(44)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.ctd-meta{position:absolute;left:${tx(32)}px;top:${tx(618)}px;display:flex;gap:${tx(24)}px;color:#6B6B6B;font:400 ${tx(25)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-meta span{display:flex;align-items:center;gap:${tx(10)}px}
.ctd-chips{position:absolute;left:${tx(32)}px;top:${tx(686)}px;display:flex;gap:${tx(8)}px}
.ctd-chip{height:${tx(52)}px;padding:0 ${tx(24)}px;display:flex;align-items:center;border:1px solid #E8E8E8;border-radius:999px;color:#6B6B6B;font:400 13px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-qa{position:absolute;left:0;top:${tx(800)}px;display:flex}
.ctd-qa button{width:${tx(180)}px;border:0;background:none;display:flex;flex-direction:column;align-items:center;color:#000;padding:0}
.ctd-qa i{width:${tx(104)}px;height:${tx(104)}px;margin-top:${tx(20)}px;border-radius:50%;background:#fff;display:flex;align-items:center;justify-content:center}
.ctd-qa em{margin-top:${tx(18)}px;font:400 ${tx(25)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif;font-style:normal}
.ctd-sec{padding:0 ${tx(32)}px;margin-bottom:${tx(20)}px}
.ctd-sec h3{display:flex;align-items:center;justify-content:space-between;margin:0 0 ${tx(16)}px;font:700 ${tx(38)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-sec h3 button{border:0;background:none;color:#6B6B6B;font:400 ${tx(26)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif;display:flex;align-items:center;gap:3px;padding:0}
.ctd-reject{padding:${tx(38)}px;border-radius:${tx(40)}px;background:rgba(208,50,59,.10)}
.ctd-reject b{display:block;color:#D0323B;font:700 ${tx(30)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-reject p{margin:${tx(16)}px 0 0;color:#000;font:400 ${tx(26)}px/1.6 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-metrics{display:flex;gap:${tx(22)}px}
.ctd-metric{flex:1;min-width:0;padding:${tx(32)}px ${tx(20)}px ${tx(32)}px ${tx(28)}px;border-radius:${tx(28)}px;background:#E4E4E4}
.ctd-metric b{display:block;font:700 ${tx(56)}px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-metric span{display:block;margin-top:${tx(8)}px;color:#404040;font:400 13px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-topic{display:flex;gap:${tx(24)}px;padding:${tx(20)}px ${tx(24)}px ${tx(20)}px ${tx(20)}px;border-radius:${tx(32)}px;background:#fff}
.ctd-topic img{width:${tx(192)}px;height:${tx(192)}px;border-radius:${tx(20)}px;object-fit:cover;background:#E6E6E6;flex:none}
.ctd-topic .bd{flex:1;min-width:0;display:flex;flex-direction:column;gap:${tx(12)}px}
.ctd-topic strong{font:700 17px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-topic .sub{color:#404040;font:400 13px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-soft{display:flex;gap:${tx(12)}px}
.ctd-soft span{padding:${tx(8)}px ${tx(16)}px;border-radius:999px;background:#E6E6E6;font:500 12px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-soft span.ok{color:#0B7A57}
.ctd-topic .more{display:flex;align-items:center;gap:4px;font:500 ${tx(26)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-next{padding:${tx(32)}px 0;border-radius:${tx(40)}px;background:#fff}
.ctd-next .row{position:relative;display:flex;padding:0 ${tx(32)}px 0 ${tx(32) + tx(64)}px}
.ctd-next .row+.row{margin-top:${tx(44)}px}
.ctd-next .dot{position:absolute;left:${tx(32)}px;top:${tx(14)}px;width:${tx(16)}px;height:${tx(16)}px;border-radius:50%;background:#000}
.ctd-next b{display:block;font:700 ${tx(30)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-next .who{display:block;margin-top:${tx(14)}px;color:#6B6B6B;font:400 ${tx(26)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-next .eta{display:block;margin-top:${tx(12)}px;color:#6F6F6F;font:400 13px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-note{padding:0 ${tx(32)}px ${tx(16)}px;color:#6B6B6B;font:400 12px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-unk{margin:0 ${tx(32)}px ${tx(24)}px;padding:${tx(24)}px;border-radius:${tx(24)}px;background:rgba(150,97,10,.12)}
.ctd-unk b{display:block;color:#96610A;font:700 15px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-unk p{margin:${tx(8)}px 0 0;color:#404040;font:400 12px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-unk .acts{display:flex;gap:${tx(16)}px;margin-top:${tx(16)}px}
.ctd-pill{min-height:${tx(64)}px;display:inline-flex;align-items:center;padding:0 ${tx(24)}px;border:0;border-radius:999px;background:#E6E6E6;color:#2563EB;font:400 13px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-unk .ctd-pill{color:#000}
.ctd-tools{display:flex;flex-wrap:wrap;gap:${tx(16)}px;padding:0 ${tx(32)}px ${tx(24)}px}
.ctd-ops{display:flex;align-items:center;justify-content:space-between;gap:${tx(24)}px;margin:0 ${tx(32)}px ${tx(24)}px;padding:${tx(24)}px;border-radius:${tx(24)}px;background:#fff}
.ctd-ops span{display:block;color:#404040;font:400 13px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-ops b{display:block;margin-top:${tx(8)}px;font:500 15px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-ops button{border:0;min-height:${tx(64)}px;padding:0 ${tx(32)}px;border-radius:999px;background:#E6E6E6;color:#000;font:400 13px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-card{margin:${tx(32)}px;padding:${tx(32)}px;border-radius:${tx(32)}px;background:#fff}
.ctd-card .h{display:block;font:600 15px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-ready{padding:0 ${tx(32)}px;margin-top:${tx(24)}px}
.ctd-ready .tt{font:700 ${tx(58)}px/1.22 -apple-system,BlinkMacSystemFont,sans-serif;margin-bottom:${tx(20)}px}
.ctd-ready .st{font:700 17px/1.3 -apple-system,BlinkMacSystemFont,sans-serif;margin-bottom:${tx(16)}px}
.ctd-ready .ss{color:#6B6B6B;font:400 12px/1.4 -apple-system,BlinkMacSystemFont,sans-serif;margin:-8px 0 ${tx(20)}px}
.ctd-rows{border-radius:16px;padding:4px 14px}
.ctd-rows.elev{background:#fff}
.ctd-rows.raised{background:#E6E6E6}
.ctd-row{display:flex;align-items:center;gap:10px;padding:13px 0;border-bottom:1px solid #E8E8E8}
.ctd-row:last-child{border-bottom:0}
.ctd-row div{flex:1;min-width:0}
.ctd-row b{display:block;font:400 15px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-row span,.ctd-row small{display:block;color:#6B6B6B;font:400 12px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-row em{font-style:normal;font:400 15px/1.35 -apple-system,BlinkMacSystemFont,sans-serif;white-space:nowrap}
.ctd-row em.ok{color:#0B7A57}
.ctd-row em.warn{color:#96610A}
.ctd-recaphead{display:flex;align-items:center;justify-content:flex-end;gap:8px;padding:0 ${tx(32)}px}
.ctd-hold{margin:${tx(12)}px ${tx(32)}px 0}
.ctd-foot .note{display:flex;align-items:center;justify-content:center;gap:5px;padding:12px 0 0;border:0;background:none;width:100%;color:#6F6F6F;font:400 ${tx(25)}px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-foot .err{display:block;padding:8px 17px 0;color:#D0323B;font:400 13px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-cta{height:${tx(110)}px;margin:${tx(26)}px ${tx(32)}px ${tx(24)}px;border:0;border-radius:${tx(36)}px;background:#000;color:#fff;width:calc(100% - ${tx(64)}px);font:500 17px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-cta:disabled{background:#E4E4E4;color:#404040}
.ctd-mask{position:absolute;inset:0;background:rgba(0,0,0,.56);z-index:30}
.ctd-sheet{position:absolute;left:${tx(24)}px;right:${tx(24)}px;bottom:${tx(24)}px;z-index:31;background:#fff;color:#000;border-radius:24px;max-height:74%;overflow:auto;padding:8px ${tx(32)}px 22px}
.ctd-sheet .hd{display:flex;align-items:center;justify-content:space-between;padding:8px 0}
.ctd-sheet .hd b{font:700 19px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-sheet .hd button{border:0;background:none;width:44px;height:44px;color:#000}
.ctd-srow{display:flex;align-items:center;gap:10px;min-height:${tx(120)}px;margin-top:${tx(12)}px;padding:0 ${tx(24)}px;background:#E6E6E6;border-radius:${tx(24)}px}
.ctd-srow .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:3px}
.ctd-srow .tx b{font:400 15px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-srow .tx span{color:#6B6B6B;font:400 12px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-srow .danger{color:#D0323B}
.ctd-srow button.sw{width:51px;height:31px;border:0;border-radius:16px;background:#E4E4E4;position:relative;flex:none}
.ctd-srow button.sw.on{background:#000}
.ctd-srow button.sw i{position:absolute;top:2px;left:2px;width:27px;height:27px;border-radius:50%;background:#fff}
.ctd-srow button.sw.on i{left:22px}
.ctd-lab{display:block;margin:14px 0 6px;color:#6B6B6B;font:500 12px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-foot2{display:block;margin-top:10px;color:#6B6B6B;font:400 12px/1.6 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-stage{color:#0B7A57;font:400 12px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-stats{display:flex;flex-wrap:wrap;gap:3px 10px;padding:4px 0 10px;color:#6B6B6B;font:400 12px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-stats .warn{color:#96610A}.ctd-stats .ok{color:#0B7A57}
.ctd-fchips{display:flex;flex-wrap:wrap;gap:8px;padding-bottom:4px}
.ctd-fchips button{border:0;padding:6px 14px;border-radius:999px;background:#E6E6E6;color:#6B6B6B;font:400 12px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-fchips button.on{background:#000;color:#F3F4F4;font-weight:600}
.ctd-cli{display:flex;gap:12px;padding:14px 0;border-top:1px solid #E8E8E8;align-items:flex-start}
.ctd-cli.first{border-top:0}
.ctd-ava{width:36px;height:36px;border-radius:50%;background:#E6E6E6;color:#6B6B6B;display:flex;align-items:center;justify-content:center;flex:none;font:400 12px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-cli .tx{flex:1;min-width:0;display:flex;flex-direction:column;gap:4px}
.ctd-cli .tx b{font:600 15px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-cli .tx span{color:#6B6B6B;font:400 12px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-call{width:44px;height:44px;border:0;background:none;color:#000;flex:none}
.ctd-right{text-align:right;font:400 12px/1.4 -apple-system,BlinkMacSystemFont,sans-serif;color:#6B6B6B}
.ctd-right .ok{color:#0B7A57}.ctd-right .warn{color:#96610A}
.ctd-entry{display:flex;align-items:center;gap:10px;margin-top:12px;padding-top:14px;border-top:1px solid #E8E8E8;width:100%;border-left:0;border-right:0;border-bottom:0;background:none;text-align:left;color:#000}
.ctd-entry.dis{color:#6B6B6B}
.ctd-rules h4{margin:16px 0 8px;font:600 17px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-rules h4:first-child{margin-top:0}
.ctd-rules p{margin:0 0 8px;color:#404040;font:400 15px/1.7 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-dialog{position:absolute;left:36px;right:36px;top:50%;transform:translateY(-50%);z-index:31;background:#fff;color:#000;border-radius:14px;text-align:center;overflow:hidden}
.ctd-dialog .bd{padding:22px 16px 16px}
.ctd-dialog b{display:block;font:600 17px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.ctd-dialog p{margin:8px 0 0;color:#404040;font:400 15px/1.5 -apple-system,BlinkMacSystemFont,sans-serif;white-space:pre-line}
.ctd-dialog .acts{display:flex;border-top:1px solid #E8E8E8}
.ctd-dialog .acts button{flex:1;height:48px;border:0;background:#fff;font:400 17px/1 -apple-system,BlinkMacSystemFont,sans-serif;color:#000}
.ctd-dialog .acts button+button{border-left:1px solid #E8E8E8;color:#D0323B;font-weight:600}
.ctd-scroll .tail{height:150px}
`;
    document.head.appendChild(st);
  }

  const QA = [
    ['merchant', '商家', '<path d="M9 8a3 3 0 0 1 6 0M4 8h16v9.2a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2z" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'],
    ['customer', '报名参与者', '<path d="M21 20c0-1.74-1.67-3.22-4-3.77M15 20c0-2.21-2.69-4-6-4s-6 1.79-6 4M15 13a4 4 0 1 0 0-8M9 13a4 4 0 1 0 0-8 4 4 0 0 0 0 8" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>'],
    ['groupcode', '团码', '<path d="M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h3v3h-3zM19 14h2v2h-2zM14 19h2v2h-2zM18 18h3v3h-3z" stroke="currentColor" stroke-width="1.6"/>'],
    ['more', '更多', '<circle cx="6" cy="12" r="1.2" fill="currentColor"/><circle cx="12" cy="12" r="1.2" fill="currentColor"/><circle cx="18" cy="12" r="1.2" fill="currentColor"/>'],
  ];
  const svg = (d, n) => `<svg width="${n || 26}" height="${n || 26}" viewBox="0 0 24 24" fill="none" aria-hidden="true">${d}</svg>`;
  const RULES = [
    ['退出俱乐部', ['主理人不能直接退出。要先在成员治理里转让主理人，或解散俱乐部。', '退出会一并终止会籍。会一并处理未到期的会籍：列出已取消的期数、被拦下的账单、待审条数与不可退条数，并告诉你打款是否已完成。', '群聊清理与退出一起完成。群聊权限没清理干净就不会退出，不会出现「退了但群还在」。']],
    ['退出队伍', ['最后一人退出 = 队伍解散。同时关闭队伍群聊。', '队长退出会自动移交。移交给最早加入的其他在队成员，并通知他已成为队长。', '不在队里就退不了。只有当前在队的成员能退出。']],
    ['退出以后的钱', ['已核销不退。已核销的报名不可退款；自由探索是唯一例外，需人工核实，请联系客服。', '过了时点不退。城市定向按集合时间、自由探索按主题有效期、活动按开始时间，各有一个截止时点。', '进了履约窗不退。已进入履约窗的报名不可退款。', '算不出来 ≠ 不该退。退款截止时间缺失时转人工核实，不由系统自行决定。']],
    ['暂停一个节点', ['原因和预计恢复时间都必填。两个都要填，否则提交不了。', '必须绑一个已批准的备用方案。不能直接指定备用节点。', '暂停期间这一站停摆。玩家提交不了，商家也核验不了。', '暂停只影响本站。不改变已发放的权益，也不动已经完成的提交。', '「保底完成」是自动的。节点暂停并绑好备用方案后，玩家到达备用节点会自动记为保底完成', '恢复要过两个服务窗。活动服务窗和节点服务窗都得在窗内才恢复得了。']],
    ['取消一整场', ['会下架本场、处理退款并终止候补。取消原因 2–255 字必填，会随通知一起发给已报名的人。']],
  ];
  const CUSTOMERS = [
    { name: '林夏', time: '8月9日 19:00', phone: '138****5621', call: true, status: '已核销', code: 'ok', verify: '核销 14:08', bucket: 'verified' },
    { name: '阿柚', time: '8月9日 19:00', phone: '139****0218', call: true, status: '待核销', code: 'warn', verify: '', bucket: 'pending' },
    { name: '周一一', time: '8月9日 19:00', phone: '无号码查看权限', call: false, status: '已接洽', code: 'warn', verify: '', bucket: 'contacted' },
  ];

  function profile(state) {
    const p = {
      status: 'running', text: '进行中', dot: 'run', primary: '结束活动', go: { state: 'end-confirm' },
      verify: true, reject: false, sessions: true, cover: true, logo: true, director: true,
      tools: true, ops: true, board: true, recap: false, hint: '', fail: '', hold: false,
      pay: false, generic: false, fallback: false, unknown: '', emptyStations: false,
      overlay: null, page: null,
    };
    const set = (o) => Object.assign(p, o);
    if (state === 'reviewing') set({ status: 'reviewing', text: '审核中', dot: 'wait', primary: '等待审核中', go: null, verify: false, sessions: false, director: false, tools: false, ops: false, board: false });
    else if (state === 'rejected') set({ status: 'rejected', text: '未通过', dot: 'bad', primary: '修改并重新提交', go: { push: 'club-edit' }, verify: false, reject: true, director: false, tools: false, ops: false, board: false });
    else if (state === 'confirmed') set({ status: 'confirmed', text: '已确认', dot: '', primary: '开始准备', go: { state: 'preparing' }, verify: false, director: false, tools: false, ops: false, board: false });
    else if (state === 'preparing' || state === 'preparing-hold') set({ status: 'preparing', text: '准备中', dot: 'wait', primary: '开始活动', go: { state: 'normal' }, verify: false, tools: true, ops: true, board: false, hold: state === 'preparing-hold', fail: state === 'preparing-hold' ? '没能开始，请刷新后重试' : '' });
    else if (state === 'selfrun' || state === 'more-self') set({ status: 'selfrun', text: '进行中', dot: 'run', primary: '去核销', go: {}, overlay: state === 'more-self' ? 'more-self' : null });
    else if (state === 'ended') set({ status: 'ended', text: '已结束', dot: '', primary: '查看结算报告', go: { push: 'club-settlement' }, verify: false, sessions: false, tools: false, ops: false, board: false, recap: true });
    else if (state === 'ended-empty') set({ status: 'ended', text: '已结束', dot: '', primary: '查看结算报告', go: { push: 'club-settlement' }, verify: false, sessions: false, tools: false, ops: false, board: false, recap: 'empty' });
    else if (state === 'cancelled') set({ status: 'ended', text: '已取消', dot: '', primary: '查看结算报告', go: { push: 'club-settlement' }, verify: false, sessions: false, tools: false, ops: false, board: false, recap: 'empty' });
    else if (state === 'nocover') set({ cover: false, logo: false });
    else if (state === 'no-session') set({ status: 'confirmed', text: '已确认', dot: '', primary: '去开场', go: { push: 'club-event-ops' }, verify: false, sessions: false, director: false, tools: false, ops: false, board: false, hint: '暂无场次' });
    else if (state === 'multi' || state === 'session-pick') set({ status: 'confirmed', text: '已确认', dot: '', primary: '去选一场', go: { state: 'session-pick' }, verify: false, director: false, tools: false, ops: false, board: false, overlay: state === 'session-pick' ? 'session-pick' : null });
    else if (state === 'director-loading') set({ directorLoad: 'loading', tools: false, ops: false, board: false });
    else if (state === 'director-error') set({ directorLoad: 'business-error', tools: false, ops: false, board: false });
    else if (state === 'director-net') set({ directorLoad: 'network-error', tools: false, ops: false, board: false });
    else if (state === 'director-empty') set({ directorLoad: 'empty', tools: false, ops: false, board: false });
    else if (state === 'director-unknown') set({ unknown: 'unknown' });
    else if (state === 'director-storage') set({ unknown: 'storage' });
    else if (state === 'board-empty') set({ board: 'empty' });
    else if (state === 'stations-empty') set({ emptyStations: true, tools: false, board: false });
    else if (state === 'generic') set({ generic: true });
    else if (state === 'fallback') set({ fallback: true });
    else if (state === 'pay-blocked') set({ pay: true });
    else if (['end-confirm', 'end-topic', 'more', 'more-pricing', 'more-denied', 'more-error', 'merchants', 'merchants-empty', 'customers', 'customers-empty', 'customers-blocked', 'rules', 'ops-time'].includes(state)) p.overlay = state;
    return p;
  }

  function rowList(list, surface) {
    return `<div class="ctd-rows ${surface || 'elev'}">${list.map((r) => `<div class="ctd-row"><div><b>${esc(r.title)}</b>${r.sub ? `<span>${esc(r.sub)}</span>` : ''}${(r.details || []).map((d) => `<small>${esc(d)}</small>`).join('')}</div>${r.value ? `<em class="${r.tone || ''}">${esc(r.value)}</em>` : ''}</div>`).join('')}</div>`;
  }
  function srow(title, sub, extra, on) {
    const attrs = on ? (on.push ? ` data-push="${on.push}"` : ` data-state="${on.state}"`) : '';
    return `<div class="ctd-srow"${attrs} role="button"><div class="tx"><b class="${extra || ''}">${esc(title)}</b>${sub ? `<span>${esc(sub)}</span>` : ''}</div>${I('chev', 16)}</div>`;
  }

  function sheet(title, close, inner) {
    return `<div class="ctd-mask" data-state="${close}"></div><div class="ctd-sheet" role="dialog" aria-label="${esc(title)}"><div class="hd"><b>${esc(title)}</b><button data-state="${close}" aria-label="关闭${esc(title)}">${I('xmark', 18)}</button></div>${inner}</div>`;
  }
  function dialog(title, body, cancel, ok, cancelTo, okTo) {
    const okAttr = okTo.push ? ` data-push="${okTo.push}"` : ` data-state="${okTo.state}"`;
    return `<div class="ctd-mask"></div><div class="ctd-dialog" role="dialog" aria-label="${esc(title)}"><div class="bd"><b>${esc(title)}</b><p>${esc(body)}</p></div><div class="acts"><button data-state="${cancelTo}">${esc(cancel)}</button><button${okAttr}>${esc(ok)}</button></div></div>`;
  }

  function overlayOf(state, p) {
    const back = p.status === 'selfrun' ? 'selfrun' : (state === 'session-pick' ? 'multi' : 'normal');
    if (state === 'end-confirm') return dialog('结束这场活动？', '结束后不能再核销、不能再改队伍与角色；已产生的结算事实会保留。此操作不可撤销。', '再想想', '结束活动', 'normal', { state: 'ended' });
    if (state === 'end-topic') return dialog('结束主题', `「${T.name}」\n停止售卖并把未核销的票原价退回。只是想让它不再露出的话，下架就够了。`, '再想想', '结束并退款', 'more', { state: 'ended' });
    if (state === 'more' || state === 'more-self' || state === 'more-pricing' || state === 'more-denied' || state === 'more-error') {
      const self = state === 'more-self';
      let body = srow('剧情与玩法', '', '', { push: 'club-topic-story' });
      if (self) body += srow('结束活动', '', '', { state: 'end-confirm' });
      body += srow('核销记录', '', '', { push: 'club-checkin' });
      body += srow('场次管理', '', '', { push: 'club-event-ops' });
      body += srow('退出与暂停规则', '', '', { state: 'rules' });
      if (state === 'more-denied') body += `<div class="ctd-gate" style="padding-top:24px"><b>暂时不能查看主题设置</b></div>`;
      else if (state === 'more-error') body += `<div class="ctd-gate" style="padding-top:24px"><b>主题设置获取失败</b><button data-state="more">重试</button></div>`;
      else {
        body += `<div class="ctd-srow" style="background:none;padding-left:0"><div class="tx"><b>${esc(T.name)}</b></div>${state === 'more-pricing' ? '<span class="ctd-stage">定价中 · 未开售</span>' : ''}</div>`;
        body += srow('编辑主题内容', '', '', { push: 'club-edit' });
        if (state === 'more-pricing') body += srow('确认终价', '', '', { push: 'club-edit' });
        body += `<span class="ctd-lab">开放商家对接</span><div class="ctd-srow"><div class="tx"><b>开放商家承接</b></div><button class="sw${TD.coop ? ' on' : ''}" data-td="toggle:coop" aria-label="开放商家承接" aria-pressed="${TD.coop}"><i></i></button></div>`;
        body += rowList([{ title: '第一章 · 外滩起点', value: '咖啡 · 1 家' }, { title: '第二章 · 霓虹段', value: '未开放' }], 'raised');
        body += `<span class="ctd-lab">在俱乐部页的展示</span><div class="ctd-srow"><div class="tx"><b>置顶在俱乐部主页</b></div><button class="sw${TD.pinned ? ' on' : ''}" data-td="toggle:pinned" aria-label="置顶在俱乐部主页" aria-pressed="${TD.pinned}"><i></i></button></div>`;
        body += `<div class="ctd-srow"><div class="tx"><b>只对成员可见</b></div><button class="sw${TD.member ? ' on' : ''}" data-td="toggle:member" aria-label="只对成员可见" aria-pressed="${TD.member}"><i></i></button></div>`;
        body += `<div class="ctd-srow" data-state="end-topic" role="button"><div class="tx"><b class="danger">结束主题</b><span>未核销票原价退回</span></div>${I('chev', 16)}</div><span class="ctd-foot2">已核销订单转平台处理</span>`;
      }
      return sheet('更多', self ? 'selfrun' : 'normal', body);
    }
    if (state === 'merchants' || state === 'merchants-empty') {
      const inner = state === 'merchants-empty'
        ? `<div class="ctd-gate" style="padding-top:28px"><b>这个主题还没有承接商家</b></div>`
        : `<div class="ctd-cli first"><div class="ctd-ava">巷</div><div class="tx"><b>巷屿咖啡</b><span>和平饭店门廊</span><span>138****2201</span></div><button class="ctd-call" data-td="copy:138****2201" aria-label="复制 巷屿咖啡 的手机号">${I('info', 16)}</button></div>
           <div class="ctd-cli"><div class="ctd-ava">和</div><div class="tx"><b>和平饭店</b><span>外滩观景平台</span><span>未确认，暂无联系方式</span></div></div>`;
      return sheet('商家', 'normal', inner);
    }
    if (state === 'customers' || state === 'customers-empty' || state === 'customers-blocked') {
      const chips = [['', '全部'], ['pending', '待核销'], ['contacted', '已接洽'], ['verified', '已核销']];
      const rows = CUSTOMERS.filter((c) => !TD.filter || c.bucket === TD.filter);
      let inner = `<div class="ctd-stats"><span>已售 24</span><span class="warn">待核销 11</span><span class="ok">已核销 13</span></div><div class="ctd-fchips">${chips.map(([v, l]) => `<button class="${TD.filter === v ? 'on' : ''}" data-td="filter:${v}" aria-label="只看${l}">${l}</button>`).join('')}</div>`;
      if (state === 'customers-empty' || !rows.length) inner += `<div class="ctd-gate" style="padding-top:20px"><b>${TD.filter ? '这一档还没有人' : '还没有人报名'}</b>${TD.filter ? '<span style="color:#6B6B6B;font-size:12px">换个筛选试试</span>' : ''}</div>`;
      else inner += rows.map((c, i) => `<div class="ctd-cli ${i ? '' : 'first'}"><div class="ctd-ava">${esc(c.name.slice(0, 1))}</div><div class="tx"><b>${esc(c.name)}</b><span>${esc(c.time)}</span><span>${esc(c.phone)}</span></div>${c.call ? `<button class="ctd-call" data-td="call:${esc(c.phone)}" aria-label="拨打 ${esc(c.name)} 的电话">${I('phone', 18)}</button>` : ''}<div class="ctd-right"><div class="${c.code}">${esc(c.status)}</div>${c.verify ? `<div>${esc(c.verify)}</div>` : ''}</div></div>`).join('');
      if (state === 'customers-blocked') inner += `<div class="ctd-entry dis"><div class="tx"><b>定向广播</b><span>本场还没有可送达的玩家。等玩家报名进场后，这里才能发送。</span></div></div>`;
      else inner += `<button class="ctd-entry"><div class="tx"><b>定向广播</b></div>${I('chev', 14)}</button>`;
      inner += `<span class="ctd-lab">按参与日期 · 报名人数</span><div class="ctd-cli first"><div class="tx"><b>2026-08-09</b></div><div class="ctd-right">8 人</div></div><div class="ctd-cli"><div class="tx"><b>2026-08-10</b></div><div class="ctd-right">0 人</div></div>`;
      return sheet('报名参与者', 'normal', inner);
    }
    if (state === 'rules') {
      const inner = `<div class="ctd-rules">${RULES.map(([h, ps]) => `<h4>${esc(h)}</h4>${ps.map((t) => `<p>${esc(t)}</p>`).join('')}`).join('')}</div>`;
      return sheet('退出与暂停规则', 'normal', inner);
    }
    if (state === 'ops-time') {
      return sheet('修改集合时间', 'normal', `<span class="ctd-lab">集合日期</span><div class="ctd-srow"><div class="tx"><b>8月9日</b></div></div><span class="ctd-lab">集合时间</span><div class="ctd-srow"><div class="tx"><b>19:00</b></div></div><div style="display:flex;gap:8px;margin-top:16px"><button class="ctd-pill" style="flex:1;justify-content:center;color:#000" data-state="normal">取消</button><button class="ctd-cta" style="flex:1;margin:0;width:auto" data-state="normal">保存</button></div>`);
    }
    if (state === 'session-pick') {
      const inner = SESS.map((s) => srow(s.when, s.who, '', { push: 'club-event-ops' })).join('');
      return sheet('选择场次', 'multi', inner);
    }
    return '';
  }

  function pageBody(p) {
    const qaState = p.overlay === 'more-self' || p.status === 'selfrun' ? 'more-self' : 'more';
    let html = `<div class="ctd-head${p.cover ? '' : ' nocover'}">`;
    if (p.cover) html += `<div class="ctd-cover"><img src="${T.cover}" alt=""><i></i></div>`;
    if (p.logo) html += `<div class="ctd-logo" role="img" aria-label="承接商家"><img src="${B.img ? B.img('mer1.jpg') : 'assets/mer1.jpg'}" alt=""></div>`;
    html += `<div class="ctd-status" role="status" aria-label="活动状态 ${esc(p.text)}"><b class="${p.dot}"></b>${esc(p.text)}</div>`;
    html += `<h2 class="ctd-name">${esc(T.name)}</h2>`;
    html += `<div class="ctd-meta"><span>${I('calendar', 14)}${esc(T.dateRange)}</span>${T.verifyMode ? `<span>${I('clock', 14)}${esc(T.verifyMode)}</span>` : ''}</div>`;
    const chips = ['经典定向'];
    if (p.director && p.status !== 'reviewing') chips.push('本场 24 人');
    html += `<div class="ctd-chips">${chips.map((c) => `<span class="ctd-chip">${esc(c)}</span>`).join('')}</div>`;
    html += `<div class="ctd-qa" role="navigation" aria-label="活动快捷入口">${QA.map(([k, label, d]) => {
      const dest = k === 'merchant' ? 'merchants' : k === 'customer' ? 'customers' : k === 'more' ? qaState : '';
      const attr = k === 'groupcode' ? ' data-push="club-group-code"' : ` data-state="${dest}"`;
      return `<button${attr} aria-label="${label}"><i>${svg(d)}</i><em>${label}</em></button>`;
    }).join('')}</div></div>`;

    if (p.reject) html += `<div class="ctd-sec"><div class="ctd-reject" role="alert"><b>未通过原因</b><p>第二章的集合点位于施工区域，请更换到可安全聚集的地点后重新提交。</p></div></div>`;

    const hideMid = p.director && p.status === 'ended';
    if (!hideMid) {
      if (p.verify) {
        html += `<div class="ctd-sec"><h3>核销<button data-push="club-checkin" aria-label="打开核销台账">台账 ${I('chev', 13)}</button></h3><div class="ctd-metrics"><div class="ctd-metric"><b>13</b><span>待核销</span></div><div class="ctd-metric"><b>11</b><span>我已核销</span></div><div class="ctd-metric"><b>24</b><span>本场总人数</span></div></div></div>`;
      }
      html += `<div class="ctd-sec"><h3>主题</h3><div class="ctd-topic" data-push="club-topic-story" role="button" aria-label="打开剧情与玩法">${p.cover ? `<img src="${T.cover}" alt="">` : ''}<div class="bd"><strong>${esc(T.name)}</strong><div class="sub">${esc(T.structure)}</div><div class="ctd-soft"><span class="ok">剧情已写</span></div><div class="more">打开剧情与玩法 ${I('chev', 13)}</div></div></div></div>`;
      if (p.sessions) {
        html += `<div class="ctd-sec"><h3>接下来<button data-push="club-event-ops" aria-label="管理场次">管理场次 ${I('chev', 13)}</button></h3><div class="ctd-next">${SESS.map((s) => `<div class="row"><i class="dot"></i><div><b>${esc(s.when)}</b><span class="who">${esc(s.who)}</span><span class="eta">${esc(s.eta)}</span></div></div>`).join('')}</div></div>`;
      }
    }

    if (p.director) {
      if (p.directorLoad === 'loading') html += `<div class="ctd-sk" style="padding-top:12px"><i></i><i style="width:70%"></i><i></i><i style="width:50%"></i></div>`;
      else if (p.directorLoad === 'business-error') html += `<div class="ctd-gate" style="padding-top:24px"><b>导演台读取失败</b><span style="color:#6B6B6B">活动导演台暂时无法打开</span><button data-state="normal">重新加载</button></div>`;
      else if (p.directorLoad === 'network-error') html += `<div class="ctd-gate" style="padding-top:24px"><b>网络连接失败</b><span style="color:#6B6B6B">活动导演台暂时无法打开</span><button data-state="normal">重新连接</button></div>`;
      else if (p.directorLoad === 'empty') html += `<div class="ctd-gate" style="padding-top:24px"><b>还没有可管理的活动局</b><span style="color:#6B6B6B">先从俱乐部管理区开一场，再进入导演台。</span></div>`;
      else {
        if (p.unknown === 'unknown') html += `<div class="ctd-unk"><b>结果待确认</b><p>结果待确认，确认前暂停所有操作</p><div class="acts"><button class="ctd-pill" data-toast="将查回上次结束结果，不结束新一轮">确认结果</button><button class="ctd-pill">重试原操作</button></div></div>`;
        if (p.unknown === 'storage') html += `<div class="ctd-unk"><b>无法安全提交</b><p>无法安全保存本次操作，请检查小程序存储后重试</p></div>`;
      }
    }
    if (p.ops && p.status !== 'ended') html += `<div class="ctd-ops"><div><span>集合时间</span><b>8月9日 19:00</b></div><button data-state="ops-time" aria-label="修改集合时间">修改</button></div>`;
    if (p.generic) html += `<div class="ctd-card"><span class="h">通用玩法现场运营</span><div class="ctd-note" style="padding:8px 0">进行中 · 线上判定</div><div class="ctd-note" style="padding:0">队伍 1 · 队伍 2（已退出）</div><div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;margin-top:12px"><button class="ctd-pill" style="justify-content:center;color:#000">暂停本局 ${I('chev', 12)}</button><button class="ctd-pill" style="justify-content:center;color:#000">核验到达凭证 ${I('chev', 12)}</button></div></div>`;
    if (p.fallback) html += `<div class="ctd-card"><span class="h">默认结局收尾</span><div class="ctd-note" style="padding:8px 0 12px">本场可用默认结局收尾，需填写原因并确认</div><button class="ctd-pill">填写收尾原因</button></div>`;
    if (p.status === 'preparing') {
      const cap = p.hold ? '还不能开始：待商家接受' : '';
      html += `<div class="ctd-ready"><div class="tt">准备总览</div><div class="st">节点状态</div><div class="ss">6/7 站就绪</div>${rowList([{ title: '和平饭店门廊', value: '就绪', tone: 'ok' }, { title: '外滩观景平台', value: '进行中', tone: 'ok' }, { title: '外白渡桥', value: '已暂停', tone: 'warn' }])}<div class="st">队伍进度</div><div class="ss">准备中</div>${rowList([{ title: '霓虹一队', sub: '4/7 节点', value: '进行中' }, { title: '夜航小分队', sub: '2/7 节点', value: '未出发', details: ['卡点节点：待确认', '提示层级：待确认', '最近有效事件：待确认'] }])}${cap ? `<div class="ss" style="color:#96610A;text-align:center">${esc(cap)}</div>` : ''}</div>`;
      if (p.hold) html += `<div class="ctd-hold">${srow('联系商家', '', '', { state: 'merchants' })}</div>`;
    }
    if (p.emptyStations) html += `<div class="ctd-gate" style="padding-top:12px"><b>开始准备后显示节点状态</b></div>`;
    if (p.tools && !p.directorLoad) html += `<div class="ctd-note">玩家进度与发放状态保持不变</div><div class="ctd-tools"><button class="ctd-pill">手动解锁章节</button><button class="ctd-pill">队伍进度</button><button class="ctd-pill">角色分配</button><button class="ctd-pill">现场事件</button></div>`;
    if (p.board && p.status !== 'ended' && !p.directorLoad) {
      html += `<div class="ctd-recaphead"><span style="margin-right:auto;font:700 17px/1.3 -apple-system,BlinkMacSystemFont,sans-serif">排行榜</span><button class="ctd-pill" data-td="board">${TD.board ? '隐藏榜单' : '显示榜单'}</button></div>`;
      if (p.board === 'empty' || !TD.board) html += `<div class="ctd-gate" style="padding-top:8px"><b>暂无榜单记录</b></div>`;
      else html += `<div style="padding:0 ${tx(32)}px">${rowList([{ title: '霓虹一队', value: '6/7' }, { title: '夜航小分队', value: '5/7' }])}</div>`;
    }
    if (p.recap === true) {
      html += `<div class="ctd-recaphead"><button class="ctd-pill" data-td="board">${TD.board ? '隐藏榜单' : '显示榜单'}</button><button class="ctd-pill" data-toast="复盘数据已复制">复制复盘数据</button></div><div class="ctd-ready"><div class="tt">活动复盘</div><div class="st">节点完成</div>${rowList([{ title: '和平饭店门廊', sub: '到达 24 人 · 完成 24' }, { title: '外滩观景平台', sub: '到达 22 人 · 完成 20 · 兜底 1' }])}<div class="st">榜单</div>${TD.board ? rowList([{ title: '霓虹一队', value: '6/7' }]) : `<div class="ctd-gate" style="padding-top:0"><b>暂无榜单记录</b></div>`}</div>`;
    } else if (p.recap === 'empty') html += `<div class="ctd-note">复盘尚未生成</div>`;
    if (p.hint) html += `<div class="ctd-note">${esc(p.hint)}</div>`;
    if (p.pay) html += `<div class="ctd-note">这个主题暂不能在线收款，玩家无法在线报名付费场次</div>`;
    html += `<div class="tail"></div>`;
    return html;
  }

  function foot(p) {
    const go = p.go;
    let attr = ' disabled';
    if (go && go.push) attr = ` data-push="${go.push}"`;
    else if (go && go.state) attr = ` data-state="${go.state}"`;
    else if (go) attr = '';
    return `<div class="ctd-foot"><button class="note" data-state="rules" aria-label="查看退出与暂停规则">${I('info', 14)}退出与暂停规则 ${I('chev', 12)}</button>${p.fail ? `<span class="err">${esc(p.fail)}</span>` : ''}${p.primary ? `<button class="ctd-cta"${attr} aria-label="${esc(p.primary)}">${esc(p.primary)}</button>` : ''}</div>`;
  }

  const GATE = {
    loading: null,
    error: ['活动无法打开', '重新加载', 'normal'],
    'missing-param': ['链接已失效', '返回', 'back'],
  };

  P.page({
    id: 'club-topic-detail', title: '活动详情', area: '俱乐部 · 主理人', route: '/pages/club/topic-detail/index',
    large: false,
    states: ['normal', 'reviewing', 'rejected', 'confirmed', 'preparing', 'preparing-hold', 'selfrun', 'ended', 'ended-empty', 'cancelled', 'nocover', 'loading', 'error', 'missing-param', 'no-session', 'multi', 'session-pick', 'director-loading', 'director-error', 'director-net', 'director-empty', 'director-unknown', 'director-storage', 'board-empty', 'stations-empty', 'generic', 'fallback', 'pay-blocked', 'end-confirm', 'end-topic', 'more', 'more-self', 'more-pricing', 'more-denied', 'more-error', 'merchants', 'merchants-empty', 'customers', 'customers-empty', 'customers-blocked', 'rules', 'ops-time'],
    refs: { normal: 'F56-club-topic-detail-running' },
    nav: () => ({ title: '', clear: true }),
    render: ({ state }) => {
      if (state === 'loading') return `<div class="ctd-scroll"><div class="ctd-sk"><i class="hero"></i><i style="width:62%"></i><i style="width:40%"></i><i style="height:88px"></i><p>正在加载活动详情</p></div></div>`;
      if (state === 'error' || state === 'missing-param') {
        const [title, cta, to] = GATE[state];
        const attr = to === 'back' ? ' data-back' : ` data-state="${to}"`;
        return `<div class="ctd-scroll"><div class="ctd-gate">${I(state === 'error' ? 'warn' : 'tray', 36)}<b>${title}</b><button${attr}>${cta}</button></div></div>`;
      }
      const p = profile(state);
      return `<div class="ctd-scroll">${pageBody(p)}</div>${foot(p)}${p.overlay ? overlayOf(p.overlay, p) : ''}`;
    },
    bind(el, ctx) {
      el.querySelectorAll('[data-td]').forEach((node) => {
        node.addEventListener('click', (ev) => {
          ev.stopPropagation();
          const raw = node.getAttribute('data-td') || '';
          const i = raw.indexOf(':');
          const op = i < 0 ? raw : raw.slice(0, i);
          const arg = i < 0 ? '' : raw.slice(i + 1);
          if (op === 'toggle') { TD[arg] = !TD[arg]; P.nav.setState(ctx.state); }
          else if (op === 'filter') { TD.filter = arg; P.nav.setState('customers'); }
          else if (op === 'copy') P.toast('手机号已复制');
          else if (op === 'call') P.toast('拨号未完成，请重试');
          else if (op === 'board') { TD.board = !TD.board; P.nav.setState(ctx.state); }
        });
      });
    },
  });
  /* 剧情与玩法。俱乐部/玩家是 theme-dark；商家查看者才是 theme-merchant。 */
  const stx = (r) => Math.round(r * 402 / 750);
  const STORY = '1937 年的夏夜，外滩的霓虹第一次熄灭。你在和平饭店门廊捡到一张褪色的船票，背面写着一行字：「灯亮之前，去江边找第七个人。」门童说这张票属于一位再也没回来的摄影师，他的相机还挂在观景平台的栏杆上。沿着他留下的胶片，你要在今晚把外滩的光一盏盏找回来。';
  const CHAPTERS = [
    { title: '第一章 · 外滩起点', meta: '40min · 2 站', story: STORY, stops: [
      { seq: 1, time: '10:00-22:00', name: '和平饭店门廊', address: '中山东一路 20 号', walk: '', cover: '' },
      { seq: 2, time: '10:00-22:00', name: '外滩观景平台', address: '中山东一路 · 近南京东路', walk: '3min 步行', cover: '' },
    ], plays: [
      { title: '褪色的船票', badge: '文字作答', meta: '第 1 站 和平饭店门廊 · 10 分钟 · 难度2', hasAnswer: true, cover: 'assets/fe-night.jpg' },
      { title: '栏杆上的相机', badge: '拍照打卡 · 无答案', meta: '第 2 站 外滩观景平台 · 8 分钟', hasAnswer: false, cover: 'assets/city-camera.jpg' },
    ] },
    { title: '第二章 · 霓虹段', meta: '1h · 2 站', story: '', stops: [
      { seq: 3, time: '10:00-22:00', name: '外白渡桥', address: '', walk: '', cover: '' },
      { seq: 4, time: '10:00-22:00', name: '上海大厦', address: '北苏州路 20 号', walk: '6min 步行', cover: '' },
    ], plays: [] },
    { title: '第三章 · 江边终点', meta: '未开放 · 待招商', story: '', stops: [], plays: [] },
  ];
  const TS = { chapter: 0, expanded: false };
  if (typeof document !== 'undefined' && !document.getElementById('cts-css')) {
    const st = document.createElement('style');
    st.id = 'cts-css';
    st.textContent = `
.screen[data-page="club-topic-story"]{--bg:#000;--fg:#F8F8F8;--fg2:#C7C7C7;--fg3:#A8A8A8;--raised:#2A2A2C;--strong:#3B3B3D;--line:rgba(255,255,255,.16);--chip:#4D4D4D;--on:#F8F8F8;--onfg:#0A0A0A;background:var(--bg);color:var(--fg)}
.screen[data-page="club-topic-story"]>.amb{display:none}
.screen[data-page="club-topic-story"]>.nav{color:var(--fg);background:var(--bg)}
.screen[data-page="club-topic-story"]>.nav::before,.screen[data-page="club-topic-story"].scrolled>.nav::before{background:var(--bg)!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important;-webkit-mask-image:none!important;mask-image:none!important}
.screen[data-page="club-topic-story"].scrolled>.nav::after{display:none!important}
.screen[data-page="club-topic-story"]>.nav .glass-btn{color:var(--fg)!important;background:transparent!important;border:0!important;box-shadow:none!important;backdrop-filter:none!important;-webkit-backdrop-filter:none!important}
.screen.cts-merchant{--bg:#F3F4F4;--fg:#000;--fg2:#404040;--fg3:#6B6B6B;--raised:#E6E6E6;--strong:#E4E4E4;--line:#DBDBDB;--chip:#fff;--on:#000;--onfg:#fff}
.phone:has(#stack>.screen.cts-merchant:last-child) .status{color:#000}
.cts{padding:0 ${stx(32)}px 48px}
.cts-tabs{display:flex;height:${stx(88)}px;margin:0 0 6px}
.cts-tabs button{position:relative;flex:1;border:0;background:none;color:var(--fg3);font:600 15px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-tabs button.on{color:var(--fg);font-weight:700}
.cts-tabs button.on::after{content:"";position:absolute;left:50%;bottom:0;width:${stx(72)}px;height:3px;border-radius:2px;background:var(--fg);transform:translateX(-50%)}
.cts-aigc{margin:8px 0 0}
.cts-aigc span{display:inline-flex;padding:4px 10px;border-radius:999px;border:1px solid var(--line);color:var(--fg3);font:500 12px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-ch{padding:${stx(40)}px 0 ${stx(24)}px}
.cts-ch b{display:block;font:700 19px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-ch span{display:block;margin-top:6px;color:var(--fg3);font:400 13px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-stops{position:relative}
.cts-stop{position:relative;display:flex;gap:${stx(24)}px;align-items:flex-start;margin-bottom:${stx(24)}px}
.cts-stop:last-child{margin-bottom:0}
.cts-seq{flex:none;width:${stx(56)}px;height:${stx(56)}px;box-sizing:border-box;display:flex;align-items:center;justify-content:center;border:1px solid var(--line);border-radius:50%;background:var(--raised);font:500 13px/1 -apple-system,BlinkMacSystemFont,sans-serif;position:relative;z-index:1}
.cts-line{position:absolute;left:13px;top:14px;bottom:14px;width:2px;background:var(--line);border-radius:1px}
.cts-walk{position:relative;padding:6px 0 6px 46px;color:var(--fg3);font:500 12px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-card{flex:1;min-width:0;display:flex;gap:${stx(24)}px;padding:10px 12px 10px 10px;border-radius:${stx(24)}px;background:var(--raised)}
.cts-cover{flex:none;width:${stx(234)}px;height:${stx(160)}px;border-radius:${stx(16)}px;background:var(--strong);display:flex;align-items:center;justify-content:center;color:var(--fg3);overflow:hidden}
.cts-cover img{width:100%;height:100%;object-fit:cover}
.cts-card .tx{flex:1;min-width:0;min-height:81px;display:flex;flex-direction:column;gap:3px}
.cts-card .time{font:400 12px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-card .name{min-height:47px;font:700 17px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-card .addr{display:flex;gap:4px;align-items:flex-start;border:0;background:none;color:inherit;padding:0;text-align:left;font:400 12px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-empty{padding:28px 0;text-align:center;color:var(--fg3);font:400 15px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-chips{display:flex;gap:${stx(16)}px;overflow:auto;padding:${stx(28)}px 0}
.cts-chips button{flex:none;border:0;padding:8px ${stx(24)}px;border-radius:999px;background:var(--chip);color:var(--fg);font:400 13px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-chips button.on{background:var(--on);color:var(--onfg);font-weight:500}
.cts-sec{display:flex;align-items:center;gap:8px;margin-top:${stx(32)}px;padding-bottom:10px}
.cts-sec.play{margin-top:22px;padding-bottom:${stx(24)}px}
.cts-sec b{flex:1;font:700 17px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-sec span{color:var(--fg3);font:400 12px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-story{display:flex;flex-direction:column;gap:10px;padding:14px;border-radius:${stx(24)}px;background:var(--raised)}
.cts-story p{margin:0;color:var(--fg2);font:400 15px/1.6 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-story p.clamp{display:-webkit-box;-webkit-line-clamp:4;-webkit-box-orient:vertical;overflow:hidden}
.cts-story p.muted{color:var(--fg3)}
.cts-story button{border:0;background:none;color:var(--fg);padding:0;text-align:left;font:500 13px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-play{position:relative;height:${stx(496)}px;margin-bottom:${stx(24)}px;border-radius:${stx(32)}px;overflow:hidden;background:var(--strong)}
.cts-play img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.cts-play .scrim{position:absolute;inset:0;background:linear-gradient(180deg,rgba(0,0,0,0),rgba(0,0,0,.55) 55%,rgba(0,0,0,.92))}
.cts-play .badge,.cts-play .seq{position:absolute;top:14px;padding:5px 10px;border-radius:999px;background:rgba(0,0,0,.56);color:rgba(255,255,255,.96);font:600 12px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-play .badge{left:14px}
.cts-play .seq{right:14px;width:28px;height:28px;padding:0;display:flex;align-items:center;justify-content:center;font-weight:500}
.cts-play .foot{position:absolute;left:14px;right:14px;bottom:14px;display:flex;flex-direction:column;gap:12px}
.cts-play .foot b{color:rgba(255,255,255,.96);font:700 22px/1.25 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-play .foot .meta{color:rgba(255,255,255,.72);font:400 13px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-play .acts{display:flex;gap:10px}
.cts-play .acts button{flex:1;min-height:47px;border:0;border-radius:999px;font:600 17px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-play .ghost{background:rgba(255,255,255,.14);color:rgba(255,255,255,.96)}
.cts-play .solid{background:rgba(255,255,255,.96);color:#181818}
.cts-gate{padding:80px 8px 0;display:flex;flex-direction:column;align-items:center;text-align:center;gap:8px}
.cts-gate b{font:600 15px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-gate p{margin:0;color:var(--fg3);font:400 13px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-gate button{margin-top:8px;min-width:120px;height:44px;border:0;border-radius:12px;background:var(--on);color:var(--onfg);font:600 15px/1 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-sk{display:flex;flex-direction:column;gap:12px;padding-top:16px}
.cts-sk i{display:block;height:72px;border-radius:12px;background:var(--strong)}
.cts-mask{position:absolute;inset:0;background:rgba(0,0,0,.5);z-index:30}
.cts-sheet{position:absolute;left:13px;right:13px;bottom:13px;z-index:31;max-height:74%;overflow:auto;border-radius:24px;background:rgba(44,44,46,.98);color:#fff;padding:8px 17px 22px;box-shadow:inset 0 1px 0 rgba(255,255,255,.18),0 -12px 40px rgba(0,0,0,.55)}
.screen.cts-merchant .cts-sheet{background:#fff;color:#000;box-shadow:none}
.cts-sheet .hd{display:flex;align-items:center;justify-content:space-between}
.cts-sheet .hd b{font:700 19px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-sheet .hd button{border:0;background:none;color:inherit;width:44px;height:44px}
.cts-sheet .node{margin:0 0 12px;color:rgba(255,255,255,.62);font:400 12px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.screen.cts-merchant .cts-sheet .node{color:#6B6B6B}
.cts-sheet .lab{margin:0 0 6px;color:rgba(255,255,255,.62);font:500 12px/1.3 -apple-system,BlinkMacSystemFont,sans-serif}
.screen.cts-merchant .cts-sheet .lab{color:#6B6B6B}
.cts-sheet .blk{margin-bottom:12px;padding:13px 14px;border-radius:13px;background:#3A3A3C;font:400 15px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.screen.cts-merchant .cts-sheet .blk{background:#E6E6E6}
.cts-sheet .ans{font:700 19px/1.3 -apple-system,BlinkMacSystemFont,sans-serif;color:#22C55E}
.screen.cts-merchant .cts-sheet .ans{color:#0B7A57}
.cts-sheet .muted{color:rgba(255,255,255,.8)}
.cts-sheet .note{margin-top:8px;padding:10px 12px;border-radius:8px;background:rgba(213,131,0,.18);font:400 12px/1.5 -apple-system,BlinkMacSystemFont,sans-serif}
.screen.cts-merchant .cts-sheet .note{background:rgba(150,97,10,.12)}
.cts-sheet .wait{padding:20px 0;text-align:center;color:rgba(255,255,255,.62)}
.cts-ierr{display:flex;align-items:center;gap:10px;padding:8px 0 12px}
.cts-ierr .tx{flex:1;min-width:0}
.cts-ierr b{display:block;font:600 15px/1.35 -apple-system,BlinkMacSystemFont,sans-serif}
.cts-ierr span{display:block;margin-top:2px;color:rgba(255,255,255,.62);font:400 12px/1.4 -apple-system,BlinkMacSystemFont,sans-serif}
.screen.cts-merchant .cts-ierr span{color:#6B6B6B}
.cts-ierr button{flex:none;border:0;background:none;color:inherit;font:600 14px/1 -apple-system,BlinkMacSystemFont,sans-serif}
`;
    document.head.appendChild(st);
  }

  function stops(list) {
    return `<div class="cts-stops"><i class="cts-line"></i>${list.map((s) => `${s.walk ? `<div class="cts-walk">${esc(s.walk)}</div>` : ''}<div class="cts-stop"><div class="cts-seq">${s.seq}</div><div class="cts-card">${s.cover ? `<div class="cts-cover"><img src="${esc(s.cover)}" alt=""></div>` : `<div class="cts-cover" role="img" aria-label="${esc(s.name)} 暂无图片">${I('camera', 18)}</div>`}<div class="tx"><div class="time">${esc(s.time)}</div><div class="name">${esc(s.name)}</div>${s.address ? `<button class="addr" aria-label="在地图中打开 ${esc(s.address)}">${I('pin', 13)}<span>${esc(s.address)}</span></button>` : `<div class="addr">${I('pin', 13)}<span>未填写地址</span></div>`}</div></div></div>`).join('')}</div>`;
  }
  function route(chapters) {
    if (!chapters.length) return `<div class="cts-empty">暂无路线</div>`;
    return chapters.map((c) => `<div class="cts-ch"><b>${esc(c.title)}</b><span>${esc(c.meta)}</span></div>${c.stops.length ? stops(c.stops) : `<div class="cts-empty">这一章还没有节点</div>`}`).join('');
  }
  function play(chapters, index) {
    const ch = chapters[index];
    if (!ch) return `<div class="cts-empty">暂无路线</div>`;
    const chips = `<div class="cts-chips">${chapters.map((c, i) => `<button class="${i === index ? 'on' : ''}" data-td="ch:${i}" aria-label="切换到${esc(c.title)}">${esc(c.title)}</button>`).join('')}</div>`;
    const story = `<div class="cts-sec"><b>本章剧情</b><span>${esc(ch.title)}</span></div><div class="cts-story">${ch.story ? `<p class="${TS.expanded ? '' : 'clamp'}">${esc(ch.story)}</p><button data-td="expand" aria-label="${TS.expanded ? '收起本章剧情' : '展开本章剧情全文'}">${TS.expanded ? '收起 ▴' : '展开全文 ▾'}</button>` : `<p class="muted">这一章还没有写剧情。</p>`}</div>`;
    const head = `<div class="cts-sec play"><b>本章玩法</b><span>${ch.plays.length} 个</span></div>`;
    const cards = ch.plays.length ? ch.plays.map((p, i) => `<div class="cts-play">${p.cover ? `<img src="${esc(p.cover)}" alt="">` : ''}<i class="scrim"></i><span class="badge">${esc(p.badge)}</span><span class="seq">${i + 1}</span><div class="foot"><b>${esc(p.title)}</b><div class="meta">${esc(p.meta)}</div><div class="acts"><button class="${p.hasAnswer ? 'ghost' : 'solid'}" data-push="template-detail" aria-label="查看${esc(p.title)}的模板介绍">看看模板</button>${p.hasAnswer ? `<button class="solid" data-state="answer" aria-label="查看${esc(p.title)}的答案">查看答案</button>` : ''}</div></div></div>`).join('') : `<div class="cts-empty">这一章还没有玩法</div>`;
    return chips + story + head + cards;
  }
  function answerSheet(kind, close) {
    let body = `<div class="node">褪色的船票</div>`;
    if (kind === 'loading') body += `<div class="wait">正在取答案…</div>`;
    else if (kind === 'error' || kind === 'net') body += `<div class="cts-ierr">${I('info', 18)}<div class="tx"><b>答案没取到</b><span>${kind === 'net' ? '网络异常，请重试' : '答案暂时取不到，请稍后再试'}</span></div><button data-state="answer">重试</button></div>`;
    else if (kind === 'blank') body += `<div class="lab">答案</div><div class="blk"><div class="ans">这道题没有配答案</div></div><div class="note">答案只给主办方和这一站的接待方看，用于现场判定玩家能否通过。玩家端看不到这一段。</div>`;
    else body += `<div class="lab">题面</div><div class="blk">船票背面的日期，对应门廊哪一块铜牌？</div><div class="lab">答案</div><div class="blk"><div class="ans">1929</div></div><div class="lab">提示</div><div class="blk">1 · 看门廊左侧的铜牌<br>2 · 数字和饭店建成年份有关</div><div class="lab">玩家答错时的反馈</div><div class="blk"><span class="muted">再看看门廊左边，铜牌上的年份和船票上的不一样。</span></div><div class="note">答案只给主办方和这一站的接待方看，用于现场判定玩家能否通过。玩家端看不到这一段。</div>`;
    return `<div class="cts-mask" data-state="${close}"></div><div class="cts-sheet" role="dialog" aria-label="答案"><div class="hd"><b>答案</b><button data-state="${close}" aria-label="关闭答案">${I('xmark', 18)}</button></div>${body}</div>`;
  }

  P.page({
    id: 'club-topic-story', title: '剧情与玩法', area: '俱乐部 · 主理人', route: '/pages/club/topic-story/index',
    large: false,
    states: ['normal', 'play', 'play-empty', 'empty', 'loading', 'error', 'error-net', 'missing-param', 'merchant', 'answer', 'answer-loading', 'answer-error', 'answer-net', 'answer-blank'],
    refs: { normal: 'F57-club-topic-story-route' },
    nav: () => ({ title: '剧情与玩法' }),
    render: ({ state }) => {
      const merchant = state === 'merchant';
      const tab = state === 'play' || state === 'play-empty' || state.indexOf('answer') === 0 ? 'play' : 'route';
      const index = state === 'play-empty' ? 2 : TS.chapter;
      if (state === 'missing-param') return `<div class="cts"><div class="cts-gate">${I('info', 28)}<b>链接已失效</b><button data-back>返回</button></div></div>`;
      let body = `<div class="cts-tabs" role="tablist"><button class="${tab === 'route' ? 'on' : ''}" data-state="${merchant ? 'merchant' : 'normal'}" role="tab">路线</button><button class="${tab === 'play' ? 'on' : ''}" data-state="play" role="tab">玩法</button></div>`;
      const loadedOk = state !== 'loading' && state !== 'error' && state !== 'error-net';
      if (loadedOk) body += `<div class="cts-aigc"><span>AI 生成</span></div>`;
      if (state === 'loading') body += `<div class="cts-sk" role="status"><i></i><i></i><i></i><div class="cts-empty">正在加载剧情与玩法</div></div>`;
      else if (state === 'error') body += `<div class="cts-gate"><b>剧情与玩法无法打开</b><p>剧情与玩法加载失败，请重试</p><button data-state="normal">重试</button></div>`;
      else if (state === 'error-net') body += `<div class="cts-gate"><b>剧情与玩法无法打开</b><p>网络异常，请重试</p><button data-state="normal">重试</button></div>`;
      else if (state === 'empty') body += route([]);
      else if (tab === 'play') body += play(CHAPTERS, index);
      else body += route(CHAPTERS);
      const ans = state.indexOf('answer') === 0 ? answerSheet(state === 'answer' ? 'ready' : state.slice(7), 'play') : '';
      return `<div class="cts">${body}</div>${ans}`;
    },
    bind(el, ctx) {
      el.classList.toggle('cts-merchant', ctx.state === 'merchant');
      el.querySelectorAll('[data-td]').forEach((node) => {
        node.addEventListener('click', (ev) => {
          ev.stopPropagation();
          const raw = node.getAttribute('data-td') || '';
          if (raw === 'expand') { TS.expanded = !TS.expanded; P.nav.setState('play'); }
          else if (raw.indexOf('ch:') === 0) { TS.chapter = Number(raw.slice(3)); TS.expanded = false; P.nav.setState('play'); }
        });
      });
    },
  });
})(window.Proto);
