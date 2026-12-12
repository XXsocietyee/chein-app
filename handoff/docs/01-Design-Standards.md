# 城瘾 Design Standards

Live version (comment and edit): https://claude.ai/artifact/EswtDyzqXuS2de1Ap2k4Mg · 2026-12-12
Machine-readable values: `../design-system/tokens.json`. Binding owner decisions: `03-Owner-Decisions.md`.

## Principles

城瘾 should feel like walking a real city: things have weight, nothing appears from nowhere, and every screen hands you to the next one.

| Principle | What it means | Where you see it |
| --- | --- | --- |
| Content first, chrome recedes | Map, photo, story are the interface; controls float on glass and step back while you read or scroll | dock shrinks on scroll; backgrounds come from the content; scroll edge fades under the status bar |
| Nothing teleports | Objects keep identity between states; what you tapped grows into the next screen and shrinks back | shop tile → 3D card; club card zooms into the club page; menus grow from their button; shared pictures fly between pages |
| Things have mass | Springs, momentum, slight overshoot; release speed carries into the settle | water-drop tab lens; swipe-back finishes by velocity; draggable sheets |
| Materials respond | Glass refracts and deepens when pressed; solid where reading matters | see-through selected tab; solid black settings; frosted ✕ |
| One gesture, one meaning | Same gesture, same result, always undoable | edge swipe = back; long-press = lift; drag to bottom = delete with undo |
| Calm by default, delight at the moment | Quiet screens; motion and haptics budget goes to signature moments | 落印 seal, 雾散 fog lift, route replay |
| Honest and local | Say what happens and why, natively in each language; never trap the player | location priming with reduced/denied paths; sign-in only when saving, posting or buying |

## Foundations

