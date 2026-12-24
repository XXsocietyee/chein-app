# Batch 27 parity review (pictures of 12-22)

Left half = approved HTML, right half = app in simulator (system appearance dark). Status: parts 1, 2, 3 and 4 done.

- Part 1: `parity-pairs/ui/batch-1222-b27` @ b359bb9feb2d1d02f59583b4135a56cb8a201c0c
- Part 2: `parity-pairs/ui/batch-1222-b27-p2` @ 221f4d0fbe9ca9d9950c353a7bd3400668c62dfa
- Part 3: `parity-pairs/ui/batch-1222-b27-p3` @ 9ee49d5a86bf4ab0b3978a4410a9e50bb8a8d2fa (pictures of ui/batch-1222-b27-p3 @ 389ad6f1)
- Part 4: `parity-pairs/ui/batch-1222-b27-p4` @ efeae503c30335e157e4a2ac042bb26b14d97560 (pictures of ui/batch-1222-b27-p4 @ 389ad6f1)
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

Selection: every @live picture with the normal picture of its page as layout reference (judged too, `live ref`); all states of the 36 pages without an @live state (`no live`); all other states of pages whose normal picture was doubtful at first sight (`doubtful page`: info-guide, journey-report, my-projects, place-card, publish-topic). Sample: the 13 pages with @live that still had unjudged states (info-detail, info-guide, journey-report, my-projects, my-templates, place-card, poi-detail, publish-topic, template-detail, template-shelf, topic-detail, topic-template-detail, topic-tickets), sorted by name, every fifth: my-templates, template-shelf (all their other states). Not opened in part 2 (not selected): info-detail@error, info-detail@missing-param, poi-detail@completed, poi-detail@error, template-detail@error, template-detail@mine, template-detail@signed-out, topic-detail@applied, @ended, @error, @runs, @share, @signed-out, @sold-out, topic-template-detail@error, topic-tickets@empty, topic-tickets@error. Part 1: the 51 states of the 37 unsampled pages without @live were not selected.

