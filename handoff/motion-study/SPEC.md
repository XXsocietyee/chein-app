# Motion & Interaction Spec — reference study (Telegram iOS 26, Trip Way, Apple Music)

Study date 2026-12-11. All measurements come from frame bursts of the screen recordings (1320×2868 @3x, so **1 pt = 3 recording px**). Durations come from 60 fps resampling (`fps=60`). The sources are variable-frame-rate, so treat any single-frame value as ±16 ms. Burst images sit next to this file. Each image is a grid read left→right, top→bottom, with one cell per frame at the rate in its filename.

Units below: **pt = CSS px** on a 440-px-wide phone viewport.

Source keys:
- **TG** = `ScreenRecording_12-11-2026 19-38-13_1.MP4` (Telegram, dark)
- **TW1** = `19-41-51_1.MP4` (Trip Way, light)
- **TW2** = `19-43-02_1.MP4` (Trip Way)
- **AM** = `16-57-22_1.MP4` (Apple Music)
- **TH** = `17-42-58_1.MP4` (Threads, skimmed only)

---

## 0. Shared tokens (use these everywhere)

```css
:root{
  /* springs as linear() — sampled from the recordings */
  --ease-glass: linear(0, .12 6%, .43 30%, .69 50%, .80 62%, .88 75%, .95 88%, 1);      /* TG tab lens travel, ~critically damped, fast start */
  --ease-sheet: linear(0, .12 10%, .44 20%, .63 30%, .77 40%, .84 50%, .91 60%, .95 70%, .985 85%, 1); /* TW sheet rise */
  --ease-pop:   linear(0, .30 9%, .62 19%, .86 30%, 1 40%, 1.025 50%, 1.012 62%, .998 78%, 1);        /* ~2.5% overshoot, 1 visible oscillation */
  --ease-out-soft: cubic-bezier(.25,.8,.25,1);
  --ease-in-quick: cubic-bezier(.4,0,1,1);

  --dur-press: 80ms;      /* glass press-in */
  --dur-fade: 70ms;       /* tab content crossfade */
  --dur-lens: 240ms;      /* tab lens travel (any distance; 1 tab ≈ 200ms, 3 tabs ≈ 240ms) */
  --dur-menu: 300ms;      /* button→menu morph */
  --dur-popover: 220ms;
  --dur-sheet: 330ms;
  --dur-push: 340ms;

  --glass-rim: inset 0 0 0 1px rgba(255,255,255,.32);              /* 1px rim seen on lens/toggle knob */
  --glass-rim-spec: inset 1px 1px 0 rgba(255,255,255,.45), inset -1px -1px 0 rgba(255,255,255,.18);
}
```

Interaction rules observed in every reference:
1. **Press is immediate.** Every glass control changes within 1 frame of touch-down (scale up and brighten), never on touch-up.
2. **Blur is the transition primitive, not only opacity.** Menus, alerts, labels and toolbar swaps all cross through a `filter: blur(8–12px)` state.
3. **No background dimming for menus or popovers.** Dimming only happens for sheets, at 40–50% black.
4. **Content swaps are very short** (70–150 ms). Shell or geometry moves are longer (220–360 ms).

---

## Ranking — by improvement for a dark glassy iOS-style app

| # | Interaction | Why |
|---|---|---|
| 1 | TG tab bar lens (§1) | Signature iOS 26 feel; seen on every screen |
| 2 | Button→menu blob morph, source-anchored popovers (§2, §3) | Replaces generic fade/scale popups |
| 3 | Card↔page zoom with stack collapse and content-first fade (§4) | The biggest moment in a map/trip app |
| 4 | Sheets: rise curve, stacking, floating inset variant, header glass that materialises, soft scroll-edge (§5) | Used for all forms |
| 5 | Glass toggle / slider knob lens (§6) | Cheap and very "iOS 26" |
| 6 | Push/pop with parallax, and the tab bar travelling with the page (§7) | Basic navigation polish |
| 7 | Apple-Music dock minimise / expand (§8) | Already partly built; refine the choreography |
| 8 | Glass button press, metaball merge of nav buttons (§9) | Edit-mode feel |
| 9 | Segmented tabs (§10) | Passport-style tabs |
| 10 | Alert / confirm popover blur-in, blurred progress overlay (§11) | Confirms |
| 11 | Edit-mode toolbar dissolve (§12) | Multi-select |
| 12 | Colour sheet and swatch scroller (§13) | Theme picker |
| 13 | Profile header collapse into the Dynamic Island (§14) | Profile page |
| 14 | Chat-list folder swipe, Threads skim (§15) | Low |

---

