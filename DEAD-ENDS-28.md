# Dead ends of the ui-1 pages: brief for two agents (ui-1, batch 28)

Rule E: in Release no dead button, no success message before the server answered, no sample data, no 暂未开放. A tap that only repeats what the row already says is a dead row. A stated refusal from the server is not a fault.

**Source, with way in, file, line and smallest fix for every row:** `git show origin/review/dead-ends-ui1-1224:handoff/review-1222/dead-ends-ui1-1224.md`. Read it first; the numbers below are its numbers. Line numbers are those of commit 3abe46617.
**Rules of work:** `PAGE-STANDARD.md` on this branch, all of it.

## Agent A · branch `ui/dead-ends-account-1224`
Order: privacy first, one commit per row.
1. **L15-2** settings › 隐私与定位 › 撤回漫游定位同意: call the live `privacyWithdrawRoam()`, as `PrivacyScreen.swift` does; busy state while it runs, success message only on true, a failure says so and changes nothing.
2. **L15-1** the same sheet › 关闭附近的人位置分享: `privacyDisableNearby()`, same rules.
3. **privacy switches** (首页城市自动定位, 附近的人位置分享): disabled until the first read has ended. After that a refused or failed save puts the switch back and says so. A guest or an account without the setting sees the page's own state, not a switch that claims to work.
4. **L15-3** privacy › 系统权限设置: opens `UIApplication.openSettingsURLString` as `SavedNotify.swift` does.
5. **L15-4** settings › 城瘾玩法: the four step tiles are plain rows without a button; 开始探索 stays.
6. **L16-1** complaint › 处理进展 › 刷新: the page's own `refreshLiveHistory(_:)`; 进展已刷新 only after it loaded; a failure keeps the list and says so.
7. **complaint 复制处理说明**: no such action while the note is empty.
8. **Shares with the wrong target:** legal page 分享 and profile post 分享 use the real share sheet with the general app text and link (`AccountSupport.swift` ~1563). The post shares its own link and title (see how the post feed and #932 do it); the legal page shares the document's own public link if there is one, else the share button goes.
9. **appeal rows of orient-score** (`AppealPage.swift` ~177): live they open the general participation list. If the session's own participation can be opened (`participation-detail` with its id), open that; else the row has no arrow and no tap.

## Agent B · branch `ui/dead-ends-frame-1224`
One commit per row; S-1 first, in its own commit, because ui-3's sign-up page (#1024) waits for it.
1. **S-1** 登录 on native pages: `PlayerJourneySignInBridge.shared.request()` opens nothing, because `PlayerJourneySignInSheet` is mounted only around the old pages (`MPParityPassEnvironment`). Mount it once at the shell root (`NativeSessionRoot`) and take it out of the inner environment: never two hosts. A page with its own sheet open closes that first, then the sign-in opens. After a sign-in the open page stays and loads again; after 取消 nothing changes. Check every caller: participation list and detail, pass market, pass order, city pet, pass purchase, the page of #1024, and the old pages that had the inner host.
2. **L01-1** dock avatar › 状态 menu (在线 / 闲置 / 请勿打扰 / 隐身): nothing is sent. Live: no menu, no presence dot; the avatar only opens 我的. Samples keep it.
3. **L04-1** city-stamp › 翻转: only where samples are.
4. **city-stamp before the first shot:** live never shows the stock photo as if it were the player's (finder and composer): a plain dark finder with the approved frame. 全屏放大 must do what it says or go.
5. **Stamp camera entries** (`p3-stamp-album` 打开集邮相机, roam map › 城市贴纸): follow `CheinCityStampGate.isOpen`.
6. **那年今日 › 读取更多** (`ToolsPages.swift` ~1185): gone when there is no next page, as on the goals page.
7. **poi-challenge** (`L20Play/Poi.swift` ~228): every `.tooFar` answer shows the page's own distance message, also on the quiz step.
8. **journey-promo** (`JourneyPromo.swift`):
   a. The row 已标记付款 has no arrow and no tap for a live player: `withdraw-history` lists the wallet's withdrawals only, never invitation income (ui-3). The sample row stays as the approved HTML has it.
   b. A valid invite link opens the share sheet with the general app link, so a friend's invitation is lost. `L05JourneyPromoLink` has no address. Look what the server and Core send for a link (`content.links` in `App/CheinDataL05JourneyLive.swift` ~56). With an address or a token that Core can turn into the link: share exactly that one, through `CheinShareTargets`. Without: the row shows its state only, no arrow, no tap. A token never goes into a log.
9. **passport share** (`PassportPage.swift` ~58): shares the player's passport if there is a public link or a picture of it, else the button goes. The general app link is not a passport.
10. **journey-xmas 图鉴** (`JourneyXmas.swift` ~237, ~699, ~725) says 0 lit and 还没去过 while the city grid shows a live count: use the live count, or leave the numbers out where none is known.
11. **First frame:** `ClubsPage`, `RoamPage`, `TemplateRoot`, `ImpactMonthPage` start with `live = nil` and set it in `.task` (`L01Clubs.swift` ~53, `L01Roam.swift` ~53, `L01Template.swift` ~56, `ImpactSafety.swift` ~471); `RoamStartView.swift` ~26 (not yours, only look) does the same. With live data the first frame must be the loading state, never the sample. Prove it from the code and repair what fails.
12. **play-chapter cover** (`L19Games/L19ChapterPage.swift` ~157): if the chapter becomes unreadable while the cover is open, the player must be able to close it. Games owns the file: write the exact change into the PR text for games, do not edit it.

## For both
- Base: commit 3abe46617 (`ui/batch-1222-b27`, closed). Draft pull request against `ui/batch-1222-b27`, title `[WIP] Dead ends: … (batch 28)`, opened after the first push.
- Look, order and texts of the approved HTML (`origin/proto/studio-1221`, `proto/pages`, last layer wins) stay. What is not true live is not drawn; the gap closes, no empty hole.
- New texts short and professional, zh and en. Haptics only through `cheinHaptic`.
- One test per row that fails on 3abe46617 (Swift Testing in `CheinUI/Tests`, or a contract test).
- Other agents work on: `RoamNearbyView`, `RoamStartView`, `OfficialViews`, `RoamSessionView`, `L01Roam.swift` signed-out part (`ui/std-roam-open-1224`); `POIDetailView`, place page parts (`ui/std-poi-parts-1224`); link files and L10 root params (`ui/links-next-1224`); journey-landing / -seats / -settle (`ui/journey-invite-live-1224`); haptic lines, `L01HomeFeed.swift`, `L20Play/Explore.swift`, `Kits.swift`, load texts (`ui/kit-28-1224`). Keep your lines apart and check `git merge-tree --write-tree` with each of these branches at the end.
- Not touched: dice/*, `proto/*`, `project.pbxproj`, Core, the backend. Public repo: no secrets, no server address, no personal data.
- No workflow run, no macOS run, no Swift compiler: read every change twice for types, optionals, isolation, availability (iOS 17). Every commit title ends with `[skip ci]`; commits end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`. Push after every row.
- Checks at the end: `contract_ratchet.py 9999 --list` on 3abe46617 and on the branch (same list), the static steps of `.github/workflows/cheinui-compile.yml` that need no Mac (above all `check_native_rules.py --baseline`: no count rises).
- PR text: table (row, before, now, file:line, test), what stays open and for whom, checks with numbers, what was not checked, `## Shared entries` with one fenced json block, last line `🤖 Generated with [Claude Code](https://claude.com/claude-code)`. Report of at most 15 lines. They/them for people.
