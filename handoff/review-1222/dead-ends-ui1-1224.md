# Dead ends in Release: ui-1 lanes (L01, L03, L04, L05, L15, L16, L20, play-story, play-chapter)

Rule E: no dead buttons, fake success messages, sample data or 暂未开放 dead ends in Release.
Read-only audit. No app code, tests or project files changed.

## 1. Head and counts

- Batch head read: `684858dda` (ui/batch-1222-b27). Every confirmed row checked again on the newest head `3abe46617` (2026-12-23, ui/batch-1222-b27); the line numbers are those of `3abe46617`.
- Date of the audit: 2026-12-23.
- Lanes done: L20, play-story, play-chapter, L15, L01, L03, L04, L05, L16 (all lanes of this part).
- Confirmed faults: 7. Not reachable: 49. Not settled: 18.
- Release always builds a session and registers all live providers, guest too (App/QuestifyApp.swift:348, App/CheinDataLiveRegistry.swift), so `liveFlag` is on and the `nativeWhenLive` ids open the native lane pages.

## 2. Confirmed faults

| no. | page id | control | what happens in Release | file:line | way there | guest or signed in | smallest fix |
|---|---|---|---|---|---|---|---|
| L01-1 | app frame dock (home, roam, clubs, post-feed) | 状态 menu: 在线 / 闲置 / 请勿打扰 / 隐身 | Sets a local `session.presence` and toasts 状态：隐身 (or the chosen one). No server call; nothing else reads it (only Session.swift:187, Shell.swift:484-507). 隐身 and 请勿打扰 claim an effect that does not exist. Fake success. | CheinUI/Sources/L01Frame/Shell.swift:492-499 | App root draws the frame unhosted (CheinUI/Sources/CheinApp/CheinAppRoot.swift:346), so the dock is drawn on a root tab (Shell.swift:69, 145) > avatar (Shell.swift:297) > long-press opens the menu (Shell.swift:448, 475-477) > tap a status (:496-498). Second way: tap the avatar on 我的 again (Session.swift:524-532). | guest and signed in | Hide it in the live app: gate the hold action (Shell.swift:448) and `statusOpen.toggle()` (Session.swift:532) on `CheinData.samplesAllowed`; drop the presence dot outside previews. |
| L04-1 | city-stamp (cam) | camera flip button 翻转 | Toasts 已翻转镜头 and nothing else. The finder is a still picture (CityStampPage.swift:167); the real camera is the system picker opened by the shutter (L04CityStampCamera.swift:47-54). Fake success. | CheinUI/Sources/L04Passport/CityStampPage.swift:243 (copy L04Copy.swift:306) | 我的 > 印章 stat (L01Frame/L01MeLive.swift:169) > roam-passport, native when live (CheinRoute.swift:176) > 漫游记录 (L04Passport/PassportPage.swift:231-233) > a walk (HistoryPage.swift:300) > a place row (L04RecordLive.swift:269-271) > poi-detail, live page (L03RoamLive/L03Chrome.swift:562-563) > 投一张, drawn when `CheinCityStampGate.isOpen` (POIDetailLiveView.swift:291, 306-309) > city-stamp state cam (native when live, CheinRoute.swift:178) > controls drawn for cam (CityStampPage.swift:162, 229-252) > tap flip | signed in, with stamp writing on (App/CheinDataL04PassportLive.swift:426-427) | Hide the flip button in the live app (draw it only when `live == nil`); the system picker has its own flip. |
| L16-1 | complaint | 处理进展 › 刷新 | Waits on a timer (L16ComplKit.swift:41-48), then toasts 进展已刷新. No server read; the list does not change. Fake success. | CheinUI/Sources/L16Growth/ComplaintPage.swift:464-466 | 我的 > gear 设置 (L01Frame/L01Me.swift:36) > settings, native when live (CheinRoute.swift:166, 190) > 投诉建议 (L15Account/SettingsScreen.swift:138) > complaint, native when live (CheinRoute.swift:164) > growth lane (CheinApp/CheinAppRoot.swift:101-104) > ComplaintPage (L16Growth/L16Chrome.swift:1403-1404) > history block drawn after the live load (ComplaintPage.swift:73-95, 186-204) > 刷新 | signed in | Call the page's existing `refreshLiveHistory(_:)` (ComplaintPage.swift:98, adapter `complaintHistory()` in App/CheinDataL16GrowthLive.swift:335) and toast only after it loaded. |
| L15-1 | settings (隐私与定位 sheet) | 关闭附近的人位置分享 | Sleeps 0.8 s, then toasts 已关闭附近的人位置分享. No server call. Fake success. | CheinUI/Sources/L15Account/SettingsScreen.swift:1172, 1243-1254, 1269-1278 | 我的 tab > gear 设置 (CheinUI/Sources/L01Frame/L01Me.swift:36) > `settings` is native when live (CheinUI/Sources/CheinRoute/CheinRoute.swift:166, 190) > L15 SettingsScreen (L15Account/Catalog.swift:194-195) > row 隐私与定位 (SettingsScreen.swift:72) > sheet (:348-350) > button (:1172) | guest and signed in | Call the existing `privacyDisableNearby()` of the live `L15SettingsData` (App/CheinDataL15SettingsLive.swift:325) and toast only on true, as PrivacyScreen.swift:905 does. |
| L15-2 | settings (隐私与定位 sheet) | 撤回漫游定位同意 | Same 0.8 s sleep, then toasts 已撤回漫游定位同意. Nothing is withdrawn. Fake success. | SettingsScreen.swift:1198-1203, 1256-1267, 1269-1278 | same as L15-1 > button (:1198) | guest and signed in | Call the existing `privacyWithdrawRoam()` (App/CheinDataL15SettingsLive.swift:330), as PrivacyScreen.swift:412 does. |
| L15-3 | privacy | 系统权限设置 | Only toasts 打开 iPhone 设置 › 城瘾. iPhone Settings never opens. Dead row. | CheinUI/Sources/L15Account/PrivacyScreen.swift:373-375 | 我的 tab > gear 设置 (CheinUI/Sources/L01Frame/L01Me.swift:36) > `settings` is native when live (CheinUI/Sources/CheinRoute/CheinRoute.swift:166, 190) > L15 SettingsScreen (L15Account/Catalog.swift:194-195) > 隐私与定位 (SettingsScreen.swift:72) > 城市定位与更多隐私设置 (:1159-1161) > privacy page (Catalog.swift:202-203), manage section drawn (PrivacyScreen.swift:139-140) > row (:373) | signed in | Open `UIApplication.openSettingsURLString`, as L02Discover/SavedNotify.swift:1232 does. |
| L15-4 | settings (城瘾玩法 sheet) | the four step tiles (选一条路线, 报名拿票, 到点打卡, 盖下城市印章) | Each tap closes the sheet and toasts its own step title. Only closes the sheet. Dead row. | SettingsScreen.swift:607-610 | 我的 tab > gear 设置 (CheinUI/Sources/L01Frame/L01Me.swift:36) > `settings` is native when live (CheinUI/Sources/CheinRoute/CheinRoute.swift:166, 190) > L15 SettingsScreen (L15Account/Catalog.swift:194-195) > row 城瘾玩法 (SettingsScreen.swift:65) > HowToSheet (:388-390) > tile (:607) | guest and signed in | Draw the tiles as plain rows without a Button; keep 开始探索. |

