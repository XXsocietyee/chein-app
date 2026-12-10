# Lane pp2 — page structure parity with the mini-program (12-10 owner request)
Owner: "the page structure should be basically the same as the mini-program." Read docs/cloud-1209/COMMON.md, std-common.md, std-refs.md (open the refs-1210 images) and std-api.md first.

Sources (both repos are checked out in your session): the mini-program is `chengyinhub-xcx/` on **XXsocietyee/chengyin master** (newest); the app is XXsocietyee/chein-app **parity/g11-integrated**. The mapping is docs/parity/page-map.csv.

For EACH row below:
1. Read the mini-program page completely: `<mini_path>.wxml`, `.js` (data, states, handlers, onLoad/onShow), `.wxss` and the components it uses. Write down its structure top to bottom: sections and their order, cards/lists, tabs/segments, every pop-up (and what opens it), every state (loading / empty / error / signed-out / no-permission / partial), primary and secondary actions, and what each tap does.
2. Read the native screen (`target_native_screen` plus the files it composes) and diff it against that structure.
3. Make the native page match the mini-program STRUCTURE (same sections in the same order, same states, same pop-ups and entry points, same actions), drawn with the Liquid Dark components (std-api.md; never edit App/DesignSystem/**) and the v3 tiers — the look stays Liquid Dark, the structure follows the mini-program. Behaviour that needs a backend route that does not exist stays gated exactly as today.
4. zh-Hans strings copied from the mini-program verbatim, English per TRANSLATION.md, via tools/add_cloud_1210_pp2_localizations.py.
Record a per-page table in the PR: mini-program structure → native before → native after → remaining gap (with reason). Update the row's `status`/`notes` in docs/parity/page-map.csv.
All tools/check_*.py must pass (v3 standard stays at 0 new violations). No Xcode in the cloud: Swift must compile by construction (declared argument order, no duplicate declarations, explicit returns in multi-statement computed views, no closures returning Task where () -> Void is expected). Only touch the native files for your rows (and new files you add next to them); if a shared view blocks you, note it in the PR instead of editing it.
Branch `cloud/1210-pp2`, draft PR into parity/g11-integrated. Never merge; never push to parity/g11-integrated.

## Rows
| mini_path | feature | native screen | status |
|---|---|---|---|
| pages/club/create/index | 创建俱乐部 | App/ClubOperationsViews.swift | partial |
| pages/club/customer-detail/index | 俱乐部客户详情与标签备注 | App/ClubOpsCustomerViews.swift | exists |
| pages/club/customers/index | 俱乐部客户名册 | App/ClubOpsCustomerViews.swift | exists |
| pages/club/detail/index | 俱乐部主页 (帖子/活动/概览/管理四栏) | App/ClubDetailView.swift | partial |
| pages/club/edit/index | 编辑俱乐部资料与解散 | App/ClubOperationsViews.swift | partial |
| pages/club/enroll/index | 俱乐部主题报名名单管理 | App/ClubEnrollmentView.swift | exists |
| pages/club/event-ops/index | 俱乐部活动运营 (场次/名单/候补) | App/ClubOpsEventView.swift | exists |
| pages/club/governance/index | 俱乐部社区治理与处罚申诉 | App/ClubOpsGovernanceSections.swift | partial |
| pages/club/group-code/index | 俱乐部团核销码签发页 | App/ClubGovernanceViews.swift | partial |
| pages/club/join-requests/index | 俱乐部入会申请审核 | App/ClubManagementView.swift | gated |
| pages/club/notify/index | 俱乐部群发通知 | App/ClubOpsNotifySections.swift | exists |
| pages/club/roles/index | 俱乐部成员角色与权限分配 | App/ClubOpsGovernanceSections.swift | gated |
| pages/club/settlement/index | 俱乐部结算与分润汇总 | App/ClubOpsSettlementViews.swift | exists |
