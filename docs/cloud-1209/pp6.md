# Lane pp6 — page structure parity with the mini-program (12-10 owner request)
Owner: "the page structure should be basically the same as the mini-program." Read docs/cloud-1209/COMMON.md, std-common.md, std-refs.md (open the refs-1210 images) and std-api.md first.

Sources (both repos are checked out in your session): the mini-program is `chengyinhub-xcx/` on **XXsocietyee/chengyin master** (newest); the app is XXsocietyee/chein-app **parity/g11-integrated**. The mapping is docs/parity/page-map.csv.

For EACH row below:
1. Read the mini-program page completely: `<mini_path>.wxml`, `.js` (data, states, handlers, onLoad/onShow), `.wxss` and the components it uses. Write down its structure top to bottom: sections and their order, cards/lists, tabs/segments, every pop-up (and what opens it), every state (loading / empty / error / signed-out / no-permission / partial), primary and secondary actions, and what each tap does.
2. Read the native screen (`target_native_screen` plus the files it composes) and diff it against that structure.
3. Make the native page match the mini-program STRUCTURE (same sections in the same order, same states, same pop-ups and entry points, same actions), drawn with the Liquid Dark components (std-api.md; never edit App/DesignSystem/**) and the v3 tiers — the look stays Liquid Dark, the structure follows the mini-program. Behaviour that needs a backend route that does not exist stays gated exactly as today.
4. zh-Hans strings copied from the mini-program verbatim, English per TRANSLATION.md, via tools/add_cloud_1210_pp6_localizations.py.
Record a per-page table in the PR: mini-program structure → native before → native after → remaining gap (with reason). Update the row's `status`/`notes` in docs/parity/page-map.csv.
All tools/check_*.py must pass (v3 standard stays at 0 new violations). No Xcode in the cloud: Swift must compile by construction (declared argument order, no duplicate declarations, explicit returns in multi-statement computed views, no closures returning Task where () -> Void is expected). Only touch the native files for your rows (and new files you add next to them); if a shared view blocks you, note it in the PR instead of editing it.
Branch `cloud/1210-pp6`, draft PR into parity/g11-integrated. Never merge; never push to parity/g11-integrated.

## Rows
| mini_path | feature | native screen | status |
|---|---|---|---|
| pages/merchant/verify-records/index | 商家核销记录明细 | App/MerchantBusinessViews.swift | exists |
| pages/mylike/mylike | 我的收藏 (帖文/主题) | App/AccountCollectionFavoritesView.swift | exists |
| pages/play/index | 游玩运行态主容器 (剧本/定向/自由探索/背包/入场码) | App/PlayExperienceView.swift | partial |
| pages/play/merchant/index | 探店日商家互动与核销页 | App/PlayStoreDayMerchantView.swift | gated |
| pages/play/poi-challenge/index | 据点限时/传感器挑战组件页 | App/PlayKitTimedChallengeView.swift | partial |
| pages/privacy/index | 隐私保护与同意撤回 | App/PrivacyProtectionView.swift | exists |
| pages/publish/activity/index | 发布活动三步向导 | App/PublishingModesViews.swift | exists |
| pages/publish/fabu/index | 专业主题编辑器 | App/ProjectEditView.swift | gated |
| pages/publish/simple/index | AI 快速发布向导 | App/PublishingModesViews.swift | exists |
| pages/publish/temp/index | 节点玩法模板编辑器 | App/TemplateAuthoringView.swift | gated |
| pages/publish/template-intro/index | 创建节点玩法引导页 | App/TemplateAuthoringIntroExperience.swift | exists |
| pages/roam/index | 漫游首页与漫游护照 Tab | App/RoamBrowserView.swift | exists |
| pages/search2/index | 全局搜索入口 (历史/推荐/分类/筛选) | App/GlobalSearchView.swift | exists |
