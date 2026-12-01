# G6-craft: visual craft and native feel (Apple Design Award bar)

Branch `parity/g6-craft`, based on `origin/parity/g1-integration`. Quality bar: `docs/parity-g6/ADA-BAR.md` on `parity/g1-briefs`.

Method: every in-scope screen file was swept for the bar's patterns (sheets and detents, tap gestures, animations without a
Reduce Motion fallback, loading and error states, raw `AsyncImage`, hard-coded white/black, literal radii, UIKit share
wrappers, pull to refresh, swipe and context actions, haptics), every hit was read in context, and the main player screens
were then read in full. There is no Swift toolchain in this environment: nothing here was compiled or run on a device.
Every edit is small, local and uses symbols that already exist in the tree.

Bar items: 1 native not ported, 2 delight with restraint, 4 visual craft, 5 states (skeleton / retry).

## Fixed

| screen | issue | bar item | fix | commit |
|---|---|---|---|---|
| Roam live session, stat tile | `RoamLiveStatTile` rolled its number with `.animation(.snappy)` and no Reduce Motion fallback | 2 | animation is `nil` under Reduce Motion (`App/RoamLiveSessionView.swift`) | roam-1 |
| Roam live session, check-in sheet | the wrapper forced `.large` on a three-row half sheet whose content asks for `.medium` | 1 | wrapper uses `.cySheet(detents: [.medium])` | roam-1 |
| Roam first-discovery sheet, shop topic sheet | detents without a drag indicator | 1 | `.presentationDragIndicator(.visible)` (`RoamFirstDiscoverySheet`, `RoamLiveTopicSheet`) | roam-1 |
| Roam territory | remote list had no pull to refresh; its error banner had no retry | 1, 5 | `.refreshable { await reloadAll() }` | roam-1 |
| Roam exploration pillar card | card used `.onTapGesture` (no press state, no button trait) | 1 | plain-style `Button`, same identifiers | roam-1 |
| Time capsule, opened photo | raw `AsyncImage` with no reserved frame: the row jumped when the photo arrived | 4 | reserved `minHeight` frame | roam-1 |
| City-stamp slip, passport route sketch, stamp fallback art | rounded shapes without the continuous corner style | 4 | `style: .continuous`, radii unchanged | roam-1 |
| Public profile, full-screen image pager | loading and unavailable labels were dark on the always-black stage in light mode | 4 | pager pages render in the dark colour scheme | social-1 |
| Public profile, full-screen image pager | the "full-screen" image was capped at 240 pt | 4 | `SquareImage(maxHeight:)` (default 240 keeps every other caller); pager passes `nil` | social-1 |
| Square report | no haptic when a report is confirmed | 2 | success haptic on a confirmed submit only | social-1 |
| Square post detail | no haptic when the server confirms a post or comment deletion | 2 | success haptic when the deletion phase turns done | social-1 |
| IM photo composer | bare spinner with no VoiceOver label while selecting | 5 | labelled with the existing loading string | social-1 |
| Play guide thumbnail | literal radii 12 / 8 | 4 | `CYRadius.card` / `CYRadius.sm` | social-1 |
| Club community feed | deep-link scroll to a post animated with no Reduce Motion fallback | 2 | jumps without animation under Reduce Motion | club-1 |
| Club director tools, team sheet | half sheet without a drag indicator | 1 | `.presentationDragIndicator(.visible)` | club-1 |
| Club lead progress, club settlement detail | remote lists with only a manual refresh row | 1 | `.refreshable` running the same guarded read | club-1 |
