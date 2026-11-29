# Hero-screen design review, 2026-11-29 (build be7df0d03 / TestFlight 15)

Method: App Store screenshot harness (`--appstore-screenshot <id>`) on iPhone 17 simulator, English (en_US) and Simplified Chinese (zh_CN). Judged against Apple Design Award criteria (delight, interaction, inclusivity, visuals, innovation) and design-principles.md.

| Screen | Verdict | What works | Open issues (lane) |
|---|---|---|---|
| Welcome | Ship | Apple onboarding pattern: live sample-route map as hero, three benefit rows with SF Symbols, one primary action, guest path | — |
| Home | Ship | Native large title, event hero carousel with page dots, personal greeting row (full-width CJK punctuation), Editor's picks | Hero art is Memoji placeholders; replace with event photography before App Store screenshots (mp-home) |
| Roam | Ship | Maps-style full-bleed map with fog, bottom sheet with search, grouped tickets | Fixed 11-29: en header "Head out" no longer repeats the row "Start roaming" |
| Play (run) | Award-level | Map-first run, Live-Activity-style paused banner, Time/Distance/Points panel, clear Continue + End, 3D toggle | Skeleton shows ~1 s before the run; acceptable |
| Clubs | Needs polish | Inset grouped rows, level + fee + join action, bottom search field | Fixed 11-29: "No joining fee" vs "Apply to join"; showcase names for screenshots. Still: club logos are the app mark (use real avatars), directory looks sparse with two rows (mp-club) |
| Me | Award-level | Cover + avatar card, social counts, primary/secondary actions, records with locale units (7.7 mi / 12 公里), badge wall with locked state | — |

Accessibility spot checks: every target in the snapshots has a label and identifier; Dynamic Type stacking is covered by lane receipts (k60 #305). Both languages fit without truncation on the six screens.
