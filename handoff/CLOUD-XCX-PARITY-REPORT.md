# CLOUD-XCX-PARITY report (12-18)

Brief: `handoff/CLOUD-XCX-PARITY.md`. Branch `cloud/xcx-parity` (from `swift/cheinui-only` @ 8ed09504f).
Scope: every prototype page with an older mini-program shot in `proto/refs/*.jpg` (A/B/C/D/F), minus the pages owned by XCX-ROAM, XCX-CLUB
and XCX-MINE. That came to **47 page ids on 46 routes**. Each page was rebuilt from its screenshots and from
`chengyin/chengyinhub-xcx` (branch feature/promo-code-fx), using `.wxml/.wxss/.js` and `components/cy/*`. Each page also has a `redesign · pending · 12-17`
entry in `pages/core/00-review-status.js`.

## Verification
- `vm.Script` syntax check passes on every `pages/**/*.js`, `proto.js` and `i18n.js`. `build_manifest.py` lists 116 modules, with no new page files.
- Headless Chromium opened every state of every page in this lane: **495 states across 49 page ids** (including the xmas-intro/xmas-hunt aliases). There were no page errors.
  The one console message was a `navigator.vibrate` block in the old `play-session` nav-reroute state, which was already there before this work.
- I also opened all 220 prototype pages in their normal state. Two errors remain, `play-sensor` and `theme-editor`, and both were already on the base commit.
  A third error on the base commit (`topic-preview`) is now fixed.
- Each worker compared its pages side by side with the reference shots in Playwright screenshots.
- The capture lane's `origin/proto/xcx-shots` branch has only `roam__passport.jpg` and `roam__start.jpg` so far. Both belong to the XCX-ROAM lane, so no new `refs/xcx` shot applied here.
  Nothing under `proto/refs` was committed.

## Cross-cutting notes for the owner
1. **`/pages/play/index` no longer opens the embedded theme-world game.** The owner's 12-12 note in `core/zz-games.js` had swapped play-session for the
   `orient-world` iframe. To match the mini-program per the 12-17 rule, that swap and the hub redirect are removed. `orient-world` itself is unchanged.
   **Please confirm.** It is a one-line revert in `zz-games.js` if you want the game back.
2. **Primary buttons on checkout and market** are white rectangles with a 12px radius (mini-program `cy-btn radius-md`, as in B22–B26 and F304), not pills.
   This conflicts with the standing "white primary pills" rule. Pass-reveal, membership and pass-unlock use pills, as the mini-program does.
3. **Images on OSS could not be downloaded:** `chengyin-oss…aliyuncs.com` is blocked by this session's network policy. These use local stand-ins:
   - the home hero video and posters
   - the xmas city covers, backdrop, basemap and 3D tree
4. **Duplicate routes:**
   - `clubs-a/ops.js` `club-mine` still claims `/pages/talent/list/index` and reuses the A14/A16 refs. It is club-lane territory, so it is left untouched; it should be removed or have its refs dropped.
   - `projects.js` `project-detail` (the host variant) moved off `/pages/topic/index/index` to `/pages/topic/merchantinfo/merchantinfo`.
   - The `xmas-intro`/`xmas-hunt` ids are now aliases of `journey-xmas`/`journey-xmas-city`. `roam-journey/_xmas-data.js` is now unused.
   - `zz-platform` `fe-play` still uses B13 too.
5. **Code left with nothing using it:** `P.meExtras` (member/zz-opt.js), and the 游玩记录/文字大小 sheets in topic-template/zz-opt.js.
6. **Shared helpers added:**
   - `P.xcx` (roots.js) and `P.hs` (search.js, used by social.js).
   - Page CSS is injected as `<style id="xcx-*">`. proto.css and proto.js are untouched.
   - Assets copied from the mini-program are in `proto/assets/xcx/`.
7. **English strings:** 72 new zh→en keys were appended to `i18n.js` (one line, not reformatted).
8. **Commits:** most pages have their own commit. Where several pages share one file, they share a commit:
   - the 3 search pages
   - square and mylike
   - the 3 tools pages
   - the 2 info pages
   - the 3 templatedetail pages
   - topic index and tickets
   - the journey pages
   - the market pages

