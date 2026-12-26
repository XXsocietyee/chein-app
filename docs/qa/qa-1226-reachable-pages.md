# QA-1226 G: which pages the shipped app really shows

Branch `qa/1226-dead-triggers-2`, cut from `origin/qa/1226-dead-triggers` at `ff760347e`. I found everything here by
reading the code. I did not run the app (no simulator on this runner).

Short answer: **every page id of the CheinUI catalogues opens its native page**, for guests too. The old screens in
`App/` are still reached in four ways, and none of them is a tab or a menu row:

1. **A code or link that has no native page.** 首页 › 扫一扫 (or the system camera) on a venue door code, a badge code, a
   public-merchant code or a team code as a guest opens the entry sheet `NativeEntryLandingView`. A door code then opens
   the **old topic page** (`SessionTopicDetailView` → `TopicDetailView`) or the **old play page**
   (`SessionPlayRuntimeView` → `PlayExperienceView`). Everything below those two old pages is reachable by taps.
2. **Old flows that native pages embed.** Native pages ask the app for a view in five places (table below). The biggest
   are the sign-up sheet (`SessionRegistrationSheet`) and the station page of a live play (`PlayLiveStationPage`).
3. **Session paths of CheinUI.** `member-profile/<id>` (a merchant member opens the old public merchant page),
   `roam-official-event` (passport 官方活动 tile) and, in TestFlight only, `external-game-import`.
4. **A hand-made `chein://mp/<page>` link or code** for a mini-program page with no row in the link table. The app
   accepts it, but nothing in the app or its widgets makes such a link. I count these as "not really reachable".

## 1. How the shipped app picks a page

- `App/QuestifyApp.swift:344` `NativeSessionRoot` draws `CheinAppRoot` and hands it one `destination` closure,
  `NativeSessionDestination` (`QuestifyApp.swift:468`). A CheinUI page reaches an old screen only by calling
  `cheinSessionPage(path)`.
- `NativeSessionRoot.init` calls `CheinDataLiveRegistry.register(session)` for every session, signed in or not
  (`App/CheinDataLiveRegistry.swift:11`). `CheinData.register` sets `CheinData.liveFlag = true`
  (`CheinUI/Sources/CheinRoute/CheinData.swift:40`). So in the shipped app `liveFlag` is always true, and guests get the
  native pages as well. Only previews, CheinHost and unit tests keep the old mapping.
- `CheinUI/Sources/CheinRoute/CheinRoute.swift:163` `nativeWhenLive` + `pathUnlessNative` (`:189`):
  - a page id in `nativeWhenLive` never opens an old screen;
  - an id that is not there but has a `path(for:)` entry opens the old screen;
  - an id with no `path(for:)` entry is always native.
- Lane rules on top of that (each was read):

| Lane | Rule | Old screen while live |
|---|---|---|
| L01 Frame | `Catalog.swift:202` `pathUnlessNative`; `Session.swift:1619` `L01HostedPage` | `club-chat` with a server id → `club-chat/<id>`; `official-detail` without id → `roam-official-event` |
| L02 Discover | `Catalog.swift:125` `pathUnlessNative` | none (all ids native) |
| L03 Roam | `L03Chrome.swift:407` `L03Entry.resolve` (live, walk, poi providers) | none (`roam-session` only with the rollback switch `L03WalkSwitch.useAppRecorder`, false) |
| L04 Passport | `L04Chrome.swift:418` | `official-detail` → `roam-official-event`; `roam-record` only without `L04RecordData` (registered) |
| L05 Journey | `Flow.swift:31` | none (`.missing` pages show their own 链接已失效) |
| L08 Clubs | `L08ClubsData.swift:808` `isLiveNative`, `L08AdminBData.swift:233` | `club-transfer` → `pages/club/workbench/index`, but its only opener (`ClubDetail.swift:917`) uses it without live data; live opens `club-governance` |
| L09 Club office | `Catalog.swift:180` `livePageIDs` | `invite-log` shows the lane's own unavailable page (no old screen) |
| L15 Account | `Catalog.swift:82` only when `L15ALive.data == nil` | none |
| L16 Growth | `L16Chrome.swift:1436` | none (every `growthSessionID` page has a `liveTargetID`) |
| L17 Topics | `Catalog.swift:92` only when `!L17Live.isLive` | none |
| L18 Publish | `Catalog.swift:205`, `:248` | an imported game's 发布为模板 → `pages/publish/template-intro/index`; 导入游戏 → `external-game-import` (TestFlight only, `gameImportLive`) |
| L19 Games / L20 Play | `pathUnlessNative(entry)`; every entry id is in `nativeWhenLive` | none |
| others (L06, L07, L10–L14, L21) | no `cheinSessionPage` call | none |

