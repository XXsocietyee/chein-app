# Dead ends, ui-2 lanes (L08, L09, L10, L18, L21, my-projects, earnings, quest-cert)

Reading-only audit against the owner's rule E. No app code was changed.

## 1. Head and counts

- Batch branch `ui/batch-1222-b27`. Read at 684858dda. Every file:line was then moved to the newest head **3abe46617** (fetched 2026-12-24 UTC), and every confirmed row was opened again there.
- Date: 2026-12-23.
- Lanes: L08, L09, L10, L18, L21, my-projects, project-detail, the earnings pages, quest-cert, and the App/ screens opened from them. All done.
- **Confirmed faults: 8** (plus 8 rows for the club director page in a separate table; that page has no way in from Release).
- **Not reachable in Release: 40** candidate groups.
- **Not settled: 13**.
- Closed in 1.0 (topic-pricing, meetup-checkin, meetup-album, club-ai-plan, quest-cert): no live way leads to any of them from these lanes (see section 3).

How Release draws the lanes (applies to every row):
- Release always builds an `AppSession`, guests included (`App/QuestifyApp.swift:159`), and registers every live provider for it (`App/QuestifyApp.swift:348` > `App/CheinDataLiveRegistry.swift:30`). So guests are "live" too.
- Both Release roots set `cheinSessionPage` (`CheinUI/Sources/CheinApp/CheinAppRoot.swift:331`). So a lane's preview branch is never drawn in Release.

## 2. Confirmed faults