## Pages
Format: page id — route — screenshots — states (state→ref) — what was removed — gaps (states with no screenshot, or where the source and the shot disagree).

## home / roots (6 commits)
- home (+ embedded home-feed) /pages/index/index — A01–A04 — normal→A01, loading→A02, error→A03, signed-out→A04, + empty, locate, privacy, refreshing, load-more-error, splash, promo — removed: city pill, top blur strip, invented privacy card (now cy-privacy-gate sheet), 创建俱乐部 menu copy (now 成为俱乐部), home-feed nav search/bell/badge, zz-discover 扫一扫 patch, home-feed offline state, invented xmas city list (now the 11 real cities), invented empty copy, 全部/官方活动 links — gaps: hero video/posters and xmas city covers are on OSS (unreachable from this session) → local substitutes (assets/xcx/home-hero.jpg); 81.7% city line not shown (not in A01–A04); DIN Condensed not available in headless Linux.
- activity-list /pages/activity/list/index — B27, B28, B29 — normal→B27, mine→B28, upcoming→B29, + ended, loading, empty, error, signed-out, denied, refreshing, search-empty — removed: big title, chip summary copy, invented progress/gap rows, sample data — gaps: B29 summary 1 场活动即将开始 and B28 empty copy follow the shots (current code: 即将上线 · 共 N 个活动 / 还没有参与的活动); 我发布的 always shown (B27 hides it, B28/B29 show it).
- clubs /pages/talent/list/index (now titled 发现) — A14, A15, A16 — normal→A14, nearby→A15, empty→A16, + loading, error, signed-out, denied, refreshing, feed, feed-loading/empty/error/signed-out, merchant, merchant-empty, merchant-city — removed: 推荐/我加入的/附近 tabs, blurred club background (+ zz-bg.js hook), search/bell nav, 管理我的俱乐部 row, wide-tab underline override — gaps: 帖文 pane uses a simplified cy-post-card; merchant states keep dark theme. Duplicate: pages/clubs-a/ops.js 'club-mine' also claims this route and reuses A14/A16 refs — left untouched (club area, XCX-CLUB lane); owner/club lane should remove it or drop its refs.
- me /pages/member/index/index — A32, A34, A35, A36, A37, A38 — normal→A32, empty→A34, points-loading→A35, tab-post→A36, tab-achv→A37, tab-about→A38, + posts-empty, achv-empty, achv-error, error, loading, signed-out, denied — removed: 我的二维码 sheet, purple ring, 本月足迹/城市点亮/徽章墙/成长中心 cells, 草稿 section, 个人简介/常驻城市 cells, meExtras splice, zz-bg 更换主页背景 action sheet + ambient override — gaps: A36 ("tab-post") actually shows 关于 content under 成就 (misleading ref); tabs follow code (我的/帖文/成就/关于) though A32 shows 3; 积分任务 rows are sample data; framework sheet instead of floating pop-card. P.meExtras (member/zz-opt.js) now unused.
- template /pages/template/index — B59 — normal→B59, + game, category, loading, empty, error, merchant, merchant-locked, merchant-error, publish-error — removed: tab capsule + count badges, my-templates/search nav buttons, invented chips/list layout, auto-advancing carousel — gaps: light merchant skin not done; topic shelves use prototype's 6 topics; FAB shown for players because B59 shows it (current code: merchants only).

