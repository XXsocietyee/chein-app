# Player-side functional test pass on the simulator (owner 2026-12-17)

Owner: "Please ensure that all functional testing for the player-side client has been successfully completed on the
emulator before having me test it on an actual device." This lane is that gate. Nothing goes to the owner's phone until
this report says every player function passes (or lists what is knowingly off, e.g. payments switched off in Release).

Worktree: this folder, branch `qa/player-functional` (from swift/cheinui-only 8ffc2a6db). Commit here; don't push.

## Backend — TEST only
Use the TEST backend `https://8120-agqyfqxs5vwolymtoibzq3fhde.instabox.tech` (it answers) via the app's
`--e2e-test-host` launch argument, Debug build. NEVER point functional tests at production (www.chengyinhub.com).
Player test phone 13900000004; SMS code via `e2e/maestro/scripts/` (sms bridge, port 18120) as `e2e/maestro/run_all.sh` does.

## Do
1. Debug simulator build (only under `/usr/bin/lockf -k /Volumes/iOS_Dev_Drive/chein-build/.build.lock`, flags as ../xb.sh,
   DerivedData /Volumes/iOS_Dev_Drive/chein-build/dd-qa). Simulator: Questify-iPhone17-Lane2 2337B386-AC5F-4417-B8B8-012A8DB888BD
   (one simulator only; the launch lane owns W2).
2. Inventory every player-side function from the app (CheinUI tabs + routes in CheinUI/Sources/CheinRoute) and the 18 journey
   flows in `e2e/maestro/` (skip merchant-* flows). The flows are 5 weeks old: the UI was rebuilt since, so update ids /
   selectors to the current CheinUI hierarchy (add missing accessibilityIdentifiers in the app where needed — that's fine).
   Write missing flows so every player function is covered: launch + welcome, login/logout, guest browse, home feed, topic
   detail, search + filters, play session (city game, orienteering, external game), roam (start/stop with the gpx fixture,
   history, passport), clubs (browse, join/apply, club detail per role available to the test account, posts/comments),
   channels/IM preview, square/posts (create, like, report), tickets/wallet (票夹, coupons, orders), signup for an activity,
   profile + settings (language, privacy, notifications), account export + deletion entry (don't actually delete the
   shared test account), permissions prompts, offline banner. Purchases: Release has payments off — check the entry is
   hidden/disabled correctly instead of paying.
3. Run them all (`run_all.sh` style, sequential on the one simulator). For every failure: decide app bug vs flow bug; fix
   app bugs in the app code (smallest fix, no redesign — page layouts are being restored in other lanes), re-run until green.
4. Also run the fixture smoke set: `maestro test maestro/flows --include-tags zh-Hans` (screenshot flows; assert no crash,
   no placeholder text).

## Report
`handoff/QA-PLAYER-REPORT.md`: a table function → flow → result (pass / fixed + commit / knowingly off + why), crashes
found, app fixes made, anything that needs the owner. Keep evidence screenshots in `docs/release/qa-1217/`.
