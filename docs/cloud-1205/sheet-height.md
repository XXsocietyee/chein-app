# Lane `sheet-height` (branch `feature/cloud-1205-sheet-height`)

Read `COMMON.md` first.

## Goal

The owner's rule, given on 2026-12-05 with a reference video: **the height of a pop-up must change when a tab inside it is tapped.** A popup fits its current content. When the content inside changes (a tab, a segment, a step, an expanding section), the popup glides to the new height in one motion. It never keeps a fixed height with empty space, and it never jumps.

Make this a property of the design system's popups, so every sheet and dialog gets it, then fix the popups that contain tabs today.

## The reference, frame by frame

https://x.com/TrninhHuy1/status/2114763310243746015 (a four-step bottom sheet; analysed at 15 frames per second).

- The sheet is anchored to the bottom of the screen. The primary button and the page dots at the bottom never move.
- On a step change the top edge glides to the new height: taller content moves the edge up, shorter content moves it down. One continuous motion of about 0.5 s. No visible bounce. No jump at the start or the end.
- The close button rides the top edge.
- The outgoing title and subtitle slide out to one side and fade, with a slight blur while travelling. The incoming ones slide in from the other side. Direction follows order: going to a later tab, content travels left; going back, it travels right.
- The hero object stays in place and changes in place (a shader morph in the reference; for us a cross-fade in place is enough).
- Height and content change at the same time on the same curve. No hard clipping edge is ever visible across text. The page behind the popup does not move.

Follow this closely. The shader icon morph is out of scope.

## Tasks

1. **Central behaviour.** Find the design system's popup components (`cySheet`, `CYSheet`, `cyDomainSheet`, `cyDialogSheet` in `App/DesignSystem/CYDSDialogSheet.swift`, `cyModal`, and anything else that presents a bottom sheet or centred dialog). Give them content-fitting height:
   - Bottom sheets: measure the content's ideal height and drive a height detent from it (`presentationDetents` with a `.height` detent and a selection binding), so the system animates the change. Cap at the largest sensible height and let content scroll beyond it. `docs/parity-g11/ds-core.md` section 6 records that `CYSheet` flashes the medium detent for one frame; fix that while you are here if the cause is the same.
   - Centred dialogs: animate the container's height with a motion token and keep it centred.
   - Sheets that deliberately use fixed detents with a grabber (map sheets, long scrolling lists) keep their detents. Only content-fitting popups change.
2. **Content swap inside a popup.** One small design-system component for "tabbed content inside a popup": tabs are buttons; the outgoing content slides and fades out, the incoming slides in from the side that matches the tab order, using the existing blur-swap transition and motion tokens. Pinned footer buttons stay still.
3. **Adopt it.** Find every popup whose content switches by tab, segment or step (search sheets containing `Picker` with `.segmented`, `CYSegmented`, step indicators, or a `switch` over a selection; `JourneyFeedbackSheet` and the registration sheet are known examples; skip merchant-only screens). Move them to the new behaviour. List each one in the PR with the path to reach it.
4. **Reduce Motion.** No glide and no slide: the popup takes its new height at once and content cross-fades in 0.15 s.

## Constraints specific to this lane

- Use the soft spring for the height (large surface: about 2% overshoot at most; if any bounce is visible on the top edge, use the token with none).
- Do not animate with `GeometryReader` feedback loops that re-measure every frame; measure once per content change.
- Keyboard: when a text field inside the popup is focused, the popup must not fight the keyboard avoidance.
- Dynamic Type: at the largest sizes the content may exceed the cap; it scrolls, the footer stays pinned.
- Do not touch celebration views, onboarding, skeletons, page entrances or the hold-to-end control; other lanes own them.

## Done means

Any content-fitting popup in the app glides to its content's height when the content changes; popups with tabs slide their content in the direction of the tab order while the footer stays put; Reduce Motion gets an instant height and a cross-fade; the PR lists every popup changed and the three most likely compile failures.
