# QA-1226 C: a guard test for every repaired serious fault

Branch `qa/1226-regression-guards`, from `origin/ui/batch-1222-b32`. Tests only; no app code changed.
QA-520 and QA-523 are left to the other two QA agents (branches qa/1226-dead-triggers, qa/1226-server-answers).
Dice story play, Monopoly, Mist and Orienteering are skipped.

## Refresh on batch 34 (2026-12-26, `c2c59fb381`)

**No repair was undone.** Four guards failed after the merge because they pinned words that later work replaced. I read
the code for each: the fault is still repaired, so the guards (and three of their undo proofs) were updated.

| QA | What changed | Still repaired? |
|---|---|---|
| QA-197 | `bec0c7b15c` (#1444): the home read also takes the chosen city | yes: it still waits for the session before it reads |
| QA-155 | `c507584e61` (#1444): the walks of 漫游记录 decide alone; the server snapshot is asked only when they give no file | yes, and stricter: a history that breaks off is a failure, now guarded too |
| QA-016 | `6b4ec085ca` (#1513): a live topic opens a real session picker first | yes: picker, then live tickets; the samples are the last branch |
| QA-200 | `23da8d234d` (#1444): one of the six counted places is gone | yes: the guard now reads every place that builds the camera or poster (7), with any arguments |

Run here: 45 guard tests, OK. `docs/qa/qa_1226_guard_proofs.py`: 74 undos, 70 proven, exit 0; the other four are the
expected comment-out rows of section 5.

## 1. Missing or undone repairs

**None found** among the faults checked. Every new guard passes on this branch, so each of those repairs is in place.

Some repairs were rebuilt later in a new form. I checked these by hand; the repair is still there:

| QA | What changed since the repair | Still repaired? |
|---|---|---|
| QA-020 | the sample 游玩记录 row became the real `runSummary` row | yes |
| QA-024 | 再次报名 was removed from live orders entirely; the sample a1 link sits under `session.data == nil` | yes (guarded) |
| QA-030 | the 通行证 sale row became a held-pass row only (`if memberActive`), nothing offered for sale | yes |
| QA-042 | live shows one 暂未发现阻止注销的事项 row instead of three ticked conditions | yes |
| QA-057 | 进入频道 now goes through the club's conversation id instead of `club-chat/<id>` | yes (guarded) |
| QA-161, QA-165, QA-191 | the TEST-host route admissions moved to the Release list (`ReleaseReviewedRouteAdmission.signedInRawRoutes`) | yes (165/191 guarded) |

I also ran an automatic scan: for each QA commit, how many of its added Swift lines still exist word for word. It is
the last column of the table. Rows under 40 % that I did **not** check by hand: QA-008, 011, 012, 014, 018, 021,
025, 192, 211, 221, 223, 310. All are layout or copy changes that were redone later (see the commits after them). A
low number means the code was rewritten, not that the fault is back.

## 2. Blocked

- **Swift tests cannot run here.** There is no Swift toolchain in this Linux container, and the network policy refuses
  the download host for one (`download.swift.org`, HTTP 403 from the proxy). So the `Tests/CoreTests` Linux runner,
  `Tests/AppUnitTests` and the `CheinUI/Tests` package tests did not run. In the table they are marked
  "Swift (Xcode/Mac only, not run here)". Their "fails without the repair" is **not proven** by this run.
- Because of that, all new guards are contract tests in `Tests/ContractChecks` (Python, discovered by
  `tools/ci/contract_ratchet.py` like the others).

## 3. What was added

| File | Group | Tests |
|---|---|---|
| `Tests/ContractChecks/test_qa_1226_guard_lost_data.py` | 1. lost data or text | 12 |
| `Tests/ContractChecks/test_qa_1226_guard_flows.py` | 2. flows that could not be finished | 12 |
| `Tests/ContractChecks/test_qa_1226_guard_people_amounts.py` | 3. wrong person or wrong amount | 12 |
| `Tests/ContractChecks/test_qa_1226_guard_rest.py` | 4. the rest | 9 |
| `docs/qa/qa_1226_guard_proofs.py` | the undo-and-run proofs (outside `Tests/`, so CI never runs it) | 74 undos |

How the new guards are built, so they are not just "a word in a file":
- Swift comments are removed first. A comment that still names the repair cannot keep a guard green. Section 5 shows
  this is what lets most older guards pass after the repair is commented out.
- Each check is scoped to the function or branch that caused the fault, found by matching braces. It checks the order
  of calls where the order was the fault: QA-197 waits before it reads, QA-205 returns before the vault is cleared,
  QA-174 commits the cached account only in the offline branch, QA-447 keeps the shown rows when the read fails,
  QA-515 sets the row map before each local write.
- Where the fault was a data shape, the data is checked: QA-330 (one answer set per question, all different),
  QA-214 (the guest sign-in page set), QA-165 and QA-191 (the parsed admitted route list), QA-207 (the exact readable
  chapter rule), QA-200 (every pushed camera or poster in `App/` gets the session).
- These are still source checks, not runs of the app. Where only the screen can show the fault, it is in section 6.

## 4. Results (run the way CI runs them)

- The new guards alone: `python3 -m unittest Tests.ContractChecks.test_qa_1226_guard_lost_data
  Tests.ContractChecks.test_qa_1226_guard_flows Tests.ContractChecks.test_qa_1226_guard_people_amounts
  Tests.ContractChecks.test_qa_1226_guard_rest` → **Ran 45 tests, OK**.
- The full contract suite, `python3 tools/ci/contract_ratchet.py 303` (as in `.github/workflows/contract-ratchet.yml`):
  - before (branch as it was): `contract checks: ran 7425, failures 241, errors 62, skipped 56; failing 303 vs ratchet 303`, exit 0
  - after (with the new guards): `contract checks: ran 7470, failures 241, errors 62, skipped 56; failing 303 vs ratchet 303`, exit 0.
    The list of failing test ids is the same before and after (compared with `diff`)
  The 303 failures were already there; none is in a new file.
- Proofs: `python3 docs/qa/qa_1226_guard_proofs.py` undoes each repair in the working tree, runs its guard, expects a
  failure, then puts the file back byte for byte. 74 undos ran, 70 proven (exit 0; `git status` clean afterwards):
  - new guards: 61 of 61 proven. That is 59 repair undos for 47 QA numbers, some with two or three undos, plus 2
    comment-out undos;
  - older guards: 9 of 9 repair undos proven (QA-521, 512, 496, 493, 488, 508, 196, 481, 460);
  - the 4 "not proven" rows are the comment-out undos of older guards in section 5. They are expected; they are
    the finding.
  In all, 56 QA numbers are proven in this run.

## 5. Weak existing guards

1. **They read the raw text, comments included.** 46 of the 47 contract tests that name a QA number read the Swift
   source as it is. When the repair line is turned into a `//` comment, the test stays green. Proven on four:
   QA-488 (`test_u3_qa487_488_1225`), QA-508 (`test_u3_qa508_1225`), QA-196 (`test_qa196_session_environment`),
   QA-521 (`test_u3_qa521_1225`, the sold-out rule in `Core/RegistrationUIFlow.swift`). The new guards fail on the
   same comment-out (proven for QA-447 and QA-133).
2. **A word anywhere in the file**, not in the code that caused the fault:
   - `test_growth_badges_1225.py` (QA-516): `CheinBadgePin.path(code:` anywhere in two files.
   - `test_me_order_words_1224.py` (QA-442): two whole-file `assertIn`.
   - `test_one_badge_wall_1225.py` (QA-497): whole-file `assertIn` on one line each.
   - `test_u3_qa487_488_1225.py` (QA-487/488): 6 of 7 checks are whole-file, e.g. the free order line.
   - `test_profile_post_time_1225.py` (QA-511), `test_growth_not_open_state.py` (QA-104): whole-file counts.
   - `test_support_contact_copy.py` (QA-105/131/414): copy strings in whole files.
   - `test_u3_qa512_1225.py` `test_a_free_ticket_offers_no_coupons` and `test_u3_live_seals_1224.py`
     `test_the_result_page_counts_only_real_stops`: one whole-file `assertIn` each.
3. **Swift-only guards** (AppUnitTests, CheinUI package tests, CoreTests) exist for many faults, for example QA-084,
   QA-485, QA-491, QA-495, QA-503, QA-514/515. They are real behaviour tests, but this run cannot show that they fail
   without the repair (section 2).

## 6. Faults only a phone can check

These are about how a screen looks or moves, the system UI, or hardware. A source check says little about them.
They need a person on a device or a simulator screenshot run:

- **Sheets, bars and edges:** QA-005 (no grabber on the consent sheet), 012 (black band under the home row),
  014 and 050 (iOS 26 scroll-edge effect), 021 (wallet title clears the bar), 043 and 227 (offline banner insets the
  page), 182 and 193 (dark status bar on light merchant pages), 240 (roam sheets: one Done, height),
  456 (the medal rays do not widen the page), 473 (bar words on one line), 475 (join button behind a glass menu).
- **System dialogs and keyboard:** QA-102 and 152 (system alerts present from the app's own window),
  054 (map chooser is a system sheet), 333 (photo source dialog at its button), 317 and 466 (keyboard 完成,
  result not under the keyboard), 499, 501, 508, 509 (keyboard closes or opens at the right moment).
- **Large text and VoiceOver:** QA-040, 209 (consent sheet scrolls at accessibility sizes), 271, 373, 376, 377, 378,
  387 (large text layouts), 134 (VoiceOver hints).
- **Maps, sensors and the locked phone:** QA-035 (real roam map), 184 and 194 (nearby map look, 重试 not cut off),
  241 (user location in the map's datum), 336 (permission texts, or the sensor kits crash), 503 (a walk keeps
  saving while the phone is locked), 174 (offline cold start; needs airplane mode).
- **Timing and motion:** QA-009 (toasts dismiss after 2 s), 011 (age alert after the push settles), 457 (the result
  after the map pops, 450 ms), 101 (avatar menu folds on scroll).
- **Pictures and language:** QA-045 and 465 (server covers load), 039 (language switch covers the whole app).

## 7. Every QA number

"Guarding test": NEW = added here; "contract" = an older test in `Tests/ContractChecks`; "Swift" = an XCTest or
Swift Testing test that only Xcode or the Mac CI runs. "Fails without the repair" is "proven" only where an undo in
`docs/qa/qa_1226_guard_proofs.py` made the guard fail in this run. "Lines kept" = added Swift lines of the repair
that are still in the tree word for word (section 1).

| QA | Fault (from the repairing commit) | Repairing commit(s) | Guarding test | Fails without the repair | Lines kept |
|---|---|---|---|---|---|
| QA-001 | keep the shipped composition and production gates under hosted XCTest | 90ef36107,a155c5082 | none | not proven | 4/9 |
| QA-003 | CRIT-RESULT report names the real --debug-open-url argument | f384b9b60 | none | not proven | 0/0 |
| QA-004 | follow-up: settings fragment zh privacy title follows the catalog (隐私保护指引); cont | 258b56728,3ee0abe83,d17188809 | none | not proven | 7/10 |
| QA-005 | sign-in consent sheet sets its own detents so no cySheet grabber comes back | 53acb4d31,7e0b173ca,d547e3b4f | none | not proven | 8/8 |
| QA-006 | no presence dot on the dock avatar while signed out | 4861deb48,931c1404b | none | not proven | 8/8 |
| QA-007 | live 推荐主题 skeleton shows only the 全部 chip, no sample categories | 0031f1243,fc2fe4d24 | none | not proven | 2/2 |
| QA-008 | topic cards omit empty tag and meta pills | 44ff1d743,afcb8c5bc | none | not proven | 8/23 |
| QA-009 | L01 and L17 toasts auto-dismiss after 2 s and never block taps | 055c3eee8,3d7e5d982 | none | not proven | 5/7 |
| QA-011 | age alert waits for the login push to settle | 74b9bc43d,e1a0f6e83 | none | not proven | 1/7 |
| QA-012 | live home row sits on the hero, no empty black band | 5c11a096a,da759b9a3 | none | not proven | 0/6 |
| QA-013 | search results keep search.query, add 筛选, no empty state over skeletons | 0609da35c,1be56dc81 | none | not proven | 28/28 |
| QA-014 | topic detail top bar is a safeAreaBar on iOS 26 so the system scroll edge effect | 3f71b98a1,7d693f40b,c9de23812 | none | not proven | 8/22 |
| QA-015 | CheinRoute tests: raw NavigationStack allowed per file and counted, every place  | 712818ac3,c3cc4f076,cbd73b6a5 | contract: check_no_nested_navigation_stack.py / Swift (Xcode/Mac only, not run here): CheinLaneStackTests.swift | not proven | 114/136 |
| QA-016 | live topics show 场次暂未开放 instead of sample sessions and prices (touches crit-samp | d885f5e3d | NEW test_qa_1226_guard_people_amounts::test_qa_016_a_live_topic_offers_no_sample_sessions_or_prices | proven | 7/9 |
| QA-018 | open ticket card drops the placeholder flag under its title and address | c3b87a92e,c490774c7,d40930683 | none | not proven | 2/6 |
| QA-020 | L17Topics: topic detail hides the sample 游玩记录 · 2 次 / 第 12 名 row whenever a prov | 227d117c6,c12daa974 | none | not proven | 0/10 |
| QA-021 | wallet title clears the navigation bar | 5f3116d9d,88342fefd | none | not proven | 0/4 |
| QA-022 | debug-open-url hands https links to the Universal Link intake (touches crit-resu | ccc08c965 | none | not proven | 3/3 |
| QA-023 | missing topic shows 链接已失效; link landing has one round close | 47d55de6f,d2ae8b549 | none | not proven | 5/7 |
| QA-024 | no 再次报名 on live cancelled/refunded orders (it opened a sample activity) | 9804becbb,ecf83c3a0 | NEW test_qa_1226_guard_people_amounts::test_qa_024_a_live_order_never_opens_the_sample_activity | proven | 0/7 |
| QA-025 | live 关注/粉丝 are counts only, as in MP cy-profile; they no longer open a follow li | ec48d8aca,f863807af | none | not proven | 5/13 |
| QA-026 | club post list accepts reposts with a null reposterMemberId | 8ba7b42ae | Swift (Xcode/Mac only, not run here): ClubCommunityMixedCursorTests.swift | not proven | 4/4 |
| QA-027 | club member 举报 asks for the facts (required, MP governance promptAndSubmitCase)  | 2b56db1c3,682b98a58 | none | not proven | 29/41 |
| QA-028 | native post composer sheet with PhotosPicker and live 广场帖文 create | 35c17c5b2,7636a3bf8,a35acff31 | none | not proven | 196/257 |
| QA-029 | club detail polish (avatar placeholder, menu cancel, rule-A leave confirm, conte | 8ee160133,fe5fa16ba | none | not proven | 44/71 |
| QA-030 | market hides the 通行证 sale row while v1 purchases are off | 57465e6b0 | none | not proven | 3/20 |
| QA-031 | blocked-users sync runs once per scope and stops retrying a refused route | 70ac4f058 | Swift (Xcode/Mac only, not run here): UGCContentSafetyServiceTests.swift | not proven | 6/6 |
| QA-032 | DM in the 消息 stack draws back + ⋯ safety menu inline (touches CheinAppRoot + L06 | 3e592689a | none | not proven | 12/19 |
| QA-033 | handoff — skipped (backend / safety) | 11d93adcc | none | not proven | 0/0 |
| QA-035 | App L03: real MapKit roam-session map (dark flat, route, fog, pins, user locatio | 8f39054dd,f8eeb8086 | none | not proven | 36/41 |
| QA-036 | live club share sheet is one system ShareLink with the club's search line (no fa | 2294d9249,50eca8013 | none | not proven | 97/115 |
| QA-037 | L10Teams: team share poster carries no sample code, QR or invite offer outside D | 50eca8013,e8e45d3f9,f99b64289 | none | not proven | 110/132 |
| QA-038 | L15Account: settings hides the AI 对话记录 entry when live | 3e3115396,adfdd8d18 | none | not proven | 6/6 |
| QA-039 | in-app language choice switches the whole app | 0d5c1f3e1,331e2d851 | none | not proven | 10/16 |
| QA-040 | P0: one NavigationStack per presentation; lanes pushed inside another lane join  | 31fe78b9d,712818ac3,dfbcd7427 | contract: check_no_nested_navigation_stack.py | not proven | 126/149 |
| QA-041 | settings hides 成为商家 in the player app (merchant onboarding is hidden there) | ee4415ed9 | none | not proven | 1/2 |
| QA-042 | account deletion checklist is unticked in live | 5dbf79625 | none | not proven | 1/4 |
| QA-043 | offline banner insets the root instead of covering headers | 530265e60,9f24a8e54 | none | not proven | 3/3 |
| QA-044 | 路线 tab on a topic without chapters shows 路线还在准备中 (ContentUnavailableView) instea | 0e79317cf,33a9b5a71,b086cdb62 | none | not proven | 55/96 |
| QA-045 | live topic detail shows the server cover (topic + chapter pictures, AsyncImage), | 3f0265e46 | none | not proven | 24/30 |
| QA-047 | club ⚙ sits in the hero row beside ⋯ (no stacking); non-members get ⋯ (海报 / 举报); | badf3c12e | none | not proven | 10/13 |
| QA-048 | club ⋯ item reads 举报俱乐部 (destructive); ⋯ already shown to non-members on this br | 9b3036d0c,badf3c12e | none | not proven | 10/14 |
| QA-049 | club ⚙ sits in the hero row beside ⋯ (no stacking); non-members get ⋯ (海报 / 举报); | badf3c12e | none | not proven | 10/13 |
| QA-050 | topic ⋯ menu sheet hides the iOS 26 scroll-edge blur behind its rows | 696e3b99b | none | not proven | 0/2 |
| QA-051 | a just-finished walk the server does not list yet shows on top as 同步中 without st | 693c3f318,7df428dde,c2ac50570 | Swift (Xcode/Mac only, not run here): RoamPassportHistoryMergeTests.swift | not proven | 53/88 |
| QA-052 | im-list reads lastMsgAt with fractional seconds (real times, not 1月1日); parity:  | 2666a2ec9 | NEW test_qa_1226_guard_lost_data::test_qa_052_message_times_with_fractional_seconds_are_read | proven | 4/20 |
| QA-053 | handoff: verification, Monopoly held, already on p0 | 91134db69 | none | not proven | 0/0 |
| QA-054 | 集合点 map chooser — already a system action sheet after the native-popups merge (r | 7a94087c2 | none | not proven | 10/12 |
| QA-056 | hosted lanes chain their pushes; L08 root back + no double edge pop; order detai | 2bf2c3594 | none | not proven | 45/59 |
| QA-057 | 进入频道 opens the club's group chat (SessionClubChatView → POST api/club/chat) thro | 98a558651 | NEW test_qa_1226_guard_flows::test_qa_057_191_open_channel_goes_to_the_live_group_chat_for_members | proven | 13/14 |
| QA-058 | block/unblock/report confirm lists each consequence once (no repeated keys, mess | 618069124 | none | not proven | 2/2 |
| QA-059 | free self-play from L17 topic detail; list live sessions in 选择场次 | 2fdb7f3a1 | Swift (Xcode/Mac only, not run here): ReleaseCommerceNoPurchaseTests.swift | not proven | 95/104 |
| QA-060 | R1: pushed L19 root keeps the system back; CheinBackButton yields to it (cheinSy | 2ba77b7d4,e4d70f64c | Swift (Xcode/Mac only, not run here): TicketWalletPlayEntryTests.swift | not proven | 14/19 |
| QA-061 | handoff: L19 R1 B+C, findings, CI | 58bbaf39d | none | not proven | 0/0 |
| QA-063 | roam history row opens its run detail by the row id (server:<sessionId> or local | 0366bad72 | NEW test_qa_1226_guard_rest::test_qa_063_a_history_row_opens_its_own_run | proven | 18/18 |
| QA-064 | handoff: verification, Monopoly held, already on p0 | 58bbaf39d,91134db69 | none | not proven | 0/0 |
| QA-065 | 圣诞 hunt opens from the bundled catalogue like MP xmas/index (no topic-read gate) | 96e3c8f8e | none | not proven | 2/2 |
| QA-066 | native post composer sheet with PhotosPicker and live 广场帖文 create | 35c17c5b2 | none | not proven | 188/244 |
| QA-067 | club 频道管理 opens the channel admin sheet (chat, members, roles, mute/remove, leav | 1b57f04d1 | none | not proven | 35/36 |
| QA-073 | import CheinDesign for CheinCopy in the L17 live provider | d28320930,fa1b87316 | Swift (Xcode/Mac only, not run here): TopicSelfPlayFlowTests.swift | not proven | 23/23 |
| QA-074 | live-run stations with a play kit (qa pick, dice, hint ladder, photo check) or a | c8438f499 | Swift (Xcode/Mac only, not run here): TicketWalletPlayEntryTests.swift | not proven | 47/61 |
| QA-075 | live-run stations with a play kit (qa pick, dice, hint ladder, photo check) or a | c8438f499 | Swift (Xcode/Mac only, not run here): TicketWalletPlayEntryTests.swift | not proven | 47/61 |
| QA-077 | club channel pushed from the club page shows only the system back (session pages | 64fb0e7ab | none | not proven | 2/4 |
| QA-078 | production wire guard admits the TEST-host community GET (the real notConfigured | 0aa8dc427,89e6e25f9,a74655a90 | contract: test_integrated_read_composition.py / Swift (Xcode/Mac only, not run here): AcceptanceR2GateTests.swift, AcceptanceR2TestHostRouteTests.swift, SessionRestorationRetryTests.swift | not proven | 46/47 |
| QA-080 | TEST community reads admitted first in guardedSend (exact feed URL); n | 0aa8dc427 | Swift (Xcode/Mac only, not run here): AcceptanceR2GateTests.swift, SessionRestorationRetryTests.swift, AcceptanceR2TestHostRouteTests.swift | not proven | 44/45 |
| QA-081 | TEST community reads admitted first in guardedSend (exact feed URL); n | 0aa8dc427 | Swift (Xcode/Mac only, not run here): DiscoveryPlayTemplatePresentationTests.swift, AcceptanceR2GateTests.swift, SessionRestorationRetryTests.swift | not proven | 44/45 |
| QA-082 | TEST community reads admitted first in guardedSend (exact feed URL); n | 0aa8dc427 | Swift (Xcode/Mac only, not run here): SessionRestorationRetryTests.swift, AcceptanceR2GateTests.swift, AcceptanceR2TestHostRouteTests.swift | not proven | 44/45 |
| QA-083 | map apps probe only when the review dialog opens; select/invalidate write only c | 1bffafcf5,2be33c419 | Swift (Xcode/Mac only, not run here): PlatformConsumerTests.swift | not proven | 19/26 |
| QA-084 | the order id pushed from another lane (主页 我的订单 card) reaches L13 order-detail /  | b208d3d5e | NEW test_qa_1226_guard_rest::test_qa_084_an_order_id_from_another_lane_reaches_the_order_page | proven | 4/4 |
| QA-085 |  | — | contract: test_global_search_category_recovery.py | not proven | 0/0 |
| QA-086 | Parity 1220 · 帖文详情, 帖文, 新建帖文: Direction A palette + Threads composer | cbc5d3b5e,f6d525aa6 | Swift (Xcode/Mac only, not run here): CheinCommunityLiveResultTests.swift | not proven | 268/332 |
| QA-087 | 帖文 live writes (Round 8): detail/回复 open the server post id like via community a | cbc5d3b5e | Swift (Xcode/Mac only, not run here): LivePostCardTests.swift, CheinCommunityLiveResultTests.swift | not proven | 184/204 |
| QA-088 | 帖文 live writes (Round 8): detail/回复 open the server post id like via community a | cbc5d3b5e | Swift (Xcode/Mac only, not run here): CheinPostTimeTests.swift, CheinCommunityLiveResultTests.swift | not proven | 184/204 |
| QA-089 | 帖文 live writes (Round 8): detail/回复 open the server post id like via community a | cbc5d3b5e | Swift (Xcode/Mac only, not run here): CheinPostTimeTests.swift, CheinCommunityLiveResultTests.swift | not proven | 184/204 |
| QA-090 | 帖文 live writes (Round 8): detail/回复 open the server post id like via community a | cbc5d3b5e | Swift (Xcode/Mac only, not run here): LivePostCardTests.swift, CheinCommunityLiveResultTests.swift | not proven | 184/204 |
| QA-091 | keep the submit parameter name the location check looks for | 89c35c54f,9c4eb1e39,c16100498 | Swift (Xcode/Mac only, not run here): AcceptanceR2PlayAnswerTests.swift, PlayExperienceTests.swift | not proven | 46/49 |
| QA-093 | fix(play): remember the asking camera host before the permission prompt review) | 268144f39,2ac70dfea,54b7fc257 | contract: test_community_media_integration.py, test_runtime_dependency_wiring.py / Swift (Xcode/Mac only, not run here): RuntimeDependencyAppTests.swift | not proven | 54/60 |
| QA-095 | qa: the stop page says a task is gone only when the server says so, not after a  | 0f9a1d2b4,261851735,a1ed2ff03 | contract: test_play_task_outcome_journey.py / Swift (Xcode/Mac only, not run here): PlayTaskOutcomeCardRuleTests.swift | not proven | 51/53 |
| QA-096 | fix(play): no made-up DONE-/NODE- numbers on the play card; shorter unknown text | 981f8f6a2,f102b7a9b | contract: test_qa382_qa096_play_hint_and_request_number.py / Swift (Xcode/Mac only, not run here): PremergeScreensViewModelTests.swift | not proven | 35/37 |
| QA-097 | qa: the recorded special game is read again for each new game object review) | 48a1d564f,5eee639dd,83cb4cf76 | Swift (Xcode/Mac only, not run here): L19LiveLeaveTests.swift, QA097AdvancedRecordedStateTests.swift | not proven | 54/55 |
| QA-098 | topic row's 5,143 篇帖文 sample count only shows in previews (no live post count);  | 98cab9fcf | none | not proven | 1/1 |
| QA-100 | club member list: the viewer's level from the 主页 source | 5808976fc,9912f581b,c35841888 | none | not proven | 10/10 |
| QA-101 | the avatar menu on 主页 folds on any scroll and on a tap outside it, so rows behin | 89c74c3d4 | none | not proven | 2/2 |
| QA-102 | language choice and 结束漫游 confirm use the system confirmationDialog / alert, whic | 0a643cd9b,4c063dc8b,eff5c4c4e | none | not proven | 15/30 |
| QA-103 | club post page accepts a same-page repost whose original carries clubName | 259a3037f,6092ed9e8 | Swift (Xcode/Mac only, not run here): K60ClubPostContractTests.swift, ClubCommunityMixedCursorTests.swift | not proven | 5/10 |
| QA-104 | (2/2): 我的申诉 / 我的举报 show 暂未开放 when the appeal or report reader is not issued, ins | 5380c8b6a,5b35a19f3,814759a1d | contract: test_growth_not_open_state.py / Swift (Xcode/Mac only, not run here): WP06PartialPageHostTests.swift | not proven | 44/51 |
| QA-105 | order and wallet support sheets show the operator's published line (the number) | 625fdfc45,64e76cc95 | contract: test_support_contact_copy.py | not proven | 18/29 |
| QA-106 | club share sheet title reads r4club.header.share from the ClubR4 table instead o | a3ae620ef | none | not proven | 2/2 |
| QA-107 | club, post and event reports on the club page ask for a written reason | 2ee829edf,cc0ffc497 | none | not proven | 16/33 |
| QA-108 | unfinished-roam banner shows the walk's saved distance, not the sample 1.4 km | 7351d6ed4,fb88d2973 | Swift (Xcode/Mac only, not run here): RoamLiveSessionTests.swift | not proven | 42/46 |
| QA-109 | roam history keeps rows on reappear; one back leaves a DM | 8928fe180 | Swift (Xcode/Mac only, not run here): CheinLaneStackTests.swift | not proven | 19/20 |
| QA-111 | wallet pages and club pushes keep only the system back | 7693ead2d,c79de6072 | none | not proven | 42/45 |
| QA-112 | the chat's MP-style inbox read (urlencoded conversation_id) is admitted, so unre | bc620852c,e447e0aef | NEW test_qa_1226_guard_rest::test_qa_112_the_chat_mark_read_passes_the_production_guard | proven | 21/27 |
| QA-113 | drop the 外观 row from 设置 (dark-only; the row only toasted) | 415321bb6 | none | not proven | 0/0 |
| QA-114 | live post detail hides the view-count line instead of '— 次浏览' | 4c781da4d,9de66c75a | none | not proven | 39/43 |
| QA-115 | 我加入的 club cards say 已加入 instead of the join terms (免费加入 / 需申请) | 6ae8503e3 | none | not proven | 0/2 |
| QA-116 | hide the 那年今日 pill on roam history (P30: anniversary hidden) | fdc7b6344 | none | not proven | 0/0 |
| QA-117 | 账号注销: the unchecked circle no longer reports selected | 052b6a82c,228c2f887 | none | not proven | 7/8 |
| QA-119 | order detail gets a bar backdrop; 我的收藏 skips the retired list | 6e3389c38 | Swift (Xcode/Mac only, not run here): AssetPointsAndOrderCancellationSectionViewTests.swift, ProfileFavoriteDetailRevisionPresentationRegressionTests.swift, ProfileFavoriteDetailTests.swift | not proven | 4/5 |
| QA-120 | admit the club 活动日历 month read {clubId, month} | ed8e59e2e,f30ad8543 | Swift (Xcode/Mac only, not run here): Fix1128bClubReadRouteTests.swift | not proven | 5/11 |
| QA-121 | guests browse the club directory and 开始漫游 instead of a login wall | 441c63c21,6e085890b | Swift (Xcode/Mac only, not run here): SquareTests.swift | not proven | 9/20 |
| QA-122 | hide IM search, pins, edit, recall and pin entries while their routes are .missi | 0d04ebf38 | none | not proven | 16/16 |
| QA-123 | hide the notification preference entries while api/im/notify-pref is .missing | a55b2b787 | none | not proven | 4/8 |
| QA-124 | club gap: hide entries whose backend route does not exist | ee669fdad | Swift (Xcode/Mac only, not run here): ClubGapClientTests.swift | not proven | 3/3 |
| QA-128 | hide follow, repost, comment like and reply-to-comment on live posts (no write y | 05500bc4e | none | not proven | 21/25 |
| QA-131 | passes support sheet shows and copies the published support line instead of a fixed number | 629f8c537,68bcc7f97 | contract: test_support_contact_copy.py | not proven | 3/4 |
| QA-132 | orders: registrant phone is the live value or hidden | 20ee420b8 | NEW test_qa_1226_guard_people_amounts::test_qa_132_the_registrant_phone_is_the_orders_own_or_hidden | proven | 7/10 |
| QA-133 | invoice send-to mailbox starts empty with live wallet data (no a sample address | 126d06d66 | NEW test_qa_1226_guard_people_amounts::test_qa_133_the_invoice_mailbox_starts_empty_with_live_data | proven | 0/0 |
| QA-134 | club owner stat VoiceOver hints no longer read sample numbers when live data sho | 71db76090 | none | not proven | 5/5 |
| QA-135 | topic console: no fixed merchants or phones outside previews | e8d7bdb53 | none | not proven | 37/38 |
| QA-136 | merchant claim: no fixed stores in the live sheet | 5686ca796 | none | not proven | 16/16 |
| QA-137 | merchant apply: fields start empty in the live app | 4759ff893 | none | not proven | 4/6 |
| QA-138 | club office: live screens start empty; samples only for previews | 81ad8a999 | none | not proven | 133/136 |
| QA-139 | remove fixed phones and demo roam copy from live paths | c5c0bd1ff | none | not proven | 0/0 |
| QA-140 | legal page 呼叫 opens tel: and 复制号码 copies the number instead of only toasting | 30f0ceb33 | none | not proven | 5/5 |
| QA-141 | About reads version/build from the app bundle when the live settings omit them,  | 46b922b3d | none | not proven | 6/6 |
| QA-150 | Owners' bars over the kit fade now that #933, #935, #942 are in 27 | 141e9de7c,17dc8fa42,41ea35ddf | contract: test_safe_area_inset_footer.py, test_bottom_bar_fade.py / Swift (Xcode/Mac only, not run here): WalletCommerceTests.swift | not proven | 83/86 |
| QA-151 | post composer 取消 / 完成 closes one level | 307adfe53 | NEW test_qa_1226_guard_rest::test_qa_151_closing_the_post_composer_closes_one_level | proven | 1/1 |
| QA-152 | kit alert/action-sheet hosts present with SwiftUI alert/confirmationDialog; Lane | b822537ad | none | not proven | 4/6 |
| QA-153 | member profile ⋯ offers 拉黑 / 解除拉黑 | 17f3a7f8a | none | not proven | 25/25 |
| QA-154 | unfinished-roam banner shows the walk's saved distance, not the sample 1.4 km | 7351d6ed4 | NEW test_qa_1226_guard_people_amounts::test_qa_154_the_unfinished_walk_banner_shows_the_saved_distance | proven | 13/17 |
| QA-155 | exploration export counts the walks 漫游记录 lists | dc55ea324 | NEW test_qa_1226_guard_people_amounts::test_qa_155_the_export_counts_the_walks_the_history_lists | proven | 33/33 |
| QA-156 | 通知 rows show a short relative time and a preview line | 8c6c86a8d | none | not proven | 34/46 |
| QA-158 | 账号注销 precheck blocks club admins, not only owners | bc437b786,e9a3bdab0 | NEW test_qa_1226_guard_people_amounts::test_qa_158_account_deletion_blocks_club_admins_at_every_step | proven | 17/23 |
| QA-160 | Settings: 成为商家 intro links to the mini-program; merchant accounts get 切换到商家端 | 468658416 | none | not proven | 28/55 |
| QA-161 | club 进入频道: admit POST api/club/chat on the TEST host | 664f0d506,b46697ecd | none | not proven | 1/28 |
| QA-162 | 营销概览 / 预测 no longer ask a signed-in merchant to sign in | 641fa3fd9 | none | not proven | 6/6 |
| QA-163 | 发起协作邀请: an app-side refusal of the partner directory says 合作暂不可用, not 当前身份不能查看合作 | 4c4f78d55,9cb109bf4,bfbcf3d74 | contract: test_player_release_gate.py / Swift (Xcode/Mac only, not run here): MerchantBusinessListModelTests.swift, DeepLinkAndUniversalLinkSafetyAuditTests.swift | not proven | 24/28 |
| QA-164 | Invite share › 复制链接 writes the invite link to the pasteboard | 35a2258be,b4a1ffcf2 | none | not proven | 14/27 |
| QA-165 | report sheet: no reason preselected | 0d41572e8,0da866e6e,f27d60b84 | NEW test_qa_1226_guard_flows::test_qa_165_no_report_reason_is_chosen_for_the_reporter | proven | 3/4 |
| QA-166 | Integrated read contract: count the TEST-host signed-in route fence (28) | 0ad092014,882af805c | contract: test_integrated_read_composition.py | not proven | 31/32 |
| QA-167 | member profile ⋯ offers 拉黑 / 解除拉黑 | 17f3a7f8a,4105e9f6d | none | not proven | 33/34 |
| QA-168 | Leaving a DM brings the bottom dock back | 19a1e19fd,de1750e95 | none | not proven | 27/36 |
| QA-169 | DM: 发消息 on another member's profile; 新消息 lists recent direct chats live | 59bd8b133 | none | not proven | 34/40 |
| QA-170 | 帖文处置与申诉: live enforcement list and appeal, no fixture records on live data | 6224253ed | none | not proven | 98/99 |
| QA-171 | Profile name save: admit POST api/user/update on the TEST host; a gate refusal r | ae1d8697c | contract: test_profile_avatar.py | not proven | 1/1 |
| QA-172 | 附近的局: send GET /api/team/nearby without a location fix and for club accounts; na | 1835f39dc | none | not proven | 26/28 |
| QA-173 | Follow / fans counts stay counts in live sessions (no follow-list route) | 20576621f | none | not proven | 0/2 |
| QA-174 | Offline cold start keeps the signed-in session | f3fd7cbf9 | NEW test_qa_1226_guard_lost_data::test_qa_174_offline_cold_start_signs_in_with_the_cached_account | proven | 21/25 |
| QA-175 | Game import entry restored live; player template editor stays dark | ceb424661 | none | not proven | 18/27 |
| QA-180 | 发票详情: an overtaken detail read is not a failed one; captured-shape decode tests | 0a86a5ac3,0a872a9f1 | Swift (Xcode/Mac only, not run here): InvoiceLaunchServiceTests.swift | not proven | 53/53 |
| QA-181 | Leaving a DM brings the bottom dock back | de1750e95 | NEW test_qa_1226_guard_rest::test_qa_181_leaving_a_chat_brings_the_dock_back | proven | 23/24 |
| QA-182 | U10d: colour scheme follows the presented page's role (player dark, merchant lig | 1bebb37bf,4fd28e3fa | none | not proven | 75/83 |
| QA-183 | 首页 / 主页 stamp count reads the passport's stamp album total | 7ea453cbd | NEW test_qa_1226_guard_people_amounts::test_qa_183_home_and_profile_count_the_stamp_album | proven | 15/22 |
| QA-184 | 附近的局: dark, muted street map on the player side | 9f6f7c5c5 | none | not proven | 2/2 |
| QA-185 | 俱乐部设置 rows close the sheet before opening their page | e9f403be8 | none | not proven | 31/32 |
| QA-190 | DM send: admit api/im/send on the TEST host; a refused send reads as a failure,  | 78f501a7d | Swift (Xcode/Mac only, not run here): MessageActionTests.swift | not proven | 1/1 |
| QA-191 | club 进入频道: admit POST api/club/chat on the TEST host | b46697ecd | NEW test_qa_1226_guard_flows::test_qa_057_191_open_channel_goes_to_the_live_group_chat_for_members | proven | 0/0 |
| QA-192 | fix build: complaint history issue has no .unavailable case | 4736d1009,cf6cd6b41 | none | not proven | 2/6 |
| QA-193 | U10d: colour scheme follows the presented page's role (player dark, merchant lig | 1b24717b9,1bebb37bf,4fd28e3fa | none | not proven | 83/99 |
| QA-194 | 附近的局: the 重试 pill is never cut off by the map dock | 16bf8f069,3d1b8c6b0,9f6f7c5c5 | none | not proven | 18/18 |
| QA-195 | pkg19 logout/expiry test: read the whole logout() and expireIfMatching() bodies | 4e565ff5c,80b155551,d80cc82a2 | contract: test_pkg19_login_deletion_chain.py / Swift (Xcode/Mac only, not run here): CheinOpenRequestTests.swift | not proven | 21/24 |
| QA-196 | 商家工作台 更多 › 管理优惠券 / 收款账户 no longer crash for a missing AppSession | fe86db2fd | contract: test_qa196_session_environment.py | proven | 6/6 |
| QA-197 | Signed-in cold launch: the home waits for the session instead of flashing its er | 82b93b349 | NEW test_qa_1226_guard_flows::test_qa_197_the_home_waits_for_the_session_instead_of_failing | proven | 11/14 |
| QA-200 | forward AppSession into pushed stamp camera / poster destinations | cc140e038 | NEW test_qa_1226_guard_rest::test_qa_200_pushed_stamp_camera_and_poster_get_the_session | proven | 7/7 |
| QA-201 | activity-detail / official-detail show the live event, guests included | 3d3c51675,a5ae71257 | Swift (Xcode/Mac only, not run here): LiveDetail.swift, QA201LiveEventDetailTests.swift, QA201LiveEventReadTests.swift | not proven | 291/347 |
| QA-202 | fix the stale GLB-name and deregistration AppUnit tests | 98ca2cd3f,a155c5082 | Swift (Xcode/Mac only, not run here): AssetPointsAndOrderCancellationSectionViewTests.swift, TemplateScanModelPipelineTests.swift | not proven | 2/3 |
| QA-205 | no restore alert when the launch keychain read proves no session | 27da59e48 | NEW test_qa_1226_guard_flows::test_qa_205_only_a_locked_keychain_keeps_the_restore_alert | proven | 5/5 |
| QA-206 | 漫游 附近活动 agrees with 首页; 本城推荐 unchanged (MP shows a bundled catalog there) | 441c63c21,65f64286c | Swift (Xcode/Mac only, not run here): QA206RoamNearbyTests.swift | not proven | 16/25 |
| QA-207 | show a no-ticket viewer only the chapters the server unlocks | 7c6e5a63b | NEW test_qa_1226_guard_rest::test_qa_207_a_viewer_without_a_ticket_reads_only_unlocked_chapters | proven | 16/16 |
| QA-208 | remember an age-gate decline on the device | 144024eb4 | NEW test_qa_1226_guard_lost_data::test_qa_208_an_age_gate_decline_is_kept_on_the_device | proven | 1/1 |
| QA-209 | let the consent sheet scroll at accessibility sizes | 71dd813e5 | none | not proven | 3/3 |
| QA-210 | e2e-force-offline holds through 重试连接 and blocks the transport | abc91fe17 | none | not proven | 2/2 |
| QA-211 | no prototype lit counts or seeded notices outside previews | 947566b87 | none | not proven | 3/8 |
| QA-212 | the club home asks a guest to sign in instead of 俱乐部列表加载失败 | 44c379da1 | NEW test_qa_1226_guard_flows::test_qa_212_213_214_a_guest_is_asked_to_sign_in | proven | 1/1 |
| QA-213 | an unreadable community gate is not 社区暂未开放 for a guest | 87ba87cec | NEW test_qa_1226_guard_flows::test_qa_212_213_214_a_guest_is_asked_to_sign_in | proven | 2/2 |
| QA-214 | keep the pinned Lane G fallback line verbatim | 1f3bcd114,7fe2c880b | NEW test_qa_1226_guard_flows::test_qa_212_213_214_a_guest_is_asked_to_sign_in | proven | 6/9 |
| QA-215 | member and invoice MP pages ask a guest to sign in | a6b3bd0cb | Swift (Xcode/Mac only, not run here): GuestLinkGateTests.swift | not proven | 2/2 |
| QA-216 | official routes: guests read the public preset routes instead of failing before  | 41bf35c1e | Swift (Xcode/Mac only, not run here): ReviewedOrientOfficialRouteTests.swift, K60PresetContractTests.swift | not proven | 32/32 |
| QA-217 | video bounty (hidden in v1) no longer opens from a deep link or 我 | 572051833 | NEW test_qa_1226_guard_rest::test_qa_217_video_bounty_stays_closed_in_v1 | proven | 3/3 |
| QA-218 | Links: a page closed in 1.0 opens its parent, one column in the table | 59cdd2728,706dbe3e7,a802d84a7 | contract: test_links_native_pages.py / Swift (Xcode/Mac only, not run here): PassesNotSold.swift, MPParityDeepLinkRouteTests.swift, QA218PassesNotSoldTests.swift | not proven | 145/150 |
| QA-219 | align the ProjectEdit chapter tests with the MP contract | 9a5312359 | Swift (Xcode/Mac only, not run here): ProjectEditChapterAuthoringTests.swift, ProjectStoryVariableInsertionTests.swift | not proven | 0/0 |
| QA-220 | fix the stale GLB-name and deregistration AppUnit tests | 98ca2cd3f | Swift (Xcode/Mac only, not run here): AssetPointsAndOrderCancellationSectionViewTests.swift, TemplateScanModelPipelineTests.swift | not proven | 0/0 |
| QA-221 | U10: keep the tab bar hidden while a hiding page is below in the stack | 3d47891dc,b90f5cb2d | Swift (Xcode/Mac only, not run here): NavigationTests.swift | not proven | 0/10 |
| QA-223 | the search map opens centred on 上海 instead of 请先选择搜索中心 | c80ddd9bc | none | not proven | 1/3 |
| QA-226 | invalid or expired seat link shows 链接已失效 | 125122416 | Swift (Xcode/Mac only, not run here): GuestLinkGateTests.swift | not proven | 21/21 |
| QA-227 | offline banner sits under the header on every stack page | 511cafc61 | Swift (Xcode/Mac only, not run here): GuestLinkGateTests.swift | not proven | 41/41 |
| QA-230 | a guest's message pages say 登录后查看消息, not 消息暂不可用 | e3b3e63c2 | NEW test_qa_1226_guard_flows::test_qa_230_a_guest_reader_is_signed_out_not_unconfigured / Swift (Xcode/Mac only, not run here): MessagingHistoryCompositionTests.swift | proven | 1/1 |
| QA-231 | home and hidden-merchant deep links select the native 首页 tab | 9cffbd963,acb8c1af2 | none | not proven | 5/5 |
| QA-232 | home and hidden-merchant deep links select the native 首页 tab | 9cffbd963,acb8c1af2 | none | not proven | 5/5 |
| QA-233 | chein://mp/subpackageJourney/pages/xmas/index opens the Christmas hunt | f8357930d | none | not proven | 3/3 |
| QA-234 | guard iOS 26 chrome APIs for the CheinUI macOS build too | a82cb67ad | none | not proven | 6/6 |
| QA-240 | Roam sheets: title in the bar, one colour to the edge, as tall as their content | 1a313222d,6cd715d63 | none | not proven | 110/138 |
| QA-241 | roam-nearby map: the viewer is the system user location, in the map's datum | a69f19ead | Swift (Xcode/Mac only, not run here): MapDisplayDatumBundTests.swift | not proven | 1/1 |
| QA-242 | club member list: the viewer's level from the 主页 source | c35841888 | NEW test_qa_1226_guard_people_amounts::test_qa_242_the_viewers_own_level_comes_from_the_home_source | proven | 9/9 |
| QA-243 | 本团贡献榜: read api/club/leaderboard instead of 暂未开放 | 491b63422 | NEW test_qa_1226_guard_people_amounts::test_qa_243_the_contribution_board_reads_the_club_leaderboard | proven | 72/73 |
| QA-244 | club channel ⋯: the group channel menu, never the DM rows | dc5a0893a,e92d31df6 | Swift (Xcode/Mac only, not run here): IMConversationSafetyTests.swift | not proven | 51/51 |
| QA-245 | order 票种: the ticket type name, or no row | 8abff6dca | NEW test_qa_1226_guard_people_amounts::test_qa_245_an_unnamed_ticket_type_hides_its_row | proven | 7/8 |
| QA-246 | club channel ⋯: the group channel menu, never the DM rows | 1a39f4482,442e41c37,dc5a0893a | Swift (Xcode/Mac only, not run here): IMConversationSafetyTests.swift | not proven | 66/67 |
| QA-247 | offline banner: no cache time without cached content | 4acd38f9a | none | not proven | 0/0 |
| QA-255 | coupon validity: date and minute, never seconds | 772df5384 | NEW test_qa_1226_guard_people_amounts::test_qa_255_redeemed_coupon_times_stop_at_the_minute / Swift (Xcode/Mac only, not run here): CouponManagementTests.swift | proven | 3/4 |
| QA-256 | profile 举报: the 举报用户 page submits the live member report | 06f7080bb,09af6d25b,e4d949d82 | Swift (Xcode/Mac only, not run here): Contract.swift, SessionExpiryPresentationTests.swift, CheinDebugPageLinkTests.swift | not proven | 247/274 |
| QA-257 | qa: R16 fixes + DEBUG gameplay entry | 1a39f4482,e4d949d82 | Swift (Xcode/Mac only, not run here): SessionChromeTests.swift, PostAuthorTests.swift, SessionExpiryPresentationTests.swift | not proven | 205/224 |
| QA-258 | club 帖文: the post read lease covers every signed-in role (merchant included), so | 919583ef5 | none | not proven | 1/1 |
| QA-259 | qa: R16 fixes + DEBUG gameplay entry | 24a8fa0e0,e4d949d82 | Swift (Xcode/Mac only, not run here): Contract.swift, SessionExpiryPresentationTests.swift, CheinDebugPageLinkTests.swift | not proven | 215/236 |
| QA-260 | qa: R16 fixes + DEBUG gameplay entry | 35fdf80f1,8fda46a81,e4d949d82 | Swift (Xcode/Mac only, not run here): Contract.swift, RoamPassportServerHistoryHostTests.swift, AcceptanceR2TestHostRouteTests.swift | not proven | 222/252 |
| QA-261 | qa: R16 fixes + DEBUG gameplay entry | 6e0bd3a6d,e4d949d82 | Swift (Xcode/Mac only, not run here): RoamPassportServerHistoryHostTests.swift, RoamPassportToolsTests.swift, SessionExpiryPresentationTests.swift | not proven | 201/221 |
| QA-270 | qa: R16 fixes + DEBUG gameplay entry | e4d949d82 | Swift (Xcode/Mac only, not run here): CheinDebugPageLinkTests.swift, SessionExpiryPresentationTests.swift, RoamFinishedHistoryTests.swift | not proven | 199/218 |
| QA-271 | Large text on home and profile, dialogs at their row, one sheet look in settings | 57f5ebbdf,e4d949d82 | Swift (Xcode/Mac only, not run here): SessionExpiryPresentationTests.swift, CheinDebugPageLinkTests.swift, RoamFinishedHistoryTests.swift | not proven | 389/423 |
| QA-273 | qa: R16 fixes + DEBUG gameplay entry | e4d949d82 | Swift (Xcode/Mac only, not run here): SessionExpiryPresentationTests.swift, CheinDebugPageLinkTests.swift, RoamFinishedHistoryTests.swift | not proven | 199/218 |
| QA-290 | qa: let the scan kit reach its scripted scan under --fixture-world | 0e1fa8ad3,8f729f96f,e4d949d82 | Swift (Xcode/Mac only, not run here): L13FixtureTicketsTests.swift, L13TicketAccessTests.swift, FixturePagesTests.swift | not proven | 222/241 |
| QA-310 | club detail mini-program link opens the native club page | c5a5ec8c5 | Swift (Xcode/Mac only, not run here): GuestLinkGateTests.swift | not proven | 3/9 |
| QA-311 | 消息 ⋯ (好友, 举报结果) only for a signed-in account | 2af30fe92 | Swift (Xcode/Mac only, not run here): GuestLinkGateTests.swift | not proven | 3/3 |
| QA-312 | 消息 ⋯ (好友, 举报结果) only for a signed-in account | 15e457bec,2af30fe92 | Swift (Xcode/Mac only, not run here): GuestLinkGateTests.swift | not proven | 18/18 |
| QA-313 | search map opens on the 首页 city, no typed coordinates | 3f2033068 | Swift (Xcode/Mac only, not run here): GuestLinkGateTests.swift | not proven | 29/29 |
| QA-314 | sign-in form shows one back button | 89abde61f | Swift (Xcode/Mac only, not run here): SignInBackTests.swift, GuestLinkGateTests.swift | not proven | 4/4 |
| QA-315 | U10 the sign-in form gets the dock slot | 5c836657a,db2a4e573 | Swift (Xcode/Mac only, not run here): CheinFormDockRuleTests.swift | not proven | 105/106 |
| QA-317 | qa type kit ends editing on submit | 0495f2d83 | NEW test_qa_1226_guard_lost_data::test_qa_317_the_typed_answer_kit_submits_and_ends_editing | proven | 9/10 |
| QA-318 | qa classify result counts and names only the wrong rows | 31b97d9b9 | Swift (Xcode/Mac only, not run here): KitRulesTests.swift | not proven | 16/17 |
| QA-325 | Kits: sort counts pairs, one main button, dimmed disabled buttons, dice/coin sho | 2801bece3 | Swift (Xcode/Mac only, not run here): KitRulesTests.swift | not proven | 57/62 |
| QA-326 | Kits: sort counts pairs, one main button, dimmed disabled buttons, dice/coin sho | 2801bece3 | none | not proven | 57/62 |
| QA-327 | Kits: sort counts pairs, one main button, dimmed disabled buttons, dice/coin sho | 2801bece3 | none | not proven | 57/62 |
| QA-330 | qa pref kit gives each question its own answers | 271ccc69d | NEW test_qa_1226_guard_lost_data::test_qa_330_each_preference_question_has_its_own_answers | proven | 2/2 |
| QA-331 | qa 继续 no longer claims a kit was saved | e90f229a0 | none | not proven | 2/2 |
| QA-332 | qa play notes go away by themselves | 50357e14c | Swift (Xcode/Mac only, not run here): KitRulesTests.swift | not proven | 11/11 |
| QA-333 | qa photo source dialog uses the label colour, at its button | d9dbecf03 | none | not proven | 8/8 |
| QA-334 | qa play kits show one retry control at a time | d5b83fa73 | Swift (Xcode/Mac only, not run here): KitRulesTests.swift | not proven | 25/25 |
| QA-335 | qa play kits show one retry control at a time | d5b83fa73 | Swift (Xcode/Mac only, not run here): KitRulesTests.swift | not proven | 25/25 |
| QA-336 | Check that CheinHost has every privacy usage text | 3e1011e04,e9e27fe10 | contract: test_chein_host_usage_strings.py | not proven | 0/0 |
| QA-337 | qa walk kit says it syncs iPhone steps | 669783d2c | none | not proven | 2/2 |
| QA-338 | qa D20 title no longer shows a fixed difficulty | 61d26cb31 | none | not proven | 2/2 |
| QA-339 | Kits: sort counts pairs, one main button, dimmed disabled buttons, dice/coin sho | 2801bece3 | Swift (Xcode/Mac only, not run here): KitRulesTests.swift | not proven | 57/62 |
| QA-343 | Sign-in: say that the code was not sent, keep the reason of a refusal | 6c33836cc,738384e80 | Swift (Xcode/Mac only, not run here): AuthChannelCoordinatorTests.swift, AccountPhoneLinkTests.swift, AuthChannelServiceTests.swift | not proven | 24/26 |
| QA-348 | City games: the round button goes while a game sheet is open | 808d8556c | contract: test_city_shell.py | not proven | 1/2 |
| QA-349 | the reason for hiding the outer back button, as the rulebook asks | 17b4b3692,53de36dc0,73211f037 | Swift (Xcode/Mac only, not run here): NavigationTests.swift | not proven | 94/115 |
| QA-361 | Theme editor: preview grows with its content, solid CTA bar, 圣诞 note only for 星尘 | 7a403ae96 | none | not proven | 8/8 |
| QA-362 | Theme editor: preview grows with its content, solid CTA bar, 圣诞 note only for 星尘 | 7a403ae96 | none | not proven | 8/8 |
| QA-371 | fix(club): open a club's theme rows on the theme page | 7352d7bb5 | none | not proven | 7/8 |
| QA-372 | club-detail: nothing false in live (composer, reports, QR, invite row, rejection | 7352d7bb5,a93e644be | none | not proven | 47/55 |
| QA-373 | Large text on home and profile, dialogs at their row, one sheet look in settings | 57f5ebbdf | none | not proven | 190/205 |
| QA-376 | Large text on home and profile, dialogs at their row, one sheet look in settings | 57f5ebbdf | none | not proven | 190/205 |
| QA-377 | Posts: at large text sizes the actions wrap, so no icon covers a count | 4a34e8175 | none | not proven | 49/54 |
| QA-378 | Large text on home and profile, dialogs at their row, one sheet look in settings | 57f5ebbdf | none | not proven | 190/205 |
| QA-379 | Entry code: a ticket without a code keeps its bar and leads to the wallet | 60eb290a3 | Swift (Xcode/Mac only, not run here): L13TicketAccessTests.swift | not proven | 9/14 |
| QA-381 | qa: stop page opens with the task, one submit button, single-line answer field | 0f9a1d2b4 | contract: test_play_task_outcome_journey.py / Swift (Xcode/Mac only, not run here): PlayTaskOutcomeCardRuleTests.swift | not proven | 45/46 |
| QA-382 | fix(play): unlocked hint and owned clue text shown at once, no dust cover | 063cca8fd | contract: test_qa382_qa096_play_hint_and_request_number.py | not proven | 4/4 |
| QA-384 | fix(orders): order detail reads again on every return; tidy doc comment and blan | 1655a098f,57b55ddb0,7198e5dcd | Swift (Xcode/Mac only, not run here): L13NoSampleLiveTests.swift, PlayerTimeZoneLiveTests.swift | not proven | 193/214 |
| QA-385 | test(orders): no sample with live data, every state reads, 查看记录 opens the play | 1655a098f,57b55ddb0,724169807 | Swift (Xcode/Mac only, not run here): L13NoSampleLiveTests.swift, PlayerTimeZoneLiveTests.swift | not proven | 73/83 |
| QA-386 | Theme page: share, history and report open after the menu has closed | 63e2817ec,6d5b46f55,85ceaa891 | contract: test_menu_from_menu_1224.py, test_u3_report_opens_1224.py / Swift (Xcode/Mac only, not run here): U3ChatLiveTests.swift | not proven | 39/41 |
| QA-387 | L15Account: rows at accessibility sizes stack, titles never break inside a word | 820301c48 | Swift (Xcode/Mac only, not run here): RowTitleTests.swift | not proven | 60/61 |
| QA-389 | six server category names get the app's English | a6380e631 | Swift (Xcode/Mac only, not run here): L02CategoryEnglishTests.swift | not proven | 3/3 |
| QA-390 | Club page: a menu row acts after its sheet has closed | 595ef0c77,684af0e2a,8195aade1 | contract: test_event_report_opens_1224.py, test_u3_menus_pins_1224.py / Swift (Xcode/Mac only, not run here): Contract.swift, SendToChat.swift | not proven | 37/41 |
| QA-392 | Links: club money pages open their club, the post list opens the feed (review of | 741fa4a20 | contract: test_links_native_pages.py / Swift (Xcode/Mac only, not run here): MPParityDeepLinkRouteTests.swift | not proven | 12/12 |
| QA-394 | 发布活动: menus, dialogs, messages and the photo library open on the step on top; th | 8e3f9c109 | Swift (Xcode/Mac only, not run here): Contract.swift, MPFirstPublishTopicSendApprovalsTests.swift | not proven | 41/46 |
| QA-404 | remoteURL is nonisolated, L01Cover calls it outside a view | 479eb6797,a7217056d | Swift (Xcode/Mac only, not run here): LiveCoverTests.swift, L02LivePictureTests.swift, L13CoverPictureTests.swift | not proven | 28/38 |
| QA-405 | Batch 14: --e2e-release-routes runs a debug build under Release route rules | 75c12df2a | none | not proven | 1/1 |
| QA-406 | Guests read the posts tab; likes, reports and blocks open sign-in | c4a9ac5a7 | Swift (Xcode/Mac only, not run here): GuestPostsTests.swift, SquareTests.swift | not proven | 41/42 |
| QA-410 | fix(play): pushed play pages get their live values | 25d063caa | contract: test_runtime_dependency_wiring.py / Swift (Xcode/Mac only, not run here): RuntimeDependencyAppTests.swift | not proven | 34/34 |
| QA-412 | fix(play): the photo check is off in every market in 1.0 review) | 1b29e64fd,21703ac2f,21a57c5cf | contract: test_photo_check_player_market.py / Swift (Xcode/Mac only, not run here): PhotoCheckAgreementTests.swift, PhotoConsentPromptTests.swift | not proven | 326/405 |
| QA-413 | US players read their own market's facts | 262c76f6c | Swift (Xcode/Mac only, not run here): SettingsNativeTests.swift | not proven | 25/30 |
| QA-414 | support sheets offer only what works for the player | 262c76f6c,a4e22ee05,bfd319d92 | contract: test_support_contact_copy.py / Swift (Xcode/Mac only, not run here): SupportContactTests.swift, AboutScreenTests.swift, UserMarketMemoryTests.swift | not proven | 102/113 |
| QA-415 | US players read their own market's facts | 262c76f6c | Swift (Xcode/Mac only, not run here): SettingsNativeTests.swift | not proven | 25/30 |
| QA-416 | L11: no lane back beside the system back on pushed official ops | 9cca98258,9e7551385,d2b43e819 | Swift (Xcode/Mac only, not run here): OneBackArrowTests.swift | not proven | 18/18 |
| QA-418 | City games: hide the round button while a chapter cover is shown | e4d1f847e | contract: test_city_shell.py | not proven | 1/1 |
| QA-419 |  | — | Swift (Xcode/Mac only, not run here): PhotoCheckAgreementTests.swift | not proven | 0/0 |
| QA-420 | 投诉建议 opened while the checkout is still reading does not leave name and phone em | 32c6d3532,7c2302f40 | contract: test_support_contact_copy.py | not proven | 11/11 |
| QA-423 | an activity id without a month is looked up in the calendar's months; a failed m | 0454c3bcc,048c69292,2eae3c5cd | Swift (Xcode/Mac only, not run here): ClubEventLookupTests.swift | not proven | 130/139 |
| QA-427 | Frame: tab bar 22 pt above the screen edge, kit fades on bottom bars, launch not | 73cdc97c1 | Swift (Xcode/Mac only, not run here): SessionExpiryPresentationTests.swift | not proven | 32/32 |
| QA-432 | 使用数据 switch admitted in Release, off until the person says yes (27c point 1, | d5df2155d | contract: test_privacy_usage_data_signin_sync.py / Swift (Xcode/Mac only, not run here): CB93RouteAdaptationTests.swift, ChinaReviewedRouteCapabilityTests.swift, ClubPlayerFlowTests.swift | not proven | 29/29 |
| QA-433 | Kit switch: 44 pt touch target centred on the switch, the row toggles it (not a  | c39ed2434 | contract: test_chein_switch_states.py / Swift (Xcode/Mac only, not run here): CheinSwitchTargetTests.swift | not proven | 36/37 |
| QA-434 | Play link: a guest reads 登录后查看, not 登录已过期 | 350ae04e7 | Swift (Xcode/Mac only, not run here): L19LiveRefreshTests.swift | not proven | 7/7 |
| QA-436 | Sign-in: say that the code was not sent, keep the reason of a refusal | 738384e80 | Swift (Xcode/Mac only, not run here): AuthChannelCoordinatorTests.swift, AccountPhoneLinkTests.swift, AuthChannelServiceTests.swift | not proven | 17/17 |
| QA-437 | Sign-up sheet and old event pages follow the event time rule | 5377e45c0,d16a0ced9,f3d6b0af2 | contract: test_g4_known_gaps.py / Swift (Xcode/Mac only, not run here): CheinZoneTests.swift, EventOpsLiveTests.swift, L13CompanionSeatTests.swift | not proven | 56/56 |
| QA-439 | Uploads: accept photo links from the live photo store the line of #1180 for 28) | 274694cb3,6c215879d | none | not proven | 0/0 |
| QA-440 | Uploads: an unclear cover answer never locks the next one http answers of the bu | 71a691499 | Swift (Xcode/Mac only, not run here): ActivityCoverAuthoringOwnerTests.swift, ActivityCoverAuthoringTests.swift, ProjectTopicImageUploadTests.swift | not proven | 33/34 |
| QA-442 | 我的 shows the order word of the ticket | 081e6eaa5,59c1d9f48 | contract: test_me_order_words_1224.py, test_u3_order_words_1224.py | not proven | 20/22 |
| QA-443 | 隐私保护: the usage switch and the consent records read the real answers | 849eb24c3 | Swift (Xcode/Mac only, not run here): PrivacyAnalyticsPreferenceTests.swift, PlayGapOwnerGrantTests.swift, WP07CommerceLeaseTests.swift | not proven | 11/11 |
| QA-444 | 隐私保护: the usage switch and the consent records read the real answers | 849eb24c3 | Swift (Xcode/Mac only, not run here): K60ComplianceContractTests.swift, PlayGapOwnerGrantTests.swift, WP07CommerceLeaseTests.swift | not proven | 11/11 |
| QA-445 | Publish event: the template is optional, the place goes out with its map point | 47bb0cab7 | contract: test_activity_publishing_wizard.py / Swift (Xcode/Mac only, not run here): L18TopicSendLiveTests.swift, ActivityPublishingWizardValidationPresentationTests.swift, ActivityEditingTests.swift | not proven | 33/33 |
| QA-446 | Publish event: the template is optional, the place goes out with its map point | 47bb0cab7 | contract: test_activity_publishing_wizard.py / Swift (Xcode/Mac only, not run here): L18TopicSendLiveTests.swift, ActivityPublishingWizardValidationPresentationTests.swift, ActivityEditingTests.swift | not proven | 33/33 |
| QA-447 | Publish event: the template list is read again each time its sheet opens | 803c84107 | NEW test_qa_1226_guard_lost_data::test_qa_447_the_template_sheet_reads_the_list_again_and_keeps_rows_on_failure | proven | 5/5 |
| QA-449 | Play: a stop with only a check or plain settings can be reached | 251c99106 | Swift (Xcode/Mac only, not run here): AcceptanceR2PlayAnswerTests.swift | not proven | 11/11 |
| QA-450 | Play: a wrong answer says only 答案不正确, beside 提交 | c902bcdbf | NEW test_qa_1226_guard_flows::test_qa_450_a_wrong_answer_stands_beside_submit_without_the_recovery_row | proven | 4/7 |
| QA-452 | Tasks: no 还能错 counter once the task is done | accd5fd59 | contract: test_games_kits_b_1224.py | not proven | 1/1 |
| QA-453 | points read on the phone's clock, theme tickets in the event's zone | cb144fc13 | Swift (Xcode/Mac only, not run here): PlayerTimeZoneLiveTests.swift | not proven | 7/7 |
| QA-454 | Later stops of an ordinary route show their lock and the stop to do first | 0b1a7cba6,bb21a6a19 | Swift (Xcode/Mac only, not run here): AcceptanceR2PlayAnswerTests.swift | not proven | 15/15 |
| QA-455 | Play: the run panel shows on story routes, the result follows the last stop | 00d95f877 | NEW test_qa_1226_guard_flows::test_qa_455_story_routes_never_wait_for_a_title_card | proven | 10/10 |
| QA-456 | Play: the run panel shows on story routes, the result follows the last stop | 00d95f877 | none | not proven | 10/10 |
| QA-457 | Play: the run panel shows on story routes, the result follows the last stop | 00d95f877 | NEW test_qa_1226_guard_flows::test_qa_457_the_result_follows_the_last_stop_opened_from_the_map | proven | 10/10 |
| QA-458 | Home counts unfinished tickets; medal days on the phone clock | 0a5fc8814 | Swift (Xcode/Mac only, not run here): TicketWalletUsableTests.swift, PlayerTimeZoneLiveTests.swift | not proven | 6/6 |
| QA-459 | Home counts unfinished tickets; medal days on the phone clock | 0a5fc8814 | Swift (Xcode/Mac only, not run here): PlayerTimeZoneLiveTests.swift, TicketWalletUsableTests.swift | not proven | 6/6 |
| QA-460 | a real theme promises no stamps the server does not count | 7025f08a8 | contract: test_u3_live_seals_1224.py, test_u3_native_themes_1224.py | proven | 2/2 |
| QA-464 | My projects lists what the host published | 03e4739ba | Swift (Xcode/Mac only, not run here): CreatorContentTests.swift, TemplateShelfReadTests.swift | not proven | 29/29 |
| QA-465 | Publish event: the stored cover shows, publish stays off the ticket form | 9117a2799 | NEW test_qa_1226_guard_lost_data::test_qa_465_the_stored_cover_is_drawn_from_its_address | proven | 2/4 |
| QA-466 | Publish form: 完成 closes the keyboard on the ticket step | 9117a2799,acde7245f | NEW test_qa_1226_guard_flows::test_qa_466_the_ticket_step_has_done_and_no_publish_over_the_keyboard | proven | 27/29 |
| QA-467 | Event page: the meeting-point sheet gets the full address and the map point | 9b0d749b7 | contract: test_u3_live_address_sheet.py, test_u3_l11_live_empty_states.py / Swift (Xcode/Mac only, not run here): QA201LiveEventDetailTests.swift | not proven | 10/10 |
| QA-468 | Editing a theme with uploaded pictures can be saved: signatures are no conflict | 781d3ea7b,d4680bb6a | contract: test_operation_http_adapters.py, test_project_cloud_draft_intent.py, test_project_edit_contracts.py, test_project_edit_v2_contract.py / Swift (Xcode/Mac only, not run here): ActivityEditingTests.swift, K60ActivityEditPublishContractTests.swift, ProjectEditTests.swift | not proven | 39/51 |
| QA-470 | Free orders: support instead of a cancel the server refuses; the route page open | 7f3245ed9,9445a4fa3,fbf2d136b | contract: test_u3_qa470_472_1224.py, test_u3_qa493_1225.py, test_u3_checkout_wechat_missing.py / Swift (Xcode/Mac only, not run here): TicketFocusTests.swift | not proven | 51/54 |
| QA-472 |  | — | Swift (Xcode/Mac only, not run here): U3ChatLiveTests.swift | not proven | 0/0 |
| QA-473 | Words in the bar stand on one line | c58408a70 | contract: test_one_bar_1224.py | not proven | 7/7 |
| QA-474 | Publish event from a link: one way out | 2cc180e67 | NEW test_qa_1226_guard_flows::test_qa_474_a_publish_page_from_a_link_has_one_way_out | proven | 7/7 |
| QA-475 | Club page: the join button does not show through a menu | 09009add6 | NEW test_qa_1226_guard_rest::test_qa_475_a_menu_over_the_club_page_hides_the_join_button | proven | 2/2 |
| QA-476 | Chat being opened keeps 发消息… in its bar, not 会话不可用 | ce0fc2694 | contract: test_u3_qa470_472_1224.py | not proven | 5/5 |
| QA-477 | the media card on the privacy page keeps its full width | da456ea5a | contract: test_media_card_width_1224.py | not proven | 6/6 |
| QA-479 | Theme editor: an own draft is saved as a draft | 20668f5df | NEW test_qa_1226_guard_lost_data::test_qa_479_an_own_draft_in_edit_mode_is_saved_not_sent_to_review | proven | 7/7 |
| QA-481 | Theme editor: parts the server refuses to change are not opened | 3c32f0bf9 | contract: test_l18_theme_editor_lock.py | proven | 13/17 |
| QA-482 | the check opens right after the arrival that asks for it | 87e4af1c1,918a6cb94 | contract: test_live_stop_page_hosts.py, test_journey_check_cancelled_entry.py / Swift (Xcode/Mac only, not run here): PlayReadCompositionTests.swift, TicketWalletPlayEntryTests.swift, JourneyContentTests.swift | not proven | 24/27 |
| QA-483 | a finished play is 已完成 on 我的参与 | 07dcab02b | contract: test_w2_04_participation.py / Swift (Xcode/Mac only, not run here): ParticipationLiveActions.swift, ParticipationParityTests.swift | not proven | 10/11 |
| QA-484 | A save without a review task counts only when it isn't public | 69c2992d1,cdafbd55b,f74783e9b | Swift (Xcode/Mac only, not run here): ProjectSubmissionAcknowledgmentTests.swift, ProjectEditStoryContractTests.swift | not proven | 18/18 |
| QA-485 | Theme editor: a held save counts as saved, 放弃 drops the change | f74783e9b | NEW test_qa_1226_guard_lost_data::test_qa_485_discard_drops_the_device_copy_of_an_own_theme; test_qa_1226_guard_lost_data::test_qa_485_reopening_reads_the_server_copy_again / Swift (Xcode/Mac only, not run here): ProjectSubmissionAcknowledgmentTests.swift | proven | 17/17 |
| QA-486 | publish-activity: a host at the event limit can still edit | 12ef5d332 | NEW test_qa_1226_guard_flows::test_qa_486_editing_an_event_skips_the_new_event_precheck | proven | 12/12 |
| QA-487 | Free play form ends on the approved success page; values in rows are drawn | 9b40b02dd | contract: test_u3_qa487_488_1225.py / Swift (Xcode/Mac only, not run here): TopicSelfPlayFlowTests.swift | not proven | 98/106 |
| QA-488 | Free play form ends on the approved success page; values in rows are drawn | 9b40b02dd | contract: test_u3_qa487_488_1225.py / Swift (Xcode/Mac only, not run here): TopicSelfPlayFlowTests.swift | proven | 98/106 |
| QA-489 | The host's own event offers 取消活动并退款, never a sign-up | ba4a3682c | Swift (Xcode/Mac only, not run here): QA201LiveEventDetailTests.swift | not proven | 91/103 |
| QA-491 | Theme draft saved to the cloud reopens as saved | 41c2d8176 | NEW test_qa_1226_guard_lost_data::test_qa_491_the_copy_of_a_cloud_save_reopens_as_saved / Swift (Xcode/Mac only, not run here): L18TopicSendLiveTests.swift | proven | 9/9 |
| QA-492 | my-projects and project-detail draw a new read over shown rows | 329ac4c4c | none | not proven | 8/8 |
| QA-493 | Free orders: support instead of a cancel the server refuses; the route page open | 9445a4fa3 | contract: test_u3_qa493_1225.py | proven | 23/23 |
| QA-494 | the shorter texts of the result card | 48d953fc8,69821b889 | contract: test_play_task_outcome_journey.py | not proven | 11/11 |
| QA-495 | Host cancel from the event page sends form fields, as the server reads them | 2ed5e8cc4 | Swift (Xcode/Mac only, not run here): ReviewedOrientOfficialRouteTests.swift, ActivityHostCancelTests.swift, K60ActivityContractTests.swift | not proven | 29/29 |
| QA-496 | Sign-up form: no idle waitlist block, saved phone masked in the last question | 887e2e858 | contract: test_u3_qa496_1225.py | proven | 6/6 |
| QA-497 |  | — | contract: test_badge_category_words_1225.py, test_one_badge_wall_1225.py | not proven | 0/0 |
| QA-498 |  | — | contract: test_badge_category_words_1225.py | not proven | 0/0 |
| QA-499 | Post editor: the keyboard closes before the drafts page opens | 3dfd06039 | contract: test_u3_qa499_1225.py | not proven | 1/1 |
| QA-501 | close the keyboard before a page is pushed | ad6c81809 | contract: test_u3_qa501_1225.py | not proven | 9/9 |
| QA-502 | pause and end a walk while GPS is awaited | 5f97a9fb9 | Swift (Xcode/Mac only, not run here): RoamLiveSessionTests.swift | not proven | 16/16 |
| QA-503 | a walk keeps saving while the phone is locked | 9633734be | contract: test_roam_experience_contracts.py / Swift (Xcode/Mac only, not run here): RoamLiveSessionTests.swift | not proven | 10/10 |
| QA-506 | Roam: a second walk starts after a finished one; the start page rereads the open | 7f0d4bd78 | Swift (Xcode/Mac only, not run here): RoamLiveSessionTests.swift | not proven | 17/17 |
| QA-507 | Roam: a second walk starts after a finished one; the start page rereads the open | 7f0d4bd78 | Swift (Xcode/Mac only, not run here): OpenRowsTests.swift, RoamLiveSessionTests.swift | not proven | 17/17 |
| QA-508 | scrolling closes the keyboard in the cancel form; a free event names no refund | b8562bcd6 | contract: test_u3_qa508_1225.py | proven | 12/12 |
| QA-509 | a tap anywhere in the message field's pill opens the keyboard | d72a44560 | contract: test_u3_qa509_1225.py | not proven | 3/3 |
| QA-510 | the own name on a post opens the own page with a back | 3d1d74e31 | contract: test_u3_qa510_1225.py | not proven | 2/2 |
| QA-511 |  | — | contract: test_profile_post_time_1225.py | not proven | 0/0 |
| QA-512 | the sign-up total is in yuan when the quote names no currency | 0cd1591f2 | contract: test_u3_qa512_1225.py / Swift (Xcode/Mac only, not run here): RegistrationUIFormTests.swift | proven | 11/11 |
| QA-514 | Theme draft: a save after an app restart keeps what the page does not show | 49886a412 | NEW test_qa_1226_guard_lost_data::test_qa_514_515_the_row_map_travels_with_every_local_copy / Swift (Xcode/Mac only, not run here): L18TopicSendLiveTests.swift | not proven | 54/56 |
| QA-515 | Theme draft: compare with the last written page, learn stop ids in the sent orde | 49886a412,83d7f2a15 | NEW test_qa_1226_guard_lost_data::test_qa_514_515_the_row_map_travels_with_every_local_copy / Swift (Xcode/Mac only, not run here): L18TopicSendLiveTests.swift | proven | 109/111 |
| QA-516 |  | — | contract: test_growth_badges_1225.py | not proven | 0/0 |
| QA-517 |  | — | Swift (Xcode/Mac only, not run here): CurrentAccountTests.swift, OwnAccountRefreshOrderingTests.swift, CNAccountSessionServiceTests.swift | not proven | 0/0 |
| QA-520 | Play games: the start button no longer depends on a kicker line; no empty header | 532bfd25f | left to the QA-520/523 agents / Swift (Xcode/Mac only, not run here): NativeGameSensorKitTests.swift | not proven | 97/97 |
| QA-521 | the waitlist of a full event can be reached | fd5daef81 | contract: test_u3_qa521_1225.py / Swift (Xcode/Mac only, not run here): RegistrationWaitlistFlowTests.swift, QA201LiveEventDetailTests.swift | proven | 82/82 |