| Page@state | Why chosen | Verdict | What is different |
|---|---|---|---|
| ar-import | no live | no reference | Plausible form. 类型 row is half hidden under the bottom fade, with the red hint 预览图、名称、类型必填 squeezed right above the button. Preview tile very tall and narrow. |
| crew-diary | no live | pass | Header, club tabs, photo strip, stats, week strip and diary rows match. Day dots white instead of red (allowed). |
| earnings | live ref | pass | Total, four actions, chart, 本月收入 list match. Links white instead of red, amounts white instead of green. |
| earnings-analysis | live ref | pass | Underline tabs, month chart, sources with bars match; highlight white instead of red (allowed). |
| earnings-analysis@live | live | pass | Same layout as HTML with live values; sources sorted by amount. |
| earnings@live | live | FAIL | Action row lacks 提现 (3 of 4 circles: 明细, 分析, 更多). Rest matches. |
| game-import | no live | pass | Fields, tiles, counters and two buttons match; 简介 counter 0/200 hidden under bottom fade. Help icon plain, HTML a round button. |
| game-recap | no live | pass | Progress bar, title, route with seals, stats and map number match; route white instead of red (allowed). |
| income-detail | live ref | pass | Two tab rows, list, 加载更多 match. |
| income-detail@live | live | FAIL | Top tab row 收益 / 分佣 missing; filter row lacks 主办分润 (3 of 4). End text 没有更多了 while other lists say 已经到底了. |
| info-detail | live ref | pass | Title, date, body, both sections with bullets, 更多玩法说明 list match. |
| info-detail@live | live | FAIL | Sections 开始之前 and 遇到问题 with their bullet list are gone; text is flattened into two plain paragraphs. |
| info-guide | live ref | FAIL | First 现成玩法 subtitle reads 沿着老建筑的门牌年份，拼出城市年轮的线索; the newer source override has 沿着门牌年份拼出城市年轮. |
| info-guide@empty | doubtful page | pass | Same empty rows 还没有上架的现成玩法 / 暂无玩法说明 as HTML. |
| info-guide@error | doubtful page | FAIL | Rows read 现成玩法加载失败 / 玩法文档加载失败; HTML and the newer source override say 没能加载. Red warning icons (error, allowed). |
| info-guide@live | live | FAIL | 现成玩法 cover thumbnails replaced by grey system icons (细节观察, 拍照时刻, 暗号接头). Rest of structure matches. |
| info-guide@live-empty | live | pass | Real-looking empty rows 还没有上架的现成玩法 / 去发布广场 and 暂无玩法说明 (both in source). |
| invoice-apply | no live | FAIL | Row 街头寻味猎人 · 单人通行证; HTML and source say 单人票. Footnote under 暂不可申请 overlapped by 提交申请 (also in HTML). |
| invoice-detail | no live | pass | Amount, status, progress, invoice and order cards match. 开票单位 row lost its chevron. |
| invoice-list | no live | pass | Header button, filter tabs, list rows, statuses and 申请开票 match; statuses use shape marks instead of colour dots. |
| invoice-list@empty | no live | pass | Same empty state and button. |
| invoice-title-edit | no live | pass | Segment, three fields with hints and counter, toggle, disabled 保存 match. Help icon round, back plain (HTML both round). |
| invoice-titles | no live | pass | List with 默认 tag, hint, 新增抬头 match. |
| journey-landing | no live | FAIL | Rules list: third row 分数合计 fades out behind the bottom button; HTML shows all three rows above it. Rest matches. |
| journey-landing@directions | no live | no reference | 导航 popover with 苹果地图 / 高德地图 over the bottom button; readable, the button shows through as a white blur. |
| journey-promo | no live | pass | Three earnings rows, 成交 and 我的邀请链接 groups match. |
| journey-report | live ref | doubtful | System blue map replaces the dark drawn map. Extra rows 名次 / 提示扣减 (in source) run under the bottom buttons. Timeline labels are stop numbers, HTML times. |
| journey-report@error | doubtful page | FAIL | Header share button missing. Error block and 重新加载 match. |
| journey-report@live | live | FAIL | Map shows stop dots but no route line; stop photo is a grey square with 4; header share button and bottom 结算 / 分享 buttons missing. |
| journey-report@play-modules | doubtful page | pass | Scrolled list, 你走过的路, 附近还有一条 card and 结算 / 分享 match; 离最后一站 600 米 is in source. |
| journey-seats | no live | pass | Cover card, identity row, player seats with 房主 tag, mode cards and 去起点 match. |
| journey-settle | no live | pass | Seal, status line, title, stats, 本局 list, 评价与分享 / 完成 match. Seal grey, status white (allowed). |
| journey-xmas | live ref | pass | Theme background, title, hint, city grid with counts match; 已点亮 badge grey instead of yellow (doubtful for a theme). |
| journey-xmas-city | no live | FAIL | Theme colours kept (fine). The hint 点地图上的路线，或下面的一条 beside 2 / 9 图鉴 is missing (in source). |
| journey-xmas@live | live | pass | Same grid with live counts; nothing cut off besides normal scrolling. |
| my-projects | live ref | FAIL | Rows carry ··· buttons where HTML has chevrons; first row shows a red 未通过 dot and red review note not in HTML. Fixture differs (5 rows vs 3). |
| my-projects@empty | doubtful page | pass | Tabs, flag icon, 还没有主题, 发布主题 match; button grey instead of red (allowed). |
| my-projects@live | live | FAIL | Cover thumbnails replaced by grey map icons; rows have ··· buttons instead of chevrons. |
| my-templates | live ref | pass | Count tabs, list with thumbnails, statuses, ··· buttons and 发布玩法模板 match. |
| my-templates@empty | sample | pass | Count tabs at 0, sparkle icon, text and button match; button grey instead of red (allowed). |
| my-templates@error | sample | FAIL | Title 我的模板加载失败; HTML and the newer source override say 我的模板没能加载. Layout and retry button match. |
| my-templates@live | live | FAIL | Template cover thumbnails replaced by grey sparkle icons; rest matches HTML. |
| my-templates@live-empty | live | pass | Real-looking empty view 还没有发布过模板 with 发布玩法模板 button; tabs keep counts. |
| my-templates@signed-out | sample | pass | Person icon, 登录后查看 and 登录 button match. |
| official-route | no live | doubtful | Layout matches, but data differs: route 老城慢行 with first stop named 第一站 (looks like a placeholder name). 老门柱 row has no chevron. |
| official-routes | no live | FAIL | Route meta uses 4 km · 1 小时 30 分; HTML and source write 公里 (上海 · 1.8 公里 · ...). Only 2 city routes vs 3. Stamp carousel matches. |
| official-routes@empty | no live | FAIL | HTML illustration (person with speech bubble) replaced by a small grey inbox icon circle; text matches. |
| p3-badge-3d | no live | pass | Coin with 外, name, subtitle, hint, 分享 / 保存图片 match; coin silver instead of gold (allowed). |
| p3-badge-wall | live ref | FAIL | Badge artwork (enamel pin, gear medal, engraved stamps) replaced by plain grey discs with one letter on navy tiles. Ring and header match. |
| p3-badge-wall@live | live | FAIL | Same plain letter discs instead of badge artwork. Also differs from the seal tiles of badges in part 1 for the same thing. |
| p3-object-cards | live ref | pass | Tabs, 全部 chip, add button, object pile on the shelf line match. |
| p3-object-cards@live | live | pass | Same layout with four live objects resting on the shelf. |
| p3-stamp-album | live ref | pass | Season card, empty text and 打开集邮相机 match; empty block sits higher than in HTML. |
| p3-stamp-album@live | live | FAIL | Stamp images render as radial starburst streaks (broken artwork); first stamp cut at left edge, second and third touch. Season card missing. |
| p3-stamp-camera | no live | pass | Framed preview, close button, ratio hint and shutter match. Hint over the photo is hard to read in both. |
| place-card | live ref | FAIL | Page behind the sheet is empty black: stamp hero, back and more buttons missing. Map lacks the dotted walking route and place photo pin. |
| place-card@live | live | FAIL | Same empty black area above the sheet. Only 开放 stat and two actions (data). Map is a plain system map with a pin. |
| place-card@normal | doubtful page | FAIL | No reference; same as place-card: the page behind the sheet is empty black (no stamp hero or header buttons). |
| poi-detail | live ref | pass | Hero, name, seal, four actions, challenge card and two bottom buttons match. |
| poi-detail@live | live | FAIL | No hero photo; 评价 action missing; 店铺相册 replaced by a 店铺 info list; bottom has only 导航, no 开始挑战. |
| points-history | no live | pass | Total, tabs, month groups, rows with 余额 match; other fixture entries. Amounts white instead of green. |
| project-detail | live ref | pass | Stamp hero, seal, meta, five action circles, 概览 stats and 编辑 match. Share and more joined in one capsule (HTML two circles). |
| project-detail@live | live | FAIL | Hero stamp is a grey box with a map icon; the five action circles are missing; 收入 stat missing (2 of 3). |
| project-edit | live ref | FAIL | Header differs: 取消 text button, icon capsule and 完成 button; HTML has a back chevron and three round icon buttons, no 完成. |
| project-edit@live | live | FAIL | Same header. 角色 and 角色露面 rows absent while a 章节 section appears; red 还有 1 项未填 (validation, allowed). |
| publish-activity | live ref | FAIL | 取消 text button where HTML has a back chevron; 下一步 pinned at the bottom, HTML right under the 活动类型 field. |
| publish-activity@live | live | FAIL | Same as normal: 取消 header and bottom-pinned 下一步. Fields and texts match. |
| publish-map | live ref | pass | Dark map, numbered stop seals with dotted path, labels, route card match; seals grey (allowed). |
| publish-map@live | live | FAIL | Stops 1 and 2 overlap and their labels collide (周公馆 under the seals); marker 4 covers the 大世界 label. System map instead of drawn map. |
| publish-template | no live | pass | Floating circles, 节点玩法 title block, 开始创建 and 导入已有游戏 match. |
| publish-topic | live ref | FAIL | Header: 取消 text button, icon capsule and 完成, where HTML has a back chevron and three round buttons. Fields and rows match. |
| publish-topic@draft | doubtful page | no reference | Plausible draft banner 草稿已保存到云端，不发布、不送审 with 我的项目; same 取消 / 完成 header as normal. |
| publish-topic@f-filled | doubtful page | FAIL | Hint 填 0 为免费 under 票价 is half covered by the 下一步 button. Fields, counters and texts match. |
| publish-topic@live | live | FAIL | Same header. 角色 and 角色露面 rows missing; 创建章节 button in the empty chapter card is cut by the bottom fade. |
| publish-topic@merchant-ok | doubtful page | FAIL | No reference. Success card shows 2 个章节 on a red-tinted chip (red not an error); card is narrower than the cards below. |
| publish-topic@onsale | doubtful page | no reference | Clear confirm dialog 发布开售 with 再看看 / 发布 over the dimmed form. |
| quest-cert | no live | FAIL | Top left is a back chevron; HTML has a close ✕ (this is a modal card). Card, stats, 仅自己可见 and 长按收藏 match. |
| roam-map | no live | pass | Fog map, chips, side buttons, POIs, route sheet and 开始漫游 match; markers grey. 苏州河书店 label hidden behind the top chips (also in HTML). |
| roam-map@map-display | no live | FAIL | 地图图层 sheet has only 迷雾 and 已点亮的区域; HTML has 迷雾, 据点, 街区名, 路线, and source adds 已点亮的区域 as a fifth row. |
| roam-nearby | no live | FAIL | 商家 filter chip is cut off under the map/list toggle at top right. System dark map replaces the light HTML map; 0 个节点 chip moved under the locate button. |
| roam-nearby@team | no live | FAIL | Same 商家 chip cut off under the toggle. Team sheet: title centred with ✕ at left, HTML large title left with ✕ right. |
| roam-session | live ref | pass | Stats tiles, chips, side buttons, fog map, arrival card, 漫游中 and controls match; red ✕ is destructive (allowed). |
| roam-session@live | live | FAIL | Different screen: no ··· menu, chips, side buttons or arrival card; adds 附近据点, a 后台持续记录中 banner (a map dot draws over it), a visibility toggle and 暂停 / 结束漫游. |
| roam-start | no live | pass | Weather line, route map, route list with check, settings group and 开始漫游 match. |
| studio2-editor | no live | FAIL | No back button (title text instead). 谜题 card (question, answer, hint, 文字作答) replaced by a game card 钟声几下 · 1–4 人; quote box shows as plain indented text. |
| studio2-invite | no live | FAIL | Share row has 2 actions (发送, 更多); HTML 4 (微信, 二维码, 拷贝链接, 更多). Texts 未上线 vs 没上线, 已加入 2 人 vs 乔乔 到了. Extra title 请人试玩. |
| studio2-invite-join | no live | FAIL | Texts differ: 林然 邀请你试玩 vs 林然请你试玩, 未上线 vs 还没上线, 已加入 2 人 vs 2 个人到了. Inviter avatar is a letter, HTML a photo. |
| studio2-place | no live | FAIL | Search field moved from the top bar to below the sheet; added title 选地点. System map replaces the drawn street map. |
| studio2-public | no live | FAIL | Back replaced by ✕. Texts: 第 3 版 · 可公开 vs 第 3 版可以公开了; 10% 公开范围 vs 10 / 100 个队长看得到; 剩余 22 天 · 1/15 到期 vs 还有 22 天 · 1月13日到期. Version thumbnail is an icon. |
| studio2-results | no live | FAIL | Back chevron replaced by a close ✕. Version tabs, funnel and rows match. |
| studio2-site | no live | FAIL | Title 剩余 2 处 vs 还差 2 处; 已到访 vs 看过; 照片已过期 vs 照片过期了，再去一次; 未到访 vs 还没去过. 回到故事 button missing; ✕ instead of back. |
| studio2-versions | no live | FAIL | Back replaced by ✕ and an extra title 版本. Version 4 note reads 1 处待修改; HTML 要改 1 处. Hero and timeline match. |
| template-detail | live ref | pass | Stamp hero, seal, rating line, stats, underline tabs, body and share + 应用 match. Heart and more joined in one capsule. |
| template-detail@live | live | FAIL | Hero stamp is a grey box with a sparkle icon; heart button missing; rating line lacks 142 条来自真实玩家. |
| template-editor | live ref | pass | Sheet title, category chips, option list with radio circles and 完成 match; icon tiles grey. |
| template-editor@live | live | doubtful | Shows a different screen (编辑玩法模板 form with 取消 / 发布) than the normal 选择玩法 sheet, so layout cannot be compared; looks filled and tidy. |
| template-shelf | live ref | pass | Header, tabs, featured stamp, small stamps, category chips match. |
| template-shelf@empty | sample | pass | Header, tabs, empty text and 发布一个 match. |
| template-shelf@error | sample | pass | Same error view 加载失败 / 检查网络后重试 / 重试 as HTML. |
| template-shelf@live | live | FAIL | Every stamp image is a grey placeholder with a map icon (featured and small cards). |
| template-shelf@live-empty | live | pass | Real-looking empty view 还没有主题 / 发布一个 under the tabs. |
| topic-detail | live ref | pass | Stamp hero, seal, meta, author with rating, stats, 沿途印章 and heart + 购买 match. |
| topic-detail@live | live | doubtful | Layout matches, but the heart button is gone and the bottom shows 查看场次 instead of the price / 购买 button; club avatar is a generic person icon. |
| topic-detail@live-error | live | pass | Clear error view 主题没能打开 with 重试. |
| topic-detail@live-no-sessions | live | pass | Same layout with disabled 暂无场次; heart button missing as in @live. |
| topic-detail@live-route | live | FAIL | Scrolled: the stamp row shows through the collapsed header behind the title; a large empty gap sits above 我的门票; stop markers are empty grey circles. |
| topic-detail@live-self-play | live | pass | Same layout with 免费开玩; heart button missing as in @live. |
| topic-merchant-apply | live ref | pass | Light page: node card, 承接内容 form, photo upload, 提交报名 match. |
| topic-merchant-apply@live | live | FAIL | First node row has a generic flag icon instead of a photo; the merchant row lost its chevron. Form matches. |
| topic-merchant-info | live ref | pass | Image, seal, status line, four actions, 我的章节供给 card and 婉拒 / 接受邀请 match. |
| topic-merchant-info@live | live | FAIL | Only 2 actions (玩法规则, 更多): 联系主办 and 打卡码 missing. Dates as 2026-12-13 – 2027-01-31; HTML writes 12月13日 — 12月31日. |
| topic-preview | no live | FAIL | 包含 list: third row 勋章「年轮收藏家」 fades out behind the bottom buttons; HTML shows it fully above them. |
| topic-preview@error | no live | FAIL | Title 主题模板加载失败; HTML and the newer source override read 主题模板没能加载. Retry grey (allowed). |
| topic-pricing | no live | FAIL | 成团人数 row of 带队成本 is hidden under the bottom fade and button; HTML shows it above. Segment, price, slider, fee card match. |
| topic-pricing-partner | live ref | pass | Club card, 合作条款, split bar, fee rows and 档案 match; bar grey shades instead of colours. |
| topic-pricing-partner@live | live | FAIL | 每卖出 1 份 section (split bar with 平台服务费 / club / 主办方 rows) is missing between 合作条款 and 档案. |
| topic-template-detail | live ref | pass | Stamp hero, seal, meta, stats, tabs, 剧情 header and share + 用这个模板 match; first chapter card hidden by the bottom fade. |
| topic-template-detail@live | live | FAIL | Hero stamp is a grey box with a map icon; 剧情 chapter card is empty under the fade. |
| topic-tickets | live ref | pass | Count line, ticket cards with stamp image, meta, stats and 选择这张 match. First card uses another image than HTML (data). |
| topic-tickets@live | live | pass | Same ticket card layout with live data (3 stats, no 外观). |
| topic-tickets@live-empty | live | pass | Real-looking empty view 这座城市还没有主题 with 换个城市. |
| topic-tickets@live-error | live | doubtful | Error view is only a small grey line 门票加载失败 and 重试, no icon or bold title like the other error views; text not found in source. |
| withdraw-apply | no live | FAIL | Contact changed from 城瘾客服 to a club host (阿柚); steps and button read 主理人 (联系主理人提现) where HTML and source say 客服 (联系客服提现). |
| withdraw-history | no live | pass | Totals, list rows, statuses (shape marks) match; other fixture amounts. |

