# Design direction — 城瘾 (initiative A, 12-19)

Status: **pending owner review**. Prototype: `proto/index.html#/design-direction` (registry `design-direction`, kind new,
pending, 12-19; row in the 12-18 whats-new index under 设计方向 · 三选一). Source: `proto/pages/design-direction/design-direction.js`.
Binding: `handoff/NATIVE-RULES.md` (§0 hybrid S/H/C, R1–R15), `handoff/DESIGN-STANDARD-1219.md`.

States: `normal` (three directions side by side, light/dark switch, recommendation) · `a` / `b` / `c` (one direction:
thesis, signature, type, tokens, four moments, all 12 screens) · `<dir>-<screen>-<light|dark>` (one screen at 402×874, e.g.
`#/design-direction?state=a-hud-dark`; add `?phone` for clean shots). Contact sheets: `handoff/design-direction-1219/{a,b,c}-{light,dark}.jpg`
(home · topic detail · play HUD · passport · team status · settings, left to right).

## 0. What is shared (the system frame)

Every direction draws the same iOS 26 frame, so the native build has one shell and the direction only changes content:

| Part | Drawn as | SwiftUI |
|---|---|---|
| Top bar | Glass circle buttons, back top-leading, ≤ 2 groups trailing, large title on roots | `NavigationStack`, `.toolbar`, `.navigationBarTitleDisplayMode(.large)` |
| Tab bar | Floating glass capsule 首页 · 漫游 · 俱乐部 · 我的 (avatar) + separate search circle; visible on pushes | `TabView` + `Tab(role: .search)`, `.tabBarMinimizeBehavior(.onScrollDown)` |
| Active play | Glass mini bar above the tab bar (第 5 站 · 420 m · 外滩夜行计划, pause) | `.tabViewBottomAccessory` (R15) |
| Play HUD | Full-screen map, ✕ in the cancellation position, title capsule, glass map controls, inset glass sheet with grabber | `.fullScreenCover` + `Map` + `MapUserLocationButton`, `.sheet` with detents + `.presentationBackgroundInteraction` |
| Primary action | Black capsule (light) / white (dark), one per view, above the tab bar | `.buttonStyle(.glassProminent)` in `.safeAreaInset(edge: .bottom)` |
| Lists | Inset-grouped Form, 26 pt corners, coloured icon squares, trailing values, system toggles | `Form` / `Section` / `LabeledContent` / `Toggle` |
| Filters | Segmented 全部 / 已盖 / 未盖 | `Picker(.segmented)` |
| Scroll edges | Soft fade under the top bar and above the tab bar (no bar backgrounds) | `.scrollEdgeEffectStyle(.soft)` |
| Glass | Only on bars, buttons, map controls, the mini bar and sheets. Never on cards or rows | R5 |

Settings is class S and is intentionally the same in all three (only the profile subtitle and tint differ); it proves the
frame holds. Content uses real data: 外滩夜行计划 (8 mini-program stops 外滩源 → 苏河湾, map 9914601 light/dark),
冬季·老城 stamp book (12 stamps, merchant colour versions, hidden stamp, 500 numbered pins) with the owner's enamel-pin art
(`proto/assets/badges`, rendered by the mini-program `enamel-pin.js`), topic covers and clubs from `proto/data.js`.

## 1. The three directions

### A · 朱印 Cinnabar passport — **recommended**
- **Thesis.** 城市是一本护照：走到一处，盖下一枚印。 (The city is a passport: every place you reach leaves a seal.)
- **Signature element.** The cinnabar square seal (朱砂方印). Every bit of progress lands as a seal: the 12 seals on the
  home passport card, the stop seals on the HUD route, a team's progress as 8 seals, the topic's 夜 seal on its cover.
  Topic covers are perforated like postage stamps.
- **Imagery.** The owner's enamel pins as the collectible; covers framed as stamps on warm paper; map keeps Apple Maps with
  a light paper veil (multiply 18 % light / 10 % dark).
- **Where it is strongest.** Passport, topic detail, team status (seal rows read at a glance and are unmistakably 城瘾).

### B · 灯火 Lit city
- **Thesis.** 城市是夜里的一张棋盘：你走过的街会亮起来。 (The city is a board at night: the streets you walk light up.)
- **Signature element.** The lit map. Fog of war over the city; only walked streets glow amber. Home hero is “上海 · 已点亮
  23%” in compressed numerals; passport stamps are lamps on the map.
- **Imagery.** Night photography and the map itself; NRC-scale numbers (SF Pro Compressed).
- **Where it is strongest.** Home and play HUD — the fog-lifting moment is the product.

