## Sub-lane S: roam sub-pages (subpackageRoam) and tools pages (subpackageTools)

MP source: `/home/user/chengyin/chengyinhub-xcx` (feature/wave2-integrated-1130). New copy is in `Resources/ParityG8JourneyS.xcstrings`, written by `tools/add_parity_g8_journey_s_localizations.py` and read through `G8JS`. Tests are in `Tests/AppUnitTests/G8JourneySTests.swift`. This part builds on the G1 roam work (`docs/parity-g1/roam.md`) and the G5 S2/S9 rows. Fix commits: **9a408ec20** (voucher guest gate, session, replay, node card, nearby, citystamp) and **474e64f6f** (POI merchant group).

How to read the tables: the MP column cites paths relative to the MP root, and the App column cites `App/` files. NATIVE-EQUIVALENT means the content is the same and only the control differs, with the reason given. Shared files: `VerificationCodeView.swift` (also used for ticket codes), `RoamExperienceComponents.swift`, `NearbyTeamViews.swift`, `NearbyTeamMapViews.swift` and `NearbyMapDiscoveryView.swift`. Each of these got only small, additive edits that are gated to this feature. Nothing in sub-lane R's roam-home files was edited. The one exception is the `RoamRouteSketchView` empty line: it is now gated by an environment flag, defaults to off, and is unchanged for R's finish report.

## 据点核销码 (subpackageRoam/citynode-code/index)

App: `RoamCityVoucherCodeView` (RoamSubpageParityViews.swift:519) hosts `VerificationCodeView` (city voucher, `autoIssue`).

| MP | App | verdict |
|---|---|---|
| The nav bar appears only in the missing and guest states. Ready, error and loading exit through the voucher ✕ (index.wxml:10) | System navigation bar with back. The node name is the inline title (VerificationCodeView.swift:35) | NATIVE-EQUIVALENT: a NavigationStack back button instead of a custom ✕. The title gives the node context that the MP card loses in embedded mode |
| Missing poiId: cy-empty missing-param 「链接已失效」 + 返回, no retry (index.wxml:12-18) | `CYEmptyState` 链接已失效 + 返回 (RoamSubpageParityViews.swift:534) | SAME |
| Guest: cy-access-gate 「登录后查看」 + 登录, no issue request (access-gate wxml:12, index.js:46) | Was 请重新登录后获取二维码。; now `G8JS` 登录后查看 + 登录 sign-in sheet (VerificationCodeView.swift:172) | FIX → fixed in 9a408ec20 |
| Loading: qr placeholder spinner, aria 二维码加载中 (qr-voucher wxml:16) | `ProgressView` 正在获取实时码… (VerificationCodeView.swift:141) | NATIVE-EQUIVALENT: system ProgressView with the words spoken (P10) |
| Ready: QR with the black 城瘾 logo in the centre (qr-voucher wxml:14,21-27) | Local CoreImage QR, level H, black logo in a white cut-out (VerificationCodeView.swift:210-240) | SAME (drawn from the signed code, never from `qrcodeUrl`) |
| 「Ns 后自动刷新」 countdown (scene-qr-citynode wxml:3) | `roamSub.w208.voucher.countdown` Ns 后自动刷新 (VerificationCodeView.swift:124) | SAME |
| desc 出示给商家扫码领券 (wxml:3) | `roamSub.w208.voucher.desc` (VerificationCodeView.swift:128) | SAME |
| Auto refresh at 0 and on return from background (js:24-31, 55) | `.task(id: scenePhase)` tick, `model.tick()` re-issue (VerificationCodeView.swift:70-80) | SAME |
| Error: no_data icon + 暂时无法生成核销码，请稍后重试 / 网络异常，请稍后重试 + 重试 (js:8,45,52) | ContentUnavailableView with the same two lines + 重试 (VerificationCodeView.swift:143-152, `RoamCityVoucherCopy`) | SAME |
| 核销码二维码没能生成，请重试 when there is no `qrcodeUrl` (js:46) | Not reachable: the QR is drawn locally | NATIVE-EQUIVALENT: the native code never depends on the image URL |
| 核销码有效期未确认，请重新生成 when the TTL is missing (js:48) | A strict receipt decode rejects a missing ttl and shows the issue-failed line | NATIVE-EQUIVALENT: same outcome (error + retry), with the generic line |
| Theme: theme-dark | `cyDomainScreen` player surface | SAME |

## 漫游记录 (subpackageRoam/history/index + scene-roam-history)

App: `RoamHistoryView` (RoamHistoryViews.swift:3), `RoamHistoryParityStrip` / `RoamRunCardParityMeta` / `RoamHistoryToolsRow` (RoamSubpageParityViews.swift), `RoamHistoryRemoteStatusBanner`, and `RoamPassportHistoryView` for the server list.

