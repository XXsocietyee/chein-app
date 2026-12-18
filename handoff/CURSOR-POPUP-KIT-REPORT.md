# Cursor lane: native pop-up kit (A–F) — report

**Branch:** `cursor/popup-kit` (base `1941667b6`, from `origin/swift/cheinui-only`). Every commit is pushed; nothing is merged.

**Compile:** `cheinui-compile.yml` run [50307394336](https://github.com/XXsocietyee/chein-app/actions/runs/50307394336) is **green** (`BUILD SUCCEEDED`) at `e35e75545`. That commit contains every code change on the branch; the commits after it change only docs. I ran no xcodebuild and no simulator on this Mac.

**Spec used:**
- `handoff/LANE-POPUPS-TALL.md` §1–§2 on `origin/proto/popups-tall`;
- the tall-sheet tokens in that branch's `proto/proto.css` ("Pop-ups v3 — tall sheet", lines 1107–1139);
- the `.sheet` glass at line 266 of the same file;
- the prototype's English for 保存草稿 / 继续编辑 (`proto/i18n.js`).

**Inventory:** `handoff/POPUP-NATIVE-INVENTORY.md`.

## 1. Kit API — `CheinUI/Sources/CheinDesign/CheinPresentation.swift` (new file; no existing CheinDesign file touched)

| Kind | API | What it does |
|---|---|---|
| `CheinPresentationKind` | `.alert` A, `.actionSheet` B, `.medium` C, `.tall` D, `.cover` E | F (push) is a `NavigationStack` destination, so it has no modifier. |
| A | `.cheinAlert(_:isPresented:actions:message:)` (message optional) | The system `.alert`. On iOS 26 the system alert already renders as Liquid Glass, and SwiftUI has no styling hook, so it is used as is. |
| B | `.cheinActions(_:isPresented:showsTitle:actions:message:)` (message optional) | `confirmationDialog`. List the destructive row first; the system adds Cancel. |
| C / D container | `.cheinPresentation(_ kind)` on sheet content | C: `[.medium, .large]`. D: `[.large]`. Both get a visible grabber and the 38 pt sheet radius (`CheinRadius.sheet`). C's surface is the HTML `.sheet` glass, `rgba(30,30,34,.66)` over blur. D's is `#1C1C1E` at .94 over blur. Under Reduce Transparency both are solid `#1C1C1E`. |
| C / D sheet | `.cheinSheet(isPresented: / item:, kind: = .medium, isDirty:, onSaveDraft:, onDismiss:, content:)` | `.sheet` plus the container plus the unsaved-input guard. |
| D look | `.cheinTallSheet(isPresented:title:subtitle:legal:isDirty:onSaveDraft:onDismiss:content:dock:)` and the public view `CheinTallSheet(title:subtitle:legal:lead:content:dock:)` | Large detent only. See the details below. |
| E | `.cheinCover(isPresented: / item:, showsClose: = true, onDismiss:, content:)` | `fullScreenCover`, no swipe dismiss, glass × (`CheinGlassClose`) top-left. Pass `showsClose: false` when the content has its own ×. macOS falls back to `.sheet`. |
| Guard | `.cheinDirtyGuard(_ isDirty: Binding<Bool>, onSaveDraft:)` and `@Environment(\.cheinRequestDismiss)` | See the details below. |

**Tall sheet (D) layout:**
- **Header:** a 60 pt header holding a round 36 pt × (`#2C2C2E`, 44 pt hit area) at the top right and an optional `lead` button at the top left.
- **Title:** a large left title (28 pt bold, 20 pt side inset) with an optional grey subtitle (`#8E8E93`). Once the body scrolls 34 pt, the title collapses into a centred 17 pt semibold inline title on a glass header with a hairline.
- **Body:** scrolls.
- **Dock:** pinned to the bottom with safe-area padding, a 22 pt fade above it, the grey `legal` text first and then the `dock` (put the white `CheinButton` there).
- **Reduce Motion:** the title collapses without the slide.

**Unsaved-input guard:**
- While `isDirty` is true, swipe-down is blocked. The blocked swipe is caught through `presentationControllerDidAttemptToDismiss`; a small relay forwards every other delegate call to SwiftUI's own delegate.
- Swipe-down and × then show the B action sheet: **放弃修改** (destructive) / **保存草稿** (only when `onSaveDraft` is given) / **继续编辑** (cancel).
- `CheinTallSheet`'s × goes through the guard automatically. Custom content should call `cheinRequestDismiss` from its own ×.

**New values:** only those the HTML defines, gathered in `CheinPresentationStyle`:
- colours `#2C2C2E`, `#8E8E93`, the glass `rgba(30,30,34)` and the opacities .66 / .94 / .9;
- the geometry 36 / 60 / 34 / 20 / 10 / 22.

**Previews:** `#Preview("Pop-up kinds A–E")` opens a live example of each kind, including a compose sheet with the guard. `#Preview("Tall sheet layout")` shows the D layout on its own.

## 2. Counts before / after

**CheinUI/Sources: 69 native sites.** 22 were migrated, 36 were already correct, and 11 are left for the owner (section 4).

| Type | Before | After |
|---|---|---|
| A alert | 3 | 2 |
| B action sheet | 1 | 1 |
| C medium | 32 | 26 |
| D tall | 8 | 15 |
| D (system default large `.sheet`) | 12 | 10 |
| E cover | 8 | 9 |
| toast (not a pop-up) | 0 | 1 |
| macOS fallback branch | 5 | 5 |

Helper sites that switch on `full` are counted under C.

**App/: 427 sites, inventory only.** 141 are mismatches and 286 are correct. By type: A 7 now → 25 correct, B 39 → 31, C 182 → 92, D 161 → 231, E 5 → 19, toast 0 → 2.

The `App/` rows were classified file by file by four read-only subagents, and I spot-checked them. Treat them as a to-do list; each row still needs a look before it is changed.

### What changed, by folder (one commit each)

| Folder | Change |
|---|---|
| L01 | The photo viewer's "识别图中二维码" result was an info-only alert (知道了). It is now a `CheinToastStack` toast inside the viewer, because the root toast host sits behind the cover. |
| L02 | `l02miSheetChrome` → kit. The industry multi-pick (18 chips) C → D. The live QR scanner `.sheet` → `cheinCover(showsClose: false)`, keeping its own Cancel. The scanned-code landing → `cheinSheet(item:, kind: .tall)`. The host-console privacy card is medium-only → kit C. |
| L03 | The nearby-places list (open-ended) C → D. |
| L06 | The collaboration invite card is medium-only with no grabber → kit C. |
| L07 | `discordSheetDetents` → kit. |
| L08 | The create-badge form C → D. The roster search (search + list) C → D. The existing `interactiveDismissDisabled` while a request runs is kept. |
| L09 | The share sheet (system share + 5 targets) D → C. `officeFullSheet` → kit D. |
| L17 | `L17Detent` → kit. |
| L18 | The game-import fitted-height pickers now show the grabber, which every C sheet has. |

Lane helpers that now delegate to the kit also take its surface. Most previously used `CheinColor.ground` (`#0A0A0B`) or `.ultraThinMaterial`; they now use the HTML glass (C) or `#1C1C1E` (D). Content that paints its own ground is unchanged.

L04, L05, L10, L11, L12, L13, L14, L15, L16, L19 and L20 have no native mismatch that can be fixed by swapping the container. Section 4 lists what is left there.

## 3. How to check (owner)

- Open `CheinPresentation.swift` in Xcode and run the "Pop-up kinds A–E" preview. Each button opens one kind. Type into the 申诉 sheet, then swipe it down or tap × to see 放弃修改 / 保存草稿 / 继续编辑. Toggle Reduce Transparency in the simulator's accessibility settings to see the solid `#1C1C1E`.
- Each migrated screen is listed with file:line in the inventory, with status **MIGRATED**.

## 4. Ambiguous — owner decision needed

1. **Most CheinUI "sheets" are not native presentations.** L05 `L05SheetHost`, L08 `L08DragSheet`, L11 `L11SheetStage`, L12 `L12MenuLayer` / `L12DragSheet`, L13 `L13SheetStack`, L16 `L16SheetHost`, L18 `l18Stage`, the L20 drag sheet, L07 `DiscordFingerSheet` and L15 `LaneCard` copy the HTML sheet as their own overlays. Any `presentationDetents` inside them does nothing.
   - The kit cannot reach these without replacing each overlay with `.cheinSheet` / `.cheinTallSheet`. That is a behaviour change (a native drag replacing the HTML drag), not just a container swap, so I did not do it.
   - Should the next lane move them onto the kit?
2. **Routed pages shown as covers** (L11 `Catalog.swift:157`, L12 `Catalog.swift:41`, L13 `Screen.swift:29`, L15 `DeregisterScreen.swift:112`). Each presents another lane's whole page, with its own `NavigationStack`, as a full-screen cover. By the rule these are F (push), but pushing them would nest stacks.
   - The options are to keep E, or to change the routed page so it can be pushed.
3. **L07 invite / setup:** a system `.sheet` hosts Discord's own drag sheet, so it shows two containers. One of the two should go.
4. **L12 gift menu** (重新发送 / 撤回 in red / 取消) is really B. It is a custom menu layer that copies the HTML, so I kept it.
5. **`CheinComponents.swift:410`, the support WeChat ID alert** (返回 / 复制). It mostly informs, which would make it a C card. CheinDesign is frozen, so I left it unchanged.
6. **Unsaved-input guard wiring:** the kit provides the guard, but the existing compose sheets (L08 create badge, L09 director forms, L11 review) don't use it yet.
   - L11's review form is inside its custom stage, where the guard cannot work.
   - The L08 and L09 forms close through their own × buttons. Adopting the guard means binding `isDirty` and pointing those × buttons at `cheinRequestDismiss`.
   - I left these as follow-ups so the content stays untouched.
7. **L06 invite card** shows 接受 / 拒绝 / 关闭. The 关闭 button duplicates swipe and ×, but the content was left as is.
8. **English for 放弃修改:** the prototype has no translation, so I used "Discard changes". 保存草稿 = "Save draft" and 继续编辑 = "Continue editing" come from `proto/i18n.js`.
9. **The D look is built from the CSS and the written §2 only.** The Revolut reference shots were not checked, and neither was the iOS card-stack scale of the page behind (SwiftUI does that for a large sheet on its own).