| no. | page id | control | what happens in Release | file:line | way there | guest or signed in | smallest right fix |
|---|---|---|---|---|---|---|---|
| L08-1 | club-detail | 主理人 card (概览 tab) | A Button that does nothing for a non-member. The live branch looks the leader's name up in the roster, but the roster is read only for members, so no page opens and nothing is said. Empty action. Kind 2. | `CheinUI/Sources/L08Clubs/ClubDetail.swift:1588` > `profile()` `:233-240`; roster read only `if value.joined` (`L08Clubs/L08LiveClubs.swift:222`) | 俱乐部 tab > a 推荐 / 附近 row (`L01Frame/L01Clubs.swift:226` `session.open("club-detail")`) > `L08LiveClubDetail` (`L08Clubs/Chrome.swift:583`) > 概览 tab, the default for a non-member (`ClubDetail.swift:920`) > tap 主理人 | guest and signed-in non-member | Draw the fact without an action (the existing `action: nil` branch, `ClubDetail.swift:1906-1913`) when `live != nil` and the roster has no member with a numeric id for the leader. The live club carries no owner id, so there is no page to open. |
| L09-1 | club-checkin | 报名名册: a registrant row, or its 待核销 / 已核销 tag | The push carries only `registrationId`, no `clubId`. The page falls back to the viewer's owned clubs. An owner of 2 or more clubs gets 链接已失效. An admin or verifier who owns no club gets 当前身份不能查看核销记录. The registration exists. Kind 4. | `CheinUI/Sources/L08Clubs/ClubRest.swift:1458`; fallback `L09ClubOffice/L09OfficeParams.swift:41-53`; states `L09ClubOffice/CheckinScreen.swift:323-333` | 俱乐部 tab > club detail > 管理 > 设置 sheet > 报名名册 (`L08Clubs/ClubDetail.swift:2785`) > `ClubEnrollPage(clubID:)` (`L08Clubs/Chrome.swift:598`) > tap a row (`ClubRest.swift:1647`) or the tag (`:1658`) > `checkin()` (`:1456-1458`) > `CheckinScreen` live read (`CheckinScreen.swift:318-333`) | signed in (owner of several clubs, or admin / verifier) | Add `"clubId": clubID` to the push params at `ClubRest.swift:1458`. `ClubEnrollPage` already holds `clubID` (`ClubRest.swift:1338`), and the page reads it first (`L09OfficeParams.swift:41`). |
| L09-2 | club-event-ops | 现场名册与核销 (场次工具 sheet), and the roster button of the stage card | Opens with `clubId` only, no `activityId`. A manager gets the club hub: no roster, no 标记到场. A check-in-only role gets 当前身份不能运营活动. The hub offers no way to pick a session. Kind 4. | `CheinUI/Sources/L08Clubs/ClubDetail.swift:3652` and `:2192`; target `L09ClubOffice/EventOpsScreen.swift:1453`, `:1546-1559` | 俱乐部 tab > own club detail > 管理 > 项目 card > 场次工具 (`ClubDetail.swift:2270-2272`) > 现场名册与核销 (`:3650-3652`) > `EventOpsScreen` live read (`EventOpsScreen.swift:1453-1464`). Or the stage card's roster button (`ClubDetail.swift:2188`, `:2192`). | signed in (club owner, admin, check-in role) | L08 has no live session id to pass. Hide 现场名册与核销 and the stage card's roster button when `live != nil`. 场次管理 (`onSession`, `:2191`) stays. |
| L10-1 | my-teams | 附近招募 tab: 附近队伍获取失败 · 轻点重试 | A guest gets the server answer "sign in" (`nearby.signIn`). The page shows it as a load failure. Every retry fails the same way, and no 登录 is offered. Dead row with a wrong reason. | `CheinUI/Sources/L10Teams/MyTeamsView.swift:410` (banner `:719-732`, retry `:724`); answer from `App/CheinDataL10TeamsLive.swift:104` | Roam tab > ticket 我的队伍 (`CheinUI/Sources/L01Frame/L01RoamTickets.swift:179` > `:238` `session.open("my-teams")`) > `L10Teams/Catalog.swift:97` `.live` > `:178` `MyTeamsView(live:)` > guest `phase = "signed-out"` (`MyTeamsView.swift:179`) > tap 附近招募 (segment `:105-114` > `switchTab` `:456` > `liveLoadNearby`) | guest | In `liveLoadNearby`, treat `nearby.signIn` like `live.isSignedIn == false` and show the existing signed-out 登录 branch (`MyTeamsView.swift:591`), as `PickupTeamsView` does (`L10PickupTeams.swift:151-154`). |
| L18-1 | template-editor (adopt) | 应用 on a library template; also 管理 > 复制为新模板 | Opens the blank 创建玩法 intro. The picked template is dropped: the session path has no query, and the intro builds the editor `from: nil`. Kind 4. | `CheinUI/Sources/L18Publish/Catalog.swift:169-172`; target `App/MPReviewedPageScreen.swift:483-485` > `App/SessionPublishingModesView.swift:89` | 模板 tab > 全部玩法 (`L01Frame/L01Template.swift:353`) > a row (`:392` `session.open("template-detail")`) > 应用 (`L17Topics/Templates.swift:167` > `apply()` `:184-190`, `["from": id]`) > template-editor, `from` kept (`CheinApp/CheinAppRoot.swift:223`) > `adoptsTemplate` (`L18Publish/Catalog.swift:251-253`) > bare path `pages/publish/template-intro/index` (`CheinRoute.swift:275`, `App/QuestifyApp.swift:422` `query: [:]`). Second way: 我的模板 > own row > 管理 > 复制为新模板 (`Templates.swift:597-599`). | signed in | Open the existing adoption editor with the id: `pages/publish/temp/index` with `from` (`App/MPReviewedPageScreen.swift:486-492`, `session.templateAuthoringEditor(from: query["from"])`), passed as a path with the id the way `club-chat/<id>` is (`App/QuestifyApp.swift:551`). Or hide 应用 / 复制为新模板 for live library templates. |
| L18-2 | publish-topic | 故事流 audio block: 预听音频 button and the length 0:32 | The tap toggles a wave and says 正在预听 / 已暂停, but nothing plays. Every real uploaded file shows the fixed length 0:32. Kind 1 and 3. | `CheinUI/Sources/L18Publish/TopicEditorScreen.swift:1766-1770`, `:1783` | 模板 tab > ＋ > 发布主题 (`L01Frame/L01Template.swift:76`, `:112-125`; `L01Frame/Session.swift:885`) > `TopicEditorScreen` (`L18Publish/Catalog.swift:180-185`) > 添加章节 (`TopicEditorScreen.swift:1018`) > chapter card (`:885-887`) > 故事流 sheet (`:1861`, `:1489`) > 音频, live file picker (`:1533-1539`) > block appended (`:3447-3449`) > block drawn (`:1764`) > tap play | signed in | When `livePublish` is on, hide the play button, the wave and 0:32; keep the file name and upload state. |
| L18-3 | publish-topic, project-edit | 节点 sheet: 到达与引导 · 导航到地点 (row with chevron) | The tap only shows the toast 到达后自动打开玩法. Nothing opens, nothing is set. Kind 2. | `CheinUI/Sources/L18Publish/TopicEditorScreen.swift:2942-2944` | Same as L18-2 to the chapter card > 创建节点 (`TopicEditorScreen.swift:948-949`) > `beginNode` (`:4752-4772`) > node sheet (`:2840`) > tap the row | signed in | Hide the row when `livePublish`, as the file does for 到访方式 just above (`:2925`). |
| P-1 | publish-activity (result) > my-projects | 我的项目 on the 活动已发布 page, and the result card above it | Opens my-projects on the 主题 tab, not 活动. The `tab` param is never read; L17 picks the tab from the page state only. A host with no themes sees 还没有主题 and not the event just published. Kind 4. | `CheinUI/Sources/L18Publish/PublishActivityScreen.swift:900` and `:872`; tab choice `L17Topics/Projects.swift:77` | Me tab > 我的项目 (`L01Frame/L01MeLive.swift:194`) > 活动 tab > 发布单场活动 (`L17Topics/Projects.swift:263`) > `publish-activity` (native when live, `CheinRoute.swift:178`; `L18Publish/Catalog.swift:178-179`) > submit (`PublishActivityScreen.swift:1697-1701` > `App/CheinDataL18PublishLive.swift:120`; route admitted, `Core/ChinaReviewedRouteCapability.swift:1086`) > result page > 我的项目 (`PublishActivityScreen.swift:900`) > `L18Routing.swift:146-159` > my-projects, tab 0 | signed in | Pass the state, as `L17Topics/Templates.swift:252` does for 模板: `L18Route("my-projects", state: "activities")` at `PublishActivityScreen.swift:872` and `:900`. |