| MP | App | verdict |
|---|---|---|
| Title 漫游记录 (index.wxml:9) | `.cyPageTitle("roam.experience.history")` 漫游记录 | SAME |
| Guest: access gate 登录后查看 (index.wxml:4) | `RoamPassportSignedOutState` 登录 sheet (RoamPassportHistoryView.swift:16) | SAME |
| Loading 正在读取漫游记录… (scene wxml:3) | `CYSkeleton` with the same label (RoamHistoryViews.swift:44) | NATIVE-EQUIVALENT: skeleton row, same words for VoiceOver |
| Error 漫游记录加载失败 + 重试 (scene wxml:2) | `RoamExperienceIssue` failureTitle `roam.history.loadFailed` + 重试 | SAME |
| Partial remote failure 漫游记录读取失败，当前仅显示已读取记录。点此重试 (wxml:6) | `RoamHistoryRemoteStatusBanner` tappable row (RoamHistoryRemoteStatusBanner.swift:17) | SAME |
| 本机补充记录暂时无法读取 (wxml:7) | `unreadableNotice` + 重试 (RoamHistoryViews.swift:22) | SAME |
| Total: big km in bold italic, then 次漫游 / 家店 / 用时 (h:mm); unknown → — (wxml:9-16) | Big km `.data2XL` + `RoamHistoryParityStrip` (RoamSubpageParityViews.swift:10) | SAME |
| Tools row 那年今日 / 月度回顾 / 导出 with icons calendar/list/download (wxml:18-22) | `RoamHistoryToolsRow` calendar / list.bullet / arrow.down.doc (RoamSubpageParityViews.swift:146) | NATIVE-EQUIVALENT: SF Symbols. 导出 shows only when the owner-only export reader exists (capability gate) |
| Month header `YYYY年M月` above the first card of each month (js:151,183) | `RoamHistoryMonthHead` `.year().month(.wide)` | SAME |
| RunCard: route map (real map when coords exist, sketch otherwise), route icon + `{zone}漫游` / 城市漫游, dateCard `M月D日 周X · 凌晨/上午/下午/晚上`, km / 探店 / 用时, medal stars, N 枚邮票 (wxml:28-48, js:181-196) | `RoamRouteThumbView`, `RoamRunCardTitle`, `RoamRunCardDateLine`, `RoamRunCardParityMeta` (RoamSubpageParityViews.swift:54-140) | SAME |
| Card tap → session page (js:209) | `NavigationLink` → `RoamHistoryDetailView` with zoom hero | NATIVE-EQUIVALENT: a push with matchedGeometry continuity |
| In progress: 正在漫游中 / 结束后收录 / 回到地图 (wxml:53) | `localWalk.noticeKeys` + 回到地图 (RoamHistoryViews.swift:48-52) | SAME |
| Empty: 还没有漫游记录 + 出发第一次漫游 (wxml:54) | `CYEmptyState` same copy, primary (RoamHistoryViews.swift:55) | SAME |
| 加载更多漫游记录 (wxml:55) | `CYLoadMoreRow("roamSub.g1.history.loadMore")` on the server list (RoamPassportHistoryView.swift:126) | SAME |
| Staggered list entry motion (`pmList`) | List insertion; Reduce Motion honoured globally | NATIVE-EQUIVALENT |

## 本次漫游 (subpackageRoam/session/index + scene-roam-session)

App: `RoamHistoryDetailView` (RoamHistoryViews.swift:373), `RoamSessionParityHeader` (RoamSubpageParityViews.swift:187), `RoamSavedRouteReplayView` and `RoamRecordedStats` (RoamExperienceComponents.swift), `RoamSharedFootprintView` for `shareToken` links, and `RoamHistoryShareView` for the share sheet.

