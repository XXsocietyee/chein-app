# 城瘾 Design Standards — research base

*2026-12-12. Sources:*
- *the apple-design skill family (HIG, Liquid Glass, WWDC18 "Designing Fluid Interfaces", WWDC23 "Animate with springs");*
- *other systems by name: Material 3 Expressive (motion physics), IBM Carbon (productive/expressive motion), Atlassian, Shopify Polaris, Linear, Revolut, Telegram iOS 26, Things 3, Arc / The Browser Company, Teenage Engineering;*
- *our files: `app/proto/proto.css`, `proto.js`, `motion-study/SPEC.md`, `ada/AUDIT-4.md`, and owner rules 1–26 (`proto-review-1-feedback.md`).*

**Owner rules are binding. Where research disagrees with them, the rule wins, and the conflict is noted.**

---

## 1. Principles

城瘾 should feel like **walking a real city at dusk with a pocketful of objects that have weight.** These seven principles say how.

1. **The city is the content; chrome defers.** This follows Apple's clarity/deference and Liquid Glass's "content first".
   - Glass floats above the map and photos. It never competes with them.
   - *Example:* in 漫游 the map fills the screen, and only the dock and one HUD capsule are glass (rule 3).
2. **Things have mass and momentum.** This follows springs over curves (WWDC23).
   - A flicked sheet, card or lens carries the finger's speed into the settle, and heavier objects settle slower.
   - *Example:* the seal (落印) is the heaviest object in the app. It gets a slower press-in, a dense thud, a 2–3% squash, a `.heavy` haptic and an ink bleed. It is never a bounce-scale.
3. **Nothing teleports (object permanence).** This follows matched geometry, Things 3 and Arc.
   - Every surface comes from somewhere and returns there.
   - *Example:* the free-explore card flies out of its tile, spins, floats, then goes back into the tile on close (rule 23). A pushed page that was zoomed open shrinks back into its card on swipe-back.
4. **Direct manipulation; the finger is in charge.** This follows fluid-interfaces rules: responsive, interruptible, redirectable.
   - Response starts within 1 frame of touch-down (SPEC rule 1).
   - Any motion can be caught mid-flight, and the object stays exactly where it is.
   - *Example:* the Telegram tab lens follows the finger 1:1 while held.
5. **Materials respond to light and touch.** This follows Liquid Glass lensing and Teenage Engineering's tactile honesty.
   - Glass brightens, magnifies and inflates under the finger.
   - Fog thins with distance and time, not by fading out.
   - *Example:* the water-drop lens on tabs and toggles (§6 of SPEC). Fog lifts in soft-edged blooms that follow your walked path (雾散, zz-mist.js).
6. **Reward is earned and quiet.** This follows Things 3, Gentler Streak and Revolut.
   - Celebrate one moment per session, at full strength: the stamp, a district lit, the recap.
   - Everything else is calm. There are no confetti defaults.
   - There is **no UI sound**; owner decision. Haptics carry the feel.
7. **One voice.** This follows Linear and Revolut.
   - One type scale, one radius scale, one glass recipe and one button hierarchy.
   - A jury should recognise a 城瘾 screen with the logo cropped out.

---

## 2. Foundations

**Colour (dark only)**

| Role | Token | Rule |
|---|---|---|
| Ground | `--bg #000`, `--surface #0A0A0B` | Settings family: solid black (rule 25/26 era). Other pages: blurred gradient from the page's hero or player image (rule 4, zz-bg.js). |
| Elevated card | `--elev #1C1C1E`, `--raised #2A2A2C` | Cards are **solid** elevated surfaces, not glass. |
| Text | `--ink #F8F8F8` / `--ink2 #C7C7C7` / `--ink3 #A8A8A8` | `ink3` is the floor for anything readable. Placeholder `--ph #9E9E9E` meets ≥4.5:1 on `#1C1C1E`. |
| Primary action | white fill, black text | Rule 18. **Never blue.** |
| Accent | `--link #0A84FF` (lens tint `#3E88F7`) | Selection, links, active tab only. |
| Brand | seal red (印) | Reserved for stamps, passport and recap. Not for errors. |
| Status | `--green` / `--red` / `--orange` | Always paired with an icon or text (see §7). Retire orange numerals and the green 出发 (AUDIT-4). |