### Colour
- Ground: content pages use a blurred ambient image (club, theme, or the player's own background) fading to #0A0A0B. Settings, privacy, about, address and similar utility pages are solid #000 with #1C1C1E cards.
- Primary: white #F8F8F8 pill, black text, one per screen. Secondary: grey pill rgba(120,120,128,.28) / #48484C. Destructive: red text #FF5A5F on the grey pill.
- Accent blue #0A84FF only for the selected tab icon, live state and small marks — never button text.
- Status: green #30D158, orange #FF9F0A, red #FF453A (seal ink, errors); always paired with a word or icon.

### Materials
| Layer | Material | Used for |
| --- | --- | --- |
| Content | photo, map, blurred ambient | page backgrounds |
| Surface | #1C1C1E solid (rgba(28,28,30,.92)) | cards, groups, fields |
| Floating chrome | glass blur 20, saturate 170 %, 0.5 pt rim | dock, nav buttons, ✕, menus |
| Sheets / pop-ups | glass blur 30, saturate 180 % | sheets, Revolut cards |
| Lens | blur 6, brightness .85 | selected-tab well, toggle knob |
| Overlay | rgba(0,0,0,.72) scrim | behind decisions |

Glass only floats above content; never more than two glass layers deep; text never sits on a busy photo without scrim or blur.

### Type
SF Pro in both languages; tabular numbers. Scale 12 · 13 · 15 · 17 · 20 · 24 · 28 · 34. Large titles 34/700; section headings 20/600; body and row titles 17; secondary 15; captions 13; nothing under 12.

### Spacing and shape
| Token | Value |
| --- | --- |
| Side margin | 16 pt |
| Card gap | 16 pt |
| Section top | 30 pt |
| Row height | 62 pt (icons 40 pt round, inset 18) |
| Field height | 58–62 pt, label inside at top (13 pt grey), value 17 |
| CTA | 52 pt pill |
| Hit target | 44 pt minimum |
| Radius | 8 · 12 · 16 · 22 · 28 · pill; sheets 38; continuous corners natively |

### Capsule geometry (from the Dynamic Island)
H = capsule height, I = icon size.

| Rule | Value | Island (H 36, I 22) |
| --- | --- | --- |
| Icon inset from the cap | (H − I) / 2 | 7 pt |
| Text inset from the cap | (H − I) / 2 + 0.22 × H | 15 pt |
| Icon–text gap | 0.35 × I | 8 pt |
| Vertical centring | label trimmed to cap height and baseline | — |
| Asymmetric glyphs | play ▶ shifts ~8 % toward its light side | mini-player play |
| Nested shapes | inner radius = outer radius − inset | expanded island 44 around a 52 ring → 18 pt |

Applies to chips (26), small pills (36), glass text pills (34–40), CTAs (52), toasts (text-only, H/2 insets), the dock (4 pt concentric inset), the mini player and the island.

## Motion and physics

### Spring presets
| Name | Feel | Native (SwiftUI) | Used for |
| --- | --- | --- | --- |
| Press | instant, 80 ms | .snappy | touch-down scale + brighten |
| Glass | fast, no bounce (response .24, damping 1) | .smooth(duration: 0.24) | tab lens, segmented thumb |
| Sheet | rise, no overshoot (.33 / 1) | .smooth(duration: 0.33) | sheets |
| Pop | 2.5 % overshoot (.36 / .78) | .bouncy(duration: 0.4, extraBounce: 0.05) | menus, centred cards, seal |
| Push | (.36 / .86) | .smooth(duration: 0.36) | navigation |
| Content swap | 70–150 ms cross-fade | .easeOut(0.12) | tab content, state changes |

### Rules
1. Press reacts within one frame of touch-down.
2. Everything in flight is interruptible and can be grabbed mid-settle.
3. Release velocity carries into the spring; finish/cancel by projected position (position + velocity × 0.2 s).
4. Continuity: the touched object becomes the next screen; shells move first, content fades in after.
5. Blur is a transition material (8–12 px) for menus, alerts, labels.
6. Rubber-band at edges (resist to about one third of travel).
7. Only the subject moves; staggers 28–60 ms per item, max six.

### Signature moments
- 落印 seal: hold 0.9 s to fill the ring; seal drops with pop overshoot and ink bloom; rigid haptic on contact, success after.
- 雾散 fog lift: fog thins along the walked path in real time.
- Water-drop lens: selected tab swells 1.33× as a clear rimmed lens while travelling, lands dark.
- 3D shop card: flies from its tile, spins once, floats; drag turns it.
- Pull to refresh: a seal ring inks in with the pull, releases at 64 pt.

### Haptics (no sound, ever)
selection (tabs, pickers) · light (lift, drop, back) · medium (drag pick-up) · rigid (stamping) · success (completion) · warning (destructive confirm) · error. Every haptic pairs with a visible motion.

### Reduce Motion / Transparency
Travel becomes 150 ms cross-fades; parallax, float and spin dropped; seal appears without the drop. Reduce Transparency turns all glass solid #1C1C1E.

## Navigation and flow

### Dock
- Left capsule 首页 · 漫游 · 俱乐部 · 帖文; right: avatar expanding to 频道 and 发布 (paper plane). One glass, one selected style.
- Expanded: 频道/发布 switch pages and the menu stays open; only Home collapses it.
- Scrolling shrinks the dock to the tab circle + 继续游戏 card + avatar; tapping the circle only expands it.
- On post pages and Templates the dock slides away on scroll and a glass ＋ replaces it.
- 继续游戏 shows on 漫游, and on 首页 only once scrolled into the feed; never on 漫游护照 or other tabs.
- The dock steps away before a sheet or pop-up rises.

### Titles and top edge
- Root titles 34 pt left, on the row of the right icons; glide to a centred 17 pt title on scroll.
- Pushed pages: back chevron, then large title with 24 pt clear. Bare chevron on plain backgrounds; glass circle only over imagery.
- Top edge: iOS 26 scroll edge — content blurs and fades over ~60 pt; never a bar, never solid black.

### What opens how
| The player is… | Use | Example |
| --- | --- | --- |
| going deeper into one thing | push, zooming from the card | club card → club page |
| choosing among a few options | bottom sheet sized to content | city switch, publish choice |
| confirming a decision | centred Revolut card, white primary on top | leave club |
| filling a form / anything that scrolls | full-screen sheet with glass ✕ | add chapter, game picker |
| mid-game | centred pop-up | free-explore station |
| exploring one object | the object becomes the screen | shop tile → 3D card |

A centred pop-up never scrolls; if it would, it becomes full screen.

### Back and flow
- Left-edge swipe goes back everywhere, following the finger; a page opened from a card shrinks back into it.
- Every pushed screen has a way back (a club's channel shows "‹ 俱乐部").
- No dead ends: empty states offer the next step; errors keep what the player typed.
- Sign-in deferred until save, post or buy, then resumes the action.

## Components
| Component | Standard |
| --- | --- |
| Primary button | white pill, black 17/600, 52 pt, one per screen |
| Secondary | grey pill, white text |
| Destructive | red text on grey pill, confirmed by a centred card |
| Text links | not used for actions; no blue text buttons |
| Close | one 40 pt frosted-glass circle, 17 pt ✕, top-left of every sheet and pop-up |
| List row | 62 pt, 40 pt round icon, 17 title, 15 grey subtitle, chevron only when it pushes |
| Group | 22 pt corners, 16 apart, heading 15/600 grey with 30 above |
| Field | 58–62 pt, 22 corners, label inside, error in red under the field |
| Page tabs | mini-program underline tabs, label-width underline, equal gaps in English |
| Category tabs | Telegram folder tabs: glass capsule, count badges, dark pill → lens while moving |
| Picker sheet | 全部 first, then categories; grey icons; 68 pt rows |
| Pop-up | Revolut card: icon, bold title, grey text, full-width pills, 72 % scrim |
| Toast | rises from the bottom above the dock; never covers a title |
| Content card | photo-led, progressive blur behind text, 22 corners; long-press lifts |
| Empty / loading / error | one forward action / skeletons in final layout after 300 ms / say what happened + keep input |
| Editors | long-press drag, drag to bottom deletes with undo; no arrows or ✕; inputs grow |
| Toggle | iOS switch; knob becomes a glass lens while pressed |

## Content and language
- 城瘾 in Chinese, Chein in English; never 城印. Places: pinyin + English type (永嘉路 → Yongjia Road, 外滩源 → Rockbund).
- Voice: short, warm, specific; say what happens next. No exclamation marks in errors.
- No sub-labels or counts in section titles (附近活动, not 附近活动 本城推荐; 活动, not 4 个活动).
- Numbers: tabular; English 82K, "6/6 stops", "From ¥39", real plurals.
- Dates: 12月12日 周六 19:30 / Sat, Dec 12 · 19:30 (24-hour for now).
- Every label checked in English (30–60 % longer); no mid-word truncation.
- Decorative glyphs (seals, initials) stay Chinese and are marked not to translate.

## Accessibility
- 44 pt targets including map pins, chips, radio circles.
- Contrast 4.5:1 text, 3:1 icons; scrim or blur behind text on photos.
- Dynamic Type to AX5; rows grow, never truncate.
- VoiceOver labels in zh and en; the seal hold works as a single action; maps expose places as a list.
- Reduce Motion / Reduce Transparency as above; status never colour-only.
- Works without precise location or without location; nearby visibility off by default, fuzzed ~200 m.

## Status of the improvement plan (prototype v35)
- P0 done: spring physics, velocity swipe-back, card pages shrink back into their card, draggable sheets, three glass levels, haptics vocabulary.
- P1 done: shared-element flights, pull-to-refresh, skeleton rules, floating labels, Reduce Transparency, sheet stacking, type/radius snapped to scales. Rubber-band at every scroll end is native-only.
- P2 done in HTML: glass toggle lens, all ⋯ menus morph from their button, avatar sinks to the island, capsule geometry.
- Native only: 120 Hz seal with Core Haptics, MapKit fog, Live Activities, widgets, App Intents, AX5 reflow, VoiceOver map rotor.
- Before handoff: do not port the late `!important` override blocks at the end of proto.css — build components from `tokens.json` and this document instead.
