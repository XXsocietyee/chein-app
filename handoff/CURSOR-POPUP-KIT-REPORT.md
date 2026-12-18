# Cursor lane: native pop-up kit (A–F) — report

**Branch:** `cursor/popup-kit` (base `1941667b6`, from `origin/swift/cheinui-only`). Every commit is pushed; nothing is merged.

**Compile:** `cheinui-compile.yml` run [50377360355](https://github.com/XXsocietyee/chein-app/actions/runs/50377360355) is **green** (`BUILD SUCCEEDED`) at `d424a3150`, which contains every code change on the branch, including the App/ second pass. Earlier green runs: [50371149678](https://github.com/XXsocietyee/chein-app/actions/runs/50371149678) at `fe921ce32` and [50333958481](https://github.com/XXsocietyee/chein-app/actions/runs/50333958481) at `27116e2f4`. Runs on this branch cancel the one before them (workflow concurrency), so the cancelled runs in between are not failures. I ran no xcodebuild and no simulator on this Mac.

**Spec used:**
- `handoff/LANE-POPUPS-TALL.md` §1–§2 on `origin/proto/popups-tall`;
- the tall-sheet tokens in that branch's `proto/proto.css` ("Pop-ups v3 — tall sheet", lines 1107–1139);
- the `.sheet` glass at line 266 of the same file (superseded on 12-18: no CSS glass values in Swift);
- the prototype's English for 保存草稿 / 继续编辑 (`proto/i18n.js`);
- the owner's review of the HTML pop-ups (`24de39fd3` on `origin/proto/popups-tall`), applied in section 1b, as revised by the owner's 12-18 update (the HTML glass is an approximation: no CSS glass values in Swift, system presentations and materials only).

**Inventory:** `handoff/POPUP-NATIVE-INVENTORY.md`.

## 1. Kit API — `CheinUI/Sources/CheinDesign/CheinPresentation.swift` (new file; no existing CheinDesign file touched)

| Kind | API | What it does |
|---|---|---|
| `CheinPresentationKind` | `.alert` A, `.actionSheet` B, `.medium` C, `.tall` D, `.cover` E | F (push) is a `NavigationStack` destination, so it has no modifier. |
| A | `.cheinAlert(_:message:isPresented:actions:cancel:showsCancel:)` with `[CheinPopupAction]` (at most 2) | The system `.alert`. iOS draws its own Liquid Glass and dims whatever is under it, including a sheet. Cancel is added last. |
| B | `.cheinActions(_:message:isPresented:actions:cancel:)` with `[CheinPopupAction]` | The system `confirmationDialog`. Destructive rows are sorted first; Cancel is added last. |
| C / D container | `.cheinPresentation(_ kind)` on sheet content | C: `[.medium, .large]`. D: `[.large]`. Both get a visible grabber and the 38 pt sheet radius (`CheinRadius.sheet`). A C sheet over a page keeps the system sheet background (Liquid Glass on iOS 26). D sheets, and any sheet opened from a sheet, are solid `#1C1C1E`. |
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
- Swipe-down and × then show the kit B card: **放弃修改** (destructive) / **保存草稿** (only when `onSaveDraft` is given) / **继续编辑** (cancel).
- `CheinTallSheet`'s × goes through the guard automatically. Custom content should call `cheinRequestDismiss` from its own ×.

**New values:** `CheinPresentationStyle` holds the owner-given fills `#2C2C2E` (round button and field card), the field focus `#3A3A3C`, the grey `#8E8E93`, and the tall-sheet geometry 36 / 60 / 34 / 20 / 10 / 22 plus the 10 pt pill gap. It holds **no glass values**. The only translucent surfaces the kit draws itself are system ones: the collapsed tall-sheet header uses the `.bar` material with a system `Divider`, and the cover × is the existing `CheinGlassClose`.

**Previews:** `#Preview("Pop-up kinds A–E")` opens a live example of each kind, including a compose sheet with the guard. Its tall sheet also opens a stacked sheet and an alert over the sheet. `#Preview("Tall sheet layout")` shows the D layout on its own.

## 1b. Owner review of the HTML pop-ups (12-18, as revised)

The first pass copied the HTML glass into custom A/B cards. The owner's follow-up says the HTML glass is only an approximation, so that pass was reverted: A and B are the system presentations again, and every CSS rgba/blur value is gone from Swift.

| # | Review point | Native |
|---|---|---|
| 1 | Alert and action sheet glass, full-width pills with a 10 pt gap | A is the system `.alert` and B the system `confirmationDialog`, so iOS draws its own Liquid Glass and its own stacked full-width buttons. **Limit:** SwiftUI has no hook for the gap between the system buttons, so 10 pt applies to the kit's own pill stacks (`CheinPresentationStyle.pillGap`, the tall-sheet dock), not to the system ones. |
| 2 | Tall sheets are solid `#1C1C1E` | D's surface is `CheinColor.surface` with no material. The collapsed inline header uses the system `.bar` material. |
| 3 | A sheet from a sheet shrinks the one behind (~0.94) and peeks above | The kit tracks `cheinSheetDepth` in the environment, and a kit sheet opened from a kit sheet is always solid, so two translucent sheets never overlap. For a large sheet, iOS itself shrinks and dims the sheet behind and lets it peek above. **Limit:** iOS does not shrink a sheet behind a *medium* sheet, so the solid surface is the only change there. |
| 4 | An alert over a sheet dims the sheet | The system alert dims everything under it, sheets included. |
| 5 | Text fields inside a sheet are `#2C2C2E` | `CheinSheetField` (the kit's sheet-aware copy of `CheinField`) and `.cheinFieldBackground(shape)` fill with `#2C2C2E` (`#3A3A3C` when focused) inside a sheet and with `CheinColor.surface` elsewhere. `CheinField` itself is frozen CheinDesign and still fills with `#1C1C1E`, which disappears on a solid sheet. Lanes should use `CheinSheetField` inside sheets. |

The field fill also changed in the sheets that draw their own fields: L02 (the industry search and the hours picker), L08 (`L08RsField`, which keeps its red error tint) and L09 (`L09DirTextArea`). L17's template menu and delete confirm now go through `cheinActions` / `cheinAlert`, which are the system dialogs.

## 2. Counts before / after

**CheinUI/Sources: 69 native sites.** 25 were migrated, 34 were already correct, and 10 are left for the owner (section 4). The L12 gift menu moved to B in the App pass.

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

**App/: 427 listed sites, migrated in the second pass (section 2b).** Of the 141 mismatches:
- 132 were migrated.
- 6 are kept for the owner.
- 1 was already correct (an inventory error).
- 2 are unused components.

The other 286 were already correct. The target counts by type are now what ships, apart from the kept rows: A 25, B 31, C 92, D 231, E 19, toast 2.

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

Lane helpers that now delegate to the kit also take its surface. Most previously used `CheinColor.ground` (`#0A0A0B`) or `.ultraThinMaterial`; they now use the system sheet background (C over a page) or `#1C1C1E` (D and stacked sheets). Content that paints its own ground is unchanged.

L04, L05, L10, L11, L12, L13, L14, L15, L16, L19 and L20 have no native mismatch that can be fixed by swapping the container. Section 4 lists what is left there.

## 2b. App/ migration (second pass, owner brief 12-18)

Rule applied: content-heavy → D (large), info-only alerts → toast, destructive / decision confirms → system `.alert`, choice lists → system `.confirmationDialog`, camera / scan / viewers / immersive → E. Only the container changed; copy, actions and identifiers are kept. One commit per feature (file prefix or subfolder), each pushed.

| Change | Sites | How |
|---|---|---|
| C → D | ~90 | `.presentationDetents([.large])`, including the shared play-tools, clue-drawer, AI-guide and city-mono search sheets. The template node binding went from a dialog to a D list. |
| D → C | 7 | `[.medium, .large]`: short confirms, the reward hint, the audio preview, the check-in stamps, and the template success panels. |
| D / C → E | 15 + 7 scanners | `cyFullScreenCover`. Photo and video viewers, the game runner, the camera, the spatial reveal, the cover crop, the location primer, flashlight recovery, and every QR scanner. Two had no close control, so I added one (the attachment preview's toolbar Close and flashlight recovery's round ×). |
| B → A | 10 | `.confirmationDialog` → `.alert`, with an explicit Cancel added where the dialog relied on the system one. |
| C → A (shared confirm sheets) | 1 + 9 / 1 + 6 / 2 | New `cyConfirmAlert` (`CYConfirmSheet`), `memberConfirmAlert` (`MemberConfirmSheet`, hosted in the hierarchy so it keeps the locale) and `clubConsequenceAlert`. They present the same values as system alerts. The external-game age gate is now an alert. |
| `cyDialogSheet` (79 uses) | 79 | It drew alerts and dialogs as bottom sheets. It now presents the system `.alert`. The 12 uses that offer 2+ choices call `.confirmationDialog` directly, and the 5 info-only uses are `cyToast`. |
| C → B (option lists) | 4 | New `cyOptionSheetDialog` draws `CYOptionSheet` / `MemberOptionSheet` as `confirmationDialog`. The square post actions are a `confirmationDialog`. |
| fake card sheet → C | 6 callers | `cyCardSheet` was a transparent full-screen cover. It is now a native medium sheet (`expandable` → `[.medium, .large]`). |

**Kept for the owner** (KEPT rows in the inventory):
- **Roam live session sheet:** a map companion whose detent the code drives.
- **Three stateful confirm forms:** pending-node removal (stale check and node list), post/comment delete (busy progress) and the template shelf review (async, DEBUG fixture button).
- **The `MessagingHistoryView` safety form.**
- **A DEBUG fixture alert.**

**Not changed:** `CYRevolutInfoSheet` and `CYRevolutFullScreenPrompt` have no callers. The design fixtures still render the old sheet layouts. `CYCardSheetHost` and `L12MenuLayer` are now dead code and can be deleted.

**Contract checks** (`python3 -m unittest discover -s Tests/ContractChecks`; the base `1941667b6` already has 313 failing or erroring checks): after this pass no check fails that passes on the base. Four checks pinned the old presentation as source text (the review photo gallery sheet, the walking steps detents, the club quit-hint alert, and the NPC abandon sheet). I updated them to the new code in the same pass. Note: the macOS CI job compiles but does not run these checks.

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
4. **L12 gift menu:** resolved in the App pass. It is now `cheinActions` (system `confirmationDialog`).
5. **`CheinComponents.swift:410`, the support WeChat ID alert** (返回 / 复制). It mostly informs, which would make it a C card. CheinDesign is frozen, so I left it unchanged.
6. **Unsaved-input guard wiring:** the kit provides the guard, but the existing compose sheets (L08 create badge, L09 director forms, L11 review) don't use it yet.
   - L11's review form is inside its custom stage, where the guard cannot work.
   - The L08 and L09 forms close through their own × buttons. Adopting the guard means binding `isDirty` and pointing those × buttons at `cheinRequestDismiss`.
   - I left these as follow-ups so the content stays untouched.
7. **L06 invite card** shows 接受 / 拒绝 / 关闭. The 关闭 button duplicates swipe and ×, but the content was left as is.
8. **English for 放弃修改:** the prototype has no translation, so I used "Discard changes". 保存草稿 = "Save draft" and 继续编辑 = "Continue editing" come from `proto/i18n.js`.
9. **The D look is built from the CSS and the written §2 only.** The Revolut reference shots were not checked, and neither was the iOS card-stack scale of the page behind (SwiftUI does that for a large sheet on its own).
10. **Not seen on a device.** CI only compiles. Please check the medium sheet's system glass, the solid stacked sheets and the stacked-sheet peek in the preview or on a simulator.
11. **App/ KEPT rows:** see section 2b. They need an owner call before they become alerts or tall sheets.