- `merchant-home` is the only other id with an old screen. It needs `PlayerLaunch.merchantCenterEnabled`, which is
  false in Release (`Core/PlayerLaunch.swift:13`), so it draws `RouteUnavailableState`. `topic-pricing` and
  `publish-map` keep a `path(for:)` entry, but their only CheinRoutedPage openers run on samples
  (`L17Topics/Projects.swift:1641` / `:2034` / `:2053` and `L08Clubs/ClubDetail.swift:2448`, which is guarded by
  `live == nil`). L18 itself draws both pages natively.

## 2. Page ids (CheinUI catalogues), all native in the shipped app

| Lane | Page ids |
|---|---|
| L01 | channel clubs home impact-memory impact-month invite-resume login me onb-account onb-hero onb-location onb-stamp post-feed privacy-nearby roam safety-share template widgets-gallery |
| L02 | activity-list city-picker home-feed merchant-intro my-likes notifications notify-settings scan-entry search search-map search-results square topic-list |
| L03 | official-route official-routes place-card poi-detail roam-map roam-nearby roam-session roam-start |
| L04 | city-stamp citynode-code passport-sets roam-history roam-passport roam-record set-reward stamp-earn stamp-set tools-anniversary tools-export tools-goals tools-monthly-recap |
| L05 | crew-diary game-recap journey-landing journey-promo journey-report journey-seats journey-settle journey-xmas journey-xmas-city p3-badge-3d p3-badge-wall p3-object-cards p3-stamp-album p3-stamp-camera quest-cert |
| L06 | blocked-users channel-chat channel-create channel-info chat-photos friend-profile im-chat im-list im-new im-requests post-compose post-detail social-privacy |
| L07 | dc-calendar dc-category-create dc-channel-create dc-channel-settings dc-event dc-event-create dc-events dc-join dc-notify dc-role-edit dc-roles dc-search dc-server-create dc-server-profile |
| L08 | club-ai-plan club-apply club-badges club-calendar club-create club-detail club-edit club-enroll club-event club-group-code club-join-requests club-members club-mine club-notify club-roles club-transfer meetup-album meetup-checkin |
| L09 | club-checkin club-customer-detail club-customers club-director club-event-ops club-governance club-live-board club-payout club-settlement club-workbench invite-log lead-group station-codes |
| L10 | club-topic-detail club-topic-story my-teams pickup-teams team-create team-detail team-join |
| L11 | activity-detail checkout checkout-success official-detail official-inbox official-mine official-organizer participant-pick |
| L12 | market market-gift market-library market-membership market-pass market-pass-order participation-detail participation-list pass-reveal |
| L13 | coupon-detail coupon-wallet order-detail order-list published-coupons refund ticket-detail ticket-wallet |
| L14 | invoice-apply invoice-detail invoice-list invoice-title-edit invoice-titles points-history withdraw-apply withdraw-history |
| L15 | about address-edit address-list age-gate app-update consent-record crop deregister follow-list guardian-auth legal login-password marketing minor-mode my-data-copy privacy profile-edit settings signed-in-devices support-requests user-profile |
| L16 | appeal badge-3d badges character collection-book complaint growth invite leaderboard orient-score report report-detail report-list video-bounty |
| L17 | earnings earnings-analysis income-detail info-detail info-guide my-projects my-templates project-detail template-detail template-shelf topic-detail topic-preview topic-template-detail topic-tickets |
| L18 | ar-import game-import project-edit publish-activity publish-map publish-template publish-topic studio2-editor studio2-invite studio2-invite-join studio2-place studio2-public studio2-results studio2-site studio2-versions template-editor topic-merchant-apply topic-merchant-info topic-pricing topic-pricing-partner |
| L19 | city-fog monopoly orient-world orienteering play-chapter play-nav play-session play-story theme-editor theme-picker xmas-hunt xmas-intro |
| L20 | ar-reveal fe-play free-explore play-arrive play-circle play-hub play-kit play-lead play-merchant play-proof play-recap play-scan play-sensor playkit-holder poi-challenge station-reveal studio2-test |
| L21 | sc-collection sc-find sc-item sc-make sc-merchant-home |

Some of these show their own "not open" or sample-only state in Release (for example `guardian-auth`, because no app
provider adopts `L15MinorData`; and the preview-only L20 kits in `L20Play.previewOnly`). That is still the native
page, not an old screen.

## 3. Link paths (`CheinSessionPage.path(for:)` and session paths)

All 110 `path(for:)` ids except four are in `nativeWhenLive`, so their old path is never used while live. The four:

| Id | Old path | Opens it while live |
|---|---|---|
| `my-posts` | `my-posts` → `SquareMineListView` | none found (no CheinUI page opens `my-posts`) |
| `merchant-home` | `merchant-home` | merchant center off → `RouteUnavailableState` |
| `topic-pricing` | `subpackageA/pages/myproject/index` | none found (openers are sample-only, see §1) |
| `publish-map` | `subpackageA/pages/myproject/index` | none found (L18 draws it natively) |

