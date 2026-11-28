# K50-P01 page check

Compared the six sanitized specs with the iOS screens. Behavior and wiring only. Layout, color, and type were left as they are.

Branch `cursor/1128-k50-p01` starts at `cursor/1128-mp-page-specs` @ `1099449052d5914b5f1895d64564cdfb49665f03` (includes `ui/combined-r7` `620ee83b0`). The pull request is based on `ui/combined-r7`, which had moved to `b7285f6594af206413889b2cfc5bdfacd57e5cab`, so that tip is merged in and the two new strings are kept beside the keys that tip added. `PlayerLaunch.merchantCenterEnabled` stays false in Release. Money switches were not edited. No `String(localized:)`. `App/AppSession.swift` stays 7976 lines (ceiling 7977). `RuntimeDependencyConfiguration.init` order stays devices, sensors, artworkHosts.

## Fixed

| Page | Spec | Was | Now |
|---|---|---|---|
| `pages/talent/list/index` | `feedState === 'refreshing'` shows 正在更新帖文 and keeps the posts. A failed reload is not an empty first load. | `ClubCommunityViewModel.load` cleared the discover feed before the request, so a pull-to-refresh became 正在加载帖文 with no rows. A failed reload left the error state and nothing else. | A first-page reload of a feed that is already on screen keeps the rows, sets `refreshing`, and the row reads 正在更新帖文 (`club.community.updating`). A failed reload keeps those rows and the existing 加载失败，请刷新 line. A first load that fails is still empty and says 动态加载失败. A later successful reload replaces the page. Club-detail post reloads still clear, because that page is not this feed. |
| `pages/talent/list/index` | `clubsState === 'refreshing'` shows 正在更新俱乐部 while the list stays. | The club tab kept the rows during reload and drew a spinner with no words. | On the club tab only (`usesClubTabStates`), that capsule reads 正在更新俱乐部 (`club.tab.updating`). Other club reads keep the spinner. |

## Already matching

Actions, state branches, navigation targets, and API paths below are already wired. API paths with `{id}` in the spec are built in Swift as `\(id)` or the `{ }` route key.

### `pages/index/index` → `HomeFeedView` + `HomeHeroHeaderSectionView`

- Pull to refresh, reach-bottom paging, banner paging and tap, avatar → 我的 tab (`rootTabSwitch(.mine)`), city menu including a guest with no nickname, locate, non-blocking location card (`HomeCityLocationConsentCard`), 编辑精选 / 附近活动 / 即将上线 each with its own failure and 正在更新… line, Beta 试玩 without a category, feed error distinct from 暂时没有主题 / 暂时没有活动, 地点 opens Maps.
- Launch privacy gate is `UsageConsentGateView` on the app root. It does not push a page.
- APIs present: `api/play/scan-entry`, `api/user/setInviter`, `api/merchant/access/me`, `api/topic/list`, `api/activity/list`, `api/user/info`, `api/compliance/consents/latest`, `api/map/reverse-geocode`.
- Navigation: 我的 tab, topic detail.

### `pages/template/index` → `DiscoveryTemplateBrowserView`

- Bell opens the inbox when the host supplies it. Merchant-access failure has retry. The 发布 control shows only when the viewer is a merchant who can manage projects. Search opens the one search page (`pages/search2`).
- APIs present: `api/merchant/access/me`, `api/publish/home`.

### `pages/talent/list/index` → `ClubHomeView`

- 帖文 / 俱乐部, guest 登录后查看帖文, 动态加载失败, 还没有帖文, create-club hidden for a merchant viewer, 正在确认同城范围 / 同城范围暂未确认, 还没有俱乐部 / 本城还没有俱乐部, pass card only when the server has a pass (`MPPassExploreCard`), bell opens the inbox with the unread badge.
- Navigation present: passes, square detail, club detail, topic, play, user profile, inbox.
- APIs present: `api/marketing/product/list`, `api/club/post/feed`, `api/creativesquare/list`, `api/merchant/info`, `api/club/home`, `api/club/list`, `api/im/unread-total`.

### `pages/member/index/index` → signed-out `WelcomeView.signedOutMine`

- No profile: 登录后查看我的主页 and 登录. The spec lists no other actions, navigation, or APIs.

### `pages/roam/index` → `RoamBrowserView` / `RoamMapHomeSheet` / `RoamLiveSessionView`

