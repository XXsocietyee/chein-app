# UI standard v2 (12-20) — designed skin, native body

Supersedes the conflicting parts of NATIVE-RULES.md, NATIVE-HTML-PARITY-1220.md, DESIGN-STANDARD-1219.md,
NATIVE-STANDARD-1219.md and FORMS-REVOLUT-1219.md. Where they disagree, this file wins. Lessons: UI-RETRO-1220.md.

The goal has two failure modes, and the standard must block both:
- **A. Looks wrong:** the native screen doesn't match the approved HTML (plain iOS lists, missing cards, wrong spacing).
- **B. Feels wrong:** the screen matches the HTML pixel for pixel but behaves like a web page (hand-drawn sheets,
  fake back buttons, scripted transitions, no swipe-back, no rubber-banding, fixed text size).

## 1. What the reference apps teach

| App | How it is built | What we take |
|---|---|---|
| **Telegram** | Almost everything is custom-drawn (own rendering layer), yet every behaviour equals the system's: interactive swipe-back from anywhere, sheets that drag down from any point, long-press previews with menus, interruptible springs, 120 Hz scrolling. | Custom look is fine **only if** the behaviour is indistinguishable from the system. When we cannot match a system behaviour exactly, we use the system component and skin it. |
| **Revolut** | One strict design system (own type, cards, colours), on native navigation: large titles that collapse, sheets with detents, keyboard-docked primary button, inline validation, haptic on confirm. | Brand lives in tokens and components; navigation, sheets, keyboard and haptics are system. Forms per FORMS-REVOLUT (capsule fields, floating label). |
| **Muse** (canvas app) | Direct manipulation: content moves with the finger 1:1, zoom and pan are continuous and interruptible, almost no chrome. | Game, map and roam surfaces follow the finger, never animate on a timer, and can be grabbed mid-motion. |
| **Apple Design Award winners** (Flighty, Crouton, Gentler Streak, Things, Bear) | System structure + one signature moment per surface; Live Activities and widgets; restrained chrome; every state designed (empty, loading, error). | One signature element per screen (stamp, seal, map), everything around it quiet; design all states, not just "normal". |

## 2. The two-layer contract

| Layer | Owner | Rule |
|---|---|---|
| **Look** (inside the page): cards, covers, stamps/seals, stat rows, chips, type sizes, colours, spacing, images, copy | The approved HTML | Match it: present / order / size ±4 pt / colour token / image. |
| **Behaviour**: navigation, back, sheets, menus, scrolling, keyboard, text input, selection, gestures, transitions, haptics, accessibility | iOS | Use the system mechanism. Never re-create one with drawing or scripted animation. |

**The seam rule** (decides every conflict):
1. If a system component can be **skinned** to the HTML look while keeping its behaviour, skin it. Examples:
   `List` with `.listStyle(.plain)`, `.scrollContentBackground(.hidden)`, `.listRowBackground(card)`,
   `.listRowInsets`, `.listRowSeparator(.hidden)` gives our cards **and** swipe actions, selection, VoiceOver;
   `TabView` with our icons; `.sheet` with our background and detents; `Form` sections restyled to capsule fields.
2. If skinning cannot reach the HTML look, keep the **system behaviour** and change the **HTML** (the prototype lane
   updates the page; the owner approves the change). Example: an HTML custom underline tab strip that switches content
   becomes a segmented control or a scrolling chip row with the same colours.
3. Custom drawing is allowed only for content and signature moments (map art, stamps, seals, hero backgrounds, game
   visuals), never for a control the system provides.
4. "ScrollView + our cards" is correct for feeds and detail pages; a `List` skinned as cards is correct where rows need
   swipe actions, selection, edit mode or reordering. Never a default-styled `List`/`Form` unless the HTML shows a grouped
   settings list.

### 2.1 Native is not default — a screen fails if any of these show

