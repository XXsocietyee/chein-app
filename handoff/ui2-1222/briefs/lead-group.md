You own ONE page of XXsocietyee/chein-app (PUBLIC repo): lead-group, 带队, the page for the person who leads a group through the evening. The design is approved. Build it in the HTML prototype, then natively.

FIRST fetch branch proto/ui2-specs-1222 and read handoff/ui2-1222/AGENT-RULES.md, handoff/ui2-1222/R2-RULES.md and handoff/ui2-1222/R3-RULES.md completely. They are binding: files, branches, checks, PR format, and what changed since the drawing. Then read handoff/ui2-1222/r3-phones.html, section #rn (phones E1 roll call, E2 the evening, E3 stop first). Its script can be ported. Other sections belong to other agents.

BRANCHES AND FILES: see the table in R3-RULES.md. HTML branch proto/ui2-lead-group-1222 from proto/integrated-1218, draft PR into proto/integrated-1218. Native branch ui/lead-group-1222 from ui/preview-1220, draft PR into ui/preview-1220. Tests go in the module's existing test folder.

The person holds the phone in one hand, it is dark, there are many people and roads to cross: numbers are the largest thing and one screen does one thing.

BEHAVIOUR (all real)
1. Roll call: how many are here (10 / 12), three separate counts for 集合, 第 N 站 and 散场. People who already checked in are marked, the rest is tapped by hand. The names of the missing are in one line. The button turns white only when everybody is there; before that it says how many are missing. Leaving with someone missing is possible from the menu with a reason: 有人先走了 or 继续等.
2. The evening: on top the next thing and the minutes left, below the whole evening, tap a line to check it off, tap again to undo. Two buttons: 先停下 and 点名.
3. Stop first: hold the circle for 0.8 seconds and everybody gets 原地等我; 继续走 ends it. The phone numbers are always there, they do not need the stop: 120 and 110 in mainland China, 911 in the US, otherwise the number of the region, and the club's duty phone. Calling opens the phone app. The page never writes that help is coming or that the message was read.
States: roll call with some missing, all here, at the last count, the evening, all done, before the start, stop ready, holding, stopped, stop not sent (say so, with retry and the advice to call out), no duty phone, no network (counts and checks keep working on the device and are sent later), no permission, signed out, loading, error, not open yet.

NATIVE NOTES
- The server side exists in part: the mini-program's 到场签到 and 值班电话. Read chengyinhub-xcx/pages/activity/components/event-attendance/index.js, OfficialEventAttendanceService and the routes /api/official/events/lead-group/attendance, /attendance/manage and /api/play/contact. The app has L09ClubOffice/CheckinScreen.swift, L09CheckinLive.swift, EventOpsScreen.swift and App/CheinDataL09ClubOfficeCheckinLive.swift: reuse their data, do not make a second list of people. List what is missing (three separate counts, the message to the whole group).
- Show first names or nicknames only, no phone numbers of participants. Nothing about people goes into logs or analytics.
- Keep the screen awake only on this page. The hold needs a normal button with a confirmation for VoiceOver, Switch Control and Reduce Motion. Haptic at the end of the hold, no sound.
- Emergency numbers come from one small table by region with a test; never guess a number: an unknown region shows only 112 where it is valid and otherwise the duty phone.
- Unit tests: three independent counts, checked-in people are marked but can be corrected, offline changes are sent once and in order, minutes left across midnight, the emergency table.

Finish the HTML page completely before the native page. End with a short report: branch names, PR numbers, what you checked, what you could not check. Then keep watching both PRs for review comments and answer them with a push.