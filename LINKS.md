# Links, QR codes and notifications open the native pages: brief for one agent (ui-1, 12-24)

## The fault
A link from outside (`chein://`, universal link, share link, QR code) to a mini-program page mostly opens `NativeEntryLandingView`: a sheet with the OLD screen. `NativeSessionLinkPage.request` (`App/NativeSessionLinkIntake.swift`) knows only a few pages. 65 accepted paths have a live native page and still show the old one, and so has `pages/play/index` (shared play links and QR codes), which opens the whole old play page. Some of those old screens no longer work at all (loaders that never start).
Notification taps are better: `NotificationTapPage` in `App/MPParityDeepLinkEntry.swift` has ONE table (`rows`: mini-program path -> page id, params with the query key they come from, digits only, a fallback page).

## The goal
One table for every way in: links, share links, QR codes (scan page), notification rows and taps, island and widget links. A path with a live native page opens that page, with the ids it needs. No player sees an old screen through a link.

## How
1. **Extend `NotificationTapPage.rows`; do not write a second table.** Rename it if a better name helps (for example `MiniProgramPageTable`), keep the old call sites working. `NativeSessionLinkPage.request(_ link: MiniProgramPageLink)` asks this table for every page it has no special rule for; its special rules (place, challenge, code, club keys, guide, reports) stay.
2. **The 65 paths:** the list is at the end. Where a path names several page ids, the first is the list or home page of that path and the others need an id: look at the mini-program's query keys in `Core/MiniProgramPageLink.swift` (`Rule(allowed:, required:, ids:)`) and take the detail page when the id is there, else the list. `CheinRoute.path(for:)` is the same map in the other direction: a test compares both.
3. **An id arrives only if the root router lets it through:** `CheinLane.screen` and the `L..RootParams` filters in `CheinUI/Sources/CheinApp/CheinAppRoot.swift`, and the page must read it live. Check each row to the end: link -> table -> filter -> the live page's reader. If a page does not read the id, open the list page and write it into the open list; never open a detail page that then says 找不到.
4. **`pages/play/index`** (keys `topicId`, `activityId`, `registrationId`, `regId`, `topicName`, `inviteCode`): `activityId` or `topicId` -> `play-session` with that id, as the notification table does. Only `registrationId` / `regId`: look which live page can open a registration (participation-detail, ticket-detail) and use it; if none can, `participation-list`. `inviteCode` (a friend invites into the team): the native page that takes an invitation is `team-join`; read which key and which code it takes and whether it is the same code. If it is not, say so in the open list and open the play page by its id; the code must not be lost silently.
5. **Tab pages** (`HomeLanding.tabRoots`) switch the tab, as today.
6. **Pages closed in 1.0** (a page id whose live page is hidden or shows 暂未开放, for example the pass shop on iOS, video bounty, studio pages): open 首页, as the mini-program does for a page it does not know. Never the old sheet, never a dead end.
7. **The old sheet stays only** for what has no native page: sign-in doors, referral, gift and seat links, badge and merchant QR codes, merchant and cooperation pages. List them with the reason.
8. **The other callers of the sheet:** the scan page (`App/QuestifyApp.swift` ~690 `openScannedPage`, and `App/CheinDataL02DiscoverSocialLive.swift` ~398) must ask the same table first.

## Safety (keep every one of these)
- A link only opens a page. It never signs in, joins, pays, claims, sends or starts anything by itself; each page keeps its own sign-in state and its own confirmation.
- The review in `Core` (`MiniProgramPageLink`, `NativeEntryLinkPolicy`, `InboundLinkCatalog`, verified origins) is untouched: nothing new gets accepted. Only what is already accepted finds its native page.
- Values from a link are ids as canonical digits, or a code only where the native page checks that code itself. No free text, no URL and no token goes into a page's params. A token never goes into a log.
- The inviter of a referral link is still recorded, as today, before the page opens.
- The same page opened twice by the same link does not stack two copies, and an open sheet or cover closes first, as the present branches do (`dismissNativeEntry`, `landing = nil`).

## Tests
- Swift tests next to `MPParityDeepLinkRouteTests` and `GuestLinkGateTests`: every row with a good id, a missing id and a bad id (`07`, `7.0`, `abc`, very long); play links with each key; a closed page opens 首页.
- A contract test in `Tests/ContractChecks`, readable without a compiler: for every path in `reviewedPages` that `CheinRoute.path(for:)` gives to a live native page, the table has a row or the path stands in a short list of exceptions with its reason. So a new page cannot fall back to the old sheet unnoticed. Another one: every page id in the table exists in a lane's `Catalog.swift`, and every param name is let through by that lane's root filter.
- Tests that pin the old sheet for one of these paths change to the native page; explain each in the PR. Do not loosen any other test (`test_mp_nav_entry_landing_states.py`, `test_mp_nav_door_scan_entry.py`, `test_mp_nav_team_join_back_to_detail.py`, `test_city_game_links.py`, `test_player_release_gate.py` are near).