### Club director page (L09ClubOffice/DirectorScreen.swift and its parts), being changed in other PRs

The page is not reachable in Release. `club-director` is not in `livePageIDs` (`L09ClubOffice/Catalog.swift:93-98`). A push with an `activityId` goes to the App's live desk (`Catalog.swift:174-177` > `App/CheinDataL08ClubsLive.swift:679-686`). The only L08 entry, 活动导演台, is drawn only when `live == nil` (`L08Clubs/ClubDetail.swift:2265`). These rows apply if it is ever reached.

| no. | control | what happens | file:line | fix |
|---|---|---|---|---|
| D1 | whole console | Only `L09DirFixture` data. In Release the fixtures are empty, so it shows 还没有活动. 开始活动 runs locally. | `DirectorScreen.swift:14`, `:212-213`, `DirectorParts.swift:206`, `:270-281` | Keep host-only. The live desk is the App's `SessionPlayRuntimeView`. |
| D2 | 开始活动 / 恢复本局 / 暂停 / 离线记录 / 结束主题 | Fake success: 活动已开始, 本局已继续, 本局已暂停, 已开始离线记录, 主题已结束. No server call. | `DirectorScreen.swift:752-774` | Hide in the live app. |
| D3 | 收到的申请 > 确认 (商家 sheet) | 已确认 … 承接 is local only. The application is a fixture. | `DirectorMerchants.swift:165`, `:171-173` | Hide in the live app. |
| D4 | 撤回 (商家 sheet) | 已撤回邀约 is a local `book.revoke` only. | `DirectorMerchants.swift:216-219` | Hide in the live app. |
| D5 | 邀请商家 > 发送 / 确认发送 | `Task.sleep`, then 邀请已发送. No server call. | `DirectorMerchants.swift:686-693` | Hide in the live app. |
| D6 | 招商码 / 分享 (pick page) | Toast only: 已打开这一站的招商码 / 已打开分享… | `DirectorMerchants.swift:371-376` | `CheinShareLink`, or hide. |
| D7 | 场次系列 rows, 添加日期 | Toast only: 已打开 … | `DirectorScreen.swift:339-340` | Hide in the live app. |
| D8 | `club-director` without `activityId` | The 此功能暂不可用 page. A dead end if a live caller ever pushes it. | `L09ClubOffice/Catalog.swift:185-193` | Keep every live caller on the App desk. |