## search / social (commits e61f0a0d8, 981216622)
- search /pages/search2/index — shots A22, A24 (A23 viewed) — states normal→A22, no-history→A24, categories, loading, error — removed: category grid in normal, clear-history confirm dialog, in-field filter label, English "Explore" swap — gaps: A23 (blank hot-word chips) looks like a capture glitch, no own state; hot words follow current source (utils/hot-words.js) which differ from older shots.
- search-results /pages/search2/result/index — A25–A28 — normal→A26, single→A25, loading→A28, empty→A27, + all-types, error, load-more-error, club-denied — removed: empty subtitle + 换个关键词, filter chip, merchant 到店权益 button, club photo card, invented counts — gaps: topic cards use small row card per shots (current source uses big poster topic-result-card); merchant/club results are row cards not full cy-merchant-card/cy-club-card.
- search-map /pages/searchmap/index — A30, A31 — normal→A31, no-permission→A30, loading, empty, error, offline — removed: 搜索这片区域 button, 全部/活动/店铺 layer switch (zz-discover patch) — gaps: map is prototype SVG not Tencent tiles; marker pin approximates icon_map6.png.
- square /pages/square/detail/index — A10–A13 — normal→A10, long-value→A11, no-media→A12, loading→A13, + play-card, owner, comments-loading/empty/error, submitting, error, gone, missing-param, closed, unavailable — removed: invented play card in long-value, 2nd comment, send button, 分享 in ··· menu, save/share in image viewer — gaps: cy-completion-share-card variant not built; report reasons unverified vs reportReasonItems. channel/post.js (post-detail, same route) left untouched (channel feature).
- my-likes /pages/mylike/mylike — A45, A48 — normal→A45, refreshing→A48, loading, partial, empty, error, signed-out — removed: 正在更新收藏… pill, post-card backgrounds, extra sample topics/posts.

## member account / settings (7 commits, one per page)
- user-profile /pages/userinfo/userinfo — A42 — normal→A42, posts, about, achievements, followed, loading, error, missing-param — removed: nav share + ··· menu, 发消息, 拉黑/blocked state, self/empty states, 成就 badge/leaderboard cells, 关于 club/route-preference cells (··· now only 分享主页/举报) — gaps: post rows simplified vs cy-post-card; loading uses framework skeleton not cy-profile-loading.
- profile-edit /pages/gerenziliao/gerenziliao — A52, A53 — normal→A52, editing→A53, filled, loading, error, offline, refreshing, avatar-uploading, avatar-rejected, submitting, success, failed, save-taken, nick-checking, nick-error, signed-out — removed: nav ··· menu, phone unbind action sheet, empty state, per-edit toasts — gaps: A52 探索作品 row shows no value (shown 未填写 per WXML); signed-out gate approximated; 路线偏好 sheet is a simple tag picker.
- crop /pages/crop/index — A54 — missing-param→A54, normal, queue, loading, error, submitting, failed — removed: 裁剪头像/背景 titles, zoom stepper, 已还原 toast — gap: cy-error approximated.
- address-list /pages/address/address — A60 — normal→A60, loading, empty, error, refreshing, delete-failed, signed-out — removed: grouped card, footer line, participant-mode subtitle, select highlight/toast — gap: A60 shows one row, sample data has two.
- settings /pages/shezhi/shezhi — A59 — normal→A59, club, invoice-on, signed-out, no-permission, logout-failed, club-load-error, privacy-error, gov-loading/error/empty/signed-out — removed: 参与人信息 row, notification toggles, language/appearance/cache section, widgets + replay-tour rows, 我的举报, offline state, how-to sheet, 查看我的申诉 — gap: 账号注销 pushes the deregister page instead of the mini-program's scene sheet.
- legal /pages/agreement/index — A56, A57 — normal→A56, deregister→A57 — removed: share button, collapsible sections, phone action sheet, loading/error states.
- privacy /pages/privacy/index — A58, A58b — normal→A58, pending→A58b, submitting, agree-error, home-city-error, presence-error, roam-error, media-open/empty/error/denied/login — removed: full-page explainer layout, 附近的人 cell, toggles, system-settings row, 暂不同意 confirm — now black page with floating 隐私保护 sheet per shots — gap: 《隐私保护指引》 is WeChat's own page (toast here).