## Who else works here
`ui/std-poi-detail-1223` (#1026: place, challenge, code links; your base), `ui/std-member-profile-1223` (#1033: member profile link), `ui/games-frame-truth-1223` (#1029) and `ui/studio-int-1224` touch one of these files each. Take over their rows as they are and check with `git merge-tree --write-tree`. L19 pages belong to the games lead, L18 / L08 / L09 / L10 / L21 to ui-2, L02 / L06 / L07 / L11 to L14 to ui-3: you may add keys to a root filter in `CheinAppRoot.swift`, but not change their pages. What a page would have to read goes into the PR text, sorted by lead.

## Work rules
All rules of `PAGE-STANDARD.md` on this branch hold (sections "Rules" and "Save your work as you go"): push after every group of rows; `[skip ci]` in every commit title; no workflow, no macOS run; no Swift compiler, so read every change twice; no `project.pbxproj`; no server address and no real token in a test, a commit or the PR.
Pull request text: one table (path, keys, native page, params, before, now, reason when left), the open list by lead, 12 links for QA to try by hand (made-up ids), checks with numbers, what was not checked, `## Shared entries` with one json block. Finish with a short report.

## The 65 paths (review's list)
- pages/activity/list/index -> activity-list
- pages/address/address -> address-list,address-edit
- pages/agreement/index -> legal
- pages/club/apply/index -> club-apply
- pages/club/create/index -> club-create
- pages/club/enroll/index -> club-enroll
- pages/deregister/index -> deregister
- pages/gerenziliao/gerenziliao -> profile-edit,crop
- pages/index/index -> home-feed,topic-list
- pages/mylike/mylike -> my-likes
- pages/play/circle/index -> play-circle
- pages/play/poi-challenge/index -> poi-challenge
- pages/privacy/index -> privacy
- pages/publish/activity/index -> publish-activity
- pages/publish/template-intro/index -> publish-template
- pages/publish/topicadd/topicadd -> publish-topic
- pages/roam/index -> roam,roam-map
- pages/search2/index -> search,search-results
- pages/searchmap/index -> search-map
- pages/shezhi/about/index -> about
- pages/shezhi/marketing/index -> marketing
- pages/shezhi/shezhi -> settings
- pages/square/list/index -> square,post-detail,post-feed
- pages/talent/list/index -> clubs
- pages/team/join/index -> team-join
- pages/template/index -> template,template-shelf
- subpackageA/pages/assetcenter/analysis/index -> earnings-analysis
- subpackageA/pages/assetcenter/earnings/index -> earnings
- subpackageA/pages/assetcenter/income-detail/income-detail -> income-detail
- subpackageA/pages/myproject/index -> my-projects,topic-pricing-partner,topic-merchant-info,topic-merchant-apply
- subpackageA/pages/video-bounty/index -> video-bounty
- subpackageB/pages/im/list/index -> im-list
- subpackageJourney/pages/promo/index -> journey-promo
- subpackageMember/appeal-mine/index -> appeal
- subpackageMember/complaint/index -> complaint
- subpackageMember/coupon-wallet/index -> coupon-wallet,coupon-detail
- subpackageMember/invoice-titles/index -> invoice-titles,invoice-title-edit
- subpackageMember/invoice/index -> invoice-list,invoice-detail,invoice-apply
- subpackageMember/market/gift/index -> market-gift
- subpackageMember/market/library/index -> market-library
- subpackageMember/market/membership/index -> market-membership
- subpackageMember/market/pass-order/index -> market-pass-order
- subpackageMember/market/passes/index -> market,market-pass
- subpackageMember/mycanyu/mycanyu -> participation-list,participation-detail
- subpackageMember/myinvite/myinvite -> invite
- subpackageMember/order/order -> order-list,order-detail,refund
- subpackageMember/points-history/index -> points-history
- subpackageMember/signup/index -> ticket-wallet,ticket-detail
- subpackageMember/tixianjilu/tixianjilu -> withdraw-history
- subpackageP3/pages/badge-wall/index/index -> p3-badge-wall,badges
- subpackageP3/pages/growthcenter/index/index -> growth
- subpackageP3/pages/growthcenter/leaderboard/index -> leaderboard
- subpackageP3/pages/object-cards/index/index -> p3-object-cards
- subpackageP3/pages/stamp-album/index/index -> p3-stamp-album
- subpackageP3/pages/stamp-camera/index/index -> p3-stamp-camera,onb-stamp
- subpackagePass/reveal/index -> pass-reveal
- subpackageRoam/citystamp/index -> city-stamp
- subpackageRoam/history/index -> roam-history,impact-memory
- subpackageRoam/my-teams/index -> my-teams
- subpackageRoam/nearby/index -> roam-nearby
- subpackageRoam/official-routes/index -> official-routes
- subpackageTools/anniversary/index -> tools-anniversary
- subpackageTools/exploration-export/index -> tools-export
- subpackageTools/exploration-goals/index -> tools-goals
- subpackageTools/monthly-recap/index -> tools-monthly-recap,impact-month
- pages/play/index -> play-session (see 4)