Session paths that CheinUI does send:

| Path | App screen | Tap path |
|---|---|---|
| `member-profile/<id>` | `R9MerchantAwareProfileHost` → native `L15AccountScreen`, or old `PublicMerchantHomeView` for a merchant | any member row (club members, channel, post author) › 主页 of a merchant member |
| `roam-official-event` | `RoamPassportOfficialEventEntry` | 漫游 › 护照 › 官方活动 tile (L04 `official-detail`) |
| `external-game-import` | `PlayerGameImport` | TestFlight only: 发布 › 导入游戏. App Store: `CheinUnavailable` |
| `club-chat/<id>` | `SessionClubChatView` | none found: no CheinUI page opens id `club-chat` (L08 进入频道 pushes native `channel-chat`) |
| `roam-record/<id>` | `RoamPassportRecordView` / `RoamHistoryDetailView` | none found (L04 `roam-record` is native while `L04RecordData` is registered) |
| `pages/publish/template-intro/index` | old template intro | TestFlight only: an imported game › 发布为模板 (L18 `Catalog.swift:205`) |

Links from outside (`App/NativeSessionLinkIntake.swift`):
- Pushes and island taps go through `NotificationTapPage.request(pagePath:)`. It opens a native page or 首页, never an
  old screen.
- `chein://` and universal links: a content link (topic, activity, club, post, template, place) opens its native page.
  A mini-program page link opens its native page when `NotificationTapPage.rows` (`App/MPParityDeepLinkEntry.swift:333`)
  or the special rules know the page. Tab roots, play and circle links, club links without reviewed-only keys, guides
  and reports are covered that way.
- Any other link lands in the entry sheet:
  - merchant and coop pages are rewritten to 首页 (`PlayerLaunch.gate`);
  - every other mini-program page opens its old screen there (`MPParityPageEntry` → `MPParityDestination`).

## 4. Old screens that are still reached

I built a reference graph of the 4892 App view types. Each edge is a type a view names, a page literal it opens
through `MPReviewedPageScreen`, or an `AppSession` method it calls. I walked it from the live roots below. The graph
over-counts, because a reference is not always a tap. So "reachable" means that a static chain exists from a live
root, and "none found" means that no chain exists. The scripts are not committed; the method is described here so it
can be redone.

| Tier | Root | Old views under it |
|---|---|---|
| 1 | 首页 › 扫一扫 (`CheinDataL02DiscoverSocialLive.swift:420`) → entry sheet. Door code → old topic page | 1411 |
| 1 | same, door code that starts a play → old play page | 559 |
| 1 | same, team code as a guest / 我的队伍 invitation → `SessionTeamDetailView` | 152 |
| 1 | native play-session › a station → `PlayLiveStationPage` (`CheinDataL19GamesLive.swift:127`) | 228 |
| 1 | native 活动详情 › 报名 → `SessionRegistrationSheet` (`CheinDataL11CheckoutLive.swift:108`) | 147 |
| 1 | member row › 主页 of a merchant → `PublicMerchantHomeView` | 143 |
| 1 | native 主题详情 › 自己玩 → `SessionTopicSelfPlayView` (`CheinDataL17TopicsLive.swift:332`) | 67 |
| 1 | sign-in sheet, phone link, complaint form, pass redeem, record picture and other small embeds | ~40 |
| 2 | Live Activity / widget link `chein://mp/pages/team/detail/index` → `SessionTeamHomeView` | 3 |
| 3 | hand-made `chein://mp/<page>` for 16 pages with no native row, for example `pages/search2/result/index`, `pages/templatedetail2/templatedetail2`, `pages/activity/official-mine/index`, `pages/activity/official-organizer/index`, `subpackageMember/coupon/coupon`, `subpackageRoam/session/index` | 229 |
| — | none found | about 1850 |

Notes:
- **None found includes:**
  - the old tab roots `ClubHomeView`, the old 我的 tab, `SettingsView`, the old passport `RoamExperienceHubView` and
    `RoamLiveSessionView`;
  - the old home `SessionHomeFeedView` and the old publish tab `PublishTabRootView`, which only a hand-made link reaches
    (tier 3);
  - `SquareMineListView` (`my-posts`), `ClubOperationsView` (the club creation wizard of the old 俱乐部 tab) and every
    merchant workbench screen.
- **The old club page `ClubDetailView` is reachable only deep:** door code › old topic page › an activity › its organiser
  club (`App/ActivityDetailView.swift:88`). A player who opens a club normally gets the native `club-detail`.
- **I left out:** chains through `SessionClubAIDesignView` (AI is off in 1.0, `PlayerLaunch.aiFeaturesEnabled`) and
  through the skipped games (Monopoly, Mist, Orienteering, city orientation, dice story play).
- **Not followed:** App views handed over through `NativeSessionServices` environment closures (mostly merchant
  destinations). A screen reached only that way may be missing from the table.
