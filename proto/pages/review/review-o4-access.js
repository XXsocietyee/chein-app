/* review-o4-access (wave-1224 lane O4) — PROPOSAL for the owner, not an approved page.
   Every play kit playable by everyone: what a kit shows when its sensor permission is refused, plus the
   accessibility matrix (permission refused · VoiceOver · AX5 text · Reduce Motion · no audio) for the 25 kits,
   and four theme-look colours below 4.5:1. The refused-permission screens reuse approved patterns
   (play-scan denied / manual, play-sensor compass); the kit card is the only new place they appear.
   States: normal = matrix; scan-denied · scan-manual · photo-off · walk-distance · walk-blocked · compass-manual · contrast.
   Native mapping (data-native) is noted on each proposed component. Nothing here changes an approved page until approved. */
(function (P) {
  'use strict';
  const T = (zh, en) => (P.lang === 'en' ? en : zh);
  const esc = P.esc || ((s) => String(s));
  const css = `<style>
  .o4{padding:0 16px 40px;color:var(--ink)}
  .o4 h3{font:600 15px var(--sys);color:var(--ink2);margin:22px 0 8px}
  .o4 .tag{display:inline-block;font:600 12px var(--sys);padding:3px 8px;border-radius:99px;background:#3a2a12;color:#f3c27a}
  .o4 .row{display:flex;gap:10px;align-items:center;padding:12px 14px;background:var(--elev);border-radius:16px;margin-bottom:8px;font:14px var(--sys);cursor:pointer}
  .o4 .row .s{color:var(--ink3);font-size:12px;margin-left:auto}
  .o4 .note{font:12px/1.45 var(--sys);color:var(--ink3);margin-top:6px}
  .o4 .card{background:rgba(40,40,44,.55);border-radius:22px;padding:16px;margin:8px 0;box-shadow:0 0 0 .5px rgba(255,255,255,.12)}
  .o4 .k{font:600 13px var(--sys);color:var(--ink3)}
  .o4 .t{font:700 20px var(--sys);margin:4px 0 10px}
  .o4 .sub{font:13px/1.45 var(--sys);color:var(--ink2);margin:8px 0}
  .o4 .cta{display:block;text-align:center;background:#F8F8F8;color:#000;font:600 16px var(--sys);padding:14px;border-radius:99px;margin:10px 0 0;cursor:pointer}
  .o4 .cta.sec{background:rgba(255,255,255,.12);color:var(--ink)}
  .o4 .cta.dim{opacity:.5;cursor:default}
  .o4 .lock{width:48px;height:48px;border-radius:50%;background:rgba(255,255,255,.12);display:grid;place-items:center;margin:0 auto 8px;font-size:20px}
  .o4 .box{background:rgba(255,255,255,.07);border-radius:22px;padding:16px;text-align:center}
  .o4 .field{background:rgba(255,255,255,.08);border-radius:16px;padding:6px 16px 10px;margin-top:8px}
  .o4 .field label{font:600 12px var(--sys);color:var(--ink2)} .o4 .field div{font:17px var(--sys);margin-top:4px}
  .o4 .lcd{font:700 56px ui-monospace,monospace;color:#FFB340;background:#1a1200;border-radius:16px;text-align:center;padding:10px 0;text-shadow:0 0 12px #FF9F0A}
  .o4 .dial{width:200px;height:200px;border-radius:50%;margin:10px auto;border:2px solid rgba(255,255,255,.3);position:relative;display:grid;place-items:center}
  .o4 .dial b{position:absolute;top:8px} .o4 .needle{width:4px;height:80px;background:linear-gradient(#FF453A 50%,#fff 50%);border-radius:2px}
  .o4 .two{display:flex;gap:10px} .o4 .two .cta{flex:1}
  .o4 table{width:100%;border-collapse:collapse;font:12px var(--sys)}
  .o4 th,.o4 td{padding:7px 4px;border-bottom:.5px solid var(--line);text-align:center}
  .o4 th:first-child,.o4 td:first-child{text-align:left}
  .o4 th{color:var(--ink3);font-weight:600}
  .o4 .f{color:#f3c27a;font-weight:700} .o4 .o{color:#FF6961;font-weight:700} .o4 .p{color:var(--ink3)}
  .o4 .sw{display:inline-block;width:14px;height:14px;border-radius:4px;vertical-align:-2px;margin-right:4px;box-shadow:0 0 0 .5px rgba(255,255,255,.3)}
  </style>`;
  const back = `<div class="row" data-state="normal">← ${T('回到总览', 'Back to the overview')}</div>`;

  // kit, permission, VoiceOver, AX5, Reduce Motion, no audio — '·' n/a, '✓' passes, '修' fixed natively, '待' open.
  const M = [
    ['选项问答', '·', '✓', '✓', '✓', '✓'], ['文字问答', '·', '✓', '✓', '✓', '✓'], ['分支剧情', '·', '✓', '✓', '✓', '✓'],
    ['逐字猜词', '·', '修', '✓', '✓', '✓'], ['排序', '·', '修', '✓', '✓', '✓'], ['连线', '·', '修', '修', '✓', '✓'],
    ['分类', '·', '✓', '✓', '✓', '✓'], ['指认', '·', '✓', '修', '✓', '✓'], ['猜数字', '·', '✓', '✓', '✓', '✓'],
    ['抽卡', '·', '✓', '修', '修', '✓'], ['九宫格', '·', '✓', '修', '✓', '✓'], ['留言', '·', '✓', '✓', '✓', '✓'],
    ['偏好题组', '·', '✓', '✓', '✓', '✓'], ['多人协作', '·', '✓', '✓', '✓', '✓'], ['排行榜', '·', '✓', '✓', '✓', '✓'],
    ['拍照打卡', '修', '✓', '✓', '✓', '✓'], ['扫码参与', '修', '✓', '✓', '✓', '✓'], ['变色就点', '·', '修', '✓', '✓', '✓'],
    ['精准停表', '·', '✓', '✓', '✓', '✓'], ['倒计时', '·', '待', '✓', '✓', '✓'], ['计步挑战', '待', '修', '✓', '✓', '✓'],
    ['罗盘指向', '修', '修', '修', '✓', '✓'], ['D20 三档难度', '·', '✓', '✓', '✓', '✓'], ['掷骰子', '·', '修', '修', '✓', '✓'],
    ['抛硬币', '·', '修', '修', '✓', '✓']
  ];
  const cell = (v) => `<td class="${v === '修' ? 'f' : v === '待' ? 'o' : 'p'}">${v}</td>`;
  const overview = () => `
    <span class="tag">${T('提案 · 待审', 'Proposal · for review')}</span>
    <h3>${T('25 种玩法 × 5 种情况', '25 kits × 5 conditions')}</h3>
    <table aria-label="${T('无障碍矩阵', 'Accessibility matrix')}"><thead><tr><th>${T('玩法', 'Kit')}</th><th>${T('权限拒绝', 'Denied')}</th><th>VoiceOver</th><th>AX5</th><th>${T('减弱动态', 'Reduce Motion')}</th><th>${T('无声', 'No audio')}</th></tr></thead>
    <tbody>${M.map((r) => `<tr><td>${esc(r[0])}</td>${r.slice(1).map(cell).join('')}</tr>`).join('')}</tbody></table>
    <p class="note">${T('· 不涉及　✓ 已满足　修 已在 App 里改好　待 需要你定。25 种玩法都没有声音线索，也都不需要摇、倾斜或长按；拖动排序/连线都有点按替代。', '· not applicable　✓ passes　修 fixed natively　待 needs your decision. None of the 25 kits uses sound, shaking, tilting or long-press; drag in sort / match has a tap alternative.')}</p>
    <h3>${T('拒绝权限时玩法卡里显示什么（需要批准）', 'What the kit card shows when a permission is refused (needs approval)')}</h3>
    <div class="row" data-state="scan-denied">${T('扫码 · 没有相机', 'Scan · no camera')}<span class="s">play-scan denied</span></div>
    <div class="row" data-state="scan-manual">${T('扫码 · 手动输入 6 位编号', 'Scan · type the 6 digits')}<span class="s">play-scan manual</span></div>
    <div class="row" data-state="photo-off">${T('拍照 · 相机关闭，只能从相册选', 'Photo · camera off, library only')}</div>
    <div class="row" data-state="walk-distance">${T('计步 · 没有运动权限，改按距离算', 'Walk · no motion access, measured by distance')}</div>
    <div class="row" data-state="walk-blocked">${T('计步 · 运动和定位都关了', 'Walk · motion and location both off')}<span class="s">${T('待定', 'open')}</span></div>
    <div class="row" data-state="compass-manual">${T('罗盘 · 没有指南针，手动转表盘', 'Compass · no compass, turn the dial')}<span class="s">play-sensor compass</span></div>
    <h3>${T('主题外观的对比度', 'Theme look contrast')}</h3>
    <div class="row" data-state="contrast">${T('4 个调色板的次要文字/强调色低于 4.5:1', 'Secondary text / accent below 4.5:1 in 4 palettes')}<span class="s">${T('待定', 'open')}</span></div>
    <h3>${T('不需要批准（已在 App 里做好）', 'No approval needed (done natively)')}</h3>
    <div class="row">${T('VoiceOver：排序每行可「上移/下移」；连线读出已配对；结果、变色、骰子点数会念出来', 'VoiceOver: sort rows have Move up / Move down; match reads pairs; results, the colour change and dice are spoken')}</div>
    <div class="row">${T('AX5 大字：两列/三列的玩法改成上下排列，格子随字变高，不截字', 'AX5 text: two/three-column kits stack, cells grow with the text, nothing clips')}</div>
    <div class="row">${T('减弱动态：抽卡不翻转，改为淡入', 'Reduce Motion: the random card fades instead of flipping')}</div>`;

  const kitCard = (kicker, title, inner) => `<div class="card" data-native="kit card (unchanged)"><div class="k">${kicker}</div><div class="t">${title}</div>${inner}</div>`;

  const scanDenied = () => kitCard(T('扫码参与', 'Scan'), T('扫描现场的二维码', 'Scan the on-site QR code'), `
    <div class="box" data-native="VStack · Image(lock) · Text(.title3, isHeader) · CheinButton primary + secondary">
      <div class="lock" aria-hidden="true">🔒</div><b style="font:700 20px var(--sys)">${T('需要相机权限', 'Camera permission needed')}</b>
      <p class="sub">${T('扫码要用相机。你也可以手动输入码下方的 6 位数字。', 'Scanning needs the camera. You can also enter the 6 digits below the code.')}</p>
      <span class="cta" data-state="scan-manual">${T('手动输入', 'Enter manually')}</span><span class="cta sec">${T('去设置开启', 'Turn on in Settings')}</span></div>`)
    + `<p class="note">${T('相机在扫码前先申请；拒绝后直接到这里，不会出现黑屏取景框。设备不能扫码时标题是「这台设备不能扫码」，没有「去设置」。', 'The camera is requested before the viewfinder opens; a refusal lands here, never on a black frame. On a device that cannot scan the title is “This device can’t scan codes” without Settings.')}</p>`;
  const scanManual = () => kitCard(T('扫码参与', 'Scan'), T('输入现场编号', 'Enter the on-site number'), `
    <p class="sub">${T('码牌下方有 6 位数字，比如 380 512。', 'There are 6 digits below the code, e.g. 380 512.')}</p>
    <div class="field" data-native="TextField .numberPad · 6 digits"><label>${T('现场编号', 'On-site number')}</label><div>380512</div></div>
    <span class="cta">${T('确认到达', 'Confirm arrival')}</span><span class="cta sec">${T('改用扫码', 'Scan instead')}</span>`)
    + `<p class="note">${T('同样要走到码牌前才看得到这 6 位数，所以不比扫码容易。正式站点里由服务器核对编号（和扫码同一个接口）。', 'You still have to stand at the sign to read the digits, so it is no easier than scanning. In a live stop the server checks the number (same call as a scan).')}</p>`;
  const photoOff = () => kitCard(T('拍照打卡', 'Photo'), T('永嘉路街角 · 红砖与路牌留影', 'Yongjia Rd corner · red brick and street sign'), `
    <div style="height:170px;border-radius:16px;border:1.5px dashed rgba(255,255,255,.3);display:grid;place-items:center;color:var(--ink2);font-size:13px">${T('画面包含路牌或红砖墙', 'Must show the street sign or red brick wall')}</div>
    <span class="cta sec">${T('拍照上传', 'Take photo')}</span><span class="cta dim">${T('提交', 'Submit')}</span>
    <p class="sub" data-native="Text(.footnote, secondary)">${T('相机未开启 · 可以从相册选一张在这里拍的照片，审核标准相同', 'Camera is off · Choose a photo you took here; it’s checked the same way')}</p>`)
    + `<p class="note">${T('「拍照上传」只剩「从相册选择」。唯一新增的是最后一行小字。', '“Take photo” offers the library only. The only addition is the last footnote.')}</p>`;
  const walk = (blocked) => kitCard(T('计步挑战', 'Walk'), T('还差多少步', 'Steps to go'), `
    <div class="lcd" role="img" aria-label="${T('还差 1200 步', '1200 steps to go')}">1200</div>
    <p class="sub" style="text-align:center">${T('目标是商家配的，玩家改不得 · 低碳 +12 g', 'The merchant sets the goal · low-carbon +12 g')}</p>
    ${blocked
      ? `<p class="sub" style="color:#FFB340">${T('计步要用运动与健身权限，或用定位按距离算（900 米）。在设置里开启任一项即可。', 'Counting needs Motion & Fitness, or Location to measure the distance (900 m). Turn on either in Settings.')}</p><span class="cta">${T('去设置开启', 'Turn on in Settings')}</span>`
      : `<p class="sub">${T('运动与健身未开启 · 改用定位按距离算，走 900 米同样完成', 'Motion & Fitness is off · Location measures the distance instead; walking 900 m counts the same')}</p><span class="cta">${T('开始按距离计步', 'Start counting by distance')}</span>`}`)
    + `<p class="note">${blocked
      ? T('待你定：两项都关时，没有传感器能证明走了这段路。可选：① 只给「去设置」（现在的做法）；② 改成到店扫码/拍照完成（不同玩法，需要商家同意）。', 'Your call: with both off, nothing can prove the walk. Options: ① Settings only (as built); ② finish by scanning / photo at the shop instead (a different kit; the merchant must agree).')
      : T('1 步按 0.75 米算，1200 步 = 900 米；超过跑步速度的移动不算（防止坐车）。以前没有计步器的手机点一下就加 400 步，这个漏洞已经堵上。', '1 step = 0.75 m, so 1200 steps = 900 m; movement faster than a run does not count (no riding). Phones without a pedometer used to add 400 steps per tap; that skip is closed.')}</p>`;
  const compass = () => kitCard(T('罗盘指向', 'Compass'), T('朝外滩的方向转身', 'Turn to face the Bund'), `
    <div class="dial" role="slider" aria-label="${T('罗盘', 'Compass')}" aria-valuetext="${T('朝向 130° · 离外滩还差 86°', 'Facing 130° · 86° from the Bund')}" data-native="accessibilityAdjustableAction ±15°"><b style="transform:rotate(-130deg);transform-origin:50% 92px">N</b><i class="needle" style="transform:rotate(-86deg)"></i></div>
    <p class="sub" style="text-align:center;font-weight:600;color:var(--ink)">${T('朝向 130° · 离外滩还差 86°', 'Facing 130° · 86° from the Bund')}</p>
    <p class="sub" style="text-align:center">${T('指南针用不了 · 按左右转动表盘，对准外滩的方向', 'Compass unavailable · Turn the dial left or right until it points to the Bund')}</p>
    <div class="two"><span class="cta sec">${T('向左转', 'Turn left')}</span><span class="cta sec">${T('向右转', 'Turn right')}</span></div>`)
    + `<p class="note">${T('和真指南针一样要对准 ±15°。没有指南针、或开始后 3 秒没有读数时出现。AX5 时两个按钮上下排。', 'Same ±15° window as the real compass. Shown when there is no compass or no reading 3 s after start. At AX5 the buttons stack.')}</p>`;

  const C = [
    ['纸本 · 白', 'Paper · white', '次要文字 3.85', 'Secondary text 3.85', 'ink2 60% → 66%'],
    ['纸本 · 红', 'Paper · red', '次要文字 3.79', 'Secondary text 3.79', 'ink2 60% → 67%'],
    ['纸本 · 黄', 'Paper · yellow', '次要文字 3.60 · 强调色 3.81', 'Secondary 3.60 · accent 3.81', 'ink2 62% → 71% · accent #8A5A12 → #7B5010'],
    ['纸本 · 蓝', 'Paper · blue', '次要文字 3.35', 'Secondary text 3.35', 'ink2 62% → 75%'],
    ['赛博 · 白', 'Cyber · white', '强调色 2.75', 'Accent 2.75', 'accent #0A84FF → #0762BD']
  ];
  const contrast = () => `<div class="card"><div class="k">${T('对比度（卡片底色上，WCAG）', 'Contrast on the card ground (WCAG)')}</div>
    <table><thead><tr><th>${T('外观', 'Look')}</th><th>${T('现在', 'Now')}</th><th>${T('建议（≥ 4.5）', 'Proposed (≥ 4.5)')}</th></tr></thead>
    <tbody>${C.map((r) => `<tr><td>${T(r[0], r[1])}</td><td class="o">${T(r[2], r[3])}</td><td>${r[4]}</td></tr>`).join('')}</tbody></table></div>
    <p class="note">${T('其余 16 个调色板（星尘 6、生存 5、赛博 4、纸本默认）全部 ≥ 4.5。App 自己的颜色（次要 7.1、三级 5.3）也都通过。改的是主题作者的配色，所以先请你定，App 里还没改。', 'The other 16 palettes (stardust 6, survival 5, cyber 4, paper default) are all ≥ 4.5, as are the app’s own colours (secondary 7.1, tertiary 5.3). These are the theme author’s colours, so they wait for your decision; nothing changed natively.')}</p>`;

  P.page({
    id: 'review-o4-access',
    title: T('玩法无障碍', 'Kit accessibility'),
    area: 'review',
    route: null,
    states: ['normal', 'scan-denied', 'scan-manual', 'photo-off', 'walk-distance', 'walk-blocked', 'compass-manual', 'contrast'],
    nav: { title: T('人人能玩 · 提案', 'Playable by everyone · proposal') },
    render: ({ state }) => {
      const body = {
        'scan-denied': scanDenied, 'scan-manual': scanManual, 'photo-off': photoOff,
        'walk-distance': () => walk(false), 'walk-blocked': () => walk(true), 'compass-manual': compass, contrast
      }[state] || overview;
      return css + `<div class="o4">${body()}${state !== 'normal' ? back : ''}</div>`;
    }
  });
})(window.Proto);