- Start asks for the location consent (`api/compliance/consents/latest`) and explains the live location use. Denied location offers Settings. Recovery card for an unfinished roam (`api/roam/session`). Nearby map, my teams, passport tiles, topic cards, city stamp, POI challenge, check-in stays disabled with the remaining distance, map retry, finish calls `api/roam/finish`. A finish that cannot settle stays in recovery instead of ending the page.
- The spec's `{id}` event routes are `api/official/events/\(id)/arrivals` and `.../complete`.
- `goProfile` switches to 我的. Entry cards, official detail, official routes, nearby, teams, chat, profile, POI challenge, search map, history, badge wall, and the activity list are existing destinations.

### `pages/play/index` → `PlayExperienceView` and the play sheets

- Lead arrive / start / release-station, preference confirm / correct / revoke, hint, reveal, answer, leaderboard, coupon wallet, report, and settle are on the existing play paths.
- `{id}` routes are built in Swift: `api/play/preference/\(id)/submit`, `api/play/orient/session/task/\(id)/result`, `api/play/tag/\(id)/correct`, `api/play/tag/\(id)/revoke`.
- 分享 on the finish summary is the system share sheet for the topic link. It is the share action, not a forced jump to the 发现 tab.
- Preview back, topic, template tab, talent tab, badge wall, stamp camera, and city stamp are existing destinations.

## Lane-layout

Left on screen. Another lane can restyle these. This pass did not.

| Page | Spec | iOS | Note |
|---|---|---|---|
| `pages/index/index` | Banner flush to the top, avatar over the image, dots on the image | Large 首页 title, inset banner cards, dots under the cards | Owner rule: the tab root keeps the large title. |
| `pages/index/index` | 附近活动 as two-column vertical cards | Horizontal shelf | Card chrome only. Tap still opens the activity. |
| `pages/index/index` | Theme card is the cover, name on a bottom gradient | Cover, then the title under it | `HomeFeedShelfLockup` |
| `pages/talent/list/index` | Bell at the top left of a custom bar, badge on the bell's top left | Trailing bell on the system bar, same place on every tab | The inbox action and unread badge are wired. Position only. |
| `pages/template/index` | The page fades while publish is open and floats back on close | System push, no fade | The 发布 control's visibility already matches the merchant state. |
| `pages/roam/index` | Fog lag, ticket-stub header spacing, stat-row placeholder geometry, thin cloud | Existing map, sheets, and stat tiles | Motion and spacing. Start, recovery, and check-in behavior are in Already matching. |
| `pages/play/index` | HUD slot positions, guess title on the capsule row, chapter footer in the flow, chat-bubble alignment | Existing play HUD and story flow | Placement only. The tools, lead actions, and answer paths are in Already matching. |

## Owner-only

| Item | Why it stays |
|---|---|
| `openWeRunSettings` / 开启微信运动 | WeChat motion. `PlayThemeBackpackView` keeps the policy text and does not treat phone steps as that proof. |
| `heroEnter` / `openMerchantFromSheet` → `pages/play/merchant/index`, and the template tab's merchant publish tools | `PlayerLaunch.merchantCenterEnabled` is false in Release. Those entries stay hidden. |
| 演示点 · 仅浏览 | `RoamPlace` has no demo flag. History drops demo points from the real footprint list. No client field to hang the browse-only card on. |
| Finish lines 探索记录尚未确认，暂未结束 / 漫游结果需要确认 / 活动进度还没确认 / 这次没能计入活动进度 | `RoamSessionFact` does not decode `settleErr` or `eventErr`. A finish that cannot settle already stays in recovery. Splitting those four sentences needs that server field. |
| Money switches | Not edited. |

## Gates

No new Swift files, so `generate_project.py` was not run.

| Check | Result |
|---|---|
| `python3 tools/check_scaffold.py` | PASS after the `ui/combined-r7` merge. `App/AppSession.swift` 7976, ceiling 7977. 21852 bilingual keys. |
| `python3 -B tools/check_a11y_lint.py` | PASS, 0 new |
| `python3 -B tools/contract_ratchet.py --check` | 46 failing, baseline 46, new 0, fixed 0 |

Swift tests were not run. This VM has no Xcode. `ClubCommunityLifecycleTests.testDiscoverFeedRefreshKeepsPostsWhenTheReloadFails` covers the feed reload.
