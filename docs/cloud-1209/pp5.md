# Lane pp5 — page structure parity with the mini-program (12-10 owner request)
Owner: "the page structure should be basically the same as the mini-program." Read docs/cloud-1209/COMMON.md, std-common.md, std-refs.md (open the refs-1210 images) and std-api.md first.

Sources (both repos are checked out in your session): the mini-program is `chengyinhub-xcx/` on **XXsocietyee/chengyin master** (newest); the app is XXsocietyee/chein-app **parity/g11-integrated**. The mapping is docs/parity/page-map.csv.

For EACH row below:
1. Read the mini-program page completely: `<mini_path>.wxml`, `.js` (data, states, handlers, onLoad/onShow), `.wxss` and the components it uses. Write down its structure top to bottom: sections and their order, cards/lists, tabs/segments, every pop-up (and what opens it), every state (loading / empty / error / signed-out / no-permission / partial), primary and secondary actions, and what each tap does.
2. Read the native screen (`target_native_screen` plus the files it composes) and diff it against that structure.
3. Make the native page match the mini-program STRUCTURE (same sections in the same order, same states, same pop-ups and entry points, same actions), drawn with the Liquid Dark components (std-api.md; never edit App/DesignSystem/**) and the v3 tiers — the look stays Liquid Dark, the structure follows the mini-program. Behaviour that needs a backend route that does not exist stays gated exactly as today.
4. zh-Hans strings copied from the mini-program verbatim, English per TRANSLATION.md, via tools/add_cloud_1210_pp5_localizations.py.
Record a per-page table in the PR: mini-program structure → native before → native after → remaining gap (with reason). Update the row's `status`/`notes` in docs/parity/page-map.csv.
All tools/check_*.py must pass (v3 standard stays at 0 new violations). No Xcode in the cloud: Swift must compile by construction (declared argument order, no duplicate declarations, explicit returns in multi-statement computed views, no closures returning Task where () -> Void is expected). Only touch the native files for your rows (and new files you add next to them); if a shared view blocks you, note it in the PR instead of editing it.
Branch `cloud/1210-pp5`, draft PR into parity/g11-integrated. Never merge; never push to parity/g11-integrated.

## Rows
| mini_path | feature | native screen | status |
|---|---|---|---|
| pages/merchant/decor/perks/index | 门店常备权益管理 | App/MerchantOperationsViews.swift | partial |
| pages/merchant/game-node/index | 本站准备与运行工作台 | App/MerchantGameNodeView.swift | exists |
| pages/merchant/index/index | 商家工作台主页 | App/MerchantHomeView.swift | exists |
| pages/merchant/ledger/batch-detail/index | 商家对公结算批次详情 | App/MerchantSettlementProgressView.swift | exists |
| pages/merchant/ledger/index | 商家核销与退款台账 | App/MerchantBusinessViews.swift | exists |
| pages/merchant/ledger/order-detail/index | 商家核销订单详情 | App/MerchantBusinessViews.swift | exists |
| pages/merchant/marketing/ai-insight/index | AI 店铺参谋经营解读 | App/MerchantMarketingView.swift | exists |
| pages/merchant/marketing/index | 商家营销中心看板 | App/MerchantMarketingView.swift | exists |
| pages/merchant/predict/index | 商家竞猜待答收件箱 | App/MerchantPredictionInboxView.swift | gated |
| pages/merchant/profile/index | 商家公开主页 | App/PublicMerchantHomeView.swift | exists |
| pages/merchant/relation/index | 商家合作发现页 | App/CoopRelationDiscoveryView.swift | exists |
| pages/merchant/reviews/index | 商家口碑评价管理 | App/MerchantBusinessViews.swift | partial |
| pages/merchant/team/index | 商家经营团队与员工权限 | App/MerchantBusinessViews.swift | exists |
