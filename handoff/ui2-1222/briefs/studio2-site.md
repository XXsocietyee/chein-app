You own ONE page of XXsocietyee/chein-app (PUBLIC repo): studio2-site, where an author checks every place of a story by going there. The design is approved. Build it in the HTML prototype, then natively.

FIRST fetch branch proto/ui2-specs-1222 and read handoff/ui2-1222/AGENT-RULES.md, handoff/ui2-1222/R2-RULES.md and handoff/ui2-1222/R3-RULES.md completely. They are binding: files, branches, checks, PR format, and what changed since the drawing. Then read handoff/ui2-1222/r3-phones.html, section #st (phones S1 all places, S2 opening hours, S3 at the door). Its script can be ported. Other sections belong to other agents.

BRANCHES AND FILES: see the table in R3-RULES.md. HTML branch proto/ui2-studio2-site-1222 from proto/studio2-1224, draft PR into proto/studio2-1224. Native branch ui/studio2-site-1222 from ui/preview-1220, draft PR into ui/preview-1220. Tests go in the module's existing test folder.

BEHAVIOUR (all real)
1. All places: one door per chapter that has a place. Colour photo = checked, valid for 30 days. Black and white = expired. Empty frame = never visited. The text beside it says the same, so colour is never the only sign. The title counts what is missing (还差 2 处, 都看过了). Tapping an open one goes to the camera; after saving, the photo turns from grey to colour. The button at the bottom goes back to the story; it does not send anything to review, that is the versions page (studio2-versions).
2. Opening hours: seven bars, one per weekday, dragging the line changes the time the player arrives. Days on which it is closed at that time turn grey and the title names them (周一没开门, 只有周六开门, 哪天都没开门). Hours may run past midnight and may have a break. Below: 没开门时去 (optional), 站在哪, 轮椅.
3. At the door: take one photo of the whole door, then one question at a time with two large answers: 门口站得下四个人吗？ 门上写了开门时间吗？ 轮椅进得去吗？ New, only for a chapter with a 现场问题: first ask 答案还看得到吗？ (看得到 / 看不到了). If it is no longer visible, the place does not count as checked and the page says 换一个现场问题 with a button to the editor at that chapter. The last screen shows the four answers and until when the check is valid.
States: all checked, some missing, one expired, camera refused (say how to allow it, plus choosing a photo from the library), hours, closed every day, at the door, each question, answer gone, done, no chapter with a place, loading, error.

NATIVE NOTES
- The story comes from the shared draft (Studio2Draft, Studio2DraftStore, read only). Keep the checks in your own file on the device, per account and draft, keyed by chapter id AND place; if the place changes, the check is void. Studio engine: StudioRouteSurveyRecord has the engine's own survey record with more items (public access, 40 m from homes, safe place to stand, weather, crossing). Read it, list in the PR which of its items your page answers and which not. Do not copy it.
- Photo: system camera (or PhotosPicker), all location and device data removed before it is written to disk, never uploaded by this page, excluded from backup, deleted with the draft.
- Do not read the phone's position on this page.
- Unit tests: expiry after 30 days across a clock change, closed days with a break and past midnight, a changed place voids the check, answer gone never counts as checked, metadata is gone from the stored photo.

Finish the HTML page completely before the native page. End with a short report: branch names, PR numbers, what you checked, what you could not check. Then keep watching both PRs for review comments and answer them with a push.