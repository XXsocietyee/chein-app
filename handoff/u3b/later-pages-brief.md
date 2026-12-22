You are a senior iOS engineer (SwiftUI, Apple Design Award level) on XXsocietyee/chein-app. One pull request with SMALL improvements to nine pages that already exist: team-create, checkout-success, ticket-detail, city-picker, topic-list, club-transfer, club-ai-plan, impact-month, impact-memory.

BRANCH
- git fetch origin ui/batch-1222-b11 (63fbc34bf or newer) and create ui/u3-later-pages-1222 from it. You may push only to ui/u3-later-pages-1222.
- Open a DRAFT pull request against ui/batch-1222-b11 right after the first commit, title "[WIP] ui(u3): small improvements on nine pages". Commit and push after EVERY step (your machine can stop at any moment). Put [skip ci] in every commit title.
- Commits end with: Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
- The repository is PUBLIC: no keys, no personal data, no server addresses, no pictures from other apps.

RULES (binding)
- The mini-program layout stays. These are small improvements, not a redesign. Do not add sections, cards or explanations.
- Black / white / grey only. Red only for destructive actions; green only where a state really is "ready". The neutral palette is already in CheinDesign: use its tokens, never a colour of your own. Never edit CheinUI/Sources/CheinDesign. If a token is missing, say so in the PR.
- Read NATIVE-RULES.md. System navigation, sheets, confirmation dialogs, 44 pt targets, Dynamic Type, VoiceOver, Reduce Motion. Only existing CheinDesign components and the page group's own kit.
- No sample data outside #if DEBUG / CheinData.samplesAllowed. python3 tools/check_release_sample_data.py must pass.
- A success message or haptic only after the server or the system really answered. No button that does nothing.
- Never use .onChange(of: cheinMe).
- Only files of these page groups: CheinUI/Sources/L10Teams, L11Checkout, L13Orders, L02Discover, L08Clubs, L01Frame and their tests. No Core, no payment code, no AppSession, no project.pbxproj, no new file under App/, no proto/. If a shared registry (Catalog.swift, CheinRoute, CheinHostApp, string tables) needs a line, list it in the PR body as one fenced json block under "## Shared entries" with "file", "after", "insert".
- Other pull requests also change some of these files. Keep every edit local: no renames, no reformatting, no moved code.
- No Mac runs, never the label ci-mac. You are on Linux: you cannot compile. So read the declaration of every type and method you use.

STEP 1: which view do real people see? (most important step)
For each of the nine ids, follow Catalog.swift of its group (and CheinRoute / CheinSessionPage for old screens) and write a table in the PR body: page | view in the preview | view in a signed-in release build (file:line) | data protocol | what is missing for it to be live. Examples already known: team-create is TeamCreateView in the preview but TeamCreateLiveView (TeamLiveViews.swift) for real people; checkout-success shows "暂时无法确认订单状态" in a release build unless the preview is allowed; impact-memory keeps its old screen.
Improve BOTH the live view and the preview view where both exist, so that they look the same, live first. Where real people see an old App/ screen, do not touch that screen: improve the new view, and write in the table which existing Core or App call could make it live. Do not build that connection in this pull request.

STEP 2: the changes, one commit per page
1. team-create
   - Live "created" state (TeamCreateLiveView.created): no check-mark box as the hero. The next thing to do is inviting: title 队伍已创建, then the invite code large with 复制, primary button 叫上队友 (opens the existing invite sheet of L10Teams, see L10InviteSend / L10InviteSheet, only if it can work with a real team id and code), secondary 查看队伍. Without a code: primary 查看队伍. Same in TeamCreateView.success; there the invite code already sits under a green check: remove the green check.
   - Title and subtitle start on the same left edge as the fields.
2. checkout-success (CheckoutSuccessView)
   - 添加到日历 only shows a toast "已添加到日历" and adds nothing. Either really add the event (EventKitUI editor, the way another page of the app already does it; search for EKEvent) with the toast after the system said saved, or remove the row. Prefer the real thing when title, start time and place are known.
   - The code on the ticket is made from the order number, so it is not an entry code. In a build without samples there must be no code picture that cannot be scanned: show 入场码在票夹里 with the button to the ticket.
   - One hero only: the ticket. Check that the order block does not repeat what the ticket says (guest, time, place); keep order number and paid amount.
3. ticket-detail (TicketViews.swift)
   - The refresh bar and link are accent-coloured: white / grey tokens. Only 可使用 may stay green.
   - The code card: brightness and size are right for scanning; keep them. The countdown text must not make the layout jump (monospaced digits).
4. city-picker (L02CityPicker in MapCity.swift)
   - Each city row repeats the index letter on the right (Text(city.letter)): remove it, the group title already says it.
   - The selected city shows a check mark in the list too, not only in the chips.
   - The search field cursor uses accent; the index letters stay grey, 44 pt wide column, with .isAdjustable or an equal way for VoiceOver.
   - No result: one line and a clear button, no empty groups.
5. topic-list: price alignment with monospaced digits, a row is one VoiceOver element, the filter chips keep the selected one visible when scrolled, no price for a theme without one (never ¥0 for "unknown").
6. club-transfer (L08OpPages.swift)
   - The dialog says "不能撤回" while the waiting state offers 撤回转让. Correct text: 对方确认前可以撤回，确认后不能撤回 / "You can withdraw it until they accept. After that it can't be undone."
   - No person is chosen in advance: 转让 stays disabled until someone is picked.
   - The confirmation names the club and the person, and what moves with it (income and payout account).
   - State "confirm" opened by link must show the dialog (it is asked for in onAppear; check that it is really presented after the push has finished).
7. club-ai-plan (ClubAIPlanPage): results first. After 生成方案 the form collapses to one line with 换个想法, the plans follow. 存草稿 / 用这份发布 only where they really do something in a live build. A clear "AI 生成，请核对" line in grey, once.
8. impact-month and impact-memory (ImpactSafety.swift, L01ImpactMonthLive.swift, G1BImpactKit.swift)
   - The month line, the numbers inside sentences and the chart columns use accent. Use textPrimary for my own data, grey for other people's; today's column gets an outline, not a second colour. Player finds on the map: white square, others grey dot, waiting: hollow.
   - Only these two pages: G1BImpactKit is also used by safety-share and privacy-nearby, whose look must not change by accident. Check each use.

STEP 3: check
- python3 Tests/ContractChecks/check_native_rules.py <your files> --text and python3 Tests/ContractChecks/check_default_styling.py <your files> --text: nothing new. python3 tools/check_release_sample_data.py. Brackets balanced in every changed file.
- Tests in the page groups' test targets for every rule that can be tested without a screen (what the created state offers with and without a code, no code picture without samples, transfer button disabled, no price for unknown).
- Swift Testing: no "#expect(try await …)" tricks that the macro refuses; use plain values.

FINISH: PR body = the table, what changed per page (one line each), what is not live and what it needs, checks pasted, "Not compiled. Tests not run.", Shared entries. End the body with: 🤖 Generated with [Claude Code](https://claude.com/claude-code). Then write one comment "Ready to read at <commit>". Leave it a draft; ui-3 reads it, then removes [WIP]. After that, answer comments on the pull request.