| MP | App | verdict |
|---|---|---|
| Title 本次漫游 (index.wxml:8) | `.cyPageTitle("roam.experience.session")` | SAME |
| Subtitle `M月D日 周X · HH:mm` (start time; index.wxml:8, js:170-173) | Was `YYYY年M月D日 周X · 用时`; now `M月D日 周X · HH:mm` from the record start (`ts`) (RoamSubpageParityViews.swift:187-206) | FIX → fixed in 9a408ec20 |
| Loading 正在读取本次漫游 + skeleton (scene wxml:2-3) | `CYSkeleton(.detail, "roam.session.loading")` | SAME |
| Error 这次漫游无法打开 + 重试 (wxml:5) | `RoamExperienceIssue` failureTitle `roam.session.openFailed` | SAME |
| Empty 找不到这次漫游 + 返回漫游历史 (wxml:6) | `CYEmptyState` same copy and action | SAME |
| 本次路线 eyebrow + `dateFull` without a year (wxml:13-14) | Was dated with the year; now `.month().day().weekday()` (RoamHistoryViews.swift:415) | FIX → fixed in 9a408ec20 |
| 回放路线 / 重新回放 / 跳过 (wxml:16-19) | Same keys; system buttons under the sketch (RoamExperienceComponents.swift:438-455) | NATIVE-EQUIVALENT: placement under the map with 44 pt targets |
| Progress bar + 正在沿足迹前进 · N% / 路线回放完成; nothing when idle (wxml:32-36) | Was 正在沿足迹前进 (no %) and an idle 完整足迹 · 可随时回放 line that the MP does not have; now `G8JS` 正在沿足迹前进 · N%, 路线回放完成, and no idle line (RoamExperienceComponents.swift:463-471) | FIX → fixed in 9a408ec20 |
| No track: 这次没有记录到连续轨迹 (wxml:30) | Was 没有已记录的轨迹; the session card now says 这次没有记录到连续轨迹 through `roamSketchSessionEmptyCopy` (RoamExperienceComponents.swift:322-340) | FIX → fixed in 9a408ec20 |
| 这台设备没有本次路线；仅显示平台记录的完成统计 (server fact, wxml:30) | Server facts open `RoamPassportRecordView`: `RoamPassportTrackView` + its boundary line (RoamPassportHistoryView.swift:227-228) | NATIVE-EQUIVALENT: same meaning, on the server-record sheet |
| kv rows 总距离 km / 时长 / 探店 N 家 / 到达 N 处 / 探索度 N% (wxml:39-45) | `RoamRecordedStats` same five rows (RoamExperienceComponents.swift:376) | SAME |
| 解锁奖励: star hex + name + 成就, or 这次没有解锁新奖励 (wxml:47-58) | star.fill + name + 成就; empty line (RoamHistoryViews.swift:422-445) | NATIVE-EQUIVALENT: SF Symbol instead of the drawn hexagon. The app adds a per-medal share and a 勋章收藏 link (approved P8) |
| 点亮地点: icon by cat + name + `catLabel or 点亮`, or 这次没有点亮新地点 (wxml:60-70) | storefront / leaf / mappin + name + 点亮 (RoamHistoryViews.swift:449-462) | SAME. Native records carry no `catLabel`, so the MP falls back to 点亮 as well |
| 分享足迹卡 CTA, hidden on a friend's snapshot (wxml:72-74) | `roam.share.open` 分享足迹卡 (RoamHistoryViews.swift:464) | SAME |
| Shared link states: 正在打开朋友分享的足迹 / 这条足迹无法打开 + 重试 / 这条足迹已不再公开 + 去漫游看看 (index.wxml:11-13) | `RoamSharedFootprintView` (RoamSubpageParityViews.swift:269) | SAME |
| Share sheet 分享足迹卡: card with map, routeName, 已完成本次漫游, date, km / 探索度 / 处到达, 城瘾 · CityFog (index.wxml:21-51) | `RoamHistoryShareView` composer card: eyebrow, 城市漫游, date, 处到达 / 总距离 / 探索度, brand 城瘾 · CityFog | FIX-BLOCKED (shared with sub-lane R): the composer is shared with R's finish-report share and is the approved `CYShareComposer` visual. Switching the title to `routeName` and dropping the year needs an owner call on whether the session card should differ from the finish card |
| 正在生成足迹卡 progress; 足迹卡生成失败，请重试 + 重新生成 (wxml:31,71) | `CYSharePrepareButton` states; `roam.share.renderFailed.session` | SAME |
| 保存到相册; 没有相册权限… (wxml:61-63) | Photo-save controls + Settings route (RoamHistoryShareView.swift:300-340) | SAME |
| 微信分享 / 返回本次漫游 (wxml:64-74) | System share sheet; 完成 toolbar | NATIVE-EQUIVALENT: UIActivityViewController and a sheet dismiss, not WeChat chrome |
| Link line: 当前可见范围为仅自己… / 足迹链接没生成…重试 (wxml:56-58) | `RoamShareLinkRow` / `RoamShareLinkDormantNotice` 足迹链接没生成，朋友点开只能看到漫游首页 | NATIVE-EQUIVALENT: iOS does not publish share links; the dormant line is verbatim |

## 节点详情 (subpackageRoam/poi-detail/index → subpackageMember scene-roam-poi-detail)

App: `RoamPOIDetailHost` → `RoamItemDetailView` (RoamItemDetailView.swift), `RoamPOINodeParityCard` / `RoamPOIUnavailableView` / `RoamPOIMissingView` (RoamSubpageParityViews.swift:435-515), `RoamPlaceExtrasMount` and `ChallengePOIHostView` (the challenge belongs to the PLAYPOI lane).

