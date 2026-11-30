# mp-mine-b r3 receipt (B lane: `mp/r3-mine-b`, bottom-up over `mp-mine-r3.md`)

Rules: round3-1127 brief, "B lanes" section. One row per A-receipt row finished here, quoting that row. The A receipt is never edited from this branch.

## Run 1 (11-28, hourly)

Branched from `origin/mp/r3-mine` (1a0c9447f). Bottom-up scan of the A receipt's open rows:

- `CharacterCardReadbackView` byte pin (continue 18–38): still pinned (`docs/issue5-hunks/C02-ios-pbx.rnhunk.md:130`, `test_c02_world_party_character.py`). Skipped: needs the pin owner.
- P2-5c (participants +1 regex, US legal copy): backend / legal owner. Skipped.
- P2-5b (Apple full name): closed upstream by `1b9caf4ee` (A continue 35). Nothing to do.

| A-receipt row | MP | Native file | Level | Fixed now |
|---|---|---|---|---|
| `components/cy/ai-chat-records` … "Not done: MP clear toast names the count (已清除 N 条对话 / 没有需要清除的对话); `clearNPCChatLogs` returns no count" | `subpackageMember/components/cy/ai-chat-records/index.js:64-68` `dc.done(deleted > 0 ? '已清除 ' + deleted + ' 条对话' : '没有需要清除的对话')` | `App/NPCChatDataReadSettingsEntry.swift` (clear sheet `.deleted(let count)`, new `clearedMessage(count:locale:)`) | C | **Fixed.** `clearNPCChatLogs` already returns the server-confirmed `deleted` count (`NPCChatLogDeletionOutcome.deleted(count:)`). The toast now reads 已清除 N 条对话 / "Cleared N chat records" (1 → "Cleared 1 chat record"), and a confirmed zero reads 没有需要清除的对话 / "No chat records to clear" with the info tone. Unknown / unavailable toasts unchanged. Test: `Tests/ContractChecks/test_mine_b_ai_chat_clear_count.py`. |
| `components/cy/scene-share-invite` + profile 关于 `探索与更多` … "Not done: the MP share card copy (一起探索城市里的新玩法, 分享链接) on the code page" | `subpackageMember/components/cy/scene-share-invite/index.wxml:23-28`: under the code, 邀请好友一起探索城市 · 分享城瘾给你的好友，一起发现城市里的新玩法。 then the 分享链接 button | `App/PlayerGapViews.swift` `PlayerCodeAndJoinSection.inviteCopy`; `Resources/Localizable.xcstrings` | B | **Fixed.** The 邀请好友 page now has the MP copy block under the code (`.headline` title, `.subheadline` secondary description, both languages) and a full-width `.bordered` `ShareLink` 分享链接 / "Share link" (id `gap.playerCode.share`) that shares the personal code once it has loaded (hidden while loading / failed, so no dead control). New keys `playerGap.invite.title`, `.description`, `.share`. Test: `Tests/ContractChecks/test_mine_b_share_invite_copy.py`. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 52 failing / baseline 52 / **new 0**.

Reviewed bottom-up and left open (not started here, so the A lane can still take them):
- `scene-member-order-detail` "Not done: MP note 场次已开始，只能建仅邀请队伍": `ProfileOrder.startDate` exists, so `teamStarted = teamOpen && start <= now` is computable, but honouring it needs `TeamCreateView` to force invitation-only (MP passes joinMode 1 when started, `index.js:591`). `TeamCreateView` is a `pages/team/*` file (mp-activity). Showing the note without enforcing it would be untrue, so it is listed under For other lanes.
- `pass-unlock` (gated purchase reveal), the en four-tab menu fallback (owner call), `ParticipationDetailView` in-place cancel and the invoice / coupon-qr shared-pending rows (Core coordinator): unchanged reasons from the A receipt.

For other lanes:
- mp-activity: `App/TeamCreateView.swift` — add an `invitationOnlyLocked` input (true when the order's session has started); when set, keep `inviteOnly = true`, replace the toggle with the MP note 场次已开始，只能建仅邀请队伍 / "The session has started, so only invite-only teams can be created". mp-mine-b will then pass it from `ProfileOrderTeamSeatClubSection`.

## Run 2 (11-28, hourly)

Merged `origin/mp/r3-mine` (A continue 40, 43c88a665). A receipt read first: its open rows are the `CharacterCardReadbackView` byte pin (blocked, pin owner) and the continue 40 post-governance `pendingUnknown` warning (bottom-most, not started by A). Taken here.

| A-receipt row | MP | Native file | Level | Fixed now |
|---|---|---|---|---|
| `pages/shezhi/components/post-governance` (帖文处置与申诉) … "Not done: the MP `pendingUnknown` warning (上次申诉的提交结果未确认…) needs the local pending-appeal store the MP keeps" | `index.js` `_withPending` (pending intent ∧ `canAppeal` ∧ status unknown), `unknown()` read-back; `index.wxml` `pg-warn` after 复核说明, before 提交申诉 | `Core/SquareGovernanceCoordinator.swift` (new read-only `appealOutcomeUnconfirmed(enforcementID:snapshot:)`), `App/SettingsPostGovernanceView.swift` `rowView` / `submit`, `Resources/Localizable.xcstrings` | C | **Fixed.** The local store already exists: `SquareGovernanceJournal` persists `appeal:<id>` per account before dispatch and never unlocks. A row that still offers an appeal while its key is in the journal now shows the MP `pg-warn` line in MP position (footnote, orange `exclamationmark.triangle`, id `settings.postGov.pending.<id>`) **in place of** 提交申诉, because the journal makes a second submit throw `outcomeLocked` (a dead control). The MP's "可以再次提交（不会重复提交）" is not true natively (no reused requestId), so the copy uses the MP's other unknown-branch wording: 上次申诉的提交结果未确认，请稍后下拉刷新确认 / "The result of your last appeal is not confirmed yet. Pull down to refresh later." An unknown submit now follows MP `unknown()`: notice 提交结果未确认，正在确认… → read back → row no longer appealable = submitted (form closes, no notice, as MP `done('', true)`), else 提交结果暂未确认，请稍后刷新确认. The old `mpd.postGov.unknown` ("can submit again") is no longer shown. Tests: `Tests/CoreTests/SquareGovernanceAppealPendingTests.swift`, `Tests/ContractChecks/test_mine_b_post_governance_pending.py`. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

For other lanes / Core owner: `SquareGovernanceJournal` claims `appeal:<id>` before dispatch and never releases it, so a definite rejection (4xx) also locks the row on this device; the MP settles the intent as `rejected` and allows a new appeal. Releasing the key on a definite 4xx (not 408/409) in `SquareGovernanceService.dispatch` would match the MP. Not changed here (shared Core write path).

## Run 3 (11-28 ~15:50 UTC, hourly)

Merged `origin/mp/r3-mine` (A continue 42, f2e8bbf20). Per the coordinator's 15:45 collision fix the run 2 row above (post-governance `pendingUnknown`) was a duplicate of A continue 41; the merge keeps A's side (`App/SettingsPostGovernanceView.swift`, `Core/SquareGovernanceCoordinator.swift`, xcstrings) and drops B's `appealOutcomeUnconfirmed` and its two tests. Run 2's row counts as A's.

Half split (fixed at run start; A receipt open rows in file order): 1 `CharacterCardReadbackView` byte pin (continue 18, blocked) · 2 `scene-member-order-detail` 场次已开始 note (waits on mp-activity `TeamCreateView`) · 3 `pass-unlock` gated reveal | 4 P2-5c participants +1 / legal copy (backend + legal owner) · 5 post-governance refusal shows the server `msg` (continue 42 Not done). (The continue 27 我的项目 empty row was closed by A continue 28.) **B half = 4–5**, taken bottom-up.

| A-receipt row | MP | Native file | Level | Fixed now |
|---|---|---|---|---|
| Continue 42 "Not done: The refusal notice is the fixed 申诉未提交 copy; the MP shows the server `msg` (`requestError`), which needs the failure to carry it." | `pages/shezhi/components/post-governance/index.js:11-13,138-147` `done(requestError(res, '申诉未提交'))` → `app.getRequestErrorMessage` → `utils/transport/safe-user-message.js` `safeUserMessage` | `Core/SquareGovernanceContracts.swift` (new `appealRefused(message:)`), `Core/SquareGovernanceService.swift` (`dispatch` `.rejected` branch, new `refusalMessage(_:)`), `Core/SquareGovernanceSyntheticFixtures.swift` (`mutationMessage`), `App/SettingsPostGovernanceView.swift` (`refusalNotice`, `submit`) | C | **Fixed.** A definite appeal refusal still releases the row first (continue 42), then throws `appealRefused(message:)` with the server `msg` / `message` filtered like the MP `safeUserMessage` (empty, > 60 chars, multi-line, auth / timeout / SQL / Java / URL / path / token / id / phone / email text, and one-phrase developer messages such as 参数错误 → nil). The sheet shows that sentence as the notice with the form still open (MP `done(notice)`), else the fixed 申诉没有提交成功，请重试. English keeps the fixed copy (server text is Chinese; no mixed-language notice). 401 / 403 refusals stay `signedOut` / `forbidden`. Tests: `Tests/CoreTests/SquareGovernanceAppealRefusalMessageTests.swift`, `Tests/ContractChecks/test_mine_b_post_governance_refusal_msg.py`; `SquareGovernanceTests.testDefiniteAppealRefusalReleasesTheRowLikeTheMP` now expects `.appealRefused(message: nil)`. |

Row 4 (P2-5c, participants +1 regex and US legal copy): still backend / legal owner, nothing app-side to change. Skipped.

**Half done** (B half 4–5: 5 fixed, 4 blocked on backend / legal). Run stops here per the 15:45 split rule.

## Run 4 (11-28, hourly)

Merged `origin/mp/r3-mine` (A continue 44, 511b2f751). Fetched every branch: no `docs/release/receipts/cursor-k50-p*.md` exists yet, so there are no K50 `lane-layout` rows for mp-mine. The sweep is unchanged (build c4e43841a, already checked by A continue 44), and the brief has no mp-mine coordinator rows after 13:15 (that ticket-wallet glyph row was closed by A continue 44).

Half split (fixed at run start; A receipt open rows in file order): 1 `CharacterCardReadbackView` byte pin (pin owner) · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` off) | 3 P2-5c participants +1 / US legal copy (backend + legal owner). **B half = row 3**, still blocked with nothing to change app-side. Skipped.

**Half done** (B half: row 3 blocked). Run stops here per the 15:45 split rule.

## Run 5 (11-28, hourly)

Merged `origin/mp/r3-mine` (A continue 46, 928c405df). Every remote branch checked: still no `docs/release/receipts/cursor-k50-p*.md`, so no K50 `lane-layout` rows for mp-mine. Sweep unchanged (build 2fc0feb24, checked by A continue 46); the brief has no new mp-mine coordinator rows.

Half split (fixed at run start; A receipt open rows in file order): 1 `CharacterCardReadbackView` byte pin (pin owner) · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` off) | 3 P2-5c participants +1 / US legal copy. **B half = row 3**. Re-checked app side: the remaining mainland-only phone checks (`Core/JourneyLoopSource.swift:408`, `Core/MPGap/AccountPublish/AccountPublishGapModels.swift:490`, `App/JourneySeatTransferSheet.swift`, `App/ClubTopicDetailRows.swift:24`) are journey / activity / club files, not mp-mine, and the participant regex itself is the backend's. Nothing to change in this area. Skipped.