## 3. Candidates not reachable in Release

### L20 and play-story / play-chapter
- play-arrive, play-scan, play-proof, play-merchant, play-lead, play-recap, fe-play, free-explore, play-hub: `L20Play.entry` sends them to other pages in a hosted app (CheinUI/Sources/L20Play/Catalog.swift:47-54).
- play-kit, play-sensor: `showsUnavailable` is true in Release (Catalog.swift:87-90).
- station-reveal: the only caller needs `CheinData.showsSample("ar-import")` (L01Frame/L01Template.swift:126-128).
- ar-reveal, playkit-holder: no caller outside the L20 catalog.
- play-story / play-chapter as own pages: only registered (L19Games/Catalog.swift:41-42); no route opens them. The live run opens the fork sheet and chapter page with server data (App/CheinDataL19GamesLive.swift:136-205, 391-410).
- L20 share panels and PosterSheet (sample recap card, fixed text): opened only from play-recap and fe-play (L20Play/Hub.swift:426, FidDReplay.swift:365, Explore.swift:993), which are redirected. The panels themselves are real (ShareLink, Photos, pasteboard; L20Share.swift:163-271).
- poi-challenge sample quiz, photo and medal: only when `data == nil` (L20Play/Poi.swift:243-258); the live provider is always registered (App/CheinDataL20PlayLive.swift:197).
- poi-challenge 这个地点的挑战暂未开放 (Poi.swift:153-156): the server's node status. An honest refusal, not a fault.

### L15
- Settings sample notification switches and 重新体验新手引导: only when `L15SettingsSource.data == nil`; Release registers it (SettingsScreen.swift:99, 116, 131).
- Governance fixture rows and sample appeal: `!live && samplesAllowed` (SettingsScreen.swift:879-880).
- 未成年模式, age gate, guardian auth: no L15MinorData provider is registered in App/, so not offered (SettingsScreen.swift:557-560).
- About 检查更新 and sample contact menu: hidden when live (AboutScreen.swift:96, 307).
- AccountShareSheet toast targets: Release draws `CheinShareTargets` (AccountSupport.swift:1561-1566).
- Profile edit sample 城瘾号, 更换背景, city fields: live-gated (ProfileEditScreen.swift:401, 472, 1404).
- Old App screens for settings, about, privacy, legal, deregister, marketing, profile-edit, address: native when live (CheinRoute.swift:166-173).