## topic / template (commits: info pages, templatedetail pages, topic index+tickets — see git log)
- info-guide /subpackageA/pages/infomation/infomation — B35, B36 — normal→B35, empty→B36, loading, error, tpl-error, docs-error, tpl-empty, docs-empty — removed: filled iOS mode icons (now mini-program line icons), template list cut to the single template in B35 — gap: B35 shows an empty docs container (all docs unusable in capture); docs list kept in normal so info-detail stays reachable.
- info-detail /subpackageA/pages/infomationdetail/infomationdetail — B37, B38, B39 — loading→B38, missing-param→B39, not-found→B37, error, normal — removed: nav share button, 更多玩法说明 list, meta share link — gap: no screenshot of the content state (built from WXML).
- template-detail /pages/templatedetail/templatedetail — B57, B58 — normal→B57, loading→B58, error, missing-param, mine, mine-readonly, rejected — removed: nav heart/⋯/管理 menus, signed-out banner/state, own-status rows, off-shelf state, 版本 row, reviews sheet, tappable scene types + cover viewer — gap: B57 shows "[object Object]" in 规则 and duplicated stat (bad live data); real rule steps rendered instead.
- topic-preview /pages/templatedetail/topic-preview/index — B76 — normal→B76, loading, error, missing-param — removed: 左右滑动切换 hint, invented intro paragraph, zz-opt theme-entry wrapper — gap: B76 shows no card deck and "[object Object]" (bad data); WXML fan deck kept.
- topic-template-detail /pages/templatedetail/topic-detail/index — B78 — normal→B78, loading, error, missing-param — removed: nav ⋯ menu, 展开 toggle, tappable pills/medal, English opening text — gap: B78 has no cover/author (placeholder data); theme cover + author shown per WXML.
- topic-detail /pages/topic/index/index — C23, C24, C25 — normal→C23, route→C24, missing-param→C25, story, loading, error, not-found, signed-out, sold-out, ended, applied, merchant-closed — removed: welcome chapter-deck on cover, nav ⋯ menu, invented banners, offline state, zz-opt 我的旅程 strip and extra ⋯ items; stat strip back to horizontal scroll — gaps: C24 shows no progress bar/map (route not ready) but both are kept since they're in WXML; not-found title is a placeholder (server text). Duplicate route: project-detail (projects.js) claimed this route; moved to /pages/topic/merchantinfo/merchantinfo (host variant), not rebuilt.
- topic-tickets /pages/topic/tickets/index — C64 — normal→C64, loading, error, empty — removed: search button, large title (now left-aligned 主题), invented empty icon + 换个城市 button.
- Note: zz-opt.js enforces a 12px font floor on tt.css; these pages put their CSS in their own <style id="xcx-css-*"> so 10–11px captions match the mini-program. Unreachable 游玩记录/文字大小 sheets remain in zz-opt.js.

## baoming + market + reveal (2 commits: checkout.js/zz-opt.js; market.js + assets)
- checkout /pages/activity/baoming/baoming — B22, B23, B25, B26 — normal→B26, unchecked→B22, submit-failed→B23, loading→B25; from WXML: error, missing-param, gate, no-participant, participant-error, free, points, promo-applied, promo-error, multi-ticket, family, member-discount, rules, already, closed, unavailable, sold-out, waitlist, offered, merchant-closed, pay-unavailable, price-changed, nonrefundable, paying, failed, pending — removed: quantity stepper, coupon picker, static 包含内容/退款规则 in normal, 1/1 counter + 必填 tag, invented payment sheet (微信/Apple Pay radios), large title; zz-opt.js checkout patch disabled — gaps: B26 shows no 退款规则/截止日期 though current source always shows them (shot followed; `rules` state shows them); B22 shows disabled 付款 where source would say 请先勾选信息共享同意 (shot followed); not ported: promo laser-ticket + number roll, result-sheet marketing-consent row, 主持预约 block, 优惠 promo catalogue, waitlist CLAIMED/CONVERTED/ERROR variants.
- market /subpackageMember/market/passes/index — F304 — normal→F304, member, orders, gifts, loading, error, empty, signed-out — removed: always-on 积分 card, gold member card, 兑换码 nav button, invented products — gap: F304 shows raw kind `city` and price `69.00` without ¥ (copied as shown).
- market-pass /subpackageMember/market/pass/index — F305 — missing-param→F305, normal, gift, cash-off, buy-error, signed-out, unavailable, requote, checkout, loading, error — hero now cy-pass-object ticket, mp-group rows, cy-pass-unlock overlay — gap: unlock 有效期 dial + 同行 chain steps omitted.
- market-gift /subpackageMember/market/gift/index — F306 — missing-param→F306, normal, claimed, failed, unknown, code, code-claimed, code-error, code-off — removed: 来自 阿柚 line, 首次游玩 subline.
- market-membership /subpackageMember/market/membership/index — F307 — normal→F307 (通行证暂未开放 empty), open, active, no-channel, merchant, loading, error — removed: YEAR plan, 最划算 ribbon, gold gradient card/pill.
- market-library /subpackageMember/market/library/index — F308 — normal→F308, loading, empty, error — single 外滩夜行计划 card as in the shot.
- pass-reveal /subpackagePass/reveal/index — F314 — normal→F314, returning→F314, active, merchant.
- Note: checkout/market primary buttons are white 12px-radius rectangles (mini-program cy-btn radius-md, as in the shots), not pills — conflicts with the standing "white primary pills" rule; owner to decide. Framework sheet header and iOS nav bar kept (not WeChat capsule).

