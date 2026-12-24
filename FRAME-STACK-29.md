# Frame stack: pages opened from a tab become real system pushes (batch 29, U10 lane)

Owner of this file: ui-1. One agent, one branch `ui/frame-stack-1224`, one draft PR against `ui/batch-1222-b28` (later `-b29`).
Read `PAGE-STANDARD.md`, `BOTTOM-BARS.md` and `NATIVE-D-28.md` on this branch first; their rules hold here.

## The fault

`L01Session.open` appends a page id to `session.stack`, and `L01Frame/Shell.swift` (`screenStack`, `edgeSwipe`) draws it in a
`ZStack` with its own slide and its own edge drag. It is not a system push. So a page opened from a tab has no system back
button, no system edge swipe and no long press on back, and `cheinPushedPage` / `cheinSystemBack` are false on it. The same page
opened from a lane (`CheinLaneStack`) has all of that. Two looks for one page. NATIVE-RULES R1 says: the back button is always the system's.

## The repair

`CheinRoute/CheinLaneStack.swift` was built for this. Show the frame's pages through it.

1. **Truth stays `session.stack: [String]`.** `open`, `back`, `boot`, `switchRoot`, `accountChanged`, links, notifications and tests
   write it as today. The path binding maps it to a small `Hashable` route type and back. When the system pops (back button, swipe),
   the binding's setter goes through one `session` function that does what `back()` does, also for several pages at once.
   No published change during a view update.
2. **Root.** The app's frame: root = the tab page (`rootID`), path = the whole stack. A hosted frame (`session.hosted`, QA-349) that does not
   host a root: root = `stack[0]`, path = the rest; leaving its first page still goes through `leaveHosted`. Read the comments at
   `Catalog.swift` 60–160 and `Session.swift` 122–165 first: every sentence there must stay true.
3. **Tab bar.** It belongs to the root page's layer, inside the stack's root, so it leaves and returns with the tab page as a system tab bar does.
   A pushed page never shows it (K1). Bar bottom stays 22 pt from the screen edge (`L01DockInset`). The plus button, the mini player and the
   inline title belong to the root page too. The dock hiders keep working.
4. **Start on a page.** `l01Preboot` puts the page on screen in the first frame, without a flash of 首页 and without a push animation. Keep that.
5. **One bar, one back, one title on a pushed page.** The page's drawn chevron goes when `cheinPushedPage` is true (`CheinBackButton` already hides
   when `cheinSystemBack` is true). A drawn header row (`L01PushedHeader` and others) must not sit under an empty system bar: put the title into
   the system bar, as `cheinContentOwnsSystemBar` pages do. A picture page (login, onb-*, im pages with their own bar) keeps its look with the
   system back over a clear bar. The height of the top of the page must match the approved HTML.
6. **Lanes with an own in-screen stack** report `CheinInnerNavigation` and do not push: L02 `Catalog.swift` 104, L05 `Flow.swift` 89, L06 `Catalog.swift` 130 and
   `ChannelViews.swift` 198, L08 `L08DtKit.swift` 44, L14 `L14Sheets.swift` 438, L16 `L16Chrome.swift` 1310, L17 `Chrome.swift` 427, L18 `L18Routing.swift` 128,
   L19 `L19Root.swift` 38 and `L19Sheets.swift` 638, L20 `Catalog.swift` 177. A system back or swipe there must go back ONE step, never leave the
   whole lane. They already live inside other stacks (`CheinRoutedPage` from a lane), so first read how each one behaves there; use the
   existing tools (`cheinInPlacePage`, `cheinSystemSwipeBack(false)`, `cheinHidesSystemBack`). List each lane with: what back does on its first page and one level deeper.
7. **Card openings** (`fromCard`, `cardOrigin`): use the system push; remove the own scale. If the kit already has a zoom push that these cards can use without
   new parameters, name it in the PR, do not add it here.
8. **Remove what is replaced**: `screenStack`'s under page, `edgeSwipe`, `L01BackSwipe`, `backX`, `swipeFinishing`, and the VoiceOver action of `ui/frame-escape-1224` (#1086).
9. **Keep outside the stack, over everything**: menu, undo bar, outcome line, status sheet, lift layer (`L01ChanSpace`), sheets, the post launcher.
   Keep per page: `cheinDockHiders`, `cheinPosts`, `cheinRootTab` with its origin guard, `ground` (by the page's own id, not the current one),
   `cheinRoleBoundary`, `cheinStackTopBanner`, `cheinPageMarker`, `.id(id + state)`.
10. **Session pages** (`CheinSessionDestination`, `CheinSessionChrome` in `CheinApp/CheinAppRoot.swift` 355–425): a frame page has a stack above it now. Exactly one back.
11. **`CheinRoute.setExit` / `exitRoute`** stay: a lane at its own root still pops the frame's top page.
12. **Sign-in** (`stack.last == "login"`, `Session.swift` ~646) and an account that ends: the page under the login stays, as today.

Also in this PR, as its own first commit: the **orders sheet** (`CheinOrdersSheet`, `CheinAppRoot.swift` 427): 查看我的订单 opens as a sheet with a loose back chevron over the page.
It needs the kit's sheet bar: `CheinSheetRoot`, title 我的订单, the system Close, and no second title from the order list below it.

## Files

`CheinUI/Sources/L01Frame/*`, `CheinUI/Sources/CheinRoute/CheinLaneStack.swift` only if it needs a start path, `CheinUI/Sources/CheinApp/CheinAppRoot.swift`, tests.
Other lanes' pages are not yours: list what they must change, with file and line, under "For other leads". Do not touch `dice/*`, `proto/*`, the owner's games.

## Proof

- Pure functions with tests: stack → root and path for the app's frame, for a hosted frame, for a hosted root; a system pop of one and of two pages; a page id twice in the stack.
- Tests that pin removed code are replaced by tests of the new behaviour, and the PR says which.
- A table: every page id that `session.open` can put on the stack → its lane, its top (system bar / own header), back on the first page, back one level deeper, by file and line.
- This changes the top of every pushed page in the picture host as well (the host opens a page as a pushed frame page). So the PR needs the full picture run; write
  `Pictures: all` and list the ten pages you trust least.
- Nothing is compiled here. Read each changed file twice: main actor, `some View` branches, missing imports, `#if os(iOS)`, Swift 6 mode in CheinUI.

## Rules

Branches you may push: `ui/frame-stack-1224`. Every commit message ends with `[skip ci]` in its first line and the trailer `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
No CI runs, no backend, no server address, no personal data, no licence data in the repo. B/W/grey. No new texts except titles that exist.
Before you call it final: merge the newest batch branch, run every static check of `cheinui-compile.yml` and the contract ratchet on base and branch, and write `**final: <commit>**` at the top of the PR text.
Push early (a first draft PR after the first part), then after each numbered point.
