You own ONE page of XXsocietyee/chein-app (PUBLIC repo): station-codes, printing the QR code of every station of a club session and checking them after they were put up. The design is approved. Build it in the HTML prototype, then natively.

FIRST fetch branch proto/ui2-specs-1222 and read handoff/ui2-1222/AGENT-RULES.md, handoff/ui2-1222/R2-RULES.md and handoff/ui2-1222/R3-RULES.md completely. They are binding: files, branches, checks, PR format, and what changed since the drawing. Then read handoff/ui2-1222/r3-phones.html, section #pr (phones Q1 layout and print, Q2 check on site). Its script can be ported. Other sections belong to other agents.

BRANCHES AND FILES: see the table in R3-RULES.md. HTML branch proto/ui2-station-codes-1222 from proto/integrated-1218, draft PR into proto/integrated-1218. Native branch ui/station-codes-1222 from ui/preview-1220, draft PR into ui/preview-1220. Tests go in the module's existing test folder.

BEHAVIOUR (all real)
1. Layout: the page is the sheet of paper. Four on a page, one per page, small stickers; when the size changes, every code moves from its old position to the new one. Tapping a code leaves it out. The title counts codes and sheets. 打印 opens the system print panel.
2. After putting them up: tap a station and scan its code. Right = 贴对了. Wrong = 贴错门了, and it says which station's code was found and which two to swap. A code from another session or not ours at all has its own message. 贴完了 becomes active only when every station is right.
3. New set of codes: behind a menu, 换一套码 with a confirmation, because the printed ones stop working at once and must be printed again (the mini-program calls this 更换签到码).
States: three sizes, one left out, none selected, more than twelve stations, checking, wrong door, foreign code, camera refused (type the letters under the code instead), all right, new set, loading, error, not open yet.

CODE FORMAT, from the studio engine's scan game: CHEIN- followed by 3 to 24 capital letters or digits. Print the letters under the code. A code holds nothing else: no answer, no link, no name.

NATIVE NOTES
- Codes: CoreImage QR generator, correction level Q, sharp edges (no smoothing), quiet zone of four modules, at least 30 mm on the small stickers. Print through UIPrintInteractionController from a PDF you draw in points; never through the photo library.
- Scanning: look for the app's existing scanner in CheinUI and App and use it. Ask for the camera only when a station is tapped.
- Who may open it: the host and club admins with the director right; everybody else sees the no-permission state.
- Search the backend for the existing 签到码 and 更换签到码 routes and list in the PR what already exists and what is missing (one code per station).
- Unit tests: page count for each size and left-out codes, the format check, which two stations to swap, and a generated code that is decoded again from the PDF at print size (Vision or CIDetector) in a test that is skipped where the framework is missing.

Finish the HTML page completely before the native page. End with a short report: branch names, PR numbers, what you checked, what you could not check. Then keep watching both PRs for review comments and answer them with a push.