# Lane pp7 — page structure parity with the mini-program (12-10 owner request)
Owner: "the page structure should be basically the same as the mini-program." Read docs/cloud-1209/COMMON.md, std-common.md, std-refs.md (open the refs-1210 images) and std-api.md first.

Sources (both repos are checked out in your session): the mini-program is `chengyinhub-xcx/` on **XXsocietyee/chengyin master** (newest); the app is XXsocietyee/chein-app **parity/g11-integrated**. The mapping is docs/parity/page-map.csv.

For EACH row below:
1. Read the mini-program page completely: `<mini_path>.wxml`, `.js` (data, states, handlers, onLoad/onShow), `.wxss` and the components it uses. Write down its structure top to bottom: sections and their order, cards/lists, tabs/segments, every pop-up (and what opens it), every state (loading / empty / error / signed-out / no-permission / partial), primary and secondary actions, and what each tap does.
2. Read the native screen (`target_native_screen` plus the files it composes) and diff it against that structure.
3. Make the native page match the mini-program STRUCTURE (same sections in the same order, same states, same pop-ups and entry points, same actions), drawn with the Liquid Dark components (std-api.md; never edit App/DesignSystem/**) and the v3 tiers — the look stays Liquid Dark, the structure follows the mini-program. Behaviour that needs a backend route that does not exist stays gated exactly as today.
4. zh-Hans strings copied from the mini-program verbatim, English per TRANSLATION.md, via tools/add_cloud_1210_pp7_localizations.py.
Record a per-page table in the PR: mini-program structure → native before → native after → remaining gap (with reason). Update the row's `status`/`notes` in docs/parity/page-map.csv.
All tools/check_*.py must pass (v3 standard stays at 0 new violations). No Xcode in the cloud: Swift must compile by construction (declared argument order, no duplicate declarations, explicit returns in multi-statement computed views, no closures returning Task where () -> Void is expected). Only touch the native files for your rows (and new files you add next to them); if a shared view blocks you, note it in the PR instead of editing it.
Branch `cloud/1210-pp7`, draft PR into parity/g11-integrated. Never merge; never push to parity/g11-integrated.

## Rows
| mini_path | feature | native screen | status |
|---|---|---|---|
| pages/shezhi/about/index | 关于城瘾与版本信息 | App/SettingsAboutView.swift | exists |
| pages/shezhi/marketing/index | 营销消息与优惠券偏好设置 | App/MarketingConsentOriginalPresentation.swift | exists |
| pages/shezhi/shezhi | 设置主页 | App/SettingsView.swift | exists |
| pages/square/detail/index | 动态详情与评论互动 | App/SquareDetailView.swift | exists |
| pages/talent/list/index | 俱乐部 Tab (帖文/俱乐部双栏与未读消息入口) | App/ClubHomeView.swift | exists |
| pages/team/detail/index | 队伍详情与成员管理 | App/TeamHomeView.swift | exists |
| pages/team/join/index | 队伍邀请加入页 | App/TeamHomeView.swift | exists |
| pages/template/index | 发布与玩法模板库 Tab | App/DiscoveryTemplateBrowserView.swift | partial |
| pages/templatedetail/templatedetail | 玩法模板详情与节点交互预览 | App/DiscoveryTemplateDetailView.swift | exists |
| pages/topic/index/index | 主题详情页 (详情/路线节点/路线三栏与报名) | App/TopicDetailView.swift | exists |
| pages/topic/merchantapply/index | 商家报名承接主题页 | App/MerchantContentEditor.swift | exists |
| pages/topic/merchantinfo/merchantinfo | 主题商家视角与章节承接 | App/MerchantContentViews.swift | exists |
| pages/topic/pricing/index | 主题定价与分润配置 | App/PublisherLifecycleViews.swift | exists |