## 1. Telegram tab bar — travelling liquid-glass lens ★★★

**Source:** TG 3.41 s (settings→contacts, 3 tabs), 7.9 s (contacts→settings), 46.9 s (settings→calls). **Images:** `tg_tabbar_lens_closeup_3.41s.jpg` (best), `tg_tabbar_tap_settings_to_contacts_60fps_3.1s.jpg`, `tg_tabbar_contacts_to_settings_30fps_7.9s.jpg`, `tg_tabbar_settle_icon_bounce_30fps_46.9s.jpg`, `tg_tab_content_swap_3.4s.jpg`.

**Geometry at rest**
- **Bar:** floating capsule 397 × 62 pt, bottom ≈ 21 pt above the screen edge.
  - Fill: dark glass `rgba(28,28,30,.86)` + `backdrop-filter: blur(20px) saturate(1.6)`.
  - Edge: 1 px rim `rgba(255,255,255,.08)`.
- **Selected indicator at rest:** a *sunken, darker* capsule, 107 × 53 pt (inset 4.5 pt), fill `rgba(0,0,0,.55)`, no rim.
  - Selected icon and label are tinted accent (#3E88F7).
  - Other tabs are white at 100%. They are **not** dimmed grey.

**Frame-by-frame (tap on far tab, 60 fps)**

| t (ms) from touch | What happens |
|---|---|
| 0–67 | **Press inflation at the origin.** The resting pill grows (≈1.08 w) and turns from opaque dark into a *lens*. The icon under it is magnified ≈1.12× with a red/blue chromatic fringe on the edges. |
| 67–83 | Lens detaches and is already ~40% of the way to the target (very high initial velocity). |
| 83–233 | **Flight.** Lens **width 127→143 pt (≈1.33× resting, ≈1.4 tab widths)**. **Height ≈55 pt**, so the lens stays *inside* the bar's 62 pt and never grows taller than the bar. Fill nearly transparent (`rgba(0,0,0,.15)`). **1 px rim** `rgba(255,255,255,.35)`, brighter on the top-left and bottom-right arcs. Icons/labels *under* the lens render in the accent colour, magnified ≈1.1×. The **whole bar scales 1.02–1.03 and lightens** (fill → `rgba(58,58,60,.9)`, a soft vertical gradient) while the lens is active. |
| Progress of the lens centre | 83 ms .43 · 117 .59 · 133 .69 · 150 .73 · 167 .80 · 183 .84 · 200 .88 · 217 .91 · 233 1.0 → `--ease-glass` over 240 ms |
| 233–250 | **Land.** Rim fades and the lens fill darkens to the resting `rgba(0,0,0,.55)` in 1–2 frames. The pill is ≈1.15× wide at handoff. |
| 250–500 | **Settle.** Pill width 1.15 → 1.0 with ~3% under/overshoot. The bar scale returns to 1.0. The selected SF symbol plays a **bounce** (phone icon wiggles, scale 1→1.15→1 over ~350 ms). |
| ≈150–220 | **Screen content crossfade.** Old screen opacity 1→0 and new 0→1, overlapped, ≈70 ms. **No slide, no scale.** It starts about when the lens passes the midpoint, not on touch-down. |

**Drag:** the lens follows the finger 1:1 while held. On release it snaps to the nearest tab with the same `--ease-glass`. The press state lasts as long as the finger is down: frames 0–4 above repeat indefinitely while held.

**Web implementation sketch**
```css
.tabbar{position:fixed;left:50%;bottom:calc(21px + env(safe-area-inset-bottom));width:397px;height:62px;
  transform:translateX(-50%) scale(var(--bar-s,1));border-radius:31px;
  background:rgba(28,28,30,.86);backdrop-filter:blur(20px) saturate(1.6);
  transition:transform 250ms var(--ease-pop), background-color 120ms;}
.tabbar[data-lens]{--bar-s:1.025;background:rgba(58,58,60,.9);}
.pill{position:absolute;top:4.5px;height:53px;width:107px;border-radius:27px;background:rgba(0,0,0,.55);
  transform:translateX(var(--x)) scaleX(var(--sx,1));transition:transform var(--dur-lens) var(--ease-glass);}
.pill.lens{height:55px;top:3.5px;background:rgba(0,0,0,.15);box-shadow:var(--glass-rim-spec);
  --sx:1.33;backdrop-filter:blur(1px) saturate(1.4);}
/* accent copy of icon row, clipped to the lens rect, scale(1.1) around the lens centre */
.tab-icons.accent{color:#3E88F7;clip-path:inset(4px calc(100% - var(--lensR)) 4px var(--lensL) round 27px);transform:scale(1.1);transform-origin:var(--lensCx) 50%;}
.screen-swap-out{animation:fade-out 70ms linear forwards}
.screen-swap-in{animation:fade-in 70ms linear}
@keyframes sym-bounce{0%{transform:scale(1)}35%{transform:scale(1.15)}70%{transform:scale(.97)}100%{transform:scale(1)}} /* 350ms */
```
Chromatic fringe (optional): duplicate the icon layer under the lens as `filter: drop-shadow(1px 0 0 rgba(255,0,80,.5)) drop-shadow(-1px 0 0 rgba(0,120,255,.5))` during flight only.

---

## 2. Button → menu "blob" morph ★★★

**Source:** TG 50.2 s open / 51.4 s close (contacts sort button, dark); TW1 7.6 s open / 8.65 s close ("…" button, light). **Images:** `tg_menu_morph_open_50.2s_60fps.jpg`, `tg_menu_morph_close_51.4s_60fps.jpg`, `tw_more_menu_morph_open_7.6s_60fps.jpg`, `tw_more_menu_morph_close_8.65s_60fps.jpg`.

**Open**

| t (ms) | Element | Value |
|---|---|---|
| 0–80 (touch-down) | button | scale 1 → **1.25** (TG) / 1.0–1.05 (TW), fill brightens (#2c2c2e → #48484a) |
| touch-up +0–50 | button | scale → **0.75**, opacity holds |
| +50–100 | button | collapses to a **≈0.3× blurred dot** (`blur(4px)`). The icon is gone. |
| +100–300 | menu shell | grows **from the button centre** (`transform-origin` = button centre, menu opens toward screen centre: down-right for a top-left button, down-left for a top-right button). Scale (.25,.3) → 1. Shape goes from an ellipse (radius 50%) to a rounded rect (radius 26 pt). Mid-flight it is wider than tall (squash ≈1.15:1). |
| +150–300 | menu content | `blur(12px)` → 0, opacity 0 → 1 (content is visible blurred during the growth, not added at the end) |
| +300–420 | settle | ~1% position overshoot. The panel drifts ≈2 pt, then rests. |

- Panel styling: TG dark `rgba(44,44,46,.82)` + `backdrop-filter: blur(24px)`. TW light `rgba(80,80,86,.85)` (a dark menu even in the light app).
- There is no outline. There is a soft shadow `0 12px 40px rgba(0,0,0,.25)`.
- **The background is not dimmed.** Whatever is under the menu is simply blurred by the backdrop filter.

**Close:** content blur 0→10 px and opacity→0 (0–60 ms). The shell shrinks back to button size at the button position (60–230 ms, `--ease-out-soft`). The button icon blurs back in (230–280 ms). The button keeps a pressed tint for ~100 ms, then returns to normal.

```js
// WAAPI
menu.animate([
  {transform:'translate(var(--dx),var(--dy)) scale(.28,.3)',borderRadius:'50%',filter:'blur(10px)',opacity:.6},
  {transform:'translate(0,0) scale(1.03,.97)',borderRadius:'28px',filter:'blur(3px)',opacity:1,offset:.7},
  {transform:'none',borderRadius:'26px',filter:'blur(0)',opacity:1}
],{duration:300,easing:'cubic-bezier(.2,.9,.25,1)',delay:60});
btn.animate([{transform:'scale(1.25)'},{transform:'scale(.3)',filter:'blur(4px)',opacity:0}],{duration:100,easing:'ease-in',fill:'forwards'});
```

---

## 3. Source-anchored popover (date picker) ★★★

**Source:** TW1 47.5 s open, 46.55 s close. **Images:** `tw_date_popover_open_47.5s_60fps.jpg`, `tw_date_popover_close_46.55s_60fps.jpg`.

- **Open (≈220 ms after the first visible frame):**
  - The popover appears **at the source chip** at ≈0.35 scale, opacity ≈0.3, `blur(10px)`.
  - It translates toward its final position while scaling to 1 (path ≈ 120 pt down-left).
  - Content is visible all the way (the calendar is legible but blurred from ~40%).
  - Overshoot ≈1–2% then settle.
  - `transform-origin` = the anchor point on the popover edge nearest the source.
- **Close (≈150 ms):** scale 1 → 0.3 toward the source, `blur(0→10px)`, opacity→0, `--ease-in-quick`. Close is noticeably faster than open.
- **Styling:**
  - Light frosted card `rgba(246,245,250,.92)` + `backdrop-filter: blur(30px)`, radius 26 pt.
  - Big diffuse shadow `0 24px 60px rgba(30,20,60,.18)`. No outline.
  - **No backdrop dim.**
- Selected day: grey circle `rgba(0,0,0,.08)` + bold.

```css
@keyframes pop-in{from{transform:translate(var(--fromX),var(--fromY)) scale(.35);opacity:.3;filter:blur(10px)}
  60%{filter:blur(2px);opacity:1} to{transform:none;opacity:1;filter:none}}
.popover{animation:pop-in 220ms var(--ease-pop)}
```

TG variant (storage "Clear cache" confirm, TG 84–85 s, `tg_source_popover_and_blur_overlay_83.5s_6fps.jpg`): the confirm card appears directly above its trigger button (iOS 26 action sheets are now source-anchored popovers). It uses the same blur-in and is under 170 ms.

---

## 4. Card ↔ page zoom (Trip Way) ★★★

**Source:** TW2 3.1 s card→page, 1.6 s page→card. **Images:** `tw_card_to_page_zoom_3.1s_60fps.jpg`, `tw_page_to_card_return_1.6s_60fps.jpg`.

### 4a. Card → page (≈750 ms total, two phases)

**Phase A — stack collapse (0–280 ms)**
- The tapped (front) card slides **up** to the top slot of the stack.
  - It travels ≈25 pt and its visible height compresses ≈0.6× as it covers the peeking back card.
  - The back card slides under it and disappears. The "Bookmarks" bar is also covered.
- Easing: `--ease-out-soft`.
- The nav title ("Trip Way") fades out in the last 60 ms (280–300).
- The tab bar fades out in 30 ms at ≈300 ms.
- The header glass buttons (Premium/settings/+) stay but go to *blank grey blobs* (labels blur out).

**Phase B — expand (≈300–650 ms)**
- Card clip expands to full screen:
  - top 45 pt → 0
  - left/right inset 6 pt → 0
  - bottom → screen bottom
- Radius 22 pt → ~50 pt (device corner) on the bottom, top corners → 0 under the status bar.
- **Bottom-edge progress** (normalised, ~16.7 ms steps from 300 ms): 0 · .19 · .26 · .26 · .50 · .57 · .68 · .72 · .78 · .82 · .88 · .94 · .98 · 1.
  - That is a smooth ease-out over **≈360 ms, with no overshoot** on the expand.
  - Curve: `cubic-bezier(.3,.7,.2,1)`.
- Only the title ("uhh") rides along inside the card. It stays pinned at the top-left of the card at constant size.
- Header buttons morph from grey blobs into the page's back chevron / "Add guest" / "…" buttons. Blur 8 → 0 over the last 40% of phase B.
- **Page content (Documents, list) fades in after the shell lands:** delay ≈ 0–30 ms, 150 ms opacity, no movement.
- The background behind stays static, dark (#131318), with no scale or dim.

### 4b. Page → card (≈650 ms, with the "jelly")

| t (ms) | What |
|---|---|
| 0–33 | **Page content vanishes first.** Everything except the title fades to 0 in ~2 frames. The bottom page toolbar dissolves and the app tab bar fades in (0–130 ms). |
| 33–230 | Plain card shell shrinks: **bottom edge rises fast** (1.0 H → 0.42 H), sides inset to 6 pt, corners → 22 pt. Top edge goes from the screen top to 45 pt. Easing ≈ `cubic-bezier(.3,0,.1,1)`. |
| 230–300 | **Undershoot:** the card height goes ≈4% *shorter* than its target. |
| 300–380 | Recovers to target height (the jelly, 1 oscillation). |
| 200–400 | Nav title "Trip Way" fades in. The Premium pill grows out of a grey blob (`blur(6px)`→0). |
| 300–650 | **Stack re-sort:** the returned card drifts **down ≈12% screen height** into the 2nd slot while the purple back card re-emerges above it. Ease-out, no bounce. |

**Compared with our current 620 ms clip-path overshoot:**
- Our total duration is right.
- What is missing:
  - (a) content fades out *before* the shell moves
  - (b) the overshoot is on **height (vertical squash)**, not uniform scale
  - (c) the post-landing stack re-sort drift
  - (d) the stack-collapse pre-phase on open
  - (e) the expand itself has **no** overshoot

```js
// expand (phase B)
page.animate([{clipPath:`inset(${t}px ${r}px ${b}px ${l}px round 22px)`},{clipPath:'inset(0 0 0 0 round 50px)'}],
  {duration:360,easing:'cubic-bezier(.3,.7,.2,1)',fill:'forwards'});
content.animate([{opacity:0},{opacity:1}],{duration:150,delay:340,fill:'backwards'});
// return: content first, then shell with height undershoot
content.animate([{opacity:1},{opacity:0}],{duration:33,fill:'forwards'});
shell.animate([
  {clipPath:'inset(0 0 0 0 round 50px)'},
  {clipPath:`inset(${T}px 6px ${B + H*0.04}px 6px round 22px)`,offset:.62},   // undershoot (4% shorter)
  {clipPath:`inset(${T}px 6px ${B}px 6px round 22px)`}
],{duration:380,delay:33,easing:'cubic-bezier(.3,0,.1,1)'});
stack.animate([{transform:'translateY(0)'},{transform:`translateY(${0.12*innerHeight}px)`}],{duration:350,delay:300,easing:'cubic-bezier(.2,.8,.2,1)'});
```

---

## 5. Sheets ★★★

### 5a. Standard large sheet (TW Create Activity)
**Source:** TW1 49.55 s. **Images:** `tw_sheet_present_49.55s_30fps.jpg`, `tw_create_activity_sheet_49.2s_8fps.jpg`, `tw_sheet_scroll_edge_band_51.0s.jpg`.

- **Rise:** 330 ms.
  - Top-edge progress at 33 ms steps: .12 .44 .63 .77 .84 .91 .95 .96 .99 → `--ease-sheet` (≈ spring response .35 s, damping 1.0; **no overshoot**).
  - Final top at **62 pt** from the screen top (status bar + 8 pt).
  - Full width, top radius **37 pt**.
- **Backdrop:** page dims to `rgba(0,0,0,.5)` on light (lavender #EBE9F5 → #6F6E76) over the same 330 ms.
  - The page behind is **not scaled** (iOS 26 large detent).
- **Header glass buttons:** X (44 pt circle) and "Create" (capsule; disabled = grey text).
  - They arrive as *flat grey* `#BDBDC2` and **materialise into white glass** ~170 ms after the sheet lands (fill → `rgba(255,255,255,.85)` + rim + shadow `0 2px 10px rgba(0,0,0,.06)`, 150 ms).
- **Large title collapse:** "Create Activity / Activity Name" scrolls up and becomes the centred nav title (17 pt) between X and Create.
- **Scroll edge (iOS 26):**
  - Content **fades into the sheet colour under the header** using a **≈60 pt soft gradient mask**: no hard frosted band and no visible edge.
  - Rows scrolling under the X/Create lose opacity from the top of the band.
  - `mask-image: linear-gradient(to bottom, transparent 0, #000 60px)` on the scroll container, top 0 = header bottom − 20 pt. Optionally add `backdrop-filter: blur(6px)` inside the top 30 pt only.
- **Dismiss:** ≈250–300 ms, `cubic-bezier(.4,0,.2,1)`; backdrop undims concurrently.

### 5b. Stacked sheets (photo picker over Create Activity)
**Source:** TW1 24.3–27 s. **Image:** `tw_photo_picker_present_dismiss_24.3s_12fps.jpg`.
- The sheet behind: **scale ≈0.92**, translateY +8 pt, dims to ≈20% black.
  - Its top corners remain 37 pt.
  - Same 330 ms curve as the new sheet.
- The new (dark) picker sheet rises from the bottom with the same `--ease-sheet`.
  - It first shows a spinner card ("Loading…") for ~1.5 s, then the content pops in (no fade).
- **Dismiss:** picker slides down 250 ms; the sheet behind scales back to 1 over the same time.
- (Matches our .95 + dim. Change the value to **.92** and add the **+8 pt drop**.)

### 5c. Floating inset sheet (Telegram premium card)
**Source:** TG 150.3 s. **Image:** `tg_premium_sheet_present_150.3s_15fps.jpg`.
- Sheet is **inset ≈6 pt from both sides and the bottom**.
  - All four corners are rounded: bottom = device corner (~50 pt), top ≈36 pt.
  - It looks like a floating card.
- Rise ≈450 ms with ≈1% overshoot (`--ease-pop` softened). Backdrop dim 40%.
- CTA button has a **shimmer sweep**: a 40° white gradient band at 25% opacity crosses left→right in 1.2 s, then a pause ≈1 s, looping.
- Header art: slow floating particles (drift 6–10 pt over 3–4 s).

### 5d. Sequenced present (TW "My travel passport")
**Source:** TW2 20.0 s. **Image:** `tw_passport_sheet_present_20.0s_30fps.jpg`.
- **The tab bar fades out first** (270 ms, opacity + slight desaturate). **Then** the sheet rises (300 ms, same curve).
- The map behind dims to ≈50%. The sheet ends ≈8 pt below the status bar.
- This "clear the stage, then present" sequencing is worth copying for any sheet opened from a tabbed root.

### 5e. Create Trip colour sheet
See §13.

---

## 6. Glass toggle (and slider thumb) ★★

**Source:** TG 67.5 s (two flips). **Image:** `tg_toggle_glass_knob_67.5s_60fps.jpg`.

- Rest geometry:
  - Track **63 × 28 pt**: off `#39393D`, on `#34C759`.
  - Knob is a **wide capsule 38 × 25 pt**, white.

| t (ms) from touch-down | |
|---|---|
| 0–17 | Knob flashes brighter with scale ≈1.05 |
| 17–100 | Knob **turns into a clear glass lens and inflates to 61 × 37 pt (1.6× w, 1.47× h)**, overflowing the track top and bottom. Fill nearly transparent, 1 px rim, inner refraction band (darker inner edge ~3 pt). |
| 100–300 | Lens slides to the other side (`--ease-glass`). Through the lens you see the track magnified. **Track colour crossfades grey→green between 100–200 ms** (under the lens first). |
| 300–400 | Lens deflates back to 38 × 25 pt and fills opaque white (opacity of the white fill 0→1 over 100 ms). |

- Total ≈400 ms.
- Holding the finger keeps the lens inflated, and dragging moves it 1:1.

```css
.knob{width:38px;height:25px;border-radius:13px;background:#fff;transition:all 300ms var(--ease-glass);}
.switch:active .knob,.switch.flip .knob{width:61px;height:37px;margin:-6px -11px;background:rgba(255,255,255,.08);
  box-shadow:var(--glass-rim-spec), inset 0 0 6px 2px rgba(0,0,0,.18);backdrop-filter:blur(.5px) saturate(1.3);}
.track{transition:background-color 100ms linear 100ms;}
```

The same lens thumb applies to sliders (Telegram power-saving slider, TG 64 s): thumb is a 38 × 24 pt white capsule that lenses on drag. The slider was not dragged in the recording, so this is inferred from the identical iOS 26 control.

---

## 7. Push / pop navigation ★★

**Source:** TG 64.0 s push, 65.2 s pop. **Images:** `tg_push_64.0s_60fps.jpg`, `tg_pop_65.2s_60fps.jpg`.

- **Row tap highlight:** row fill +8% white (`rgba(255,255,255,.08)`) for ~100 ms *before* the push starts (the highlight visibly precedes the motion).
- **Push:**
  - New page `translateX(100% → 0)`; old page `translateX(0 → −30%)` and dims to 20% black.
  - New page casts a left-edge shadow (`-8px 0 24px rgba(0,0,0,.35)`).
  - ≈340 ms total, but **90% of the travel happens in the first ~190 ms**, then a long tail → spring (response .3, damping .95) / `--ease-glass`.
- **The tab bar belongs to the root page and slides out *with* it.** It does not fade separately.
- **Pop (back button):** glass back button press-highlights for ~3 frames. Then the reverse motion, ≈300 ms, same curve. The old page comes from −30% and undims.
- Nav bar items crossfade (title slides ≈20 pt and fades). The back chevron is a 44 pt glass circle.

---

## 8. Apple Music dock minimise / expand ★★

**Source:** AM 1.62 s (minimise on scroll-down), 3.42 s (expand on scroll back to top). **Images:** `am_tabbar_minimise_on_scroll_1.62s_60fps.jpg`, `am_tabbar_expand_at_top_3.42s_60fps.jpg`.

**Trigger:** scroll direction, not position.
- Minimise fires after ≈40 pt of downward scroll.
- Expand fires on upward scroll (or on reaching the top).

**Minimise (≈180 ms main geometry, settled by 300 ms)**
1. Non-selected tab icons blur (`blur(6px)`) and fade (0–100 ms).
2. The 4-tab capsule **collapses horizontally toward the selected tab**. It becomes a **circle (≈48 pt)** holding only the selected icon (red "Library"), anchored at the left edge.
3. The mini player (row above the bar) **drops down into the bar row**. It sits between the tab circle and the search circle. Its width shrinks to fit, and its secondary control (⏭) fades out.
4. The search circle stays the same size and position.
5. Small settle: the mini player overshoots ≈2 pt vertically, then rests (`--ease-pop`).

During the morph the capsules stretch (elongated, softened outline). This is a glass *union*, not separate fades.

**Expand (≈250 ms):** the circle stretches right into the full capsule and the tab icons blur in. The mini player rises back to the row above (~1 overshoot of ≈3 pt). The ⏭ control fades in last (+80 ms).

**Delta vs ours:** collapse toward the *selected tab*, not toward the centre. The mini player must relocate *into* the bar row, between the circles.

---

## 9. Glass buttons: press, and the metaball merge ★★

**Source:** TG 25.15 s (Profile "Edit" → edit mode). **Image:** `tg_glass_button_metaball_morph_25.15s_60fps.jpg`.

- **Press:**
  - Glass capsule scales **1.12–1.15** and brightens (`#2C2C2E → #4A4A4C`) within 80 ms.
  - Release returns with `--ease-pop` (≈200 ms).
  - Labels **blur out** (`blur(6px)`, 50 ms) before the morph.
- **Merge:** the "search" circle and "Edit" capsule **flow into each other with a gooey neck** (metaball) and tint to accent blue as they merge. They resolve into one 44 pt blue circle with a ✓ (≈230 ms).
- The left grid button cross-blurs into an "×" (blur 8 px crossfade, 150 ms).
- Avatar crossfades to a camera placeholder (250 ms).

Web: wrap both buttons in a container with an SVG goo filter during the morph only.
```html
<filter id="goo"><feGaussianBlur stdDeviation="6"/><feColorMatrix values="1 0 0 0 0 0 1 0 0 0 0 0 1 0 0 0 0 0 22 -9"/><feComposite in="SourceGraphic" operator="atop"/></filter>
```
Animate the edit capsule's width → 44 px and translate the search circle into it over 230 ms with `--ease-glass`. Animate the background-color to the accent.

---

## 10. Segmented tabs ★

**Source:** TW2 23.5 s ("My travel passport" Visited/Want/Lived). **Images:** `tw_passport_segmented_switch_23.5s_60fps.jpg`, `tw_passport_empty_state_blur_swap_23.6s_60fps.jpg`.

- Trip Way uses a **crossfade, not a slide**:
  - The target label dims to 50% on press (67 ms).
  - Old pill fades out and new pill fades in over **100 ms** (overlapped).
  - Bold/white label swaps at the same time.
  - Pill `#3A3A3C` on a `#1C1C1E` track, radius full.
- **Content swap:** empty-state icon + text crossfade 100–150 ms. The new text starts 4 pt lower and rises into place.

**Recommendation for our app:** use the **§1 lens** (iOS 26 segmented controls use the same travelling lens) for 2–4 segment controls. Keep Trip Way's 4 pt-rise crossfade for the *content* underneath.

---

## 11. Alert / confirm, and the blurred progress overlay ★

**Alert** (TG 94.7 s, `tg_alert_appear_blur_94.7s_60fps.jpg`)
- **Appear:** opacity 0→1, `blur(12px)→0`, scale .96→1, **≈200 ms**.
- Position barely moves. It sits **near the triggering button** (lower half of the screen), not the screen centre.
- Background dim is only ≈15%.
- Buttons: two capsules side by side. Cancel is grey glass; destructive is filled red `#EB4D3D`.
- Dismiss: reverse, ≈150 ms.

**Progress overlay** (TG 86–89 s, `tg_source_popover_and_blur_overlay_83.5s_6fps.jpg`)
- The page behind blurs ≈30 px and dims 50% in ≤170 ms.
- A centred animated sticker + percentage + thin progress bar sit on top.
- Ends with a ✓ state.
- Good pattern for "unlocking" / long waits.

---

## 12. Edit-mode toolbar dissolve ★

**Source:** TG 18.4 s. **Image:** `tg_tabbar_to_edit_toolbar_dissolve_18.4s_60fps.jpg`.
- The tab bar **dissolves**: `blur(0→8px)` + opacity→0 in 80 ms.
- Three *separate* glass capsules (Read All / Archive / Delete) blur in at the same baseline: 100 ms, starting 30 ms after.
- Selection circles slide in from the left of each row (≈24 pt, 200 ms) and row content shifts right to make room.
- Reverse on "Done".

---

## 13. Create Trip full-colour sheet ★

**Source:** TW2 14.6–18.6 s. **Images:** `tw_create_trip_colour_sheet_overview_14.6s_8fps.jpg`, `tw_colour_tap_instant_swap_16.4s_30fps.jpg`, `tw_swatch_scroll_and_sheet_dismiss_17.2s_30fps.jpg`.

- **Present:** the "+" glass button press-brightens. The full-colour sheet rises ≈450 ms over a 40% dim and its top lands ≈12 pt below the status bar. The sheet's whole background **is** the chosen colour, as a soft vertical gradient (lighter at the bottom).
- **Colour change on tap is instant:** sheet background, selected ring and tinted text all switch in **one frame** with no tween. Text colour is the same hue at ~45% lightness.
  - *If you tween colour today, a 0 ms swap reads more "physical" here.* A 120 ms tween is an acceptable compromise.
- **Swatches:**
  - 28 pt circles in a horizontally scrolling white capsule (`rgba(255,255,255,.75)`).
  - Momentum scroll with an **edge rubber-band** (≈8 pt overshoot, ~250 ms return). Edges are clipped by the capsule.
  - Selected swatch gets a 2 pt darker ring (same hue, −35% L). Unselected swatches are flat.
- **"Colour dragging" / swatch magnification:** *not present in the recording.* The motion is the swatch strip scrolling, not a magnifier. Do not invent a dock-style magnifier based on this reference.
- **Font tabs** (Classic/Elegance/Fun/Typewriter/Squeeze): a text-chip row with a white pill behind the selected chip. Each label is rendered in its own font.
- **Dismiss:** content fades in 60 ms, then the sheet slides down ≈230 ms (`--ease-in-quick`).

---

## 14. Profile header collapse ★

**Source:** TG 0.4 s. **Image:** `tg_profile_header_collapse_0.4s_20fps.jpg`.
- On scroll, the large 80 pt avatar **shrinks (→~0.4), darkens and blurs upward into the Dynamic Island** (it "sinks" into the island).
- Name (22 pt) and phone slide up. The name becomes the 17 pt nav title, and the phone line fades.
- The motion is scroll-linked (1:1). It finishes within ≈80 pt of scroll.

```css
.avatar{animation:sink linear both;animation-timeline:scroll();animation-range:0 80px}
@keyframes sink{to{transform:translateY(-60px) scale(.4);filter:blur(6px) brightness(.4);opacity:.2}}
```

---

## 15. Low priority

- **Chat-list folder swipe** (TG 14.5 s, `tg_chatlist_folder_swipe_14.5s_30fps.jpg`): horizontal paging 1:1 with the finger. The folder-tab selection pill moves proportionally. Release snaps ≈250 ms.
- **Threads** (TH, skimmed only): feed with an inline "nudge" card, composer as a full-height sheet with keyboard, and a long-press context menu. Nothing new beyond §2/§5. No dense bursts were taken.

---

## Things we have NOT copied yet (vs. the current implementation)

The current implementation has:
- a travelling 68 px lens with a 1 px white outline
- a 620 ms clip-path card zoom with overshoot
- sheets with medium/large detents, .95 + dim stacking and a top frosted band
- island toasts
- an Apple-Music-style minimising dock

What the references do that we don't (or do differently):

1. **Lens height.** Telegram's lens does **not** grow taller than the bar (≈55 pt inside a 62 pt bar). It stretches **width** (1.33×) and the **bar scales 1.02–1.03 and lightens** instead. Our 68 px vertical growth is off-reference.
2. **Accent-tinted, magnified icons under the lens** (with an optional chromatic fringe), plus a darker *sunken* resting pill.
3. **SF-symbol bounce** on the newly selected tab icon, and a **70 ms content crossfade** timed to the lens midpoint.
4. **Button → blob → menu morph** (button collapses to a dot, then the menu grows from it while blurred). Plus **source-anchored popovers** with a blur-scale-in and a faster close. No dimming for either.
5. **Card zoom details:**
   - content fades out *first* on return
   - the overshoot is a **vertical height undershoot** (jelly), not a uniform scale
   - stack re-sort drift after landing
   - stack-collapse pre-phase before the expand
   - **no** overshoot on the expand itself
6. **Sheet header glass "materialising"** after the sheet lands, and **sequenced presentation** (fade the tab bar out, then raise the sheet).
7. **Scroll edge:** iOS 26 uses a **soft gradient fade mask (~60 pt)** under the header, not a visible frosted band.
8. **Floating inset sheet variant** (6 pt inset, all corners rounded) plus a **CTA shimmer**.
9. **Stacking values:** previous sheet **.92 scale + 8 pt drop + 20% dim** (we use .95).
10. **Glass toggle knob** that becomes an oversized clear lens (1.6 × 1.47) while moving.
11. **Push with parallax** (−30%, 20% dim) where the **tab bar travels with the root page**. Row highlight precedes the push by ~100 ms.
12. **Metaball merge** of adjacent glass nav buttons when entering a mode. **Tab bar → toolbar blur-dissolve** for edit mode.
13. **Alert blur-in near the trigger** (not centred); blurred full-page progress overlay.
14. **Dock minimise choreography:** collapse toward the **selected tab** into a circle, and the mini player **drops into the bar row**.
15. **Avatar sinks into the Dynamic Island** on profile scroll (a natural pair for our island toasts).
16. **Instant colour swap** in the theme/colour sheet. The swatch strip rubber-bands; there is no magnifier.
