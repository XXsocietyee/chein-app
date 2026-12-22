# u3 · messages, diary, import, widgets — hand-off for the page agents (12-22)

`_kit.html` = the CSS, icon sprite and demo script. `<page>.html` = the approved-method phones for one page (320 × 716 pt inner screen).
Open a page by putting `_kit.html` first and `<page>.html` after it, with `kit-base.css` linked. These phones are the visual spec: same
layout, same order, same copy, same proportions. They are a drawing, so their class names are not a component library.

Image names in the drawings map to files that already exist in the prototype:
m1/m2/m3 = assets/member/memoji-1/2/3.webp · m4 = assets/member/avatar-default.webp · p5 = gameplay/cover-9913601 · p7 = gameplay/cover-9914301 ·
p8 = gameplay/cover-9914401 · p11 = gameplay/cover-9915101 · p12 = fe-night · p13 = shanghai-slice · p16 = midlife-day · p19 = treasure-hunter ·
p20 = gameplay/xm-sh · p21 = club_apply_hero · map = gameplay/map-9914601-dark (grayscale). Add no new pictures. m, p and map files all sit under
`proto/assets/`; find the exact path and extension with `git ls-files proto/assets`.

## Rules for every page
1. **Look.** Black, white and grey only. Page #000, cards #1c1c1e, raised #2c2c2e, lines #38383a, second text #8e8e93, white primary button.
   Red (#ff6961) only for delete, leave, report. Photos keep their colours. No brown, no coloured letter avatars: a person without a photo is a
   grey circle with a white letter. No badges or chips that the drawing does not have. Player side is always dark.
2. **Words.** Short everyday Chinese, exactly as drawn, plus natural English. No explanations of how the app works on the page.
3. **Order of truth.** The drawing decides what is shown and in what order. `handoff/NATIVE-RULES.md` (branch ui/preview-1220) decides which
   system component shows it. The old page decides which states and data exist. Pages of the mini-program are not restyled here.
4. **Every state** the old page has must still exist (loading, empty, error with retry, offline, signed out…), in the new look.
5. **Motion** as noted per page; springs, interruptible, nothing on a loop unless noted; "Reduce Motion" replaces movement with a fade.
   Haptics where noted. Never any UI sound.
6. **Honest data.** Sample people and messages only in the prototype and in #if DEBUG / #Preview / CheinHost. In the release build a feature
   whose endpoint does not exist is hidden, not faked. The IM endpoints that exist on the backend's master are: conversations, messages, send,
   send-receipt, read, delete, mute, unread-total, start, block, unblock, report, and polls (create, vote, close, result).
   Edit, recall, pin, search, slow mode and message requests are decided for v1 but have no endpoint yet: build the UI behind one capability
   switch per feature, default off outside DEBUG, and list the endpoint each needs in the PR.
7. **Not in v1:** Discord servers, categories, roles and voice; creating a free-standing group; voice, video or file messages; reactions.

## Step A · prototype (HTML)
- Branch `proto/u3-<page>-1222` from `origin/proto/studio-1221`. One new file only: `proto/pages/zzzzzz-u3/<page>.js`. It loads after all
  other pages, so it can replace the old page: for an id that exists, use `Object.assign(P.pages['<id>'], {states, nav, sheets, render, bind})`
  (a second `P.page()` would list the page twice); for a new id use `P.page({...})` and set `P.parents['<id>']`. Keep the id, area, route,
  states and incoming links. Scope every CSS rule under `.screen[data-page="<id>"]` (check in proto.js which attribute the screen carries)
  with class prefix `u3-`. Read `proto/README.md` for the page API. Take shared CSS from `_kit.html`, only the rules you use.
- Do not edit or commit `manifest.js`, `dist/`, `proto.js`, `proto.css`, other lanes' pages or `proto/games/**`. Run `build_manifest.py`
  locally to test, then restore `manifest.js`. The ui-3 lead rebuilds it for all pages.
- Check it in a real browser (Chromium with Playwright if you can install it): every state at 402 × 874, no console errors, no sideways
  scroll, every control does something, text at the largest prototype size still readable. If you cannot run a browser, say so in the PR.
- Draft PR into `proto/studio-1221`, title `[WIP] proto(u3): <page>`.

## Step B · native (SwiftUI), straight after A
- Branch `ui/u3-<page>-1222` from `origin/ui/preview-1220`. New files only, named `U3<Page>*.swift`, in the module that owns the old page;
  every new type starts with `U3<Page>`. Keep the old view in place: the PR body asks for the one line that switches the catalog to yours.
- Use CheinDesign components and tokens as they are. If a token is still brown or a component is missing, do not work around it silently:
  list it under "Needs from CheinDesign".
- System components first: NavigationStack back button, .sheet with .cancellationAction on the left, .confirmationDialog, .alert, .swipeActions,
  .contextMenu, .searchable, Toggle, Slider. No hand-drawn back or close button. Text styles only, works to AX5, 44 pt targets, VoiceOver
  labels, Reduce Motion and Reduce Transparency.
- #Preview for each state. Run `Tests/ContractChecks/check_native_rules.py`, `check_default_styling.py` and
  `check_no_nested_navigation_stack.py` and paste the output. Linux cannot compile SwiftUI: say "not compiled".
- Never edit CheinDesign, route registries, Catalog.swift, CheinHostApp, string tables or project.pbxproj. No macOS CI runs.
- Draft PR into `ui/preview-1220`, title `[WIP] ui(u3): <page>`. The body has a heading `## Shared entries` with ONE fenced json block:
  `[{"file": "<path>", "after": "<one exact existing line, unique in that file on ui/preview-1220>", "insert": "<complete compilable code>"}]`
  (string tables use `{"file","key","zh-Hans","en"}`). Name every shared file the page needs; ids, keys and types start with the page name.

## Both PRs
Public repository: no secrets, personal data, screenshots of other apps, or test-server addresses. Commits end with
`Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`; PR bodies end with `🤖 Generated with [Claude Code](https://claude.com/claude-code)`.
PR body: what changed, states covered, what you checked and how, what you could not check, endpoints needed. Never merge.

## Status of the design
The owner approved this direction on 12-22 and does not want to review further boards. Build it as drawn, compare your page with the drawing
side by side, and fix every difference before you open the PR. Keep [WIP] in both titles until the ui-3 lead has checked your page.
