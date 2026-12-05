# Lane `onboarding` (branch `feature/cloud-1205-onboarding`)

Read `COMMON.md` first.

## Goal

Show the designed onboarding on first launch. The app already contains it and no user ever sees it. The 2026-11-28 award audit rated it the best screen in the app (5 of 5 on Delight, Innovation and Visuals): an interactive fog disc the player drags to clear, five steps with page dots, and Skip.

## What the audit found (verify in code)

- `App/DesignSystem/CYOnboarding.swift` (12 types) and `CYOnboardingLight.swift` (8 types) have no call site outside the design system and DEBUG fixtures. `OnboardingFlow` appears only in a fixture.
- `App/WelcomeView.swift` is the only first-run screen today; a comment near its top says `OnboardingFlow` is "unused by the app".
- Camera and location permission primers exist elsewhere in the app. Find them and reuse them.
- The audit asked for three fixes on the onboarding itself: an accessibility action on the fog disc (`accessibilityAdjustableAction` or a named action such as "Clear fog"), a Reduce Motion cross-fade, and more contrast on the small "Welcome" eyebrow.

## Tasks

1. **Wire it in.** On first launch the player sees the onboarding flow, then lands where `WelcomeView` sends them today (keep sign-in and guest entry exactly as they are). Persist a "seen" flag the way the app persists similar first-run flags. Skip is always visible and counts as seen. It never shows again on its own.
2. **One switch.** Put the whole thing behind a single constant, default ON, in one obvious place. The owner has not finally confirmed showing it; this PR must be easy to accept or leave.
3. **Replay.** Add one row in Settings (About or Help) to replay it, if a natural place exists.
4. **Make the steps teach the game.** The five steps should carry the core loop in the app's own words: walking clears the fog; checking in at a place collects a stamp; quests and mini-games play out on real streets; clubs and friends; then permissions. Reuse existing localized copy where it exists; otherwise add short lines in English and Simplified Chinese. One line per step, large type. No paragraphs, no taglines.
5. **Permissions, honestly.** The last step lists each permission with its reason and its own control (location while using the app; notifications; camera only when first needed). Never trigger a system prompt before the reason is on screen. If location stays off, the roam map must say so with a small pill that opens the fix; check whether that already exists and add it only if it is missing and small.
6. **Fix the three audit items** on the onboarding views.
7. **Buttons, not swipes.** Every step advances with a button. The fog disc drag is the hero interaction and must also be completable by a button and by the accessibility action. Page swipes may exist as an extra, never as the only way.

## References (follow them closely)

- One continuous move, text arriving blur-to-sharp, the user's own content as the material: https://x.com/heysatya_/status/2128767261280547179. The steps should feel like one scene changing, not five separate slides. Use `CYMotion` tokens and the existing blur-swap text transition.
- Permissions on one page with reason and control per row: Bump (https://mobbin.com/flows/1b3d0bfe-f143-4500-a587-12127b778183). Location-off pill on the map: Apple Maps (https://mobbin.com/flows/0ed777e7-23c0-4440-9cf8-fc2fb50f8709).

## Constraints specific to this lane

- No sound. No confetti. The fog clearing is the only hero effect; nothing else on the screen competes with it.
- The fog disc must hold a smooth frame rate. Do not add blur or shader passes to it. If it uses a `Canvas` or `TimelineView`, keep the per-frame work as it is.
- Dark backdrop is fine here. Check text contrast of every line against what is behind it.
- Guests and returning users who are already signed in on a fresh install must not get stuck: Skip works from every step.

## Done means

A fresh install shows the flow once; Skip and completion both land where `WelcomeView` leads today; the flag persists; the flow is usable with VoiceOver, with the largest text size, and with Reduce Motion; the switch turns it off cleanly. The PR lists how to reset the flag in a DEBUG build to see it again.
