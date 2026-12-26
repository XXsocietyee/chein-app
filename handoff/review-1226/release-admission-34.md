# Release admission review, build 34

Material: origin/ui/batch-1222-b34-app at a28438c00, its diff against origin/ui/batch-1222-b32, open PR heads 1592, 1593 and 1601 (none of them is joined into b34). Read only, with git and the source; nothing was compiled or run, because there is no Swift toolchain here. "Checked" means I re-read the lines myself; "helper" means a delegated read that I did not repeat line by line. Coverage is partial: about 90 request shapes were traced, not every route the app holds.

## Faults

| # | Where | Tap path | What the player sees | Smallest repair | Confidence | P |
|---|---|---|---|---|---|---|
| 1 | Core/ContextualOperationProduction.swift:219 sends form `POST api/comment/add` through the composition transport (App/AppSession.swift:5934-5936). No branch of `guardedSend` names the path and no player grant path set holds it (App/ReviewedPlayerWriteLeases.swift:213-217, 924-960). The approval at App/ReviewedPlayerWriteLeases.swift:1166-1171 is never consulted. The request falls to the final else (App/AppCompositionRoot.swift:3750-3753). | 首页 › 推荐主题 or 发现 card › topic detail › 评价 › 写评价 › 发布 (activity detail 写评价 uses the same writer, not traced) | 暂时无法确认是否发布。可再次发布，不会重复 on every try (CheinUI/Sources/L17Topics/TopicReviews.swift:162) | One exact multipart branch for `api/comment/add`, gated on `contextualReviewApproval`, body rebuilt byte for byte | LIKELY (checked) | P1 |
| 2 | `POST api/orient/safety/check` with `{"topicId":N}` (Core/MPGap/PlayerContent/PlayerContentGapService.swift:177-181) is in the route table (Core/ChinaReviewedRouteCapability.swift:1727) but no App matcher admits it. `acceptsWrite` holds only team report and official command (App/AppCompositionRoot+ReviewedRoutes.swift:117-137). | Topic detail start sheet (App/PlayRuntimeGapViews.swift:337-341, App/TopicDetailView.swift:941), opened from app topic links | 网络异常，请重试; start never goes ahead | Admit keys == ["topicId"] with a positive integer in `acceptsWrite`. pr/1593 does exactly this (pr/1593:App/AppCompositionRoot+ReviewedRoutes.swift:122). | Refusal CERTAIN (checked); which tab paths open the sheet LIKELY | P2 |
| 3 | `PlaceDetail.delete` → `squareReader.deleteOwnLegacyComment` → form `POST api/comment/delete` `id` (App/CheinDataL03PlaceDetailPartsLive.swift:279-287, Core/SocialActionContracts.swift:307-311). No branch admits the path, so the final else refuses it. | 漫游 › a place › 地点详情 › 玩家评价 › trash on your own review › 删除 | 没有提交成功，请稍后再试; the review stays | `canDeleteReviews` false in Release (the server also refuses legacy deletes, App/CheinDataL06MessagesLive.swift:395-397) | CERTAIN (checked) | P2 |
| 4 | `ClubRemainingGapClient.toggleFollowAuthor` sends `api/user/follow/action` as `application/x-www-form-urlencoded` (Core/MPGap/Club/ClubGapRemaining.swift:109-115, Core/MPGap/MPGapHTTP.swift:141). The only matcher wants the multipart form rebuilt byte for byte (App/ReviewedProductionRoutes.swift:232-281). | 俱乐部 › a club › a post › 「+」 on the author (App/ClubPostRefFollowSession.swift:25) | 没有发送，请检查网络后重试 (CheinUI/Sources/L08Clubs/L08PostActions.swift:172, 187) | Build it with `AuthRequestBuilder.makeFormRequest`, as the home-feed follow does | Refusal CERTAIN (checked); badge on screen LIKELY | P2 |
| 5 | Topic detail 评价 list: `POST api/comment/list` with owner_type 1 and pageSize 20 (App/CheinDataL17TopicsLive.swift:249-258). The only matcher wants owner_type 3 and pageSize 50 (Core/ProfileFavoritesReadRoute.swift:65-77). | 首页 › 主题 card › topic detail › 评价 | 评价没能加载; 重试 fails again | An exact read branch for these fields | LIKELY (helper) | P2 |
| 6 | Club theme end with refunds: the route is admitted (App/MPFirstClubApprovals.swift:184, 339; App/AppCompositionRoot.swift:3717), but 结束主题 on the director page shows only when `CheinData.samplesAllowed` is true (CheinUI/Sources/L09ClubOffice/DirectorScreen.swift:610), which it never is in Release. The live theme console has settings only (App/CheinDataL10PickupLive.swift:160-170). The one real sender is the retired page (App/ClubGovernanceViews.swift:2458), reached only by a message page link. | 俱乐部 › club office › director › theme | No 结束主题 | Wire 结束主题 into the live console through `clubGovernanceCoordinator`, like `saveThemeSettings` | LIKELY (DirectorScreen line checked) | P2 |
| 7 | pr/1592 only: `POST api/club/post/feed` with `{"scope":"all","author":"me","limit":20}` (pr/1592:Core/MPGap/AccountPublish/AccountPublishGapModels.swift:476, caller pr/1592:App/CheinDataL15AccountProfileLive.swift:181-197). `ClubCommunityReadRoute` wants exactly `scope` and `limit` when there is no `beforeId` (pr/1592:Core/ClubCommunityReadRuntime.swift:92-100). | 我的 › own profile › 帖文 | Empty list, no error | Admit `author:"me"` as its own exact body and gate it like the home club feed | CERTAIN (checked) | P2 |
| 8 | Walk snapshot receiver read: `GET api/roam/share/snapshot` passes the early guard (App/AppCompositionRoot.swift:2772), and its branch checks only production gates, China and `isPublicTemplateViewer` (3727-3729). This must be closed in 1.0. Publishing a snapshot is closed (App/RoamShareLinkRow.swift:101-107). | Only by a link with a share token (App/MPReviewedPageScreen.swift:384-389, helper) | A friend's earlier footprint loads | `isRoamShareSnapshotApproved` false for 1.0 (App/AppCompositionRoot.swift:647) and refuse the branch | CERTAIN admitted (checked) | P3 |
| 9 | Nearby players: `POST api/roam/nearby-runners` is admitted with a lease issued to any signed-in China player, club or merchant (App/ReviewedPlayerWriteLeases.swift:1497-1507, branch App/AppCompositionRoot.swift:3175). Only the old `RoamBrowserView` and `RoamLiveSessionView` send it. | No tab-bar sender found | Nothing | `roamNearbyPlayers` returns nil in Release | LIKELY (helper) | P3 |
| 10 | 营销 › 付费权益: `POST api/merchant/subscription` and `POST api/merchant/commerce/capabilities` (Core/MerchantMarketingService.swift:146-154) have no matcher (App/ReviewedProductionRoutes.swift:183-185; App/ReviewedPlayerWriteLeases.swift:69 refuses `api/merchant/`). | Merchant tabs, which are off in Release (`merchantCenterEnabled` false, Core/PlayerLaunch.swift:10-14) | 商家营销加载失败 | Exact merchant-only matcher, or drop the surface | CERTAIN (checked) | P3 |
| 11 | pr/1593 only: `prepOpen` does not check the role (pr/1593:App/CheinDataL17TopicsLive.swift:1534); `GET api/play/setup` rides the player grant, which goes to player and club only (App/ReviewedPlayerWriteLeases.swift:1107). | A merchant-role account with a ticket › theme page | 开局前准备 · 加载失败 · 轻点重试 | Hide the row for other roles | LIKELY (helper) | P3 |
| 12 | CheinUI 显形 after scan-to-arrive needs `reveal=1`, which no caller passes, and `L20RevealData` is never registered (CheinUI/Sources/L20Play/Arrive.swift:384, 539). | Nothing opens it | Nothing | Remove it, or register it and pass the flag | LIKELY (helper) | P3 |
| 13 | 我的 › 黑名单 for a merchant-role account: the approval goes to player and club only (App/ReviewedPlayerWriteLeases.swift:1184-1197). | 我的 › 设置 › 黑名单 | Only this phone's blocks, with a this-device note | Issue it for merchant too, if intended | LIKELY (helper) | P3 |
| 14 | 首页 圣诞 card 领取码: `POST api/xmas-card/claim-code` has no matcher (App/MPGap/XmasHunt/XmasHuntEntry.swift:141-151). The code comments say this is intended. | 首页 › 圣诞 banner › finished run › card | A local 离线码, no error | None until the server serves it | CERTAIN | P3 |

