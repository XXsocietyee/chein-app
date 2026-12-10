# Lane pp4 — page structure parity with the mini-program (12-10 owner request)
Owner: "the page structure should be basically the same as the mini-program." Read docs/cloud-1209/COMMON.md, std-common.md, std-refs.md (open the refs-1210 images) and std-api.md first.

Sources (both repos are checked out in your session): the mini-program is `chengyinhub-xcx/` on **XXsocietyee/chengyin master** (newest); the app is XXsocietyee/chein-app **parity/g11-integrated**. The mapping is docs/parity/page-map.csv.

For EACH row below:
1. Read the mini-program page completely: `<mini_path>.wxml`, `.js` (data, states, handlers, onLoad/onShow), `.wxss` and the components it uses. Write down its structure top to bottom: sections and their order, cards/lists, tabs/segments, every pop-up (and what opens it), every state (loading / empty / error / signed-out / no-permission / partial), primary and secondary actions, and what each tap does.
2. Read the native screen (`target_native_screen` plus the files it composes) and diff it against that structure.
3. Make the native page match the mini-program STRUCTURE (same sections in the same order, same states, same pop-ups and entry points, same actions), drawn with the Liquid Dark components (std-api.md; never edit App/DesignSystem/**) and the v3 tiers — the look stays Liquid Dark, the structure follows the mini-program. Behaviour that needs a backend route that does not exist stays gated exactly as today.
4. zh-Hans strings copied from the mini-program verbatim, English per TRANSLATION.md, via tools/add_cloud_1210_pp4_localizations.py.
Record a per-page table in the PR: mini-program structure → native before → native after → remaining gap (with reason). Update the row's `status`/`notes` in docs/parity/page-map.csv.
All tools/check_*.py must pass (v3 standard stays at 0 new violations). No Xcode in the cloud: Swift must compile by construction (declared argument order, no duplicate declarations, explicit returns in multi-statement computed views, no closures returning Task where () -> Void is expected). Only touch the native files for your rows (and new files you add next to them); if a shared view blocks you, note it in the PR instead of editing it.
Branch `cloud/1210-pp4`, draft PR into parity/g11-integrated. Never merge; never push to parity/g11-integrated.

## Rows
| mini_path | feature | native screen | status |
|---|---|---|---|
| pages/merchant/aftercare/detail/index | 商家退款售后详情与处理 | App/MerchantAftercareProgressView.swift | gated |
| pages/merchant/aftercare/index | 商家退款售后列表 | App/MerchantBusinessViews.swift | exists |
| pages/merchant/apply/index | 商家入驻申请 | App/MerchantOnboardingView.swift | gated |
| pages/merchant/citynode/create/index | 报名成为城市节点 | App/MerchantCityNodeCreateView.swift | exists |
| pages/merchant/citynode/index | 成为城市节点管理中心 | App/MerchantCityNodeHubView.swift | partial |
| pages/merchant/coop-center/index | 商家合作中心 (官方活动/广场商机) | App/MerchantCoopCenterView.swift | exists |
| pages/merchant/crm-campaigns/index | 商家客户触达与营销活动 | App/MerchantEngagementViews.swift | exists |
| pages/merchant/customer/detail/index | 商家客户详情与互动记录 | App/MerchantCustomerDetailSections.swift | partial |
| pages/merchant/customer/index | 商家客户名册与分群导出 | App/MerchantBusinessViews.swift | exists |
| pages/merchant/decor/ai-npc/index | AI 店铺角色配置 | App/MerchantStoreCharacterView.swift | exists |
| pages/merchant/decor/coop-setting/index | 商家承接设置 | App/MerchantOperationsViews.swift | gated |
| pages/merchant/decor/gallery/index | 门店相册管理 | App/MerchantOperationsViews.swift | gated |
| pages/merchant/decor/index | 品牌中心 (门店装修与经营设置) | App/MerchantOperationsViews.swift | exists |
