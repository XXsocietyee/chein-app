You own ONE page of XXsocietyee/chein-app (PUBLIC repo): invite-log, 商家邀请记录, who was asked for every station of a club session and what came of it. The design is approved. Build it in the HTML prototype, then natively.

FIRST fetch branch proto/ui2-specs-1222 and read handoff/ui2-1222/AGENT-RULES.md, handoff/ui2-1222/R2-RULES.md and handoff/ui2-1222/R3-RULES.md completely. They are binding: files, branches, checks, PR format, and what changed since the drawing. Then read handoff/ui2-1222/r3-phones.html, section #ml (phones M1 every station, M2 one station back and forth). Its script can be ported. Other sections belong to other agents.

BRANCHES AND FILES: see the table in R3-RULES.md. HTML branch proto/ui2-invite-log-1222 from proto/integrated-1218, draft PR into proto/integrated-1218. Native branch ui/invite-log-1222 from ui/preview-1220, draft PR into ui/preview-1220. Tests go in the module's existing test folder.

BEHAVIOUR (all real)
1. Every station is a relay: earlier merchants that did not work out are grey and struck through, the last one is the current one. White = accepted, white ring = waiting. The status is always written beside it. The title counts the stations nobody has taken yet. An empty station offers 找一家, which goes to the existing merchant picker.
2. One station: who, when, what happened, newest first. An invitation that expired by itself is also an entry (系统). Only a waiting invitation can be withdrawn: the first tap turns the button into 确定撤回, after 3 seconds it turns back. 再提醒一次 works once a day and says so afterwards.
Status words exactly as in the mini-program's 导演台: 已邀请, 已接受, 已拒绝, 已撤回, 已过期, 未邀请.
States: some open, all taken, nothing asked yet, waiting, withdraw armed, withdrawn, reminded today, declined with a reason, no permission, loading, error, not open yet, very long merchant names, more than five attempts at one station.

NATIVE NOTES
- The server side exists in part: read ICoopInviteService, CoopInviteServiceImpl, CoopInvite, CoopInviteExpireTask in the backend and the mini-program's director pages (chengyinhub-xcx/pages/club). Write down which routes return the history, which can withdraw and remind, and what is missing. The app already has invitation code (App/CoopInviteSupplyStationSection.swift, App/MerchantChapterInvitationViews.swift, L09ClubOffice/DirectorMerchants.swift): reuse its routes and models through the existing data provider pattern (L09ClubOfficeData), do not build a second one.
- Only the host and admins with the director right see the whole log. A merchant never sees the names of the others.
- Unit tests: grouping into stations and attempts, the order of entries, which entries can be withdrawn, once a day across midnight in the event's time zone, the count in the title.

Finish the HTML page completely before the native page. End with a short report: branch names, PR numbers, what you checked, what you could not check. Then keep watching both PRs for review comments and answer them with a push.