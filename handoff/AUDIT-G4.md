# Audit G4 — subpackageMember (29 pages)

Lane checkout: `/Volumes/iOS_Dev_Drive/chein-build/w16` on `proto/audit-g4`. Preview `http://127.0.0.1:8840`. Simulator `AE8E669A-B085-4A4C-BE83-AC75511B97FB`.

Compared each `app.json` page under `subpackageMember` with the prototype page that carries the same `route`. Chinese copy is taken from the mini-program. New English phrases are in `proto/i18n.js`. `python3 build_manifest.py` was run inside `proto/` so `published-coupons` loads.

`simctl openurl` drops the URL hash, so simulator checks used the prototype's `?tour=<id>:<state>` query. Spot-checked the new list and the new body states on the simulator.

## Coverage

| mini-program page | prototype page id | state / pop-up / operation | was | now |
|---|---|---|---|---|
| free-explore/index | free-explore | catalog, booked, pending cancel, swap, review, refund sheet, date sheet, signed-out, error | partial | covered. Added `unsold` (暂未开售, no buy button), `swap-pending` (换店结果确认中 → 已更换商家), `review-pending` (评价结果确认中 → 评价已提交，审核通过后公开) |
| character/index | character | running, template, loading, missing link, signed-out, no permission, unavailable, error | partial | covered. Added `session-changed` (登录状态已变更 / 重新加载) and `upgrade` (请更新小程序). Signed-out button is 微信登录 |
| orient-score/index | orient-score | score, dispute, board, loading, error, signed-out | partial | covered. Added `board-empty` (本场暂无成绩) and `board-error` (榜单没加载出来，再点一次试试) |
| invoice/index | invoice-list | list, loading, empty, error, signed-out, unavailable, unknown-result banner | partial | covered. Added `notfound` (暂未查到这次申请 / 请稍后再查，或联系客服 / 再查一次) |
| invoice-detail/index | invoice-detail | issued, pending, rejected, send-email sheet | covered | covered |
| invoice-apply/index | invoice-apply | form, title picker, success, submit failure, unknown result | covered | covered |
| invoice-titles/index | invoice-titles | list, empty, delete dialog | partial | covered. Delete dialog copy is now 删除发票抬头 / 删除后不影响已提交的申请。 / 删除 |
| invoice-title-edit/index | invoice-title-edit | create, edit, validation, save unknown, nav delete | partial | covered. Nav delete uses the same 删除发票抬头 copy |
| complaint/index | complaint | form, types, submit, success, error | covered | covered |
| coupon-wallet/index | coupon-wallet | wallet deep link / game coupon wallet | covered | covered |
| coupon-qr/index | coupon-detail | code, rules, used, expired | covered | covered |
| coupon/coupon | published-coupons | list, detail sheet, stop confirm, stop success / fail / unknown, merchant summary, loading, empty, login, bad response, denied | missing | covered. New page. States: normal, merchant (累计领取 / 累计核销), loading, empty, error, bad-response, signed-out, denied, denied-merchant, stopped, stop-failed, stop-unknown, detail. Detail sheet 优惠券详情 with 停发该券 → 停发「到店立减10元」？ |
| mycanyu/mycanyu | participation-list | list, filters, privacy sheet, empty, signed-out | covered | covered |
| mycanyuinfo/mycanyuinfo | participation-detail | normal, completed, loading, error, signed-out, share | partial | covered. Added `soon` (还剩 2 天, 分配节点, 接待时间, 退出与暂停规则, 取消参与 → 取消报名？ / 取消并退款), `modify` (去修改), `contact` (联系客服 sheet), `host` (待核销 / 已核销/总订单, 核验扫码), `links`, `entry-error` (角色卡与成绩入口暂不可用). Loading copy is 参与详情加载中. Error is 参与详情没能打开 |
| myinvite/myinvite | invite | code, share, empty, signed-out | covered | covered |
| order/order | order-list | tabs, pay, cancel, empty, error, signed-out | covered | covered. 支付结果待确认 stays on checkout, where the mini-program shows it |
| orderinfo/orderinfo | order-detail | unpaid, paid, in progress, completed, refunding, voucher | partial | covered. Added `expired` (已过期，票夹不再显示). Completed still says 已通关，仍可查看记录 |
| orderinfo/orderinfo | refund | refund request, rules, submitted, closed, manual | covered | covered. Same mini-program page as order-detail; the refund flow already had its own prototype page |
| points-history/index | points-history | ledger, empty, error | covered | covered |
| report-mine/index | report-list | list, empty, filters | covered | covered |
| report-detail/index | report-detail | stages, appeal form / confirm / busy / ok, timeline | partial | covered. Added sheets 申诉没有提交成功 and 还没确认申诉是否提交, states `appeal-fail`, `appeal-unknown`, `no-timeline` (暂时还没有进度记录), and 提交中 on the busy sheet |
| appeal-mine/index | appeal | list, empty, detail | covered | covered |
| signup/index | ticket-wallet | tickets, empty, signed-out | covered | covered. 入场码 is ticket-detail inside this flow, not a separate app.json page |
| tixianjilu/tixianjilu | withdraw-history | records, empty, detail | covered | covered |
| market/passes/index | market | catalog, kinds, signed-out | covered | covered |
| market/pass/index | market-pass | buy, gift, requote, signed-out, unavailable, loading, missing | partial | covered. Added `error` (加载失败 / 重试) and `checkout` (去报名, 该商品需在活动报名中购买). 稍后再发 now confirms 礼品还没发给好友 / 离开后无法再次发送领取链接 / 仍要离开 / 去发送 |
| market/gift/index | market-gift | claim, invalid, claimed | covered | covered |
| market/membership/index | market-membership | plans, subscribe | covered | covered |
| market/pass-order/index | market-pass-order | order status, pay | covered | covered |
| market/library/index | market-library | catalog, filters, empty | covered | covered. Public catalog; no signed-out gate in the mini-program |

## Not changed, and why

- `withdraw-apply` (`/subpackageMember/tixian/tixian`) is a prototype page only. It is not in `app.json`, so it was left as it was.
- `collection-book` is not a subpackageMember page.
- Pass reveal is `subpackagePass` (lane G2).
- Merchant tools beyond this coupon list are lane G6 (report only). The coupon page's merchant state keeps the player chrome and adds the two summary numbers from `coupon-summary.js`. The mini-program's `theme-merchant` skin was not rebuilt.
- Participation's 取消参与 uses the paid `order.cancel-refund` dialog (取消报名？ / 取消并退款 / 取消请求已受理). Unpaid `order.cancel` and free `order.cancel-free` already exist on the order page.
- No Swift changes. Nothing was pushed.
