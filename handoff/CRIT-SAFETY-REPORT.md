# CRIT-SAFETY report: report, block, blocked list, age gate, release docs

Lane `crit-safety`, branch `crit/safety` (from `origin/native/launch-1217`), packages L08, K02 and L14. Task `task_4809ed3afefd`.

**Evidence levels.**
- SOURCE_EXISTS: the code is on the branch.
- COMPILED: the CheinUI compile workflow passed with it.
- RELEASE_REACHABLE: I traced the Release routing and a signed-in player can reach it. This is from reading code, not from a device run.
- RUNTIME_VERIFIED: seen working on a device against the TEST backend. **Nothing in this lane is RUNTIME_VERIFIED.** There were no local builds or simulators, by rule.

CI: see the last section.

## Backend facts (from `~/chengyin-promo`, read-only, origin/master `ce4fdadd`)

- **Report reasons.** These come from `CommunityReportPolicy` V1 (`COMMUNITY_REPORT_POLICY_V1`): DANGEROUS, MINOR_SAFETY, SELF_HARM, SEXUAL_CONTENT, HARASSMENT, HATE, FRAUD, IMPERSONATION, FALSE_INFORMATION, SPAM, PRIVACY, INTELLECTUAL_PROPERTY, OTHER.
- **`POST /api/community-trust/reports/submit`.**
  - JSON body: `{targetType, targetId, reasonCode, policyVersion, description, evidenceAssetIds, requestId}`.
  - `targetType` is one of MEMBER, MERCHANT, CLUB, ACTIVITY, CONTENT, COMMENT, SAFETY_RATING.
  - `description` must not be empty, and `requestId` must be 8–96 characters.
- **Community posts and comments.** These go to `api/v1/community/reports`, which calls the same handler (`communityPostService.report`) as community-trust CONTENT/COMMENT. Core's `UGCSafetyReportTarget` sends post and comment reports there, and Core contract tests pin that route. I left Core unchanged; it is equivalent.
- **Club posts.** `POST /api/club/post/report` and `/api/club/post/comment/report` take a JSON `@RequestBody {id}`. Core's form encoding does not match, so `App/CheinDataSafetyLive.swift` sends JSON itself.
- **Topics.** `POST /api/topic/report` takes a form with `id` and `reason`.
- **Block and unblock.** `POST /api/im/block` and `/api/im/unblock` take the form field `target_member_id`. `im_block` already filters community posts, club posts, topics and search on the server.
- **No route lists blocked members.** There is no `GET /api/im/blocks` or similar, and iOS `/api/native/blacklist/list` does not exist. I escalated this (msg_cb6a37e20b05). The escalation said I would call `GET /api/im/blocks`. I **did not**: the route does not exist, and calling it would only hit the route allowlist or 404. The proposal stands for the backend: `GET /api/im/blocks` → `[{memberId, nickname, avatar, blockedAt}]`.
- **No `agePolicy` flag exists** on any backend branch.

## Items