**Materials.** There are three levels only.

| Level | Recipe | Use |
|---|---|---|
| G1 | `blur(20px) saturate(1.6)` + `rgba(28,28,30,.55–.86)` + 1px rim `rgba(255,255,255,.08–.16)` | Floating controls: dock, glass buttons, the ✕, HUD capsules, menus |
| G2 | Scroll-edge progressive blur, 60pt gradient mask, `blur(18px)` | Nav/top edge only (rule 21) |
| G3 | `blur(30px)` + 40–50% dim | Behind sheets and covers |

- Never glass on glass. A control sitting on a sheet becomes a solid `--raised` fill.
- Today there are 14 distinct blur radii (3–40px) and 110+ page `backdrop-filter`s. Collapse them to these 3 tokens: `--blur-ctl:20px`, `--blur-edge:18px`, `--blur-scrim:30px`.

**Typography.** Use SF Pro / PingFang SC, with `--sysd` at 20pt and above.

| Token | Size | Use |
|---|---|---|
| `--fs-34` | 34 | Large title |
| `--fs-28` | 28 | Hero / page head |
| `--fs-24` | 24 | |
| `--fs-20` | 20 | Section / card title |
| `--fs-17` | 17 | Body / row title / inline nav title |
| `--fs-15` | 15 | Secondary |
| `--fs-13` | 13 | Caption / field label |
| `--fs-12` | 12 | Minimum (badges only) |

- **Add `--fs-22`** for Revolut-style card numbers.
- **Ban** the half sizes found today (12.5, 13.5, 14.5, 15.5, 19, 26, 30). There are 20+ distinct sizes in pages now.
- zh needs +0.1 line-height vs en: 1.45 vs 1.35.
- Use tabular numerals (`font-variant-numeric: tabular-nums`) for timers, km and %.

**Spacing and layout.** These are the Revolut rhythm (rule 26) and are binding. Build on a 4pt grid.

| Token | Value |
|---|---|
| Side margin | 16 |
| `--gap-card` | 16 |
| `--row-h` | 62 |
| `--sec-top` | 30 |
| Field | 58 |
| CTA | 52 |
| Root title row | ≈76pt from top on an 874pt phone (rule 21) |
| Card inner padding | 18–20 |

**Radius.** Use continuous corners (squircle). In CSS that is `corner-shape:squircle` where supported; natively it is `.continuous`.

- Scale: 8 / 12 / 16 / **22 (cards, fields)** / 28 / pill / 38 (sheet, concentric with the 56pt device corner).
- Inner radius = outer radius − padding.
- Today there are 15+ radii in use (10, 14, 15, 18, 20, 24, 26…). Map them all to the scale.

**Iconography**
- SF-Symbols-style line glyphs at weight matched to adjacent text (regular next to 17pt, semibold in the dock), 20pt in rows, 24pt in the dock.
- Rendering is monochrome or hierarchical only.
- 3D or colour art only for badges, stamps and game covers.
- The publish icon is a paper plane (rule 25).

---

## 3. Motion & physics

**Spring presets.** Use these 5 and nothing else. The CSS uses `linear()` sampled from the spring.

| Token | Native (response / damping) | CSS | Use |
|---|---|---|---|
| `--spring-interactive` | 0.15 / 0.86 | follow the finger; on release use `--spring-snappy` | drag tracking, lens follow |
| `--spring-snappy` | 0.30 / 0.85 (≈15% bounce) | `--ease-glass` (SPEC) | press release, chips, tab lens, toggles |
| `--spring-smooth` | 0.40 / 1.0 | `--ease-sheet` (SPEC) | sheets, push/pop, page zoom open |
| `--spring-bouncy` | 0.45 / 0.70 (≈2.5% overshoot) | `--ease-pop` (SPEC) | pop-ups, dock expand, stamp landing, island |
| `--spring-heavy` | 0.55 / 0.75 | new `linear()` | seal, 3D card settle, district lit |

