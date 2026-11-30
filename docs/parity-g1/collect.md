# G1-collect parity — collections, growth and tools

Lane: `parity/g1-collect` (from `origin/ui/combined-r7`). Mini-program source of truth: `XXsocietyee/chengyin` `master`,
folder `chengyinhub-xcx/` (the checkout in this session; the app repo's `mp-source` branch was not needed).

Method: every MP page in scope was read (.wxml / .js / .json, .wxss for structure only) and compared with its app
counterpart. A copy sweep extracted every Chinese literal from the MP files in scope and looked for an exact match in
the app's String Catalogs and Swift sources; the misses were then checked by hand (most were internal error/log strings,
canvas metadata or a11y labels that SwiftUI covers natively). New and changed strings go through
`tools/add_parity_g1_collect_localizations.py` (idempotent; MP Chinese verbatim, English kept or added).

No Swift toolchain is available here: the changes are source-reviewed and checked with `tools/check_scaffold.py` and the
related `Tests/ContractChecks` scripts only. Nothing here is an Xcode build or simulator result.

## Inventory and status

| MP file | App file(s) | Gaps found | Fix | Status |
|---|---|---|---|---|
| `subpackageP3/pages/growthcenter/index/index` | `App/GrowthCenterView.swift`, `App/GrowthCenterComponents.swift` | 探索值 had no `EXP` unit (MP `growth-overview.js` stat unit); badge rows read `获得于 <date>` where the MP shows the day alone as `YYYY.MM.DD` (`unlockDate`); the 403 state's button read 重新加载 where the MP says 刷新 | Unit added (only beside a known value); `GrowthBadgeMomentRow.unlockDate` formats `YYYY.MM.DD`; page-level denied CTA → `growth.refresh` (刷新). Page string list `docs/release/ui-strings-…growthcenter-index-index.json` updated | DONE |
| `subpackageP3/pages/growthcenter/leaderboard/index` | `App/GrowthLeaderboardView.swift` | None found: 周榜/总榜, 积分榜/成长榜, podium, 我 tag, pinned 我 row, 这张榜还没有人上榜 + 完成一次城市探索即可累计{unit} + 去探索, 排行榜加载失败 / 当前内容无法查看 + 重新加载 all present | — | DONE |
| `subpackageP3/pages/badge-wall/index` | `App/ObjectBadgeViews.swift`, `App/ObjectBadgeWallParityViews.swift`, `App/CollectionAlbumViews.swift` | Wall itself matched (ring count, 已点亮 / 未解锁 groups, 还没有点亮勋章 + 去探索, partial / failure copy). The badge detail did not follow the MP `bw-sheet`: it showed 状态 / 系列 rows, a 我的收藏 card and a share button (none in the MP), titled 徽章详情, and always showed a condition row | Detail now follows the sheet: badge-name title; category pill (探索 / 创造 / 组织 / 连接 / 共创, 城市纪念章, 成就徽章) and statement / 城市节点点亮奖励 under the name; 获得时间 (未点亮 when locked); 如何点亮 / 获得条件 only when a condition exists; collection card and share removed. Contract hash in `test_object_badge_wall_layout.py` updated with a note | DONE |
| (badge-wall, standalone entry) | `ObjectBadgeWallView` pushed from Account / Play / POI | The MP badge-wall page always draws `album-head` (收集册 + 勋章 / 邮票 / 藏品). Entries that push the wall alone show the title 我的徽章 with no segment row; only the roam home opens `CollectionAlbumView` | New `App/SessionCollectionAlbumView.swift` builds the book (勋章 / 邮票 / 藏品 segments, stamp camera, badge `badgeCode` read-back) from the session. The three MP page links, the Account 收集册 piles and 藏品 row, and the POI 查看徽章墙 open it on their segment. A root-injected `collectionAlbumHost` makes the Account 我的徽章 row and the play 查看收藏 link do the same; fixtures without a session keep the reader-only wall | DONE |
| `subpackageP3/pages/badge-3d/index` | `App/ObjectBadgeWallParityViews.swift` (`ObjectBadgeShowroomView`) | Glow style loading line 正在准备发光徽章… missing; ready enamel/glow stages showed 拖动可旋转查看 where the MP shows no hint; app adds a 静态预览 / 3D 展台 toolbar toggle not in the MP | Glow loading key added; hint only for the pin (点一下转一圈，左右拖动) or under Reduce Motion (已减少动态效果). Toggle removed (the MP falls back on its own). The static fallback (`ObjectBadgeRoutePreview`) now follows the MP: 徽章 title, image, name (unless it is the 徽章 placeholder), subtitle, 静态预览; rarity / style rows removed | DONE |
| `subpackageP3/pages/object-cards/index` | `App/ObjectCardViews.swift`, `App/ObjectCardPileView.swift`, `App/ObjectCardsParityViews.swift` | Detail order/content differed: style label and image-source rows (not in the MP), one 信息 section holding 名称 / 分类 / 地点, title 物件详情 (MP: the card's name, else 藏品), 3D note read 图像正在生成中 (MP 3D 生成中). Category-switch failure read 切换分类失败… with a retry that reloaded the old category (MP: toast 这一类没读到，再点一次试试, keep the old category and pile) | Detail: name-titled; 名称 (rename) + 分类, then 物品信息 · 地点, then 3D 生成中; style/source rows removed. Filter failure uses the MP line and offers no in-place retry (first-read failure keeps 重试) | DONE |
| `subpackageP3/pages/stamp-camera/index` | `App/RoamStampCameraView.swift`, `App/NativeR2/FreeExplore/NativeStampCaptureView.swift`, `App/RoamStampFramingCamera.swift` | Camera error read 相机权限未开启… (it fires on a failed/unavailable camera, MP 相机没能启动); P3 save failures used the citystamp lines (图没传上去 / 没存上) instead of the stamp-camera ones | `media.stamp.cameraIssue` → 相机没能启动; P3 route (no caption) uses 照片上传失败，请重试 / 保存失败，请重试 in both camera views. Create/exchange writes stay behind their existing gates. `docs/release/ui-strings-…stamp-camera…json` synced | DONE |
| `subpackageP3/pages/stamp-album/index` | `App/RoamStampViews.swift`, `App/StampAlbumParityViews.swift` | None in copy or states (N 枚 header after load, 集邮册无法打开 · 重新载入, 还没有邮票 + 打开集邮相机, 正在读取下一页, continuation retry, camera toolbar item for the MP fab). The app also shows a 加载更多 row next to infinite scroll | — | DONE |
| `subpackageTools/monthly-recap/index` | `App/RoamPassportToolsViews.swift`, `App/RoamMonthlyRecapDetailView.swift` | Error fallback read 本月记录加载失败，请重试。 (MP 暂时没读到，请重试); the stat card carried a 分享这张卡片 button (no share in the MP); rows open a detail sheet (MP rows are not tappable) | Error copy fixed; ShareLink removed (the stat card stays). The page content and order now match. Still different: tapping a row opens a read-only detail sheet (`RoamMonthlyRecapDetailView`). Removing it would mean deleting 7 existing host tests in `RoamMonthlyRecapRestoredHostTests.swift` (session-lifetime, revocation and route hand-off), which this lane's rules forbid. Needs an owner decision | PARTIAL |
| `subpackageTools/exploration-goals/index` | `App/RoamPassportPrivateToolsViews.swift` | Pending retry read 重试 (MP 以原操作重试); list rows used the form unit 条不同路线 (MP row unit 条路线) | `roam.goals.retryOriginal` → 以原操作重试; new `roam.goals.rowUnit.routes` (条路线) for rows. Create/cancel writes unchanged | DONE |
| `subpackageTools/anniversary/index` | `App/RoamPassportToolsViews.swift` (`RoamAnniversaryView`) | None: date label, 换一天, N 年前, {time} 完成, 查看当前路线, 这一天还没有回忆, 读取更多 | — | DONE |
| `subpackageTools/exploration-export/index` | `App/RoamExplorationExportView.swift` | 保存到“文件” (MP 保存到手机); source-changed line differed (MP 来源已变化，已有部分不完整，请重新准备) | Both set to MP copy (English kept); `tools/build_roam_private_tools_localizations.py` updated so its `--check` still passes | DONE |
| `subpackagePass/reveal/index` | `App/PassMembershipViews.swift` (`PassRevealView`, `PassKeyFrames`) | None: key frames, timeline, 跳过, 通行证 / 赢取你的钥匙 / 持证期间…, paid copy (通行证 · 已开通, N 个主题，全部可玩, 到 {until}, 进入可玩主题库), merchant 商家账号没有通行证 | — | DONE |

## Checks run

- `python3 tools/check_scaffold.py` — PASS (structural only).
- `Tests/ContractChecks`: `test_growth_center_index_page_ready`, `test_growth_leaderboard_page_ready`, `test_profile_self_growth`,
  `test_growth_source_contract`, `test_roam_private_tools`, `test_object_badge_3d_preview`, `test_object_badge_wall_layout`,
  `test_object_badge_wall_page_state`, `test_cb224_stamp_camera_page_ready`, `test_cb225_stamp_album_index_page`,
  `test_accessibility_hardening_wave`, `test_design_system_component_contracts`, `test_native_app_compile_contracts` — OK.
- `python3 tools/build_roam_private_tools_localizations.py --check` — PASS.

Round 2 checks: `tools/check_scaffold.py` PASS after `tools/generate_project.py`; every contract check that names the touched entry files gives the same exit code as on the base (`test_merchant_project_workspace_entry` already fails on the base: unrelated workflow hash; `test_category_roam_registration` needs `-m` module import on both).

STATUS: PARTIAL - 12 of 13 rows DONE; only the monthly-recap row detail sheet remains, kept because removing it needs 7 existing host tests deleted (owner decision).
