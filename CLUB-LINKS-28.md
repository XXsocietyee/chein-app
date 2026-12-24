# Club office links and 创建俱乐部 where it is closed (batch 28, ui-1)

You are a cloud agent of ui-1 (link routing and frame). One PR, for batch 28. Finish by 15:00 UTC (12-24).

**Read first:** `docs/ui/PAGE-STANDARD.md` or `PAGE-STANDARD.md` and `LINKS.md` on the branch `design/ui1-1222`.

**Branch:** `ui/club-links-1224`, from the newest `ui/batch-1222-b28`. Push early (first commit within 20 minutes), draft PR against `ui/batch-1222-b28`, title starts with `[WIP]`. You may push to `ui/club-links-1224` only. Every commit has `[skip ci]`, merge commits too. No macOS run, no merge into a batch, no `project.pbxproj`, no `proto/`.

## Part 1: old club office paths open the native pages

The one link table is `App/MPParityDeepLinkEntry.swift` (rows such as `"pages/club/enroll/index": Row(page: "club-enroll", …)`). These paths have no row yet, so a tap or link still opens the old screen (`App/MPReviewedPageScreen.swift`, about lines 510 to 565). ui-2 (owner of the pages) has read the parameters in the code of 28:

| old path `pages/club/…/index` | native page | parameters the page reads | without them |
|---|---|---|---|
| detail with `tab=manage` or `owner=1` | club-detail | `id` or `clubId`; the tab is not read, the role decides what is shown | club-mine |
| edit | club-edit | `clubId` (or `id`), needed | club-mine |
| badges | club-badges | `clubId` (or `id`), needed | club-mine |
| customers | club-customers | `clubId` (or `id`) | club-mine |
| customer-detail | club-customer-detail | `clubId` and `memberId` | without `memberId`: club-customers with `clubId`; without a club: club-mine |
| checkin-detail | club-checkin | `clubId` and `registrationId` | without `registrationId`: club-detail with `id`; without a club: club-mine |
| event-ops | club-event-ops | `clubId` and `activityId` | without `activityId`: the page's own list of sessions; without a club: club-mine. `topicId` is not read |

- workbench, apply, create and enroll are in the table already; leave them.
- **group-code: do not move it.** ui-2 first repairs `ui/std-picture-fixes-1224` (a hosted club page keeps only the club id today). Write it under "open".
- Digits only for every id, as the other rows. A path in the old screens may use another query name than the native page (for example `memberId` or `userId`, `registrationId` or `id`): read the sender in the code (`MPReviewedPageScreen.swift`, the notification routes, `Tests`) and map it; do not guess. Say in the PR which names you found.
- Check that the hosted root lets the parameter through (`L08Screen`, `L09` root params). If a page drops one, write it under "open" and leave that row out; do not change L08 or L09.
- These are pages for the club's owner. The native page decides by the role from the server; the link gives no rights. A guest gets the sign-in of the native page. Check that no row opens an editing page for a member or a stranger, and say where the page refuses (file:line).
- One test per row, beside the existing link table tests: the path with its ids opens the page with exactly these parameters; without the id the fallback opens; letters in an id are refused.

## Part 2: no 创建俱乐部 where creating a club is closed

Creating a club is possible only in the China market (`session.clubOperationsAccess`; `createEligibility()` in `App/CheinDataL08ClubsLive.swift` answers `.closed` when it is not configured). In the US app these entries of ours lead to a closed page. `club-mine` already hides its entry (`ClubRest.swift`, `createClosed`).

Entries to repair (numbers of 28):
1. `CheinUI/Sources/L01Frame/L01Clubs.swift`, `createMenu`: the row 创建俱乐部.
2. `L01Clubs.swift`, the empty state with the button 创建俱乐部.
3. `CheinUI/Sources/L01Frame/U3ChannelLivePage.swift`, `create:` near the end of the file (used by its empty state and menu).
4. `CheinUI/Sources/L15Account/SettingsScreen.swift`, `goClub(.create)`.

Rules:
- Give the frame one value it can read at once, for guests too: for example a member of `L01FrameData` with a default in the extension, answered by the app from the market or from `clubOperationsAccess.isConfigured` (check what `isConfigured` depends on, and that it is right for a guest in China). No waiting and no flicker: the row is there or not there from the first frame.
- Closed means: no row, no button. An empty state then keeps its title and offers nothing, or the page's other existing action (去看推荐). A menu with one row left stays a menu; an empty menu goes together with its button.
- 成为主理人 (`club-apply`): check whether applying works in the US market. If it is closed there too, treat it the same way; if it works, leave it.
- In the review host and in previews (no provider) everything stays as drawn.
- L08, L09 and L18 are done by ui-2; do not touch them.
- Tests: open and closed for each entry.

## PR text

- A table with one row per path and per entry: file:line, before, after, test.
- `Pictures: clubs settings` plus the states you changed (`Pictures: none` if nothing on screen changes in the China market).
- `## Shared entries` with one fenced json block (`{}` if none).
- The checks you ran, base against branch (contract ratchet, `check_design_names`, `check_duplicate_members`, `check_missing_return`, `check_missing_names`, `check_native_rules --baseline`). Say plainly that nothing was compiled.
- "Open" with everything you left out.
- Last comment: `final: <full commit hash>`.

Private rules: this repository is public. No secrets, server addresses, personal data, or names of people; no `@name` in texts; no pictures from other apps. Commit trailer: `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. PR text ends with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
