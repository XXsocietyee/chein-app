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
| activity-detail | live ref | pass | Stamp hero, meta, stats, 时间与地点 card and 报名 · ¥68 match. Heart and more buttons filled white circles; HTML dark outline circles. |
| activity-detail@live | live | FAIL | Hero stamp is an empty grey box. Heart button, 评分 stat and the 报名截止 line under the date are missing compared with the normal HTML. |
| activity-detail@live-empty | live | pass | Real-looking empty view: 活动不存在 / 可能已被主办方删除 / 看看其他活动. |
| activity-detail@live-ended | live | FAIL | Same empty grey hero; only 已报名 stat; disabled 活动已结束 button fine. |
| activity-detail@live-error | live | pass | Clear error view with 重试. |
| address-list | live ref | FAIL | 新增参与人信息 is pinned to the bottom; HTML places it in the flow right under the list hint. 编辑 white instead of red (allowed). |
| address-list@live | live | FAIL | Test-like names 林一 / 周二 with phones 139****0001 / 137****0002; phone format lacks the spaces of HTML (138 **** 8001). Same pinned button. |
| badge-3d | sample | doubtful | Coin shows its back face (夜行者 2026.11.02) while HTML shows the front with 夜; possibly caught mid-turn. Silver coin fine. Rest matches. |
| badges | repaired | pass | Same structure, ring, grid, texts. Seals grey as per colour rule. |
| badges@empty | repaired | pass | Same empty state, texts and button. |
| badges@live | live | doubtful | Layout matches. First badge shows glyph 开, normal state shows 场; 主理人 locked tile absent (may be data). Check glyph source. |
| checkout | repaired | FAIL | 合计 row fades under a bottom gradient; 包含 section not visible above pay button. Consent row (reference old: in source) added. |
| checkout@error | repaired | pass | Same error layout and texts; retry grey instead of red (allowed). |
| citynode-code | live ref | pass | QR card, close button, countdown and hint match. |
| citynode-code@live | live | pass | Same as HTML normal with a live QR and countdown. |
| club-customer-detail | sample | FAIL | 已退款 status dot in 参与记录 is red; red is only for errors and destructive actions. Rest matches. |
| club-event-ops | repaired | FAIL | Top left shows a 取消 text button where HTML has a round back chevron. 本场管理 card lacks the 主持小费 row (still in HTML source). |
| club-payout | sample | pass | Rows, hint and 同意并绑定 match. |
| club-topic-detail | repaired | pass | Hero, avatar, tags, four action circles, 核销 stats, 主题 card and bottom button match. |
| club-topic-detail@reviewing | repaired | no reference | Plausible: 审核中 badge, 核销 hidden, grey 等待审核中 button. 退出与暂停规则 link overlaps the theme card's subtitle line (3 章 · 7 站). |
| collection-book | repaired | pass | Same card, stats row, stamp grid and texts. |
| complaint | live ref | pass | Form rows, content field with 0/500, contact field, disabled submit, 处理进展 card match. Progress text wraps to two lines (longer text). |
| complaint@live | live | pass | Equals normal (known); shows a real-looking form with one filled progress entry. |
| crop | sample | pass | Crop grid, zoom control and 取消 / 还原 / 选取 match. |
| growth | repaired | doubtful | Layout matches, but HTML normal is the new-player state (0 积分, 新玩家, empty badges); app shows filled data (450, 城市探索者, three badges). Wrong fixture for this state. |
| growth@live | live | pass | Layout matches HTML. Minor: name has no level line under it; 开始在场 badge glyph is 开 (HTML 场). |
| invite | live ref | pass | Total, avatars, three stats, month groups, rows, 待解锁, 加载更多 match. Point amounts white instead of red (allowed). |
| invite@live | live | FAIL | 积分余额 stat (third column) missing; stats row has only 已邀请 and 已到账. 11月 header shows 1 人 instead of a points sum. |
| lead-group | sample | pass | Segment pill, 10 / 12 counter, 未到 line, member grid and 未到 2 人 match. |
| leaderboard | repaired | pass | Tabs, chips, podium, rank list and own row match. Rank badges grey, letter circles coloured (allowed). |
| leaderboard@live | live | pass | Same layout as HTML normal with live numbers; own row (9) separated as in HTML. |
| my-data-copy | sample | pass | Card stack, title, list, 申请副本 match. |
| my-data-copy@confirm | sample | pass | 身份验证 sheet with six code boxes and hint; system number pad shown above (native). |
| my-teams | repaired | pass | Header buttons, segmented tabs, invite row, empty text and button match. Back chevron plain here, round elsewhere. |
| my-teams@empty | repaired | pass | Same as HTML empty state (HTML empty also shows the invite). |
| my-teams@live | live | pass | Four counts row, tabs, 我带的队 / 已通过 / 审核中 group cards match HTML source (counts row is in source). |
| official-detail | repaired | pass | Stamp hero, seal, meta, stats, intro stamps and 报名 match. Back chevron plain while share is a round button (HTML: both round). |
| official-detail@live | live | FAIL | Hero stamp is an empty grey box (no image). 剩余 stat missing. 活动介绍 is a text paragraph, not the stamp carousel. Date 12月1日 – 12月31日 vs HTML 12.01 — 12.31. 任务 header under 报名. |
| official-detail@live-empty | live | pass | Real-looking empty view: 活动内容不可用 / 活动可能已下线 / 看看其他活动. Same header style as error. |
| official-detail@live-error | live | pass | Clear error view with 重试; nothing cut off. |
| official-detail@live-joined | live | FAIL | Same faults as @live: empty grey hero, no 剩余 stat, paragraph instead of carousel. Disabled 已报名 button fine. |
| official-detail@share | repaired | FAIL | Share sheet has 3 items (发给朋友, 分享到..., 复制链接); HTML has 微信好友, 朋友圈, 复制链接, 生成海报, 保存... Poster and save actions missing. |
| participant-pick | sample | pass | Check list, hint, 新增参与人 row, 确认 · 1/1 match. Add row grey instead of red (allowed). |
| pickup-teams | repaired | pass | Bubble layout, distances, avatars and 创建队伍 match. Top-right icon is a keyboard, HTML a message box: check icon. Subtitle slightly smaller. |
| pickup-teams@live | live | FAIL | 邀请好友 bottom button runs edge to edge with no side margin and clipped corners; every other bottom button is inset. Lobby circle view otherwise plausible. |
| privacy | repaired | FAIL | 同意记录 row icon is an empty grey square (missing glyph). Subtitle 用当前位置确定首页城市 differs from HTML and source 打开首页时按位置切换城市. |
| privacy@live | live | FAIL | 附近的人与位置模糊 card missing at top. Same empty 同意记录 icon and changed subtitle. 我的待审媒体 section is in source (ok). |
| privacy@usage-on | repaired | FAIL | Same empty 同意记录 icon and changed 首页城市自动定位 subtitle; toggles otherwise match. |
| profile-edit | live ref | pass | Cover, avatar with edit badge, 更换背景, three groups, tag chip and 保存 match. |
| profile-edit@live | live | FAIL | 更换背景 button under the name is missing. Rest matches (phone shown masked, tags 城市漫步 / 解谜). |
| report | live ref | pass | Reason list, subtitles, hint and disabled 下一步 match. |
| report-detail | repaired | pass | Header card, notes, conclusion, your note and timeline match. Last step date 12-05 is before 12-09 (fixture data). |
| report-detail@appeal-fail | repaired | no reference | Plausible error sheet; body repeats the title (申诉没有提交成功) before 请稍后再试. |
| report-detail@appeal-unknown | repaired | no reference | Plausible sheet 还没确认申诉是否提交 with 稍后再看 / 再试一次; layout clean. |
| report-list | live ref | FAIL | Rows 2 and 3 read 预计 12月12日 18:00 前给出结论; HTML and source shorten it to 12月12日 前出结论. |
| report-list@live | live | FAIL | Same long 预计 ... 前给出结论 text in row 2; otherwise list, tabs and 已经到底了 fine. |
| report@live | live | pass | Same layout; title 举报用户 follows source (举报 + target). |
| roam-history | live ref | FAIL | 那年今日 chip missing (2 of 3 chips). Stats row: 13.6 km runs into the 4 of 次漫游 with almost no gap. |
| roam-history@live | live | FAIL | Same: no 那年今日 chip; 21.4 km nearly touches 6. List cards match HTML. |
| roam-passport | live ref | pass | Streak card, city passport grid, stats, 我的 list match. Stats 12.6 km sits tight against 7. |
| roam-passport@live | live | FAIL | 城市护照 stamp card with 下一枚 row is missing between streak card and stats. 21.4 km almost touches 9. |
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
| signed-in-devices | live ref | pass | Device hero, other devices list, 退出 buttons, bottom button match. |
| signed-in-devices@live | live | doubtful | Layout matches. iPad Air row uses the phone icon. |
| station-codes | sample | FAIL | Top left is a back chevron, HTML a close ✕. Layout segment spans full width, HTML a compact centred pill. Sheet grid matches. |
| team-create | repaired | pass | Session row, 队名 field with 0/12, size segment, toggle and disabled 创建队伍 match. Back chevron plain, HTML round. |
| team-create@live | live | FAIL | 队名 text field and its 0/12 counter are missing between the session row and 队伍人数. |
| team-detail | repaired | pass | Status line, session card, members/stats card, 公开招募 toggle, applications match. 拒绝 red (destructive, allowed). |
| team-detail@live | live | FAIL | Session card (外滩夜行 thumbnail row) and 邀请 3 天后失效 line missing; application rows lack the ticket/time line. |
| team-detail@visitor | repaired | no reference | Plausible visitor view: share button, members list, no applications. Nothing cut off. |
| team-join | repaired | FAIL | No reference. Invite sheet: the stamp card (12·20 19:30) is cut off behind the 婉拒 / 加入 buttons. |
| team-join@live | live | FAIL | Invite sheet has no inviter name or note (generic group icon). Stamp card bottom is hidden behind 婉拒 / 加入. Background invite row title wraps to two lines and pushes its subtitle out. |
| tools-monthly-recap | sample | doubtful | Chart shows 4 weeks without gaps between bars; week 1 bar has no value label; HTML has 5 weeks with spaced bars. Route items share one card, HTML one card each. |
| user-profile | repaired | doubtful | Layout matches. Location icon looks like a filled circle with a mark, not the HTML pin. Share and more sit in one capsule, HTML two round buttons. |
| user-profile@live-member | live | doubtful | Layout matches normal. Lv.4 · 苏州河摄影社 line and share button missing (maybe data); same odd location icon. |
| user-profile@normal | repaired | doubtful | Same as user-profile (no reference): odd location icon, joined share/more capsule. |
| user-profile@self | repaired | no reference | Plausible own profile with 编辑资料; same odd location icon. |

