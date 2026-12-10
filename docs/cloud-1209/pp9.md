# Lane pp9 — page structure parity with the mini-program (12-10 owner request)
Owner: "the page structure should be basically the same as the mini-program." Read docs/cloud-1209/COMMON.md, std-common.md, std-refs.md (open the refs-1210 images) and std-api.md first.

Sources (both repos are checked out in your session): the mini-program is `chengyinhub-xcx/` on **XXsocietyee/chengyin master** (newest); the app is XXsocietyee/chein-app **parity/g11-integrated**. The mapping is docs/parity/page-map.csv.

For EACH row below:
1. Read the mini-program page completely: `<mini_path>.wxml`, `.js` (data, states, handlers, onLoad/onShow), `.wxss` and the components it uses. Write down its structure top to bottom: sections and their order, cards/lists, tabs/segments, every pop-up (and what opens it), every state (loading / empty / error / signed-out / no-permission / partial), primary and secondary actions, and what each tap does.
2. Read the native screen (`target_native_screen` plus the files it composes) and diff it against that structure.
3. Make the native page match the mini-program STRUCTURE (same sections in the same order, same states, same pop-ups and entry points, same actions), drawn with the Liquid Dark components (std-api.md; never edit App/DesignSystem/**) and the v3 tiers — the look stays Liquid Dark, the structure follows the mini-program. Behaviour that needs a backend route that does not exist stays gated exactly as today.
4. zh-Hans strings copied from the mini-program verbatim, English per TRANSLATION.md, via tools/add_cloud_1210_pp9_localizations.py.
Record a per-page table in the PR: mini-program structure → native before → native after → remaining gap (with reason). Update the row's `status`/`notes` in docs/parity/page-map.csv.
All tools/check_*.py must pass (v3 standard stays at 0 new violations). No Xcode in the cloud: Swift must compile by construction (declared argument order, no duplicate declarations, explicit returns in multi-statement computed views, no closures returning Task where () -> Void is expected). Only touch the native files for your rows (and new files you add next to them); if a shared view blocks you, note it in the PR instead of editing it.
Branch `cloud/1210-pp9`, draft PR into parity/g11-integrated. Never merge; never push to parity/g11-integrated.

## Rows
| mini_path | feature | native screen | status |
|---|---|---|---|
| subpackageMember/coupon-qr/index | 优惠券动态核销码出示页 | App/CouponCodeView.swift | exists |
| subpackageMember/coupon-wallet/index | 玩家优惠券卡包 | App/AccountCollectionCouponsView.swift | exists |
| subpackageMember/coupon/coupon | 商家我发布的优惠券管理 | App/CouponManagementView.swift | exists |
| subpackageMember/couponInfo/couponInfo | 创建与编辑优惠券设置 | App/CouponManagementView.swift | exists |
| subpackageMember/free-explore/index | 自由探索权益包购买与退订 | App/FreeExploreBundleLaunchView.swift | partial |
| subpackageMember/invoice-apply/index | 申请开具发票 | App/InvoiceLaunchApplyView.swift | exists |
| subpackageMember/invoice-detail/index | 发票详情页 | App/InvoiceLaunchDetailView.swift | exists |
| subpackageMember/invoice-title-edit/index | 新增与编辑发票抬头 | App/InvoiceLaunchTitleEditor.swift | exists |
| subpackageMember/invoice-titles/index | 发票抬头列表 | App/InvoiceLaunchTitlesView.swift | exists |
| subpackageMember/invoice/index | 我的发票记录列表 | App/InvoiceLaunchHistoryView.swift | exists |
| subpackageMember/mycanyu/mycanyu | 我的参与记录列表 | App/PlayerJourneyViews.swift | exists |
| subpackageMember/mycanyuinfo/mycanyuinfo | 我的参与记录详情 | App/PlayerJourneyViews.swift | exists |
| subpackageMember/myinvite/myinvite | 好友邀请记录与奖励明细 | App/SocialInviteHistoryView.swift | exists |
