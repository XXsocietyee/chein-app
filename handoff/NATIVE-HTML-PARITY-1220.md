# ONE RULE (owner 12-20) — ends the native-vs-design back-and-forth

The approved HTML prototype (proto/integrated-1218) is the ONLY visual spec. The native screen must LOOK like it —
same layout, same order, same cover images, stamps/seals, big numbers, card shapes, colours, type sizes and spacing.
"Native" means HOW it is built and how it BEHAVES, never "replace the design with default iOS lists/forms":
- System: NavigationStack push/back + edge swipe, sheets/alerts/menus, tab bar, scroll physics, Dynamic Type scaling,
  VoiceOver, haptics, keyboard handling. These are not drawn by hand.
- Ours (from the HTML, drawn in SwiftUI): everything you see inside the page — cards, covers, seals, stat rows,
  chips, buttons' look, section headers, backgrounds. Use ScrollView/LazyVStack + our CheinDesign components, NOT
  List/Form default styling, unless the HTML itself shows a grouped settings list.
- Toolbar buttons may be glass circles exactly as the HTML shows them (system toolbar items, our icon style).
This is how Revolut and Telegram are built: native skeleton, fully designed skin.

Do NOT use NATIVE-RULES as a reason to simplify the visual. NATIVE-RULES governs structure/behaviour only.

## Gate (every screen PR)
1. Reference: handoff/parity-ref-1220/<page>.png (402x874@2x, rendered from the prototype). For pages not there,
   render the prototype page yourself at 402x874.
2. Deliver native simulator screenshot at the same size, same data state, side by side with the reference.
3. Checklist per element: present / same order / same size ±4 pt / same colour token / same image. Anything missing =
   not done. The coordinator rejects PRs without the side-by-side.

## Order
推荐主题 (topic-list) → 主题详情 (topic-detail) → 首页 (home) → 俱乐部详情 (club-detail) → 我的队伍/队伍详情 →
主页 (me) → 漫游 (roam) → 开始漫游 (play-hub) → 帖文/帖文详情 → 通知 → 搜索 → 官方活动 → 季节印章, then every other page.