| MP | App | verdict |
|---|---|---|
| Title from scene-sheet (wxml:1-2) | `RoamItemDetailTitle`: the node name inline, 地点 while unknown | SAME |
| Loading cy-skeleton card ×3 (scene wxml:1) | `CYSkeleton(.detail, "roam.place.loading")` | SAME |
| Error 节点无法打开 + 重试 (wxml:2) | `RoamStatusView` failureTitle `roam.place.openFailed` 节点无法打开 | SAME |
| Unavailable 节点未开放或已下线 + 返回地图 (wxml:3) | Was 据点未开放或已下线; now `G8JS` 节点未开放或已下线 + 返回地图 (RoamSubpageParityViews.swift:494) | FIX → fixed in 9a408ec20 |
| Empty 找不到这个节点 + 返回地图 (wxml:4) | Was 找不到这个据点; now `G8JS` 找不到这个节点 (RoamSubpageParityViews.swift:506) | FIX → fixed in 9a408ec20 |
| Node without a merchant: address + 官方据点 · 免费地点挑战 (wxml:6-8) | Address in 地点详情; the role line `g8js.poi.role` now heads the node card (RoamSubpageParityViews.swift:441) | FIX → fixed in 9a408ec20 |
| 导航 chip for a catalog place; tags (wxml:9-10) | `PlatformExternalMapHost` in 地点详情; 标签 row | NATIVE-EQUIVALENT: system Maps hand-off |
| 店铺相册 / 地点相册 with full photo, n / N counter and a thumbnail strip (wxml:12-19) | `NativeMediaGalleryEntry` (media.destination.poiGallery) | NATIVE-EQUIVALENT: native gallery with a swipe pager |
| Merchant hero: cover, logo avatar, name, business status, cityRole, tags (wxml:20-24) | `RoamPlaceHeaderView` + merchant section rows | NATIVE-EQUIVALENT: P15 header (approved) |
| 招牌主推 card, tappable when actionable (wxml:25-35) | Section 招牌主推 + activity / coupon-wallet link (RoamItemDetailView.swift:353) | SAME |
| Node card badge 漫游 · 到店互动; title `templateTitle or name or —` (wxml:37-38) | badge SAME. The title fell back to 据点任务待确认; now `G8JSPOINodeLines.title` gives — (RoamSubpageParityViews.swift:445) | FIX → fixed in 9a408ec20 |
| 节点已下线，保留历史记录(，已打卡待核销的券仍可出码领取) (wxml:39) | Was 据点已下线…; now `g8js.poi.offline(Voucher)` | FIX → fixed in 9a408ec20 |
| Meta: photo node → 到场拍照，观察答题，收藏勋章, else method label; + · 完成领券 (wxml:40) | Was the method label only; a photo node now shows the MP line (RoamSubpageParityViews.swift:452-456) | FIX → fixed in 9a408ec20 |
| Photo brief + 照片仅作任务凭证，不会自动公开到评价。 (wxml:41-42) | Was missing; now shown on photo nodes | FIX → fixed in 9a408ec20 |
| 拍照步骤已保存，接下来完成观察题。 + 重新拍摄 (wxml:43-44) | In `ChallengePOIHostView` (PLAYPOI lane) | FIX-BLOCKED (other lane): the challenge flow and its local photo progress live in the PLAYPOI challenge host |
| Badge line 完成挑战，收藏本地点探索勋章 / 地点挑战已完成，勋章已进入我的收藏 (wxml:45) | Was missing; now `G8JSPOINodeLines.badgeKey` | FIX → fixed in 9a408ec20 |
| 收藏 / 已收藏 / 处理中… toggle + 收藏状态没有更新 recovery (wxml:46-48) | `RoamPOIActionRows` favourite toggle (RoamItemDetailView.swift:233) | SAME |
| 导航 / 暂无导航 (wxml:49-50) | External-map host / `roamSub.w208.poi.noNavigation` 暂无导航 | SAME |
| 投一张 (wxml:52) | `RoamCheckinStampRows` 城市贴纸 / 今日城市签 | SAME |
| 商家信息无法打开 + 重试 (wxml:55) | `merchantRetrySection` (RoamItemDetailView.swift:286) | SAME |
| `storyTitle or 品牌故事` + description (wxml:57) | Was the story title only when present; now falls back to 品牌故事 (RoamItemDetailView.swift:337-340) | FIX → fixed in 474e64f6f |
| 基本信息: 商家名称 / 品类 / 收费方式 / 营业状态 / 门店地址 (wxml:58) | Header was 商家公开信息 with a bare name; now `基本信息` with a 商家名称 row; 收费方式, status, address and categories were already there (RoamItemDetailView.swift:329-351) | FIX → fixed in 474e64f6f |
| 地点详情: description; 资料来源 展开/收起 (wxml:59-63) | Section 地点详情 + extras photo credit | SAME |
| 玩家评价: `N 分 · N 条评价` / 暂无评分，等你来体验, reviews `name · 已完成挑战`, 删除我的评价, 写评价 sheet 评价据点 (wxml:64-93) | `RoamPlaceExtrasMount` reviews and composer (shared with the nearby place card) | FIX-BLOCKED (other lane / backend): the wave2 per-node review sheet (`/api/comment` for the node, delete own) is not in the app's extras reader. It needs a reviewed write path. G1 covered the nearby place-card review flow |
| Footer 导航 + primary 挑战已完成 / 正在确认 / 现场核验中 / 开始现场核验 / 结果待确认 / 出示核销码 / 继续答题 / 开始挑战 (wxml:77-81) | Header capsule 地点挑战 → challenge host; card status 挑战已完成 / disabled 开始挑战 (was 已完成 / 暂不可打卡); 出示核销码 link (RoamSubpageParityViews.swift:474-486) | FIX → fixed in 9a408ec20 (copy). The pending / re-verify states belong to the challenge host (PLAYPOI lane) |
| Pending check-in recovery: 查询当前状态 / 重新现场核验 (wxml:104-108) | `RoamPOIActionRows` pending state (RoamPOIActions.swift) | SAME (G1 RPOI-3) |
| Choice sheet 选择答案 / 提交 (wxml:94) | Challenge host quiz | SAME (PLAYPOI lane) |