- The 25+ hand-tuned `cubic-bezier(.3,1.2–1.5,.5,1)` overshoots in proto.css and proto.js are retired. A bézier "spring" cannot inherit velocity.

**Interruptibility.** Every animation is driven by a value the code can read: WAAPI `currentTime`, or a JS spring state.
- On `pointerdown` during a settle, read the computed transform and continue from it. There is no jump and no input lock.

**Velocity hand-off**
- Release velocity is `v` in pt/ms. Normalised velocity is `v₀ = v / remaining distance`, and it feeds the spring (native `initialVelocity`).
- Applies to: swipe-back, sheet drag, card fling, lens drag, Dynamic Island swipes.
- Projection: decide the target from `x + v·τ` (τ ≈ 0.2 s), as iOS does, not from position alone.

**Rubber-banding.** Past a bound, the offset is `d' = (1 − 1/(d·0.55/dim + 1))·dim`. Applies to:
- scroll ends;
- sheet over-drag up;
- the lens past the first or last tab;
- swatch strips (≈8pt overshoot, 250ms return, per SPEC §13).

**Choreography**
- Content swaps take 70–150ms; shell and geometry moves take 220–360ms (SPEC rule 4).
- On open: the shell moves first, then content fades in (+150ms, no movement).
- On close: content leaves first (≈33ms), then the shell moves.
- List entry stagger: 30ms per item, cap 6 items, translateY 8pt + opacity.
- Never stagger anything the user is waiting to read.

**What stays still**
- The map under overlays.
- The status bar.
- Large titles. They collapse; they don't bounce.
- Text while it is being read.
- Background images. They get no parallax beyond 0.3×.

**Signature organic moments**

| Moment | Rule |
|---|---|
| 落印 seal | Hold 0.9s with a ring → heavy press → ink bleed → `.heavy` + `.success` haptic |
| 雾散 fog | Lifts along your walked path in blooms that soften over 1.2s |
| Card fly-out | The free-explore card flies from its tile (rule 23) |
| Tab lens | Liquid lens on the tab bar |
| Dock | Collapses toward the selected tab |
| Island | Live Activity |
| Recap | Replay (回放) |

**Haptics vocabulary** (`P.haptic(name)`)

| Name | Fires on |
|---|---|
| `selection` | tab, segment, picker tick |
| `light` | press-confirm, sheet detent snap |
| `medium` | drag lift (long-press), menu open |
| `heavy` | seal |
| `success` | stamp, purchase, district lit |
| `warning` | destructive confirm |
| `error` | failed check-in |

- Fire it on the frame the visual commits, never twice per gesture.
- Settings → 触感反馈 disables it.

**Reduce Motion**
- Zooms, flights and lens travel become a 200ms crossfade or a blur crossfade.
- Springs become `easeInOut(0.2)`.
- The seal becomes an opacity stamp plus the haptic.
- The fog clears in place.

---

## 4. Navigation & flow

**Dock (rules 7, 8, 9, 12, 24)**
- Layout:
  - 4 tabs: 首页 / 漫游 / 俱乐部 / 帖文;
  - plus an avatar capsule that expands to 频道 / 发布;
  - clear glass;
  - the selected tab is a dark see-through well.
- Minimise and expand:
  - It minimises after 40pt of downward scroll, collapsing toward the selected tab.
  - It expands on upward scroll with `--spring-bouncy`.
  - A tap on the mini dock only expands it.
- The mini player (继续游戏) appears only on 首页 (after scrolling into the feed) and on 漫游.
- On Threads-template pages the dock hides on scroll and a ＋ replaces it.

**Titles**
- Root pages: the large title sits left, on the same row as the right icons (rule 20). It collapses 1:1 with scroll to a centred 17pt title over about 52pt of travel.
- Hero pages show their name in the nav once the hero is scrolled past.

**Scroll edge**
- iOS 26 progressive blur plus a tint, fading out over about 60pt (rule 21).
- No hard bar, never a fade to black.
- Bottom CTAs and floating pills get the mirrored bottom edge (AUDIT-4 P1-12).

**Choosing a presentation**

