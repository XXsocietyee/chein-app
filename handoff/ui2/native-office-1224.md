# Club office · native behaviour (column D) · 12-24

Read from the code on `ui/std-office-native-1224` (base `ui/batch-1222-b28` + #1034 + #1061). Nothing compiled or run here.
Columns: 1 back and swipe · 2 sheets · 3 Dynamic Type AX5 · 4 VoiceOver · 5 haptics · 6 keyboard · 7 pull to refresh.
Lines are as they were before the repair, at `35e4aa493`.

| page | 1 | 2 | 3 | 4 | 5 | 6 | 7 | failures and repairs |
|---|---|---|---|---|---|---|---|---|
| club-workbench | pass | n/a | pass | pass | pass | n/a | fixed | 7: `WorkbenchScreen.swift:73` no pull; 选择俱乐部 reads the clubs again keeping the list (54cc573c9, ead671ded). With one club the page is that club's detail, where this shell and its pull never show. |
| club-checkin | pass | pass | fixed | fixed | pass | n/a | fixed | 3: `CheckinScreen.swift:512` session and order line cut at one line; 4: `CheckinScreen.swift:526` order row read the theme only; 7: `CheckinScreen.swift:192` no pull, and a read replaced the record with the loading state (54cc573c9) |
| club-customers | pass | n/a | fixed | pass | pass | fixed | fixed | 3: `CustomersScreen.swift:478`, `:482` name and summary cut at one line; 6: `OfficeChrome.swift:333` keyboard did not close by scrolling; 7: `CustomersScreen.swift:156` no pull (54cc573c9) |
| club-customer-detail | fixed | n/a | pass | pass | pass | fixed | fixed | 1: `CustomerDetailScreen.swift:80` the system back dropped a changed 标签与备注 draft without asking; now the bar arrow asks 放弃修改？ (放弃 / 继续编辑) and the edge swipe is off while the draft differs (`OfficePage.asksBeforeLeaving`, ead671ded); 6: `OfficeChrome.swift:333`; 7: `CustomerDetailScreen.swift:80` no pull; the pull returns at once while editing (54cc573c9, ead671ded) |
| club-event-ops | fixed | fixed | pass | pass | pass | fixed | fixed | 1: `EventOpsScreen.swift:293` the hub always hid the system back and the swipe and asked 放弃未提交的排期？ with an untouched form; 2: `OfficeChrome.swift:1133`, `EventOpsScreen.swift:2265`–`:2304` pickers fixed at half / large; 6: `EventOpsParts.swift:192` number pad with no way to close it, `OfficeChrome.swift:333`; 7: `EventOpsScreen.swift:350` no pull (54cc573c9) |
| club-governance | pass | fixed | fixed | pass | pass | pass | fixed | 2: `GovernanceScreen.swift:496`–`:523` pickers fixed at half / large; 3: `GovernanceScreen.swift:311`–`:343` record name, facts and note cut at one line, three columns squeezed; 7: `GovernanceScreen.swift:130` no pull (54cc573c9) |
| club-live-board | pass | pass | fixed | pass | pass | n/a | fixed | 3: `LiveBoardScreen.swift:232`, `:242` title cut at one line, `:260` three figures squeezed side by side; 7: `LiveBoardScreen.swift:50` no pull (54cc573c9) |

Pull to refresh (review of `d6eab050f`): a choice (成员, 转让对象, 主题, 解封) is kept by its id over a read in another order and emptied when the id is gone; a failed read keeps what is on screen and says 刷新失败，请重试, while a refusal (no permission, record gone, no club) still changes the page; the refresh modifier stays attached for the whole life of a live page (ead671ded).

Also checked: no page carries its load task on a view that starts empty (`Group { if … }.task {}`); the loads sit on `OfficePage`, `ZStack` or the board's `ScrollView`.

## Kit gaps (CheinDesign)

- No keyboard accessory for number pads. The lane draws its own 完成 (`L09NumberPadDone`, `EventOpsParts.swift`). Needed: one kit modifier for a 完成 over the keyboard, so every number field closes the same way.
- `CheinPaperSegmented` and the stamp row in 队伍状态 keep a fixed size at AX5 (`.dynamicTypeSize(.accessibility3)`, `.large`). Left as is: they are kit and lane rules on purpose; worth a look on a phone.

## Only a phone can tell

- Whether the edge swipe comes back on 活动运营 the moment 取消 goes away, and stays off while it shows.
- The picker sheets' height by content (`cheinSheetBody`) and the scroll inside them at AX5.
- That no field sits under the keyboard: the 活动运营 form with its pinned 提交 bar, 标签与备注 on 客户, the reason fields in sheets.
- 完成 over the number pad on 场次数, 容量 and 候补认领时长.
- Pull to refresh beside the large title, and over the live board's 15 s poll.
- VoiceOver order and wording on every row, and the haptics with 触感反馈 on and off.
