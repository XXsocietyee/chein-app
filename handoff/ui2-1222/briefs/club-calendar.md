You own ONE feature of XXsocietyee/chein-app (PUBLIC repo). The design is approved. Build it in the HTML prototype, then natively in SwiftUI.

FIRST fetch branch proto/ui2-specs-1222 and read these five files in handoff/ui2-1222/ completely: AGENT-RULES.md, R2-RULES.md, R3-RULES.md, R4-RULES.md, R5-RULES.md. They are binding: files, branches, checks, PR format, server facts. Then open r5-phones.html from the same folder in Chromium and operate your section. Its script can be ported.

YOU MAY: create and push the branches proto/ui2-club-calendar-1222 and ui/club-calendar-1222, open one draft PR from each (into proto/integrated-1218 and ui/preview-1220), comment on these two PRs, and push fixes to these two branches when a review comment asks for them. Nothing else: no merge, no other branch, no ready-for-review.
PUSH EARLY: push the branch after the first file and after every step. A session can stop at any time.

YOUR FEATURE: the club calendar, section #cd (phones 1 to 3). Page id club-calendar. Branches proto/ui2-club-calendar-1222 and ui/club-calendar-1222.

BEHAVIOUR
1. The dates are the pictures. Every coming event is one big day number with the event's photo inside the digits, under it the title, weekday, time and place, and my answer in words (我去, 感兴趣, or nothing). The photo is black and white until I am going; then the colour runs in from the left. Month names stand between the numbers. Without a photo the digits are plain grey.
2. Tap a number: the event page opens (the existing route and params). In HTML the number grows until its photo fills the screen, as drawn. A cancelled event stays in the list, black and white, with 取消了.
3. The calendar button opens a sheet 加到日历 with the coming events ticked; one button 加 N 场. It hands the ticked events to the system calendar. There is no feed, so the page never says 订阅 or 已订阅 and never claims that events are in the calendar. An event without a fixed time cannot be ticked and says 时间还没定. 有新活动告诉我 is only there if the app has a working route for it; otherwise leave the row out.
4. Past events follow on the same page, smaller numbers. Colour only if the server says I was there, with 去过. Unknown is grey without a word. They open the ended event with its photos.
5. The club's name and picture on top open the club.
States: normal, subscribed (old id, shows the same page as normal), empty (one empty date frame and 还没有排期), loading, error, signed-out, gone, members-only, plus add and past.

NATIVE NOTES
- Today's page is ClubCalendarPage in L08MeetupPages.swift with L08MeetEvent and L08MeetLive in L08MeetupKit.swift. Keep the data loading, the routes and the .ics writer. Put the new views in new files and make the smallest possible change in ClubCalendarPage; another draft, PR 777 (ui/club-event-1222), changes the event page in the same files, so keep away from that part.
- Remove the stored "subscribed" flag (l08.calendar.subscribed) and its texts: it said 已订阅 after only opening a file.
- The digits: the photo masked by Text with .system(size:weight:).width(.compressed), monospaced digits, two digits always (09). Fixed size on purpose, hidden from VoiceOver; the button reads "12月25日，外滩夜行，周五 19:30，外白渡桥北堍，我去". Load the photo at the size it is shown.
- Opening: the system zoom transition (iOS 18) if the app's router lets you set the source and the destination without changing the router; otherwise the normal push. Do not build your own transition over the navigation.
- In China text is short, in English it is long: the title may take two lines, the answer stays on the right.
- Tests: month headings across a year change, two digits, order, which events can be ticked, the text for every answer, no subscription wording left in this page.

FINISH: the HTML page completely first (every state next to the drawing at 402x874, Reduce Motion, no console errors), draft PR; then the native page, draft PR. Run Tests/ContractChecks/check_default_styling.py and check_native_rules.py with their baselines; both must pass without a new baseline entry. No project.pbxproj, no ci-mac label, no Mac runs. Nothing is compiled here: say so, and re-read every API signature you use. In each PR body: what you checked, what you could not check, what the server must deliver. End with a short report (branches, PR numbers), then keep watching both PRs for review comments and answer them with a push.