## 附近的队伍 (subpackageRoam/nearby/index)

App: `NearbyTeamsView` (NearbyTeamViews.swift), `NearbyTeamMapViews.swift`, `NearbyMapDiscoveryView.swift`, `RoamNearbyParityExtras.swift`.

| MP | App | verdict |
|---|---|---|
| Back pill beside the capsule (wxml:10-12) | System back | NATIVE-EQUIVALENT |
| Full-bleed free-map with team avatar markers and place pins (wxml:14-20) | `CYMapScaffold` full-bleed map + panel (RNEAR-2/7) | NATIVE-EQUIVALENT: MapKit |
| Filter chips 全部 / 主题队伍 / 地点玩法▾ / 商家▾ (wxml:33-36) | Segmented 全部 / **队伍** / 地点玩法 / 商家 → the team chip now reads 主题队伍 (NearbyMapDiscoveryView.swift:195) | FIX → fixed in 9a408ec20 |
| Dropdown options 全部地点 / 全部商家 + tags from the screen's data (map-layers.js:30) | Was 全部分类 for both; now 全部地点 / 全部商家 by layer (NearbyMapDiscoveryView.swift:206,213) | FIX → fixed in 9a408ec20 |
| Per-option counts in the dropdown (wxml:147) | Menu picker without counts | NATIVE-EQUIVALENT: system menu Picker; counts are visible in the header line |
| 地图 / 列表 icon switch (wxml:40-43) | Toolbar segmented 地图 / 列表 (NearbyTeamMapViews.swift:27) | NATIVE-EQUIVALENT |
| List header `范围 N 公里内 · N 个`, counting every row (wxml:47) | Was `范围 N km 内 · N 支` (teams only); now `G8JS` `范围 N 公里内 · N 个`, teams + discovery rows (NearbyTeamMapViews.swift:121-128, NearbyTeamViews.swift:245) | FIX → fixed in 9a408ec20 |
| List rows: image, name, sub, badge (wxml:48-57) | `NearbyTeamListRow` + `NearbyMapDiscoveryRow` | SAME |
| 附近暂无节点 (wxml:58,71) | `nearby.map.empty` 附近暂无节点 | SAME |
| Load error 当前内容无法查看 / 附近信息获取失败 + 重试 (wxml:61-63) | `NearbyLoadIssueCard` / discovery status rows | SAME |
| Strip header `附近 · N 支队伍 · N 处地点 · N 家商家` / `附近 · 0 个节点` (js:331) | Was 附近的队伍 · N 支在招募; now `G8JSNearbyHeader` (NearbyTeamMapViews.swift:10-25, 136-170) | FIX → fixed in 9a408ec20 |
| Corner controls 范围 / 地图样式 / 我的队伍 · N (wxml:83-88) | `NearbyTeamCornerBar` + range / map-style sheets with toasts | SAME |
| Team half-sheet: heading, faces, members line, notice, primary/secondary, foot, 举报队伍 (wxml:93-113) | `teamCard` + `NearbyTeamReportEntry` 举报这支队伍 | SAME |
| Leader sheet `我的队伍 · {heading}`, 申请加入（N）, 拒绝 / 同意, 暂无申请 (wxml:117-139) | `applicantSection` + `NearbyTeamReviewView` (拒绝「X」的申请？) | SAME |
| POI flip card: chip, photo swiper, 翻面看介绍, 上滑展开, 地点玩法 steps, 小红书, 网上怎么说, 玩家评价, 发布评价, 资料来源 (wxml:153-253) | Discovery row → place detail sheet (`RoamItemDetailView` + `RoamPlaceExtras`): same content as a native sheet | NATIVE-EQUIVALENT: a sheet with detents instead of the flip/expand card (approved native restyle). The content rows are verbatim (G1) |
| proto-cam 开始挑战 camera (wxml:258) | Challenge host camera | NATIVE-EQUIVALENT |
| result-sheet failures (map-team.js:96-125) | `nearby.error.*` / `team.reject.*` toasts | SAME |
| team-recovery-panel (wxml:271) | `NearbyTeamCommandRecoveryPanel` | SAME |
| The header line hides when the layer filter is 地点 / 商家 | The MP strip header always shows (with 0 支队伍) | FIX-BLOCKED (minor, deferred): showing the team count line under a non-team filter changes the `includesTeams` gate that `test_nearby_empty_read_state` pins; left for the nearby owner |

## 城市签 / 城市贴纸 (subpackageRoam/citystamp/index)

App: `RoamCityStampFlowView`, `RoamStampSlipView`, `RoamStampSlipSaveRow`, `RoamStampCameraView` (the camera step).