- System blue anywhere: links, buttons, toolbar items, toggles, selection. The app-wide `.tint` is our accent token;
  plain text actions use our ink/accent colours from the HTML.
- Default grouped grey `List`/`Form` backgrounds, default row separators, default section headers in small caps grey.
- Default text fields (thin rounded rect, grey placeholder): fields are our capsule fields with floating labels
  (FORMS-REVOLUT), built on `TextField` so focus, keyboard and autofill stay native.
- Default `Toggle`/`Picker`/`Stepper` colours: tinted with our tokens; segmented controls skinned to the HTML or
  replaced per the seam rule.
- Default button styles (blue text, grey bordered): our white primary button, our secondary styles — built as
  `ButtonStyle`s so press states, hit targets and accessibility stay native.
- System font at default weights where the HTML shows our type scale: our type tokens mapped to text styles so they scale.
- Plain SF Symbols where the HTML shows our icons, seals or stamps.
The test is simple: put the screen next to the HTML; if a stranger would say "this is a settings screen from a
template", it fails, even when every behaviour is right.

## 3. The prototype must be buildable natively

The HTML is the spec only for things iOS can do. Every interactive component in the prototype carries the native
primitive it maps to, and the prototype lane removes patterns that have no native equivalent:
- Each component gets a `data-native` note (e.g. `sheet.medium`, `push.zoom`, `menu.context`, `tab.system`,
  `list.swipe`, `cover.full`, `alert`, `confirm`). A component with no mapping is flagged and redesigned in HTML first.
- Sheets in HTML use system sizes (medium, large, measured height), drag indicator when resizable, Close leading.
- Transitions in HTML are named after the native one (push, zoom from card, sheet, cover, fade). No custom page
  transitions, no timed carousels the user can't grab.
- Every page shows its states (normal, loading skeleton, empty, error, signed-out, no-permission) — 2,178 states across
  246 pages already exist; native must cover the same set.

## 4. Behaviour checklist (every screen)

1. Back is the system back, top-leading, with edge swipe working mid-scroll; no bottom back; no custom chevron.
2. Sheets are system sheets: one at a time, drag to dismiss, Close/Cancel in `.cancellationAction` (leading), Done trailing.
3. Scrolling is system: rubber-band, scroll-edge effect under bars, large title collapses where the HTML shows a large title.
4. Taps give immediate feedback (pressed state); primary confirm has a haptic; no UI sounds.
5. Long-press on any entity card/row opens a context menu with preview where the mini-program has a menu or action.
6. Keyboard: fields focus in order, Return advances, the primary button docks above the keyboard, content never hidden.
7. Text: system text styles scaled from our tokens; at accessibility sizes the layout reflows (stacked, no clipping)
   — pixel match is judged at the default size, reflow at AX3.
8. VoiceOver: every control labelled in Chinese and English; cards are one element with a sensible label.
9. Reduce Motion / Reduce Transparency / Increase Contrast each have a defined fallback.
10. Appearance by role: player side always dark, merchant side always light, never the system setting.
11. Motion: springs, interruptible, ≤ 0.4 s for UI; game/map surfaces follow the finger.
12. Performance: scrolling and transitions without hitches > 50 ms (Instruments on the review build).

## 5. Look checklist (every screen)

One palette app-wide (U10 tokens only); 16 pt side margins; equal columns; consistent radii; labels, not explanatory
sentences; no sample data or "—" placeholders in live screens; one signature element per screen; all prototype states
present.

## 6. The gate (nothing is "done" without all three)

| Check | Evidence | Who |
|---|---|---|
| **Still** | Reference PNG and native screenshot side by side, same state, settled, default text size; element checklist | Coordinator (Claude) |
| **Motion** | 10–20 s simulator recording: open → scroll → back-swipe → open sheet → drag-dismiss → long-press → keyboard (where present) | Coordinator; Grok testers when back |
| **Access** | One screenshot at AX3 text size, VoiceOver labels spot-check, Reduce Motion on | Coordinator; Grok testers |