### C · 棋盘 City board
- **Thesis.** 城市是一盘棋：每一站是一格，每支队伍是一枚棋子。 (The city is a board game: every stop is a square, every team a piece.)
- **Signature element.** The board track: each game is a path of coloured squares, teams are tokens (avatars) hopping
  along it; home is a 3×3 board of Shanghai districts with % walked; one colour per district.
- **Imagery.** Saturated district tiles, SF Rounded, tokens; enamel pins sit on coloured tiles.
- **Where it is strongest.** Team status (a race track per team) and the Monopoly game.

## 2. Type scale

All text uses Apple text styles (R4). Sizes are at the default (Large) content size; every style scales with Dynamic Type.
Chinese falls back to PingFang SC inside every style. The moment faces are **only** for the listed moments.

| Role | Style | pt / weight | A | B | C |
|---|---|---|---|---|---|
| Screen title (root) | `.largeTitle` | 34 bold | SF / PingFang | same | `.fontDesign(.rounded)` heavy |
| Moment title (topic, passport set, HUD next stop) | `.largeTitle` / `.title` | 30–32 | **Serif Black** `Font.custom("NotoSerifSC-Black", size: 32, relativeTo: .largeTitle)` | SF bold 34 | Rounded heavy 32 |
| Hero number | `.largeTitle` scaled | 88–112 | SF bold 34 (numbers are not A's moment) | **SF Pro Compressed Bold** `.system(.largeTitle).width(.compressed)` + `@ScaledMetric` 112 | Rounded heavy 38 in a `Gauge` |
| Stat value | `.title` / `.title2` | 22–40 | SF bold, `.monospacedDigit()` | Compressed 38–44 | Rounded heavy 22–26 |
| Section header | `.title2` | 22 bold | SF | SF | Rounded heavy |
| Row title | `.headline` / `.body` | 17 semibold / regular | all | all | all |
| Secondary line | `.subheadline` | 15 | all | all | all |
| Stat label, kicker | `.footnote` | 13 | all | all | all |
| Smallest (stop names under seals, tab labels) | `.caption2` | 11 (tab bar 10 is system) | all | all | all |

A's display face: Noto Serif SC Black (OFL; prototype ships a 45-glyph subset `proto/assets/design-direction/dd-serif.woff2`).
On iOS: bundle a subset or the full face, register with `Font.custom(_:size:relativeTo:)`; Latin in the same moments uses
New York (`.fontDesign(.serif)`). B's compressed face is system (SF Pro Compressed); the prototype uses Barlow Condensed
Bold (OFL, Latin subset) as a stand-in. C uses SF Pro Rounded; the prototype uses Nunito (OFL) as a stand-in.
Screenshots were rendered on Linux with Inter + WenQuanYi standing in for SF + PingFang; on a Mac the page renders SF/PingFang.

## 3. Colour tokens (hex, WCAG contrast)

Ratios are text-on-background, computed with the WCAG 2.x formula. Gate: ≥ 4.5 for text ≤ 17 pt, aim 7:1 for custom
colours on small text (R12). System colours (labels, grouped backgrounds, separators, toggles, destructive red) are used
as-is and are not listed. **Increase Contrast** variants step text/accent one notch toward the label colour (values in the
last column). **Under Liquid Glass** nothing brand-coloured sits on glass except the selected tab tint; glass text is
`label` / `secondaryLabel`, buttons on glass are monochrome (bars stay monochrome over colourful content).

### A · 朱印
| Token | Light | Dark | Use | Contrast L / D | Increase Contrast L / D |
|---|---|---|---|---|---|
| paper | #F5F0E6 | #15110D | content canvas | — | #FAF6EE / #0E0B08 |
| card | #FFFDF8 | #231D17 | cards | — | — |
| ink | #1F1A15 | #F2EBDF | primary text | 15.2 / 15.9 | #000 / #FFF |
| ink2 | #6A5F53 | #B3A797 | secondary text | 5.5 / 8.0 (7.1 on card) | #4E453C / #CFC5B6 |
| cinnabar (accent, tint) | #B3202C | #FF6F61 | seals as text, selected tab, progress | 5.9 / 6.9 (7.2 on card L, 6.1 on card D) | #8E1520 / #FF8A7F |
| seal fill | #B3202C | #B8281F | seal plate; glyph #FFF7EE / #FFF3EA | glyph 6.3 / 5.7 | #8E1520 / #9E1F18 |
| jade | #1F6E5A | #5FC2A4 | merchant, success | 5.4 / 8.7 | — |
| gold | #7A5E0E | #D9B54A | merchant colour version (彩) | 5.4 on paper; 彩 glyph 5.7 L / 8.5 D | — |

### B · 灯火
| Token | Light | Dark | Use | Contrast L / D | Increase Contrast L / D |
|---|---|---|---|---|---|
| night (canvas) | #F4F5F7 | #07090F | canvas, fog colour | — | — |
| card | #FFFFFF | #121722 | cards | — | — |
| ink | #0E1320 | #F4F6FA | text | 17.0 / 18.4 | — |
| ink2 | #5B6475 | #9AA3B2 | secondary | 5.5 (6.0 on white) / 7.8 (7.1 on card) | #3F4757 / #B8C0CC |
| lamp (accent text) | #9A5200 | #FFB224 | distance, selected tab, accents | 5.4 (5.9 on white) / 11.0 | #7A4000 / #FFC35C |
| lamp fill | #F59E0B | #FFB224 | route glow, lit streets (non-text) | ≥ 3:1 vs map required for graphics | — |
| fog | night @ 78–86 % | night @ 78–86 % | unexplored map | — | 95 % (Reduce Transparency: opaque) |

### C · 棋盘
| Token | Fill (both) | Tint L / D | Ink on tint L / D | White on fill | Ink-on-tint contrast L / D |
|---|---|---|---|---|---|
| orange 老城 | #C2500A | #FFE8D9 / #3A2010 | #8A3600 / #FF8A3D | 4.7 | 6.8 / 6.4 |
| red 豫园 | #D13438 | #FFE3E4 / #3B1517 | #9C1C22 / #FF6369 | 4.9 | 6.7 / 5.6 |
| violet 武康路 | #7C3FB5 | #F0E6FB / #2A1A3C | #5B2690 / #B98AF0 | 6.5 | 8.2 / 6.1 |
| blue 外滩 | #1E5BEA | #E3ECFF / #14213F | #1342B5 / #6B9BFF | 5.6 | 7.2 / 5.9 |
| teal 苏州河 | #0D8577 | #D8F3EF / #0C2E2A | #075E54 / #3FD1BE | 4.5 | 6.6 / 7.7 |
C runs on system grouped backgrounds (#F2F2F7 / #000) with system cards; its tint is `label` (monochrome) because the
content is already multicolour (`tab-bars.md`: prefer monochrome bars over colourful content). Fills were first drawn
brighter in dark (#E5651C etc.); white on them measured 3.1–3.9, so dark uses the same fills as light.

## 4. SF Symbols policy and custom symbols
- SF Symbols for every control and row icon, filled in the tab bar, `.hierarchical` in rows; no text labels for Back/Close.
- Used: `house.fill`, `safari`, `person.2.fill`, `magnifyingglass`, `bell`, `chevron.left`, `xmark`, `square.and.arrow.up`,
  `ellipsis`, `location.fill`, `square.3.layers.3d`, `lightbulb.fill`, `qrcode.viewfinder`, `pause.fill`, `hand.raised.fill`,
  `waveform`, `figure.walk`, `moon.fill`, `globe`, `info.circle`.
- Custom symbols needed (SF Symbol templates, all weights, for A): `seal` (square seal outline / filled), `seal.badge.checkmark`
  (stamp earned), `seal.stack` (passport), `perforation.rectangle` (topic stamp). For B: `streetlamp`, `map.lit`. For C:
  `square.board`, `token`. The seal glyphs themselves (园, 庙 …) are content, rendered as text in the display face, not symbols.

## 5. Illustration and photo style
- **A**: topic photos inside a 7 pt paper border with perforated edges; enamel pins with a soft drop shadow on paper; no gradients on content.
- **B**: photos and the map run dark and full-bleed under bars; amber glow only on walked streets; no glow on text.
- **C**: photos inset in rounded tiles with a 6 pt district-colour base (“board tile”); tokens are round avatars with a colour ring.
- All: owner badge art is the only illustration source for collectibles; no stock illustration; no emoji in content.

## 6. Motion language
One spring family for all directions (only the signature content differs):

| Name | SwiftUI | Use |
|---|---|---|
| snappy | `.spring(response: 0.32, dampingFraction: 0.82)` | controls, selection, segmented, toggles |
| settle | `.spring(response: 0.45, dampingFraction: 0.86)` | cards, sheets, list inserts |
| stamp | `.spring(response: 0.32, dampingFraction: 0.62)` | the one bouncy spring: moments only |
| Zoom | `.matchedTransitionSource` + `.navigationTransition(.zoom)` | topic card → topic, stamp → stamp detail, team card → team cover |

All interruptible; numbers use `.contentTransition(.numericText())`; no looping decoration (the next-stop pulse runs 3
times then stops). Reduce Motion: springs become 0.2 s cross-fades, zoom becomes a fade, fog lifts as a fade, no hops.

### Four signature moments
| Moment | A · 朱印 | B · 灯火 | C · 棋盘 | Haptic |
|---|---|---|---|---|
| Stamp earned | Seal drops from 1.6× (stamp spring), ink bleeds out 240 ms, pin flips in | The map lamp swells into the pin card (zoom) | Square flips (rotation3D 180°, settle) to show the pin | `.impact(.heavy)` on landing, then `.success` |
| Run finished | Eight stop seals stamp in sequence (60 ms apart), last a date seal; stats count up | Route ignites in walked order over 900 ms; numbers count up | Token runs the whole track (90 ms per square), confetti on the last square | `.success` |
| Fog lifting | Ink-wash mask grows from the route, 600 ms | Fog mask follows the walker live; 400 ms halo on arrival | Squares turn from grey to colour, 40 ms apart | `.impact(.light)` per stop |
| Team joined | Four member seals merge into one team seal | New member's light flies to the team on the map | New token drops into the empty slot, one hop | `.selection` / `.success` |

## 7. Critique against the references

| Reference | What it does best | A · 朱印 | B · 灯火 | C · 棋盘 |
|---|---|---|---|---|
| **Telegram** (system frame, density, rows) | Pure system chrome, glass only on controls, rows that scale | Frame identical; seal rows add identity inside cards without touching chrome. Settings indistinguishable from system — correct | Same frame; event list is Telegram-dense (72 pt rows) | Same frame; colourful content forces monochrome tab tint, which Telegram also does |
| **Nike Run Club** (one focal number, bold) | One huge number per screen, everything else quiet | Weaker: numbers are SF bold, the focal element is the seal, not a number | Strongest: 23 %, 420 m, 1:12:08 are NRC-grade; risk: looks like a running app | Medium: ring + rounded numbers are friendly, not bold |
| **Strava** (map + stats) | Route on a map with a stats grid | HUD route as seals on a paper-veiled map is distinct but busier than Strava | Closest to Strava; the fog makes it ours | Board path over the map reads as a game, less precise as a route |
| **Gentler Streak** (warmth, character) | Soft colour, kind tone, a character | Warm paper and seal feel crafted and calm | Night palette is cool and serious | Closest: friendly tiles, tokens as characters; risk: childish for an adult night walk |
| **Tide Guide** (beautiful data, one hue) | Data presented as a calm, single-hue visual | Close: one accent, data as seals and a thin progress line | Close in light mode (one amber on grey) | Far: five hues compete |

Verdict per direction:
- **A** — most ownable and most 城瘾: it is built from what already exists (owner's enamel pins, seasonal stamp books,
  passport) and is rooted in a Chinese object every user knows. Works equally in light and dark; red only on seals, so R7
  holds. Weak spot: big numbers are plain — fix by borrowing B's compressed numerals inside the HUD only.
- **B** — the strongest single moment (fog lifting, “23 % 已点亮”) and the best HUD. Weak spots: generic “fitness app at
  night” look on screens without a map (team list, settings); light mode loses the glow.
- **C** — the most playful, best team status, natural home for the Monopoly game. Weak spots: five hues fight the cover
  photography; rounded type everywhere reads young; Apple-native but not distinctive outside games.

## 8. Recommendation

**Go with A · 朱印**, and borrow exactly one thing from B: the lit fog as the map layer on the play HUD and the roam map
(A's seals land on B's lights; the fog-lifting moment stays B's). Keep C's board squares for the City Monopoly game only.

Why: Apple Design Awards Innovation + Delight reward a novel, ownable idea expressed with Apple technology. The seal is a
single idea that drives all four moments (stamp, finish, fog, team), maps cleanly to SwiftUI (Canvas seal + springs +
`sensoryFeedback` + zoom transitions + Live Activity showing the next seal), and keeps every system surface (Settings,
lists, sheets) untouched.

Next steps if approved: token files (`CheinDesign`) with the A table incl. Increase Contrast; the seal view and custom
symbols; initiative B builds the four moments in A's language; re-skin home / topic / passport / team status in the proto.

## 9. Open questions for the owner
1. Pick a direction: A (recommended), B or C.
2. A's display face: bundle Noto Serif SC Black (subset ~45 glyphs in the prototype; a GB2312 subset is several MB) or use it only in pre-rendered art (seals, share images)?
3. Primary button: white in dark is confirmed; light uses label black in all three. Confirm, or use the accent in light?