## subpackageJourney (2 commits: journey.js rewrite; gameplay/xmas.js → alias stubs)
- journey-report /subpackageJourney/pages/report/index — F309 — missing-param→F309, normal, in-progress, legacy, loading, signed-out, gone, no-permission, error, memory-loading/empty/fail; 榜单 + 本局回忆 sheets — removed: injected replay hero (zz-replay.js hook), invented rank podium, node-photo sheet — gap: 分享 is WeChat's share panel (shown as toast).
- journey-landing …/landing/index — F310 — missing-param→F310, normal (referral), gift, gift-claimed, seat, seat-claimed, claim-failed, loading, expired, revoked, gift-claimed-by-other, error — removed: invented mode tiles and rules — gap: claim check-mark animation replaced by busy spinner.
- journey-seats …/seats/index — F311 — missing-param→F311, normal, solo, full, action-error, loading, no-permission, error; transfer / invite / cancel-invite sheets — gap: privacy gate not modelled.
- journey-promo …/promo/index — F312 — error→F312 (inventory labels it missing-param but the shot shows the error state 收益暂未加载 / 重新加载; the page has no missing-param state), normal, empty, loading, signed-out.
- journey-settle …/settle/index — F313 — missing-param→F313, normal, rank, rate, rate-picked, rated, share, share-story, loading, signed-out, not-found, not-finished, error — gap: memorial ticket + share card are dark placeholders (canvas poster in the mini-program).
- journey-xmas (+ alias xmas-intro) …/xmas/index — F317 — normal→F317, lit, cover-failed — removed: 上次走到 resume card, 和朋友一起走 group, empty/loading states, snow — gap: blurred backdrop (rk-107.jpg) is on OSS which this session's network could not reach; local xm-sh.jpg used.
- journey-xmas-city (+ alias xmas-hunt) …/xmas/city/index — F318 — normal/nomap→F318, resume, picked, chosen, book, notfound — removed: in-page hunt, finale and Christmas-card flows (they live in /pages/play) — gaps: F318 shows the 地图加载失败 state; basemap and 3D tree are on OSS (unreachable), normal draws an SVG of the routes; flip uses CSS knit not canvas; book photos only for 3 Shanghai trees; F318 shows a route 河畔咖啡 / 城市探索 not in source data (followed the data).
- Duplicates: gameplay/xmas.js (xmas-intro/xmas-hunt) and journey.js (journey-xmas/journey-xmas-city) both registered the xmas routes; now one build in journey.js, xmas.js ids are aliases sharing its render. roam-journey/_xmas-data.js is now unused.

