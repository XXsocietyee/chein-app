# Parity G1 — roam (漫游)

- **Branch:** `parity/g1-roam` (from `origin/ui/combined-r7`). Draft PR #56.
- **MP source of truth:** `XXsocietyee/chengyin` `master`, `chengyinhub-xcx/`. This is the session checkout, not the app repo's `mp-source` branch.
- **Scope:** `pages/roam/index` (the 漫游 tab) and `subpackageRoam/{citynode-code, history, poi-detail, session, nearby, citystamp, my-teams, official-routes, official-route}`, plus the `subpackageRoam/components/cy/*` scenes those pages host.
- **Method:** I read each page's `.wxml`, `.js` and `.json`. A script checked every Chinese literal on each MP page against all app string catalogs and Swift sources (a text diff, not a visual one), and I read each hit in context. I spot-checked the open items in `docs/mp-gap/play-roam.md` by ID in the app source.
- **Strings:** all new or changed copy is in `tools/add_parity_g1_roam_localizations.py`. The script is idempotent and writes `Resources/Localizable.xcstrings`, with zh-Hans copied verbatim from the MP and an English entry for each key.
- **Checks run:** `tools/check_scaffold.py` passes. The a11y and typography lints pass. The related `Tests/ContractChecks` (nearby, team, official, roam, ugc) pass. `test_roam_paused_accessibility_ids.py` fails with an import error, and it fails the same way on the base branch.
- **Not run:** no Swift toolchain is available here, so there was no Swift compile, no simulator UI tests and no live backend.

## Inventory

| MP file | App file(s) | Gaps closed | Status |
|---|---|---|---|
| `subpackageRoam/official-routes/index` | `OfficialRouteViews.swift`, `NativeR2/MapHome/RoamMapHomeRoutes.swift` | The error state is now the MP `cy-error` 「线路加载失败」. The map-home list title is 「官方线路」. The entry card stays 「官方路线」, as in the MP passport card. | DONE |
| `subpackageRoam/official-route/index` | `OfficialRouteDetailView`, `E1OfficialRouteParts.swift` | The detail error copy is aligned. Cover, 节点（N）, 参考停留, the 56 pt thumbnail (RROUTE-4), not-found and share were already present. | DONE |
| `subpackageRoam/my-teams/index` | `NearbyTeamViews.swift`, `NearbyTeamMapViews.swift`, `OrientLobbyTeamsView.swift`, `MPReviewedPageScreen.swift` | The page now has the MP `.mt-seg` 「我的 / 附近招募 · N」, and the 附近招募 tab shows the 3 km recruiting list. Guests and `?tab=open` land on 附近招募. The tab takes one location fix like MP `loadOpen`; if that fails it shows 「需要定位才能看附近的队伍」. Other copy fixes: guest gate 「登录后查看」; failure 「附近的队伍获取失败」; application sub-lines (场次名 / 队长 X / 不能再申请这支队伍). 本场招募 (ownerType/ownerId) was already handled by `OrientLobbyTeamsView`. The join code, map button, stats row, pending counts and recovery panel (RTEAMS-3/6) were already present. | DONE |
| `subpackageRoam/nearby/index` | `NearbyTeamViews.swift`, `PlayAreaPopupCloseSurfaces.swift`, `RoamNearbyParityExtras.swift`, `RoamPlaceExtrasProduction.swift` | Rejecting an applicant now uses MP `team.reject`: 「拒绝「X」的申请？」 / 「拒绝申请」. The apply note uses full-width punctuation. On the official place card, 发布评价 no longer has the app-only confirmation. A missing rating shows 「先点星星打个分」 and missing text shows 「写一句游玩感受」. 「评价已发布」 appears only after the server accepts the review. A failed review shows 「评价没有发出去，请重试」. The 小红书 and quote copy toasts are verbatim. The game, steps, rating, quotes and reviews (`RoamPlaceExtras`) and the full-bleed map + panel (RNEAR-2/7) were already present. The challenge itself is `ChallengePOIHostView` (the PLAYPOI lane). | DONE |
| `subpackageRoam/session/index` (+ `scene-roam-session`) | `RoamSubpageParityViews.swift`, `RoamHistoryShareView.swift` | The footprint card now carries the brand line 「城瘾 · CityFog」. The render failure is 「足迹卡生成失败，请重试」 and the Photos-denied message is 「没有相册权限，允许后再重试保存」. The shared-mode states were already verbatim. The MP's 「微信分享」 / 「返回本次漫游」 are WeChat sheet chrome; the app uses the system share sheet instead. | DONE |
| `subpackageRoam/citystamp/index` | `RoamSubpageParityViews.swift`, `RoamStampSlipPhotoSaver.swift` | The save toasts and status lines are verbatim (已存进相册 / 存进相册失败，请重试 / 票图没下下来，请重试 / 先把小票撕下来 / 这张没有图可存), and download and write failures are now separate. The tear ≥ 80 pt, 60 % scratch, Reduce Motion / VoiceOver buttons and the 收下，出发 gate (RSTAMP-3) were already present. The exchange write stays owner-gated (`stampExchange`). | DONE |
| `subpackageRoam/citynode-code/index` (+ `scene-qr-citynode`) | `RoamCityVoucherCodeView`, `VerificationCodeView`, `Core/VerificationCodePresentation.swift` | The missing-param state is now 「链接已失效」 + 返回. The MP's 「核销码二维码没能生成」 and 「核销码有效期未确认」 never occur natively: the app draws the QR from the signed code and does not use `qrcodeUrl`, and a missing or invalid `ttlMs` already fails the strict receipt decode. | DONE |
| `subpackageRoam/history/index` (+ `scene-roam-history`) | `RoamHistoryViews.swift`, `RoamPassportHistoryView.swift`, `RoamHistoryRemoteStatusBanner.swift` | The local warning now reads 「本机补充记录暂时无法读取」 and the paging row 「加载更多漫游记录」. The merged local + server list with the partial-failure banner (RHIST-1/2/7), the tools row and the empty / in-progress states were already present. | DONE |
| `subpackageRoam/poi-detail/index` (+ `scene-roam-poi-detail`) | `RoamItemDetailView.swift`, `RoamPOIActions.swift`, `RoamPlaceExtras*` | The page is a thin shell around the scene. The scene's content, actions, recovery, reviews and gallery (RPOI-2/3/4/7/8) are present. The only unmatched string is the share-card fallback title, which is used for WeChat share cards only. | DONE |
| `pages/roam/index` (漫游 tab) | `RoamLiveSessionView.swift`, `RoamFinishReportView.swift`, `RoamOfficialArrivalSection.swift`, `OfficialActionViews.swift`, `MPGap/PlayRoam/RoamSessionToolsSheetView.swift`, `RoamHomeTabsView.swift`, `NativeR2/MapHome/*` | **New:** the brand opening (出发，去发现 / 漫游已开始 / 正在进入附近; 0.22 s with Reduce Motion) plays on a fresh start only. **Check-in / confirm-place failures** use the MP per-reason messages from `_sendCheckin` / `_discoverRoamPoi`, and the shop distance line reads 「还差 N 米才能打卡」. **Arrival verification** shows 「验证成功，已计入本场活动」 plus the 15-code `_arrivalReason` table. **Consent card:** 开启实时定位 / MP body / 同意并开启. **Location denied:** 未授权定位，无法开启实时漫游 / 在设置里允许使用位置后，再回来开启定位。 / 去设置. **Settle recovery:** 结果未保存，请重试 / 确认漫游结果. **HUD / settle labels:** 用时 / 地盘 / 勋章（枚）. **Clear-cache sheet** is titled 清空本机缓存. The live map + HUD (ROAM-4), the passport sheet and photo tiles (ROAM-3/8), the tools sheet order (迷雾, 地图样式, 减少动态效果, 位置分享, 位置权限, 后台持续定位, 到点提醒, 清空本机缓存; ROAM-9), the official arrival overlay guards and Square publish states were already verbatim. **Not ported, by design:** about 40 MP lines name internal states of the mini-program's own local-storage recovery journal (e.g. 足迹存档…请重试确认, 漫游关联响应不完整…), WeChat-only actions (微信好友, 长按复制文案) and toggle toasts (已开启迷雾). The app's `RoamLiveSessionController` journal has no matching states. It reports recovery through 漫游结果需要确认 / 结果未保存，请重试, and the native toggles show their own state. | DONE |

