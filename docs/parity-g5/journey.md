# G5-journey: journey / roam / team rows of the game delta

Branch `parity/g5-journey`, based on `origin/parity/g1-integration`. Specs: `docs/parity-g3/mp-delta.md` (FOR G4 table +
"Also for G4" list) and `docs/parity-g3/content-render.md` item 9. Mini-program truth: `XXsocietyee/chengyin`
`origin/feature/wave2-integrated-1130` (S8 from `origin/fix/1130-ui-b`, the named fix branch). Chinese copy is verbatim
and lives in `Resources/ParityG5Journey.xcstrings` (`tools/add_parity_g5_journey_localizations.py`, `G5J` helper).

| row | MP evidence | app change | status | commit |
|---|---|---|---|---|
| Settle: finish-medal hero | settle/index.wxml:18, index.js:129-224 (`_resolveHeroMedal`, `_fillTopicName`), journey-view.js:94-96 | `Core/PostGameReport.swift` decodes `finishMedalImg`/`finishMedalName`/`endingQuote` (+ `medalImg`/`medalName`/`quote` aliases, https only). `JourneyReport` carries them; the one `/api/topic/info-to-user` read also fills a missing medal image/name (report wins). The hero shows the loaded medal image; no image or a failed load keeps the seal (MP trophy fallback) | DONE | 38a46fc7d |
| Settle: endingQuote + exhibits | share-card.js `cardLines` (quote collapsed, 44 chars); exhibits = content-render 9c SAME | quote drawn on the ticket poster (`PostGameRunReport.shareQuote`); exhibits already SAME (`JourneyNarrativeView`), no change | DONE | 38a46fc7d |
| Settle: 3-dimension ratings + spoiler + encoded contents | settle/index.js:26-35, 254-315; wxml:64-80 | Core `JourneySettleReview` (`pickStar` fills only unrated dims, `pickDim`, `contents` = `[剧透] [氛围s/玩法p/实景r] tags。text` sliced to 500). Rate step: 故事氛围 / 互动玩法 / 路线实景 rows of 5 numbered dots (a11y `{label} {n} 分`), spoiler checkbox `含剧透内容（标记 [剧透] 折叠防误看）` (a11y `包含剧透，自动折叠保护他人`). `POST /api/comment/add` unchanged | DONE | 38a46fc7d |
| Settle: ticket-poster thumbnail | wxml:33-36 `st-ticket-mini` | once the poster is rendered (after the medal read settles, 5 s cap) the overview shows its thumbnail, caption `点击放大 / 保存纪念票根`, a11y `查看并保存纪念票根海报`, tap → share step | DONE | 38a46fc7d |
| Settle: 5 秒评价与分享 footer + links; step order | wxml footer; index.js `STEPS = overview, rate, share, rank` | steps reordered to overview → rate → share → rank. Overview: primary `5 秒评价与分享` → rate, links `看排行榜` / `完成`. Rank: primary `评价与分享`, link `完成` | DONE | 38a46fc7d |
| Settle: save memorial poster + album permission | wxml:94-96; index.js `saveSharePoster` / `_savePosterPath` | `JourneySettlePosterSaver` (add-only Photos writer shared with roam): `保存纪念海报` / `正在保存…`; no image yet → `海报生成中，请稍候`; `已保存到相册` / `保存失败，请重试`; denied → alert `需要相册权限` + body, `去设置` / `暂不`; back from Settings with access on saves the same poster | DONE | 38a46fc7d |
| Settle: cinema-ticket share poster style | share-card.js `C`, `SIZES`, `draw` (t = 1) | `JourneyShareCard` redrawn natively: palette tokens in `App/DesignSystem/CYCinemaTicket.swift`, theatre top light, gold dashed route with end dots, medal ring or gold seal with check, stub arc, gold frame, perforation + notches, logo tile, badge (medal name ≤16 or 已通关 / result), title ≤24 (2 lines), “quote”, `节点 · 分 · 第 N 名` (rank only with its basis), gold 城瘾. Post 360×450, story 270×480; type pinned (`.large` / `.xSmall`) because it is an exported canvas | DONE | 38a46fc7d |
| Enamel 3D medal style | content-render 9d; MP play/index.js:5296 `medalStyle: n.medalStyle \|\| 'glow'` | `PlayNodeExtras.medalStyle` (empty → `glow`) + `medalIsEnamel`. Showroom already SAME; the MP in-play popup does not branch on style yet, so no view change | DONE | 57c1b57f5 |
| Seats: one invite token per empty seat | seats/index.js:207-275 (`_freeSeatsRemain`, `_dropSharedInvite`, `onShareAppMessage`) | invite sheet shares through `JourneyCompletingShareSheet` (UIActivityViewController completion). A completed share with `canInvite && openCount > 0` drops the held token and requests the next seat's invitation; with no free seat the INVITED seat keeps its token. A cancelled share keeps the unused token | DONE | 8a006800d |
| Seats: reload on show | seats/index.js:27-46 (`_deferShowRefresh`, `onShow` → `load` + `_loadMe`) | host loads on first appear, `reloadOnShow()` on re-appear and on return from background; the buyer's profile is re-read too | DONE | 8a006800d |
| Roam S2 monthly-recap week bars | 6b0b4bbb | `RoamMonthlyRecapCoordinator.weeks`: counted across pages, deduped by id, reset on a first-page read, shown once `hasMore == false`; `RoamRecapWeek.bars/slot`; view reads `model.weeks` | DONE | 12d747849 |
| Roam S4 live track simplification | 72d72eb7, utils/roam-track-simplify.js `limitTrack` (180, 8 m) | `RoamLiveTrackBudget.limit` (reuses `TeamWalkedTrail.simplify`) replaces drop-oldest-after-2000 | DONE | 3c7600b5a |
| Roam S9 official-tasks summary | f5e68c10 B5 | `RoamOfficialTasksView`: summary section only with visible rows | DONE | f0681e548 |
| S10 我的参与 completed rows | f5e68c10 B7 | `PlayerJourneyViews`: completed row without dates hides the date line; completed row shows the chip only for 已核销 | DONE | 02d0e4b8a |
| Team member count | ec6bda99 `pages/team/utils/member-count.wxs` | `memberCountText` → `String?`: both → `a / b`, one → that number, neither → nil and the 当前成员 cell is hidden; literal 0 kept (negative = unknown). `detailPhase` keeps its old rule. Tests + contract check updated | DONE | 3a03059c5 |
| S8 POI challenge retryable | fix/1130-ui-b poi-challenge/index.js:51-79, wxml:8 | `ChallengePOICoordinator.retryable` + `applyLoadError(_:retryable:)`; `ChallengePOIRules.loadRetryable` (401/403/404 HTTP or business, `unauthorized` → false). Not retryable: missing place, another node on a 200 (`地点暂时打不开`), 暂未开放, not configured. Error state: 重试 only when retryable, else 返回地图 is the primary | DONE | 8a09e9869 |

