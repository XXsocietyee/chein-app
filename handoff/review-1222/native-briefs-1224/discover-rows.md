You work for ui-3, a design lead of the iOS app 城瘾 / Chein. Repository: XXsocietyee/chein-app (public). One task, one branch, one PR.

Branch: `ui/u3-discover-rows-1224` (you are allowed to push this branch), created from commit `8678d3ae96e0df3c5ed5474e0e11d0d3e2416121` of `ui/u3-native-discover-1224` (#1080). PR base: `ui/u3-native-discover-1224`, so the PR shows only your work. Title: `[WIP] discover: next saved page and the way into shops (batch 28)`. Open the PR within the first 15 minutes. Its text starts with "On top of #1080, needs #1063 (`ui/std-poi-parts-1224`)". Batch 28 closes today at 19:00 UTC and review reads before that: aim to be ready by 13:00 UTC. The two parts are independent; if one does not fit, finish the other and say so.

## Part 1: a saved page with no visible row (我的收藏, live)
`L02MyLikes.loadMore` in `CheinUI/Sources/L02Discover/SavedNotify.swift`, `L02SavedPaging`, and the reader `savedPage`. Review found: when everybody on a loaded page is blocked, the filtered list gets no new row. The last cards have already appeared, so no `.onAppear` fires again, no further read starts, and the list stops before its end.
- After an answer that adds no visible row while the server has more, start the next read by itself, until a row appears or the list has ended.
- At most 5 such reads in a row. Then the end of the list shows a 加载更多 / Load more button in the look of the existing row for a failed next page, and a tap starts the next round. The count starts again after a page with a visible row, a refresh or a tab change.
- "Visible" means after every filter the page applies (blocked people, rows just removed from 收藏).
- The rules that are there stay: one read at a time per list, the ticket check, another account drops everything, 暂无收藏 only when the list has really ended, a failed page keeps its retry row.
- The decision is one small static function without UI (for example on `L02SavedPaging`), with Swift tests: a page with rows, one empty page, five empty pages, the end of the list, a stale ticket.
- Check the other live lists in `CheinUI/Sources/L02Discover` that read page by page and filter blocked people. The same fault gets the same function; if there is none, say so in the PR.

## Part 2: a shop in the search results opens its page (live)
Merge `ui/std-poi-parts-1224` (#1063, head `f88ce8014` or newer) into your branch first and read what it adds to `poi-detail`: with `["merchantId": id]` the page reads the shop's place itself, shows 找不到这个节点 for a closed shop, 重试 when no answer comes and 登录 for a guest.
- `L02SearchResults.merchantCard` in `Search.swift`: a live shop row with a usable shop id (from `api/merchant/list`, follow the id from the reader to the row) opens `poi-detail` with only `merchantId`. Never send `id` or `poiId` with it.
- The row keeps its look and gets the same chevron, press style and VoiceOver button as the other live rows on that page that open something. A row without a usable shop id stays as it is today: plain, no chevron, no button.
- The search map: only an item that knows its shop but has no place opens the same way. What opens the `place-card` today stays.
- Contract checks: the parameter (only `merchantId`), and the plain row without an id. Change the comment above `merchantCard` that says there is no way in.

Your files: `CheinUI/Sources/L02Discover`, `CheinUI/Tests/L02DiscoverTests`, one new file in `Tests/ContractChecks`. Everything under `ui/std-poi-parts-1224` comes in by the merge only; do not edit it.

## Rules
- **At normal text size every page looks exactly as before, except the chevron and the 加载更多 button named above**: the approved HTML (branch `proto/studio-1221`, `proto/pages`) is the only visual spec. No new element, text, colour or spacing beyond what a row asks for. The changes for the largest text apply only when `dynamicTypeSize.isAccessibilitySize` is true.
- The player gets the live view (`CheinData.samplesAllowed` is false). Repair that one; sample pictures stay as they are.
- **Sheets:** never a sheet on top of a sheet. A choice inside a sheet is pushed in the sheet's own `NavigationStack` (system back) or is a system `Menu`; its row keeps the approved look. Unsaved input asks before a swipe down loses it, through the kit guard (`isDirty:` / `cheinDirtyGuard`).
- **Pull to refresh:** `.refreshable` awaits the page's real read. What is shown stays while it reads and after a failed read; a failed pull says `CheinCopy(zh: "刷新失败，请重试", en: "Couldn't refresh. Try again")` in the way the page already reports things, the same words as on every other page of the app. No success message. A choice is kept by id, never by position.
- **Largest text:** `AnyLayout` that stacks, no line limit there, nothing cut and no fixed height around text. Use the pattern the report names.
- Haptics only through the kit (`cheinHaptic`, `CheinHaptic`), VoiceOver texts in both languages, short professional words, black, white and grey, red only for errors.
- Use what the kit has. No edits in `CheinUI/Sources/CheinDesign`, `proto/games`, `project.pbxproj`, `CheinUI/Package.swift`, shared route tables or string tables; list what you need from there in the PR text.
- iOS 17 is the minimum. Put `.task`, `.onAppear` and `.navigationDestination` on a container that is always drawn, never inside a lazy stack or a condition.
- One commit per part, push after each. For each part one small contract check (or Swift test where the rule is pure) that fails when the fault comes back; if an existing check pins the old code, move it and say so. Every commit message contains `[skip ci]` and ends with
Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
- Run the contract suite with CI's discovery on the parent and on your head: the same failing list. There is no Swift toolchain, so read every change twice (types, optional closures, `@ViewBuilder`, braces) and say plainly what was not compiled.
- No secrets, server addresses or real people's data. No Mac CI runs, no `ci-mac` label, no merge.


The PR text has one table (part, page, what a player gets now, commit) and these two lines, which a script reads, exactly in this form:
Pictures: search-results@live my-likes@live search-map@live
Pictures-ax5: search-results@live my-likes@live
It ends with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
When finished, comment on the PR: "Ready for ui-3", the head commit, what you tested with the result, and anything you could not check.