| # | Item | Evidence | Where |
|---|---|---|---|
| 1 | Shared report/block API for CheinUI (`CheinSafetyData`, `CheinReportTarget`, `CheinReportReason` with the 13 policy codes, `CheinBlocked` observable) | SOURCE_EXISTS | `CheinUI/Sources/CheinRoute/CheinSafety.swift` |
| 2 | Live provider over Core `UGCSafetyContext`. Post/comment/member/club/activity/topic go through Core; club post and club post comment use JSON. Block and unblock go to `api/im/block` and `api/im/unblock`. Blocked IDs mirror into `CheinBlocked`. | SOURCE_EXISTS | `App/CheinDataSafetyLive.swift`, `App/CheinDataLiveRegistry.swift` |
| 3 | Square: report post (`.post`) and comment (`.comment`); 拉黑作者 in the post menu; 拉黑 on a person. A blocked author's post shows "你已拉黑该作者，不再显示 TA 的内容" and their comments hide immediately. | RELEASE_REACHABLE (`square` is live) | `CheinUI/Sources/L02Discover/Square.swift`, L02 data + live provider |
| 4 | Post detail: report post and comments; 屏蔽 blocks the author through the server; blocked authors' replies hide | RELEASE_REACHABLE (`post-detail` is live) | `CheinUI/Sources/L06Messages/PostViews.swift`, `Session.swift`, `PeopleKit.swift` |
| 5 | Club page: report club post (`/api/club/post/report`), club (`CLUB`), event (`ACTIVITY`); block a post author and hide their posts. Sample clubs keep the prototype behaviour. | RELEASE_REACHABLE (`clubs` is live) | `CheinUI/Sources/L08Clubs/ClubDetail.swift`, L08 data + live provider |
| 6 | Club post comment report (`/api/club/post/comment/report`) | SOURCE_EXISTS only | Live club posts have `comments: []`, so there is nothing to report in Release |
| 7 | Topic report (`api/topic/report`, reason label → policy code) | RELEASE_REACHABLE (`topic-list` is live) | `CheinUI/Sources/L17Topics/Topics.swift` |
| 8 | Topic review report | Not live: it says "这里暂时还不能举报" on live topics | Reviews are sample data (`L17TdReviews`) |
| 9 | Chat report and block | RELEASE_REACHABLE, existing code, not changed | A live conversation opens `App/MessagingHistoryView.swift` (Core IM safety menu). The native sample chat's report/block are toast-only but are never shown for a live conversation (`L06Messages/Catalog.swift` `liveWired`). |
| 10 | Blocked list from real blocks: the phone's server-confirmed blocks and names; unblock calls the server; signed-out and error-with-retry states; footnote "这里只列出在这台设备上拉黑的人。" | RELEASE_REACHABLE after this branch (Messages → ⋯ → 黑名单). Before, Release showed "暂时无法查看或修改黑名单". | `PeopleViews.swift` `BlockedUsersView`, `L06Messages/Catalog.swift` |
| 11 | Profiles: friend profile and L15 user profile report (MEMBER) and block/unblock through the server when a real member ID is present; "这里暂时还不能操作" otherwise | SOURCE_EXISTS only | In Release every author link opens `friend-profile`, which renders "没有找到这位玩家" (not live). There is no live profile of another member yet. |
| 12 | Age gate HTML: login states `age-gate` (A-type `P.openDialog`: 你已年满 18 周岁吗？ / 已满 18 周岁 / 未满 18 周岁) and `age-declined` (暂时无法注册, 返回) | SOURCE_EXISTS, **awaiting owner review** | `proto/pages/core/roots.js` |
| 13 | Age gate native: SwiftUI system `.alert` once per device (`@AppStorage("questify.ageGate.adult.v1")`) when `L01SignInForm` appears; declining cancels sign-in and shows the declined state; zh + en | SOURCE_EXISTS, **awaiting owner review** | `CheinUI/Sources/L01Frame/L01Login.swift` |
| 14 | Proto Square: 拉黑作者 / 拉黑 rows matching native | SOURCE_EXISTS | `proto/pages/home-search/social.js` |
| 15 | `docs/release/app-review-notes.md` rewritten; every paste claim names a live screen; a "does not claim" section lists the gaps | Done | |
| 16 | `docs/release/AGE-RATING.md` draft, including the Shared Location question (due 2027-01-12) | Done (owner checks marked) | |
| 17 | `docs/release/PRIVACY-LABELS.md` draft from the code and the manifest | Done (owner checks marked) | |

## For owner review

- **Age gate (K02).** It is one system alert, asked once per device, before any sign-in channel, including Apple. It matches the HTML state in `proto/pages/core/roots.js` (`login` → `age-gate` / `age-declined`). Decide:
  - whether the declined state should also block re-asking (today a reinstall asks again);
  - whether a server `agePolicy` flag should control it per market (today it is always on, because the flag doesn't exist).
- **Gate coverage.** The gate sits only in `L01SignInForm`. Any old App login sheet presented outside it (`LoginView(intent:)` from old screens) is not gated. I found no such path in the native Release routes, but I did not prove its absence on every old screen.
- **Maestro.** `e2e/maestro/login.yaml` now taps "已满 18 周岁" when the alert shows on a fresh install. This is another lane's file; it is a minimal change and is named in the commit.

## Findings outside this lane (not changed)

- **Fake share and SOS in previews.** `CheinUI/Sources/L03RoamLive/RoamSessionView.swift`: the safety sheet's "share live route" only sleeps and then claims to be sharing, using hard-coded contacts. "拨打 110" only shows "正在呼叫 110（演示）". In the real app both are replaced by "此页面无法共享实时路线或发起求助" (`sessionPage` is set), so Release is safe today. They must call real services (a `tel:` dial for 110) before they are ever shown outside previews. This also decides the age-rating "Shared Location" answer.
- **Analytics purpose.** Product Interaction analytics (`api/analytics/events/batch`, grant-gated) is declared with App Functionality only. If the production grant is on, the manifest needs the Analytics purpose (see `PRIVACY-LABELS.md`).
- **Unused StoreKit code.** `Core/WorkshopStoreKitLauncher.swift` (StoreKit purchase code) is not referenced anywhere.

## Not done / blocked

- **Server blocked list.** Blocked on the backend: the list route is missing. The device-only list is the honest stand-in.
- **`agePolicy` server flag.** Blocked on the backend: the flag is missing.
- **Contract checks (`python3 -m pytest Tests/ContractChecks`).** Not run: pytest is not installed on this machine. No contract test references the changed pages or routes (grepped for `blocked-users`, `liveWired`, `age-gate`, `app-review-notes`).
- **Runtime verification on the TEST backend.** Not done. Local builds and simulators are not allowed in this lane.

## Commits

`1f04670e2`, `0d0ee9e0e`, `96280ca35`, `bc95fd24f`, `4f6a16cc7`, `cb08d6b6f`, `e5d2ccef4`, `bc27467e1`, `53f4da18c` (this report), `680ce0753` (main-actor fix).

## CI

`cheinui-compile.yml` at `680ce0753`: **success**, https://github.com/XXsocietyee/chein-app/actions/runs/50403050674. Items 1–14 are COMPILED at that commit. The previous run (50384136978, at `bc27467e1`) failed only on `CheinSafetyLiveRegistration` main-actor isolation, which `680ce0753` fixes.
