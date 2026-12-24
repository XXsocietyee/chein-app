# Repairs from the pictures of batch 27 (ui-1)

Branch: **`ui/pictures-27-1224`**. You may push to it as often as needed; no other branch.
Base: `ui/batch-1222-b28` (newest), then merge `ui/native-d-b-1224` (e874ab5c8, #1084) and `ui/native-d-a-1224` (newest, #1074), because both touch the same files.
PR: draft, base `ui/batch-1222-b28`, title starts with `[WIP]`. Every commit, merge commits included, has `[skip ci]`. No CI run, no `project.pbxproj`, no `proto/dist`.

The pictures: branch `parity-pairs/ui/batch-1222-b27` (`<page>.jpg`, left = approved HTML, right = app). Look at each picture before you change its page. The approved HTML stays the only spec; the app is black, white and grey, so the warm colours of the HTML are not a difference.

## Round 1: L04, L15, L16 (part 1 of the pictures)

Shared causes first. One repair each, in the shared part, not page by page.

1. **Gap under the large title, all L16 pages.** The HTML has about 26 pt between the title and the first block; the app has about 10. On `video-bounty` the card touches the title. Cause: `L16Page` (`L16Chrome.swift:211`) starts the content directly under the system title, and some pages pull it up (`VideoBountyPage`: `.padding(.top, -6)` and `-4`). Repair it once in `L16Page` for `large` pages, remove the negative paddings that only hid the old gap, and check `report` (its header already has a gap), `growth`, `badges`, `leaderboard`, `invite`, `report-list`, `report-detail`, `appeal`, `complaint`. In L04, `roam-passport` has about 16: same 26.
2. **Two rings around the bar buttons.** `AccountIconButton` (`AccountSupport.swift:672`), `L16IconButton` and the help button of L15 draw their own disc inside the system's glass button. `L04Header` does it right: a plain symbol in the `ToolbarItem`, the system draws the glass. Do the same wherever these buttons stand in a toolbar; keep the disc only where there is no bar. The 处理中 pill of the support request detail is a status, not a button: `sharedBackgroundVisibility(.hidden)`, as other lanes do it.
3. **Icon tiles in one list have one grey.** On `privacy` the rows use `discBlue` / `discGreen` and the neutral well (dark), others `leadWell` (light). Use `leadWell` everywhere on `settings`, `privacy`, `about`. The row 漫游定位 also stands 2 pt further left than the others: same insets.
4. **Empty icon.** 同意记录 (`PrivacyYourData.swift:136`) names `doc.badge.checkmark`, which is not a system symbol, so the tile is empty. Use `checkmark.rectangle.portrait`. Then add a Swift test that reads every literal `systemName: "…"` and `systemImage: "…"` under `CheinUI/Sources` and fails for each name the system does not know (`UIImage(systemName:)` or `NSImage(systemSymbolName:)`). List what it would find by your own reading; do not change other leads' files, name them in the PR.
5. **Segment thumb.** The selected part is lighter in L15 (`AccountSupport.swift:1389`) than in L16 (`L16PillTabs`, `CheinColor.strong`). One colour: `CheinColor.strong`.
6. **Letter circles.** In `CheinLetterColor` (`CheinTokens.swift:357`, U10 lane) violet and pink are bright and the other five are muted. Bring violet and pink to the same muted level (white letter at 4.5:1 or more; keep `test_letter_circle_contrast.py` green).

Single pages:

7. `growth`: the four numbers are not on one line; 累计距离 is smaller and higher, and the first number almost touches the second. Cause: `L16StatGrid` shrinks each column alone. One size for all columns of a row (smaller when there are four), first baselines aligned, a clear gap.
8. `report`: the text on the disabled 下一步 can hardly be read. `L16RepPill` uses `.opacity` without `.compositingGroup()` right before it.
9. `complaint`: the two-line row under 处理进展 touches the top and bottom of its card. Give it vertical padding.
10. `complaint@live` shows the same data as the sample, so nobody can see that it is live. Change the data of `L16LiveSample.complaintHistory()` (one row 处理中, one 已处理) and say in the PR whether the picture really uses the live path.
11. `support-requests` and `marketing`: the title is smaller than on the pages around them. Drop `style: .title1`. `legal` keeps it (long titles).
12. `city-stamp`: the back arrow has no disc, unlike every other page. Put back, title and subtitle into the navigation bar (`ToolbarItem`, `.principal`), as the other L04 pages do. The picture of the note card is lower than in the HTML: top edges aligned with 给下一个来这里的人留一句.
13. `user-profile`: the pin before the city is `mappin.circle.fill`; the HTML draws a plain pin: `mappin`.
14. `video-bounty@appeal`: the sheet has a ✓ in its head and a 提交 button. One of them only, as in the approved HTML of that sheet; if the HTML has none, keep the button.
15. `settings@en-ax5` (largest text): the chevron falls under the title. Keep it at the trailing edge, centred on the row, and stack only icon, title and value.

Later rounds (parts 2 to 4: L01, L03, L05, L20) come as comments on your PR. Keep the branch open for them.

## PR text

- One table row per point: page, cause (file:line), repair, commit.
- `Pictures:` line with every page you touched, its `@live` state included; `Pictures-ax5: settings@live growth@live report@live`.
- `## Shared entries` with one fenced json block (`{}` if none).
- What is not checked. Nothing here is compiled, so read each Swift change twice.
- Write `final: <sha>` when a round is done.