## Notes

- Tests added: `Tests/CoreTests/G5JourneySettleTests.swift`, `G5RoamLiveTrackBudgetTests.swift`, `G5ChallengePOIRetryableTests.swift`,
  a week-bar flow test in `RoamMonthlyRecapRestoredFlowTests.swift`, `Tests/AppUnitTests/G5JourneyProjectionTests.swift`;
  updated `TeamPagePresentationTests.swift` and `Tests/ContractChecks/test_team_invitation_detail_navigation.py` for the
  ec6bda99 rule.
- Checks run here: `tools/check_scaffold.py`, typography / design / a11y lints PASS; the 22 contract checks touching these
  files pass except three that fail identically on the base (PlayerGapViews pasteboard, OwnerDecisionGuardTests line
  citation, an import-path issue that passes when run from `Tests/ContractChecks`). No Swift toolchain here: nothing was
  compiled or run on a simulator.
- Not ported (no app counterpart): the MP `onShareTimeline` title `{topic} · 城瘾探索纪念` (iOS has no timeline share) and
  the seats page's top-right menu share of the topic page while no token is held (the app shares only from the invite
  sheet, which shows 准备中 / the error until a token arrives).
- No edits to App/PlayExperienceView*, App/PlayHUD*, App/PlayInPlayTools*, the play story/narration files or App/Template*.

STATUS: DONE - all 16 journey/roam/team rows implemented to MP wave2 (settle medal/quote/ratings/poster/save, seats token, roam S2/S4/S9, S10, team count, S8, medalStyle); not compiled here