Compile green and the native-rules checker (no increase) are prerequisites, not the gate.

## 7. Contradictions resolved

| Topic | Older docs said | Now |
|---|---|---|
| Sheet close | DESIGN-STANDARD: ✕ top-right | Close/Cancel leading (`.cancellationAction`), owner 12-19 |
| Side margins | DESIGN-STANDARD: 20 pt lists | 16 pt everywhere (owner 12-20 symmetry rule) |
| Lists / forms | NATIVE-RULES: `List`, `Form`, `.background.secondary` cards | Seam rule §2: skinned `List`/`Form` or ScrollView cards to the HTML; never default styling |
| Segmented tabs | NATIVE-RULES: `Picker(.segmented)` | Seam rule: system control skinned; if the HTML look can't be reached, the HTML changes |
| Visual source | NATIVE-STANDARD: "HTML = flow only, design natively" | HTML is the only visual spec; native = behaviour |

## 8. Design process — first time right

| Step | Output | Gate |
|---|---|---|
| 1. Intake | Page brief: the owner's words verbatim, the standing rules that apply (§4–§5, OWNER-DECISIONS), the mini-program behaviour, open questions asked once | Owner answers questions before design starts |
| 2. References | 2–3 references per page: Mobbin flow (current app versions), one owner component site, Apple iOS 27 UI Kit anatomy for each native control used | Brief lists them; no reference, no design |
| 3. HTML design | Prototype page with every state and a `data-native` primitive on every component (§3) | Self-review: §4/§5 checklists + ADA criteria (interaction, visuals, inclusivity, delight); then ONE owner review |
| 4. Freeze | Approved page rendered into handoff/parity-ref-1220/all (tools/parity) | Frozen; changes only by the owner |
| 5. Native build | Screens from the kit only; tokens from one token file shared by CSS and Swift | Compile, native-rules and default-styling ratchets |
| 6. Automated visual check | Snapshot images from every #Preview, compared with the approved native baseline | No unreviewed snapshot change merges |
| 7. Human gate | Still / motion / access evidence (§6) checked by the coordinator | Pass before the owner sees it |
| 8. Owner view | One gallery of reference-vs-native pairs with the checklist result per page | Owner signs off per group |

Adopted references and tools: Apple iOS & iPadOS 27 UI Kit (Figma/Sketch) for native control anatomy; GOV.UK Design
System contribution criteria (useful, unique, usable, consistent, versatile) as the template for adding any new
component to CheinDesign; Design Tokens Format Module 2025.10 (DTCG JSON) for the one token file; SnapshotPreviews
(MIT) or swift-snapshot-testing (MIT) for snapshot tests from #Preview; Telegram-iOS source (GPL) for study only.

## 9. Build hygiene for routines without a simulator (learned 12-20)

- CheinUI targets iOS 17: wrap iOS 18+ APIs (`Group(subviews:)`, `Color.mix`, new modifiers) in `if #available` with a fallback.
- Before deleting or renaming any type or member, `git grep` every use across CheinUI and App and update them all.
- A PR is not done until its own CI run is green; "CI pending" is not a finish. If CI is queued, wait for it.
- Keep lane boundaries: never move a shared symbol between files owned by different lanes.
- See your own pages: every push to ui/pg-*, ui/new-*, ui/u10* or ui/preview-* runs `.github/workflows/host-parity-shots.yml`
  (CheinHost on a macOS runner; shoots the lanes your branch changed; artifact `parity-pairs` = reference | native).
  Cloud sessions cannot download artifacts (storage host blocked): fetch the pairs from git instead —
  `git fetch origin parity-pairs/<your-branch> && mkdir pairs && git --work-tree=pairs checkout FETCH_HEAD -- .`
  (the run pushes them there when it finishes). Read the images, fix, push, repeat until they match.
  Branches cut before 12-20 18:00 UTC must merge origin/ui/preview-1220 first to get the workflow.