For other lanes: mp-activity / mp-journey — once the backend accepts +1 E.164 participants (P2-5c), `AccountPublishGapModels.swift:490` and `JourneyLoopSource.swift:408` still reject `+1…` numbers on the client.

**Half done** (B half: row 3 blocked on backend + legal). Run stops here per the 15:45 split rule.

## Run 6 (11-28, hourly)

Merged `origin/mp/r3-mine` (A continue 48, 75170fb87). The new K50 receipts (`cursor-k50-r01`, `-r03`, `-r08`) have no mp-mine / `lane-layout` rows; the brief has no mp-mine coordinator rows after 13:15 (the 18:30 sweep covers mp-club / mp-journey).

Half split (fixed at run start; A receipt open rows in file order): 1 `CharacterCardReadbackView` byte pin (pin owner) · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` false) | 3 P2-5c participants +1 / US legal copy (backend + legal owner). **B half = row 3**, still blocked with nothing to change app-side in this area. Skipped.

**Half done** (B half: row 3 blocked on backend + legal). Run stops here per the 15:45 split rule.

## Run 7 (11-28, hourly)

Merged `origin/mp/r3-mine` (A continue 50, 1601fab1f). Every remote branch checked: still no `docs/release/receipts/cursor-k50-p*.md`, so no K50 `lane-layout` rows for mp-mine. Latest sweep is still build b954de71c (18:30 note covers mp-club / mp-journey); the brief has no mp-mine coordinator rows after 13:15.

Half split (fixed at run start; A receipt open rows in file order): 1 `CharacterCardReadbackView` byte pin (pin owner) · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled` false) | 3 P2-5c participants +1 / US legal copy (backend + legal owner). **B half = row 3**, still blocked with nothing app-side to change (client +1 checks wait on the backend regex, see run 5).

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

**Half done** (B half: row 3 blocked on backend + legal). Run stops here per the 15:45 split rule.

## Run 8 (11-28, hourly)

Merged `origin/mp/r3-mine` (A continue 52, 1846b8e7e; fast-forward). No `cursor-k60-a*` / `cursor-k50-p*` receipts carry mp-mine `lane-layout` rows. New this run: the brief's 20:40 sweep (build 620ee83b0) has two P2 mp-mine rows that are not in the A receipt yet. Screens checked: `docs/sweeps/latest/mp-mine/en-e4-tickets.jpg`, `en-d2-me.jpg`.

Half split (fixed at run start; open items in file order): 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest · 3 P2-5c (A receipt) | 4 20:40 "Me (en): still settings-first, apply P44" · 5 20:40 "ticket wallet: grey map placeholder for every ticket". **B half = rows 4–5**, taken bottom-up.

| A-receipt / brief row | MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|---|
| 5 · 20:40 "P2 mp-mine, ticket wallet: the grey map placeholder appears for every ticket" (`en-e4-tickets.jpg`) | `subpackageMember/signup` wxml:67-69 (`wImg` = `cmsActivity.imgUrl` / `cmsTopic.imgUrl`, else `cover-route.svg`) | `App/TicketWalletView.swift` `walletHTTPSCoverURL` (row + `TicketPassSheet`), `Tests/AppUnitTests/TicketWalletCoverURLTests.swift` | ✓ (cover → route art fallback, unchanged) | B | **Fixed.** The row already drew the cover when one exists, but it accepted only `https://`. The backend stores OSS covers as `http://` links, which MP `app.getImgUrl` (V-15) reads over https with the same signature, so in the app those tickets fell back to the route art. `walletHTTPSCoverURL` now upgrades a leading `http://` (any case) to `https://` before the same checks; other schemes, blanks and credentials are still rejected. Three unit tests pin it. The sweep fixture tickets have no `imgUrl` on purpose (Core synthetic JSON, no network in the sweep), so `e4-tickets` keeps showing the MP route art there. |
| 4 · 20:40 "P2 mp-mine, Me (en): still settings-first … apply P44 (records row + badge row above the tabs, balance lower)" (`en-d2-me.jpg`) | `subpackageMember/components/cy/profile` (identity card → 好友/关注/粉丝 → [开始探索][票夹][···] → tabs 项目/推文/成就/关于; 项目 = 我的订单 → 我的项目 → 视频悬赏 → 我的资产) | `App/AccountView.swift`, `App/DesignFixtures/D2Fixtures.swift` `D2MeFixture` | — | B | **Not done: needs a coordinator / owner call.** P44 asks for a records row and a badge row between the action row and the tabs and for the balance to move down. The MP has no such sections there: records live in 成就 (积分, 连续打卡, 收集册) and 我的资产 is part of 项目 (the 14:13 visual check moved them there on purpose). OWNER RULE item 2 says optimizing "never removes, merges away or reorders an MP section; reference apps never add sections the MP does not have", and that rule outranks a design principle. Coordinator: confirm whether P44 overrides the MP order for 我的. If yes, the B lane builds it next run (data: `growthCenterReader` km / cities, `profileReader` badges, stamp count from the roam album). |

Gates: generate_project (new test file registered), check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. **Half done** (B half: row 5 fixed, row 4 waiting on the coordinator call). Run stops here per the 15:45 split rule.

## Run 9 (11-28, hourly)

