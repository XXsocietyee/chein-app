/* review-o2-story (wave-1224 lane O2) — PROPOSAL for the owner, not an approved page.
   Story-game depth in the theme world: a D20 check with a target and bonuses from the backpack / role, critical
   results that branch the station, items that a later station needs (and uses up), and the narrator's captions.
   The rules already run natively (seeded rolls, item gates, chapter carry-over, resume after a kill); these are the
   three places where the player would SEE them, which no approved page shows yet.
   States: normal = overview; check (D20 with bonuses) · check-crit · check-fumble; gated (station needs an item) ·
   bag (item badges); captions (narration strip) · captions-paused.
   Native mapping (data-native) is noted on each proposed component. Nothing here changes an approved page until approved. */
(function (P) {
  'use strict';
  const T = (zh, en) => (P.lang === 'en' ? en : zh);
  const GP = P.gp || {};
  const I = P.icon || (() => '');
  const d20 = (n, cls) => (GP.d20 ? GP.d20(n, cls) : `<div class="o2-die">${n}</div>`);
  const stat = (v, k) => (GP.stat ? GP.stat(v, k) : `<div><b>${v}</b><span>${k}</span></div>`);
  const css = `<style>
  .o2{padding:0 16px 40px;color:var(--ink)}
  .o2 h3{font:600 15px var(--sys);color:var(--ink2);margin:22px 0 8px}
  .o2 .tag{display:inline-block;font:600 12px var(--sys);padding:3px 8px;border-radius:99px;background:#3a2a12;color:#f3c27a}
  .o2 .row{display:flex;gap:10px;align-items:center;padding:12px 14px;background:var(--elev);border-radius:16px;margin-bottom:8px;font:14px var(--sys);cursor:pointer}
  .o2 .row .s{color:var(--ink3);font-size:12px;margin-left:auto}
  .o2 .note{font:12px/1.4 var(--sys);color:var(--ink3);margin-top:6px}
  .o2 .card{background:var(--elev);border-radius:20px;padding:16px;margin:8px 0}
  .o2 .k{font:600 12px var(--sys);color:var(--ink3)}
  .o2 .t{font:700 20px var(--sys);margin:4px 0 10px}
  .o2 .mods{display:flex;flex-wrap:wrap;gap:6px;margin:10px 0}
  .o2 .mod{display:inline-flex;gap:6px;align-items:center;font:600 13px var(--sys);padding:6px 10px;border-radius:99px;background:rgba(255,255,255,.08)}
  .o2 .mod b{font-variant-numeric:tabular-nums}
  .o2 .sum{display:flex;justify-content:space-between;font:13px var(--sys);color:var(--ink2);padding:8px 0;border-top:.5px solid var(--line)}
  .o2 .sum b{color:var(--ink);font-variant-numeric:tabular-nums}
  .o2 .verdict{border-radius:16px;padding:12px 14px;margin-top:10px;font:14px var(--sys)}
  .o2 .verdict.ok{background:#1f2a1f;color:#bfe6bf} .o2 .verdict.no{background:#2e1c1c;color:#f0b8b8}
  .o2 .verdict.crit{background:#3a2a12;color:#f3c27a}
  .o2 .cta{display:block;text-align:center;background:#F8F8F8;color:#000;font:600 16px var(--sys);padding:14px;border-radius:99px;margin:10px 0;cursor:pointer}
  .o2 .cta.dim{background:rgba(255,255,255,.12);color:var(--ink3);cursor:default}
  .o2 .lock{display:flex;gap:10px;align-items:center;padding:12px 14px;border-radius:16px;background:rgba(255,255,255,.06);font:14px var(--sys)}
  .o2 .bag{display:grid;grid-template-columns:repeat(3,1fr);gap:8px}
  .o2 .bag>div{aspect-ratio:1;border-radius:12px;background:rgba(255,255,255,.06);display:grid;place-items:center;font:600 13px var(--sys);text-align:center;position:relative;padding:6px}
  .o2 .bag>div.empty{border:1.5px dashed rgba(255,255,255,.12);background:none}
  .o2 .bag .badge{position:absolute;top:6px;right:6px;font:700 11px var(--sys);padding:2px 6px;border-radius:99px;background:#3a2a12;color:#f3c27a}
  .o2 .story{font:17px/1.7 var(--serif,var(--sys));color:var(--ink);margin:8px 0 90px}
  .o2 .cap{position:sticky;bottom:12px;display:flex;gap:10px;align-items:center;padding:10px 12px;border-radius:18px;background:rgba(20,20,22,.92);box-shadow:0 0 0 .5px rgba(255,255,255,.12)}
  .o2 .cap .line{flex:1;font:15px/1.4 var(--sys)}
  .o2 .cap .who{font:600 12px var(--sys);color:var(--ink3)}
  .o2 .cap button{width:38px;height:38px;border-radius:50%;border:0;background:rgba(255,255,255,.12);color:inherit;font:600 13px var(--sys);cursor:pointer}
  .o2-die{width:120px;height:120px;margin:0 auto;display:grid;place-items:center;font:800 40px var(--sys)}
  </style>`;

  const back = `<div class="row" data-state="normal">← ${T('回到总览', 'Back to the overview')}</div>`;

  const overview = () => `
    <span class="tag">${T('提案 · 待审', 'Proposal · for review')}</span>
    <h3>${T('规则已在 App 里跑通（看不到的部分）', 'Already running natively (invisible parts)')}</h3>
    <div class="row">${T('D20 检定：掷骰 + 加值 ≥ 难度；天然 20 必成、天然 1 必败', 'D20: roll + bonuses ≥ target; natural 20 always passes, natural 1 always fails')}</div>
    <div class="row">${T('同一局的骰子由服务器种子决定：换手机、重装、断点续玩都是同一个点数', 'A run’s dice follow the server seed: same number on any phone, after reinstall or resume')}</div>
    <div class="row">${T('物品跨章节保留；后面的站可以要求某件物品，并在完成时用掉', 'Items carry across chapters; a later stop can require one and use it up')}</div>
    <div class="row">${T('旁白跨站连续播放；暂停保留位置；静音键静音时不出声', 'Narration carries on across stops; pause keeps the place; the silent switch mutes it')}</div>
    <h3>${T('需要你批准的画面', 'What needs your approval')}</h3>
    <div class="row" data-state="check">A · ${T('检定卡：加值来源 + 合计', 'Check card: where the bonus comes from + total')}<span class="s">${T('站点面板', 'stop sheet')}</span></div>
    <div class="row" data-state="check-crit">A · ${T('大成功：多给一件物品', 'Critical success: an extra item')}</div>
    <div class="row" data-state="check-fumble">A · ${T('大失败：换一条路继续', 'Critical failure: carry on another way')}</div>
    <div class="row" data-state="gated">B · ${T('需要物品的站', 'A stop that needs an item')}<span class="s">${T('站点面板', 'stop sheet')}</span></div>
    <div class="row" data-state="bag">B · ${T('背包：物品标出用途', 'Backpack: items show what they do')}<span class="s">${T('背包面板', 'bag sheet')}</span></div>
    <div class="row" data-state="captions">C · ${T('旁白字幕条', 'Narration caption strip')}<span class="s">${T('故事流', 'story stream')}</span></div>
    <div class="row" data-state="captions-paused">C · ${T('旁白暂停', 'Narration paused')}</div>
    <p class="note">${T('在批准前，App 只在已有的位置显示结果：检定结果写在站点完成行（「✓ 成了 / 大成功」），缺物品时轻提示「需要铜钥匙」，掷骰页的说明行带上加值。', 'Until approved, the app shows results only where pages already have a slot: the done-stop line (“✓ Made it / Critical”), a toast “Needs the brass key”, and the bonus in the D20 kit’s verdict line.')}</p>`;

  const check = (n, mood) => {
    const bonus = [[T('猫爪贴纸', 'Paw sticker'), 1], [T('铜钥匙', 'Brass key'), 2], [T('角色 · 探路人', 'Role · scout'), 1]];
    const add = bonus.reduce((s, b) => s + b[1], 0);
    const total = n + add;
    const verdict = mood === 'crit'
      ? `<div class="verdict crit" data-native="inline status (no alert)"><b>${T('大成功', 'Critical success')}</b> · ${T('天然 20。翻上墙头，看见了整条弄堂。背包 +1 · 老电影票', 'Natural 20. On top of the wall you see the whole lane. Backpack +1 · old cinema ticket')}</div>`
      : mood === 'fumble'
        ? `<div class="verdict no"><b>${T('大失败', 'Critical failure')}</b> · ${T('天然 1。手一滑，只好绕到后门 —— 故事从另一边继续。', 'Natural 1. Your hand slips; you go round to the back door — the story carries on from there.')}</div>`
        : `<div class="verdict ${total >= 12 ? 'ok' : 'no'}"><b>${total >= 12 ? T('成了', 'Made it') : T('没过', 'Missed')}</b> · ${T(`掷出 ${n} + ${add} = ${total}，需要 ≥ 12`, `Rolled ${n} + ${add} = ${total}, needs 12`)}</div>`;
    return `<div class="card" data-native="sheet.large (stop sheet) · existing kit layout">
      <div class="k">${T('第 3 站 · D20 检定', 'Stop 3 · D20 check')}</div>
      <div class="t">${T('翻过院墙看一眼（难度 12）', 'Climb the wall for a look (target 12)')}</div>
      <div style="margin:12px 0">${d20(n, mood === 'fumble' ? 'lost' : '')}</div>
      <div class="mods" data-native="HStack chips (read-only) · VoiceOver: “bonus plus 4: …”">${bonus.map((b) => `<span class="mod">${esc(b[0])} <b>+${b[1]}</b></span>`).join('')}</div>
      <div class="sum"><span>${T('掷骰 + 加值', 'Roll + bonus')}</span><b>${n} + ${add} = ${total}</b></div>
      ${verdict}
      <span class="cta" data-native="borderedProminent · haptic success">${T('继续', 'Continue')}</span>
    </div>
    <p class="note">${T('加值行只列出这次真正起作用的物品和角色；没有加值时整行不出现，页面和现在完全一样。', 'The bonus row lists only what counts for this check; with no bonus the row is absent and the page is exactly as today.')}</p>`;
  };

  const gated = () => `<div class="card" data-native="sheet.medium (stop sheet)">
      <div class="k">${T('第 4 站 · 就在前方', 'Stop 4 · just ahead')}</div>
      <div class="t">${T('锁着的后门', 'The locked back door')}</div>
      <div class="lock" data-native="Label (systemImage: lock) · inline">${I('gp-backpack', 18)} ${T('需要「铜钥匙」· 在第 2 站得到', 'Needs the brass key · from stop 2')}</div>
      <span class="cta dim" data-native="button disabled">${T('到了，开始', 'I’m here, start')}</span>
      <span class="cta" style="background:rgba(255,255,255,.12);color:var(--ink)" data-native="bordered (secondary)">${T('先去第 2 站', 'Go to stop 2 first')}</span>
    </div>
    <p class="note">${T('完成后钥匙会被用掉（背包里消失并轻提示）。', 'Finishing the stop uses the key up (it leaves the backpack with a toast).')}</p>`;

  const bag = () => {
    const items = [[T('猫爪贴纸', 'Paw sticker'), T('全部 +1', 'All +1')], [T('铜钥匙', 'Brass key'), T('攀爬 +2', 'Climb +2')], [T('桂花糕', 'Osmanthus cake'), T('可使用', 'Usable')], [T('老电影票', 'Cinema ticket'), '']];
    return `<div class="card" data-native="sheet.large (bag sheet) · existing layout">
      <div class="row" style="justify-content:space-around;background:none;cursor:default">${stat('♥ 5', T('生命值', 'Lives'))}${stat('✦ 14', T('体力', 'Stamina'))}${stat('★ 3', T('幸运', 'Luck'))}</div>
      <div class="bag">${items.map((x) => `<div>${x[1] ? `<span class="badge">${esc(x[1])}</span>` : ''}${esc(x[0])}</div>`).join('')}${'<div class="empty"></div>'.repeat(5)}</div>
    </div>
    <p class="note">${T('唯一的变化：格子右上角的小标，说明这件物品有什么用。轻点后的「使用 / 收着 / 丢弃」不变；不能使用的物品「使用」会提示“现在用不上”。', 'Only change: a small badge saying what the item does. The use / keep / drop sheet is unchanged; “use” on a non-usable item says it is no use yet.')}</p>`;
  };

  const captions = (paused) => `<div class="story">${T('永嘉路的红砖墙后面，有人在晾一件旧旗袍。白袜团长蹲在墙头，尾巴一甩一甩，像在数你走了几步。', 'Behind the red-brick wall of Yongjia Road someone is airing an old qipao. Captain White Socks sits on the wall, tail flicking, as if counting your steps.')}</div>
    <div class="cap" data-native="safeAreaInset(edge: .bottom) · Text (Dynamic Type) · Button pause/resume · VoiceOver reads the line once">
      <div class="line"><div class="who">${T('旁白 · 第 1 站', 'Narrator · stop 1')}${paused ? ` · ${T('已暂停', 'paused')}` : ''}</div>${T('白袜团长蹲在墙头，尾巴一甩一甩……', 'Captain White Socks sits on the wall, tail flicking…')}</div>
      <button data-state="${paused ? 'captions' : 'captions-paused'}" aria-label="${paused ? T('继续旁白', 'Resume narration') : T('暂停旁白', 'Pause narration')}">${paused ? '▶' : 'Ⅱ'}</button>
    </div>
    <p class="note">${T('只在「旁白」打开时出现；静音键开着时只显示字幕不出声；下一站的旁白接着这一站继续，不从头读。', 'Shown only with narration on; with the silent switch on it shows captions without sound; the next stop carries on from here instead of starting over.')}</p>`;

  const esc = P.esc || ((s) => String(s));

  P.page({
    id: 'review-o2-story',
    title: T('故事玩法深度', 'Story depth'),
    area: 'review',
    route: null,
    states: ['normal', 'check', 'check-crit', 'check-fumble', 'gated', 'bag', 'captions', 'captions-paused'],
    nav: { title: T('故事玩法 · 提案', 'Story games · proposal') },
    render: ({ state }) => {
      const body = {
        check: () => check(9, 'ok'), 'check-crit': () => check(20, 'crit'), 'check-fumble': () => check(1, 'fumble'),
        gated, bag, captions: () => captions(false), 'captions-paused': () => captions(true)
      }[state] || overview;
      return css + `<div class="o2">${body()}${state !== 'normal' ? back : ''}</div>`;
    }
  });
})(window.Proto);