## Part 2

| Page@state | Why chosen | Verdict | What is different |
|---|---|---|---|
| ar-import | no live | no reference | Plausible form. 类型 row is half hidden under the bottom fade, with the red hint 预览图、名称、类型必填 squeezed right above the button. Preview tile very tall and narrow. |
| crew-diary | no live | pass | Header, club tabs, photo strip, stats, week strip and diary rows match. Day dots white instead of red (allowed). |
| game-import | no live | pass | Fields, tiles, counters and two buttons match; 简介 counter 0/200 hidden under bottom fade. Help icon plain, HTML a round button. |
| game-recap | no live | pass | Progress bar, title, route with seals, stats and map number match; route white instead of red (allowed). |
| invoice-apply | no live | FAIL | Row 街头寻味猎人 · 单人通行证; HTML and source say 单人票. Footnote under 暂不可申请 overlapped by 提交申请 (also in HTML). |
| invoice-detail | no live | pass | Amount, status, progress, invoice and order cards match. 开票单位 row lost its chevron. |
| invoice-list | no live | pass | Header button, filter tabs, list rows, statuses and 申请开票 match; statuses use shape marks instead of colour dots. |
| invoice-list@empty | no live | pass | Same empty state and button. |
| invoice-title-edit | no live | pass | Segment, three fields with hints and counter, toggle, disabled 保存 match. Help icon round, back plain (HTML both round). |
| invoice-titles | no live | pass | List with 默认 tag, hint, 新增抬头 match. |
| journey-landing | no live | FAIL | Rules list: third row 分数合计 fades out behind the bottom button; HTML shows all three rows above it. Rest matches. |
| journey-landing@directions | no live | no reference | 导航 popover with 苹果地图 / 高德地图 over the bottom button; readable, the button shows through as a white blur. |
| journey-promo | no live | pass | Three earnings rows, 成交 and 我的邀请链接 groups match. |
| journey-seats | no live | pass | Cover card, identity row, player seats with 房主 tag, mode cards and 去起点 match. |
| journey-settle | no live | pass | Seal, status line, title, stats, 本局 list, 评价与分享 / 完成 match. Seal grey, status white (allowed). |
| journey-xmas-city | no live | FAIL | Theme colours kept (fine). The hint 点地图上的路线，或下面的一条 beside 2 / 9 图鉴 is missing (in source). |
| official-route | no live | doubtful | Layout matches, but data differs: route 老城慢行 with first stop named 第一站 (looks like a placeholder name). 老门柱 row has no chevron. |
| official-routes | no live | FAIL | Route meta uses 4 km · 1 小时 30 分; HTML and source write 公里 (上海 · 1.8 公里 · ...). Only 2 city routes vs 3. Stamp carousel matches. |

