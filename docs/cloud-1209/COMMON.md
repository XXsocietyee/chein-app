# Cloud lanes 2026-12-09 — common brief (read fully)

You are one of 8 cloud agents finishing the Chein (城瘾) player iOS app in parallel. The lead is a local session ("chein-de"), which builds, tests and merges your work. The owner wants maximum speed and award-level quality.

## Repo and base
- Repo XXsocietyee/chein-app. Base branch `parity/g11-integrated` (tip e38d2a6a7 or later). Create your work branch `cloud/1209-<lane>` from `origin/parity/g11-integrated`.
- Open a DRAFT PR into `parity/g11-integrated`, title prefixed `[cloud-1209-<lane>]`. Never merge. Never push to `parity/g11-integrated`, `main`, or any branch but your own.
- Read first: `docs/design/chengyin-master-design-system-v3.md` (all of it, incl. section 10), `App/DesignSystem/`, `App/Theme/`, `Core/LocaleDisplay.swift`, `Resources/Localizable.xcstrings` (how keys look), `tools/check_l10n.py`, `tools/check_locale_format.py`, and `TRANSLATION.md` rules below.

## You cannot compile Swift here
- There is no Xcode in the cloud. Write code that compiles by construction: copy existing patterns from the repo, check every API you call exists in the repo or in iOS 26 SwiftUI, no new dependencies.
- `Questify.xcodeproj` lists files explicitly. If you add a Swift file, add it to `Questify.xcodeproj/project.pbxproj` (PBXFileReference, PBXBuildFile, group, Sources phase) exactly like a neighbouring file; say so in the PR.
- Run the Python gates that work without Xcode and paste their last lines in the PR: `python3 tools/check_design_lint.py`, `python3 tools/check_scaffold.py`, `python3 tools/check_design_consistency.py`, `python3 tools/check_l10n.py`, `python3 tools/check_locale_format.py`. Your PR must not raise any count; the l10n/locale counts must go DOWN for files you own.

## Strings: both Chinese and English, always
- Every user-visible string you write or touch lives in `Resources/Localizable.xcstrings` with `zh-Hans` and `en` values (state `translated`). SwiftUI `Text("…")`/`Button("…")` literals are keys; strings in plain `String` values must become `String(localized: "key", defaultValue: "…", comment: "where it appears")` or `LocalizedStringResource`. Follow the existing key style in the catalog. Look at an existing `tools/add_*_localizations.py` script and use the same approach (a script that adds your keys) so the catalog JSON stays valid and sorted; run `python3 -c "import json;json.load(open('Resources/Localizable.xcstrings'))"` after.
- Formats via `LocaleDisplay` (app's chosen language, not system region): dates 「12月5日 19:30」/"Dec 5, 7:30 PM"; counts with plural variations 「3 人」/"3 players"; 「第 2 章」/"Chapter 2"; distances 「1.2 公里」/"1.2 km"; money ¥ in both; quotes 「」 in zh, “” in en. VoiceOver labels translated too.
- English tone: warm, playful, short; product name "Chein"; glossary: 主题 topic · 章节 chapter · 站/关卡 stop · 漫游 roam · 自由探索 free exploration · 城市定向 city orienteering · 迷雾 City Fog · 城市大富翁 City Monopoly · 俱乐部 club · 广场 Square · 票夹 ticket wallet · 声望 reputation · 背包 backpack · 同伴 companion · 徽章 badge · 打卡 check in · 主理人 host. Look names stay as names: 星尘 Stardust, 纸本 Paper, 末世 Wasteland, 城市 City.
- No fixed widths or `lineLimit(1)` on text English makes longer.

## Design rules (owner, final)
- Style from design system v3; structure (sections, order, copy) from the mini-program (repo XXsocietyee/chengyin, folder `chengyinhub-xcx`, branch master — clone read-only if you need it). Where v3 has an optimized component, use it instead of copying the mini-program's: popups with tabs/steps = `CYFloatingCard` + `.cyCardSheet`; tabs `CYCardTabs`/`CYPopupTabs`; press = CYMotion 0.97 + light haptic; loading `CYSkeleton`/`.cyLoadSwap`; arrival `.cyPageArrival`; rewards `.cyCelebrationRoot()`.
- No UI sound effects. No particles (except the owner-approved coupon dust). No glow shadows. Respect `@QuestifyReduceMotion`.
- Looks are config-driven for ANY topic (`look_json` → `CYThemeLook`), never gated on topic ids — except 圣诞, which only the 圣诞寻树 topics may use.

## Scope discipline
- Touch only the files your lane brief owns, plus new files you create and the shared catalog/pbxproj. Other lanes own other files. If you must change a file you don't own, keep it to a few lines and list it in the PR under "Outside my files".
- ~170 open Cursor PRs touch many files; make minimal, mechanical diffs so they still merge.

## Finish
Push, open the draft PR, and end with a report in the PR body: what you changed (file list), gate output before/after, anything you could not verify, anything left undone. Do not stop early: finish the whole lane brief unless blocked.
