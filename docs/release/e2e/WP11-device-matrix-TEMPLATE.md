# WP-11 real-device matrix (`OWN-OPT-091`, `OWN-D-07`, `OWN-OPT-042`) — TEMPLATE, NOT RUN

Copy this file to `WP11-device-matrix-<YYYYMMDD>.md`, fill every row on a physical iPhone (TestFlight or a development
build of the candidate SHA), and link it from layer 5 of `docs/release/release-checklist.md`. Use a TEST backend only.
Do not paste tokens, phone numbers, entry codes or precise coordinates; a GPX route name is enough.

- Device / iOS version:
- Build number / SHA:
- Date / tester:

Result per row: **supported**, **unsupported** or **degraded** (say what degrades).

| # | scenario | steps | expected | result | notes |
|---|---|---|---|---|---|
| 1 | Roam: background location (D-07.c) | start a roam walk, press Home, lock the screen, walk (or play a GPX route in the simulator) for 2 min | fixes continue; the blue location indicator shows; the walk is still active on return | | |
| 2 | Roam: stop rules (D-07.d) | finish the walk; repeat and pause; repeat and sign out; repeat and Privacy › 正在使用定位 › 停止 | updates and the blue indicator stop within one callback each time | | |
| 3 | No session (D-07.d) | with no roam walk and no orienteering run, background the app for 2 min | updates never start; no indicator | | |
| 4 | City orienteering run (D-07.a, P-050) | start a run, press Home, walk | walked distance keeps counting; indicator shows; Privacy lists 城市定向或自由探索 | | |
| 5 | Orienteering end / revoke | end the run, or stop it in Privacy | indicator goes away; reopening the run screen does not take location again after a revoke | | |
| 6 | Play run (D-07.b) | start a play run with location granted, press Home | play holds location only in the foreground; it stops in the background | | |
| 7 | Privacy page (D-07.e) | open 隐私 while a walk runs | shows the purpose that holds location and a stop action | | |
| 8 | Lock screen during play (OPT-042.b) | lock for 1 min during a server-timed countdown | on unlock the countdown shows the server time, not a local tick | | |
| 9 | Phone call / alarm (OPT-042.a) | play story audio, receive a call, end it | audio that was playing resumes; audio the player paused does not | | |
| 10 | Background then return (OPT-042.a) | pause audio, background, return | audio does not auto-resume | | |
| 11 | Low GPS accuracy | indoors / simulator accuracy 200 m | arrival is not accepted from a coarse fix; the copy explains | | |
| 12 | Location denied | deny location, start roam and an arrival | clear denied state with a Settings link; no crash; no request sent | | |
| 13 | Camera denied | deny camera, open a scan or stamp camera | clear denied state with a Settings link | | |
| 14 | Unknown result (OPT-072) | force a 5xx on a play submit (TEST) | a copyable request reference shows; no token or personal data | | |
