# Lane `mp-effects` (branch `feature/cloud-1205-mp-effects`)

Read `COMMON.md` first.

## Goal

Bring across the mini-program effects that the app lacks. The mini-program is the reference: read its implementation for the exact behaviour, distances and timings, then build the native equivalent with the app's motion tokens. Your container has both repos: this one and `XXsocietyee/chengyin` (mini-program in `chengyinhub-xcx/`, use `origin/master`).

Quality over count. Do them in the order below and stop when you can no longer do the next one well. A faithful port of three is worth more than seven approximations.

## Effects to port, in priority order

| # | Mini-program effect | Where in the mini-program | App today | Target in the app |
| --- | --- | --- | --- | --- |
| 1 | Roam: 3-second hold-to-end ring, heavy haptic at completion, "松开取消" (release to cancel) | Roam page and its hold ring (search `pages/roam` and `subpackageRoam` for the hold ring and `r-go`) | Tap, then a confirm sheet (`App/RoamLiveSessionView.swift`, around lines 160 to 176) | The end control fills over 3 s while held; releasing early cancels and the ring springs back from where it was; one heavy haptic when it completes. Keep an accessible path: a VoiceOver action and, under Reduce Motion or Switch Control, the existing confirm sheet |
| 2 | Play: hold-to-end fill row in the play menu | Play menu, class `drow-hold-fill` | No long-press anywhere in `PlayExperienceView`, `PlayHUD`, `PlayInPlayTools` | The same hold-to-fill on the "end" row of the play menu, sharing one component with effect 1 |
| 3 | Roam opening animation removed | `pages/roam/index.wxml` near line 252 (removed on 2026-12-02 by the owner) | The app still shows a static 4.2-second opening overlay on roam | Remove the overlay so the map is usable at once |
| 4 | Topic story fan: chapter cards fan out, tap to centre and flip, collapse and dock on scroll | Topic components, `story-fan` | A plain horizontal row with in-place disclosure (`App/TopicChapterCardsSection.swift`) | The fan, driven by taps. Dragging may be added, never required |
| 5 | Route progress: one-shot fill with a pop at each chapter | Topic components, `route-progress` | Static (`App/TopicXcxSections.swift`) | The line fills once when it first scrolls into view, each chapter node pops as the fill reaches it. No chest particles |
| 6 | Fragment flies into the journal button | Play, `fragFly` | The fragment text is shown; nothing moves | The fragment travels to the journal button and the button acknowledges it with one small bounce and a light haptic |
| 7 | Dot-matrix entry QR with a wave | Member components, `dot-qr` | A standard QR (`App/VerificationCodeView.swift`, `App/CouponCodeView.swift`) | Round-dot QR with a slow wave at rest. It must stay scannable: the wave must not move modules, only modulate dot size or opacity within safe limits, and it freezes at full contrast when brightness is raised for scanning or under Reduce Motion |

## Explicitly not in this lane

- "Woo!" slide-to-collect on medals: it is a swipe, and the owner's rule for play UI is buttons.
- Pass-arrival sequence after purchase: purchases are off in v1.
- Home video banners and the home starfield: they need assets and a separate decision.
- Theme badge sheen driven by the gyroscope.
- Sheets that grow from their trigger: system sheets stay.

## How to port

- For each effect, write down from the mini-program source: the trigger, the durations, the distances, the easing, the haptic, and the reduced-motion branch. Put that table in the PR. Then map durations and easings onto `CYMotion` tokens; pick the nearest token, do not add raw curves.
- The mini-program uses class-toggled CSS transitions. In the app, anything that follows a finger or can be interrupted must be a real spring that continues from the current value (for example the hold ring springing back when released early).
- Reuse design-system pieces before writing new ones: `CYChecklistRing` and `CYProgressRing` for rings, `cyNumericRoll` for numbers, `cyPinPopOut`, `cyIconSwap`, the hero wrappers, `CYFlipBadge` for a card flip.
- Hold-to-end is one component used twice. Put it in the design system with a clear name, a progress binding, a completion callback, haptics inside it, and its accessibility alternative built in.

## Constraints specific to this lane

- Do not change what ending a roam or a play session does on the server, or the confirmation rules. Only the control changes.
- Ending by accident is the risk of effect 1 and 2: a brush of the thumb must never end a session, and a completed hold must be unmistakable.
- No confetti or particles, including on route progress.
- Do not touch celebration views, onboarding, skeletons or page entrances; other lanes own them.

## Done means

Each effect you ship matches the mini-program's behaviour as documented in your table, has one haptic where the mini-program has one, has a Reduce Motion branch and an accessibility path, and uses only motion tokens. The PR says which effects were done, which were not and why, and where to find each on a device.
