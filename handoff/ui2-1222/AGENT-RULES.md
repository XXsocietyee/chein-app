# Page agent rules (ui2-1222)

One agent owns one page, from the HTML page to the native page. The prompt names the page, its branches and its files.
Repository is PUBLIC: no secrets, personal data, location data, screenshots of other apps, or text about who asked for what.

## Look
- The phones in this folder are the visual spec. Same layout, copy, sizes, colours and motion. Do not restyle.
- Black, white and grey only. No brown, green, red or tinted surfaces.
- Author pages (editor, place): ground #f3f4f4, white cards, round white buttons, black primary. Player pages: black ground, white primary.
- Short labels, no sentences that explain the interface.

## Step A: HTML page
1. Branch from `proto/ui2-specs-1222`. Read `proto/README.md` (page API, no dead elements, every state).
2. Add ONE new file (named in the prompt) that registers the same page id and replaces the old page. Scope every CSS rule under a
   class that starts with the page name. No CDN, web font or network request. Reuse images already in `proto/assets`.
3. Do not edit `screens.js`, `00-kit.js`, `proto.css`, `proto.js`, `i18n.js`, `proto/games/**` or another page's file.
   Run `build_manifest.py` only to test, and do not commit `manifest.js`: the integrator regenerates it.
4. Everything works: typing, dragging, sliders, menus, back, undo. Every state in the prompt can be reached.
5. Check it at 402 x 874 in a real browser (Playwright with Chromium if you can install it). For each state put your screenshot next to
   the same phone in the spec, look at both, and fix what differs. Also check Reduce Motion and no console errors.
   If no browser is available, say so in the PR. Never claim a check you did not run.
6. Push, then open a DRAFT PR into `proto/studio2-1224`, title starting `[WIP]`.

## Step B: native page (same agent, after A)
1. Branch from `ui/preview-1220`. Read `handoff/NATIVE-RULES.md` first; it is binding.
   HTML decides what is shown and in what order; the platform decides the component, its place and its behaviour.
2. New files only, in the module the prompt names. Every type, page id and string key starts with the page name.
3. Use CheinDesign components as they are. Never change `CheinUI/Sources/CheinDesign`, `proto/games`, a shared route or page registry,
   CheinHostApp, a strings catalog, `Package.swift` or `project.pbxproj`. If CheinDesign lacks something, build it inside your page and
   list it under `## Needs from the kit`.
4. System navigation, sheets, menus, search, keyboard toolbar and back gesture. Dynamic Type up to AX5, VoiceOver labels and actions
   for every gesture, Reduce Motion, 44 pt targets. Haptics are fine; no interface sounds.
5. The package also declares macOS 14, so wrap UIKit-only code in `#if canImport(UIKit)`. Swift tools 6.0, language mode 5, iOS 17 minimum:
   put newer API behind `if #available` with a working fallback.
6. No sample data outside `#if DEBUG`, `#Preview` or CheinHost. Real loading, empty, error and signed-out states. If a server field does
   not exist, keep the value on the device, say so in the PR, and never show a success that did not happen.
7. Add unit tests for the logic in the module's existing test folder. You have no Xcode: say plainly that nothing was compiled, and
   re-read every API signature you use against how the repo already calls it.
8. Push, then open a DRAFT PR into `ui/preview-1220`, title starting `[WIP]`. Push only: do not start, re-run or label for Mac CI.
   Never merge anything.

## Shared draft (studio2 pages)
`Studio2Draft.swift` in this folder goes, byte-identical, to `CheinUI/Sources/CheinRoute/Studio2Draft.swift` on each native branch.
Do not change it; put a missing field under `## Needs from the draft`. It has been parsed, not compiled: report any compile error you see in it.
Route params: `draftID`, `chapterID`. If the draft cannot be read, show the error state and keep the file.

## Native PR body
What it does, what was checked and how, what was not checked, screenshots of the HTML only if they show our own page, and exactly one
fenced json block under the heading `## Shared entries`:

    [{"file":"<repo path>","after":"<one exact existing line, unique in that file on ui/preview-1220>","insert":"<exact, complete, compilable code>"},
     {"file":"<path to .xcstrings>","key":"<key>","zh-Hans":"<text>","en":"<text>"}]

List every shared file the page needs (page list, route table, CheinHost, strings). Verify each `after` line occurs exactly once.
End PR bodies with: 🤖 Generated with [Claude Code](https://claude.com/claude-code)
End commit messages with: Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
