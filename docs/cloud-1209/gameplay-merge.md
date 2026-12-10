# Lane gameplay-merge (cloud-1209, wave 2)
Two open PRs overlap on the gameplay look system:
- #151 `xfer/app` (12-07 prototype→product transfer, app lane): prototype palettes wired into CYThemeLook, 圣诞 look (XMAS, STARDUST only, CYKnitTexture, snow, knitted CYChapterGate), outline-free pop-ups per look, kit interaction fixes (sort ↑↓ buttons, tap-to-flip deck, photo-check bottom bar), 圣诞寻树 client (App/MPGap/XmasHunt). It conflicts with the base only in `Resources/Localizable.xcstrings` and adds +29 hard-coded Chinese literals.
- #235 `cloud/1209-gameplay-pieces`: duplicate palettes/xmas (CYThemeLookPrototype.swift, CYGameplayXmas.swift) PLUS pieces #151 lacks: CYGameplayOpening.swift (boot line, cloud descent, chapter cube), CYGameplayReading.swift (per-look line entrance, hero blend), all behind NativeR2Flags.gameplayPieces.

Decision by the lead: #151 is the base for palettes, 圣诞 look, pop-ups and kits (it is wired into live screens). From #235 keep ONLY the opening sequence, reading entrances and hero blend, re-pointed at #151's CYThemeLook (no second palette table, no second xmas implementation).

Do:
1. Branch `cloud/1209-gameplay` from current `origin/parity/g11-integrated`. Bring #151 over (merge its head; resolve the catalog conflict by re-running #151's localization script(s) on the new base). Replace #151's 29 hard-coded Chinese literals with catalog keys (zh-Hans + en, TRANSLATION.md glossary). 圣诞 must stay limited to 圣诞寻树 topics (server look value), never a creator option, never leaking onto other topics (owner saw the knit background on 一猫三主 once — make sure the look resolver cannot fall back to XMAS).
2. Bring over from #235 only: CYGameplayOpening.swift, CYGameplayReading.swift (+ their fixtures/strings), adapted to #151's CYThemeLook API. Drop CYThemeLookPrototype.swift and CYGameplayXmas.swift. Wire the opening into the play entry and the line entrance into the chapter reading view behind the existing flag, and add design fixtures for each state.
3. Gates: design lint, scaffold, design consistency pass; l10n and locale-format counts ≤ base. pbxproj entries for every new file.
4. Draft PR `[cloud-1209-gameplay] Prototype looks + 圣诞 (#151) with opening and reading entrances (#235)` into parity/g11-integrated; comment on #151 and #235 linking it.