| MP | App | verdict |
|---|---|---|
| Step ① cam: proto-cam card with ✕ / 全屏 / 翻转 / shutter; 正在打开相机 / 相机没授权… (proto-cam wxml:5-20) | `RoamStampCameraView` pushed first (`openCameraFirst`) with the system camera, permission → 去设置 | NATIVE-EQUIVALENT: native camera page with the system permission flow |
| Nav: 今日城市签 / 城市贴纸 + `date · place` (wxml:19-24) | Inline title by kind + `date · place` line (RoamSubpageParityViews.swift:584-590) | SAME |
| Note header 给下一个来这里的人留一句 + n/30 + photo square (拍一张 / 重拍) (wxml:31-42) | `noteCard` (RoamSubpageParityViews.swift:630) | SAME |
| Textarea placeholder 比如：巷口那家豆浆七点才开，别去早了; aria 留一句给下一个人 (wxml:43-45) | Placeholder SAME. The VoiceOver label was missing; now `g8js.stamp.noteLabel` | FIX → fixed in 9a408ec20 |
| Note meta place · time (wxml:46) | Header line `date · place` | NATIVE-EQUIVALENT: shown once, at the top |
| Mailbox photo, lifts while armed (wxml:50-57) | `MPAsset.Other.mailbox` with scale 1.035 while armed | SAME |
| Hint 把它拖进信箱，或点下面 / 松手，投进去 (js:71,194) | Same keys | SAME |
| 投进信箱 / 换 TA 那张… (js:70,231) | Same keys | SAME |
| 先拍一张 toast when there is no photo (js:230) | 投进信箱 is disabled until a photo exists | NATIVE-EQUIVALENT: a disabled control instead of an error toast |
| Failures 图没传上去 / 没存上 / 换的时候断了，回去重试一次 (js:284-302) | One line: 换的时候断了，回去重试一次 | FIX-BLOCKED (owner gate): the exchange write is owner-gated (`stampExchange`), and `RoamStampExchangeCoordinator` reports one failed phase, so the three MP reasons cannot be told apart without changing the dormant coordinator |
| Print: printer art with screws and the stub after the tear (wxml:78-83) | Not drawn (`N-r11-4` owner decision); `RoamStampPrinterView` kept | NATIVE-EQUIVALENT (approved owner decision) |
| No exchange: reason or 还没有可以换的票 + 你留的那句已经投进去了，等下一个人来换。 (wxml:86-89) | Same (RoamSubpageParityViews.swift:747-752) | SAME |
| Slip 出发 / place / time, 签号, 留签人 这一站的某个人, 留于, photo, 留给你的一句, scratch layer, barcode (wxml:95-125) | Same fields. The barcode strip was dropped (`N-r11-4`) | SAME (barcode: approved owner decision) |
| Tear ≥ 80 pt, 60 % scratch, hints 按住小票，往下拉 / 刮开 TA 留给你的那句 / 收下就走… (js:314,376,439) | Same, plus Reduce Motion / VoiceOver buttons | SAME |
| 保存到相册 + toasts 已存进相册 / 存进相册失败 / 票图没下下来 / 先把小票撕下来 / 这张没有图可存; permission modal (js:443-470) | `RoamStampSlipSaveRow` (G1) | SAME |
| 收下，出发 locked until revealed; 先刮开 TA 留的那句 (wxml:133, js:478) | Same | SAME |

## 我的队伍 (subpackageRoam/my-teams/index)

App: `NearbyTeamsView` with `tab == 1` (NearbyTeamViews.swift).

| MP | App | verdict |
|---|---|---|
| Nav actions 加入码 / 地图 (wxml:10-13) | Toolbar 加入码 link + 地图 button (NearbyTeamViews.swift:111-125) | SAME |
| Title 我的队伍 (wxml:15) | `.cyPageTitle("nearby.mine")` | SAME |
| team-recovery-panel (wxml:16) | `NearbyTeamCommandRecoveryPanel` | SAME |
| Stats row, hidden when all zero (wxml:18-20) | `mineStats` | SAME |
| Segment 我的 / 附近招募 · N (本场招募 in lobby) (wxml:21-24) | Segmented 我的 / 附近招募 · N; lobby through `OrientLobbyTeamsView` | SAME |
| Guest 登录后查看 + 登录 (wxml:27-29) | `NearbyLoadIssueCard` sign-in | SAME |
| Loading skeleton (wxml:31) | `CYLoadingStateView` | SAME |
| 队伍获取失败 · 轻点重试 (wxml:32) | `CYEmptyState` 队伍获取失败 + 重试 | NATIVE-EQUIVALENT: a separate retry button |
| Groups (带队 / 已通过 / 审核中 / 未通过) with cards: faces, name, sub, badge, members, `N 条入队申请` / 申请数没读到, action (wxml:34-49) | `mineSection` groups + `mineRow` + `leaderPendingLine` | SAME |
| 还没有队伍 + 去地图找队伍 (wxml:52-55) | `CYEmptyState` same copy, primary | SAME |
| 附近招募: 正在找附近的队伍… / error · 轻点重试 / rows with 在地图上看 / 附近暂时没有在招募的队伍 (wxml:74-86) | `NearbyRecruitingSection` same copy | SAME |
| Pull-down refresh (json) | `.refreshable` | SAME |