Withdrawn after checking: the merchant AI insight route is not open. The marketing gate admits `api/ai/merchant/insight` (App/AppCompositionRoot.swift:655, 3733), but `URLSessionTransport` refuses every AI address for every host first (Core/AuthService.swift:49 → Core/ChinaReviewedRouteCapability.swift:949, Core/AIFeatureRoutes.swift:33-36). `insight: true` at :655 is only a leftover.

Privacy: one fetch path in pr/1592 needs a look; ask in private, CheinUI/Sources/L05Journey/JourneySettleLive.swift.

## Refused routes and their callers (Release)

| Method | Path | Caller | Refused by | Hidden or error |
|---|---|---|---|---|
| POST | api/comment/add | Core/ContextualOperationProduction.swift:219 | no branch; App/AppCompositionRoot.swift:3750 | error (fault 1) |
| POST | api/orient/safety/check | Core/MPGap/PlayerContent/PlayerContentGapService.swift:177 | no branch; :3750 | error (fault 2) |
| POST | api/comment/delete | Core/SocialActionContracts.swift:307 | no branch; :3750 | error (fault 3) |
| POST | api/user/follow/action (urlencoded) | Core/MPGap/Club/ClubGapRemaining.swift:109 | App/ReviewedProductionRoutes.swift:232-281 wants multipart | error (fault 4) |
| POST | api/comment/list (owner_type 1) | App/CheinDataL17TopicsLive.swift:249 | Core/ProfileFavoritesReadRoute.swift:74-77 | error (fault 5) |
| POST | api/club/post/feed (author me), pr/1592 | pr/1592:App/CheinDataL15AccountProfileLive.swift:181 | pr/1592:Core/ClubCommunityReadRuntime.swift:92-100 | empty list (fault 7) |
| POST | api/merchant/subscription | Core/MerchantMarketingService.swift:147 | no branch; App/ReviewedPlayerWriteLeases.swift:69 | error, merchant center off (fault 10) |
| POST | api/merchant/commerce/capabilities | Core/MerchantMarketingService.swift:153 | same | same |
| GET | api/play/setup (merchant role), pr/1593 | pr/1593:App/CheinDataL17TopicsLive.swift:1534 | player grant not issued | error (fault 11) |
| POST | api/xmas-card/claim-code | App/MPGap/XmasHunt/XmasHuntEntry.swift:141 | no matcher | local code, no error |
| GET | api/platform-pass | pass membership page | no table row and no branch; :3750 | page reached only by link, failed state |
| GET | api/media/asset status / retry | own media | `allowsStatus: false` (App/ReleasePlayerReadLeases.swift:99-105) | buttons hidden |
| POST | api/roam/presence | old roam tools sheet | App/ReviewedPlayerWriteLeases.swift:57 | toggle not shown in the live flow |

