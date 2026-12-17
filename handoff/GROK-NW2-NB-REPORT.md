# NB report — native wave 2

Branch `native/nw2-B`. Sources: `handoff/AUDIT-G2.md` and `handoff/GROK-GAME-NAV-REPORT.md` Round 2.
Native folders: `L03RoamLive`, `L04Passport`, `L05Journey`, `L19Games`, `L20Play`.
App target compiled with `xb.sh` (`wnB-app.log`: **BUILD SUCCEEDED**, no `(App|CheinUI|Core)…error:` lines). Not exercised on a simulator in this lane.

`CheinAppRoot` was not edited. Its `.games` case still passes only `city` for `xmas-hunt`, so a route into `play-nav` drops `tn`. `L19GamesRoot` keeps `tn` when it is handed in directly. Missing `proto/i18n.js` keys stay Chinese on both sides (`到达`, `跟随`, `然后前往`, `已开始`, `第 1 站`, `已拒绝申请`, `同场两个人，十九点半到外滩源`, `沿路线继续`, `登录后回到这里领取`, `已保存到手机`, `探索记录 · JSONL`, `2026年12月11日`). `proto/i18n.js` was not edited.

## Table

| page | states / pop-ups ported | not ported + why |
|---|---|---|
| `play-session` | Lead banners (`lead-ended`, `lead`, `lead-follow`, `lead-retry`), coupon banner (opens `coupon-wallet`), face-down ritual (`face-down`, `face-down-on`, `face-down-done`), `chapter-video` (跳过, 开声音 toasts 已开声音), sheets `board-empty`, `clues-empty` (背包 opens the existing bag), `team-consent`. Nav phases `nav`, `nav-arrive`, `nav-reroute`, `nav-weak`, `nav-paused`: dark turn sheet over the web game, plus the island (glyph, distance, street; pause / hint / open). Review state wins over web messages. | Story next-stop auto-open and 走去下一站 already live in `proto/games/world/index.html`. Not duplicated. Corridor cue, night warning, and the play privacy gate stay data-bound; no invented strings. The web game stays the page. |
| `orienteering` | Same five `nav-*` phases: turn sheet over the theme world, island uses the checkpoint preset (永嘉路路牌). Bare `paused` stays the existing game pause, not navigation. | No second full-screen map. |
| `play-nav` | New page. States `navigating`, `arrive`, `reroute`, `weak`, `paused`. Full-bleed dark map plus the same sheet and island. Arrival keeps 到达 in Chinese, white 开始这一关, 结束导航. Scrim ends navigation. | From the app route, `tn` is dropped, so poi → `play-nav` shows the story preset (永嘉路红砖街角) rather than the shop preset. `CheinAppRoot` is outside this lane. |
| `monopoly` | Catalog states `nav`, `nav-arrive`, `nav-reroute`, `nav-weak`, `nav-paused`. The board receives `?nav=` and a document-start `replaceState`, so the in-board sheet is the HTML one. Island shows the shop maneuver. | No second native sheet. The HTML game does not list these states; they exist so review can pass the phase. |
| `city-fog` | — | Round 2: no turn sheet, no 开始导航, no island. Existing distance pill (`P.play.active`) left in place. |
| `roam-session` | Catalog states `nav`, `nav-arrive`, `nav-reroute`, `nav-weak`, `nav-paused`. Each renders the existing fog session (`normal`). | No turn sheet and no 开始导航. Same map as the fog session. Distance pill unchanged. |
| `poi-detail` | `review-fail`: completed page plus 评价没有发出去，请重试. Success toast is 评价已发布. A submit from that state toasts the same line and leaves the sheet open. | — |
| `roam-nearby` | `leader` and `leader-empty` in the existing dock: 我的队伍 · 外滩夜行 周五场, 申请加入(n), 暂无申请, decline confirm then 已拒绝申请, agree then 已同意. 申请加入 opens a 200-character note, then 已申请加入，等队长同意. A ticket-required team still toasts at once. | The prototype's auto-opened leader sheet is the dock itself. A second 举报队伍 was not added; the team sheet already has 更多. |
| `roam-record` | `share-open-error` replaces the page (这条足迹无法打开). `share-drawing`, `share-no-track`, `share-private`, `share-nolink`, `share-fail`, `share-unmade` keep the record and open the share card. `share-denied` is the album-permission dialog (去设置). Retry actions busy, then toast. | — |
| `city-stamp` | `album-denied` dialog. `mail-fail` banners the note. `save-miss` and `exchange-fail` banner the slip. `print-noimg` toasts 这张没有图可存. `print-guard` toasts 先刮开 TA 留的那句. | — |
| `tools-monthly-recap` | Footnote on the normal body: 仅权威完成路线会话、主题首次通关、已结算漫游地点与本人有效城市签；不从报名或客户端进度推测完成. | No new state. The footnote is the audit addition. |
| `tools-export` | `stale`: prepare plus 来源已变化，已有部分不完整，请重新准备. `incomplete`: 64/128 reading, 导出未完成，请继续读取所有分块, 继续读取 returns to reading. Ready share uses 分享完整文件 / 保存完整文件. Live ready export still shares the prepared temp file. | No new file write. |
| `journey-report` | `memory-loading`, `memory-empty`, `memory-fail` keep the report and open the memory sheet. Retry goes busy, then `normal`. | — |
| `journey-landing` | `gift-signed-out` (登录后领取礼物; detail stays 登录后回到这里领取 in both languages), `pending` (结果还没确认，请稍后查询), `claim-fail`, `closed` (报名已关闭). | — |
| `journey-seats` | Lobby banners `invite-unknown`, `invite-fail`, `revoke-fail`. `transfer-pending` opens the transfer sheet prefilled 小北 / 13800138000 and 结果还没确认，请再点一次. Existing 请填写称呼 and 手机号格式不对 toasts unchanged. | — |
| `journey-settle` | Rate chips 故事好 / 地点选得好 / 谜题有意思 / 路太远 / 提示不够 / 太难了 and dims 故事氛围 / 互动玩法 / 路线实景. Submit says 先选星级 and 写一句再提交. `rate-failed` and `rate-denied` keep 钟楼亮灯那一站最好. `rate-blocked` banners 这一局暂时不能评价 and does not pre-pick stars. `poster-fail` / `poster-wait` toast 保存失败，请重试 / 海报生成中，请稍候. | — |
| `p3-stamp-camera` | `save-blocked`, `cam-fail`, `cam-noset`, `pending`, `confirm-pending`, `shutter-fail`. `confirm-pending` toasts through the lane notice. 重拍 toasts instead of returning to `normal`. | — |
| `p3-object-cards` | `cat-failed` banners the pile (这一类没读到，再点一次试试). `rename-fail` and `rename-net` open the existing rename sheet. 名字不能为空 unchanged. | — |
| `poi-challenge` | Block states on the existing failure box: `too-far-block`, `offline-poi`, `node-offline`, `no-location`, `pending`, `photo-missing`, `photo-addr`, `photo-account`, `photo-check`, each with 返回地图. `unconfigured` is the empty warn 这个地点还没有配置挑战 (live `enter()` is unchanged). `wrong` is the quiz plus 答案不正确. The too-far pill's 开始导航 opens `play-nav` when the route exists, otherwise the old Maps path. | See `play-nav`: the app route drops `tn`, so the opened nav may show the story preset. |
| `playkit-holder` | New page, state `normal`: 页面不存在 and 返回. Not registered as a hosted live entry (`L20Play.entry` stays nil). | — |
| `play-kit`, `fe-play`, `play-arrive`, `play-scan`, `play-proof`, `play-merchant` | Already covered in the audit. No new states. | — |
| `play-circle` | Already covered: incomplete link, loading 正在准备自由探索, handoff into free play. | The redirect screen was not rebuilt. |
| `roam-history`, `citynode-code`, `official-routes`, `official-route`, `journey-promo`, `p3-stamp-album`, `p3-badge-wall`, `badges`, `p3-badge-3d`, `badge-3d`, `tools-goals`, `tools-anniversary` | Already covered. No audit delta. | — |
| `my-teams` `session-empty` | — | L10Teams, lane NC. Catalog has no `session-empty`. Nearby empty copy in the prototype is 本场暂无招募中的队伍. |
| `growth`, `leaderboard` | — | L16Growth, lane NC. Growth rank error was intentionally not added in the HTML (the wxml only draws a skeleton). Leaderboard empty / error copy belongs to NC. |
| `pass-reveal` | — | L12Passes, lane NC. Audit `now` is covered with no new states. |
| Christmas journey pages | — | Present in the prototype, absent from the mini-program `app.json`. G2 did not treat them as G2 pages. Not invented. |

G6 (merchant / coop) is report-only and was skipped. Club role pages were already ported by N2.