## 官方线路 (subpackageRoam/official-routes/index)

App: `OfficialRouteListView` (OfficialRouteViews.swift:6), `OfficialRouteCard` (E1OfficialRouteParts.swift:73).

| MP | App | verdict |
|---|---|---|
| Title 官方线路 (wxml:7) | Inline nav title 官方线路 | SAME |
| Skeleton feed-card ×3 (wxml:9) | `CYSkeleton(.feedCard)` | SAME |
| 线路加载失败 + 重试 (wxml:10) | ContentUnavailableView same copy; offline variant adds the system offline body | SAME |
| Empty 还没有上架的官方线路 (wxml:11) | Same, plus a 返回地图 button | NATIVE-EQUIVALENT: an extra way back from a dead end; the system back is also there |
| Card: cover when present, name, metaText (wxml:13-20) | `OfficialRouteCard` same | SAME |
| a11y 查看线路 {name} (wxml:14) | `officialRoute.list.open` | SAME |

## 线路详情 (subpackageRoam/official-route/index)

App: `OfficialRouteDetailView` (OfficialRouteViews.swift:89), `OfficialRouteDetailContent` (E1OfficialRouteParts.swift:109).

| MP | App | verdict |
|---|---|---|
| Title `route.name or 线路详情`, subtitle metaText (wxml:31) | Inline title (name / 线路详情); city line + numbers strip (用时 / 距离 / 站点) | NATIVE-EQUIVALENT: the P47 approved numbers strip carries the same meta values |
| Loading, 线路加载失败 + 重试, 这条线路不存在或已下架 (wxml:33-35) | Same three states | SAME |
| Cover (wxml:37) | `E1CoverArt` cover | SAME |
| 节点（N） (wxml:38) | `officialRoute.detail.nodes` | SAME |
| 这条线路还没有节点 (wxml:39) | Same | SAME |
| Node rows: order, name, address, 参考停留 X, 56 pt thumb; tap opens the location (wxml:40-50) | `nodeRow` same, opens Apple Maps | SAME |
| Share (onShareAppMessage, title 城瘾官方线路 fallback) | Toolbar 分享线路 → `CatalogShareCardView` | NATIVE-EQUIVALENT: system share sheet |

## 月度回顾 (subpackageTools/monthly-recap/index)

App: `RoamMonthlyRecapView` (RoamPassportToolsViews.swift:595), `RoamMonthlyRecapDetailView`.

| MP | App | verdict |
|---|---|---|
| Title 月度回顾; login gate (wxml:2-4) | `appNavigationTitle("roam.tools.recap")`; signed-out issue view | SAME |
| ‹ 上个月 · `YYYY 年 M 月` · 下个月 ›, next disabled in the current month (wxml:6-10) | 44 pt circle buttons + `.year().month(.wide)` | NATIVE-EQUIVALENT: system date format (2026年8月) |
| Error `message or 暂时没读到，请重试` + 重试 (wxml:12) | `RoamExperienceIssue` failureTitle 暂时没读到，请重试 | SAME |
| 正在读取当月记录… (wxml:13) | Metric skeleton with the same label | NATIVE-EQUIVALENT |
| Hero N 次路线完成 + 首次地点 / 城市签, hidden when all zero (wxml:16-23) | `RoamRecapShareCard` / `RoamRecapShareFace`, hidden when all zero | SAME (approved hero art) |
| Kind chips 路线 / 首次地点 / 城市签 (wxml:25-28) | Segmented picker | NATIVE-EQUIVALENT |
| 每周{kind} bar chart, max labelled, tap shows a value, only after the last page (wxml:31-40) | `RoamRecapWeekChart` (G5 S2) | SAME |
| Rows `title` + `M/D · kind` (wxml:42-46) | Same rows | SAME. The app row also opens a detail sheet with 查看当前路线; the MP row is static. This app-only extra is kept for the owner to decide |
| 这一类本月没有记录 (wxml:47) | ContentUnavailableView same copy | SAME |
| 读取下一页 (wxml:48) | Same + a11y 读取下一页记录 | SAME |

## 探索目标 (subpackageTools/exploration-goals/index)

App: `RoamExplorationGoalsView` (RoamPassportPrivateToolsViews.swift:578).

