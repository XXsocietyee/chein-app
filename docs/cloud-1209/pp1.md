# Lane pp1 — page structure parity with the mini-program (12-10 owner request)
Owner: "the page structure should be basically the same as the mini-program." Read docs/cloud-1209/COMMON.md, std-common.md, std-refs.md (open the refs-1210 images) and std-api.md first.

Sources (both repos are checked out in your session): the mini-program is `chengyinhub-xcx/` on **XXsocietyee/chengyin master** (newest); the app is XXsocietyee/chein-app **parity/g11-integrated**. The mapping is docs/parity/page-map.csv.

For EACH row below:
1. Read the mini-program page completely: `<mini_path>.wxml`, `.js` (data, states, handlers, onLoad/onShow), `.wxss` and the components it uses. Write down its structure top to bottom: sections and their order, cards/lists, tabs/segments, every pop-up (and what opens it), every state (loading / empty / error / signed-out / no-permission / partial), primary and secondary actions, and what each tap does.
2. Read the native screen (`target_native_screen` plus the files it composes) and diff it against that structure.
3. Make the native page match the mini-program STRUCTURE (same sections in the same order, same states, same pop-ups and entry points, same actions), drawn with the Liquid Dark components (std-api.md; never edit App/DesignSystem/**) and the v3 tiers — the look stays Liquid Dark, the structure follows the mini-program. Behaviour that needs a backend route that does not exist stays gated exactly as today.
4. zh-Hans strings copied from the mini-program verbatim, English per TRANSLATION.md, via tools/add_cloud_1210_pp1_localizations.py.
Record a per-page table in the PR: mini-program structure → native before → native after → remaining gap (with reason). Update the row's `status`/`notes` in docs/parity/page-map.csv.
All tools/check_*.py must pass (v3 standard stays at 0 new violations). No Xcode in the cloud: Swift must compile by construction (declared argument order, no duplicate declarations, explicit returns in multi-statement computed views, no closures returning Task where () -> Void is expected). Only touch the native files for your rows (and new files you add next to them); if a shared view blocks you, note it in the PR instead of editing it.
Branch `cloud/1210-pp1`, draft PR into parity/g11-integrated. Never merge; never push to parity/g11-integrated.

## Rows
| mini_path | feature | native screen | status |
|---|---|---|---|
| pages/activity/baoming/baoming | 活动报名结算页 | App/RegistrationSheetView.swift | exists |
| pages/activity/detail/index | 活动详情页 (票种/集合点/报名状态) | App/ActivityDetailView.swift | exists |
| pages/activity/list/index | 官方活动列表页 | App/OfficialEventsBrowserView.swift | exists |
| pages/activity/official-detail/index | 官方活动详情页 | App/OfficialEventDetailView.swift | exists |
| pages/activity/official-inbox/index | 官方活动邀约收件箱 | App/OfficialPrivateViews.swift | exists |
| pages/activity/official-mine/index | 我发布的官方活动与广播 | App/OfficialPrivateViews.swift | exists |
| pages/activity/official-organizer/index | 官方活动主办控制台 | App/OfficialOrganizerConsoleView.swift | exists |
| pages/address/address | 常用参与人信息列表 | App/ProfileParticipantsView.swift | exists |
| pages/addressinfo/addressinfo | 新增与编辑参与人信息 | App/ParticipantFormView.swift | exists |
| pages/agreement/index | 用户服务协议与法律文档 | App/SettingsLegalDocumentView.swift | exists |
| pages/club/apply/index | 申请成为俱乐部主理人 | App/ClubGovernanceViews.swift | partial |
| pages/club/badges/index | 俱乐部专属勋章管理与授予 | App/ClubBadgeManagementView.swift | partial |
| pages/club/checkin-detail/index | 俱乐部核销记录详情与退票 | App/ClubGovernanceViews.swift | exists |
