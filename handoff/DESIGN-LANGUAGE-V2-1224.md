# Design language v2 + home2 (owner review 12-22, lane D2)

Live page: `proto/index.html#/design-language-v2`. The three home directions are at `#/home2-a`, `#/home2-b` and `#/home2-c`.
Kit: `proto/pages/review/00-kit.js` (`P.v2`, class prefix `v2-`). Screenshots (402×874 @2x): `proto/review-shots/home2/`.

## Diagnosis → fix
| # | Owner said | Fix |
|---|---|---|
| 1 | Template-first: every page is nav + title + stat row + segmented control + list | Pick a **page archetype** first (11 below); each has its own header type |
| 2 | No idea per page: data instead of the thing | Each page opens with a **hero demo card** that shows the thing (map, stamps, route) |
| 3 | No brand character | One recurring **motif** with two cartoon eyes, used in onboarding, search, empty states and the map |
| 4 | Noise: badges, chips, borders, small text, all the same weight | One idea per card; **the explanation goes in grey footer text under the card**; twice the whitespace; no badges |
| 5 | One flat dark-brown and red palette, accent everywhere | **Dusk palette**: violet atmosphere and depth; lantern amber at most once per screen; red only in seals |
| 6 | Games front and centre on home | Games sit behind **one entry** (`v2games` drawer); home answers "where tonight?" |

## Page archetypes
| Archetype | When to use | Header type | Components | Example pages |
|---|---|---|---|---|
| Hero-demo detail | Explaining a feature, rule or setting | The hero card is the header; a circular back button floats on it | hero demo card, r28 grouped cards, footer text, toggles | play rules, stamp book, privacy |
| Centred-icon list | A list of the person's own things | Centred icon tile, title and one-line subtitle | centred header, grouped rows, floating bottom search | notifications, likes, tickets |
| Sheet + floating action | Changing settings or filters on top of the current page | Centred title with circular back and ✓ buttons | 2-up tiles, stepper row, 3×2 chip grid, toggles | map display, search filters |
| Headline onboarding | First run, permissions, an empty first use | None: an illustration and a bold headline ending in 。 | motif, one grey line, one control, black pill with a circular back button | onboarding, location consent |
| Full-bleed map | When a place is the content | Floating glass controls | photo pins, the motif as "me", snapping bottom sheet, side buttons | home C, search-map, roam |
| Editor / focus | Creating something, one task at a time | Close and Done | canvas, bottom accessory bar, one primary button | post-compose, publish |
| Feed + quick actions | Launch surfaces | Location line and a headline mixing grey and white words with inline icons | search field, 4 quick tiles with 3D orbs, one focused task card | home B |
| Data detail | Numbers over time, with two decisions | Big number with text tabs | real chart, text tabs, two-button bottom bar | club live board, activity detail |
| Collection object | Collected things | The object itself (the stamp book cover) | object, grid, progress drawn into the object | stamp-set, passport |
| Conversation | Messaging | Compact avatar and name | bubbles, composer, round send button | channel, IM |
| Story | A theme's or event's story | Full-bleed image with the title over it | chapters, sticky CTA | topic-detail, xmas-intro |

## Components
Existing pieces stay: the nav and glass buttons, sheets, action sheets, dialogs and toasts, the tab bar, `P.a1.seal` and the stamp book, tickets, and the mini-program content in `refs/`.

Some pieces get used less or reshaped:
- `ui.seg` gives way to text tabs.
- `ui.chips` gives way to the 3×2 chip grid for choices.
- `ui.group` becomes r28 cards, with the explanation moved under the card.
- Stat rows and badges are cut.

New pieces (`P.v2`):

| Component | Builder or class |
|---|---|
| Hero demo card | `.v2-hero` |
| Grouped card with footer text | `V.card(html, {foot})` |
| 2-up tiles | `.v2-tiles2` |
| Stepper row | `V.stepper` |
| 3×2 chip grid | `V.chipgrid` |
| Floating bottom search | `V.fsearch` |
| Circular floating buttons | `V.fab` |
| Pill CTA | `V.pill` |
| Quick-action tiles with 3D orbs | `.v2-qa`, `V.orb` |
| Focused task card (From / To) | `.v2-task` |
| Mixed headline | `.v2-headline` |
| Centred icon header | `.v2-ctitle` |
| Text tabs | `.v2-ttabs` |
| Two-button bottom bar | `.v2-bar2` |
| Atmosphere | `.v2-atmo`, `.v2-atmo.warm` |
| Mascots | `V.mascot('seal' / 'lantern' / 'pin')` |
| Line icons | `V.I` |

## Motif options (each shown in onboarding, the search field, and an empty state or map pin)
1. **印仔 (recommended)**: a seal block with eyes. It continues the stamp book and in-shop stamping, and its press motion becomes the brand motion.
2. **灯灯**: a paper lantern. It suits the night events, and its warm glow already works as the accent.
3. **针针**: a map pin. It is the most literal sign of city exploration and is easy to read on a map.

## Palette: 夜游 Dusk
The swatches:

| Name | Use | Value |
|---|---|---|
| 夜 | Background | `#0C0B0F` |
| 暮紫 | Dusk violet | `#221C33` |
| 卡 | Card | white at 5.5% |
| 卡·高 | Raised card | white at 9% |
| 字 | Text | `#F4F1EC` |
| 次字 | Secondary text | 62% |
| 灯笼 | Lantern accent, at most once per screen | `#F2B36B` |
| 印泥 | Seal red, only in seals and the mascot | `#C8372D` |

Every other colour comes from content.

There are three atmospheres:
- 夜游, for home and discovery.
- 暖夜, for night events and ticketing.
- 雾, for mist roaming.

## Motion delights (SwiftUI values)
**拉一下，盖个章 (pull-to-refresh).**
1. While the person pulls, the list follows the finger: `interactiveSpring(response: 0.18, dampingFraction: 0.86)`, with damping 0.5 past 72 pt.
2. At the threshold, 印仔 presses down: `spring(response: 0.28, dampingFraction: 0.55)` plus a `.rigid` haptic.
3. The old list breaks into 36 ink-dust particles: 420 ms ease-out each, staggered by 12 ms.
4. The new rows come back with `spring(response: 0.45, dampingFraction: 0.82)`, staggered by 40 ms.

**盖章 (stamp press).**
1. The stamp lifts: `spring(0.30, 0.70)`, moving up 22 pt and scaling to 1.08.
2. It holds for 120 ms.
3. It drops: `spring(0.22, 0.50)`, squashing to scaleY 0.82 on landing, with a `.heavy` haptic.
4. The ink bleeds out over 260 ms: scale 1.3 → 1 and blur 6 → 0, at a random rotation of ±6°. A `.soft` haptic follows.

With reduced motion, both use a fade only.

## Home directions
| Page | Reference | Archetype | Header | Where the games are |
|---|---|---|---|---|
| home2-a | Lens (iOS) | Hero-demo detail used as home | City and bell, then the hero card | One 2-up tile (玩法) in 更多, two-thirds down |
| home2-b | Dark logistics home (owner X post) | Feed + quick actions | Location line and mixed headline | The 4th quick-action tile |
| home2-c | Map-first city (Apple Maps / Find My) | Full-bleed map | Floating glass controls | The last row of the expanded sheet |

All three keep the mini-program home's sections: city, search, notifications, featured themes, nearby, the 圣诞颂歌 seasonal content, 发布 / 俱乐部 / 商家, the theme and activity feed, the stamp book and the ticket wallet. They are ordered by what to do tonight.