### L01
- Share sheet toasts 微信好友 / 朋友圈 / 海报 (Session.swift:773-785): Release draws `CheinShareTargets` (Shell.swift:694-699).
- Sample post menus, 转发, follow "+", 为你推荐: live posts use `liveMenu()` and `follow: nil` (L01PostFeed.swift:152, 289, 459, 878).
- `.qr`, `.playerCode`, `.shareProfile` sheets: only from the preview branch of 我的 (L01Me.swift:38, 60).
- Channel `.invite`, `.server`, `.collab` sheets: only from the sample ChannelRoot; Release draws `U3ChannelLiveRoot` (Catalog.swift:213).
- Mini player: needs `showsSample("mini-player")` (Session.swift:261).
- Home 季节限定 and invite banner: `isSample` (L01HomeA1.swift:65, 87). 成为商家: preview only (:507).
- Roam recover with `Task.sleep` (L01Roam.swift:317): the live states never reach it (L01Roam.swift:35-45).
- Template merchant notes, 已重新加载, AR import: `live == nil` or `showsSample` (L01Template.swift:113-135).
- Impact month share card and 老城记忆: `live == nil` / `samplesAllowed` (ImpactSafety.swift:522, 572, 597).
- safety-share / privacy-nearby 此功能暂不可用 (Catalog.swift:227-237): no Release opener.
- Login fake send with `Task.sleep` (L01Login.swift:689-718): only when `channel == nil`; the app passes a channel (App/LoginView.swift:504).

### L03 and L04
- `L03ShareSheet` and `L04ShareSheet` toast targets: Release takes the `CheinShareTargets` branch (L03Map.swift:593-598, L04Chrome.swift:821-841).
- RoamSessionPage (sample walk: share toasts, save image, L03Replay 保存图片): drawn only when `L03WalkWire.native` is false (L03Chrome.swift:555-559).
- POIDetailView sample page: Release uses `POIDetailLivePage` (L03Chrome.swift:562-564).
- `L03RoamPinSheet` 打开苹果地图 toasts: live pages pass no pins (L03Map.swift:537-539, RoamMapView.swift:64).
- Official route sample menu and share: live returns earlier / hidden (OfficialViews.swift:315, 510-526).
- Team invite pin 已婉拒 / 已静音: `!isLive` (RoamMapView.swift:63, 180).
- Nearby sample place card, 地图样式, 撤回, 举报, 去买票: not set or hidden when live (RoamNearbyView.swift:239, 485-487, 897, 914-918).
- RecordPage sample save/share toasts (RecordPage.swift:406-444): live uses `RecordLivePage` (L04Chrome.swift:494-499).
- Export 已保存到手机 (ToolsPages.swift:1638-1643): live ready always has a file and takes the `ShareLink` branch (:1622-1636).
- Season pages (上新时会提醒你, 已打开步行导航): no outside link; samples `showsSample`-gated (L04Season.swift:14).
- City stamp sample save (CityStampPage.swift:917-930): live uses `l04CityStampSavePhoto` (:903-915).

### L05 and L16
- journey-landing, journey-seats, journey-settle: open with missing-param when hosted (L05Journey/Flow.swift:42-43); their poster save, seats share and 已保存 never show.
- quest-cert: no opener outside the page (QuestCertView.swift:394).
- crew-diary, game-recap: entries gated on samples (L04Passport/ToolsPages.swift:139, L20Play/Hub.swift:440).
- character, orient-score, collection-book: redirected when live (L16Chrome.swift:98-99); 角色卡已刷新, 计分已刷新, 已提交，等待复核 never show.
- video-bounty: no native opener; the deep link is closed (App/MPParityDeepLinkEntry.swift:387).
- report preview form with a sample case number: the hosted route is the live safety write or missing target (L16Chrome.swift:110-118).
- report-detail 提交申诉: live reports are never appealable (L16LiveMap.swift:105).
- Prototype share rows (已发送给微信好友 …): Release draws `CheinShareTargets` (L16Chrome.swift:1089, ReportPages.swift:170, L05Journey/Chrome.swift:650).
- 3D badge 保存图片: `samplesAllowed` (AlbumBadges.swift:449). Xmas route and flip card: `huntOpen` = samplesAllowed (JourneyXmas.swift:257).
- Complaint sample submit (ComplaintPage.swift:244): with live data and no live topics the form never becomes ready (:56-57).
- `L16Outside` 已打开… toasts (L16Chrome.swift:39-60): every id L16 pushes is owned by a lane (L16Chrome.swift:160).
- journey-report sample rows, rank board, 结算: not drawn when live (JourneyReport.swift:222-226, 725-731).

