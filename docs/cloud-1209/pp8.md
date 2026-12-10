# Lane pp8 — page structure parity with the mini-program (12-10 owner request)
Owner: "the page structure should be basically the same as the mini-program." Read docs/cloud-1209/COMMON.md, std-common.md, std-refs.md (open the refs-1210 images) and std-api.md first.

Sources (both repos are checked out in your session): the mini-program is `chengyinhub-xcx/` on **XXsocietyee/chengyin master** (newest); the app is XXsocietyee/chein-app **parity/g11-integrated**. The mapping is docs/parity/page-map.csv.

For EACH row below:
1. Read the mini-program page completely: `<mini_path>.wxml`, `.js` (data, states, handlers, onLoad/onShow), `.wxss` and the components it uses. Write down its structure top to bottom: sections and their order, cards/lists, tabs/segments, every pop-up (and what opens it), every state (loading / empty / error / signed-out / no-permission / partial), primary and secondary actions, and what each tap does.
2. Read the native screen (`target_native_screen` plus the files it composes) and diff it against that structure.
3. Make the native page match the mini-program STRUCTURE (same sections in the same order, same states, same pop-ups and entry points, same actions), drawn with the Liquid Dark components (std-api.md; never edit App/DesignSystem/**) and the v3 tiers — the look stays Liquid Dark, the structure follows the mini-program. Behaviour that needs a backend route that does not exist stays gated exactly as today.
4. zh-Hans strings copied from the mini-program verbatim, English per TRANSLATION.md, via tools/add_cloud_1210_pp8_localizations.py.
Record a per-page table in the PR: mini-program structure → native before → native after → remaining gap (with reason). Update the row's `status`/`notes` in docs/parity/page-map.csv.
All tools/check_*.py must pass (v3 standard stays at 0 new violations). No Xcode in the cloud: Swift must compile by construction (declared argument order, no duplicate declarations, explicit returns in multi-statement computed views, no closures returning Task where () -> Void is expected). Only touch the native files for your rows (and new files you add next to them); if a shared view blocks you, note it in the PR instead of editing it.
Branch `cloud/1210-pp8`, draft PR into parity/g11-integrated. Never merge; never push to parity/g11-integrated.

## Rows
| mini_path | feature | native screen | status |
|---|---|---|---|
| pages/topic/pricing/partner/index | 合作方分润预览页 | App/PublisherLifecycleViews.swift | exists |
| pages/userinfo/userinfo | 玩家公开个人主页 | App/SocialPublicProfileView.swift | exists |
| subpackageA/pages/assetcenter/analysis/index | 资产余额变动分析明细 | App/WalletCommerceViews.swift | exists |
| subpackageA/pages/assetcenter/earnings/index | 账户收益总览与提现入口 | App/WalletCommerceViews.swift | exists |
| subpackageA/pages/assetcenter/income-detail/income-detail | 收益明细 (含主办分润四栏) | App/WalletCommerceViews.swift | exists |
| subpackageA/pages/infomation/infomation | 城瘾玩法指南列表 | App/SocialGuideViews.swift | partial |
| subpackageA/pages/infomationdetail/infomationdetail | 玩法详情文档页 | App/SocialGuideViews.swift | exists |
| subpackageA/pages/myproject/index | 我的项目 (主题/活动/模板三栏管理) | App/CreatorContentViews.swift | partial |
| subpackageB/pages/im/chat/index | 聊天会话详情页 | App/MessagingHistoryView.swift | partial |
| subpackageB/pages/im/list/index | 消息中心列表 (私信/系统通知) | App/MessagingHomeView.swift | partial |
| subpackageMember/appeal-mine/index | 我的信誉与计分申诉列表 | App/MemberScoreAppealListView.swift | exists |
| subpackageMember/character/index | 我的角色卡 (RPG 属性与称号) | App/CharacterCardReadbackView.swift | partial |
| subpackageMember/complaint/index | 投诉与建议提交与进度 | App/ProfileComplaintPreparationView.swift | exists |
