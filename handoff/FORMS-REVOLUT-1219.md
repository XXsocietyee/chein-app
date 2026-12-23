# Forms, palette and symmetry (owner 12-19, binding for app + prototype)

Owner: "The Club section uses a dark shade that differs from our app's colours. For forms, refer to Revolut, but do not
alter the design or style of our existing forms. Page structure must be symmetrical and visually consistent. Put it
directly into the code, keeping my design requirements and standards in mind."

Interpretation: keep OUR look (tokens, direction A 朱印, player dark / merchant light, white primary button); take
Revolut's form BEHAVIOUR and layout patterns. Native components per NATIVE-RULES; this adds an additive CheinDesign
form kit (CheinDesign is frozen except additive kits).

## 1. One palette everywhere
- Every surface uses the app tokens only (CheinDesign tokens: background, surface, raised surface, separator, label
  levels). Remove section-specific dark shades — the 俱乐部 (L08 / L09 / clubs-a / clubs-b / club-director) pages
  currently use a different dark; switch them to the same tokens as 首页 / 设置.
- Merchant side stays light with the same token roles (light set).

## 2. Symmetry and consistency
- One side margin on every page (16 pt), every field / card / button full width between the margins, same corner
  radius per element type everywhere, same vertical rhythm (title → subtitle 8 pt → first field 24 pt → fields 12 pt
  apart → helper 6 pt below its field).
- Grids: equal column widths (split fields like 月 / 日 / 年 are three equal columns). Icon grids centred.
- One primary action per screen, bottom-docked full-width; secondary below it with the same width.

## 3. Form patterns (from the CURRENT Revolut app — owner's own screenshots 12-19; Mobbin's Revolut is the old version, do not use it), applied in our style
| Pattern | Spec | SwiftUI |
|---|---|---|
| Screen header | Large left title (one line or two), optional one-line grey subtitle; title collapses to inline nav title on scroll | `.navigationTitle` large + subtitle Text(.subheadline, .secondary) |
| Text field | Full-width filled rounded field (our surface token, our radius). Empty: placeholder as the label at body size. Filled/focused: small floating label on top, value below. Focused: slightly lighter fill. Trailing clear ⓧ while editing | `TextField` in a `CYFormField` container; `@FocusState`; label animates with the system spring |
| Helper / counter | Below the field: left = helper ("选填", hint), right = counter "11/50" | caption, secondary |
| Validation | Inline, as you type after first blur: field fill tinted with the destructive token, ⓘ icon + message below ("至少 3 个字符"); Continue disabled until valid | `.onChange` validation; no alerts for field errors |
| Picker field | Same field shape with trailing chevron; opens a large sheet with a search field and Close, list rows with trailing secondary code; selected row shown in the field | `.sheet` + `.searchable` + `List` |
| Split field | Equal-width fields side by side (月/日/年), auto-advance focus | HStack of CYFormField, `@FocusState` |
| One-time code | 6 boxes in 3-3 groups with a dash, auto-advance, paste support, resend countdown "重新发送 00:57" | `.textContentType(.oneTimeCode)` + boxes |
| Segmented choice | Full-width segmented control (个人 / 单位) | `Picker(.segmented)` |
| Amount | Currency label leading, amount trailing, system decimal pad | `.keyboardType(.decimalPad)` |
| Primary button | Full-width white pill, bottom-docked; follows the keyboard (sits above it); disabled = muted; loading = spinner inside, label hidden; never a second tap while loading | `safeAreaInset(edge: .bottom)` |
| Secondary button | Same size, dark outlined/filled muted pill under primary | |
| Confirm before send | Centred glass card (named exception, owner-approved pattern): key value large (e.g. phone number), one line of legal text, primary 确认 + secondary 返回 | system alert when content is short; card only where it shows the value being confirmed |
| Info sheet | Small bottom sheet: title, 1–2 lines, one 知道了 button | `.sheet` with `.presentationDetents([.height])` |
| Permission priming | Full screen: illustration, title, one line, 开启通知 / 暂不 — then the system prompt | before `requestAuthorization` |
| Consent page | Grouped card: icon + title + short body per item; then a grouped list of document rows with chevrons; one legal line above the bottom primary 同意并继续 | `List(.insetGrouped)` + `safeAreaInset` |
| Search field | Pill search with leading magnifier, trailing Close circle in sheets; empty state row "输入后显示结果" | `.searchable` / custom pill in sheet header |

Apply to every form in the app: login (phone → code), age gate / birth date, guardian, participant info, address edit,
invoice 抬头, appeal reason, team / club create and edit, publish post, topic / template editor fields, game import,
AR import, merchant invite, settings edit pages.

## 4. Checks
- Screenshots per form: empty, focused, filled, error, loading button, keyboard up — player dark (and merchant light
  where relevant), zh + en, AX5.
- check_native_rules: no increase; no hand-drawn close/back.

## 5. Current-Revolut details to match (owner screenshots, 12-19)
- Fields are fully rounded pills (capsule ends), filled surface, no borders; ~58 pt tall; label 13 pt secondary on top
  when filled, value 17 pt.
- Focus = fill one step lighter; error = deep red-tinted fill + red ⓘ + red message under the field.
- Back = round glass circle top-left; Help = round glass circle top-right; sheets have a round Close circle top-left
  (search sheets: search pill + Close circle on the same row).
- Primary = white capsule full width; secondary = dark muted capsule; disabled = grey capsule with dim label;
  loading = spinner replaces the label. Bottom buttons sit above the keyboard.
- Confirm card = centred glass card floating over the dimmed page, rounded ~40 pt, value line with flag/icon, legal
  text, white Confirm, grey Go back.
- Background: near-black with a soft radial warm glow near the bottom (ours: use our token background + the same
  subtle glow only on full-screen flows such as login and onboarding).