## tools / p3 / member-growth (commits 4c95aa433, c6adb6639, 99dec82d4, 0f58e4499)
- tools-goals /subpackageTools/exploration-goals/index — F99 — signed-out→F99, normal, detail, creating, create-error, pending, has-more, loading, empty, error — removed: 登录 button in error banner, 读取更多 link, icon empty box (now mini-program two-layer illustration), slider segment, date rows with chevrons — gaps: server error text replaced by runtime fallback 操作失败，请重试; F99 shows one goal row while signed out (followed the shot).
- tools-anniversary /subpackageTools/anniversary/index — F100 — signed-out/normal→F100, has-more, loading, empty, error — removed: photo covers (mini-program uses gradient), date-changed toast, 读取更多 link — gap: default date 10.15 as in the shot (mini-program shows today).
- tools-export /subpackageTools/exploration-export/index — F101 — signed-out→F101, normal, preparing, error, stale, prepared, partial, reading, read-error, ready, no-records — removed: invented share sheet, JSONL label, incomplete-banner state, fake % ticker.
- Tools pages gap: WXML also has a full-page cy-access-gate login, while F99–F101 shots show the inline 请先登录 banner; shots followed — owner to confirm which is current.
- p3-object-cards /subpackageP3/pages/object-cards/index/index — F94 — empty→F94, normal, gathered, fly, detail, rename, rename-fail, rename-net, filtered, filtered-empty, cat-failed, loading, error, signed-out, no-permission — removed: flip-medal 点一下翻面, place row → POI page, icon empty boxes, old category names — gaps: mini-program pile is a draggable canvas (proto uses positioned images); load-fail does not navigate back; framework action sheet adds a 取消 the mini-program result sheet lacks.
- character /subpackageMember/character/index — D12a — missing-param/no-attrs→D12a, normal, running, template, legacy, loading, signed-out, session-changed, no-permission, unavailable, upgrade, error — removed: nav info button + help sheet, per-attribute detail sheet, 开始游戏并建卡, coloured tag tones — gap: template attribute values are sample data.
- video-bounty /subpackageA/pages/video-bounty/index — F300 — missing-param/error→F300, normal, campaign, no-platform, no-url, submitting, submit-error, loading, empty, signed-out, appeal — removed: nav rules button + sheet, campaign header reward card, client URL regex, segmented control, link-styled URLs, thousands separators — gap: login-gate layout from WXML only (no shot).

## gameplay (2 commits)
- play-session /pages/play/index — B12, B13, F42–F50 — normal→B12, free→B13, task-text→F42, task-photo→F43, task-choice→F44, task-scan→F45, task-pref→F46, adv-random→F47, adv-branch→F48, adv-multi→F49, adv-board→F50. Built from WXML (no shot): free-dealt, map, walk, journal, lead/lead-follow/lead-ended/lead-retry/coupon banners, missing-param/need-pass/signed-out/error/signup/empty notices, and the 游玩工具 + 设置 sheets.
  - Removed: intro and leg states (the mini-program dropped its start screen); the old story-stream HUD/node cards/listen button; the invented 游戏没有加载出来 error; the invented tools groups and the opt-play-arrive 到达与核验 group; the zz-seal hold-to-seal ceremony; the theme-world iframe override (see note 1). The F42–F50 refs were moved off the play-kit gallery page.
  - Gaps:
    - story/success/ended/gate/hold/flight still use the old game-prototype design. B14–B17 are listed in inventory.json but missing from proto/refs.
    - F43 omits the WXML dashed photo box, to match the shot.
    - Not reproduced: theme 外观 skins, radar mini-map, chapter text effects, live map, canvas star dust, the pack tear/burst animation.
    - theme-picker.js still pushes the dropped `intro` state; it falls back to normal.
- poi-challenge /pages/play/poi-challenge/index — F200 — missing-param→F200, error, offline, unconfigured, closed. Rejection states (wrong, too-far-block, offline-poi, node-offline, no-location, photo-*) now settle inside the photo/quiz step. pending → toast; too-far → 还差 230 米 · 导航 pill; photo/quiz/done/repeat/loading kept.
  - Removed: the signed-out page; the bar-style error layouts.
  - Gap: photo/quiz/done still use the shared kits.js look rather than cy-playkit-qa / cy-medal-screen.

## Not covered
- Every page assigned to this lane is done. Pages without an older shot were out of scope, as were the ROAM, CLUB and MINE lane pages.
