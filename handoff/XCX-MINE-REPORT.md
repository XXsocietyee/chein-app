# XCX-MINE report

Lane: published content, tickets, and wallet. Branch `proto/xcx-g2`. Not pushed. `proto/refs/xcx` stays untracked.

Screenshots: `origin/proto/xcx-shots` checked out into `proto/refs/xcx` (not committed). This pass used the new captures for tickets, coupons, orders, invoices, points, participation, publish, and the empty states. Where a shot and the mini-program source disagree, the shot wins. States with no shot stay on the source markup.

Simulator: Questify-iPhone17-Lane2 (`2337B386-AC5F-4417-B8B8-012A8DB888BD`). Proto served at `127.0.0.1:8774`. Compared this pass: topic picker (both opens), participation list, participation detail page, participation sheet, coupon wallet empty, withdraw empty, invite empty, points history with 获得 selected. Safari’s chrome and the sim status overlay are not part of the prototype.

## Pages

| Page | Screenshots | States | Gaps |
| --- | --- | --- | --- |
| 积分明细 `points-history` | `subpackageMember-points-history__ready.jpg`, `__income.jpg` | normal, income, loading, empty, error, signed-out, income-empty, expense-empty, more, end, refresh-fail | Eight 节点打卡 rows, balances 1240 down to 1170. 获得 shows the same rows. Empty and filter-empty use the illustration. `more` / `end` only change the footer; they do not add rows. The ready shot has no footer because 8 rows is under the source page size (20). |
| 我的参与 `participation-list` | `subpackageMember-mycanyu__ready.jpg`, `__detail.jpg` | normal, detail, loading, empty, filter-empty, refreshing, error, signed-out | Three completed cards. A card opens the 参与详情 sheet. 查看报名凭证 goes to the ticket wallet. Covers are stand-ins: 9914601 is 一猫三主, not a line drawing of 圣诞颂歌. The other two photos are not the buildings in the shot. 未开始 and 进行中 are empty because those visits were not captured. |
| 参与详情 `participation-detail` | `subpackageMember-mycanyuinfo__detail.jpg` | normal, completed, soon, cancel, modify, host, links, entry-error, loading, error, missing-param | normal and completed are the 圣诞颂歌 page: blue 城市定向, 已完成, the captured route text, 我的角色卡, 定向成绩, 开始游戏 and 联系客服. That description is not copied onto 南京路上的四座高峰 or 海上方舟. soon / cancel / modify / host have no shot; they keep the source buttons and do not invent node names or host counts. |
| 主题 `topic-tickets` | `topic-tickets__ok.jpg`, `__open.jpg` | normal, open | normal expands 末日寒冬 (120 分钟, 1.53 公里, 12 章, 星尘). open expands 一猫三主 (85, 1.38, 6, 星尘). 冒牌货, 陌生同学, and 旧物罢工 stay title + place. 选择 toasts the name. `app.json` has no `/pages/topic/tickets/index`. Expanded stats for the three collapsed themes were not captured. |
| 优惠券 `coupon-wallet` | `subpackageMember-coupon-wallet__empty.jpg` | normal, loading, empty, error, signed-out, no-permission | Empty: large title, pill tabs, illustration, 这里还没有优惠券. A non-全部 tab on that empty list switches the title to 当前筛选暂无优惠券. The filled list is still the fixture; no filled shot. |
| 提现记录 `withdraw-history` | `subpackageMember-tixianjilu__empty.jpg` | normal, loading, empty, error, more, more-error, signed-out, no-permission | Empty is the illustration and 还没有发起提现. The filled list has no shot, so the fixture rows stay. |
| 邀请记录 `invite` | `subpackageMember-myinvite__empty.jpg` | normal, loading, empty, error, no-permission, pending-sync, signed-out | Empty is the illustration and 还没有人接受你的邀请. The filled list has no shot. |
| 我的订单 `order-list` | `subpackageMember-order__ready.jpg`, `__scroll1.jpg` | normal, loading, empty, error, partial, signed-out, no-permission | Six completed rows that are readable in the shots. The index says ten rows; the other rows were not readable and were not invented. |
| 订单详情 `order-detail` | `subpackageMember-orderinfo__ready.jpg`, `__scroll1.jpg` | normal plus the source status states | normal is order 96, the completed free 圣诞颂歌 visit. Other status screens have no shot. Cover is the 9914601 stand-in. |
| 票夹 `ticket-wallet` | `subpackageMember-signup__ready.jpg`, `__flipped__sim.jpg` | normal, loading, empty, error, signed-out, flipped, qr-error, locked, focus-loading, focus-missing | First card is 圣诞颂歌, 已通关. Flip shows the title and hides the QR when the topic is completed. The “1 / 3” pager is not in the source and was not drawn. |
| 发布主题 `publish-topic` | `publish-fabu__new.jpg` | normal, draft, plus the later editor steps | Light page, 已存本机, 9 missing ticket fields, empty chapter is the pin and 还没有章节. The source still has a ＋ 创建章节 button on a blank draft; the shot does not, so the button is omitted. |
| 地图 `publish-map` | `publish-fabu__map.jpg` | normal, empty, no-permission | Same page, blank cream canvas, map tab dotted. No search and no pins. A draft that already has places has no captured marker style, so pins were not drawn. |
| 编辑玩法 `template-editor` | `publish-temp__new.jpg` | normal opens the sheet; other editor states stay | Fresh page opens 选择玩法 on 互动, white sheet, 退出 / 完成, no 全部 tab, 九宫格 disabled (在主题里配置). Footer says 选一个玩法 and still shows 预览. Source default tab is 问答, and source hides 预览 until a pick. |
| 发布活动 `publish-activity` | `publish-activity__form__sim.jpg`, `__denied.jpg`, `__content__sim.jpg`, `__tickets__sim.jpg`, `__checking__sim.jpg`, `__login__sim.jpg` | the existing step and access states | Light form. Denied is the role message. |
| 我的发票 and the four invoice routes | `subpackageMember-invoice__unavailable.jpg`, `invoice-apply`, `invoice-titles`, `invoice-title-edit` | unavailable on each, plus the source form states | Captured state is the lock and 发票功能暂未开放, not the illustration. |
| 优惠券出示 `coupon-detail` | `coupon-qr__loading__sim.jpg`, `__missing.jpg`, `__notmine__sim.jpg` | loading, missing-param, not-mine, plus the source voucher states | Those three captured shells. A successful QR was not captured. |
| 我发布的优惠券 `published-coupons` | `subpackageMember-coupon__denied.jpg`, `__loading__sim.jpg` | denied, loading, plus the source list states | Denied copy is 当前身份不能查看优惠券. |
| 我的项目 `my-projects` | `subpackageA-myproject__ready.jpg`, `__topic__scroll1.jpg`, `__activity.jpg`, `__template.jpg` | topic, activity, template, and the source empty/error states | Activity shot is 还没有活动. Topic and template shots exist; this pass did not restyle those cards again. |
| 官方收件箱 `official-inbox` | `activity-official-inbox__empty.jpg` | empty plus the source list states | Empty copy is 暂无待处理的活动职责. |
| 我发布的 `official-mine` | `activity-official-mine__denied.jpg` | no-permission plus the source states | Denied copy is 无官方发布权限. |
| 主办控制台 `official-organizer` | denied, error, loading, missing sims | those four plus the source phases | Missing is 链接已失效. |
| 玩法占位 `playkit-holder` | `playkit__index.jpg` | normal | Draws 页面不存在 and 返回. It does not reLaunch. |
| 创建节点玩法 `publish-template` | `publish-template-intro__intro.jpg`, `__scroll1.jpg` | normal, loading, error, empty, failed | Intro and the scrolled intro. |
| 入场码 `ticket-detail` | none; the mini-program has no separate page | normal | Opens the ticket wallet. |
| 分包占位 `publishkit` | none | normal | Empty, then returns home, matching `wx.reLaunch`. |
| 取消确认 `refund` | none | dialog on the order | Danger confirm. There is no refund form page. |

## Left as-is

`withdraw-apply` is outside this lane. project-detail, info-guide, info-detail, earnings, play-session, orienteering, club-director, and club-detail were not edited.
