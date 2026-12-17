# AUDIT-G2 — play, roam, journey, tools

Lane G2, branch `proto/audit-g2b`, 2026-12-17. Source: `~/chengyin-promo/chengyinhub-xcx/`. Prototype edits are under `proto/` only. Preview `http://127.0.0.1:8821`, simulator `B9EDBC65-4D27-40CB-9521-A41ED05EAE35`.

`pages/play/index` was already split across `play-session`, `play-kit`, `fe-play`, `play-arrive`, `play-scan`, `play-proof`, `play-lead`, and `play-sensor`. Turn-by-turn stays in `proto/pages/gameplay/nav-turn.js` and was not edited. `pages/play/circle/index` is a live redirect into free explore; the dead circle screen behind that redirect was not rebuilt. Christmas pages exist in the prototype and are not in `app.json` `subpackageJourney`.

## Coverage

| mini-program page | prototype page id | state / pop-up / operation | was | now |
|---|---|---|---|---|
| pages/play/index | play-session, play-kit, fe-play, play-arrive, play-scan, play-proof | route play, kits, arrive, scan, photo proof, empty kinds signup / auth / error / missing / needPass | covered | covered |
| pages/play/index | play-session | lead bar 本场已结束 · 你完成了 3/8 站; 到场 4/6 人 · 第一章; 队长带领中 · 工具在更多; 队长带队中; 网络状态暂未刷新 · 点击重试 | missing | covered |
| pages/play/index | play-session | coupon 已放入卡券包 / 到店有礼 · 点击查看 | missing | covered |
| pages/play/index | play-session `board-empty` | sheet 同行者榜 / 这一场还没人上榜，你走一关就是第一名 | missing | covered |
| pages/play/index | play-session `clues-empty` | sheet 线索册 / 暂无线索，推进剧情后线索会沉淀在这里 | missing | covered |
| pages/play/index | play-session `team-consent` | sheet 同场路线 / 让同场队伍看到我的路线 | missing | covered |
| pages/play/index | play-session | 三十秒留白仪式; 将手机正面朝下静置 30 秒，听听此刻的街道; 静默凝视中…; 此刻已被轻轻接住，继续回到故事; 先收起 | missing | covered |
| pages/play/index | play-session `chapter-video` | 跳过视频 / 开声音 (toast 已开声音) | missing | covered |
| pages/play/index | nav-turn | map turn-by-turn | another agent | not edited |
| pages/play/merchant/index | play-merchant | arrive, photo, code, consent, receipt-unknown, supply-exited, empty, rate sheet | covered | covered |
| pages/play/circle/index | play-circle | missing param 探索链接不完整; loading 正在准备自由探索; redirect into free play | covered | covered |
| pages/play/poi-challenge/index | poi-challenge | photo, quiz, done, repeat, too-far pill 还差 230 米, loading, error, missing param, offline, signed-out | covered | covered |
| pages/play/poi-challenge/index | poi-challenge | 离据点太远，请到店后再完成; 据点未开放或已下线; 节点未上线; 缺少定位; 结果还没确认，请稍后重试; photo rejects 请上传拍照打卡照片 / 照片地址不合法，请重新上传 / 照片未上传成功或不属于当前账号，请重新拍摄上传 / 照片校验暂不可用，请稍后重试 | missing | covered |
| pages/play/poi-challenge/index | poi-challenge `unconfigured` | 这个地点还没有配置挑战 / 返回地图 | missing | covered |
| pages/play/poi-challenge/index | poi-challenge `wrong` | quiz plus 答案不正确 | missing | covered |
| pages/playkit/index/index | playkit-holder | page did not exist; mis-entry 页面不存在 / 返回 | missing | covered |
| subpackageRoam/history/index | roam-history | history list and empty / error shells | covered | covered |
| subpackageRoam/citynode-code/index | citynode-code | code, signed-out, error | covered | covered |
| subpackageRoam/official-routes/index | official-routes | list | covered | covered |
| subpackageRoam/official-route/index | official-route | route detail | covered | covered |
| subpackageRoam/poi-detail/index | poi-detail | detail, completed, review sheet | covered | covered |
| subpackageRoam/poi-detail/index | poi-detail `review-fail` | 先点星星打个分; 写一句游玩感受; 评价没有发出去，请重试; success toast 评价已发布 | partial (toast 评价已提交) | covered |
| subpackageRoam/session/index | roam-record | record, replay, share card happy path; error 这次漫游无法打开 | covered | covered |
| subpackageRoam/session/index | roam-record | 这条足迹无法打开; 正在生成足迹卡; 这次没有记录到轨迹; 当前可见范围为仅自己…; 足迹链接没生成…; 保存失败，请重试 / 重试保存; 足迹卡还没生成，请重试 / 重新生成 | missing | covered |
| subpackageRoam/session/index | roam-record `share-denied` | dialog 需要相册权限 / 在设置里允许保存到相册，返回后点“重试保存”。 / 去设置 | missing | covered |
| subpackageRoam/nearby/index | roam-nearby | map, teams, empty / error / denied / no-permission, range and style sheets | covered | covered |
| subpackageRoam/nearby/index | roam-nearby | 申请加入 opens a note (max 200) then toast 已申请加入，等队长同意; 举报队伍 | partial (instant toast) | covered |
| subpackageRoam/nearby/index | roam-nearby `leader` / `leader-empty` | 我的队伍 · 外滩夜行 周五场; 申请加入(n); 暂无申请; 拒绝这条申请？ / 拒绝后对方不能再申请加入这支队伍。此操作不可撤销。 / 拒绝申请; 同意 → 已同意 | missing | covered |
| subpackageRoam/citystamp/index | city-stamp | mail, print, scratch | covered | covered |
| subpackageRoam/citystamp/index | city-stamp | 图没传上去，回去重试一次; 没存上，回去重试一次; 换的时候断了，回去重试一次; 这张没有图可存; 先刮开 TA 留的那句 | missing | covered |
| subpackageRoam/citystamp/index | city-stamp `album-denied` | dialog 需要相册权限 / 在设置里允许保存到相册后再存一次。 / 去设置 | missing | covered |
| subpackageRoam/my-teams/index | my-teams | list, nearby, empty, error, signed-out, 加入码, 撤回申请, 申请加入; nearby empty 附近暂时没有在招募的队伍 | covered | covered |
| subpackageRoam/my-teams/index | my-teams `session-empty` | 本场暂无招募中的队伍 | missing | covered |
| subpackageJourney/pages/report/index | journey-report | report | covered | covered |
| subpackageJourney/pages/report/index | journey-report | memory sheet loading / 这一局还没有回忆 / 回忆暂未加载 | missing | covered |
| subpackageJourney/pages/landing/index | journey-landing | 领取礼物 / 领取同行席位; signed-out 登录后领取同行席位 | covered | covered |
| subpackageJourney/pages/landing/index | journey-landing | 登录后领取礼物; 结果还没确认，请稍后查询 / 查询领取结果; 领取失败 / 自己购买; 报名 已关闭 | missing | covered |
| subpackageJourney/pages/seats/index | journey-seats | seats, invite, transfer validation 请填写称呼 / 手机号格式不对 | covered | covered |
| subpackageJourney/pages/seats/index | journey-seats | 结果还没确认，请稍后查询; 邀请失败; 撤销失败; transfer 结果还没确认，请再点一次 | missing | covered |
| subpackageJourney/pages/promo/index | journey-promo | promo | covered | covered |
| subpackageJourney/pages/settle/index | journey-settle | steps, rank, rate, rated, share, loading, missing param, signed-out, not-ended, error | covered | covered |
| subpackageJourney/pages/settle/index | journey-settle | tags 故事好 / 地点选得好 / 谜题有意思 / 路太远 / 提示不够 / 太难了; dims 故事氛围 / 互动玩法 / 路线实景; 先选星级; 写一句再提交 | partial | covered |
| subpackageJourney/pages/settle/index | journey-settle `rate-failed` / `rate-blocked` / `rate-denied` | 网络异常，星级和文字已保留，请重试; 这一局暂时不能评价; 评价暂时无法提交; kept line 钟楼亮灯那一站最好 | missing | covered |
| subpackageJourney/pages/settle/index | journey-settle `poster-fail` / `poster-wait` | 保存失败，请重试; 海报生成中，请稍候 | missing | covered |
| subpackagePass/reveal/index | pass-reveal | reveal | covered | covered |
| subpackageP3/pages/growthcenter/index/index | growth | growth center; rank error is not drawn in the mini-program wxml | covered | covered (rank error not added) |
| subpackageP3/pages/growthcenter/leaderboard/index | leaderboard | 周榜 / 总榜, 积分榜 / 成长榜, loading, no-permission 当前内容无法查看 | covered | covered |
| subpackageP3/pages/growthcenter/leaderboard/index | leaderboard | empty 完成一次城市探索即可累计积分 / EXP; error 排行榜加载失败 / 重新加载; 网络异常，请检查连接后重试; 排行榜加载没有完成，请重试 | partial | covered |
| subpackageP3/pages/stamp-camera/index/index | p3-stamp-camera | camera, shot, saving, 没有存进去, 相机没有打开 | covered | covered |
| subpackageP3/pages/stamp-camera/index/index | p3-stamp-camera | 相机没能启动; 暂时未能存入 / 暂时无法安全保存，请稍后重试; 入册结果待确认 / 保存结果待确认，请重试; 请先确认上次入册结果; 拍摄失败 | missing | covered |
| subpackageP3/pages/stamp-album/index/index | p3-stamp-album | album | covered | covered |
| subpackageP3/pages/badge-wall/index/index | p3-badge-wall, badges | wall | covered | covered |
| subpackageP3/pages/badge-3d/index | p3-badge-3d, badge-3d | badge | covered | covered |
| subpackageP3/pages/object-cards/index/index | p3-object-cards | grid, rename 名字不能为空 | covered | covered |
| subpackageP3/pages/object-cards/index/index | p3-object-cards | 这一类没读到，再点一次试试; 改名没成功，请稍后重试; 网络异常，请重试 | missing | covered |
| subpackageTools/monthly-recap/index | tools-monthly-recap | recap | covered | covered |
| subpackageTools/monthly-recap/index | tools-monthly-recap | footnote 仅权威完成路线会话、主题首次通关、已结算漫游地点与本人有效城市签；不从报名或客户端进度推测完成 | missing | covered |
| subpackageTools/exploration-goals/index | tools-goals | goals | covered | covered |
| subpackageTools/anniversary/index | tools-anniversary | anniversary | covered | covered |
| subpackageTools/exploration-export/index | tools-export | prepare, reading, ready, no records, error, signed-out | covered | covered |
| subpackageTools/exploration-export/index | tools-export `stale` / `incomplete` | 来源已变化，已有部分不完整，请重新准备; 导出未完成，请继续读取所有分块; 继续读取; share sheet 分享完整文件 / 保存完整文件 | missing | covered |

