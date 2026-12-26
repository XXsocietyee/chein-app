# QA-1226 I · every page as a guest

Branch `qa/1226-guest-pages` from `ui/batch-1222-b32` (chein-app). Backend and mini-program read from chengyin `master`
(read only). Method: reading code only. No device or simulator run, no server called. Every finding below names the
file and line it rests on; things I could not prove are under *Suspicions*.

## Refresh on batch 34 (2026-12-26, `c2c59fb381`)

- **P2-1 repaired** by `2597439a20` and `fbfe576cb1` (#1444, QA-546): 开始漫游 reads again as soon as the account is there.
  Its line left `ONCE_KNOWN_OPEN`.
- **P2-2 partly repaired** by `b146c9edc3` (#1393): 我的俱乐部 reads again when the login page over it closes
  (`CheinUI/Sources/L08Clubs/ClubRest.swift:638-645`). **Open** for club-members (`ClubRest.swift:145-149`) and
  club-badges (`:978-982`), which read once. No guest tap path to either was found, so what is left is P3. The entry
  for the file stays.
- **S1 settled** by `73383a74cc` (#1505): the template editor leaves its signed-out gate after sign-in.
- `App/CheinDataL09ClubOfficeCheckinLive.swift` left `PROVIDERS_ALLOWED`: with the ticket scan (`ebd1236dc8`, #1507) the
  provider has its own signed-out answer (`:97`, `:104`, `:181`, `:194`).
- **Open**, unchanged: P3-1 (now `L08LiveClubs.swift:261`, `:274`), P3-2 (`L08OpPages.swift:83`, `:1068`,
  `ClubRest.swift:1792`), P3-3 (`App/CheinDataL10TeamsLive.swift:192`), P3-4 (`CheinRoute.swift:162`,
  `App/MPParityDeepLinkEntry.swift:850`), S2.
- No new finding.

## How a guest gets its pages (the routing question)

- In a Release build `AppSessionContainer` always builds an `AppSession` (`App/QuestifyApp.swift:161`), with
  `account == nil` for a guest. `NativeSessionRoot.init` calls `CheinDataLiveRegistry.register(session)`
  (`App/QuestifyApp.swift:355`), which registers **every** lane provider with no account check
  (`App/CheinDataLiveRegistry.swift:11-58`). So `CheinData.liveFlag` is on for a guest.
- So `CheinSessionPage.pathUnlessNative` (`CheinUI/Sources/CheinRoute/CheinRoute.swift:189-192`) gives a guest the
  **same native page** as a member for every id in `nativeWhenLive`. Only four ids of `path(for:)` are not in
  `nativeWhenLive`: `merchant-home`, `my-posts`, `publish-map`, `topic-pricing` (all reach the App host or old screen
  for both).
- Where a guest really gets another page than a member:
  1. `NativeSessionDestination` (`App/QuestifyApp.swift:468-610`): `follow-list` / `follow-list-followers`, `my-posts`,
     `user-profile-self`, `external-game-import` show `NativeLoginHost` (the sign-in page) instead of the page when
     `session.account == nil`. Reached only from callers that ask `path(for:)` directly (e.g. `my-posts`), since the
     native ids skip this host while live.
  2. `L08Clubs.isLiveNative` (`CheinUI/Sources/L08Clubs/L08ClubsData.swift:808`) depends on the provider, not the
     account: same for guest and member. `club-transfer` opens the old `pages/club/workbench/index` for both.
  3. Inside native pages, by each lane's own signed-in flag (`isSignedIn`, `l0xSignedIn`, `access == .signedOut`).
- Two comments say the opposite and are stale: `CheinRoute.swift:161-162` ("guests ... keep the old mapping") and
  `App/MPParityDeepLinkEntry.swift:674` ("L10's live data is registered (a signed-in session)"); `Gates.teams` is true
  for a guest too.

## Backend: what a guest may read

`SecurityConfig` permitAll (`chengyinhub-framework/.../config/SecurityConfig.java:117-189`) plus every `@Anonymous`
handler; everything else answers 401. Guest-open reads that matter for these pages: activity list/info, topic
list/info, template home/list/info, category list, official events, community feeds / posts / comments, creative
square list/info, club list / detail / members / topics / post list / post feed / leaderboard, team info (invite code),
public user / merchant info, preset route list/info, city nodes / places, roam nearby / pois, search unified, growth
leaderboard, agreements, club event invite (token). Member-only: orders, tickets, coupons, wallet, invoices, points,
participation, likes, follows, messages, notifications, passport / roam history, publishing, club management.

No route was found that gives a guest data it should not have (security finding: none).

## Page table (guest, 2-3 levels from each tab, plus shared links)

| page id | tap path | guest sees | reads needing sign-in | result |
|---|---|---|---|---|
| home | 首页 tab | content; passport shows outlines, primary button is 登录, row 先逛逛 → 漫游 (`L01HomeA1.swift:300-330`) | none for the rails (`api/activity/list`, `api/topic/list` permitAll) | OK |
| roam | 漫游 tab | guest passport state (`L01Roam.swift:135-138`) | passport history (member) | OK |
| roam-start | 漫游 › 开始漫游 | sign-in box (`RoamStartView.swift:71-73`) | roam start (member; MP asks too) | **P2-1** after sign-in stays on the box |
| official-routes / official-route | 漫游 › 官方路线, route link | content | none (`api/preset/route/*` permitAll) | OK |
| poi-detail | 漫游 map pin, place link | content; member parts show 登录 row (`POIDetailLiveParts.swift:179`) | favourites, check-in | OK |
| poi-challenge | place › 挑战 | node content; submit needs sign-in (`Poi.swift:127`) | complete | OK |
| clubs | 俱乐部 tab | 推荐 / 附近 content; 我加入的 signed-out | joined list | OK |
| club-detail | 俱乐部 › a club, club link | content; members "加入后可看成员名单", no posts (`L08LiveClubs.swift:248,261`, `ClubDetail.swift:1741`) | none (members / posts are guest-open) | **P3-1** less than MP |
| club-mine | club link with `owner=1` / `tab=manage`, `pages/club/edit/index` (`MPParityDeepLinkEntry.swift:369,627`) | 登录后查看我的俱乐部 (`ClubRest.swift:582-585,645-649`) | club home (member) | **P2-2** after sign-in stays on the box |
| club-enroll | `pages/club/enroll/index` link | "no permission", no sign-in offer (`ClubRest.swift:1774-1776`) | roster (manager) | P3-2 |
| club-roles / club-notify | their links | "no permission", no sign-in offer (`L08OpPages.swift:80-82,1058-1060`) | manager | P3-2 |
| post-feed | 帖文 tab | content; sign-in only if server refuses (`L01PostFeed.swift:137-145`) | none (`community/feeds` anonymous) | OK |
| post-detail | 帖文 › a post, post link | content; ♡ / 评论 / ☆ / 关注 → 登录 (`PostViews.swift:951-1006`), re-reads on sign-in (`PostViews.swift:103`) | like, comment, follow | OK |
| template | 模板 (+) root | content (`api/template/homeData` permitAll) | none | OK |
| template-detail | 模板 › a template, template link | content; 应用 / 继续编辑 → 登录 (`Templates.swift:324-326`) | use / copy | OK |
| publish-topic | 模板 + › 发布主题 | form; submit asks sign-in, form kept (`TopicEditorScreen.swift:417` `cheinResumesAfterSignIn`) | publish | OK |
| template-editor | 我的模板 › 新建 | signed-out gate at once (`TemplateEditorScreen.swift:2676-2678`) | own drafts | see Suspicion S1 |
| me | avatar › 主页 | 登录后查看主页 + 登录, ⚙ settings still there (`L01Me.swift:47-52`) | profile | OK |
| settings | 主页 › ⚙ | rows; first row 登录后查看账号信息 (`SettingsScreen.swift:261-262`); legal / privacy / language open | account rows | OK |
| channel | avatar › 频道 | sign-in offer (`U3ChannelLivePage.swift:613`), follows the account (`U3ChannelLiveData.swift:289-300`) | conversations | OK |
| im-list | 频道 › 消息 | signed-out state, re-reads on appear (`IMListView.swift:86-104`) | conversations | OK |
| search / search-results | 首页 / 俱乐部 / 帖文 › 🔍 | content (`api/search/unified` permitAll) | none | OK |
| activity-detail | 首页 › an event, event link | content; 登录后报名 (`L11LiveDetail.swift:383`), re-reads when sign-in changes (`L11LiveDetail.swift:162`) | sign-up | OK |
| topic-detail | 首页 › a theme, theme link | content; status 未登录 + 登录 (`Topics.swift:1037`) | sign-up, vote | OK |
| member-profile | a post author / member row, profile link | content; 关注 / 发消息 / 举报 / 拉黑 → 登录 (`UserProfileScreen.swift:552-590`) | follow, chat | OK (S2) |
| team-join | team invitation link | sign-in state; the code is kept and looked up after sign-in (`MyTeamsView.swift:207-230`) | lookup sent only signed in (`CheinDataL10TeamsLive.swift:192`) | P3-3 MP shows the team first |
| journey-landing | invitation / gift / seat link | native landing (`NativeSessionLinkIntake.swift:113-120`) | per action | not read in depth |
| ticket-wallet / order-list / coupon-wallet | 首页 / 主页 rows, links | signed-out with 登录 (`L13OrdersData.swift:230-277`) | all member | OK |
| participation-list | 主页 › 参与记录 link | signed-out, re-reads on appear (`ParticipationListScreen.swift:56-60,140`) | member | OK |
| roam-passport / history / tools | 漫游 › 护照 | signed-out state (`PassportPage.swift:25`, `HistoryPage.swift:133`) | member history | OK |
| login | any 登录 | sign-in page; after sign-in pops back to the page that asked (`Session.swift:682-701`); back declines | — | OK |

Launch checks: declining the usage agreement only closes the sheet (`UsageConsentGateView.swift:250-259`), the guest
goes on; location then asks the agreement first, no loop (`UsageConsentGateView.swift:285-299`). Refused location: home
uses the chosen city, 开始漫游 shows 去开启 (`RoamStartView.swift:455-470`). The app has no App Tracking Transparency
prompt at all (no `ATTrackingManager` in App / Core / CheinUI). Nothing found that blocks a guest.

## Findings

### P1

None found by reading. No main tab is blank or stuck for a guest, every member action I followed opens sign-in and
comes back, and no guest-open content is put behind an account on a main page.

### P2

- **P2-1 (games: roam) 开始漫游 stays on 登录 after the guest signs in.** Tap path: 漫游 tab › 开始漫游 › 登录 › sign in.
  `RoamStartView` reads once: `.task { guard isLive, !liveStarted else { return }; liveStarted = true; await loadLive() }`
  (`CheinUI/Sources/L03RoamLive/RoamStartView.swift:61-64`), `loadLive` sets `mode = "signed-out"` for a guest (`:71-73`),
  and `onAppear` re-reads only when `liveChoices != nil` (`:53`), which is nil for a guest. Login pops back
  (`L01Frame/Session.swift:696-699`) onto the same box; the guest must go back and open 开始漫游 again. MP resumes the
  start after login (`pages/roam/index.js:3021-3034`). Smallest repair: reset `liveStarted` (or key the task) on
  sign-in, e.g. `.task(id: L03Wire.data?.isSignedIn)` or `.onChange(of: cheinMe != nil) { liveStarted = false … }`.
- **P2-2 (ui-2: clubs) 我的俱乐部 from a link stays on 登录 after sign-in.** Tap path: open a club link with `owner=1` or
  `tab=manage`, or `pages/club/edit/index` (`App/MPParityDeepLinkEntry.swift:369,627`) › 登录 › sign in. `ClubMinePage`
  reads once (`CheinUI/Sources/L08Clubs/ClubRest.swift:634-637`), shows 登录后查看我的俱乐部 (`:582-585,645-649`) and
  nothing re-reads on sign-in. Way round: back and open again. Same pattern in `ClubMembersPage`
  (`ClubRest.swift:66-69,145-148`), which a guest does not reach from the club page (members are locked). Smallest
  repair: as P2-1 (re-run `loadLive` when the account appears).

### P3

- **P3-1 (ui-2) club page shows a guest less than the backend and MP allow.** Members only load when joined
  (`L08LiveClubs.swift:248`), posts only when signed in (`:261`); the page says 加入后可看成员名单
  (`ClubDetail.swift:1741-1743`). The backend opens `api/club/members` and `api/club/post/list` to guests with guest
  projections (owner 2026-11-05, `ApiClubController`), and MP shows both (`pages/club/detail/index.js:2111,2587`). Not
  stuck; product decision whether the app should follow.
- **P3-2 (ui-2) manager links opened as a guest say "no permission" instead of offering sign-in.** `club-enroll`
  (`ClubRest.swift:1774-1776`), `club-roles` (`L08OpPages.swift:80-82`), `club-notify` (`L08OpPages.swift:1058-1060`).
  Repair: `phase = "signed-out"` with 登录 when `!data.isSignedIn`.
- **P3-3 (ui-2: teams) team invitation: a guest sees the sign-in state, not the team.** `lookUpInvite` returns
  `.signedOut` before reading (`App/CheinDataL10TeamsLive.swift:192`) although `api/team/info` is `@Anonymous` and MP
  shows the team to a guest (`pages/team/join/index.js:129`). The code is kept and resumed after sign-in, so nobody is
  stuck.
- **P3-4 (ui-1 kit) stale comments** about guests and the old mapping: `CheinRoute.swift:161-162`,
  `MPParityDeepLinkEntry.swift:674`.

## Suspicions (not proven)

- **S1 (ui-2: publishing)** `template-editor` turns a guest into its signed-out gate on first appear (`liveGate`,
  `TemplateEditorScreen.swift:2676-2678`) and nothing sets it back after sign-in (no reaction to the account). I did not
  find a guest tap path into a *new* template editor that is not gated earlier (publish-template, my templates), so no
  severity.
- **S2 (ui-1: profiles)** `member-profile` reads with `.task(id: reloadTick)` (`UserProfileScreen.swift:126`), not keyed
  on the account: after signing in from 关注, the follow state shown may be the guest's (not followed) until a pull.
- **S3** After sign-in from a deep page, pages that re-read on appear (`.task` without a once-flag) are fine; pages that
  decide on a `@State` once are not. The new check covers the once-flag form only; a page that decides in `init` /
  `State(initialValue:)` is not covered.

## Not covered

- No run on a device or simulator (Linux container), so nothing here was seen on screen.
- Games (L19 / L20 beyond the place challenge), dice story, Monopoly, Mist, Orienteering, merchant pages: skipped.
- Not every one of the ~400 lane pages was read; the table covers the tabs, their first two levels and the six shared
  link kinds. journey-landing / journey-seats / journey-settle were not read in depth.
- Badges and unread counts shown to a guest were not traced.

## The check

`Tests/ContractChecks/test_qa1226_guest_pages.py` (rules in its docstring):

1. Every live provider `App/CheinData*Live*.swift` (registered for guests too) carries a signed-out signal, else it is
   in `PROVIDERS_ALLOWED` with the reason a guest never reaches its read (6 entries: the L03 camera engine, the L08
   director entry, four L09 office providers whose screens guard `l09SignedIn`). `PROVIDERS_KNOWN_OPEN` is empty.
2. Narrower page rule: a page that sets `"signed-out"` from a sign-in guard inside a once-only `.task` and never reacts
   to the sign-in fails, unless listed. `ONCE_KNOWN_OPEN`: `RoamStartView.swift` (P2-1), `ClubRest.swift` (P2-2).
   `ONCE_ALLOWED` is empty. Both lists must shrink: a fixed entry fails until removed.

Results on this branch (Linux, python3):

- `python3 -B -m unittest Tests/ContractChecks/test_qa1226_guest_pages.py`: 4 tests, OK. A copy with the roam-start
  entry removed fails on it (checked once, copy deleted).
- Neighbours (`test_age_range_session_only`, `test_cn_session_restoration`, `test_composed_session_invalidation`,
  `test_qa196_session_environment`, `test_topic_session_selection`, `test_wp11_session_location`,
  `test_release_sample_pages`): all OK.
- Full ratchet `python3 tools/ci/contract_ratchet.py 303`: before this check ran 7425, failures 241, errors 62,
  skipped 55, failing 303 vs ratchet 303; with it ran 7429, failures 241, errors 62, skipped 55, failing 303 vs ratchet
  303, exit 0. The failing lists before and after are identical (all pre-existing; e.g. a signing preflight that wants
  `CODE_SIGNING_ALLOWED`).
