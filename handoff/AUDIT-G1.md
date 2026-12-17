# AUDIT-G1 — home and discovery

Lane G1, branch `proto/audit-g1`, 2026-12-17. Source: `~/chengyin-promo/chengyinhub-xcx/`. Prototype edits are under `proto/` only. Preview `http://127.0.0.1:8810`, simulator `2337B386-AC5F-4417-B8B8-012A8DB888BD`.

`pages/topic/catalog/index` was not added. The mini-program page is a dead redirect: the wxml is the comment `F14c:城市合集已下线`, and `index.js` only redirects (`id` → topic, otherwise home). A fake catalog page would invent a retired screen.

Roam map, arrive, finish, camera, and share stay with G2. This lane only filled the roam root intro states.

## Coverage

| mini-program page | prototype page id | state / pop-up / operation | was | now |
|---|---|---|---|---|
| pages/index/index | home, home-feed, scan-entry | hero, feed, scan entry, loading / error / empty / offline / splash / promo | covered | covered |
| pages/index/index | home | privacy consent card: 隐私保护, 位置仅用于确定首页城市与漫游记录, 同意并继续 / 暂不同意 | missing | covered |
| pages/index/index | home → home-feed `locate` | 首页城市定位 overlay: 精确位置会发送给城瘾…, 暂不定位 / 同意定位 | covered (feed state existed; home had no way to open it) | covered (`home?state=locate`) |
| pages/template/index | template | shelf, empty / loading / error, dock plus 发布主题 / 发布玩法模板 / 导入游戏 | covered | covered (dock plus kept) |
| pages/template/index | template | merchant quick menu 自由探索 / 城市定向 / 互动; banners 岗位权限没加载出来，点此重试 and 发布信息没加载出来，点此重试; toast 发布信息尚未就绪，请稍后重试 and 当前身份不能发布项目; nav bell → im-list | missing | partial — see limits |
| pages/talent/list/index | clubs | list, 推荐 / 我加入的 / 附近 | covered | covered (segmented control kept; source is one list) |
| pages/talent/list/index | clubs | signed-out 登录后查看我的俱乐部; error 俱乐部列表加载失败; denied 当前身份不能查看俱乐部; empty 还没有俱乐部 + 创建俱乐部; refreshing 正在更新俱乐部 | partial (generic copy) | covered |
| pages/talent/list/index | clubs | merchant empty 本城还没有俱乐部 (no CTA); merchant city 同城范围暂未确认; create banner hidden for merchant and for an empty player list | missing | partial — merchant panes reuse the nearby cards |
| pages/talent/list/index | post-feed (live render in channel/threads.js) | compose, threads, signed-out 登录后查看帖文, error 动态加载失败, empty 还没有帖文, refreshing 正在更新帖文 | partial | partial — empty still offers 发帖; source empty has no CTA |
| pages/talent/list/index | post-feed | store card 上海通票 / 5 个主题 / ¥99.00 / 获取通票 | missing | partial — card is on the loaded feed, not above loading or error |
| pages/talent/list/index | club-mine | 我的 / 附近 club management | covered | covered |
| pages/member/index/index | me | profile, signed-out / loading / error / empty, 我的城瘾码 sheet | covered | covered |
| pages/roam/index | roam | map background, nearby, passport tab, loading / error / empty / signed-out | covered | covered |
| pages/roam/index | roam | no-permission 需要定位才能开始漫游 / 请开启定位后重试 / 去设置 | partial (banner only) | covered |
| pages/roam/index | roam | denied 当前内容无法查看 (title only); recover 上次漫游需要确认 / 确认漫游记录 | missing | covered |
| pages/roam/index | roam `passport-error` | 漫游护照读取失败; nearby list hidden | missing | partial — subtitle stays the pre-existing 网络开小差了，再试一次 |
| pages/roam/index | play-hub | three play-mode entries | covered | covered; turn-by-turn is G2 |
| pages/square/detail/index | square, post-detail | feed, detail, comments, gone / closed / unavailable, compose outcomes | covered | covered |
| pages/search2/index | search | history, categories, loading / error / no-history | covered | covered |
| pages/search2/result/index | search-results | results, empty, load-more error, club-denied | covered | covered |
| pages/searchmap/index | search-map | map results, empty, no-permission, offline | covered | covered |
| pages/topic/index/index | topic-detail | detail, route, sold-out, ended, offline, signed-out, missing param | covered | covered |
| pages/topic/merchantinfo/merchantinfo | topic-merchant-info | merchant view, signed-out, no-permission, done / closed / rejected | covered | covered |
| pages/topic/merchantapply/index | topic-merchant-apply | apply, submitting, success, review, not-merchant | covered | covered |
| pages/topic/pricing/index | topic-pricing | confirm price, submitting, saved, missing param | covered | covered |
| pages/topic/pricing/partner/index | topic-pricing-partner | partner, loading / error / missing param | covered | covered |
| pages/topic/catalog/index | — | redirect only (城市合集已下线) | missing | not added |
| pages/templatedetail/templatedetail | template-detail | play template, mine, off-shelf, rejected, signed-out | covered | covered |
| pages/templatedetail/topic-preview/index | topic-preview | preview, loading / error / missing param | covered | covered |
| pages/templatedetail/topic-detail/index | topic-template-detail | template detail, loading / error / missing param | covered | covered |
| pages/activity/detail/index | activity-detail | detail, tickets, owner, gate, joined / sold-out / ended / cancelled, review sheet | covered | covered |
| pages/activity/detail/index | activity-detail | 暂无票种; 暂不能取消这场活动 / 重新检查; 评价没有发布 / 网络异常，评分和文案已保留，请重试 | missing | covered |
| pages/activity/baoming/baoming | checkout | participant, pay, failed, pending, sold-out, waitlist, gate | covered | covered |
| pages/activity/list/index | activity-list | tabs, search, empty / loading / error / signed-out / refreshing | covered | covered |
| pages/activity/list/index | activity-list | cards open official-detail; 我发布的 → official-mine; 邀约 → official-inbox; denied 当前身份不能查看这些活动 (title only) + 重试 | missing | covered |
| pages/activity/official-detail/index | official-detail | hero, missions, rewards, share, joined / ended | covered | covered |
| pages/activity/official-detail/index | official-detail | network 网络没连上; data 活动内容没加载成功; unavailable 活动内容不可用; missing 链接已失效; refreshing 正在更新活动详情… | missing | covered |
| pages/activity/official-detail/index | official-detail | CTA 活动已下线 / 活动待结算 / 活动已暂停 / 参与资格已失效 / 报名即将开放 / 已报名 · 待开始 | missing | covered |
| pages/activity/official-detail/index | official-detail | policy checkbox 我已阅读并同意《外滩夜行安全须知》; unchecked signup toasts 请先勾选安全须知 | missing | covered |
| pages/activity/official-detail/index | official-detail | recovery card 报名活动 (复制请求号 / 查询原请求 / 按原输入重试 / 终止尚未执行的请求) | missing | covered |
| pages/activity/official-detail/index | official-detail | unsupported mission toast; organizer paragraph | partial | partial — see limits |
| pages/activity/official-inbox/index | official-inbox | page did not exist | missing | covered |
| pages/activity/official-inbox/index | official-inbox | loading / error 邀约加载失败 / empty 暂无待处理的活动职责 / signed-out 登录后查看 / refreshing 正在同步最新邀约… | missing | covered |
| pages/activity/official-inbox/index | official-inbox | accept / decline / withdraw dialogs; toast 已接受 or 已更新; organizer withdraw toast 主办需先完成转交才能退出; action-error 这次操作没有完成; busy 正在提交，请稍候 | missing | partial — busy label is shared, not per-action 正在拒绝… / 正在接受… / 正在退出… |
| pages/activity/official-mine/index | official-mine | page did not exist | missing | covered |
| pages/activity/official-mine/index | official-mine | 我发起的活动 / 我发的通知; delivery line 站内已入库…不代表已读; b2 站内触达 0 人; empty 还没发过活动 / 还没发过通知 | missing | covered |
| pages/activity/official-mine/index | official-mine | no-permission 没有官方发布权限; error 发布记录加载失败; recover dialog 安全恢复原投递 (ok 确定, then re-read, no success toast); failure 这次恢复没有完成; stats tap 正在读取复盘… then 站内触达 128 人 · 点击 40 人 | missing | covered |
| pages/activity/official-organizer/index | official-organizer | page did not exist | missing | covered |
| pages/activity/official-organizer/index | official-organizer | publish / pause / resume confirms; success titles 活动已发布 / 活动已暂停 / 活动已恢复; shared 已按平台最新记录刷新。; pause form (max 200); form-error 还不能提交; blocked 缺少任务 | missing | covered |
| pages/activity/official-organizer/index | official-organizer | denied 只有本场主办方可以使用控制台 / 当前身份不能管理这场活动; missing 链接已失效; account 账号状态已变化，请重新加载 | missing | covered |
| pages/activity/official-organizer/index | official-organizer | attendance 赛事联络与到场签到; 扫描候选码 opens the privacy sheet; 核验到场签到 toasts 请使用完整的本场签到码，不是号码布或核销码 | missing | partial — attendance copy was on screen; the `?sheet=privacy` boot did not show the sheet after the page had painted |
| pages/activity/official-organizer/index | official-organizer | loading 正在确认主办身份 | missing | partial — prototype wording, not a verified source string |
| pages/activity/official-organizer/index | official-organizer | recovery 发布活动 (query / retry / cancel the unsent request) | missing | covered |