## 3. Candidates not reachable in Release

- L10 `TopicDetailView.swift:720` 确认终价 > topic-pricing: `TopicDetailView` is built only in the preview branch (`L10Teams/Catalog.swift:232`), which needs `hosted == false` (`Catalog.swift:87`). That never happens in Release (`CheinAppRoot.swift:331`).
- L10 old screens `subpackageRoam/my-teams/index` and `pages/team/join/index`: `.routed` comes only when not live (`L10Teams/Catalog.swift:104-115`). Release is always live.
- L10 sample branches (lobby, 已婉拒, pickup safety and share sheets, 解散 for table leaders, 举报, `L10ShareSheet`, `L10InviteSheet`): `live == nil` or preview only. `L10TablesLeader` is adopted by no App type (`L10TablesModel.swift:427`).
- L10 live share and copy are real: `L10TeamShareButton` is a `ShareLink` (`TeamCreateView.swift:413`). `L10CopyChip` writes the pasteboard (`Support.swift:1499`). Team writes are admitted (`Core/ChinaReviewedRouteCapability.swift:1911-1914`, `App/ReviewedPlayerWriteLeases.swift:190-194`).

- L09 club-settlement and its toasts 对账表已生成 / 对账单已复制: L08 entries are drawn only when `live == nil` (`L08Clubs/ClubDetail.swift:2180`, `:2859`). L17 calls are behind `!L17Live.isLive` (`L17Topics/Earnings.swift:114`, `:249`, `:602-606`). The wallet entry needs `payoutEnabled`, which is false (`App/WalletCommerceViews.swift:487`).
- L09 club-payout: opened only from SettlementScreen (`SettlementScreen.swift:387`, `:402`).
- L09 club-live-board: opened only from DirectorScreen (`DirectorScreen.swift:250`, `:378`).
- L09 station-codes, lead-group, invite-log: no push of these ids outside the lane or in App/.
- L09 `OfficeShareSheet` sample rows (`OfficeChrome.swift:1176-1180`): nothing calls `office.share`, and Release filters them (`:1188-1190`).
- L09 event-ops 正在拨号… sheet: behind `live == nil` (`EventOpsScreen.swift:936`).
- L21 (whole lane: sc-collection, sc-item, sc-find, sc-merchant-home, sc-make): the only opener is the 我的城市收藏 card (`L16Growth/CollectionBookPage.swift:117`), drawn only `if L16CollectiblesEntry.isShown` (`:97`), which is `CheinData.samplesAllowed` (`:331-332`). No link table entry; the `chein://page/<id>` opener is DEBUG only (`App/NativeSessionLinkIntake.swift:18-20`).
- my-projects / project-detail > 定价 (topic-pricing, closed): `Projects.swift:1482` has no trailing button when `liveMode`; `:1848` is removed for live rows (`:1781`); `:1867` is removed in `editActions` (`:1821`). Live rows open as `live-topic-N`, so `liveMode` is true (`:1110`).
- project-detail sample sheets, stats and sections: behind `!liveMode` (`Projects.swift:1272`, `:1442`, `:1448`, `:1472-1486`). 取消发布 > 这个操作暂不支持 (`:1882`): hidden for a live row (`:1752`).
- my-projects 这个操作暂不支持 (`Projects.swift:383`, `:400`) and the sample success texts (`:408-456`): only for non-live ids; live cards keep actions that have writers (`:647-663`, `App/CheinDataL17TopicsLive.swift:236-267`).
- Me tab sample 项目 row (`L01Frame/L01Me.swift:176`, `:183`): only for the preview account.
- Earnings: 提现 hidden live (`L17Topics/Earnings.swift:154`); club payouts (`:114-115`, `:162`); 可提现 row not tappable live (`:304-313`); sample chart only without provider (`:220`, `:913`); 分佣 / 主办分润 hidden live (`:516`, `:773`). Old assetcenter screens are not opened live (ids in `nativeWhenLive`).
- quest-cert (closed): the only opener is inside quest-cert itself (`L05Journey/QuestCertView.swift:394`). No link or notification row.
- topic-pricing from L08 (`L08Clubs/ClubDetail.swift:2398`): guarded `live == nil`.
- L08 topic-pricing (`ClubDetail.swift:2398`): `guard live == nil` (`:2397`); a live owner's `.price` stage maps to `.run` (`L08DtKit.swift:133-139`).
- L08 club-ai-plan (`ClubDetail.swift:3632`): needs `L08Clubs.offersAIPlan` (`:3629`), false because `PlayerLaunch.aiFeaturesEnabled = false` (`Core/PlayerLaunch.swift:18`). Opened anyway, `Chrome.swift:611-614` shows the unavailable page.
- meetup-album: 看相册 needs a `MeetupAlbumSource` registration (none in App/) or `samplesAllowed` (`L08MeetupPages.swift:332`).
- meetup-checkin: no L08 route opens it; the in-page form needs `event.activityID` (`L08MeetupPages.swift:285-286`), which live rows never carry (`L08MeetupKit.swift:219-222`). The L17 到场签到 row (`L17Topics/Topics.swift:1123`) sits in `clubBlock`, drawn only when `L17Data.showsSamples` (`:1059`, `L17Topics/Data.swift:126-132`).
- L08 开一场 sheet (已开场：…, `ClubDetail.swift:3295-3308`): `.openSession` is never assigned.
- L08 扫码核销 模拟识别成功 (`ClubDetail.swift:3284`): `scanShown` is `!live` (`L08DtKit.swift:143`).
- L08 owner folds 我的合作 / 申请带队 / 可对接商家: `ownerFolds(live:)` is empty live (`L08DtKit.swift:121-123`).
- L08ShareSheet sample targets (`Chrome.swift:376-382`): with a provider the real `CheinShareSheet` is used (`:386`).
- L08 post 收藏 / 复制链接 / 置顶 / 编辑 / 删除, edit history, 欢迎语, 开放设置: `live == nil` (`ClubDetail.swift:1106`, `:1213`, `:2714-2720`, `:2737-2742`, `:3107-3126`, `:959-962`, `:2832`).
- L08 photo save 暂时不能保存 (`ClubDetail.swift:3564-3567`): live posts pass a remote picture (`L08LiveClubs.swift:89-90`).
- L08 group-code 保存到相册 (`L08OpPages.swift:807`): `live == nil && samplesAllowed`.
- L08 club-apply sample upload (`ClubForms.swift:1514-1516`, `:1834-1849`): `data == nil` only.
- L08 roles, notify, join-requests, members, badges, edit: every sample success sits after an `if let live { …; return }` (e.g. `L08OpPages.swift:331-334`, `ClubRest.swift:424`).
- L18 Studio2 pages (editor, invite, place, public, results, site, versions): opened only from each other. No `studio2-` id is opened from the live app; deep links map only publish-activity, template-intro and topicadd (`App/MPParityDeepLinkEntry.swift:342-345`).
- L18 game-import: every entry checks `gameImportShown` (`L18Publish/PublishTemplateScreen.swift:279`, `L01Frame/Session.swift:889`, `L17Topics/MyTemplates.swift:331`, `:402`); off in the App Store build (`CheinRoute.swift:142-148`).
- L18 ar-import: behind `showsSample("ar-import")` (`L17Topics/MyTemplates.swift:332`, `:361`; `L01Frame/L01Template.swift:124`).
- topic-pricing and topic-pricing-partner (closed): live entries removed (see my-projects above); topic-pricing-partner only from `TopicPricingScreen.swift:357`.
- L18 publish-map 开启 / 已打开定位设置 (`PublishMapScreen.swift:425-428`): prototype `no-permission` state only; the editor pushes `normal` (`TopicEditorScreen.swift:534`).
- L18 TemplateEditorScreen voice 已上传音频 / 试听 (`:1580-1612`), tool 已打开…设置 (`:1555`), 题干音频 (`:453`), coupon (`:849-850`): all `!liveBuild` (`:795`, `:918`, `:1435`).
- L18 TopicEditorScreen 线索与物品, 角色, 配乐, 章节音频 (`:2186`, `:730`, `:2152`, `:3890`, `:2822`): `!livePublish`. 相机已打开（原型） (`:3984`): live uses the system picker (`:1520-1525`). 撤回 / 下架 / 取消发布: hidden live (`:1358`, `:4111`).
- L18 PublishActivityScreen 已邀请 toast: not shown live (`:1494`).
- L18 TopicMerchantScreen 保存到相册 (`:878-881`): `samplesAllowed` only.

