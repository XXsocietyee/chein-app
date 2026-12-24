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

