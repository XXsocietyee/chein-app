# Lane pp3 — page structure parity with the mini-program (12-10 owner request)
Owner: "the page structure should be basically the same as the mini-program." Read docs/cloud-1209/COMMON.md, std-common.md, std-refs.md (open the refs-1210 images) and std-api.md first.

Sources (both repos are checked out in your session): the mini-program is `chengyinhub-xcx/` on **XXsocietyee/chengyin master** (newest); the app is XXsocietyee/chein-app **parity/g11-integrated**. The mapping is docs/parity/page-map.csv.

For EACH row below:
1. Read the mini-program page completely: `<mini_path>.wxml`, `.js` (data, states, handlers, onLoad/onShow), `.wxss` and the components it uses. Write down its structure top to bottom: sections and their order, cards/lists, tabs/segments, every pop-up (and what opens it), every state (loading / empty / error / signed-out / no-permission / partial), primary and secondary actions, and what each tap does.
2. Read the native screen (`target_native_screen` plus the files it composes) and diff it against that structure.
3. Make the native page match the mini-program STRUCTURE (same sections in the same order, same states, same pop-ups and entry points, same actions), drawn with the Liquid Dark components (std-api.md; never edit App/DesignSystem/**) and the v3 tiers — the look stays Liquid Dark, the structure follows the mini-program. Behaviour that needs a backend route that does not exist stays gated exactly as today.
4. zh-Hans strings copied from the mini-program verbatim, English per TRANSLATION.md, via tools/add_cloud_1210_pp3_localizations.py.
Record a per-page table in the PR: mini-program structure → native before → native after → remaining gap (with reason). Update the row's `status`/`notes` in docs/parity/page-map.csv.
All tools/check_*.py must pass (v3 standard stays at 0 new violations). No Xcode in the cloud: Swift must compile by construction (declared argument order, no duplicate declarations, explicit returns in multi-statement computed views, no closures returning Task where () -> Void is expected). Only touch the native files for your rows (and new files you add next to them); if a shared view blocks you, note it in the PR instead of editing it.
Branch `cloud/1210-pp3`, draft PR into parity/g11-integrated. Never merge; never push to parity/g11-integrated.

## Rows
| mini_path | feature | native screen | status |
|---|---|---|---|
| pages/club/topic-detail/index | 俱乐部主办主题运营控台 | App/ClubGovernanceViews.swift | partial |
| pages/club/topic-story/index | 俱乐部剧情与节点答案查看 | App/ClubGovernanceViews.swift | exists |
| pages/coop/finance/index | 协作分润明细 | App/CoopFinanceProfitView.swift | exists |
| pages/coop/invite-detail/index | 协作邀请详情与条款 | App/CooperationInviteDetailView.swift | exists |
| pages/coop/invite/index | 发起协作邀请与批量邀约 | App/CooperationContextualViews.swift | exists |
| pages/coop/list/index | 协作邀请列表 (收到/发出/官方/章节) | App/CooperationBrowserView.swift | exists |
| pages/coop/nearby/index | 附近可合作商家发现 | App/NearbyMerchantView.swift | exists |
| pages/coop/settlement-detail/index | 协作与俱乐部结算单详情 | App/CoopSettlementDetailView.swift | exists |
| pages/crop/index | 图片裁剪工具页 | App/TemplateImageCropView.swift | exists |
| pages/deregister/index | 注销账号流程 | App/AccountComplianceViews.swift | exists |
| pages/gerenziliao/gerenziliao | 编辑个人资料 | App/ProfileEditView.swift | gated |
| pages/index/index | 首页发现流 (推荐路线/近期活动/继续探索/固定入口) | App/HomeFeedView.swift | exists |
| pages/member/index/index | 我的主页 Tab (身份卡/票夹入口/资产预览/权益) | App/AccountView.swift | exists |