Checked and admitted exactly (examples): DM request accept/decline form, official broadcast click body, audit detail GET, follow list, blacklist reads and writes, privacy analytics, profile save, merchant reviewed reads, host cancel form (App/AppCompositionRoot+ReviewedRoutes.swift:86-115), team report, nearby team reads, topic and activity lists, publish-topic create and update, template draft and publish.

## Item 3: closed in 1.0

- Platform pass: closed. `applePassOnSale = false` (App/MPParityKit.swift:28), and the desk stops at Core/ApplePassDesk.swift:175. `GET api/platform-pass` has no branch and falls to App/AppCompositionRoot.swift:3750. Pass order writes are refused (Core/ChinaReviewedRouteCapability.swift:953).
- Roam presence: closed (App/ReviewedPlayerWriteLeases.swift:57; App/CheinDataL03RoamWalkLive.swift:55). Snapshot publishing: closed (App/RoamShareLinkRow.swift:101-107). Snapshot receiver read: open, fault 8. The walk picture is built on the phone and sends nothing.
- Nearby players: route admitted with no tab-bar sender, fault 9. Radio: no code found.
- Public shop read: closed. No production code issues the public-home approval; `guardedSend` refuses at App/AppCompositionRoot.swift:2895-2898.
- AI routes: closed for every host at Core/ChinaReviewedRouteCapability.swift:949 via Core/AuthService.swift:49. Entries are hidden by `aiFeaturesEnabled = false` (Core/PlayerLaunch.swift:18).
- Withdrawing money: closed. `ReleaseCommerce` closes withdrawal and payout (Core/ReleaseCommerce.swift:23-29), and the 提现 buttons are hidden (helper).
- Scan-entry AR: closed. The scan router only classifies links, and the CheinUI AR pages are sample-only (empty in Release) (helper).