## Items from `docs/mp-gap/play-roam.md`

| ID | App evidence | Status |
|---|---|---|
| ROAM-3 / 4 / 8 / 9 | `RoamBrowserView` (sheet), `RoamLiveSessionView` (map-first HUD), `RoamPassportTileThumbnail`, `RoamSessionToolsSheetView` | DONE |
| ROAM-7 | `ReviewedPlayerWriteLeases`, `test_roam_entry_nearby_production.py` | BLOCKED-backend: guest read of `GET /api/roam/entry/nearby` needs the backend to allow anonymous access |
| ROAM-13 | `RoamHomeTabsView`, `RoamCityGuide*`, `PlayRoamRound4Views` | DONE |
| RNEAR-2 / 7 | `NearbyTeamsView` (`CYMapScaffold` full-bleed map + draggable panel) | DONE |
| RSTAMP-3 | `RoamStampSlipView` tear / scratch / gate | DONE |
| RHIST-1 / 2 | `RoamHistoryViews` merged rows + `RoamHistoryRemoteStatusBanner`, paging in `RoamPassportHistoryView` | DONE |
| RPOI-2 / 3 / 4 / 7 / 8 | `RoamItemDetailView`, `RoamPOIActions`, `PlayRoamRound2Views` | DONE |
| RTEAMS-3 / 6 | join-code toolbar, `leaderPending`, `NearbyTeamCommandRecoveryPanel` | DONE |
| RROUTE-4 | `OfficialRouteNodeThumb` (56 pt) | DONE |

No MP page in scope is missing from the app, so no row is `MISSING-PAGE`.

STATUS: DONE - every roam page and scene in scope matches the MP in copy, states and flow; ROAM-7 (guest nearby entry read) stays BLOCKED-backend; not compiled here (no Swift toolchain).