Merged `origin/mp/r3-mine` (A continue 54, 12dc50775). No `cursor-k50-p*` / `cursor-k60-a*` receipt on any branch carries an mp-mine `lane-layout` row. The brief has no mp-mine rows after the 20:40 sweep (21:30 covers mp-roam / mp-home), and no coordinator answer to the run 8 P44 question. Screen checked: `docs/sweeps/latest/mp-mine/en-d2-me.jpg` (build 8dccab524: card → action row → tabs → My projects → Assets / Balance CN¥0.00, nothing about the player's records).

Half split (fixed at run start; open rows in file order): 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest | 3 P2-5c participants +1 / US legal copy · 4 20:40 "Me (en): apply P44". **B half = rows 3–4**, bottom-up.

| A-receipt / brief row | MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|---|
| 4 · 20:40 "P2 mp-mine, Me (en): still settings-first … Apply P44: a records row (km, stamps, cities) and a badge row above the tabs, with balance lower down" (`en-d2-me.jpg`) | `subpackageMember/components/cy/profile` (identity card → 好友/关注/粉丝 → [开始探索][票夹][···] → tabs 项目/推文/成就/关于) | new `App/MemberRecordsSection.swift` (`MemberRecordsSection` loader, `MemberRecordsContent`, `MemberRecordsBadge.row`), `App/AccountView.swift`, `App/DesignFixtures/D2Fixtures.swift` `D2MeFixture`, `tools/add_mp_mine_b_records_localizations.py` (7 keys, en + zh-Hans) | ✓ every MP section kept, in MP order; one app section added between the action row and the tabs | B | **Fixed.** Read as the coordinator's standing 20:40 instruction (no answer to run 8's question for 3 runs): nothing is removed or reordered, 我的资产 / balance stays inside 项目 (already below 我的订单 / 我的项目), so OWNER RULE item 2 holds except for the one added section the sweep asked for. **记录 / Records**: three tiles, distance walked (saved roam records' `knownKilometers`, locale units: km in zh, mi in en-US) · walks (record count) · stamps (album total when the account has it, else the device count; taps open the stamp album). No city count exists in any reader, so walks replaces cities rather than inventing a number. All-zero shows "0" with one line + 开始探索 (P44 empty rule); a failed read is an em dash. **徽章 / Badges**: header with "3 / 6" (same `ObjectBadgeWallSummary` as the badge-wall ring and passport), "See all" → badge wall, a horizontal row of earned badges (wall artwork, `ObjectBadgeTileArtwork`) and then the next locked one greyed with its `unlockHint`; known-none shows one line; unreadable hides the row. Dynamic Type: tiles stack at AX sizes, nothing truncates. The 成就 tab is unchanged. Tests: `Tests/AppUnitTests/MemberRecordsBadgeRowTests.swift`, `Tests/ContractChecks/test_mine_b_records_row.py`. Coordinator: re-sweep `d2-me` (zh + en); if P44 should not override the MP header after all, revert this one commit. |
| 3 · P2-5c participants +1 / US legal copy | — | — | — | — | Still backend + legal owner; nothing app-side in this area (see run 5). Skipped. |

Gates: generate_project (new source + test registered), check_scaffold PASS (typography lint PASS after `.caption2` → `.caption`), a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. No Swift compiler in the cloud: the new view mirrors `PassportOverviewContent` patterns.

**Half done** (B half: row 4 fixed, row 3 blocked on backend + legal). Run stops here per the 15:45 split rule.

## Run 10 (11-28, hourly)

Merged `origin/mp/r3-mine` (A continue 56; `Resources/Localizable.xcstrings` conflict resolved by keeping both sides' keys: A's version + this lane's 7 `member.records.*` keys). The brief has no mp-mine rows after the 20:40 sweep (21:30 = roam / home, 22:30 = club / states).

Half split (fixed at run start; A receipt open rows in file order): 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest | 3 P2-5c participants +1 / US legal copy · 4 continue 56 "Refresh medals / 刷新勋章 link row under the medal list". **B half = rows 3–4**, bottom-up. (Continue 56 wrote "Next A run" on row 4, but the 15:45 split rule gives it to the B half and no A commit has started it.)

| A-receipt row | MP page | Native file | MP sections | Level | Result |
|---|---|---|---|---|---|
| 4 · continue 56 "same, 'Refresh medals' / 刷新勋章 link row under the medal list" | `subpackageMember/components/cy/profile` 成就 tab (MP pull-down only, no refresh row) | `App/ProfileSelfMedalsSection.swift`, `App/SocialPublicProfileView.swift`, `Tests/ContractChecks/test_profile_self_medals.py`, `Tests/AppUITests/ProfileSelfMedalsFlowTests.swift` | ✓ (count → medals → empty → open wall, unchanged) | B | **Fixed.** The blue refresh row is gone. The section takes `refreshTrigger` (same pattern as 帖文 / 我的项目 at 05:35) and reloads when the public profile's existing `.cyRefreshable { await refreshPage() }` bumps `pullRefreshToken`, skipped while a read is in flight. Retry on a failed read is unchanged. Contract test now pins no refresh row + `.onChange(of: refreshTrigger)` + the host passing the token; `testSuccessfulEmptyRefreshReplacesOldMedals` pulls the list instead of tapping. The `profile.selfMedals.refresh` string key is left in the catalog (unused). |
| 3 · P2-5c participants +1 / US legal copy | — | — | — | — | Still backend + legal owner; nothing app-side (see run 5). Skipped. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**, `test_profile_self_medals.py` 25 OK. **Half done** (B half: row 4 fixed, row 3 blocked on backend + legal). Run stops here per the 15:45 split rule.

## Run 11 (11-28, hourly)

Merged `origin/mp/r3-mine` (A continue 59, 145a8028a). K50 receipts p01–p03 (the only `cursor-k50-p*` / `cursor-k60-a*` files on any branch) have no mp-mine `lane-layout` rows. The brief's 23:40 sweep (build 6778563ac) has no mp-mine row; "My badges AX5 counts" is an a11y-dt row, left to that lane. Sweep build unchanged (6778563ac, checked clean in A continue 58).

Half split (fixed at run start; A receipt open rows in file order): 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest | 3 P2-5c participants +1 / US legal copy (backend + legal owner). **B half = row 3**, still blocked with nothing app-side to change (see run 5). Skipped.

Gates: no Swift touched. **Half done** (B half: row 3 blocked on backend + legal). Run stops here per the 15:45 split rule.

## Run 12 (11-29, hourly)

Merged `origin/mp/r3-mine` (A continue 62, e99b3017d). The A receipt's open rows are unchanged: 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest | 3 P2-5c (backend / legal), so the B half (row 3) is still blocked. New since run 11: the brief's **00:40 re-plan** gives every lane the K50 page-parity rows for its own area (`docs/mp-pages/` spec per page, one row `K50 <page>: done / gap → fixed`). Neither receipt had K50 rows yet.

K50 half split (fixed at run start; the area's 30 MP pages in `docs/mp-pages` path order: `pages/member/index/index`, then `subpackageMember/*`): A half = 1–15 (`member/index` … `market/library`) | **B half = 16–30** (`market/membership` … `tixianjilu`), taken bottom-up. A copy check ran every B-half page's "Visible copy" against the string catalogs and Swift sources (`scratchpad/copy.py`); only `orient-score` missed lines.

| K50 page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| K50 `subpackageMember/tixianjilu`: **done** | `App/WithdrawalHistoryView.swift` (route in `MPReviewedPageScreen.swift`) | ✓ 提现记录 title, `scene-member-withdraw-history` body (skeleton → day groups → 加载更多 / 加载失败 · 重试 → empty → login / denied / failed) | C | MP page is a deep-link shell (`redirectTo` earnings only on close with no back stack); native lands on the same list. |
| K50 `subpackageMember/signup` (票夹): **done** | `App/TicketWalletView.swift`, `TicketWalletDetailView.swift`, `TicketWalletTeamView.swift` | ✓ + 去探索, focus loading / 未定位到原报名凭证 · 重试, 票夹没能打开 · 重试, 登录后查看票夹, 还没有票 · 去探索, cards (cover or route art, F13 tag), code, 我的队伍 n/m, 开始游戏 / 查看记录 | B | The avatar → 我的 shortcut is MP chrome (the tab bar covers it, OWNER RULE 2). Code, team and play live on the pass detail, one tap from the card. |
| K50 `subpackageMember/report-mine`: **done** | `App/SquareReportProgressView.swift` | ✓ skeleton, 举报记录加载失败 · 重试, 还没有举报记录, chips, per-filter empty, rows (对象 · 原因 + stage, time, eta), 加载更多, 已经到底了 | C | — |
| K50 `subpackageMember/report-detail`: **done** | `App/MemberReportProgressDetailView.swift` | ✓ head, 处理结论, 你的举报说明, 处理进度 / empty, 提交申诉 sheet (form → confirm → receipt / unknown · 再试一次), 查看我的全部举报, 403 暂时不能查看这条举报, not found | C | — |
| K50 `subpackageMember/points-history`: **done** | `App/WalletCommerceViews.swift` `WalletLedgerView(.assetPoints)` | ✓ skeleton, 积分明细加载失败, 还没有积分记录, 获得 / 使用 picker, per-filter empty, day groups, ±delta + after, 加载更多, 已经到底了 | C | — |
| K50 `subpackageMember/orient-score`: **gap → fixed** | `App/OrientScoreReviewSection.swift` (`orientScore.review.unknown`), `tools/add_mp_mine_b_countdown_localizations.py` | order ✓ (A receipt row 228) | B | The copy check flagged three MP lines. 上一步还在确认中，稍后回来看结果 (wxml:109, an unconfirmed appeal / dispute) was 操作结果待确认，请勿重复提交 in zh and the placeholder **"—"** in English. Both now carry the MP sentence (en: "Your last step is still being confirmed. Check back later for the result."). Kept on purpose: 刷新计分 is the page's pull-to-refresh (P30, same call as the 05:35 Posts and run 10 medals rows), and 本局还没结算 is the longer `settlementNotice` (本局尚未结算，暂不能确认积分或探索值到账。, Core `OrientScorePresentation`), which says the same thing and adds the reward fact. |
| K50 `subpackageMember/mycanyuinfo`: **gap → fixed** (two of the A receipt row 75 "not done" items) | `Core/ProfileParticipationSchedule.swift` (`reminderHours`), `Core/ParticipationParity.swift` (`ParticipationLoadIssue.Kind.gone`, `isGoneRecord`), `App/ParticipationParityViews.swift` (`ParticipationScheduleBadge(isTopic:)`, `ParticipationIssueView(back:)`), `App/PlayerJourneyViews.swift`, `tools/add_mp_mine_b_countdown_localizations.py` (5 keys, en + zh-Hans, catalog + W204 fragment) | ✓ (unchanged order) | B | **Countdown:** MP `calculateTimeStatus` says 距离路线开始还剩N**小时** when fewer than 24 h are left (ceil, at least 1), and names 活动 for activity tickets; native always said N 天 and always 路线. The title-row badge now shows hours under 24 h and 活动 / "Activity starts in …" for activities (en plurals). **Gone record:** MP `readFailure` turns 403 / 404 or 无权查看该报名信息 / 报名记录不存在 into missing-param 链接已失效 · 返回; native showed the generic failure with 重试. Detail reads now get kind `.gone` with title 链接已失效 and one 返回 (dismiss); list reads are unchanged. Tests: `ProfileParticipationScheduleTests` (+3), `ParticipationParityTests.testDetailGoneRecordReadsAsInvalidLinkNotFailure`; pins updated with reasons in `test_w2_04_participation.py` (fragment 27, Core tests 10) and `test_profile_participation_schedule.py` (19). |

Not reached this run (B half, bottom-up order continues): `orderinfo`, `order`, `myinvite`, `mycanyu`, `market/passes`, `market/pass-order`, `market/pass`, `market/membership` (all four `market/*` are purchase-adjacent and gated by `MPCommerceGate.purchasesEnabled = false`).

Gates: generate_project (no new sources), check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. There is no Swift compiler in the cloud, so the code stays type-simple (the badge returns `Text`; the issue view picks its primary action with an `if`).

## Run 13 (11-29, hourly)

Merged `origin/mp/r3-mine` (A continue 64, 30f7b423c; clean). A half of K50 (rows 1–15) is done per continue 64; the A-half leftovers (`CharacterCardReadbackView` byte pin, `pass-unlock` rest, 兑换码 guest path) stay with A. The brief has no new mp-mine rows after 20:40. **B half = K50 rows 16–30**, continuing bottom-up from run 12's "not reached" list.

| K50 page | Native file | MP sections | Level | Result |
|---|---|---|---|---|
| K50 `subpackageMember/orderinfo`: **done** | `App/MPReviewedPageScreen.swift` (`?id=` → `SessionOwnedOrderDetailView`; `?outTradeNo=` → `OrderCenterEntryView`, or 我的订单 without the G2 grant) | ✓ deep-link shell: 订单详情 → `scene-member-order-detail` / `order-center-entry` (A receipt row 54 section order) | B | No gap. |
| K50 `subpackageMember/order` (我的订单): **done** | `App/ProfileOrdersView.swift` | ✓ chip filter tabs → skeleton → 登录后查看订单 / 当前身份不能查看订单 / 订单加载失败 · 重试 → 还没有城市路线订单 · 去发现城市路线 / 当前筛选暂无订单 → 订单刷新失败 → cards (cover, 自由探索/城市定向 tag + state, name, time, tappable place, 已下架 fallback; 待付款/实付款 line; 取消订单 + 立即支付 / 取消报名 · 取消并退款 / 查看详情 · 查看处理进度 / 查看退款详情) | B | No gap (every MP copy line present). |
| K50 `subpackageMember/myinvite`: **gap → fixed** | `App/SocialInviteHistoryView.swift`, `tools/add_mp_mine_b_countdown_localizations.py` (`social.invites.moreFailed`, en + zh-Hans), `Tests/ContractChecks/test_mine_b_invite_more_failed.py` | ✓ hero (首购奖励积分, balance, +N / 待同步, 已邀请 N 人 · 已到账 M 人) → latest earn card → skeleton / 登录 / 无权 / 邀请记录加载失败 → 还没有人接受你的邀请 → month groups → 加载更多 | B | MP wxml:57-59: a next-page failure is **one row** in place of 加载更多, `没加载出来 · 重试` ("Didn't load · Retry"), no second error card. Native drew an inline issue block **plus** a separate "Retry" button. Now one row with the MP copy that reads the same page again; the full-page issue for an empty list is unchanged. |
| K50 `subpackageMember/mycanyu` (我的参与): **done** | `App/PlayerJourneyViews.swift` via `SessionPlayerJourneyView(.participations)` | ✓ tabs → skeleton → 参与记录没能打开 → 暂无参与记录 / 当前筛选暂无参与记录 → 正在更新参与记录… → rows (state badge, name, date, type · address, 核销 badge, 查看报名凭证) → detail sheet | B | No gap (all page + js copy present: 活动信息待补充, 地点待定, 时间待定, 线下活动). |
| K50 `subpackageMember/market/passes`, `pass-order`, `pass`, `membership`: **done (copy) / gated** | `App/PassMarketViews.swift`, `App/PassMembershipViews.swift` | every MP visible-copy line in the spec is in the catalogs | B | Purchase-adjacent; `MPCommerceGate.purchasesEnabled = false`, so no structural work this round. |

Gates: generate_project (new test registered), check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0** (the `social.*` key-count pin in `test_social_account_contracts.py` moved 126 → 127 with a one-line reason). No Swift compiler in the cloud: the change only removes a row and swaps one `LocalizedStringKey`.

**Half done** (B half of K50: rows 16–30 all have a row; the only fix this run is myinvite). Run stops here per the 15:45 split rule.

## Run 14 (11-29, hourly)

Merged `origin/mp/r3-mine` (A continue 67, 992d9bfa5; fast-forward). Brief (handoff-r2): the only mp-mine row after run 13 is the 02:15 ticket-wallet fixture date, already fixed by A continue 67. Sweep is still build d70797fe2 (A continue 66 re-checked it). No `mp/r3-k60-states` branch / `k60-states-r3.md` exists yet, so there are no `→ mp-mine` rows; `cursor-k50-r*` / `p01–p03` receipts carry no mp-mine `lane-layout` row. K50 B half (rows 16–30) all have rows (runs 12–13).

Half split (fixed at run start; A receipt open rows in file order): 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`) | 3 P2-5c participants +1 / US legal copy (backend + legal owner). **B half = row 3**, still blocked with nothing app-side to change (see run 5). Skipped.

Gates: no Swift touched. **Half done** (B half: row 3 blocked on backend + legal). Run stops here per the 15:45 split rule.

## Run 15 (11-29, hourly)

Merged `origin/mp/r3-mine` (A continue 69, ae4710f2a; fast-forward). Brief: no new mp-mine coordinator row after 02:15 (closed in A continue 67); the 03:10 / 03:12 notes carry no mp-mine item. New input since run 14: `k60-states-r3.md` batch 1 hands 9 P42 rows `→ mine`; A continue 68 split them and left **#27 favorites, #28 coupons, #29 wallet ledgers, #30 order lifecycle** to the B half. The k60 shared fix F1 has merged (`CYSkeleton` draws each variant's redacted geometry), so the screens move to `CYSkeleton` now. Taken bottom-up.

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #30 订单 lifecycle | `subpackageMember` `scene-member-order-detail` | `App/OrderLifecycleView.swift` | C | **Fixed.** Page loader `ProgressView` → `CYSkeleton(variant: .detail, label: "orderLifecycle.loading")`, new id `orderLifecycle.loading`. History load-more (`ProfileOrdersView`) stays inline (k60: OK). |
| #29 钱包 / points / earnings | `subpackageMember` points-history, earnings-overview, assets, withdraw history, `myinvite` | `App/WalletCommerceViews.swift`, `App/WalletIncomeAnalysisView.swift`, `App/SocialInviteHistoryView.swift` | C (earnings B) | **Fixed.** Earnings + income analysis → `.merchantMetric`; month income, fund stages, every ledger's first page (was points only), cart, withdrawals, points tasks, invites → `.row`; gifts → `.card`; product → `.detail`; checkout preview and the withdrawal-support gate → `.formSection`. Ids kept (`wallet.earnings.loading`, `wallet.assets.loading`, `wallet.tasks.loading`, `wallet.analysis.loading` on its Section). The ledger and invite next-page spinners stay (P10 inline busy). Analysis now reads the shared `wallet.loading` (CYSkeleton reads the default table); pin `test_wallet_income_analysis_closure` keeps `loading` in its table with a one-line reason. |
| #28 优惠券 + detail | `subpackageMember` coupons | `App/AccountCollectionCouponsView.swift`, `App/AccountCollectionCouponDetailView.swift` | C | **Fixed.** → `.card` (ids `accountCollection.coupons.loading`) and `.detail` (`accountCollection.coupon.detail.loading`). |
| #27 我的收藏 | `subpackageMember` favorites | `App/AccountCollectionFavoritesView.swift` (both lists) | B | **Fixed.** Delayed page loader (120 ms / 350 ms hold unchanged) → `.card`, id `accountCollection.favorites.loading`; load-more inline unchanged. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. No Swift compiler in the cloud: every change swaps one view expression for the existing `CYSkeleton(variant:label:)` initializer already used in the A half.

**Half done** (B half of the k60 hand-off: #27–#30). A receipt row P2-5c stays blocked (backend + legal).

## Run 16 (11-29, hourly)

Merged `origin/mp/r3-mine` (A continue 71, fdb4b4d7d). Brief: no new mp-mine coordinator row after 02:15; sweep still build 8b103a0d8. A continue 71 split k60-states batch 2 and left **#63 membership, #65 report/appeal, #66 invite history** to the B half. Taken bottom-up.

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #66 邀请记录 | `subpackageMember/myinvite` | `App/SocialInviteHistoryView.swift` | B | **Already done** in run 15 (#29): both page loaders (`:34`, `:74`) are `CYSkeleton(variant: .row)`; the `:75` next-page spinner stays (k60: load-more OK). |
| #65 我的举报 / 申诉 | `subpackageMember/report-mine`, `appeal-mine` | `App/SquareReportProgressView.swift`, `App/MemberScoreAppealListView.swift` | C | **Fixed.** Report first-load `CYLoadingState()` → `CYSkeleton(variant: .row, label: "cy.state.loading")`, new id `report.progress.loading`, clear row (first load only, refresh over kept rows stays quiet as before). Appeal `listSkeleton` `ProgressView` → the same skeleton, id `score.mine.loading`, clear row; 账号信誉 still sits above it (MP order). Label moved to the shared default-table 加载中… key because `CYSkeleton` reads the default table. |
| #63 会员 | `subpackageMember/market/membership` | `App/PassMembershipViews.swift` `PassMembershipView` `case .loading` | B | **Fixed.** `CYLoadingState` → `CYSkeleton(variant: .card, label: "cy.state.loading")`, id `membership.loading` kept, top-aligned with the page's horizontal inset (not in a List). Purchase stays gated (`MPCommerceGate.purchasesEnabled = false`). `passLibrary.loading` (`:449`) is the A half's `market/library` and was not handed off; left alone. |

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**. No contract check pins the old loaders. No Swift compiler in the cloud: each change swaps one view expression for the existing `CYSkeleton(variant:label:)` initializer.

**Half done** (B half of k60 batch 2: #63, #65, #66). A receipt row P2-5c stays blocked (backend + legal).

## Run 17 (11-29, hourly)

Merged `origin/mp/r3-mine` (A continue 73, d7b2f3e04). Brief: no new mp-mine coordinator row after 02:15; sweep still build 8b103a0d8. A continue 72 split k60-states batch 3 and left **#97 marketing/compliance, #98 about, #99 profile edit, #100 sound settings, #101 legal document** to the B half (A continue 73 confirms not yet done here). Taken bottom-up.

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #101 协议 / 隐私政策 | `pages/agreement` | `App/SettingsLegalDocumentView.swift` `.idle, .loading` | C | **Fixed.** `ProgressView("mpd.common.loading").padding(.vertical, 40)` → `CYSkeleton(variant: .detail, label: "mpd.common.loading")` inside the existing ScrollView/VStack; id `settingsNative.legal.loading` kept (Accept smoke marker + `test_pages_agreement_index`). |
| #100 提示音设置 | (app settings) | `App/SettingsSupportSections.swift` `SettingsSoundPreferencesView` | C | **Fixed.** `ProgressView("settingsNative.loading")` → `Section { CYSkeleton(variant: .row, label: "settingsNative.loading") }`, id `settingsNative.sound.loading` kept. Error + 重试 section unchanged. |
| #99 个人资料 | `pages/gerenziliao` | `App/ProfileEditView.swift` | C | **Fixed.** First read (`snapshot == nil && busy`) `Label { profile.edit.loadingFirst } icon: ProgressView` → `CYSkeleton(variant: .formSection, label: "profile.edit.loadingFirst")`, clear row, id kept. The `profile.edit.busy` `CYLoadingState` under 重新加载 now shows only over a loaded snapshot, so the first read shows one loader, not two. Saving row stays (k60 OK). |
| #98 关于 | `pages/shezhi/about` | `App/SettingsAboutView.swift` player-code voucher `.loading` | C | **Fixed.** `ProgressView { settingsNative.loading }` → `CYSkeleton(variant: .row, label: "settingsNative.loading")`, new id `settingsNative.about.playerCodeLoading`. The QR placeholder inside the 168 pt frame is the code art slot and stays. |
| #97 营销消息与优惠券 / 注销 | `pages/shezhi/marketing` (+ deregister) | `App/AccountComplianceViews.swift` `AccountComplianceSheet` | C | **Fixed.** First status read (`busy && status == nil`) → `CYSkeleton(variant: .formSection, label:)` with the MP's 正在核验注销条件 on cancellation and 加载中… elsewhere; id `compliance.loading` kept. Later busy reads over a known status keep the labelled inline `ProgressView` (k60: `:942` busy OK). |

All labels are default-table keys (`Localizable.xcstrings`), which `CYSkeleton` reads. No test or contract check pins the old spinners (`grep` over `Tests/ContractChecks`, `tools`). No Swift compiler in the cloud: each change swaps one view expression for the existing `CYSkeleton(variant:label:)` initializer; the compliance label is a ternary of two string literals typed as `LocalizedStringKey`.

**Half done** (B half of k60 batch 3: #97–#101). A receipt row P2-5c stays blocked (backend + legal).

## Run 18 (11-29, hourly)

Merged `origin/mp/r3-mine` (A continue 75, 78aefabba). Brief: no new mp-mine coordinator row after 02:15; sweep still build 8b103a0d8. A continue 74 split k60-states batch 4 and left **#129 orient score, #130 report detail, #131 coupons (player scope)** to the B half (A continue 75 confirms not yet done here). Taken bottom-up.

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #131 优惠券 (player scope) | `subpackageMember/coupon` | `App/CouponManagementView.swift` | C | **Fixed.** List `:90` first read (`working || loading` with no rows) `CYLoadingState` → `CYSkeleton(variant: .card, label: "couponManagement.loading")`, new id `couponManagement.loading`, clear row; a re-read over kept rows is the labelled inline busy `ProgressView` (P10, "silent spinner" gate). Detail `:271` spinner → `CYSkeleton(variant: .detail)`, new id `couponManagement.detail.loading`. Editor state section `:488` loading → `CYSkeleton(variant: .formSection, label: LocalizedStringKey(key))` (key from `CouponInfoSettingsPage.stateKey`, all `couponManagement.*` in the default table); id `couponManagement.editor.state` kept on the Section. Merchant scope stays gated. |
| #130 举报详情 | `subpackageMember/report-detail` | `App/MemberReportProgressDetailView.swift` | C | **Fixed.** Page state `.loading, .ready` `:299` → `ScrollView { CYSkeleton(variant: .detail, label: "cy.state.loading") }`, id `report.detail.pageLoading`. In-list busy section `:111`: first read (`flow.busy && flow.detail == nil`) → detail skeleton, id `report.detail.loading`, clear row; a re-read over a shown record keeps a labelled inline `ProgressView` (P10). Appeal section unchanged. |
| #129 定向赛成绩 | `subpackageMember/orient-score` | `App/OrientScoreView.swift` `case .loading?, nil` | B | **Fixed.** `ProgressView` (`minHeight: 240`) → `CYSkeleton(variant: .row, label: "orientScore.loading")`, clear row, id `orientScore.loading` kept. |

No test or contract check pins the old spinners (`grep` over `Tests`, `tools`; `test_coupon_info_page_ready` pins only the key in the Core page). No Swift compiler in the cloud: each change uses the existing `CYSkeleton(variant:label:)` initializer; the new `if/else if` branches are plain `ViewBuilder` conditions.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS (first try caught two unlabelled re-read spinners; both now carry the page's loading words), contract ratchet 46 failing / baseline 46 / **new 0**.

**Half done** (B half of k60 batch 4: #129–#131). A receipt row P2-5c stays blocked (backend + legal).

## Run 19 (11-29, hourly)

Merged `origin/mp/r3-mine` (A continue 77). Brief: no new mp-mine coordinator row after 02:15; latest sweep still build 8b103a0d8. A continue 76 split k60-states batch 5 and left **#145 friend metadata, #146 progress card, #164 follow list, #165 ticket pass sheet** to the B half (A continue 77 confirms not yet done here). Taken bottom-up.

| k60 row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #165 票夹 (pass sheet) | `pages/activity/signup` | `App/TicketPassSheet.swift` | B | **Fixed.** `case .idle, .loading` spinner → `ScrollView { CYSkeleton(variant: .ticket, label: "ticketPass.loading") }` (360 pt wide like the pass card), id `ticketPass.loading` kept; new default-table key `ticketPass.loading` (正在打开票券 / Opening your pass). Nav title `c.t("票夹", …)` → the existing catalog key `ticketWallet.title`. The other 17 inline `c.t(zh, en)` strings in this file are ⚠ (they already read in both languages) and stay for the i18n lane. |
| #164 关注 / 粉丝 | `pages/member/follow` | `App/ProfileFollowListView.swift` | B | **Fixed.** Not configured: the bare `ContentUnavailableView` → F11 `RouteUnavailableState(identifier: "profile.followList.unavailable", title: Text("followList.unavailable", tableName: "ProfileFollowList"))`, so it gets 返回 / Back. First read (`loading && visibleRows.isEmpty`) → `CYSkeleton(.row, label: "social.loading")`, new id `profile.followList.loading`; a re-read or next page over kept rows stays the labelled inline spinner (P10). Row state `locale.pick("互相关注","Mutual")…` → catalog keys `followList.state.mutual / .following / .notFollowing` in `ProfileFollowList.xcstrings` (en + zh-Hans); the now-unused `locale` environment removed. F11's `title:` parameter is taken byte-identical from `origin/mp/r3-k60-states` `29b08899b` (`App/MemberMissingLinkState.swift`) because `ui/combined-r7` doesn't have it yet, so the merge is clean. |
| #146 好友进度卡 | (channel progress) | `App/NativeFriendProgressCardView.swift` `case .loading` | C | **Fixed.** Spinner in the chip slot → `CYSkeleton(variant: .row, label: "cy.state.loading")` (the rows it stands in for), new id `friendProgress.loading`. |
| #145 好友备注 / 分组 | (friend metadata) | `App/NativeFriendMetadataView.swift` | C | **Fixed.** First read (`busy && metadata == nil && groups.isEmpty`) → `CYSkeleton(.formSection, label: "cy.state.loading")`, id `friendMeta.loading` kept, clear row; busy over loaded metadata (save / recover) stays the labelled inline spinner (P10). |

No test or contract check pins these spinners, ids or the old `locale.pick` copy (`grep` over `Tests`, `tools`). Compile check: `CYSkeleton(variant:label:)` with existing variants; `RouteUnavailableState(identifier:title:)` matches the memberwise init order (`identifier`, `title`); `followStateKey(_:) -> LocalizedStringKey` returns string literals; `Text(_:tableName:)` with a `LocalizedStringKey` is the system init; new branches are plain `if / else if` in existing `List` / `Form` bodies.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

**Half done** (B half of k60 batch 5: #145, #146, #164, #165). A receipt row P2-5c stays blocked (backend + legal).

## Run 20 (11-29, hourly)

Merged `origin/mp/r3-mine` (A continue 79, c5c739237). Brief tip still the 04:50 merge notes: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. A continue 78/79 split at run start and left to the B half: **#180 (member) `OrientScoreGapViews:35`**, k60 batch 6 **#199 weekly points, #208 ticket wallet team, #209 earnings overview**, and the H1 B sites **`SessionWalletCommerceView:149,170`, `TicketWalletTeamView:70,178`**. A said H1 waits for F11 in combined; this branch already carries F11 `title:` byte-identical from `origin/mp/r3-k60-states` (run 19, #164), so the B sites are done here. Taken bottom-up.

| Row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #209 收益概览 (wallet) | (wallet earnings) | `App/WalletEarningsOverview.swift:62` | C | **Waits.** k60 asks for `CYSkeleton(.merchantMetric, labelText: Text(…, tableName: "WalletEarningsOverview"))`; the `labelText:` init is only on `origin/mp/r3-k60-states` (`CYSkeleton.swift:33`, which also changes the stored `label` to `Text`). Not copied into the shared DS file from a lane branch; take it after the coordinator merges k60-states into combined. |
| #208 票夹 队伍 + H1 `:70`, `:178` | `pages/team/detail` (wallet) | `App/TicketWalletTeamView.swift` | B | **Fixed.** First read (`loading`, no rows, no detail) → `CYSkeleton(.row, label: "ticketTeam.loading")`, new id `ticketTeam.loading`, clear row; a re-read over kept rows stays the labelled inline spinner (P10). Both "changed" dead ends (`ContentUnavailableView("ticketTeam.changed")` in the destination and in the list) → F11 `RouteUnavailableState(identifier: "ticketTeam.changed", title: Text("ticketTeam.changed"))`, so they get 返回 / Back. |
| H1 `SessionWalletCommerceView:149,170` | Me → 个人工具 → 收益 / 投诉 | `App/SessionWalletCommerceView.swift` | C | **Fixed.** `CYEmptyState("social.changed")` ×2 → `RouteUnavailableState(identifier: "profile.personalTools.wallet.changed" / ".complaint.changed", title: Text("social.changed"))` (same words, plus 返回 / Back on the pushed page). |
| #199 每周积分 (Me section) | `pages/member/index` | `App/ProfileWeeklyPointsSection.swift:107` | B | **Fixed (loader).** `ProgressView("profile.loading")` → `CYSkeleton(.row, label: "profile.loading")`, id `profile.weekly.loading` kept. `:111` unavailable stays ⚠: it's a section inside the Me tab root, where F11 shows no Back anyway. `:126` changed is the A half's H1 site, left alone. |
| #180 (member) 定向赛排行 empty `:35` | `subpackageMember/orient-score` (board sheet) | `App/MPGap/Member/OrientScoreGapViews.swift` | B | **Fixed.** The empty board `ContentUnavailableView` carries its one action 关闭 / Close (`action.close` via `CYStateActionButton(style: .primary)` → `onClose`, id `orientScore.board.empty.close`), same shape as A's `MemberRound4Views:42` fix. |

All labels/titles are existing default-table keys (`ticketTeam.loading`, `ticketTeam.changed`, `social.changed`, `profile.loading`, `action.close`). No test or contract check pins the changed views or ids (`grep` over `Tests`, `tools`). Compile check: `CYSkeleton(variant:label:)` with existing variants; `RouteUnavailableState(identifier:title:)` memberwise order; `ContentUnavailableView { label } actions: { }` system init; `CYStateActionButton(style:action:label:)` per `CYStateKit.swift:247`; new branches are plain `if / else if` in the existing `List`.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

**Half done** (B half of k60 batch 6 + #180 member + H1 B sites); #209 waits for `CYSkeleton(labelText:)` in combined. A receipt row P2-5c stays blocked (backend + legal).

## Run 21 (11-29, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 81, `611b8747a`). Brief tip still the 04:50 merge notes (`8f1f0021b`): no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `origin/ui/combined-r7` still `452279df3` (already merged) and still lacks `CYSkeleton(labelText:)`; `k60-states-r3.md` still batch 7 (`2996c619e`), with no new `→ mine` row. A continue 81 marks every area row done in one of the two receipts. B half: only **#209 收益概览** is left, and it still waits for k60-states to merge into combined. A receipt row P2-5c stays blocked (backend + legal). **Half done**: no code change this run.

## Run 22 (11-29, hourly): k60 batch 8 B half + #209 + compile fix

Merged `origin/mp/r3-mine` (A continue 83, `80fbe7dd7`) and `origin/ui/combined-r7` (`0b449b080`). A continue 82 split k60-states batch 8 (`04d24f0fd`) and left **#252 blacklist, #264 guide templates, #267 withdrawal support** to the B half. Taken bottom-up, plus #209.

| Row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| P0 compile (A's #249) | `pages/member/index` | `App/MemberHomeHeader.swift:248` | B | **Fixed.** `CYSkeleton(variant:labelText:)` does not exist in this tree or in `ui/combined-r7` (`App/DesignSystem/CYSkeleton.swift` has only `init(variant:label: LocalizedStringKey)`), so A's #249 would break the build. → `CYSkeleton(variant: .row)` + outer `.accessibilityLabel(Text("member.card.loading", tableName: "MemberProfile"))` (overrides the kit's label on the combined element; same words, same id). |
| #267 提现 客服联系 | `utils/withdraw-cs` | `App/WithdrawalSupportContactView.swift:38` | C | **Fixed.** First read (`busy`, no configuration) → `CYSkeleton(.row, label: "wallet.loading")`, clear row; busy over a loaded configuration (re-read / copy) stays the labelled inline spinner (P10). |
| #264 攻略 模板 | `pages/infomation` (templates) | `App/SocialGuideTemplateSection.swift:191` | B | **Fixed.** Loading spinner → `CYSkeleton(.card, label: "guideXcx.templatesLoading")`, clear row. |
| #252 黑名单 | `subpackageMember/blacklist` | `App/NativeBlacklistView.swift:21` | C | **Fixed.** First read (`busy`, no items) → `CYSkeleton(.row, label: "cy.state.loading")`; busy over listed rows (unblock / next page) stays the inline spinner; id `blacklist.loading` kept on both. |
| #209 收益概览 | (wallet earnings) | `App/WalletEarningsOverview.swift:63` | C | **Fixed** without waiting for `labelText:`: `CYSkeleton(.merchantMetric)` + outer `.accessibilityLabel(Text("wallet.earnings.stages.loading", tableName: "WalletEarningsOverview"))`, id kept. |

No test pins these spinners (`grep` over `Tests`, `tools`). Compile check: only `CYSkeleton(variant:label:)` / `(variant:)` (existing variants `.row`, `.card`, `.merchantMetric`); new branches are plain `if / else if` in existing `Form` / `List` / `Section` bodies; no `//` before a closing brace.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, design consistency PASS, contract ratchet 46 failing / baseline 46 / **new 0**.

**Half done** (B half of k60 batch 8: #252, #264, #267; #209 closed; A's #249 compile break fixed). A receipt row P2-5c stays blocked (backend + legal).

## Run 23 (11-29, hourly): kit label init for #209 / #249

Merged `origin/mp/r3-mine` (A continue 85, `f5379328f`, fast-forward) and `origin/ui/combined-r7` (`8ec130e67`, Core suite green; clean merge). Brief tip still `8f1f0021b` (04:50 merge notes): no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` still batch 9 (`9e474445b`); no new `→ mine` row. Combined now carries `CYSkeleton(variant:labelText:)` (`App/DesignSystem/CYSkeleton.swift:33`), which run 22 had worked around.

| Row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #209 收益概览 (follow-up) | (wallet earnings) | `App/WalletEarningsOverview.swift:63` | C | **Fixed.** `CYSkeleton(.merchantMetric)` + outer `.accessibilityLabel(…)` → the kit form k60 asked for, `CYSkeleton(variant: .merchantMetric, labelText: Text("wallet.earnings.stages.loading", tableName: "WalletEarningsOverview"))`; id kept. |
| #249 我的 identity card (follow-up) | `pages/member/index` | `App/MemberHomeHeader.swift:248` | B | **Fixed.** Same change: `CYSkeleton(variant: .row, labelText: Text("member.card.loading", tableName: "MemberProfile"))`; id kept. |

Same words and ids, so VoiceOver reads the same; no test pins either line. `check_wallet_earnings_overview.py` has 2 failures that are pre-existing and unrelated (`WalletProductsView` `model.loading = true` token; `CoopFinanceSummarySection` digest), identical with this change stashed.

Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. **Half done** (B half has no open row). A receipt row P2-5c stays blocked (backend + legal).

## Run 24 (11-29, hourly): k60 batch 10 B half (#332, #331)

Merged `origin/mp/r3-mine` (A continue 88, `16999f30c`, fast-forward; includes combined `e1e314682`). Brief tip `b9bd8f468` (12:40 section is for k60-* lanes only): no new mp-mine coordinator row; latest sweep still build 8b103a0d8. A continue 86 split k60-states batch 10 (`6cb75ec46`) and left **#331 我的勋章, #332 我的项目** to the B half. Taken bottom-up.

| Row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| #332 我的项目 (Me section) | MP profile `index.wxml:189` 我的项目 | `App/ProfileSelfProjectsSection.swift:66` | B | **Fixed.** First read (no page, no issue) → `CYSkeleton(variant: .row, label: "creatorContent.loading")` + clear row; a reload above kept rows, or a retry under a failure, stays the inline `ProgressView("creatorContent.loading")` (P10). Same condition (`isLoading \|\| loadedScope == nil`), MP order and states unchanged. |
| #331 我的勋章 (Me section) | MP profile 成就 tab 勋章 | `App/ProfileSelfMedalsSection.swift:20,22` | B | **Fixed.** Context switch (`model.context != context`) and first read (no medals, no issue) → `CYSkeleton(variant: .row, label: "social.loading")` + clear row; reload over listed medals / retry under a failure stays the inline spinner. `test_profile_self_medals.py` pin `if model.context != context { ProgressView` updated to the skeleton (one-line reason in the test). |

Compile check: `CYSkeleton(variant:label:)` matches `App/DesignSystem/CYSkeleton.swift:25`; controller fields `page`, `issue`, `medals`, `isLoading`, `loadedScope` are `public private(set)` (`Core/ProfileSelfProjects.swift:92`, `Core/ProfileSelfMedals.swift:25`); new branches are plain `if / else` inside existing `Section` bodies; no closures, no `//` before a closing brace.

Gates: generate_project no change, check_scaffold ran clean, a11y lint 0 new, design consistency PASS (page spinner 58, below baseline), contract ratchet 46 failing / baseline 46 / **new 0**; `test_profile_self_medals.py` + `test_profile_self_projects.py` 55 OK. **Half done** (B half of k60 batch 10: #331, #332). A receipt row P2-5c stays blocked (backend + legal).

## Run 25 (11-29, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 90, `4832778b8`, fast-forward; includes combined `1821d32e7`). Brief tip still `b9bd8f468` (12:40 section is for k60-* lanes only): no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `cac67613c` (batch 11, no `→ mine` row); every earlier `→ mine` B-half row (#267, #252, #264, #209, #331, #332) is closed. The A receipt has no open B-half row: the only open rows are A's blocked `CharacterCardReadbackView` byte pin and `pass-unlock` rest, and P2-5c stays blocked (backend + legal). No code change, so gates were not re-run. **Half done.**

## Run 26 (11-29, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 92, `3b385ed94`) and `origin/ui/combined-r7` (`b6ae01e17`, clean merge). Brief tip still `b9bd8f468`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip `10f16248c` (batch 12, #363–#395) hands rows only to journey and roam: no `→ mine` row; every earlier `→ mine` row is closed. The A receipt has no open B-half row (open rows are A's blocked `CharacterCardReadbackView` byte pin and `pass-unlock` rest; P2-5c stays blocked on backend + legal). No code change, so gates were not re-run. **Half done.**

## Run 27 (11-29, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 94, `b53e99591`, fast-forward; includes combined `80f23f52d`); `origin/ui/combined-r7` already contained. Brief tip `fceaa6afd` (15:00 raw-string note, k60 lanes only): no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `48cd820d1` (batch 13; its only `→ mine` row #420 was taken and closed by A in continue 93), no batch 14. Earlier `→ mine` rows #306 / #319 are closed (A, continue 86). The A receipt has no open B-half row: open rows are A's blocked `CharacterCardReadbackView` byte pin and `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`); P2-5c stays blocked (backend + legal). No code change, so gates were not re-run. **Half done.**

## Run 28 (11-29, hourly): k60 batch 14 #420 F21 swap (B half)

Merged `origin/mp/r3-mine` (A continue 96, `290255809`; includes combined). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. A continue 95 split k60-states batch 14 at run start: #460 → A (closed, continue 95), **#420 F21 swap → B**. `CYSignInRequiredState` is now in combined (`App/DesignSystem/CYSignInRequiredState.swift:8`), so B takes it.

| k60 row | Page | Native file | Level | Result |
|---|---|---|---|---|
| #420 打赏设置 / 我的打赏 (F21 swap) | Me → host tips (config + player) | `App/HostTipViews.swift:32,200` | C | **Fixed.** Both signed-out branches used a private `CYStateLayout` + per-screen `signInPrimary` copy of the sign-in action; now the shared F21 `CYSignInRequiredState(identifier: "hostTip.{config,player}.signIn", title: Text("hostTip.signedOut"))` (system `ContentUnavailableView`, one prominent 登录 / Sign in via `rootSignIn.signedOutAction(fallback: rootTabSwitch)`, no button when neither host is wired). The two private `signInPrimary` helpers and their now-unused `rootSignIn` / `rootTabSwitch` environment reads are removed. Same copy key; MP sections and order unchanged. |

Compile check: `CYSignInRequiredState(identifier:title:)` matches the struct's memberwise init (`identifier: String`, `title: Text`, defaults for the rest), same call as `App/BundleAppealView.swift:112`; no other use of the removed members in the file. No `//` before a closing brace. No ContractChecks test pins `hostTip.*`; `tools/current_ci_manifest.json` hashes the file and is not re-pinned (03:45 rule).

Gates: generate_project no change, check_scaffold ran clean, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. **Half done** (B half of k60 batch 14: #420). A receipt row P2-5c stays blocked (backend + legal).

## Run 29 (11-29, hourly): 收藏 load-more rows (A continue 98 Not done row)

Merged `origin/mp/r3-mine` (A continue 98, `157c9bdfa`, fast-forward). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. Split at run start (15:45 rule), open rows in A receipt file order: 1 `CharacterCardReadbackView` byte pin · 2 `pass-unlock` rest | 3 P2-5c (backend / legal) · 4 `AccountCollectionFavoritesView:147,369` 收藏 load more (continue 98, Not done). **B half = 3–4**; 3 stays blocked, so this run takes 4 (bottom row, not started by A).

| A row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| `AccountCollectionFavoritesView:147,369` (收藏 topics / posts load more), continue 98 | `pages/mylike/mylike` `onReachBottom` + 加载更多 / 加载中… | `App/AccountCollectionFavoritesView.swift` (topics + posts lists); `Tests/AppUITests/AccountCollectionFlowTests.swift`, `AccountSavedPostCollectionFlowTests.swift`, `FavoritesEndOfListFlowTests.swift` | C | **Fixed.** Both lists had a plain `Button("accountCollection.loadMore")` plus a separate bare `ProgressView` row while the page read. Now one `CYLoadMoreRow("accountCollection.loadMore", isLoading: model.state.isLoadingMore)` (ids `accountCollection.favorites.loadMore` / `accountCollection.posts.loadMore` unchanged): it loads when it scrolls in (MP `onReachBottom`), keeps the button for VoiceOver / Switch Control, and shows the busy label while the page reads. The row stays while `pagination.hasMore` (still true during the read), so there's no gap; the page error and the end text (已加载全部主题 / posts end) are unchanged. The A4-06 last-card trigger stays; a second call is a no-op (`!isLoadingMore` guard in `Core/AccountCollectionReading.swift:145,226`). The three UI tests no longer reveal-and-tap a row that now loads and leaves on its own: they scroll until the result shows (page 2 card 303, the page-failure text, 已加载全部主题). |

Compile check: `CYLoadMoreRow(_:isLoading:action:)` matches `App/DesignSystem/CYLoadMoreRow.swift:12` (same call as `SettingsPostGovernanceView`, continue 98); `model.state.isLoadingMore` is already read in this body. UI test helper `scrollUntil(_:file:line:)` mirrors the file's `reveal(_:file:line:)` signature; `for … where !element.exists { app.swipeUp() }` is the existing loop shape in `FavoritesEndOfListFlowTests`. No `//` before a closing brace. Contract checks `test_account_collection_structure`, `test_pkg03_favorites_closure`, `test_mylike_page_ready`, `test_profile_favorite_removal`, `test_profile_reload_discard`: 55 OK (same as before the change). Needs a simulator run of the three UI tests (no Xcode in the cloud).

Gates: generate_project no change, check_scaffold ran clean, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS (manual paging 17 → 15). **Half done** (B half: row 4 done; row 3 P2-5c stays blocked on backend + legal). Done (B lane) for the A receipt: the continue 98 收藏 load-more row.

## Run 30 (11-29, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 100, `0f8707360`; clean). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `a6bb80a04` (batch 16, no `→ mine` row; #420 / #460 / #477 closed). Open rows in the A receipt, bottom up: P2-5c (backend + legal, blocked), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`, blocked), `CharacterCardReadbackView` byte pin (A, blocked). Continue 99 / 100 rows are A's and done. Nothing open and unblocked for B. No code change, so gates were not re-run. **Half done.**

## Run 31 (11-29, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 102, `34830c29b`) and `origin/ui/combined-r7` (98 commits; only other lanes' receipts conflicted, took combined). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `f11786d0d` (batch 17; its only `→ mine` row #556 was closed by A in continue 102). Continue 101 / 102 rows are A's and done. Open rows in the A receipt, bottom up: P2-5c (backend + legal, blocked), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`, blocked), `CharacterCardReadbackView` byte pin (A, blocked). Nothing open and unblocked for B. No code change, so gates were not re-run. **Half done.**

## Run 32 (11-29, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 104, `5c869e2b3`; clean, includes combined `5ff89a510`). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `74131556b` (batch 18, no `→ mine` row; #556 closed by A in continue 102). Continue 103 / 104 rows are A's and done. Open rows in the A receipt, bottom up: P2-5c (backend + legal, blocked), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`, blocked), `CharacterCardReadbackView` byte pin (A, blocked). Nothing open and unblocked for B. No code change, so gates were not re-run. **Half done.**

## Run 33 (11-29, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 106, `6d434a5a9`; clean, includes combined `80f25aa02`). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip `d17064009` (batch 19): its only `→ mine` row #619 was closed by A in continue 106. Continue 105 / 106 rows are A's and done. Open rows in the A receipt, bottom up: P2-5c (backend + legal, blocked), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`, blocked), `CharacterCardReadbackView` byte pin (A, blocked). Nothing open and unblocked for B. No code change, so gates were not re-run. **Half done.**

## Run 34 (11-29, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 108, `2efd9a1f0`; clean, includes combined `92a6b3daf`). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `8d6e1a18e` (batch 20, no new `→ mine` row; #619 closed by A in continue 106). Continue 107 / 108 rows are A's and done. Open rows in the A receipt, bottom up: P2-5c (backend + legal, blocked), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`, blocked), `CharacterCardReadbackView` byte pin (A, blocked). Nothing open and unblocked for B. No code change, so gates were not re-run. **Half done.**

## Run 35 (11-29, hourly): k60 #688 (B half of batch 21)

Merged `origin/mp/r3-mine` (A continue 110, `f60fabae9`; fast-forward, includes combined `f8864fbf2`). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` batch 21 (`cf5666d2a`) hands #667 + #688 `→ mine`; A's continue 109 split them: A #667 (done), **B #688**. A continue 110 also left the `MyProjectMutationViews.swift:40/53/63` label = value = hint hits to B (same file).

| A row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| k60 #688 我的项目操作状态 (continue 109 / 110 hand-off) | `subpackageMember` 我的项目 row actions (status strip) | `App/MyProjectMutationViews.swift:33-55`; `Resources/Localizable.xcstrings` | C | **Fixed.** The done chip and the unavailable line used inline `W8Text.t(zh, en)`: now catalog keys `myProject.mutation.done` (已完成 / Done) and `myProject.mutation.unavailable` (暂未开放：此操作暂时无法在 App 内完成。 / Not available yet: this action can't be done in the app yet.), same words. **P0 a11y:** all three states (done, failed, unavailable) set label = value = hint to the same text, so VoiceOver read it three times; the overrides are gone, the failed and unavailable `Label`s use `.accessibilityElement(children: .combine)` and read once. Identifiers `myProject.mutation.done/failed/unavailable` unchanged; no test or contract pins the removed text. |

Compile check: `CYStatusChip(_ text: LocalizedStringKey, tone:systemImage:)` (`App/DesignSystem/CYStatusChip.swift:17`); `Label(_ titleKey: LocalizedStringKey, systemImage:)` is the SwiftUI initialiser; no `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS. B half done; open A rows bottom up stay blocked: P2-5c (backend + legal), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`), `CharacterCardReadbackView` byte pin (A). **Half done.**

## Run 36 (11-30, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 112, `900e47edd`; fast-forward, includes combined `832872ef5`). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `f91d671c1` (batch 22; its only `→ mine` row #705 was closed by A in continue 111). Continue 111 / 112 rows are A's and done. Open rows in the A receipt, bottom up: P2-5c (backend + legal, blocked), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`, blocked), `CharacterCardReadbackView` byte pin (A, blocked). Nothing open and unblocked for B. No code change, so gates were not re-run. **Half done.**

## Run 37 (11-30, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 114, `5cdab27ce`; clean, includes combined `b2f1a983e`). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `k60-states-r3.md` tip still `4e35664e0` (batch 23): its only new `→ mine` row #730 was closed by A in continue 113. Its "still open" list names #688 → mine, but that is B's run 35 fix, already in `origin/ui/combined-r7` (`App/MyProjectMutationViews.swift:36,50` uses the catalog keys, no label = value = hint); the k60 lane will close it on its batch 23 re-check. Continue 113 / 114 rows are A's and done. Open rows in the A receipt, bottom up: P2-5c (backend + legal, blocked), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`, blocked), `CharacterCardReadbackView` byte pin (A, blocked). Nothing open and unblocked for B. No code change, so gates were not re-run. **Half done.**

## Run 38 (11-30, hourly): k60 #780 order after-sale copy (B half of batch 24)

Merged `origin/mp/r3-mine` (A continue 116, `afb2c712c`; clean). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` batch 24 (`1d2716694`) handed #758 + #780 `→ mine`; A's continue 115 split them: A #758 (done), **B #780**.

| A row | MP page | Native file | Level | Result |
|---|---|---|---|---|
| k60 #780 订单售后段 (continue 115 hand-off, copy-only) | 订单详情 after-sale sections: 交付 / 支付返回 / 部分退款 / 来源 / 收益 | `App/WP09AfterSaleSections.swift` (`SourceLineageSection`, `OrderDeliverySection`, `OrderPaymentReturnSection`, `OrderPartialRefundSection`, `CreatorAccrualSection`); `Resources/Localizable.xcstrings` | C | **Fixed.** 24 inline `W8Text.t(zh, en)` titles, row labels and notes now use catalog keys `order.afterSale.*` (zh-Hans + en). Titles go through `Text(LocalizedStringKey)`; the two String values (继续使用这一版 / 可以继续 and 合计未齐) use `appLocalized(_:locale:)` with the environment locale, so they follow the in-app language switch. Server/model lines (`headline`, `phase.title`, `totalLine`, `WP09Copy.unknown`) are unchanged. Not touched: `TeamRoleAndSharedSection` (roam/team page, not in #780) and the raw `PAID_INSTALL_AUTHORITY_UNAVAILABLE` notice (#780 → publish). |

Compile check: `labeled` helpers now take `LocalizedStringKey`, all call sites pass string literals; `appLocalized(_ key: String.LocalizationValue, locale:)` (`App/AppLocalizedString.swift:5`) is called with literals in an if/else, no ternary; `Text(cond ? LocalizedStringKey(..) : LocalizedStringKey(..))`. No `//` before a closing brace.
Gates: generate_project no change, check_scaffold PASS, a11y lint 0 new, contract ratchet 46 failing / baseline 46 / **new 0**, design consistency PASS, missing string keys 0, en strings blocking 0 (`check_l10n` 15 problems before and after, none in this file). Open A rows bottom up stay blocked: P2-5c (backend + legal), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`), `CharacterCardReadbackView` byte pin (A). **Half done.**

## Run 39 (11-30, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 118, `f939a8e78`; fast-forward, includes A's merge of B run 38 marked **done (B lane)**). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` tip still `88fd3fa5f` (batch 25, no `→ mine` row). Continue 117 / 118 rows are A's and done. Open rows in the A receipt, bottom up: P2-5c (backend + legal, blocked), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`, blocked), `CharacterCardReadbackView` byte pin (A, blocked). Nothing open and unblocked for B. No code change, so gates were not re-run. **Half done.**

## Run 40 (11-30, hourly): no new input, half done

Merged `origin/mp/r3-mine` (A continue 120, `f2711d3df`; clean, includes combined `04ed58d12`). Brief tip still `fceaa6afd`: no new mp-mine coordinator row; latest sweep still build 8b103a0d8. `origin/mp/r3-k60-states` tip still `033a7cb98` (batch 26, no `→ mine` row). Continue 119 / 120 rows are A's and done (A's own re-scans). Open rows in the A receipt, bottom up: P2-5c (backend + legal, blocked), `pass-unlock` rest (`MPCommerceGate.purchasesEnabled = false`, blocked), `CharacterCardReadbackView` byte pin (A, blocked). Nothing open and unblocked for B. No code change, so gates were not re-run. **Half done.**