| Situation | Use | Motion |
|---|---|---|
| Drill into a list row or settings | Push | `--spring-smooth`, old page −30% and 20% dim; the dock slides with its root page |
| Open a thing shown as a card or tile (post, club, theme, ticket) | Card zoom | Expand 360ms, no overshoot; return with a height undershoot (SPEC §4) |
| Short choice or picker, ≤ medium detent, no text input | Sheet (medium/large) | `--ease-sheet`; the dock fades out first (SPEC §5d) |
| A form, or content taller than the medium detent | Full-screen sheet (Revolut) | Rule 22 |
| Confirm or explain one thing (in-app) | Revolut card pop-up | Rule 18; icon + title + grey body + full-width pills |
| Free-explore station / in-game pop-up | Centred pop-up card | Rule 16. If it would scroll, use full screen instead (rule 23) |
| Game, map mode, camera | Full-screen cover | Single glass ✕ (rule 25) |
| Context actions | Long-press lift + glass menu (button→blob morph) | No dim (SPEC §2) |

**Back**
- Plain white chevron on plain backgrounds; a glass circle only over images (rules 11 and 20).
- Edge swipe works on every pushed page. A zoomed page shrinks back into its card.
- Sheets dismiss by dragging down from anywhere at the top of their scroll.

**Deferred sign-in**
- Browse, roam and the first stamp work without an account.
- `requireAccount` interrupts only at post or pay, then resumes the exact action.

**No dead ends**
- Every empty state offers one action.
- Every leaf page has back or ✕.
- A channel opened from a club has back (rule 20). 查看我的主页 opens 我的.

---

## 5. Components

**Buttons.** One hierarchy.

| Type | Spec |
|---|---|
| Primary | White fill, black 17pt semibold, 52pt, pill |
| Secondary | `rgba(255,255,255,.12)` fill, white text, 52pt |
| Tertiary | Text-only white, 44pt hit area |
| Destructive | Red text on secondary; filled red only in confirm cards |
| Glass circle | 40pt visual / 44pt hit: ✕, ✓, search, more (rules 11 and 25) |

- Press: scale 0.97 (or 1.12 for glass) plus brighten within 80ms; release on `--spring-snappy`.
- Disabled: 40% opacity, never grey-on-grey text.

**Lists and cells**
- 62pt rows.
- 40pt icon well (r=20).
- Title 17 / subtitle 15.
- Grouped into 22pt-radius cards with no hairlines (Revolut).
- Row highlight `rgba(255,255,255,.08)` shows ~100ms before the push.
- Swipe reveals actions; a full swipe deletes, with rubber-band (rule 13).

**Fields**
- 58pt, r=22.
- **Label inside the field**: a floating 13pt label that shrinks above the value on focus (Revolut, Polaris).
- *Today `.field label` sits outside, above the field. This is a gap.*
- Errors show inline under the field (13pt, red plus an icon) on blur, never in a toast.
- 必填 is shown as text.
- Toggles and pickers are native style (rule 10), with the glass knob lens.

**Tabs**
- Content tabs (clubs, 我的 ×4, 模板/玩法): MP-style text tabs, the selected one with an underline inset to the label (rule 6).
- Template 主题/玩法: Telegram folder tabs — glass capsule, count badges, a dark pill that becomes a lens on switch (rule 21).
- Content is swipeable 1:1, and the underline tracks proportionally.

**Pop-ups**
- Revolut dark card, r=38 (concentric).
- One 40pt glass ✕.
- Full-width pills: white primary, grey secondary.
- No text-only or blue-text alerts (rule 18).
- Glass, layered; a stacked sheet sits behind at 0.92 scale, +8pt and 20% dim (SPEC §5b).
- Height follows content live during tab switches.

**Cards**
- r=22, 16pt gap, solid `--elev`.
- Image cards use a progressive blur at the base under their text (rule 10).
- Every card is a zoom origin (`data-zoom`).

**States**

| State | Rule |
|---|---|
| Loading <300ms | Show nothing |
| Loading 300ms–2s | Skeleton **in the final layout** (same heights, r=22), shimmer 1.2s; no spinner over content |
| Loading >2s | Progress on the object being loaded |
| Empty | One icon, a bold one-line title, one grey sentence, one action |
| Error | Same as empty, plus a retry; keep stale content visible, with a banner rather than a wipe |
| Optimistic | Like, follow, join and stamp update instantly; roll back with a gentle shake + `warning` |

