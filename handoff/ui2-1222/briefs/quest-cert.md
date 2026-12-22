You own ONE page of XXsocietyee/chein-app (PUBLIC repo): quest-cert, 通关凭证, the ticket stub a player keeps after finishing a story. The design is approved. Build it in the HTML prototype, then natively.

FIRST fetch branch proto/ui2-specs-1222 and read handoff/ui2-1222/AGENT-RULES.md, handoff/ui2-1222/R2-RULES.md and handoff/ui2-1222/R3-RULES.md completely. They are binding: files, branches, checks, PR format, and what changed since the drawing. Then read handoff/ui2-1222/r3-phones.html, section #ct (phones C1 after the finish, C2 the stubs, C3 show it to someone). Its script can be ported. Other sections belong to other agents.

BRANCHES AND FILES: see the table in R3-RULES.md. HTML branch proto/ui2-quest-cert-1222 from proto/integrated-1218, draft PR into proto/integrated-1218. Native branch ui/quest-cert-1222 from ui/preview-1220, draft PR into ui/preview-1220. Tests go in the module's existing test folder.

BEHAVIOUR (all real)
1. After the finish: the lower half of the ticket shows three numbers: chapters finished, puzzles solved together, choices made at a fork. Hold for 0.8 seconds to keep it; the ticket tears along the dotted line. Letting go early springs back. Before holding, one line says that only you can see it. Holding is the consent to save these three numbers and the time.
2. The stubs: newest first, tap one to pull it out, tap again to push it back. 给人看 opens phone 3. The bin asks once (删了就找不回来，也不能再收) and then deletes.
3. Show it: opening a link makes one that expires after 24 hours. What others see: the three numbers and nothing else, no name, no story title, no date, no place. 收回链接 kills it at once; opening a new one also kills the old one. Copy uses the system share sheet natively.
Never write that somebody was at a place: the certificate does not prove that.
States: can be kept, holding, kept, already kept, stubs, one pulled out, delete, none yet, more than twenty (load older), link open with hours left, link revoked, link expired, no link, signed out, loading, error, not open yet.

NATIVE NOTES
- The engine has the whole contract: App/StudioCompletionCards.swift (cardId, stages 1-128, partners, decisions 0-4, savedAt, shareVersion, shareExpiresAt; pages of 20; save with team and consent, list before an id, share, revoke, remove). Use the same fields, checks and order of writes (after every write read the card again before showing success), in your own QuestCertSource protocol. Live source: not open yet.
- The link's token is only in the fragment and is shown once. Never log it, never store it.
- A hold needs an alternative for VoiceOver, Switch Control and Reduce Motion: a normal button with the same confirmation.
- Look at the L05Journey recap and stub code first and reuse its ticket shapes if they fit; do not change those files.
- Unit tests: field limits, expired link, revoke then new link, no success without the read-back, paging without doubles, nothing personal in the shared text.

Finish the HTML page completely before the native page. End with a short report: branch names, PR numbers, what you checked, what you could not check. Then keep watching both PRs for review comments and answer them with a push.