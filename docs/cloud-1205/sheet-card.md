# Lane `sheet-card` (branch `feature/cloud-1205-sheet-card`)

Read `COMMON.md` first. This lane builds on the `sheet-height` lane: start from `origin/feature/cloud-1205-sheet-height` (PR #77), not from `parity/g11-integrated`, and open your draft PR against `feature/cloud-1205-sheet-height`.

## The owner's rule (2026-12-05, second instruction of the day)

"Look closely at the pop-up transition animation. All pop-ups in mini-programs or apps that include a toggle function should look like this." A toggle function means the popup switches between views inside it: tabs, segments, steps, pages.

The earlier rule still holds: the popup's height follows its content. This rule adds how the popup looks and how the switch moves.

## The two references, frame by frame

1. https://x.com/_Kavsoft/status/2121680258139312440 ("Resizable scrollable sheets", SwiftUI). The main reference.
   - The popup is a **floating card**: detached from the screen, inset about 12 pt from the left, right and bottom edges. All four corners are rounded. The bottom corners follow the device's own corner curve (concentric with the screen corners); the top corners are smaller, about 24 pt. Dark surface, no border.
   - Pages switch **horizontally inside the card**. The outgoing page slides out one side and the incoming page slides in from the other, clipped by the card. The page follows the finger 1:1 when dragged; a button (Continue / Allow / Get Started) does the same switch.
   - **The card's height changes continuously with the switch progress**: halfway through a swipe the card is halfway between the two pages' heights. It does not wait for the swipe to finish and then resize. Releasing early springs back, and the height springs back with it.
   - The primary button stays pinned at the card's bottom while the height changes.
   - Drag down on the card to dismiss.
2. https://x.com/LucasReedft2i/status/2127696322501181809 ("Paywall sheet that grows into a page").
   - The card rises from the bottom as a floating card, small, and settles at its content's height.
   - Dragging it up (or tapping into more content) **grows it into a full page**: the side and bottom insets shrink to zero, the corners grow to the screen's corner radius and then the page is full screen, the backdrop darkens. One continuous spring, reversible by dragging down.

Follow these closely, not "inspired by".

## Tasks

1. **One floating-card popup in the design system.** Build it on top of the content-fitting work from PR #77 (read that branch first). Insets about 12 pt, bottom corners concentric with the device corners (use `ContainerRelativeShape` / `.containerShape` or the iOS 26 concentric corner API behind `#available`, with a fixed 44 pt fallback on older systems), top corners 24 pt, the kit's dark surface, no border. Respect the bottom safe area for content, not for the card's position.
2. **Paging inside the card with live height.** A small component for paged content inside the card: horizontal pages, finger-tracked with velocity release on the standard spring, plus buttons that do the same switch. The card height is interpolated from the two pages' measured heights by the paging progress at every frame. Measure each page's height once (not per frame). Pinned footer stays still.
3. **Grow into a page.** An expanded state: the card grows to full screen with insets and corners animating together on one soft spring, interruptible, draggable back down.
4. **Adopt.** Every popup in the app whose content switches by tab, segment, step or page (the ones PR #77 already found, plus any you find) uses the floating card with live-height paging. Popups without switching may stay as they are. List every popup changed with the path to reach it.
5. **Reduce Motion:** no slide and no glide; the new page cross-fades in 0.15 s and the card takes its new height at once. The grow-into-page becomes a cross-fade.
6. **Accessibility:** every page switch is reachable by a button and by VoiceOver; never swipe-only (owner rule for play UI). Paging announces "page N of M".

## Constraints specific to this lane

- The height interpolation must not re-measure layout every frame, and must not use a `GeometryReader` feedback loop.
- Keyboard focus inside the card must not fight the height.
- Do not touch celebration views, onboarding, skeletons, page entrances, the hold-to-end control or the ticket wallet; other lanes own them.

## Done means

Popups with switching are floating cards whose height moves with the swipe in real time, switch by button or by finger, can grow into a page, and have Reduce Motion and VoiceOver paths. The PR lists every popup changed and the five most likely compile failures.