## 4. Not settled

- L10 `MyTeamsView.swift:1023` `faceStack` draws the fixed prototype faces `L10Faces.all` (`Support.swift:353`) on live team and nearby cards (`:843`, `:902`, `:969`). Do stock placeholder faces on real teams count as sample data? If yes, use `L10Avatar(name:)` with no picture, as `TeamLiveViews.swift:704` does.
- L10: a guest who opens a team invite link loses the code. The look-up runs only when signed in (`MyTeamsView.swift:174-176`). Is this accepted design?
- L09 `EventOpsScreen.swift:728-730`: a live 日期清单 row tap only shows "时间 · 状态" as a toast. Is an echo toast on a row a dead row?
- L09 `GovernanceScreen.swift:474`: a live 我的平台工单 row tap only shows "类型 · 状态". Same question.
- L09 `EventOpsScreen.swift:607-615`: 当前时区暂不能新建或修改排期 with no form, while the server's time-zone switch is off. Is a phone outside China time an accepted stated reason?
- project-detail opened with no live id (`L17Topics/Projects.swift:1114`, `:1190`, 这个项目不属于你): its ⋯ menu (`:1231-1234`) is drawn in every phase with sample actions, including 定价 (topic-pricing) and 下架 > 已下架，可随时重新上架 (`:1886-1887`). We found no live caller that opens project-detail without a live id (the L10 承接审核 row is preview only). Is there one? If yes, draw the share and ⋯ items only when `showsContent`.
- project-detail 分享 (`Projects.swift:1225-1227` > `Sheets.swift:682`): the link is `CheinShareLink.link()` with no path, so it opens the app's start page, not the project. Is a bare share link a page without its target?
- L08 club-create 暂不能创建俱乐部 (`ClubForms.swift:2027-2035`) when `createEligibility` is `.closed` (`App/CheinDataL08ClubsLive.swift:137`, `:147`; approval needs the China market, `App/AppSession.swift:5906`). club-mine hides its entry then, but other lanes open club-create without checking (`L01Frame/L01Clubs.swift:186`, `:351`; `L09ClubOffice/WorkbenchScreen.swift:183`). Is club creation closed in any Release market?
- L08 club-edit cover / logo: only 当前账号暂不能上传图片 when `canUpload` is false (`ClubForms.swift:3489`; `App/CheinDataL08ClubAdminLive.swift:85-88`). Is album upload approved in every market where club-edit opens?
- L18 topic-merchant-info / topic-merchant-apply: in Release the gate always gives 链接已失效, because `PlayerLaunch.merchantCenterEnabled` is false (`App/CheinDataL18PublishLive.swift:94-95`, `Core/PlayerLaunch.swift:13`, `L18PublishData.swift:834-835`). The only live way in is a 受邀 card in 我的项目 (`L17Topics/Projects.swift:769`, `:845-846`; set at `App/CheinDataL17TopicsLive.swift:511`). Does the personal topic read (`App/CheinDataL17TopicsLive.swift:217-223`) ever return 受邀 rows? If yes, hide the card while the merchant center is off.
- L18 节点 sheet 下一站 (`TopicEditorScreen.swift:2946`, `:4153-4159`): the pick sets `form.nextStop`, which is never sent (`L18PublishData.swift:647-665`). Is a setting that is kept but never published a fault?
- L18 故事流 sheet ✓ > 故事流已保存 (`TopicEditorScreen.swift:1478-1480`): it only closes the sheet; the server save comes with 发布. Does that word count as fake success?
- L18 分享 in template-editor 更多 > 分享给合作者 (`TemplateEditorScreen.swift:1148`, `:1161`) and the topic editor (`TopicEditorScreen.swift:4164`, `:1308`): a real `ShareLink`, but it sends only the title, no link. Acceptable?
