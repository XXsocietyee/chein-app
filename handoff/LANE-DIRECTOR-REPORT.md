# 活动导演台 — Phase 1 report (exact restoration of the owner's Figma frames)

Branch `proto/director-xcx`, pushed after each commit.

Ground truth: `proto/refs/figma-director/*.png` (Figma file ui22uHhyEunUJPuZNGZ5uf, section ① 管理员视角), above the mini-program.
Behaviour source (read-only): XXsocietyee/chengyin `feature/promo-code-fx`, `chengyinhub-xcx/pages/club/topic-detail`.

Only `proto/pages/clubs-b/club-director.js` changed, plus added keys in `proto/i18n.js`. No other page, no `proto.js`, no
`proto.css`. All styles are scoped (`.cdirect-*`, `.screen[data-page="club-director"]`, `.sheet:has(.cdirect-sheet)`,
`.dialog.cdirect-t2`). No UI sounds, no CDN. `node vm.Script` passes on the page and `i18n.js`; `python3 build_manifest.py`
→ 116 page modules, manifest unchanged.

## How it was checked

Every frame was compared side by side with a Playwright shot of the phone (402 × 874), measuring colours and positions from
the PNGs. The palette comes straight from the frames: page `#0A0A0B`, cards `#1C1C1E`, sheet rows `#2A2A2C`, stat cards
`#3B3B3D`, round buttons and chips `#4D4D4D`, white `#F8F8F8`, text `#B7B7B7` / `#919191`, green `#12B886`, orange `#D58300`,
red `#E5484D`, switch `#22C55E`, sheet glass `rgba(28,28,30,.82)` + blur 12 (= `#171719` on black).

Click-through (Playwright, every `data-cb` / `data-sheet` / `data-state` / `data-push` in all ten states, then every
control inside all eleven sheets): every control opens its sheet / dialog, flips its state, pushes its page or toasts.
No 「未定义」 toast and no page errors.

Bug fixed on the way: the WIP's dialog `MutationObserver` called `classList.remove('cdirect-t2')` on every class change.
Removing an absent class still writes the attribute, so it re-fired itself forever and froze the page the first time any
dialog closed. It now removes the class only when it is there.

## Frame → state / sheet → status

| Frame | Where in the prototype | Status |
| --- | --- | --- |
| H4 活动详情 · 进行中 (main) | state `running` (also `live`, `normal`, `paused`, `unknown`; club detail 「已开始」 and club ops push here) | **done**. Hero gradient 241 px, 64 px cover with 3 px ring, 进行中 pill with green dot, 22 px title, date row (calendar + clock icons), tags 经典定向 / 本场 24 人, four 52 px round buttons 商家/成员/团码/更多, 核销 + 台账 ›, three 84 px stat cards 13/11/24, 主题 card (96 px cover, 剧情已写 / 玩法 7/7, 打开剧情与玩法 ›), 接下来 card with two sessions and 俱乐部包团 / 自由到店 pills, fixed bottom bar: hairline, ⓘ 退出与暂停规则 ›, white 55 px 结束活动 pill. |
| H3 已确认未开始 | state `confirmed` (also `not-started`) | **done**. 已确认 pill, no 核销 block, primary 开始准备 → D1. |
| H5 已结束 | state `ended` (reached from D2) | **done**. Grey-dot 已结束 pill, stats 0/24/24, primary 查看结算报告 → D9. |
| H6 进行中 · 自发布 | state `selfrun` | **done**. Same as H4, primary 去核销 → 核销台账 (`club-checkin`). |
| D1 准备总览 | state `preparing` (from H3 开始准备) | **done**. 站点准备 (3 stops, 已准备 / 未准备), 队伍与角色 (已组队 → D5, 角色已分配 / 待分配 → D6), white 开始活动 + orange blocker line. 开始活动 toasts the blocker (1 stop not ready). |
| D2 结束活动 · T2 | dialog from H4 结束活动 | **done**. 311 px, r18, `#4D4D4D`, left-aligned title/body, 再想想 (`#252527`) + red 结束活动; no ✕. Confirm → `ended`. |
| D4 章节控制 | sheet `chapter` | **done** (entry is a gap, see below). |
| D5 队伍进度 | sheet `teams` (D1 已组队, tools row) | **done**. |
| D6 角色分配 · 接管 | sheet `roles` (D1 rows, tools row) | **done**. Member pick, role chips, 接管 row, 确认分配. |
| D7 定向广播 | sheet `broadcast` (tools row) | **done** (entry is a gap, see below). 范围 chips 全部/队伍/角色 switch the list, team rows toggle 已选/选择, preview count follows, 确认发送 disabled with no audience or no text. |
| D8 现场事件 | sheet `incident` | **done** (entry is a gap, see below). |
| D9 活动复盘 | state `recap` (from H5 查看结算报告) | **done**. 漏斗 24/18/16, 完成情况, 榜单 (tap toggles 显示榜单 / 不显示榜单), caption. |
| E1 场次系列 | state `series` (from C3 场次管理) | **done**. 日期清单, 重复方式, 容量与候补, 本场管理. |
| E2 取消本场 · T2 | dialog from E1 取消本场 | **done**. Confirm marks the row 已取消. |
| 定向广播 · 双层全屏叠层 | sheet `broadcastLayer`, opened from C1's 定向广播 row on top of C1 | **done, dark** (see gaps). ‹ goes back one layer to C1, ✕ closes both; chips, list, 内容, preview, 发送 pinned at the bottom. |
| J8 退出与暂停规则 | sheet `rules` (bottom bar link on every H state, C3 row) | **done**. Tall sheet, no ✕ (frame has none; scrim / drag closes). Orange and red rule titles as in the frame. |
| J6 出示团码 | sheet `code` (团码 round button) | **done**. The frame's white square is a placeholder; a drawn QR fills it. |
| C1 成员 | sheet `members` (成员 round button) | **done**. 已售 3 / 待核销 1 / 已核销 1, four equal filter chips (they filter), member rows with copy buttons, note, 8 px band, 定向广播 entry → two-layer broadcast. |
| C2 商家 | sheet `merchants` (商家 round button) | **done**. |
| C3 更多 | sheet `more` (更多 round button) | **done**. Five rows (编辑主题内容 toast, 剧情与玩法 → `club-topic-story`, 核销台账 → `club-checkin`, 场次管理 → E1, 退出与暂停规则 → J8), three working switches, band, red 结束主题 → T2 confirm, footnote. |
| 00 流程与弹层规则 | — | Followed: T1 = title left + plain ✕ right, glass .82 + blur 12; T2 = no ✕, 311 wide, r18, `#4D4D4D`; T3/T4 = ‹ one step, ✕ whole task. |

