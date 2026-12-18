# NW2 lane NA — audit port report

Checkout `/Volumes/iOS_Dev_Drive/chein-build/wnA`, branch `native/nw2-A`.
Audits: `AUDIT-G1`, `AUDIT-G3`. G6 skipped. Build: `xb.sh` → `BUILD SUCCEEDED` (`wnA-app.log`).

`activity-detail` and `official-detail` stay registered on L11, and `video-bounty` stays on L16. This lane only added states and controls on those pages. New pages `official-inbox`, `official-mine`, and `official-organizer` are L02 pages, listed in `L02Live.nativePages`, `CheinSessionPage.nativeWhenLive`, and the L02 contract id list. No new live providers.

English for phrases missing from `proto/i18n.js` is a direct translation, called out below. `CheinDesign` was not edited.

| page | states / pop-ups ported | not ported, and why |
|---|---|---|
| home | `privacy` consent card (同意并继续 / 暂不同意). `locate` overlay under the hero: 暂不定位 toasts 已使用默认城市： plus the city; 同意定位 toasts 已定位到上海市. | `已使用默认城市` is missing as a bare i18n key. English is “Using default city:” plus the city name. |
| home-feed | Already covered. No new state. | — |
| scan-entry | Already covered. | — |
| template | Merchant notes, 岗位权限没加载出来 retry, 发布信息没加载出来 retry, publish-not-ready toast, merchant-locked banner. Bell opens `im-list`. Locked 发布 toasts 当前身份不能发布项目. | Dock plus still opens the existing player publish menu. |
| clubs | Signed-out title 登录后查看我的俱乐部. Prototype error title 俱乐部列表加载失败. `denied` lock box, no tabs. `refreshing` banner. `merchant` / `merchant-city` / `merchant-empty`. Create row hidden on merchant panes. | Merchant panes reuse the nearby cards. `merchant-empty` is 本城还没有俱乐部 with no CTA. Catalog merchant states render only when no live provider is registered. |
| post-feed | Store card 上海通票 / 5 个主题 / ¥99.00 / 获取通票 on the loaded feed (`normal` and `refreshing`). | Card is not drawn above loading, error, or empty. Empty still has the compose row. |
| club-mine, me | Already covered. No new state. | — |
| roam | `no-permission` full box (去设置). `denied` title-only lock. `recover` banner 上次漫游需要确认 / 确认漫游记录. `passport-error` selects the passport tab: 漫游护照读取失败 / 重试. | Passport subtitle stays the existing 网络开小差了，再试一次. |
| play-hub | Already covered. | Turn-by-turn is NB / G2. |
| square, post-detail, search, search-results, search-map | Already covered. No new state. | — |
| topic-detail, topic-merchant-info, topic-merchant-apply, topic-pricing, topic-pricing-partner, template-detail, topic-preview, topic-template-detail | Already covered. No new state. | — |
| topic catalog (`pages/topic/catalog`) | — | Not added. The HTML row is a retired redirect (城市合集已下线). |
| checkout | Already covered. | — |
| activity-list | Cards open `official-detail`. 我发布的 → `official-mine`. 邀约 → `official-inbox`. `denied` lock 当前身份不能查看这些活动 plus 重试. | — |
| activity-detail | `no-tickets` 暂无票种. `review-failed` banner, 重试 opens the existing review sheet. `cancel-blocked` form 暂不能取消这场活动 / 重新检查. | Page stays in L11. |
| official-detail | Shells: `missing` 链接已失效, `unavailable` 活动内容不可用, `network` 网络没连上, `data` 活动内容没加载成功, `error` retry. `refreshing` banner. Locked CTAs: 活动已下线 / 活动待结算 / 活动已暂停 / 参与资格已失效 / 报名即将开放 / 已报名 · 待开始. Policy checkbox; unchecked signup toasts 请先勾选安全须知. Recovery card (复制请求号 / 查询原请求 / 按原输入重试 / 终止尚未执行的请求). Collective progress, organizer paragraph → `official-organizer`, blocked line, topic-miss line, theme → topic-detail, explore calls the roam tab. | Unsupported mission stays the existing toast. Share and the bottom bar hide on shell states. Page stays in L11. |
| official-inbox | New page. `loading` / `error` 邀约加载失败 / `empty` 暂无待处理的活动职责 / `signed-out` / `refreshing` 正在同步最新邀约… / `submitting` / `action-error`. Accept, decline, and withdraw dialogs. Organizer withdraw toasts 主办需先完成转交才能退出. | Busy label is the shared 正在提交，请稍候, not a per-action 正在拒绝 / 正在接受 / 正在退出. Quota line 承接名额 2 and the invite summaries stay Chinese (no i18n key). |
| official-mine | New page. Events and casts, delivery line, empty 还没发过活动 / 还没发过通知, `no-permission`, `error`, `refreshing`, recover dialog 安全恢复原投递 (确定 re-reads, no success toast), failure 这次恢复没有完成, stats 正在读取复盘… then 站内触达 128 人 · 点击 40 人. | — |
| official-organizer | New page. Publish / pause / resume confirms. Success titles 活动已发布 / 活动已暂停 / 活动已恢复 and 已按平台最新记录刷新. Pause form. `form-error` 还不能提交. `blocked` 缺少任务. `denied`, `missing`, `account`, `loading` 正在确认主办身份, `error`, `unknown`, `recovery`. 扫描候选码 opens the privacy sheet. 核验到场签到 toasts 请使用完整的本场签到码，不是号码布或核销码. | `?sheet=privacy` does not open the sheet on boot; the button does. Loading copy is the prototype sentence. |
| publish-topic | Result cards: `published-ok`, `published-fe`, `merchant-ok`, `publish-unknown`, `save-unknown`, `save-kept`, `draft-recheck`, `draft-fail`, `rejected-unsaved`, `saved-cloud`. Dialogs: `draft-conflict`, `resume-unknown`, `exit-blocked`, `resave` (外滩信号塔 banner), `remap`, `onsale`, `publish-warn` 第2站没有玩法, `copy-notice`. `staging` tray 待编排 / 老照片 / 未入章. Failed banner 这次还没有发布出去. | Runtime editors not cloned: survival, zero-hp, structure, look advanced, d20, story-rule, reward-selector, coupon abandon-create, topic-state-keys. Look 「高级」 and clues stay the existing toast / sheet. Move-to-pending confirm+undo, delete-role-becomes-paragraphs with 5s undo, non-empty text-block delete, and “clear draft also drops unplaced assets” stay inside that editor and were not reimplemented. |
| project-edit | Same overlay for `edit-published`, `edit-local`, `merchant-ok`, `publish-unknown`, `save-unknown`, `save-kept`, `rejected-unsaved`, `draft-conflict`, `resume-unknown`, `exit-blocked`, `resave`, `remap`, `copy-notice`, `staging`. | `onsale` and `publish-warn` stay on a new publish only. Same runtime-editor limit as publish-topic. |
| publish-map, publish-template | Already covered. No new state. | — |
| template-editor | Tool row: info dialog, then the existing 编辑 / 移除这个工具 sheet. | Voice tool stays the voice path. |
| publish-activity | `updated` result 活动已更新. `net-fail` wizard banner. `load-error` shell. `editing` abandon dialog (unpublished vs unsaved). Template sheet `tpl-loading` / `tpl-error` / `tpl-empty`. Collaborator sheet `collab-error` / `collab-empty` / `collab-more`. | — |
| publishkit | — | Not built. The mini-program page is an empty relaunch of home. |
| my-projects | `no-permission` lock, tabs hidden. `tpl-denied` on the templates tab. | — |
| info-guide | `tpl-error` / `tpl-empty` and `docs-error` / `docs-empty` can fail on one column. | — |
| info-detail | Unavailable and load-error titles. | — |
| earnings | `no-permission` lock. | — |
| income-detail | `no-permission`, `profit-denied`, `profit-error`, `profit-login`. `profit-empty` selects the profit filter. | — |
| earnings-analysis | Already covered (loading / empty / error / signed-out). | No permission branch. The mini-program has none, so none was added. |
| video-bounty | `invalid` 请填写视频链接. `submit-error` 结果待确认，请刷新. `appeal` sheet 说明理由; catalog confirm toasts 已提交申诉. Cancel dialog 取消投稿 / 取消后这条投稿不再参与悬赏; preview toast 已取消. | Other URL checks stay on the live checker. Page stays in L16. A catalog appeal does not write. |
| im-list | `merchant` strip 协作邀请, `invite-error` banner, `alert-on` / `alert-off` toggle, `alert-unsupported` banner (switch disabled). Invite sheet 接受 / 拒绝. | 预测待答 toasts 预测待答在主办工具里. That page is G6; no merchant page was added. |
| im-chat | 生成时记录 sheet: `review`, `review-loading`, `review-error` (审核记录没有加载 + 重试). Route picker `routes-loading` / `routes-error` 路线没有加载. | 审核记录暂时无法读取 and 审核记录与当前通知不一致 share the one `review-error` sheet. |
| L07Discord | — | No channel-row additions in G1 or G3. |

Direct English where `proto/i18n.js` has no key: 接下来去招商家承接节点、找俱乐部带团; 路线已进入你的项目列表; 这份主题的改动已经发布; 已发布提交时的版本，尚未保存的修改仍在本机; 已使用默认城市. `恢复` is JSON null, so the organizer action uses 恢复活动.
