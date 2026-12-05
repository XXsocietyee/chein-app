# Lane `reward-moments` (branch `feature/cloud-1205-reward-moments`)

Read `COMMON.md` first.

## Goal

Make the app's reward moments real. Today each one is flat or unreachable, although the components exist. This lane connects them and makes each moment a short story in four beats: arrive, open, reveal, bank. The object the player earned must be shown as itself and must visibly land in the place it will live.

## What the audit found (verify each in code before relying on it)

- `CYCelebrationCenter` and `.cyCelebrations(center)` (`App/DesignSystem/CYCelebrationEngine.swift`, `CYCelebrationViews.swift`) are mounted on two screens only: `App/GrowthCenterView.swift` and `App/RoamBrowserView.swift`.
- The badge unlock cover (payload `.badge(CYBadgePayload)`) is enqueued from one place: `GrowthCenterView`, through `GrowthBadgeUnlockTracker`. A badge earned in play, roam or a club shows no moment until the player happens to open the Growth Center.
- The roam summary celebration (payload `.roamSummary(CYRoamSummaryPayload)`) is never enqueued. Roam finish presents `RoamFinishReportView` as a plain page.
- The stamp slam is enqueued only from `App/RoamStampCameraView.swift`. Other check-in paths get none: check-in inside `RoamLiveSessionView`, and arrive or scan stops in `App/PlayExperienceView.swift` (which only plays `HapticsService.shared.play(.checkInSuccess)`).
- `.cyPlayVerdict($verdict)` is mounted in `PlayExperienceView` but `verdict` is never assigned. The owner decided ordinary stops morph the submit button in place, so the full-screen verdict is dead code. Remove the dead state and mount only if you confirm nothing else sets it.
- Named haptic moments `error`, `warning`, `step` and `medalDrop` are defined and never called.
- From the 2026-11-28 screenshot audit (may be partly fixed since; check):
  - "Stamp collected" shows a generic pin glyph, not the stamp; it has one exit only; the stamp shown is not in the album.
  - Wrap-up and settlement (`JourneyReportViews`, `RoamFinishReportView`, `CityOrientationFinishSummaryView`) have no Share, no route record, an unexplained step bar, an empty top third, and a grey "Done" that looks disabled.
  - Every earned badge shows the same star art; locked badges are a grey star; no Share on the badge wall.
  - Badge and stamp art, names and totals disagree between the badge wall, the passport and the club pages.

## Tasks, in priority order

1. **One celebration queue at the app root.** Mount it once (find the root in `App/QuestifyApp.swift` and the tab container) so any screen can enqueue. One celebration at a time, deduped by id, never replayed on a later read. Route the two existing local mounts through it.
2. **Badge unlock where badges are earned.** After play completion, roam finish and joining a club, observe the badge list with the existing tracker and enqueue the cover. The cover shows the badge's own art when the app has it (look in `App/Assets.xcassets/MP/badge-medal` and at how the mini-program maps badge ids to art). Two exits: "View badge" (goes to that badge) and Share (`ShareLink`). Add a quiet opt-out line only if a setting for it already exists.
3. **Check-in to stamp to album, as one moment.** On every check-in path: the real stamp art presses onto the page with a spring and a success haptic, then lands in its album slot (shared-element transition where the destination is on screen, otherwise a fly-to-target toward the album entry point). Two exits: primary "See my stamps", secondary Share. Use the app accent, not one-off colours.
4. **Roam finish and quest settlement.** Trigger the existing roam summary celebration at roam finish. Rebuild the top of the result page as a share card: a route snapshot (`MKMapSnapshotter` of the walked line) or the route cover, three stats on it, then one `ShareLink` and one clear Done. Remove the unexplained step bar or label it. Keep the existing rank and score logic untouched.
5. **Join club.** Only if it can be done without new art: the club emblem springs in on the welcome sheet with one success haptic. Otherwise leave it and say what art is needed.
6. **Haptics.** Use the named moments for these events, including the four that are never called, where they fit.

## References (follow them closely)

- Badge unlock: Discord badge collected (https://mobbin.com/screens/9caa39a7-4018-4527-856f-b6f6c673f730), Cal AI badge unlocked (https://mobbin.com/screens/a4916474-2ab6-4e3c-8ccb-adf81735c3b7). The badge's own art, large, on a dark field; a title; two buttons. Nothing else.
- Result as a share card: Hevy (https://mobbin.com/screens/db9dd20e-1263-4da0-88ef-4fdca528cc6a), Runna (https://mobbin.com/screens/5e9a9149-03be-4f87-85e4-ea2baaee23e3). Photo or route line with three stats on it, share targets, one Done.
- Reward story: 60fpsdesign unwrap sequence (https://x.com/60fpsdesign/status/2128473196668289305). Arrive, open, reveal, bank; the payoff is the object landing where it will live, with a number counting up.

## Constraints specific to this lane

- No new confetti or particles. If an existing celebration view uses them, leave its amount as is and put the weight on the object's own spring.
- Do not change server calls, completion rules, or what counts as earned.
- A celebration must never block the player: it can be dismissed at once, and under Reduce Motion it is a fade.
- Dedupe matters more than coverage. A celebration shown twice is worse than one missed.

## Done means

Each of the four moments (badge, stamp, roam finish, quest settlement) is reachable from a real flow, shows the real object, has Share and a way into the collection, fires one haptic, and has a Reduce Motion branch. The PR lists the navigation path to trigger each one with DEBUG fixtures (look in `App/DesignFixtures` for how screens are reached).