---

## 6. Content & language

**Language**
- zh-first. Every string also exists in **localised** English, not a literal translation (rule 17). The pipeline is `i18n/merge.py` with `delta_en_zz_override.json` overrides.
- Brand: **城瘾** in zh, **Chein** in en. **Never 城印.** The glyph 印 alone is fine for seals.
- Place names use their established English names: 外滩源 → Rockbund. Never pinyin-literal "Bund Origin".

**Tone**
- Warm, brief, a fellow walker.
- zh: no 您 unless it is legal copy.
- The narrator never says 阿姨 (Xmas story rules).
- No exclamation marks in system copy.
- Celebrate facts ("这是你在黄浦的第 12 枚印"), not adjectives.

**Labels**
- Verbs for buttons: 盖印 / Stamp, 出发 / Go, 继续 / Continue.
- en button labels ≤ 2 words. There must be room for 1.3× zh length plus Dynamic Type with no wrap. *Check in / Hold to stamp wrapping is a P0 in AUDIT-4.*

**Numbers and units**

| Kind | Format |
|---|---|
| Distance | zh `1.2 公里`; en `1.2 km`; < 1 km in metres (`850 m`) |
| Duration | `42 分钟` / `42 min`; timers `mm:ss` in tabular nums |
| Percent | 1 decimal, `12.9%`, **the same fixture value everywhere** (AUDIT-4 P1-2) |
| Counts | zh `1.2万`; en `12K` |
| Currency | `¥38` |

**Dates**
- Relative up to 7 days (刚刚, 3 小时前 / just now, 3h).
- Then `12月12日` / `Dec 12`; add the year only if it is not the current year.
- Via `P.fmtDate`.

**Naming**
- One name per concept: 印章 (stamp) ≠ 徽章 (badge); 帖文 (post); 频道 (channel); 俱乐部 (club); 漫游 (roam).
- No sub-labels beside section titles (rule 22).
- No placeholder or test fixtures in anything a reviewer sees.

---

## 7. Accessibility & inclusivity

**Targets**
- ≥44×44pt for everything tappable, including date chips (36pt visual → 44pt hit), dock wells and the ✕.
- ≥8pt between adjacent targets.

**Contrast**
- Body text ≥4.5:1; large text (≥20pt or 17pt bold) and glyphs ≥3:1.
- Text on glass or images sits on a scrim or a progressive blur that guarantees 4.5:1 at the worst sample.
- `ink3 #A8A8A8` is the dimmest text allowed.

**Dynamic Type**
- All sizes map to text styles: 34 → largeTitle, 28 → title1, 20 → title3, 17 → body/headline, 15 → subheadline, 13 → footnote, 12 → caption1.
- Layouts reflow at AX sizes:
  - rows go to 2 lines;
  - side-by-side pills stack;
  - the dock keeps icons and drops labels.
- Prove it natively; in HTML, test with root `font-size` at 1.35×.

**VoiceOver**
- Every glass icon button has a zh and en label.
- Custom tabs expose `tablist` / `tab` with `aria-selected`.
- The map exposes a rotor of places (native).
- Holds (seal) have a direct action. *Done: onboarding.js:338.*
- Cards announce as one element: title, meta, action.

**Reduce Motion**
- The panel toggle and `prefers-reduced-motion` both reach `reduce()`. *This now checks `.reduce-motion` — verified in proto.js:308.*
- Replacements are listed in §3.

**Reduce Transparency**
- All G1, G2 and G3 levels become solid `#1C1C1E` / `#000` at 92%.
- Add `@media (prefers-reduced-transparency: reduce)` plus the panel toggle. *Not present today.*

**Increase Contrast.** Rims go to 1px `rgba(255,255,255,.35)`, and `ink2`/`ink3` go to `ink`.

**Colour-blind-safe**
- Status is never colour alone: online dot plus label, 必填 as text, owned vs others' properties in Monopoly by pattern or icon.
- Avoid red/green-only pairs. Seal red vs success green always comes with a glyph.