## Part 3

Selection: every @live* picture (including impact-month@empty-live), with the normal picture of each @live page as layout reference (judged too, `live ref`); all states of the pages without an @live state (`no live`); all states of pages that looked doubtful (`doubtful page`). Sample: the 35 other states of pages with @live, sorted by name, every fifth (`sample`). The 9 recovery and station dialogs of play-session were judged as `doubtful page` because play-session@live and three other live states are black. Not opened (not selected): channel-chat@poll, @poll-closed, @poll-filled, @poll-new, @poll-voted, channel@dm, clubs@empty, clubs@error, home@error, home@signed-out, im-list@empty, im-list@error, me@signed-out, post-compose@drafts, @edit, @f-filled, post-feed@empty, post-feed@error, roam@denied, roam@signed-out. Skipped by rule: sc-collection, sc-collection@empty, sc-find, sc-item, sc-make, sc-merchant-home. In this part most @live pictures have no left half (white); where the left half exists it is the live reference.

| Page@state | Why chosen | Verdict | What is different |
|---|---|---|---|
| channel | live ref | pass | Server banner, four action tiles, level bar, channel search, 信息 / 聊天 / 语音 groups and voice members match. Unread badges white instead of red (allowed). |
| channel@live | live | FAIL | design: 搜索 action tile, the 俱乐部等级 bar and the + next to 搜索频道 are missing; the online count is gone from the header line. script: only one channel group (聊天) is sent, so the missing 信息 / 语音 groups say nothing; send all three groups and an online count. |
| channel@live-dm | live | FAIL | design: search field reads 搜索消息, HTML and source say 搜索消息、通知和联系人. Rows have no action badges on the avatars. script: rows carry only 私信 / 队伍频道 as preview and no last message; send last messages and invite rows. |
| channel@live-empty | live | FAIL | No left half. Empty view shows only 还没有消息; the source detail line 私信、通知、互动和你发出的邀请都会出现在这里 is missing. Same placeholder 搜索消息. |
| channel@live-error | live | pass | No left half. 加载失败 with 重试 inside the message pane; nothing cut. |
| channel@live-signed-out | live | pass | No left half. Real-looking sign-in view 登录后查看 with 登录. |
| channel-chat | live ref | FAIL | Composer has + , field, emoji and send, but no voice (microphone) button; HTML and source have 切换到语音. Rest of the messages, location card, picture and highlighted @ mention match. |
| channel-chat@live | live | FAIL | design: same missing voice button. Rest matches the live reference (welcome line, messages, location card, picture, mention). Letter circles coloured (allowed). |
| clubs | live ref | pass | Title, search and +, three tabs, club cards with seal, members, events, 免费加入 match. |
| clubs@live | live | retake | No left half. Layout matches normal. script: every club gets the same generic 一起玩 placeholder cover; send a cover picture per club. |
| home | live ref | pass | City pill, stamp card 5 / 12 with two rows, 下一枚 row, 开始探索, 我的票夹 and 推荐主题 stamps match. |
| home@live | live | retake | No left half. Layout matches normal. script: 推荐主题 stamps are grey boxes with only the name (no cover), stamp card has no total and no next stamp (去漫游收集印章 instead of 下一枚); send covers, total and next stop. |
| im-chat | live ref | FAIL | Composer lacks the voice (microphone) button (source: 切换到语音). Messages, route card with picture, location card and 已送达 match. |
| im-chat@live | live | FAIL | design: same missing voice button. script: route card has no picture and the header no 在线 line; send a cover and presence. |
| im-list | live ref | FAIL | Other structure: HTML and source have segmented 收件箱 9 / 发件箱 tabs; app has no tabs and shows a 私信请求 row plus the merged activity list of the channel inbox. Back and pencil/more in capsules (allowed). |
| im-list@live | live | FAIL | No left half. design: same missing 收件箱 / 发件箱 tabs, extra 私信请求 row. script: previews are only 私信 / 群聊 / 系统通知; send last messages. |
| im-list@live-empty | live | FAIL | No left half. 还没有消息 with 去发现找人 matches the source, but the 收件箱 / 发件箱 tabs are missing. |
| im-list@live-error | live | FAIL | No left half. 加载失败 / 消息加载失败，请重试 matches the source; tabs missing as above. |
| im-new | live ref | FAIL | 扫码添加好友 row (in HTML and source) is missing; only 新建群聊 remains. Search, 好友 group and rows match. |
| im-new@live | live | FAIL | No left half. design: 新建群聊 and 扫码添加好友 rows are both missing; group header reads 最近私信 (not in source; HTML 好友). script: rows are grey letter circles with 私信 as subtitle; send avatars and club lines. |
| im-new@live-empty | live | FAIL | No left half. 新建群聊 / 扫码添加好友 rows missing; 最近私信 header (not in source) over 还没有私信. |
| im-new@live-error | live | FAIL | No left half. Same missing rows and 最近私信 header; 加载失败 / 重试 fine. |
| impact-memory | live ref | pass | Title, info button, map with pins and year card, legend, era tabs, three stats and 上海的年轮 chart match. Map pins grey instead of red (allowed). |
| impact-memory@live | live | retake | No left half. script: answer has no years, so only the empty view 还没有贡献年份 / 去发现 shows (matches source); send years and pins. The info button is absent in this view. |
| impact-month | live ref | pass | Month line, 23.4 km, 光顾了 4 家独立小店, daily chart, three stats, 独立小店 row and 分享足迹卡 match; bars white instead of red (allowed). |
| impact-month@empty-live | live | pass | No left half. Real-looking empty view 这个月还没有出门 / 开始漫游 under the month line. |
| me | live ref | pass | Header, avatar with seal, level line, four stats, season stamp strip, 票夹, tabs, 订单 and 项目 match. |
| me@live | live | retake | No left half. script: default avatar, no season stamps (the strip card is missing) and the order has a grey ticket icon; send avatar, season stamps and order cover. Header right icon is a scan mark, normal a QR mark: check. |
| play-session | live ref | FAIL | Header lacks the 广播 button; hero lacks 开始导航; the 更多 button at the bottom is missing; an extra people button floats on the right. Hero, stats, 11 人正在玩 card and theme stack match. |
| play-session@live | live | FAIL | No left half. Black page with only the status bar. |
| play-session@live-ended | live | doubtful | No left half. Poster, 保存图片 / 分享, date, title, 已结束 and 3/8 点亮站点; a large empty band between title and 3/8, and an ended run still offers 继续. |
| play-session@live-error | live | pass | No left half. 加载失败 / 请检查网络后重试 with 重新加载 and 返回. |
| play-session@live-finish | live | FAIL | No left half. The 本局结局 card is cut under 查看成绩 / 继续; same empty band above 8/8. |
| play-session@live-pending | live | FAIL | No left half. Black page with only the status bar. |
| play-session@live-readonly | live | FAIL | No left half. Black page with only the status bar. |
| play-session@live-stop | live | FAIL | No left half. Black page with only the status bar. |
| post-compose | live ref | FAIL | Attachment bar has only picture and more; HTML has picture, sticker, GIF, music and more, plus the 添加到帖文 label (in source). Counter reads 0/5000, HTML and source 0/8000. Keyboard open (fine). |
| post-compose@live | live | FAIL | No left half. design: › 社群或话题 picker after the name and the header more button are missing; only the picture attachment remains; same 0/5000. script: default avatar. |
| post-detail | live ref | pass | Title with 8.2万 次浏览, author row, text, two pictures, tag, four counts, topic row, 最相关 and comments, reply bar match. |
| post-detail@live | live | FAIL | No left half. design: repost count is gone (only like, comment, share), and comments have no like / reply row. script: no pictures, no view count, no topic post count and grey u avatars; send pictures, views, avatars. |
| post-detail@live-empty | live | FAIL | No left half. 还没有回复 / 来做第一个回复的人 matches source; repost action missing as in @live. |
| post-detail@live-error | live | pass | No left half. 动态加载失败 (in source) / 网络异常，请稍后重试 with 重试. |
| post-feed | live ref | pass | Title, search, compose row, posts with pictures and four counts match. |
| post-feed@live | live | retake | No left half. Layout matches normal. script: every author has the default avatar; send avatars. |
| roam | live ref | pass | Avatar, 开始漫游 / 漫游护照 tabs, ticket carousel, system map (allowed), 附近活动 / 本城推荐 cards match. Cards lack the 城市定向 chip (data). |
| roam@live-tab | live | retake | No left half. script: activity cards are grey boxes with an icon, the first ticket has no subtitle, default avatar; send covers and subtitles. 本城推荐 tab is absent: check whether the script sends no recommendations. |
| template | live ref | pass | Header, 主题 / 玩法, stamp shelf, filter chips, 全部主题 list with prices match. |
| template@live | live | retake | No left half. Layout matches normal. script: all covers are grey boxes and there are no prices; send covers and prices. |
| blocked-users | no live | pass | Count, two rows with 移出, hint match. |
| channel-create | no live | pass | Icon, colour dots, 群名称 field with 2–20 个字, three rows with toggles, 邀请成员 search and list match. |
| channel-info | no live | pass | Icon, name, four action tiles, member grid with 邀请, 查看全部成员, 频道 group match. |
| chat-photos | no live | doubtful | No left half. Grid under 12月19日 周六 · 14 张; three tiles are empty dark grey squares, and the count 48 sits alone under 照片. |
| city-fog | no live | pass | Percent, street bars, 今天的信 with three riddles, 图鉴 / 出发 / 足迹 match; app back button does not overlap the title like the HTML. |
| coupon-detail | no live | FAIL | Debug control 模拟：店员扫码核销 under the shop row; not on the HTML page (only in the i18n table). Rest matches; refresh bar white (allowed). |
| coupon-wallet | no live | pass | Tabs, five coupon rows and statuses match; status dots grey, 已失效 dot red (error state, allowed). |
| coupon-wallet@empty | no live | pass | Same empty view 还没有优惠券 / 通关和探店会得到商家券. |
| friend-profile | no live | pass | Avatar, level, stats, 关注 / 私信 / more, tabs and post card match. |
| im-requests | no live | no reference | No left half. Plausible request card with 忽略 / 接受 and 谁可以私信我. |
| invite-resume | no live | no reference | No left half. Plausible paste view 粘贴邀请链接 with disabled 粘贴 and 没有邀请. |
| login | no live | pass | Title, country row, phone field, hint, 获取验证码, Apple, consent match. |
| login@password | no live | pass | Phone and password fields, 验证码登录, 登录 match. |
| login@password-error | no live | pass | Red password field and 手机号或密码错误 match. |
| login@password-locked | no live | pass | 尝试次数过多，请 10 分钟后重试 matches. |
| login@password-offered | no live | pass | 密码登录 link next to the hint matches. |
| monopoly | no live | FAIL | Test-like shop labels on the map: Xiáo shuō and Arcade next to Chinese names. Title moved to its own row under the back button (HTML: title beside it); player pins 林 / 周 missing (data). |
| onb-account | no live | pass | Page behind, sheet with 12 枚印章 card, legal line, Apple / 微信 / 手机号 / 以后再说 match. |
| onb-hero | no live | pass | Fog with hole, 已有账号, logo, city line, headline, 开始 and hint match; location dot grey instead of blue (allowed). |
| onb-location | no live | pass | Title, fog preview, three rows with 推荐 / 可选, 继续 / 先不开定位 match. |
| onb-stamp | no live | pass | Location pill, headline, hold-to-stamp disc and hint match. |
| order-detail | no live | pass | Same structure: cover, meta, status line, stats, 进度 steps, 订单 group, bottom action; other fixture order (未开始 with 申请退款 / 入场码). |
| order-list | no live | pass | Tabs, month groups and rows with price and status match; other fixture order. |
| order-list@empty | no live | pass | 还没有订单 / 报名的路线和活动会出现在这里 / 去发现 match. |
| order-list@error | no live | pass | 加载失败 instead of 订单没有加载出来 (allowed); tabs, hint and 重试 match. |
| orient-world | no live | FAIL | Same as play-session: 广播 button, 开始导航 on the hero and the 更多 button are missing. |
| orienteering | no live | FAIL | 开始导航 on the hero missing; extra people button on the right. Rest matches. |
| play-chapter | no live | doubtful | Hero picture is a shop alley, HTML shows the person feeding cats under a tree (the chapter's subject); paragraphs break into short fixed lines; ✕ fine. Player bar matches. |
| play-chapter@normal | no live | doubtful | No left half. Same as play-chapter: hero picture does not fit 树下喂猫的人, short fixed line breaks. |
| play-nav | no live | pass | Turn card, route line, map buttons, ETA stats and 结束导航 match (data differs). |
| play-story | no live | no reference | No left half. Same fork sheet as play-story@fork. |
| play-story@chapter | no live | doubtful | Same chapter view as play-chapter: other hero picture, short fixed line breaks; ✕ instead of the back chevron. |
| play-story@fork | no live | pass | Bottom system sheet with the close mark on the left instead of a centred card (allowed); title, text, two choices, disabled 确认选择 match. |
| privacy-nearby | no live | pass | Two map previews, hint, 谁可以在附近看到我 list, 夜间 toggles match. |
| published-coupons | no live | pass | 全部批次 with three batches and statuses match. |
| refund | no live | pass | Order card, 退回 amounts, reasons, hint, 退款规则 and 申请退款 match. |
| safety-share | no live | pass | Contacts row, duration tabs, visible-data rows, message preview match (data differs). |
| social-privacy | no live | pass | Three groups, rows and toggles match. |
| theme-editor | no live | FAIL | Hint 圣诞配色只给「星尘」外观，用于圣诞寻树主题。 (in source) under the colour row is missing; colour labels sit right on the bottom bar. |
| theme-picker | no live | pass | Hero card, stats, 选择, theme stack and 城市玩法 header match. |
| ticket-detail | no live | FAIL | Debug control 模拟：工作人员扫码核销 at the bottom (only in the i18n table, not on the page); extra more button in the header. Rest matches (other ticket). |
| ticket-detail@focus-missing | no live | no reference | No left half. 没找到这张票 / 回到参与记录再试一次 / 重试 match the source. |
| ticket-wallet | no live | pass | Ticket carousel, 1 / 7, team row (in source) and 开始游戏 for an upcoming ticket. |
| ticket-wallet@empty | no live | FAIL | Detail reads 报名后显示门票; HTML and source say 在小程序报名后会出现在这里. |
| ticket-wallet@flipped | no live | no reference | No left half. Plausible back side with QR, 订单, 全屏. |
| ticket-wallet@locked | no live | no reference | No left half. Plausible grey ticket 退款中 without action button. |
| ticket-wallet@qr-error | no live | no reference | No left half. 入场码没生成 / 重新生成 (in source) on the flipped card. |
| widgets-gallery | no live | FAIL | Other structure: 标注 button, 天色 and 外观 · iOS 26 segmented controls and the size line are missing; widgets are a different set and design; a 添加小组件 button (not on the page) covers the last row. |
| widgets-gallery@empty | no live | FAIL | No left half. Same missing controls; the fourth widget is cut under 添加小组件. |
| xmas-hunt | no live | pass | Route map, 上次走到 card, route list and 0 / 9 图鉴 match. |
| xmas-intro | no live | pass | Header, intro, 上次走到 card and city grid match. |
| channel-chat@poll-own | sample | FAIL | Header shows #外滩夜行俱乐部 without the 外滩夜行俱乐部 › line and without the members button; welcome reads 这是 #外滩夜行俱乐部 的开始。, HTML and source 这是「外滩夜行俱乐部」#闲聊 频道的开始。; 群主 / 管理员 tags and the voice button missing. Poll card matches. |
| clubs@signed-out | sample | pass | 登录后查看俱乐部 with 登录 matches. |
| me@error | sample | pass | 加载失败 instead of 主页没有加载出来 (allowed); hint and 重试 match. |
| play-session@recover-pending | sample | doubtful | No left half; 上次提交还没确认 not in proto or handoff. Dialog sits on a black page: the session behind is not drawn. |
| play-session@sharing-off | sample | doubtful | No left half; 已停止共享位置 not in proto or handoff. Same black page behind the dialog. |
| post-compose@failed | sample | FAIL | No left half. Failure banner, text and picture plausible; same faults as post-compose: picture and more only, 30/5000 (source /8000). |
| template@empty | sample | pass | 还没有模板 with 发布 matches. |
| play-session@menu | doubtful page | FAIL | Other structure: HTML menu sheet 一猫三主 with 队伍广播, 联系主办, the dial note, 同路的人, 暂停这一局, 队伍位置, 切换章节, 旅程手记, 我的权益 · 入场码; app shows a 队伍 sheet with avatars, chat field, quick replies, 联系主办, 同行者榜, 按住结束这一局. |
| play-session@recover-account | doubtful page | doubtful | No left half; state not in the HTML source and its texts are not in proto or handoff. Dialog sits on a black page: the session behind is not drawn. |
| play-session@recover-model | doubtful page | doubtful | No left half; state not in the HTML source and its texts are not in proto or handoff. Dialog sits on a black page: the session behind is not drawn. |
| play-session@recover-permission | doubtful page | doubtful | No left half; state not in the HTML source and its texts are not in proto or handoff. Dialog sits on a black page: the session behind is not drawn. |
| play-session@recover-resumed | doubtful page | doubtful | No left half; state not in the HTML source and its texts are not in proto or handoff. Dialog sits on a black page: the session behind is not drawn. |
| play-session@recover-version | doubtful page | doubtful | No left half; state not in the HTML source and its texts are not in proto or handoff. Dialog sits on a black page: the session behind is not drawn. |
| play-session@recover-web | doubtful page | doubtful | No left half. 加载失败 with 重新载入 / 退出 / 报告游戏问题 on a black page; state not in the HTML source. |
| play-session@station-closed | doubtful page | doubtful | No left half; state not in the HTML source and its texts are not in proto or handoff. Dialog sits on a black page: the session behind is not drawn. |

## Part 4

Selection: every @live* picture, with the normal picture of each @live page as layout reference (judged too, `live ref`); all states of the pages without an @live state (`no live`); all states of pages that looked doubtful (`doubtful page`). Sample: the other states of pages with @live, sorted by name, every fifth (`sample`). Not opened (not selected): search-map@empty. Skipped by rule: studio2-test. In this part every @live picture has no left half (white); the play-kit @…-ax5 states are the largest text size and have no left half either, so they are judged only for cut or overlapping text. Extra: club-calendar@empty was opened besides the sample and is marked `extra`.

| Page@state | Why chosen | Verdict | What is different |
|---|---|---|---|
| club-apply | live ref | pass | Hero picture, headline 把你带的人，变成你的俱乐部 and 成为主理人 match. Button white instead of cream (allowed). |
| club-apply@live | live | pass | No left half. Same as the normal page. |
| club-badges | live ref | pass | Title, club line, 创建勋章, 全部勋章 · 3 枚 and three rows with 颁发 match; badge tiles grey instead of red (allowed). |
| club-badges@live | live | FAIL | No left half. design: the club name line under 俱乐部勋章 is missing. script: rows have no 已颁发 N 人 count; send award counts. |
| club-calendar | live ref | pass | Club header with calendar button, 12月, big date numbers with pictures, titles, times and 我去 match. |
| club-calendar@live | live | retake | No left half. Layout matches normal; 时间待定 group (not on the HTML normal) for events without a time. script: date numbers are plain grey (no event pictures), no 我去 state and default club avatar; send covers and RSVP. Times 02:00 / 06:00 look like UTC: check the time zone. |
| club-calendar@live-off | live | retake | No left half. Same as club-calendar@live; nothing shows that subscribing is off. script: same missing covers. |
| club-create | live ref | pass | Hero, 召集同好，带大家去走城市主题, 建一个俱乐部, 开始创建 match. |
| club-create@live | live | pass | No left half. Same as the normal page. |
| club-detail | live ref | FAIL | The three rows above the tabs (下一场聚会 · 外滩夜行, 俱乐部日历, 分享出去的邀请页; in source zzz-integrate-1218/entries.js) are missing. Header, stats, 进入频道, tabs, notice, compose row and post match. |
| club-detail@live | live | FAIL | No left half. design: the club avatar is hidden behind the cover and the name sits on the cover edge (overlap). Owner view with 管理 tab, 入会申请 3 / 频道管理 / 转让, 出示二维码 / 分享 / 设置 and 现在要做 · 开一场. script: cover is the generic 一起玩 placeholder; send a cover and an avatar. |
| club-edit | live ref | FAIL | 城市 is a text field with a 2/20 counter; HTML has a picker row with ›. The intro fades under 保存修改 and its 39/200 counter and the 定位 header are not visible (HTML shows both above the button). Rest matches; 头像 / 封面 pictures swapped (data). |
| club-edit@live | live | FAIL | No left half. design: same 城市 text field with 2/20; intro fades under 保存修改 without a counter. Data shows fine. |
| club-enroll | live ref | pass | Title, club line · 2 个团, search button, two rows with cover, date and 已报名 match. |
| club-enroll@live | live | retake | No left half. Layout matches normal. script: rows have no cover (empty space left of the title) and 跨年自由探索 no count; send covers and counts. |
| club-event | live ref | FAIL | App shows the replied state (我 in the avatars, 有你, 加到日历 / 邀请好友, 不去了) where the HTML normal has 还有 8 个位子, the 我去 button and the consent line 回复即同意《用户协议》《隐私政策》 (in source). 不去了 is not in proto or handoff. |
| club-event@live | live | retake | No left half. Only 活动不存在 with an icon. script: the answer carries no event; send an event. (The view itself has no detail line or way back besides ✕; the source empty view for club events is the same title only.) |
| club-event@live-off | live | retake | No left half. Same 活动不存在 page as club-event@live. script: send an event. |
| club-group-code | live ref | pass | 选择场次 with the two session rows matches. |
| club-group-code@live | live | doubtful | No left half. Shows a 选择主题 list (three themes) before the sessions; not in the HTML, only described in handoff GROK-N3-REPORT.md for opening without a theme. The session step itself is not in the picture. |
| club-join-requests | live ref | pass | 3 条待处理 / 全部通过, three requests with time, message, friends line and 拒绝 / 通过 match; 全部通过 white instead of red (allowed). App wraps Kiki's message cleanly where the HTML breaks it. |
| club-join-requests@live | live | pass | No left half. Same layout; letter circles (allowed); no friends line (data). |
| club-members | live ref | pass | Search, 全部 26 / 管理员 / 本月新加入, rows with role tags, level and join date match. |
| club-members@live | live | pass | No left half. Same layout with eight members and letter circles (allowed); owner row has no ••• (own row). |
| club-mine | live ref | FAIL | Header: the back chevron of the HTML is missing (only search and + in one capsule). 我的 / 成为主理人, two own clubs with 主理人, 附近 上海 / 切换城市 and two nearby clubs match. |
| club-mine@live | live | FAIL | No left half. design: same missing back button, and 切换城市 is gone from the 附近 header. script: every club has the app logo instead of an avatar; send avatars. |
| club-notify | live ref | pass | 选择受众 chips, 标题 0/80, 内容 0/1000, 预览受众 and disabled 发送站内通知 match. |
| club-notify@live | live | pass | No left half. Same as the normal page. |
| club-roles | live ref | pass | 当前委派 with three members and 撤销, 分配固定角色 rows and 分配 match; 撤销 red (destructive, allowed). |
| club-roles@live | live | pass | No left half. Same layout with five assignments; letter circles (allowed); 苏苏's role wraps to two lines without cutting. |
| participation-detail | live ref | FAIL | The 定向成绩 row is half under the 开始游戏 button (HTML shows the whole 角色与成绩 group above it). Stamp hero, 已完成 · 城市定向, title, address, three stats match; seal grey (allowed). |
| participation-detail@live | live | FAIL | No left half. design: 现场与自助 lacks 扫场地码 and 修改报名信息 (source zzz-r2-1219f.js); 取消报名 has the sub line 在订单里办理 (not in proto or handoff) and fades under 开始游戏. script: stamp picture is a grey box; send a cover. |
| participation-detail@live-completed | live | FAIL | No left half. design: no bottom 开始游戏 button (source keeps it for completed). script: no 用时 / 全场名次 / 印章 stats and no 角色与成绩 group, grey stamp; send results, role and cover. |
| participation-list | live ref | pass | Title, 全部 / 未开始 / 进行中 / 已完成, three rows with cover, type · date and status match; status dots white instead of green (allowed). |
| participation-list@live | live | retake | No left half. Layout matches normal, with 未开始 / 进行中 / 已退款 rows. script: covers are grey boxes; send covers. |
| participation-list@live-empty | live | pass | No left half. Tabs, 参 seal, 暂无参与记录 and 看看活动 match the source. |
| participation-list@live-error | live | pass | No left half. Tabs, 参与记录没能打开 (in source) / 检查网络后重试 and 重试. |
| poi-challenge | live ref | pass | Address, 拍照打卡, 步高里牌楼, task line, dashed photo box with hint, 拍照上传 / disabled 提交 match. |
| poi-challenge@live | live | pass | No left half. Same layout; the task text sits under the title and the box has no hint (the script sends one text). |
| search-map | live ref | pass | Search bar, filter, 全部 / 活动 / 店铺, pins, locate button and 查看全部 4 个结果 · 1 个活动只在列表显示 match; system map and grey pins (allowed). |
| search-map@live | live | FAIL | No left half. design: a flag pin at the right edge sits under the 全部 / 活动 / 店铺 control (overlap). No own-location dot. 查看全部 5 个结果 fine. |
| search-map@live-empty | live | pass | No left half. System map with 这一带还没有活动 (in source) in the bottom pill. |
| club-detail@gone | doubtful page | FAIL | No left half. 分享链接已失效 / 俱乐部已解散或分享已过期 / 看看其他俱乐部 match the source, but the page has no back button (source nav keeps the bar with back; only the right buttons are dropped). |
| club-detail@guest | doubtful page | FAIL | No left half. The three rows above the tabs are missing as in club-detail (the source adds them for guests too). 概览 tab with intro, 阿柚 / 兴趣社群 / 上海, 成员 · 26 and 加入后可看成员名单 plausible; floating 加入 pill. |
| club-detail@owner | doubtful page | FAIL | No left half. In the 现在要做 card the 开一场 button is a small disc and its text runs past it, next to 邀请商家 (cut text). Same three rows missing. 管理 tab, 入会申请 3 / 频道管理 / 转让, 扫码 / 出示二维码 / 分享 / 结算 / 设置 fine. |
| club-detail@share | sample | FAIL | Share sheet has 发给朋友 / 分享到... / 复制链接; HTML has 微信好友 / 朋友圈 / 复制链接 / 生成海报 / 保存… in a scrolling row. 发给朋友 is not a share target in the source. Page behind matches. |
| activity-list | no live | pass | Title, more, search, 进行中 / 即将上线 / 已结束 / 我的, cards with picture, status, dates, count and 全城点亮 bar match; bar white instead of red (allowed). |
| activity-list@empty | no live | pass | Same header and tabs, 没有进行中的活动. |
| ar-reveal | no live | pass | ✕, 显形 · AR pill, scan frame and 外滩信号塔 / 对准这一站的码 card match (the orange 新 tag on the HTML is a review label). |
| city-picker | no live | FAIL | Header: HTML closes with ✕, app has a back chevron. Search, 当前定位 with 使用 / 重新定位, 最近访问, 热门城市, letter index and B / C groups match; index letters white instead of red (allowed). |
| club-ai-plan | no live | pass | AI is closed in 1.0: the app shows 此页面暂不可用 with 返回 instead of the AI 策划 form. Not a fault. |
| club-calendar@empty | extra | FAIL | Title reads 暂无排期; HTML and source say 还没有排期 (source also has the line 新活动发布后会出现在这里, not on the HTML picture: reference old). Header and dashed box match. |
| club-mine@mine-empty | doubtful page | FAIL | No left half. Same missing back button as club-mine. 还没有俱乐部 / 创建俱乐部 under 我的 and the 附近 list are plausible. |
| club-transfer | no live | pass | 选择新主理人 with three members, 收入与结算账户一并转交 and the 转让 button match; the app starts with nobody selected (button disabled), the HTML with 阿柚 selected. |
| dc-calendar | no live | pass | Title, + button, club link, month grid with event dots, 12月12日 周六 and the event card match; selected day white instead of red (allowed). |
| dc-category-create | no live | pass | Title, club line, 名称 field, 私密分类 toggle and disabled 创建分类 match; title sits close under the back button. |
| dc-channel-create | no live | pass | 类型 list with four types, 名称 # 新频道 0/20, 分类 聊天 and 私密频道 above 创建频道 match; 私密频道 fades into the button as in the HTML. |
| dc-channel-settings | no live | pass | 名称 # 集合点, 主题, 已标记消息 2 / 邀请 / 权限, 慢速模式 关闭 and 保存 match. |
| dc-event-create | no live | pass | 地点 (语音频道 / 线下集合点), 名称 0/40, 时间 开始 12月20日 19:30, 介绍 and 创建活动 match. |
| dc-event | no live | FAIL | The back button has a red ring (red outside errors). Hero, 今天, title, host line, date / place / 每周重复 card, 活动邀请 card with the map and 感兴趣 match. |
| dc-events | no live | pass | Calendar and + buttons, club line · 4 个活动, 活动邀请 card, 今天 card with repeat days, 18 人感兴趣, 感兴趣 / share and 即将举行 · 日历 match. |
| dc-join | no live | pass | 邀请链接 field with 例如 c1x7Kz, 或者 rows 扫一扫邀请码 / 去发现俱乐部 and 通过邀请链接加入 match. |
| dc-notify | no live | pass | Settings button, 全部 / 提及, five notification rows with pictures, times and unread dots match; dots white instead of red (allowed). |
| dc-role-edit | no live | pass | 名称与颜色 with seven colour dots, 权限 toggles and 保存 match; on toggles grey instead of green (allowed). |
| dc-roles | no live | pass | + button, four roles with colour dot, rights and counts, 频道权限 信息 / 聊天 / 语音 match. |
| dc-search | no live | pass | Search field 在 外滩夜行俱乐部 中搜索, 消息 / 成员 / 媒体 / 文件 / 置顶 and the message results match; coloured letter circles (allowed). |
| dc-server-create | no live | pass | 选择模板 with six templates and coloured icons (allowed), 已有邀请 · 通过邀请链接加入 match. |
| dc-server-profile | no live | pass | Avatar with edit mark, 昵称 探索者, 仅在 外滩夜行俱乐部 显示, 简介, 身份组 成员 and 保存 match. |
| fe-play | no live | pass | Hero, 6 家小店 · 30 天内任意顺序, 1/6 ring, 今晚身份 card, 探索节点 grid with chapter, open status, 排队中 chip and 已体验 match; chips grey instead of orange / purple (allowed). |
| free-explore | no live | pass | 订单 row, 权益 cards with 可用 / 已预约 / 已使用 and their buttons, 预约记录 match; status chips grey (allowed). Back chevron plain here, round glass elsewhere. |
| home-feed | no live | pass | 发现 header with scan, search and bell badge, 推荐主题 stamps, 附近 · 官方活动 list match. Scan icon differs from the HTML grid icon. |
| home-feed@empty | no live | pass | 上海还没有主题 with 切换城市 matches. |
| home-feed@error | no live | pass | 首页内容加载失败 instead of 首页内容没有加载出来 (allowed), 检查网络后重试 and 重试 match. |
| market-gift | no live | pass | Stamp with 礼 seal, 来自 阿柚, 好友送你一份通行证, 通行证 / 有效期 / 来自 rows and 领取 match; seal grey (allowed). |
| market-library | no live | pass | 全部 / 城市定向 / 自由探索, four stamp cards with type, size and ¥0 可玩 / 需通行证 match. |
| market-membership | no live | FAIL | (Source marks the page 已退役.) Other structure: the HTML has 选择方案 (月卡 ¥19.90 / 年卡 ¥168.00 with 最划算), the consent row 已阅读购买须知：不自动续费、整单退款 and 开通 · ¥19.90; the app shows a 包含 list (有效期, 可玩主题, 适用范围, 续费, 退款) and no plan choice or buy button in view. |
| market-membership@apple-owned | no live | FAIL | No left half; state not in proto or handoff (StoreKit). The 包含 card disappears under the 恢复购买 / 用户服务协议 / 隐私政策 block at the bottom (content under the bottom area). |
| market-membership@apple-signed-out | no live | FAIL | No left half; state not in proto or handoff. 包含 card is cut under 恢复购买; there is no sign-in or buy action in view. |
| market-membership@apple | no live | FAIL | No left half; state not in proto or handoff (StoreKit). The only plan row 月度通行证 $4.99 is half under the 购买 button; price in dollars looks like sandbox test data. |
| market-membership@owned | no live | no reference | No left half. Plausible owned view: 已开通, 有效期至 2027.01.12, 19 天剩余 / 12 可玩主题, bar, 包含 list. (Source state is called active.) |
| market-pass-order | no live | pass | ¥19.90, plan line, 已购买, 订单 rows, 退款规则 and 申请退款 match; 申请退款 grey instead of red (allowed). |
| market-pass | no live | pass | Stamp with 通 seal, 城市包 · 上海, 河畔咖啡, 通票 rows, 690 积分 and 支付 ¥69.00 match. Sub line and 有效期 read 购买后 30 天内有效 where the HTML shows 城市探索 (data). 使用人 fades into the bottom bar as in the HTML. |
| market-pass@unavailable | no live | FAIL | No left half. 当前设备暂不支持开通 is a card with a lock above 通票; the source puts it as a small line under the disabled 暂不可购买 button. The 通票 list fades under the button. |
| market | no live | FAIL | The 城瘾30天通行证 row (证 seal, 首发价 ¥19.90) under the 可购买 / 我的订单 / 礼品 tabs is missing. Balance 320 积分 / 未开通, 通票 list and 更多 (游戏主题库, 兑换码) match. (Source marks the market pages 已退役.) |
| meetup-album | no live | doubtful | Title 老楼散步, line, 加照片, the four people and the photo grid match in structure, but the hero and the first grid tile are a dark blurred picture with a ⌄ mark in the middle (looks like a placeholder or a video still), not a photo. |
| meetup-checkin | no live | doubtful | Header: ✕ and more in the HTML, back chevron only in the app. Texts differ: 到了就按住 / 没信号？输入领队的码 (HTML) against 按住盖章 / 输入签到码 (app), title 外滩夜行 against 外滩夜行 · 周五夜游. None of these texts and no page for meetup-checkin is in proto or handoff at f90cb11e (reference old); check which is meant. |
| merchant-intro | no live | FAIL | Header: the share button on the right is missing. Hero, 成为商家, four benefit tiles, 入驻流程 and the two buttons match; tile icons black instead of coloured (allowed). |
| my-likes | no live | pass | 帖文 / 主题 / 据点, 推荐说明, two post cards with pictures and counts match. |
| my-likes@empty | no live | pass | 暂无收藏的帖文 with 去俱乐部看看 matches. |
| notifications | no live | pass | More button, 打开推送 card, 全部 / 互动 / 活动 / 系统, 4 条未读 and the rows with icons, times and thumbnails match; icons grey instead of coloured (allowed). |
| notifications@empty | no live | pass | Tabs, 还没有通知 and 去逛逛 match. |
| notify-settings | no live | pass | 允许推送通知, 勿扰时段 关闭, 活动与订单 and 漫游 groups with toggles match; toggles black / white instead of green (allowed). |
| pass-reveal | no live | doubtful | The HTML is caught early in its animation (pieces flying, 跳过 at the top right); the app shows the end frame with a gold key, 钥 通行证, 赢取你的钥匙 (in source), the line and 开始. 跳过 is missing in the app, and the key is gold (asset; check against the colour rule). |
| play-arrive | no live | pass | Map with the 200 m ring and 老码头 · 第 3 站, distance pill, progress bar, 还差 236 米, 往老码头走, info card and the three buttons match; the 章节 row sits under the buttons as in the HTML. |
| play-circle | no live | doubtful | The HTML is caught mid-redirect (旧版商圈探索已合并到「自由探索」，正在跳转… / 打开自由探索, source play-merchant.js pushes play-session free after 1.2 s). The app lands on the 主题 picker (一猫三主 card, 选择, theme stack) with a 组件库 button and floating people / theme buttons, not on free exploration. Check where it should land. |
| play-hub | no live | pass | Medal button, 进行中 · 城市定向 with 继续, 城市定向 and 自由探索 cards with 继续 / 开始 and 上次 lines match; seals grey (allowed). |
| play-kit | no live | pass | 玩法 · 全部 with filter, 选项问答 card with question, three options, 要个提示 · 当前最高 90 解谜分, 确认, 上一种 / 下一种 and 问答 · 选项问答 · 1/25 match. |
| play-kit@accusation-ax5 | no live | no reference | No left half (largest text size). 指认结案 card: title and suspect cards wrap cleanly; nothing cut or overlapping in view. |
| play-kit@bingo-ax5 | no live | no reference | No left half. 九宫格 card: title wraps to three lines, the grid cells wrap names (永嘉 / 路) but nothing is cut. |
| play-kit@board-ax5 | no live | no reference | No left half. 同行者榜: team names wrap (第一 / 队), scores stay aligned; 知道了 is at the screen edge (scrolls). |
| play-kit@branch-ax5 | no live | no reference | No left half. 分支剧情 title, text and choices wrap cleanly. |
| play-kit@classify-ax5 | no live | no reference | No left half. 分类 card: evidence lines and name chips wrap cleanly. |
| play-kit@coin-ax5 | no live | no reference | No left half. 抛硬币 card: title, coin and the two choices wrap cleanly. |
| play-kit@compass-ax5 | no live | no reference | No left half. 罗盘指向: title, dial, hint and 开始 fit; the 开始 text fills the button height. |
| play-kit@compass-denied | no live | no reference | No left half. Plausible manual dial: 朝向 130° · 离外滩还差 86°, 指南针用不了 hint, 向左转 / 向右转, 挑战 · 罗盘指向 · 22/25. |
| play-kit@coop-ax5 | no live | FAIL | No left half. Cut text: 阿青's status ends in 等待中… ; names and roles break mid-word (林 / 野员, 我 · 侦 / 察员) so name and role run together. |
| play-kit@countdown-ax5 | no live | FAIL | No left half. The 找到一个 (0/3) text is taller than its button and runs past the pill edges (cut); 上一种 / 下一种 glyphs fill the buttons. |
| play-kit@d20-ax5 | no live | no reference | No left half. D20 检定: DC chips, die and 掷骰 fit. |
| play-kit@dice-ax5 | no live | no reference | No left half. 掷骰子: dice and the outcome rows fit. |
| play-kit@estimate-ax5 | no live | no reference | No left half. 猜数字: 80, slider, 明天 10:00 揭晓 and 押这个数 fit. |
| play-kit@hangman-ax5 | no live | no reference | No left half. 逐字猜词: slots and letter discs fit; the glyphs fill the discs. |
| play-kit@match-ax5 | no live | no reference | No left half. 连线: road names in full-width rows, nothing cut. |
| play-kit@note-ax5 | no live | no reference | No left half. 留言: notes wrap; the quick-reply chips scroll sideways (这里 at the edge). |
| play-kit@photo-ax5 | no live | no reference | No left half. 拍照打卡: title and instruction wrap cleanly above the photo box. |
| play-kit@photo-denied | no live | no reference | No left half. Plausible: photo box with hint, 拍照上传, disabled 提交, 相机未开启 · 可以从相册选一张… line, 挑战 · 拍照打卡 · 16/25. |
| play-kit@pref-ax5 | no live | no reference | No left half. 装机校准 1 / 3: options and 下一步 fit. |
| play-kit@qa-ax5 | no live | FAIL | No left half. The option letters A / B / C are squeezed and overlap the 《 of the option text (A《东方红》). |
| play-kit@random-ax5 | no live | no reference | No left half. 城市随机卡: card with ? fits. |
| play-kit@reaction-ax5 | no live | no reference | No left half. 变色就点: tap area with 点一下开始 fits. |
| play-kit@scan-ax5 | no live | no reference | No left half. 扫码参与: frame, hint and 扫码 fit. |
| play-kit@scan-denied | no live | no reference | No left half. Plausible: 需要相机权限, manual-entry hint, 手动输入 / 去设置开启, 营销 · 扫码参与 · 17/25. |
| play-kit@sort-ax5 | no live | no reference | No left half. 排序: items wrap to three lines with arrows aside; nothing cut. |
| play-kit@stopwatch-ax5 | no live | no reference | No left half. 精准停表: 0.00, tolerance line and 开始 fit. |
| play-kit@type-ax5 | no live | no reference | No left half. 文字问答: question wraps; the field placeholder is shortened to 把你找到… and 要个提示 breaks as 要个 / 提示 (system truncation at this size). |
| play-kit@walk-ax5 | no live | FAIL | No left half. 同步 iPhone 步数 wraps inside the pill and its left edge runs into the rounded end of the button (cut). |
| play-kit@walk-denied | no live | no reference | No left half. Plausible: 1200, 目标由商家设定 · 低碳 +12 g, 运动与健身未开启 · 改用定位… line, 开始按距离计步, 挑战 · 计步挑战 · 21/25. |
| play-lead | no live | doubtful | Map with four players and tracks, team card, 开始导航, six action tiles and the member row match. The card text says 实线是全队的足迹，虚线是你的。; HTML and source say 黄线是全队的足迹，绿线是你的。 The change follows the allowed grey lines, but the new text is not in proto or handoff: decide. |
| play-merchant | no live | pass | Hero, 待到店, 一只猫咖啡, 营业 / 现场, three 现场记录 steps, rule line, 现场参考 and the bottom bar (location, 更多, 我已到店) match. |
| play-proof | no live | pass | Picture, score ring 42, 参考分 42 · 再拍一张, checks, 重拍 and 认为判错了？申诉 match. The app drops 未通过： before the two failed checks, as the source does (reference old). |
| play-recap | no live | pass | Header with share, 自由探索 · 昨天 15:20, title, six seals, three stats, 本局 row, 漫游记录 / 再玩一局 match. Extra 看故事回顾 button is in the source (bets-passport/recaps.js; reference old). |
| play-scan | no live | pass | Camera view, 对准站点的城瘾码 / 码牌一般贴在门口或柜台上, frame and the torch / shutter / pencil bar match. |
| play-sensor | no live | pass | Title 体感小游戏 (source; the HTML picture shows 完成: reference old), line and six motion tiles match. |
| playkit-holder | no live | pass | 页面不存在 with 去首页 matches; the app adds a back chevron. |
| scan-entry | no live | FAIL | The fourth button 显形 AR (next to 扫码 / 相册 / 输入编号; source zzz-integrate-1218/entries.js) is missing. Frame and 对准城瘾码 match; frame corners white instead of red (allowed). |
| search-results | no live | pass | Search field 路线, 全部 / 主题 2 / 活动 2 / 玩法模板 1 / 帖文 1 chips, theme cards with tags and the 活动 row match. |
| search-results@empty | no live | pass | 没有找到 / 换个关键词试试「冰雕」 / 换个关键词 match (query differs: data). |
| search | no live | pass | Search field with filter, 最近 · 清除, 热门 chips and 类别 list match; category icons grey instead of coloured (allowed). |
| square | no live | pass | Author row with 关注 and more, text, picture strip, actions, two comments with 举报 and the comment bar match. |
| station-reveal | no live | pass | 显形 header, 外滩信号塔 · 第 3 站 · 扫码 · 显形, 显形图 with 更换, 图片宽度 60%, 出现方式 放在地上, hint and 3D 模型 · 选填 above 保存 match (the 新 tag on the HTML is a review label). |
| topic-list | no live | pass | Search and map in one capsule (allowed), 上海 · 6 个主题, filter chips and stamp rows with type, district and price match; the app adds a dot before the type. |
| topic-list@empty | no live | pass | Same header and chips, 上海还没有推荐主题 with 切换城市. |

## Shared faults

Kept up to date with the current rules. These are now allowed and no longer listed as faults: 加载失败 / 网络异常 instead of the HTML error words (also 没能加载), the system map instead of the drawn map, share and more in one glass capsule, and the system sheet with the close mark on the left. The studio2-* and sc-* pages are not reachable in 1.0 and are left out here (parts 1 and 2 judged some studio2 pages before that rule; their rows stay as written). Rows in parts 1 and 2 were judged before the design / script split for @live, so some grey picture boxes they count as FAIL would be `script:` retakes today.

- **Black live pages** (status bar only): play-session@live, @live-pending, @live-readonly, @live-stop. The recovery dialogs of play-session (recover-*, sharing-off, station-closed) also sit on a black page, and their texts are not in the HTML source.
- **Session header and hero lose controls**: play-session, orient-world (广播, 开始导航, 更多), orienteering (开始导航); play-session@menu is a different sheet (队伍 instead of the 一猫三主 menu list).
- **Composer without the voice button** (source: 切换到语音): channel-chat (+@live, @poll-own), im-chat (+@live).
- **Messages without 收件箱 / 发件箱 tabs**: im-list (+@live, @live-empty, @live-error); the app shows the merged channel inbox with a 私信请求 row. im-new (+@live states) loses 扫码添加好友 and, in live, 新建群聊, with a 最近私信 header that is not in the source.
- **Post pages lose controls**: post-compose (+@live, @failed) has only picture and more (no sticker, GIF, music, 添加到帖文) and counts to 5000 instead of 8000; post-detail@live (+@live-empty) loses the repost count and the comment like / reply row.
- **Debug controls on user pages**: coupon-detail (模拟：店员扫码核销), ticket-detail (模拟：工作人员扫码核销). Test-like labels: monopoly (Xiáo shuō, Arcade), address-list@live (林一 / 周二).
- **@live drops sections or controls that the HTML normal has**: activity-detail (heart, 评分), official-detail (剩余, carousel), team-create (队名 field), team-detail (session card), invite (积分余额), profile-edit (更换背景), roam-passport (城市护照 card), privacy (位置模糊 card), earnings (提现), income-detail (top tabs), info-detail (sections), journey-report (share, bottom buttons), poi-detail (评价, 开始挑战), topic-merchant-info (2 actions), topic-pricing-partner (每卖出 1 份), roam-session (whole layout), roam-record (回放, share), channel@live (搜索 tile, level bar, + next to search).
- **@live retakes (script: no pictures, avatars or numbers sent)**: clubs@live (same placeholder cover for all clubs), home@live (theme covers, stamp total), me@live (avatar, season stamps, order cover), impact-memory@live (no years, only the empty view), post-feed@live (avatars), roam@live-tab (covers), template@live (covers, prices). Earlier parts: the grey hero / cover boxes of activity-detail@live (+@live-ended), official-detail@live (+@live-joined), project-detail@live, template-detail@live, topic-template-detail@live, template-shelf@live, and the grey thumbnails of info-guide@live, my-projects@live, my-templates@live, topic-merchant-apply@live.
- **Header replaced by text buttons** (取消 / 完成 or ✕ instead of the back chevron and round icon buttons): club-event-ops, project-edit (+@live), publish-topic (+@live, @draft, @merchant-ok, @onsale), publish-activity (+@live), quest-cert, station-codes. Back chevron also switches between round glass and plain across pages (about vs checkout, my-teams, team-create, invoice pages, and in part 3 im-new / blocked-users vs coupon-wallet / login).
- **Content hidden under the bottom fade / button** where HTML shows it: checkout (合计, 包含), journey-landing (分数合计), topic-preview (third 包含 row), topic-pricing (成团人数), publish-topic@f-filled (hint), publish-topic@live (创建章节), team-join (+@live, stamp card), play-session@live-finish (本局结局), widgets-gallery (+@empty, last widgets), theme-editor (missing hint, labels on the bar).
- **Text drifts from the source**: channel@live-dm (搜索消息 for 搜索消息、通知和联系人), channel@live-empty (detail line missing), channel-chat@poll-own (welcome line), ticket-wallet@empty (报名后显示门票), theme-editor (圣诞配色 hint missing), withdraw-apply (主理人 for 客服), report-list (预计 ... 前给出结论).
- **Small stats run into each other** (number + unit touches the next column): roam-history (+@live), roam-passport (+@live).
- **Chapter pages**: play-chapter (+@normal), play-story@chapter show a hero picture that does not fit 树下喂猫的人 and break the text into short fixed lines.
- **Part 4: rows and buttons from the 12-18 entries missing** (source zzz-integrate-1218/entries.js): club-detail (+@guest, @owner) lacks 下一场聚会 · 外滩夜行, 俱乐部日历 and 分享出去的邀请页; scan-entry lacks 显形 AR; market lacks the 城瘾30天通行证 row.
- **Part 4: headers lose or change buttons**: club-mine (+@live, @mine-empty) and club-detail@gone have no back button; city-picker has back instead of ✕; merchant-intro has no share; meetup-checkin has back instead of ✕ / more; dc-event has a red ring round the back button.
- **Part 4: content under the bottom button or cut text**: participation-detail (定向成绩) and @live (取消报名), club-edit (+@live: intro, counter and 定位 hidden), market-membership@apple (plan row) and @apple-owned / @apple-signed-out (包含 under 恢复购买), club-detail@owner (开一场 text runs out of its disc); at the largest text size play-kit@coop-ax5 (等待中…), @countdown-ax5, @qa-ax5 (letters over 《), @walk-ax5.
- **Part 4: other structure or state than the HTML**: club-event shows the replied state instead of 我去 and the consent line; club-detail@share has 发给朋友 / 分享到... / 复制链接 instead of 微信好友 / 朋友圈 / 复制链接 / 生成海报 / 保存; market-membership has a 包含 list instead of 选择方案 and 开通; club-edit 城市 is a text field instead of a picker; participation-detail@live lacks 扫场地码 / 修改报名信息, @live-completed has no 开始游戏.
- **Part 4: text drifts**: club-calendar@empty 暂无排期 (source 还没有排期); participation-detail@live 在订单里办理 (not in source); play-lead 实线 / 虚线 (source 黄线 / 绿线); meetup-checkin 按住盖章 / 输入签到码 (no source either way).
- **Part 4 @live retakes (script)**: club-calendar@live (+@live-off: no event pictures, no RSVP), club-enroll@live (covers), club-event@live (+@live-off: the answer has no event, only 活动不存在), participation-list@live (covers). Design faults in part 4 live: club-badges@live (club line), club-detail@live (avatar under the cover), club-mine@live (切换城市), search-map@live (pin under the filter control), participation-detail@live (+@live-completed).

## Counts

| Part | Opened | pass | FAIL | doubtful | retake | no reference (no fault) |
|---|---|---|---|---|---|---|
| Part 1 | 88 | 44 | 29 | 9 | 0 | 6 |
| Part 2 | 124 | 57 | 58 | 5 | 0 | 4 |
| Part 3 | 114 | 49 | 37 | 14 | 7 | 7 |
| Part 4 | 141 | 71 | 32 | 6 | 6 | 26 |
| Total | 467 | 221 | 156 | 34 | 13 | 43 |

Pictures that could not be opened: none. Part 3: 134 pictures without sc-*, 114 judged, 20 not selected, 6 sc-* skipped. Part 4: 143 pictures, 141 judged, 1 not selected (search-map@empty), 1 skipped (studio2-test); 26 of the no-reference rows are app-only states (mostly play-kit large text) with no fault seen. Part 4 was published after the part 3 run (pictures commit efeae503).

## Five that matter most

1. **Play session does not render live**: play-session@live, @live-pending, @live-readonly and @live-stop are black pages, the recovery dialogs sit on black, and the normal page and play-session@menu lose 广播, 开始导航, 更多 and the menu list. This is the core game screen.
2. **@live screens lose sections the design has**: roam-session@live is a different screen; roam-passport@live lacks the city passport card; team-create@live has no team name field; poi-detail@live has no 开始挑战; journey-report@live has no 结算 / 分享; channel@live loses 搜索 and the level bar; im-new@live loses 新建群聊; participation-detail@live lacks 扫场地码 / 修改报名信息 and @live-completed has no 开始游戏.
3. **Messaging differs from the HTML**: im-list has no 收件箱 / 发件箱 tabs and shows another list; channel-chat and im-chat have no voice button; post-compose lacks four attachment types and counts to 5000; post-detail@live has no repost or comment actions.
4. **Bottom buttons and fades cover content, and debug controls show**: checkout hides 合计 and 包含, play-session@live-finish hides 本局结局, widgets-gallery hides its last widgets, team-join stamp is cut, participation-detail hides 定向成绩 and 取消报名, the StoreKit market-membership states hide the plan row and 包含 under the buttons, and several play-kit games cut their text at the largest text size; coupon-detail and ticket-detail show 模拟 scan buttons; monopoly shows Xiáo shuō / Arcade labels.
5. **Broken artwork and text drift**: p3-stamp-album@live stamps render as starburst streaks; p3-badge-wall (+@live) shows plain letter discs; place-card (+@live) has an empty black page above the sheet; withdraw-apply says 主理人 instead of 客服, ticket-wallet@empty and channel@live-dm change texts, theme-editor drops its hint. Part 4 clubs: club-detail (+@guest, @owner) lacks the 下一场聚会 / 俱乐部日历 / 分享出去的邀请页 rows, club-event shows the replied state instead of 我去, club-mine has no back button, and club-detail@share offers other share targets.
