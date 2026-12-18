# 活动导演台 — report

Branch `proto/director-xcx`. Not pushed.

Only `club-director` changed, plus its review note and the English dictionary. No other page, no shared CSS, no `proto.js`.

## What the page is

The mini-program has no separate director page. The console is the block inside `pages/club/topic-detail/index` (from 「导演台」, the 复盘 whole-page state, and the director loading / error / empty states), plus the sheets that block opens. This prototype page is that block. Topic chrome (核销, 主题, 接下来) stays on the existing club topic page.

Page id stays `club-director`. Review note is `按小程序还原：topic-detail 导演台`. Nav title is 活动导演台. Existing entries still push this page (`live` / `not-started` from club detail, `live` from club ops). Those map to running and preparing.

Primary pills are white on the dark page. No UI sounds, no CDN. New Chinese copy is translated from `proto/i18n.js`.

## States covered

Checked on simulator `2337B386-AC5F-4417-B8B8-012A8DB888BD` (Questify-iPhone17-Lane2) against `proto/refs/F56-club-topic-detail-running.jpg`.

| State | What shows |
| --- | --- |
| `running` | 集合时间 `12月13日 19:30` + 修改. Note 玩家进度与发放状态保持不变. Tools: 放行「第二章 · 霓虹段」 · 2 队在等, 队伍进度, 角色分配, 现场事件. 排行榜 with 林夏 / 阿柚 / 周一一 and 隐藏榜单. 定向广播. Foot: 退出与暂停规则 + white 结束活动. |
| `preparing` | Same meet-up row. 准备总览: 节点状态 `6/7 站就绪` (和平饭店门廊 就绪, 外滩观景平台 进行中, 外白渡桥 已暂停), 队伍进度 未出发, warning 还不能开始：外白渡桥待商家接受，没有合作单. 联系商家. Tools. 定向广播 disabled (只有本场进行中才能发送). Foot 开始活动, which toasts the blocker. |
| `ended` | Reached by confirming 结束这场活动？. Ops time, leaderboard head, and 定向广播 hide. 活动复盘: 24 参与玩家, 6 完赛队伍, 1:14 平均用时, 完成情况, 榜单, 节点完成. 复制复盘数据. Foot 查看结算报告 → `club-settlement`. |
| `loading` | List skeleton. |
| `error` | 导演台读取失败 / 活动导演台暂时无法打开 / 重新加载. |
| `network` | 网络连接失败 / same detail / 重新连接. |
| `empty` | 还没有可管理的活动局 / 先从俱乐部管理区开一场，再进入导演台。 No button. |
| `unknown` | Running body plus 结果待确认 banner (确认结果, 重试原操作). Writes locked, including 结束活动. |

Also checked: end confirm copy (结束后不能再核销、不能再改队伍与角色；已产生的结算事实会保留。此操作不可撤销。 / 再想想 / 结束活动), and the 定向广播 sheet (发给 4 人 · 2 队, four people, 全部 / 队伍 / 角色, content field, 发送给 4 人 disabled until there is text).

`node --check` on the page and `proto/i18n.js`, and `python3 proto/build_manifest.py` (116 page modules, manifest unchanged).

## Gaps

- 通用玩法现场运营 and 默认结局收尾 stay hidden. The fixture is 经典定向, so those flags are false. No generic-play fixture was invented.
- Sheets that contain a textarea open full. `proto.js` forces that. The mini-program uses a half sheet. Framework left as-is.
- 定向广播 on the real page is opened from 报名参与者. Here it is a row under the leaderboard on running, disabled while preparing, hidden on the 复盘 page. It is not one of the four tool chips.
- F56 is the light topic page. This prototype stays dark, with a white 结束活动 pill. The F56 crop’s 核销 / 主题 block is not part of this page. `proto/refs/xcx` INDEX only has `club-topic-detail__missing.jpg` (no topic id, director never started). Those shot files were not committed.
- 没能开始：… is the server-reject line. The preparing fixture is locally blocked, so 开始活动 only toasts 还不能开始：… and does not print that line.
- 开始准备后显示节点状态 is the empty-stations line. This fixture has stations, so it does not show.
- 已有报名 · 已锁定 is implemented. The fixture is unlocked, so the row shows 修改.
- Loading uses the shared list skeleton (5 rows). The mini-program asks for 4.
- storage-error (无法安全提交, no actions) is not its own state. `unknown` is the unknown-write banner.
- Copy failure, broadcast reject, and “can’t finish” toasts are not in this fixture. Copy succeeds. 结束活动 always confirms.
- Date and time pickers cycle 12月13日 / 14日 / 20日 and 19:30 / 14:00 / 10:00. They are not system pickers.
- The team sheet uses 未出发 rows while the page is preparing, and the running rows (including 江边慢慢走) otherwise. 队伍协作 shows only on the running sheet.
