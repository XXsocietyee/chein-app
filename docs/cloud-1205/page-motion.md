# Lane `page-motion` (branch `feature/cloud-1205-page-motion`)

Read `COMMON.md` first.

## Goal

Make pages arrive, load and open like one system. The mini-program does this on every page (cards rise in when a page opens, skeletons shimmer and cross-fade into content, a card grows into its detail). In the app the same pieces are written and almost nothing uses them.

## What the audit found (verify in code)

- `CYSkeleton` is used in about 400 files and is a static `.redacted` placeholder with no shimmer (`App/DesignSystem/CYSkeleton.swift`, near lines 18 to 21). A shimmer modifier, `cyShimmer`, exists and is used on 17 screens for other things.
- `CYContentSwap` (skeleton-to-content cross-fade) is used only in a motion-lab fixture.
- `cyStaggeredAppear` and `CYListChoreography` have no screen users. An older `cyStaggerAppear` has 3. `cyHeroParallax`, `cyStickyHeader`, `cyRowTransition` and `cyEntrance` have none.
- Hero zoom (`cyHeroSource` / `cyHeroDestination`, wrapping the iOS 18 zoom transition) is on 12 screens, including home card to activity or topic detail, club card to detail, and ticket to wallet detail. It is missing on the activity list, official routes and the pass market.
- `ActivityDetailView`, the destination of the most-used zoom, has one animation line and no arrival choreography.
- 147 files still show a bare `ProgressView()`. At least 45 have no skeleton at all, among them `JourneyReportViews`, `JourneyLandingViews`, `PlayInPlayTools`, `CityOrientationFinishSummaryView`, `NativeStampCaptureView`, `CityClaimFlow`, `RoamPOIActions`.
- Tab content does not transition; only the tab capsule moves.

## Tasks, in priority order

1. **Skeleton shimmer, centrally.** Add a slow, low-contrast shimmer sweep to `CYSkeleton` itself so every user gets it without edits. Static under Reduce Motion. One sweep direction, one speed, everywhere. It must not animate layout and must stop when the view leaves the screen.
2. **Skeleton to content, centrally if possible.** When a screen's state goes from loading to loaded, content should cross-fade in over the skeleton, not pop. Look for the shared state container most screens use (`CYStateActions`, section state helpers, the home feed's loading switch) and put the swap there. Adopt it explicitly on Home, the activity list, the club list, topic detail and Me if no central seam exists.
3. **Staggered arrival on first appearance.** On Home, the activity list, the club list, topic detail sections and Me: cards and rows rise in with `CYMotion.Stagger` (the token already caps the total at 0.40 s). First appearance per session only. On a repeat visit to the same page in the same session, content is simply there. Never stagger on pull-to-refresh or pagination.
4. **Hero zoom on the three missing lists.** Activity list to activity detail, official routes to route detail, pass market to pass detail, using the existing wrappers. On iOS 17 it falls back to the normal push.
5. **Activity detail arrival.** After the hero settles, the title block, facts and the pinned action rise in as one short, ordered arrival: at most three groups, done within about 0.4 s. No haptic.
6. **Bare spinners.** In the seven files named above, replace the bare spinner with a skeleton shaped like the content that will arrive. Leave spinners that sit inside buttons.

## References (follow them closely)

- The mini-program's own entrance layer is the reference for timing and distance. It is not in this repo; its rules are: content rises 8 to 12 pt and fades in; items follow each other by about 35 ms; the whole arrival is short; repeat visits are shorter; reduced motion removes travel and keeps a fade.
- Continuity between a thumbnail and the screen it opens: https://x.com/aliszu/status/2113628311943631032.

## Constraints specific to this lane

- Central over scattered. A change in one design-system file that improves 400 screens is worth more than 40 edited screens, and conflicts less.
- Nothing may delay content. Motion runs while content is already interactive; never hold content back to play an entrance.
- Do not touch play, the roam map, celebration views or onboarding; other lanes own them.
- Scrolling performance: no per-row `GeometryReader`, no blur per row, no animation on rows that enter by scrolling.

## Done means

Skeletons shimmer everywhere and cross-fade into content; the five named pages arrive with one stagger on first appearance; the three lists zoom into their detail; activity detail has an ordered arrival; the seven spinner-only files show skeletons. Each has a Reduce Motion branch. The PR lists the screens to open and what to look for on each.
