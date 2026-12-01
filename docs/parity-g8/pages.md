# G8 · pages — mini-program vs app, screen by screen (non-game player pages)

Branch `parity/g8-pages`, based on `origin/parity/g1-integration` (4b0d8ad8f). MP truth: XXsocietyee/chengyin
`origin/feature/wave2-integrated-1130` @ 3ea519a6 (`chengyinhub-xcx/`). Compared 2026-12-01 by reading the current
code on both sides. No Swift toolchain here: evidence is static (file:line), guarded by
`Tests/ContractChecks/test_g8_pages_*.py` and `tools/check_scaffold.py` (passes on the branch tip).

Target (owner, 2026-12-01): not pixel-identical — the same content, copy, order, rules, flows, states, theme looks and
colours as the MP, built natively. Verdicts per row: **SAME**, **NATIVE-EQUIVALENT** (an intended iOS-native rendering
of the same thing; the row names the native control and why), **FIX fixed**, **FIX blocked** (with the reason).
Note: `docs/parity-g6/ADA-BAR.md`, named in the brief, does not exist on any parity/g6-* branch; the NATIVE-EQUIVALENT
rule above follows the brief's own definition.

**Look/theme.** None of these screens carries a route look. In the MP the STARDUST/PAPER/SURVIVAL/CYBER tokens
(`pages/play/look-tokens.wxss`) apply only under `.play[class*="look--"]` / `.pk-lookhost`; platform pages use
`theme-dark` (`style/tokens.wxss` ~1350: page #000000, surface #0A0A0B, text #F8F8F8 …) and merchant viewers
`theme-merchant`. Each section records the theme it checked; merchant-viewer theming was missing on the activity
detail pages and is fixed (activity.md).

## Per-screen comparison tables

The tables (`| MP | App | verdict |`, one section per screen) are split by screen group:

- `docs/parity-g8/pages/home-search.md` — 首页/discover, 底部导航, 搜索, 搜索结果
- `docs/parity-g8/pages/activity.md` — 活动列表, 活动详情, 报名/结算, 官方活动详情
- `docs/parity-g8/pages/wallet-orders.md` — 票夹, 优惠券, 通行证, 我的订单, 订单详情
- `docs/parity-g8/pages/mine-settings.md` — 我的, 设置, 关于, 营销消息与优惠券
- `docs/parity-g8/pages/messages-square.md` — 消息列表, 聊天, 广场 (发现·帖文), 广场帖子详情
- `docs/parity-g8/pages/club.md` — 俱乐部详情, 俱乐部 tab 列表与通票卡

Copy added or changed by this lane lives in `tools/g8_pages_strings/<group>.json` and is written into
`Resources/Localizable.xcstrings` by `python3 tools/add_g8_pages_localizations.py` (idempotent; mirrors existing
keys into `Resources/*.fragment.json`). Club welcome-sheet copy also lives in `Resources/ClubMemberWelcome.xcstrings`.

## Summary

| screen | doc | SAME | NATIVE-EQUIVALENT | FIX fixed | FIX blocked |
|---|---|---|---|---|---|
| 首页 | home-search.md | 20 | 12 | 5 | 4 |
| 底部导航 | home-search.md | 5 | 6 | 0 | 1 |
| 搜索 | home-search.md | 11 | 8 | 2 | 3 |
| 搜索结果 | home-search.md | 8 | 12 | 3 | 2 |
| 活动列表 | activity.md | 11 | 12 | 8 | 3 |
| 活动详情 | activity.md | 17 | 17 | 9 | 8 |
| 报名 / 结算 | activity.md | 20 | 12 | 2 | 4 |
| 官方活动详情 | activity.md | 11 | 4 | 1 | 2 |
| 票夹 | wallet-orders.md | 11 | 8 | 9 | 1 |
| 优惠券 | wallet-orders.md | 10 | 6 | 1 | 1 |
| 通行证 | wallet-orders.md | 13 | 3 | 0 | 0 |
| 我的订单 | wallet-orders.md | 15 | 6 | 3 | 2 |
| 订单详情 | wallet-orders.md | 20 | 7 | 12 | 5 |
| 我的 | mine-settings.md | 24 | 7 | 6 | 9 |
| 设置 | mine-settings.md | 17 | 7 | 1 | 4 |
| 关于 | mine-settings.md | 9 | 9 | 0 | 2 |
| 营销消息与优惠券 | mine-settings.md | 11 | 4 | 2 | 2 |
| 消息列表 | messages-square.md | 17 | 9 | 4 | 6 |
| 聊天 | messages-square.md | 18 | 7 | 8 | 3 |
| 广场 (发现·帖文) | messages-square.md | 14 | 7 | 2 | 4 |
| 广场帖子详情 | messages-square.md | 23 | 6 | 3 | 1 |
| 俱乐部详情 | club.md | 48 | 20 | 21 | 7 |
| 俱乐部 tab 列表与通票卡 | club.md | 13 | 7 | 6 | 2 |
| **23 screens** | | **366** | **196** | **108** | **76** |

## Owner decisions needed (from the FIX blocked rows)

1. Tab bar selected colour: MP `#7A5CFF` vs app system accent (native-r2 ruling, pinned by
   `DesignSystemTokenMappingTests.swift:336-337`, `DesignR1FoundationTests.swift:70`). One-line change in
   `CYDomainPalette.tabSelectedTint` if approved.
2. Placeholder dash rule: MP shows `—` for missing 分类 / 集合点 / 余票 / activity name; the app forbids placeholder
   dashes on the activity pages (the club page now follows the MP `—`).
3. 我的 layout: MP 我的 has tabs (我的/帖文/成就/关于) and the title 主页; the app keeps its grouped list and 我的
   (design hand-off PL-11). App-only rows on 我的 and 设置 (after 关于) and 运营地区 on 关于 are kept.
4. App-only controls kept pending a decision: search fields on 优惠券 / 我的订单 / 消息列表, 全部已读, 查找俱乐部,
   the confirmation before public 加入 and before 确认报名, 更多玩法, AI showcase, 我的地盘 rail.
5. Group chats (type 4) in the inbox (MP hides them; the app's group polls and club channels rely on them).
6. 查看本订单票券 on 订单详情: MP removed it; `test_owned_order_composition.py` requires it.
7. Gates left off: payments (`ReleaseMoneyWriteSwitch`: 去支付, 取消只退 50% confirmation), `merchantCenterEnabled`
   (经营团队, merchant settings), merchant 邀约承接 Release gate.

## For other lanes / backend

- Play lane (`App/NativeR2/Search/GlobalSearchSession.swift`): results placeholder 搜索主题、活动、帖文、俱乐部、商家.
- Team lane: 我的队伍 row on the 票夹 card. Roam/Stamp: 邮票 pile titled 印章 (`passport.stamps.title`).
- Core models: `ProfileOrder` lacks ticket price / session time; `ActivitySummary` lacks `state`/`stateText`;
  `ActivityAssociatedPlay` drops `imgUrl`; load-error types drop the server message; club feed contract lacks avatar,
  verified mark, Lv and author badges; inbox preview redaction; club activity rows use dates instead of
  `ended`/`nextSessionStart`; `TicketWalletDetailView` expiry should prefer `usableUntil`.
- Messaging: failed-send bubble with tap-to-resend (MessageActionCoordinator); invite-strip count on the 收件箱 badge.
- Backend: `/marketing-consents/result` does not exist (marketing write readback).

## Build risks to check on the first Xcode build

Each group doc ends with the constructs its author was least sure of (e.g. `Text + Text` concatenations, new defaulted
memberwise-init arguments, `if let` inside `ToolbarContentBuilder`, `let` inside a `ContentUnavailableView`
description builder). Deployment target is iOS 17, so `View.fontWeight` and the other APIs used are available.
Pre-existing contract failures not caused by this lane: `test_mylike_page_ready`, `test_global_search_category_recovery`
(file-hash pins), `test_accessibility_hardening_wave` (`PlayerGapViews.swift`), `tools/tests/test_check_en_strings`
(`ParityG5Journey.xcstrings`), `test_g4_closeout_cl01_cl02`, `test_native_repair_batch_integration`.

STATUS: DONE - 23 screens compared (366 SAME, 196 NATIVE-EQUIVALENT); 108 FIX rows fixed in the app, 76 FIX rows blocked on owner decisions, gates, other lanes or missing fields; not compiled (no Swift toolchain), scaffold and G8 contract checks pass.