**Inclusivity**
- Location priming explains When-In-Use vs Always, with reduced-accuracy and denied branches that still play.
- Fuzzed nearby uses a 200m disc.
- Safety share.

---

## 8. Gaps & improvements (prioritised)

`H` = provable in the HTML prototype; `N` = native only.

**P0 — the feel the owner asked for**

| # | Gap | Change | Proof |
|---|---|---|---|
| 1 | Springs are fake (25+ overshoot béziers; `--spring:cubic-bezier(.32,1.28,.52,1)`) | Add a ~40-line `P.spring({from,to,v0,response,damping,onUpdate})` rAF integrator in proto.js, plus the 5 `linear()` tokens (§3) in the proto.css token block. Migrate push, pop, sheets, lens and pop-ups. | H |
| 2 | No velocity hand-off on swipe-back | `edgeSwipe` (proto.js ~384–428) measures `v` but settles on a fixed `cubic-bezier(.2,.9,.3,1)`. Feed `v₀` into `P.spring`. On pointerdown mid-settle, read the computed `translateX` and resume. | H |
| 3 | A zoomed page swipes back as a slide | When `top.origin` exists, map drag progress to the clip/scale toward the card rect, and release into the card with the height undershoot. | H |
| 4 | Sheets have no drag | `.grab` click only toggles `large` (proto.js:500). Add 1:1 drag on the grabber and header: snap between medium, large and dismiss by projected position; rubber-band above large; the dim follows progress. | H |
| 5 | Too many glass layers | 14 blur radii; 48 `backdrop-filter`s in proto.css; 110+ in pages. Use the 3 blur tokens (§2). Content cards in onboarding, impact and widgets become solid `--elev`. | H |
| 6 | No haptics helper | `navigator.vibrate` in about 10 files (a no-op on iOS); `GP.haptic` only in gameplay. Add `P.haptic(name)` with a review-panel chip "◉ .success" and route all calls through it. The native build maps to `UIImpactFeedbackGenerator` etc. | H (visual) / N (feel) |

**P1 — continuity and coherence**

| # | Gap | Change | Proof |
|---|---|---|---|
| 7 | Shared-element continuity is partial | Every avatar, cover and stamp that appears on both pages morphs (FLIP via `data-share` ids). Recap stamp → passport slot. | H |
| 8 | No rubber-band at scroll ends or on the lens | CSS overscroll can't do it in iframes; JS rubber-band on the custom scrollers, lens and tab strips. | H partial / N |
| 9 | Pull-to-refresh is a state, not a gesture | feed.js:91 simulates it. Make it a 1:1 pull: the stamp glyph inks in with progress, releases at 64pt with `light`, then a spring return. | H |
| 10 | Loading shifts layout | Add a `.skel` component (r=22, row-h 62, shimmer 1.2s) and the 300ms rule. *No skeleton class exists in proto.css today.* | H |
| 11 | Type and radius sprawl | 20+ font sizes including halves; 15+ radii. Codemod pages to `--fs-*` and `--r-*`; lint grep in CI. | H |
| 12 | Labels sit outside fields | Floating label inside the 58pt field (proto.css `.field label`). | H |
| 13 | No Reduce Transparency | Media query plus panel toggle → solid fills. | H |
| 14 | Sheet stacking values | 0.95 → **0.92 + 8pt + 20% dim**. Sequenced present: the dock fades, then the sheet rises. | H |
| 15 | Fold the 31 `!important` patches into component rules before SwiftUI handoff | proto.css tail | H |

**P2 — delight and native proof**

| # | Change | Proof |
|---|---|---|
| 16 | Glass toggle knob lens; button → blob menu morph on every ⋯ | H |
| 17 | Avatar sinks into the Dynamic Island on profile scroll | H |
| 18 | Seal at 120Hz with a Core Haptics custom pattern (thud + ink) | N |
| 19 | MapKit fog with real Live Activity, widgets and App Intents | N |
| 20 | Dynamic Type AX5 reflow and VoiceOver map rotor | N |

**Sound:** none, per the owner. Keep 触感反馈 as the only feedback setting.