## Not done, and why

- `proto/pages/gameplay/nav-turn.js` — another agent is adding map turn-by-turn. Not edited.
- `pages/play/circle/index` — the page redirects. The prototype already shows the incomplete link, the loading line 正在准备自由探索, and the handoff into free play. The unused screen behind the redirect was not rebuilt.
- `subpackageJourney` Christmas routes — present in the prototype, absent from `app.json`. Not treated as G2 pages.
- Growth-center rank `errorMsg` — the growth wxml only draws the loading skeleton. The leaderboard page is where the errors render, and that page was filled.
- Play corridor cue, night warning, and the play privacy gate — the visible strings are data-bound or were not a fixed source string. Not invented.

## Limits left on purpose

- Nearby `leader` paints the application list in the map dock (我的队伍 · 外滩夜行 周五场, 申请加入(1), 拒绝 / 同意). The same copy is also a sheet. On the phone frame the dock is what stayed on screen.
- 申请加入 used to toast immediately. It now opens the note field first, then the same toast 已申请加入，等队长同意.
- Settle rate failures use the roam message banner above 这一局怎么样？. A hint line under the field did not paint above the sticky 提交 bar.
- Export 保存到手机 now toasts 已保存到手机. The ready 分享 button opens 分享完整文件.
- The too-far pill on poi-challenge still says 还差 230 米 and still calls the existing `tn-open` hook.
- `proto/i18n.js` was re-dumped with `ensure_ascii=False`. 103 new keys were merged. No existing key was overwritten and none were dropped. Phrases that were already in the dictionary were left as they were.
- A state in the hash applies on a full document load. Changing only the hash after load does not apply `?state=`. `?sheet=` is read from the query string, not from the hash.

## Verify

`node` `vm.Script` compiled the edited page modules, including `playkit-holder.js`. `python3 build_manifest.py` reported 115 page modules.

Simulator spot-checks (phone frame, unique `v=` so the document reloads): `playkit-holder` shows 页面不存在 / 返回; `tools-export?state=stale` shows 来源已变化，已有部分不完整，请重新准备; `p3-stamp-camera?state=pending` shows 入册结果待确认 / 保存结果待确认，请重试; `roam-record?state=share-denied` shows 需要相册权限 over 本次漫游; `journey-settle?state=rate-failed` shows 网络异常，星级和文字已保留，请重试, four stars, and 钟楼亮灯那一站最好; `roam-nearby?state=leader` shows 我的队伍 · 外滩夜行 周五场, 申请加入(1), 小北, 拒绝, and 同意.