## 4. Not settled

- poi-challenge, 确认 on the quiz step: when the server answers too far with a known distance, no note is set (L20Play/Poi.swift:228-232) and the quiz branch (Poi.swift:77-78) does not draw the 还差 N 米 pill. The tap ends with no message. Is a silent refusal a rule-E fault? If yes: set `live.note = message` for every `.tooFar`.
- play-chapter cover: `L19ChapterCover` draws nothing when `liveChapterRead` turns nil while it is up, and it has no close (L19Games/L19ChapterPage.swift:157-161). Can a re-read (resume, reconnect) lock the chapter while the cover is open?
- privacy page: between the first frame and the arrival of `privacySettings()` (PrivacyScreen.swift:813-814), `savesLive` is false (:885). A flip of 首页城市自动定位 or 附近的人位置分享 in that window toasts 已开启/已关闭 with no save (AccountSupport.swift:1532-1534). Is the switch drawn before the read ends?
- legal page 分享 (LegalScreen.swift:55) and profile post 分享 (UserProfileScreen.swift:935): the real share sheet, but with the generic app text and link (AccountSupport.swift:1563), not the document or post. Is that a wrong target (type 4)?
- settings 切换到商家端 (SettingsScreen.swift:285) opens the old `merchant-home` screen of another lane; not audited here.
- L01 first frame: ClubsPage, RoamPage, TemplateRoot and ImpactMonthPage start with `live = nil` and set it in `.task` (L01Clubs.swift:53-57, L01Roam.swift:53, L01Template.swift:56, ImpactSafety.swift:471). Is the fixture frame drawn (and tappable) before `.task` sets loading? Only a device run can tell.
- L01 live post with no valid id: falls back to `postHoldMenu`, whose 举报 has no target (Session.swift:827); `askBlock` says 这里暂时还不能屏蔽 when `authorID` is nil (L01PostFeed.swift:1032-1035). Can the server send a post without a valid id or member id?
- city-stamp, live: before the first shot the finder and the composer thumbnail show the stock flavor-tour.jpg (CityStampPage.swift:167, 657). Is that a sample shown as the player's photo (type 3)?
- city-stamp 全屏放大 (CityStampPage.swift:233-237): switches to cam-full with 正在打开相机 (:178-182) but opens nothing until the shutter. Dead or just a bigger finder?
- city-stamp 收下，出发 toasts 城市签已收进集邮册 (CityStampPage.swift:752) after `l04CityStampExchange`. Does the server file the stamp into the album?
- passport share (PassportPage.swift:58 > L04Chrome.swift:824) and roam start route rows from `L03Data.choices` until `liveChoices` loads (RoamStartView.swift:26): generic link instead of the passport; sample rows on a cold first frame?
- 那年今日 读取更多 (ToolsPages.swift:1185) stays drawn with no cursor and only says 没有更多了 (:1094-1096). Hide it as the goals page does?
- complaint 复制处理说明 (ComplaintPage.swift:298-302): on a pending complaint the note is "" (:68-69), so the pasteboard gets an empty string and the page says 已复制. A real but empty write: fault or not? If yes, leave the action out when the note is empty.
- p3-stamp-album 打开集邮相机 (AlbumStamps.swift:177, 185) and L01 城市贴纸 (L01Frame/L01RoamMapSheets.swift:432) open the camera even when stamp writing is off; it then only says 集邮相机暂不可用 (AlbumStamps.swift:636). Can a signed-in player outside China reach p3-stamp-album? If yes, gate the entries on `CheinCityStampGate.isOpen`.
- journey-promo invite row (JourneyPromo.swift:148-154) shares the base link, not the invite link; `L05JourneyPromoLink` has no URL (L05JourneyData.swift:86-99). Does the server send an invite URL?
- appeal row (AppealPage.swift:177-178) asks for orient-score of one session but opens the generic participation-list when live (L16Chrome.swift:98). Wrong target (type 4)?
- Xmas 图鉴 always shows 0 lit and 还没去过 (JourneyXmas.swift:237, 699, 725) while the city grid shows a live count (:213-215). Can the live count be above 0?
- complaint 投诉建议暂未开放 and report / appeal not-open pages (ComplaintPage.swift:181-183; App/CheinDataL16GrowthLive.swift:244, 278, 313): are these routes on in the 1.0 server? If yes, these never show.
