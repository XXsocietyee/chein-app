You own ONE feature of XXsocietyee/chein-app (PUBLIC repo). The design is approved. Build it in the HTML prototype, then natively in SwiftUI.

FIRST fetch branch proto/ui2-specs-1222 and read these five files in handoff/ui2-1222/ completely: AGENT-RULES.md, R2-RULES.md, R3-RULES.md, R4-RULES.md, R5-RULES.md. They are binding: files, branches, checks, PR format, server facts. Then open r5-phones.html from the same folder in Chromium and operate your section. Its script can be ported.

YOU MAY: create and push the branches proto/ui2-sc-collection-1222 and ui/sc-collection-1222, open one draft PR from each (into proto/integrated-1218 and ui/preview-1220), comment on these two PRs, and push fixes to these two branches when a review comment asks for them. Nothing else: no merge, no other branch, no ready-for-review.
PUSH EARLY: push the branch after the first file and after every step. A session can stop at any time.

YOUR FEATURE: my city collection, section #co (phones 1 to 3). Page id sc-collection. Branches proto/ui2-sc-collection-1222 and ui/sc-collection-1222.

BEHAVIOUR
1. A dark cabinet. One object stands under the lamp on the same stand as on the "found it" page; drag turns it. Under it: the name (opens sc-item), then shop, 第 N 个, day. Below it one shelf per district with found / total on the right, objects standing on the shelf. Tap one: the old object lifts out, the new one turns in, a white line marks its place on the shelf. The page opens with the newest found object.
2. Not found yet: the lamp goes down, only the outline stands there, 还没找到, and 在<shop> which opens the shop. Hidden: a covered object (grey cloth), 盖着的一件 and the server's hint, nothing else; never the shop, a time or a name.
3. Nothing found yet: the lamp shines on an empty stand, 还没有收藏, one button 去附近的店里找.
4. The city name on top opens the list of cities with found / total. The i opens the existing about sheet (what it is, not for sale, not transferable, only taken in the shop). The district chips go away: the shelves replace them. The old state `district` opens the page scrolled to that shelf.
States: normal, district, empty, loading, error, signed-out (all existing), plus not-open, silhouette, covered, no-shops (this city has none yet).

HTML: port the object renderer from the drawing (one small WebGL shader and one context for all objects, no library); every small object is drawn once, the big one only when something changes. If WebGL is missing show the existing flat pictures.

NATIVE NOTES
- The collection page is in L21Player.swift, the samples in L21Data.swift. Draft PR 778 (branch ui/sc-find-1222) builds the stand with the turning object and the data protocol for a player's items. Read it and use its stand and its types instead of writing a second one. If you need them, start your native branch from ui/sc-find-1222 and write "stacked on #778" in the PR body; the PR still goes into ui/preview-1220.
- Shelves use the small picture of the list (`thumbnailUrl`); not found: the same picture as a template, dark with a light edge. Only the object under the lamp loads the 3D model, from the item view, and shows the small picture until it is there. Load one model at a time and let go of the old one.
- The cloth is our own picture: export it from the drawing's canvas as a PNG with a clear background and add it to the package's Stickers folder.
- Many objects: LazyVStack of shelves, five on a row, more rows for more objects. Test with 0, 1, 6 and 60.
- Tests: order and grouping by district, counts exactly as sent, a hidden item never shows more than its hint, the first object chosen, the empty city, sample data only where the module allows it.

FINISH: the HTML page completely first (every state next to the drawing at 402x874, Reduce Motion, no console errors), draft PR; then the native page, draft PR. Run Tests/ContractChecks/check_default_styling.py and check_native_rules.py with their baselines; both must pass without a new baseline entry. No project.pbxproj, no ci-mac label, no Mac runs. Nothing is compiled here: say so, and re-read every API signature you use. In each PR body: what you checked, what you could not check, what the server must deliver. End with a short report (branches, PR numbers), then keep watching both PRs for review comments and answer them with a push.
