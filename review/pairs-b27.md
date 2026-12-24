# Batch 27 parity review (pictures of 12-22)

Left half = approved HTML, right half = app in simulator (system appearance dark). Status: in progress.

- Part 1: `parity-pairs/ui/batch-1222-b27` @ b359bb9feb2d1d02f59583b4135a56cb8a201c0c
- Part 2: `parity-pairs/ui/batch-1222-b27-p2` @ 221f4d0fbe9ca9d9950c353a7bd3400668c62dfa
- Parts 3 and 4: not yet published when this run started
- HTML source checked for texts: `proto/studio-1221` @ f90cb11e8777fe25e85361f6548d1ebf576372ed

## Part 1

Selection: every @live picture; all states of the 19 repaired pages; the normal picture of each @live page is opened as layout reference and judged too. Sample: the 46 remaining pages (not repaired, no @live state), sorted by name, every fifth (5th, 10th, ...), all their states: badge-3d, club-customer-detail, club-payout, crop, lead-group, my-data-copy, participant-pick, station-codes, tools-monthly-recap.

| Page@state | Why chosen | Verdict | What is different |
|---|---|---|---|
| about | repaired | pass | Matches. Minor: back button is a round glass button, HTML a plain chevron (checkout uses plain chevron: inconsistent). |
| badges | repaired | pass | Same structure, ring, grid, texts. Seals grey as per colour rule. |
| badges@empty | repaired | pass | Same empty state, texts and button. |
| badges@live | live | doubtful | Layout matches. First badge shows glyph 开, normal state shows 场; 主理人 locked tile absent (may be data). Check glyph source. |
| checkout | repaired | FAIL | 合计 row fades under a bottom gradient; 包含 section not visible above pay button. Consent row (reference old: in source) added. |
| checkout@error | repaired | pass | Same error layout and texts; retry grey instead of red (allowed). |
| club-event-ops | repaired | FAIL | Top left shows a 取消 text button where HTML has a round back chevron. 本场管理 card lacks the 主持小费 row (still in HTML source). |
| club-topic-detail | repaired | pass | Hero, avatar, tags, four action circles, 核销 stats, 主题 card and bottom button match. |
| club-topic-detail@reviewing | repaired | no reference | Plausible: 审核中 badge, 核销 hidden, grey 等待审核中 button. 退出与暂停规则 link overlaps the theme card's subtitle line (3 章 · 7 站). |
| collection-book | repaired | pass | Same card, stats row, stamp grid and texts. |
| growth | repaired | doubtful | Layout matches, but HTML normal is the new-player state (0 积分, 新玩家, empty badges); app shows filled data (450, 城市探索者, three badges). Wrong fixture for this state. |
| growth@live | live | pass | Layout matches HTML. Minor: name has no level line under it; 开始在场 badge glyph is 开 (HTML 场). |
| leaderboard | repaired | pass | Tabs, chips, podium, rank list and own row match. Rank badges grey, letter circles coloured (allowed). |
| leaderboard@live | live | pass | Same layout as HTML normal with live numbers; own row (9) separated as in HTML. |
| my-teams | repaired | pass | Header buttons, segmented tabs, invite row, empty text and button match. Back chevron plain here, round elsewhere. |
| my-teams@empty | repaired | pass | Same as HTML empty state (HTML empty also shows the invite). |
| my-teams@live | live | pass | Four counts row, tabs, 我带的队 / 已通过 / 审核中 group cards match HTML source (counts row is in source). |
| official-detail | repaired | pass | Stamp hero, seal, meta, stats, intro stamps and 报名 match. Back chevron plain while share is a round button (HTML: both round). |
| official-detail@live | live | FAIL | Hero stamp is an empty grey box (no image). 剩余 stat missing. 活动介绍 is a text paragraph, not the stamp carousel. Date 12月1日 – 12月31日 vs HTML 12.01 — 12.31. 任务 header under 报名. |
| official-detail@live-empty | live | pass | Real-looking empty view: 活动内容不可用 / 活动可能已下线 / 看看其他活动. Same header style as error. |
| official-detail@live-error | live | pass | Clear error view with 重试; nothing cut off. |
| official-detail@live-joined | live | FAIL | Same faults as @live: empty grey hero, no 剩余 stat, paragraph instead of carousel. Disabled 已报名 button fine. |
| official-detail@share | repaired | FAIL | Share sheet has 3 items (发给朋友, 分享到..., 复制链接); HTML has 微信好友, 朋友圈, 复制链接, 生成海报, 保存... Poster and save actions missing. |
| pickup-teams | repaired | pass | Bubble layout, distances, avatars and 创建队伍 match. Top-right icon is a keyboard, HTML a message box: check icon. Subtitle slightly smaller. |
| pickup-teams@live | live | FAIL | 邀请好友 bottom button runs edge to edge with no side margin and clipped corners; every other bottom button is inset. Lobby circle view otherwise plausible. |
| privacy | repaired | FAIL | 同意记录 row icon is an empty grey square (missing glyph). Subtitle 用当前位置确定首页城市 differs from HTML and source 打开首页时按位置切换城市. |
| privacy@live | live | FAIL | 附近的人与位置模糊 card missing at top. Same empty 同意记录 icon and changed subtitle. 我的待审媒体 section is in source (ok). |
| privacy@usage-on | repaired | FAIL | Same empty 同意记录 icon and changed 首页城市自动定位 subtitle; toggles otherwise match. |
| report-detail | repaired | pass | Header card, notes, conclusion, your note and timeline match. Last step date 12-05 is before 12-09 (fixture data). |
| report-detail@appeal-fail | repaired | no reference | Plausible error sheet; body repeats the title (申诉没有提交成功) before 请稍后再试. |
| report-detail@appeal-unknown | repaired | no reference | Plausible sheet 还没确认申诉是否提交 with 稍后再看 / 再试一次; layout clean. |
| roam-record | repaired | pass | Date, title, stylised map with 回放, stats grid, places list, share button match. Date line white instead of red (allowed). |
| roam-record@live | live | FAIL | Real system map replaces the stylised route card; 回放 chip, header share button and bottom 分享这次漫游 button are all missing. |
| roam-record@walk-share | repaired | doubtful | Same controls and texts. Close button moved from above the title to the sheet's top left; map is a blue system map, HTML a dark grey map. |
| settings | repaired | pass | Profile card, two grouped lists, section header, row icons (grey) and counts match. |
| settings@en-ax5 | repaired | no reference | Largest text size: profile card and rows wrap but stay readable; nothing overlaps. Row chevron drops below the text. |
| settings@howto | repaired | pass | Sheet title, four steps, 开始探索 match. HTML's round confirm button at top right is absent (close only); minor. |
| settings@live | live | pass | Same as HTML password states: 隐私与定位 then 登录密码 · 未设置. Avatar is a grey placeholder (no photo in live data). |
| settings@password-set | repaired | pass | Picture taken scrolled down, so the top is not compared; 登录密码 · 已设置 row and the rest match. |
| settings@password-unset | repaired | pass | As password-set with 未设置; scrolled down. |
| settings@signed-out | repaired | FAIL | 隐私与消息 group lacks the AI 对话记录 row that HTML shows after 隐私与定位. Rest matches. |
| settings@widget-howto | repaired | FAIL | No reference. The search-step illustration truncates its widget text to 17… (cut off). Otherwise plausible sheet. |