| MP | App | verdict |
|---|---|---|
| Title 探索目标 (wxml:5) | Nav title 探索目标 | SAME |
| Error + 重试; 以原操作重试 (wxml:7-10) | `RoamPrivateIssueView` + 核对原请求 / 以原操作重试 | SAME |
| Detail card `metric · state`, big `progress / target`, bar, `start 至 end（不含）`, 收起 / 取消此目标 (wxml:13-22) | `detailSection` same | SAME |
| Cancel modal 取消这个目标？ / 取消目标 / 保留 (js:109) | confirmationDialog same copy | SAME |
| Form: 不同路线数 / 探索自然日数, − N +, 条不同路线 / 个探索日, 时间段 本周 / 本月 / 30 天, 开始 / 结束（不含）, 创建目标 / 先不定 (wxml:25-48) | Segmented + `Stepper` + segmented periods + `DatePicker`s + buttons | NATIVE-EQUIVALENT: a system Stepper (VoiceOver adjustable, with 减少 / 增加 built in) and DatePicker |
| 我的目标 · N 个 (wxml:51) | Section header same | SAME |
| 正在读取… (wxml:52) | Row skeleton | NATIVE-EQUIVALENT |
| Rows `progress / target unit` + state badge + bar + `start – end · metric` (wxml:53-60) | Same | SAME |
| Empty 还没有探索目标 (wxml:62) | `CYEmptyState` same, plus 定一个新目标 when writes are open | NATIVE-EQUIVALENT: the MP FAB action is offered on the empty state too |
| 读取更多 (wxml:63) | `CYLoadMoreRow` + a11y 读取更多目标 | SAME |
| FAB + 定一个新目标 (wxml:65) | Toolbar + (a11y 定一个新目标) | NATIVE-EQUIVALENT |

## 那年今日 (subpackageTools/anniversary/index)

App: `RoamAnniversaryView` (RoamPassportToolsViews.swift:134).

| MP | App | verdict |
|---|---|---|
| Title 那年今日 (wxml:5) | Nav title | SAME |
| Big `M.DD` + 换一天 date field (wxml:6-11) | `pageTitle` M.DD (spoken as a date) + DatePicker 换一天 | NATIVE-EQUIVALENT |
| Error + 重试 (wxml:12) | Issue view + 重试 | SAME |
| Skeleton feed-card ×2 (wxml:13) | Skeleton | SAME |
| Card: `N 年前`, title, `completedAt 完成`, 查看当前路线 (wxml:14-21) | Same rows (RoamPassportToolsViews.swift:267-285) | SAME |
| 这一天还没有回忆 (wxml:22) | Same | SAME |
| 读取更多 (wxml:23) | Same + a11y | SAME |

## 导出探索记录 (subpackageTools/exploration-export/index)

App: `RoamExplorationExportView` (RoamExplorationExportView.swift).

| MP | App | verdict |
|---|---|---|
| Title 导出探索记录 (wxml:6) | Nav title | SAME |
| Error + 重试 (prepare or readNext) (wxml:7) | `RoamPrivateIssueView` retry routed the same way | SAME |
| Range chips 近 30 天 / 今年 / 近一年, 开始 / 结束（不含）, 准备导出 (wxml:10-21) | Segmented + DatePickers + 准备导出 (+ 请选择不超过 366 天的范围。 only when out of range) | NATIVE-EQUIVALENT |
| Progress `N%` + 已读取 a / b 条 + bar (wxml:25-28) | Same | SAME |
| 这个范围内没有记录 (wxml:30) | `CYEmptyState` same | SAME |
| File card 探索记录 · range, N 条 (wxml:31-34) | `LabeledContent` same + the file name | SAME |
| 分享 / 保存到手机 (wxml:37-38) | Share / save pill buttons via the system sheets | SAME |
| 正在读取下一块… / 读取下一块 / 开始读取 / 重新选择范围 (wxml:40-42) | Same | SAME |
| 来源已变化，已有部分不完整，请重新准备 (js:15) | Same | SAME |

## Summary

| screen | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|
| citynode-code | 7 | 4 | 1 | 0 |
| history | 11 | 4 | 0 | 0 |
| session | 10 | 5 | 4 | 1 |
| poi-detail | 11 | 3 | 11 | 2 |
| nearby | 8 | 6 | 4 | 1 |
| citystamp | 10 | 4 | 1 | 1 |
| my-teams | 11 | 1 | 0 | 0 |
| official-routes | 5 | 1 | 0 | 0 |
| official-route | 5 | 2 | 0 | 0 |
| monthly-recap | 7 | 3 | 0 | 0 |
| exploration-goals | 7 | 4 | 0 | 0 |
| anniversary | 6 | 1 | 0 | 0 |
| exploration-export | 8 | 1 | 0 | 0 |

Checks run here (no Swift toolchain, nothing compiled): the 15 ContractChecks that cite the touched files pass, except `test_category_roam_registration.py` and `test_merchant_station_live_code.py`, which fail the same way on the base. `check_a11y`, `check_a11y_lint`, `check_catalog_coverage`, `check_design_consistency`, `check_design_lint` and `check_typography_lint` pass. `check_l10n` has no findings in these files; its remaining failures are in other lanes' files. `check_en_strings` has the same one blocking item as the base (`g5j.settle.spoiler`). The UI test `RoamSubpageParityFlowTests` now expects the wave2 节点 copy.

PART-STATUS: DONE - all 13 screens compared; 21 FIX rows fixed (9a408ec20, 474e64f6f); 5 FIX-BLOCKED (session share card shared with R, PLAYPOI challenge photo step, node review sheet write, nearby header under non-team filters, citystamp failure reasons behind the owner-gated exchange); not compiled (no Swift toolchain)