## Not done, and why

- `pages/topic/catalog/index` — retired redirect. Not built.
- Roam play (map turn-by-turn, arrive, finish, camera, share) — G2. The roam root only gained intro shells.
- `pages/club/**` — another agent.

## Limits left on purpose

- Clubs still use the prototype 推荐 / 我加入的 / 附近 control. Merchant states reuse the nearby cards in each pane. Source is a single list.
- Template merchant-locked shows a 发布 button that toasts 当前身份不能发布项目. The mini-program hides the FAB; the toast is the guard inside openPublishSheet. The player dock-plus menu stays.
- Post-feed store card is not repeated above the loading and error shells. Empty still has a 发帖 action.
- Official-detail organizer copy is a short paraphrase, and the policy title 外滩夜行安全须知 is the demo event. The unsupported-mission toast stays the pre-existing 小程序暂不支持该任务 (source also has 该任务类型暂不支持核验).
- Official-organizer pause reasons sit in the existing horizontal `.chips` row, so long labels scroll instead of wrapping.
- Inbox role notes cover ORGANIZER, CO_ORGANIZER, and FULFILLMENT_MERCHANT. The busy line is 正在提交，请稍候.
- Home locate consent sits in the feed overlay under the hero (`?scroll=`), not as a full-screen shell.
- English key `恢复` is already JSON null in `proto/i18n.js`. New buttons do not use that lone label. Resume uses 恢复活动. The recover dialog uses 确定.
- Passport error subtitle 网络开小差了，再试一次 was already in `proto/pages/roam-journey/passport.js`.

## Verify

`node` `vm.Script` compiled `official-ops.js`, `activity.js`, `feed.js`, `roots.js`, `threads.js`, `i18n.js`, and `manifest.js`. `python3 build_manifest.py` had already picked up `pages/ticketing-a/official-ops.js` (111 page modules). English strings were spliced into the existing `window.__EN` line (177 new keys). The file was not re-dumped.

Simulator spot-checks (phone frame): home privacy card; roam no-permission and passport-error; clubs merchant-empty; template merchant 发布; activity-list denied (title only, 我的 selected); official-inbox; official-mine; official-organizer ready, paused, and the attendance block (扫描候选码 / 核验到场签到，不核销任何权益。); official-detail paused CTA 活动已暂停; official-detail policy checkbox; post-feed 上海通票 / ¥99.00 / 获取通票. `?sheet=privacy` was opened several times after the console had painted, including a 20s wait, and the sheet was not in the screenshot. The sheet is still registered on the page and the 扫描候选码 row uses `data-sheet="privacy"`.