Other states kept from before: `loading` (skeleton), `error` (导演台读取失败), `network` (网络连接失败), `empty`
(还没有可管理的活动局). No frame exists for them.

## Gaps (Phase 1)

- **No Figma entry for D4 / D7 / D8 (and only D1 for D5 / D6).** H4 shows no button for them. Following the mini-program
  (`ctd-tools`, the only entry there), `running` has a row of small grey chips under 接下来: 手动解锁章节 / 队伍进度 /
  角色分配 / 现场事件, plus 定向广播 for the single-layer D7. It sits in H4's empty band above the bottom bar, so no frame
  element moves. Owner: say where these should live.
- **Two-layer broadcast is drawn dark.** The frame is light (`#EEEEEE`, black chips and button). The 00 README flags the
  light theme-merchant look as a bug ("与俱乐部端全暗不一致"), so the structure is copied and the colours are D7's.
  The layer sits on C1, so the frame's greyed 主题工作台 under-layer is C1 here.
- **H3 / H5 / H6 empty bands not copied.** Those frames have 40–85 px of empty space before 主题 and 接下来 that H4 does
  not have (probably hidden auto-layout blocks). H4's spacing is used for all four.
- **Cover placeholders** (hero cover, 主题 card, 团码) are grey boxes in Figma; the prototype shows the theme cover image
  and a drawn QR.
- **Back button**: the phone shell draws its own 44 px glass back button; the frame's is 32 px. Not duplicated (rule: no
  second back button).
- **Separator dot**: the frames' " · " renders wider in Figma's font than in the phone font. Copy text is the same.
- **Status bar**: frames have a 48 px status bar and the phone 54 px, so the hero starts 6 px lower.
- **English**: the section label 主题 uses the existing dictionary entry ("Themes"); keys can only be added, not changed.

## Phase 2 — app adjustments (listed, not applied)

1. Decide the D4 / D7 / D8 entries (the frames have none; the tools chip row is the mini-program's stop-gap).
2. Single source for the D7 broadcast: the frames show it twice (T1 D7 with 范围 + 确认发送 + footnote, and the T3 layer
   from C1 with ‹ + 发送). Pick one copy and one button label.
3. 结束活动 confirm copy: Figma D2 says 「确认结束活动? / 结束后将停止玩家继续提交,并等待服务端生成复盘。」; the
   mini-program says 「结束这场活动？ / 结束后不能再核销、不能再改队伍与角色；…此操作不可撤销。」. The prototype follows Figma.
4. 接下来: the mini-program shows 管理场次 › on the section head when the user can manage sessions; Figma has it only in
   C3 (场次管理). Prototype follows Figma.
5. Mini-program sections not in any frame: 集合时间 + 修改, 排行榜 (隐藏/显示榜单), 通用玩法现场运营, 默认结局收尾,
   写入结果未知 banner, 复制复盘数据. Not drawn in Phase 1.
6. Mini-program 「导演台已结束 = 复盘整页态」 replaces the H body; Figma keeps H5 and opens D9 from 查看结算报告. Align.
7. Round-button icons: mini-program uses discover-shop / … / more; Figma uses cup / people / rounded square / pencil.
8. Light theme-merchant styling on game-director (00 README note) — the app should be dark everywhere.
9. Text-entry sheets: `proto.js` forces any sheet with a field to full height; this page overrides it locally so D7 stays a
   half sheet as in the frame. A framework-level rule would be cleaner.
10. Review note in `00-review-status.js` still reads `按小程序还原：topic-detail 导演台`; not touched (no other page in
    scope). It could say 「按 Figma 还原」.
