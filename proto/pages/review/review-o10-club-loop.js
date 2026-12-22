/* review-o10-club-loop (wave-1224 lane O10) — PROPOSAL for the owner, not an approved page.
   The club loop as one flow from a share link: activity card → sign-up → on-site check-in → stamp → buddy team (搭子队),
   with the states the approved pages are missing; plus the director desk (导演台) live updates and the merchant
   invitation log. 常客 / Local Legend stays cut. Each proposed component names its native primitive (data-native).
   Native rules are already in ui/pg-o10-1224 (unit-tested); the new states go into the native catalogs only after approval. */
(function (P) {
  'use strict';
  const T = (zh, en) => (P.lang === 'en' ? en : zh);
  const css = `<style>
  .o10{padding:0 16px 40px;color:var(--ink)}
  .o10 h3{font:600 15px var(--sys);color:var(--ink2);margin:22px 0 8px}
  .o10 .tag{display:inline-block;font:600 12px var(--sys);padding:3px 8px;border-radius:99px;background:var(--elev);color:var(--ink2)}
  .o10 .tag.new{background:#3a2a12;color:#f3c27a}
  .o10 table{width:100%;border-collapse:collapse;font:13px/1.35 var(--sys)}
  .o10 td,.o10 th{padding:8px 6px;border-bottom:.5px solid var(--line);text-align:left;vertical-align:top}
  .o10 th{color:var(--ink3);font-weight:600}
  .o10 .row{display:flex;gap:10px;align-items:center;padding:12px 14px;background:var(--elev);border-radius:16px;margin-bottom:8px;font:14px var(--sys);cursor:pointer}
  .o10 .row .grow{flex:1;min-width:0}
  .o10 .row .s{display:block;color:var(--ink3);font-size:12px;margin-top:2px}
  .o10 .card{border-radius:20px;background:var(--elev);overflow:hidden;margin-bottom:10px}
  .o10 .cover{height:150px;background:linear-gradient(135deg,#2b2f4a,#5a3d2b);display:flex;align-items:flex-end;padding:12px;font:700 20px var(--serif,var(--sys));color:#fff}
  .o10 .card .b{padding:12px 14px;font:13px/1.4 var(--sys);color:var(--ink2)}
  .o10 .cta{display:block;text-align:center;background:#F8F8F8;color:#000;font:600 16px var(--sys);padding:14px;border-radius:99px;margin:10px 0;cursor:pointer}
  .o10 .cta.off{background:var(--elev);color:var(--ink3);cursor:default}
  .o10 .cta.sec{background:var(--elev);color:var(--ink)}
  .o10 .chip{display:inline-flex;gap:6px;align-items:center;font:600 13px var(--sys);padding:7px 12px;border-radius:99px;background:rgba(0,0,0,.55);color:#fff}
  .o10 .map{height:180px;border-radius:24px;background:radial-gradient(circle at 60% 45%,rgba(120,200,140,.25) 0 60px,transparent 61px),#1d2430;display:flex;align-items:flex-end;padding:10px;margin-bottom:10px}
  .o10 .dot{width:8px;height:8px;border-radius:50%;display:inline-block}
  .o10 .ok{color:#7fd18b} .o10 .warn{color:#f3c27a} .o10 .bad{color:#ff8a80}
  .o10 .seal{width:120px;height:120px;border-radius:50%;margin:20px auto 8px;border:3px solid #c8731f;display:grid;place-items:center;font:700 22px var(--serif,var(--sys));color:#c8731f;transform:rotate(-8deg)}
  .o10 .center{text-align:center;font:14px var(--sys);color:var(--ink2)}
  .o10 .mini{font:600 13px var(--sys);padding:6px 12px;border-radius:99px;background:var(--line);color:var(--ink)}
  .o10 .note{font:12px/1.4 var(--sys);color:var(--ink3);margin-top:6px}
  .o10 .live{font:600 12px var(--sys);color:#7fd18b}
  </style>`;
  const back = () => `<div class="row" data-state="normal">← ${T('回到流程', 'Back to the flow')}</div>`;
  const cover = (sub) => `<div class="card" data-native="ScrollView card">
      <div class="cover">${T('外滩夜行 · 霓虹拾光', 'Bund Night Walk · Neon Glow')}</div>
      <div class="b">${T('夜行俱乐部 · 12月20日 19:30 · 外白渡桥集合', 'Night Walk Club · Dec 20 19:30 · meet at Garden Bridge')}${sub ? `<br>${sub}` : ''}</div></div>`;

  const flow = () => `
    <span class="tag new">${T('提案 · 待审', 'Proposal · for review')}</span>
    <h3>${T('一条链路：分享链接 → 搭子队', 'One path: share link → buddy team')}</h3>
    <table>
      <tr><th>#</th><th>${T('步骤 · 页面', 'Step · page')}</th><th>${T('已批准的状态', 'Approved states')}</th><th>${T('缺的状态（本页提案）', 'Missing (proposed here)')}</th></tr>
      <tr><td>1</td><td>${T('活动卡 · club-event', 'Activity card · club-event')}</td><td>normal · going · full · ended · cancelled</td><td><b>closed</b> ${T('报名已截止（活动未开始）', 'sign-up closed, event not started')}</td></tr>
      <tr><td>2</td><td>${T('报名', 'Sign-up')}</td><td>${T('已报名 · 已满员', 'Signed up · Full')}</td><td>${T('重复轻点只报一次；已报名直接去签到', 'double tap registers once; signed-up goes straight to check-in')}</td></tr>
      <tr><td>3</td><td>${T('到场签到 · meetup-checkin', 'Check-in · meetup-checkin')}</td><td>near · normal · checked · early · no-location</td><td><b>${T('距离提示', 'metres to go')}</b> · <b>${T('重复签到', 'duplicate')}</b> · <b>${T('签到码不对', 'wrong code')}</b></td></tr>
      <tr><td>4</td><td>${T('印章', 'Stamp')}</td><td>${T('签到成功印章', 'Checked-in seal')}</td><td>${T('只发一次；重复签到不再弹', 'once only; no second cover')}</td></tr>
      <tr><td>5</td><td>${T('搭子队 · pickup-teams', 'Buddy team · pickup-teams')}</td><td>normal · joined · leader · all-full · ended · unverified · no-ticket</td><td><b>left</b> ${T('已退出', 'left')} · <b>disbanded</b> ${T('已解散', 'disbanded')}</td></tr>
    </table>
    <div class="row" data-state="card-closed"><span class="grow">1 · ${T('活动卡 · 报名已截止', 'Card · sign-up closed')}</span>›</div>
    <div class="row" data-state="card-going"><span class="grow">2 · ${T('活动卡 · 已报名 → 签到', 'Card · signed up → check in')}</span>›</div>
    <div class="row" data-state="checkin-far"><span class="grow">3 · ${T('签到 · 不在现场', 'Check-in · wrong place')}</span>›</div>
    <div class="row" data-state="checkin-duplicate"><span class="grow">3 · ${T('签到 · 重复签到', 'Check-in · duplicate')}</span>›</div>
    <div class="row" data-state="checkin-wrong-code"><span class="grow">3 · ${T('签到 · 签到码不对', 'Check-in · wrong code')}</span>›</div>
    <div class="row" data-state="stamp"><span class="grow">4 · ${T('印章 · 下一步找搭子', 'Stamp · next: find teammates')}</span>›</div>
    <div class="row" data-state="team-left"><span class="grow">5 · ${T('搭子队 · 已退出', 'Buddy team · left')}</span>›</div>
    <div class="row" data-state="team-disbanded"><span class="grow">5 · ${T('搭子队 · 队长解散', 'Buddy team · disbanded')}</span>›</div>
    <h3>${T('导演台', 'Director desk')}</h3>
    <div class="row" data-state="director-live"><span class="grow">${T('进行中 · 多队实时更新', 'Live · multi-team updates')}</span>›</div>
    <div class="row" data-state="invite-log"><span class="grow">${T('商家 · 邀请 / 接受 / 撤回 · 邀请记录', 'Merchants · invite / accept / withdraw · log')}</span>›</div>
    <div class="row" data-state="no-desk"><span class="grow">${T('导游推荐 ≠ 导演权限', 'Guide recommendation ≠ director rights')}</span>›</div>
    <div class="row" data-state="publish-rights"><span class="grow">${T('俱乐部发布 vs 个人作者资格', 'Club publishing vs personal author')}</span>›</div>
    <p class="note">${T('「常客」已删除：俱乐部客户标签的示例改为「夜场」，示例客户标签改为「带朋友」。商家客户筛选「回头客」与护照「熟客」不是常客机制，保留，待你决定。', '常客 is gone: the club customer tag example is now 夜场 and the sample tag 带朋友. The merchant filter 回头客 and passport tier 熟客 are not the cut mechanic and stay unless you say otherwise.')}</p>`;

  const views = {
    'card-closed': () => `<h3>${T('活动卡 · 报名已截止', 'Card · sign-up closed')}</h3>
      ${cover(`<span class="warn">● ${T('报名已截止', 'Sign-up closed')}</span> · ${T('18 人已报名', '18 going')}`)}
      <span class="cta off" data-native="Button.borderedProminent disabled">${T('报名已截止', 'Sign-up closed')}</span>
      <span class="cta sec" data-native="Button.bordered · EKEventEditViewController" data-toast="${T('已关注俱乐部日历', 'Following the club calendar')}">${T('关注下一场', 'Follow the next one')}</span>
      <p class="note">${T('截止时间早于开始时间时出现；已报名的人看到的仍是「已报名」。', 'Shown when the deadline passes before the start; people already signed up still see 已报名.')}</p>`,
    'card-going': () => `<h3>${T('活动卡 · 已报名', 'Card · signed up')}</h3>
      ${cover(`<span class="ok">● ${T('已报名', 'Signed up')}</span> · ${T('19:00 开放签到', 'Check-in opens 19:00')}`)}
      <span class="cta" data-native="Button.borderedProminent · push" data-state="checkin-far">${T('到场签到', 'Check in')}</span>
      <p class="note">${T('从分享链接进来、已报名的人，主按钮直接换成签到，不再出现「报名」。', 'From a share link, a signed-up player gets Check in as the primary — never a second Sign up.')}</p>`,
    'checkin-far': () => `<h3>${T('到场签到 · 不在现场', 'Check-in · wrong place')}</h3>
      <div class="map" data-native="Map + MapCircle"><span class="chip">${T('还差 1.0 公里', '1.0 km to go')}</span></div>
      <span class="cta off" data-native="Button disabled + inline status">${T('到集合点 200 米内可签到', 'Check in within 200 m')}</span>
      <p class="note">${T('定位精度差时按「还差多少米」提示，不判定到场。', 'A vague GPS fix shows metres to go; it never counts as arrived.')}</p>`,
    'checkin-duplicate': () => `<h3>${T('到场签到 · 重复签到', 'Check-in · duplicate')}</h3>
      <div class="map"><span class="chip">✓ ${T('你在集合点 200 米内', 'Within 200 m')}</span></div>
      <span class="cta off" data-native="Button disabled">${T('今天已签到 · 19:14', 'Checked in today · 19:14')}</span>
      <p class="note">${T('再扫一次只显示首次签到时间，不再发印章。', 'Scanning again shows the first check-in time; no second stamp.')}</p>`,
    'checkin-wrong-code': () => `<h3>${T('到场签到 · 签到码不对', 'Check-in · wrong code')}</h3>
      <div class="map"><span class="chip">✓ ${T('你在集合点 200 米内', 'Within 200 m')}</span></div>
      <div class="row" data-native="inline status (no alert)"><span class="bad">●</span><span class="grow">${T('不是这一场的签到码', 'Not this session’s code')}<span class="s">${T('请扫主理人手机上的团码', 'Scan the code on the host’s phone')}</span></span></div>
      <span class="cta" data-toast="${T('打开扫码', 'Opening the scanner')}">${T('重新扫码', 'Scan again')}</span>`,
    'stamp': () => `<h3>${T('印章 · 只发一次', 'Stamp · once')}</h3>
      <div data-native="fullScreenCover · Close leading"><div class="seal">${T('亲临现场', 'BEEN THERE')}</div>
      <div class="center">${T('第 7 次亲临现场 · 再来 3 次升银章', '7th time on site · 3 more to Silver')}</div></div>
      <span class="cta" data-state="team-pick">${T('完成', 'Done')}</span>
      <div class="row" data-native="NavigationLink row" data-state="team-pick"><span class="grow">${T('找搭子 · 这一场还有 2 支队缺人', 'Find teammates · 2 teams need people')}</span>›</div>`,
    'team-pick': () => `<h3>${T('搭子队 · 这一场', 'Buddy teams · this session')}</h3>
      <div class="row" data-native="List row · swipe"><span class="grow">${T('二队 · 霓虹', 'Team 2 · Neon')}<span class="s">${T('队长 林夏 · 3/4', 'Lead Lin Xia · 3/4')}</span></span><span class="mini" data-state="team-joined">${T('加入', 'Join')}</span></div>
      <div class="row"><span class="grow">${T('三队 · 苏河', 'Team 3 · Suhe')}<span class="s">${T('队长 周一一 · 4/4', 'Lead Mon Mon · 4/4')}</span></span><span class="s">${T('已满', 'Full')}</span></div>`,
    'team-joined': () => `<h3>${T('搭子队 · 已加入', 'Buddy team · joined')}</h3>
      <div class="row"><span class="ok">●</span><span class="grow">${T('二队 · 霓虹 · 4/4', 'Team 2 · Neon · 4/4')}<span class="s">${T('游戏结束后队伍自动解散', 'The team dissolves when the game ends')}</span></span>
      <span class="mini" data-dialog='{"title":"${T('退出这支队伍？', 'Leave this team?')}","msg":"${T('退队不会同步退票，你的票仍然有效。', 'Leaving keeps your ticket valid.')}","danger":true,"ok":"${T('退出', 'Leave')}","then":{"state":"team-left"}}'>${T('退出', 'Leave')}</span></div>`,
    'team-left': () => `<h3>${T('搭子队 · 已退出', 'Buddy team · left')}</h3>
      <div class="row" data-native="List row · inline status"><span class="grow">${T('二队 · 霓虹 · 3/4', 'Team 2 · Neon · 3/4')}<span class="s">${T('你已退出 · 票仍有效', 'You left · ticket still valid')}</span></span><span class="mini" data-state="team-joined">${T('重新加入', 'Rejoin')}</span></div>
      <p class="note">${T('同一场只能在一支队里；退出后队伍没满可以重新加入。', 'One team per session; you can rejoin while the team has room.')}</p>`,
    'team-disbanded': () => `<h3>${T('搭子队 · 已解散', 'Buddy team · disbanded')}</h3>
      <div class="row"><span class="warn">●</span><span class="grow">${T('二队 · 霓虹', 'Team 2 · Neon')}<span class="s">${T('队长已解散 · 你的票仍有效', 'The lead disbanded it · your ticket stays valid')}</span></span></div>
      <span class="cta" data-state="team-pick">${T('找别的队', 'Find another team')}</span>`,
    'director-live': () => `<h3>${T('导演台 · 进行中', 'Director desk · live')}</h3>
      <span class="live">● ${T('实时 · 15 秒前更新', 'Live · updated 15 s ago')}</span>
      <div class="row" data-native="ScrollView cards · accessibility announcement"><span class="ok">●</span><span class="grow">${T('一队 · 梧桐 已完成', 'Team 1 · Wutong finished')}<span class="s">20:41</span></span></div>
      <div class="row"><span class="dot" style="background:#f3c27a"></span><span class="grow">${T('二队 · 霓虹 完成第 4 站', 'Team 2 · Neon cleared stop 4')}<span class="s">20:40</span></span></div>
      <div class="row"><span class="bad">●</span><span class="grow">${T('三队 · 苏河 · 求助', 'Team 3 · Suhe · needs help')}<span class="s">20:39</span></span><span class="mini" data-toast="${T('已联系三队', 'Contacting Team 3')}">${T('联系', 'Contact')}</span></div>
      <p class="note">${T('每队一条最新变化（状态 > 进度 > 求助）；慢回来的旧数据不会盖掉新数据；VoiceOver 播报变化。', 'One latest change per team (state > progress > help); a slow older reply never overwrites newer data; VoiceOver reads the change.')}</p>`,
    'invite-log': () => `<h3>${T('商家 · 邀请记录', 'Merchants · invitation log')}</h3>
      <div class="row" data-native="List row · swipe (withdraw)"><span class="grow">${T('街角酒馆', 'Corner Tavern')}<span class="s">${T('第 3 站 · 8月30日前回复', 'Stop 3 · reply by Aug 30')}</span></span><span class="mini" data-dialog='{"title":"${T('撤回协作邀约？', 'Withdraw the invitation?')}","danger":true,"ok":"${T('撤回', 'Withdraw')}","then":{"toast":"${T('已撤回邀约', 'Invitation withdrawn')}"}}'>${T('撤回', 'Withdraw')}</span></div>
      <h3>${T('邀请记录', 'Invitation log')}</h3>
      <div class="row" data-native="List · read-only"><span class="grow">${T('已撤回 · 夜泊小馆', 'Withdrawn · Night Mooring')}<span class="s">${T('你 · 10:30 · 换店', 'You · 10:30 · switching shop')}</span></span></div>
      <div class="row"><span class="grow">${T('商家接受 · 拾光咖啡', 'Accepted · Shiguang Coffee')}<span class="s">${T('拾光咖啡 · 8月20日 14:02', 'Shiguang Coffee · Aug 20 14:02')}</span></span></div>
      <div class="row"><span class="grow">${T('已过期 · 渡口书店', 'Expired · Ferry Bookshop')}<span class="s">${T('系统 · 8月19日 10:12', 'System · Aug 19 10:12')}</span></span></div>
      <div class="row"><span class="grow">${T('发出邀请 · 街角酒馆', 'Invited · Corner Tavern')}<span class="s">${T('你 · 今天 10:12', 'You · today 10:12')}</span></span></div>
      <p class="note">${T('只有待回复的邀请能撤回；对方已接受 / 拒绝后撤回按钮消失。一站只能有一家接受。', 'Only a pending invitation can be withdrawn; once answered the button goes. One merchant per stop.')}</p>`,
    'no-desk': () => `<h3>${T('导游推荐 · 没有导演台', 'Recommended guide · no desk')}</h3>
      <div class="row" data-native="ContentUnavailableView"><span class="grow">${T('需要主理人授权', 'Needs the club owner’s permission')}<span class="s">${T('导演台只对主理人和带「导演台」权限的管理员开放', 'Only the owner and admins with the director permission')}</span></span></div>
      <p class="note">${T('被推荐为导游或持导游资质，只是资料标签，不会获得导演台、邀请商家或撤回邀请的权限。', 'Being recommended as a guide, or holding a guide licence, is a profile label: no desk, no merchant invites or withdrawals.')}</p>`,
    'publish-rights': () => `<h3>${T('发布权限分开', 'Publishing rights are separate')}</h3>
      <table>
        <tr><th></th><th>${T('以俱乐部发布主题 / 模板', 'Publish under the club')}</th><th>${T('以个人作者发布', 'Publish as myself')}</th></tr>
        <tr><td>${T('主理人', 'Owner')}</td><td class="ok">✓</td><td>${T('需个人作者资格', 'needs author qualification')}</td></tr>
        <tr><td>${T('管理员 · 活动', 'Admin · activities')}</td><td class="ok">✓</td><td>${T('需个人作者资格', 'needs author qualification')}</td></tr>
        <tr><td>${T('管理员 · 导演台', 'Admin · director')}</td><td class="bad">✕</td><td>${T('需个人作者资格', 'needs author qualification')}</td></tr>
        <tr><td>${T('个人作者', 'Personal author')}</td><td class="bad">✕</td><td class="ok">✓</td></tr>
        <tr><td>${T('导游资质', 'Guide licence')}</td><td class="bad">✕</td><td class="bad">✕</td></tr>
      </table>`
  };

  P.page({
    id: 'review-o10-club-loop',
    title: T('俱乐部链路', 'Club loop'),
    area: 'review',
    route: null,
    states: ['normal'].concat(Object.keys(views)),
    nav: { title: T('俱乐部链路 · 提案', 'Club loop · proposal') },
    render: ({ state }) => css + `<div class="o10">${(views[state] || flow)()}${state !== 'normal' ? back() : ''}</div>`
  });
})(window.Proto);