## Item 4: open and limited

- Phone link for Apple sign-in: works. The SMS is multipart `phone` only, admitted at App/AppCompositionRoot.swift:2813. Link and confirm are urlencoded `phone`+`code`, then `linkTicket`, with the member's own token, compared byte for byte (Core/AccountPhoneLink.swift:19-41; App/AppCompositionRoot.swift:2829). Offered only when the server sends `accountLink`. (helper)
- Own photos: works. `GET api/media/asset/list` with an optional `beforeId` (App/AppCompositionRoot.swift:3276). Previews cover only the own list's images from the last 900 s, shrunk to 162 px. The status read and 重新提审 are closed (App/ReleasePlayerReadLeases.swift:99-105). (helper)
- AR reveal in play stops: works on the kit station page (App/NativeR2/Games/CameraKits.swift:1171-1173; spatial approval at App/ReviewedPlayerWriteLeases.swift:991-994, 1897; button at App/PlayKitPersonalForms.swift:215-217). It sends nothing of its own. The CheinUI copy is dead, fault 12.
- Host cancel: the event works (multipart `id` and `reason`, 1-100 characters, refund switch, App/AppCompositionRoot+ReviewedRoutes.swift:86-115). The session works (JSON `{activityId, clubId, reason, requestId}`, 场次管理 → 取消本场). The club theme route is admitted, but there is no live button, fault 6.
- Theme safety check (topic id only): refused, fault 2. The body is already topic id only.
- Team location: works. `GET api/team/area/state?activityId=`, then consent and sync with `activityId`, through the player grant (App/AppCompositionRoot.swift:3742). No team or member id is sent, and only a coarse 500 m area leaves the phone. (helper)

## Item 5: near-stop reminder location (commit f64740570)

- Start: only while the run is held, the app is in front, signed in, a stop is open and the switch is on (App PlayLiveWalk.swift:47-49, 174-183; L19LiveTools.swift:113-133). No permission prompt of its own (PlayLiveWalk.swift:73-76).
- Stop on leaving the page or going to the background: `scenePhase` and the task id cancel it, and `defer` releases the hold (PlayLiveWalk.swift:96-102, 124-131).
- Stop on account change: `releaseAll` (App/AppSession.swift:653). The epoch is part of the owner identity (PlayExperienceCoordinator.swift:282-284). The internal stream closes on the next view update, which is cleanup only.
- Background mode: Config/Info.plist:42 has `UIBackgroundModes` `location`, unchanged since b32 and used by roam and orienteering. The reminder never sets `allowsBackgroundLocationUpdates`; only SessionBackgroundLocationTracker.swift:60 does. There is no Always key, no region monitoring and no significant-change monitoring, and no entitlement has a location key. If 1.0 must ship without any background mode, this key is the one to decide on. (helper, plist line checked)
- Nothing new is sent: PlayLiveWalk.swift and L19WalkNotice.swift call no transport. (helper)

## Item 6: DEBUG, test hosts, samples

- `CheinData.samplesAllowed` is false in Release (CheinData.swift:26-32), so no sample card shows. It also hides the Release-needed 结束主题, fault 6.
- TEST host admission is off on the production host. Its signed-in list does not hold any path a Release 发布 send uses. (helper)
- The `#if DEBUG` blocks new since b32 are debug extras only (read-back, anchors, sample finish route, seedLink). `send` differs under DEBUG only by a log line (App/AppCompositionRoot.swift:2627-2634).
- Merchant marketing answers only from fixtures (Core/MerchantMarketingFixtures.swift:37-38) for 付费权益; the merchant center is off in Release (fault 10).

## Open PR heads

- pr/1592: fault 7. Its other new routes (team nearby count, topic list fallback, hangout nearby, team report, city node read) are admitted. Ask in private: CheinUI/Sources/L05Journey/JourneySettleLive.swift.
- pr/1593: it fixes fault 2. Fault 11. 举报 through `api/template/report` is admitted.
- pr/1601: no new route. The walk picture trim happens on the phone only.
- None of the three opens anything that must stay closed in 1.0.
