# Lane vf-profile-settings — visual fidelity with the mini-program (owner 12-11: ≥98% similar, 100% where possible)
Read docs/cloud-1209/COMMON.md, std-common.md and mp-tokens.md first. mp-tokens.md (running in parallel on branch cloud/1211-mp-tokens) is re-pointing the shared design system (App/DesignSystem/**) to the mini-program tokens; you must NOT edit App/DesignSystem/** — use the CY components and CYDS tokens, which will carry the MP values. Where a page needs a value no token covers, use the MP's literal value from its wxss, converted (rpx → pt = rpx × screenWidth/750, via a small helper in your own file if needed).
Mini-program: XXsocietyee/chengyin master, chengyinhub-xcx/. For EACH row below make the native page look like the MP page, not just share its structure:
- every section, card, row and button in the same order, with the MP's sizes, paddings, gaps, radii, font sizes/weights, colors, borders, blur/glass, shadows and icon choices (read the page .wxml, its .wxss, the shared style/*.wxss classes it uses and the components/cy/** it embeds);
- the same nav bar treatment, page background (no extra glow/gradients the MP lacks), empty/loading/error states and pop-ups (same sheet type, radius, blur, button layout);
- copy identical: zh-Hans verbatim from the MP; English per TRANSLATION.md (new keys via tools/add_cloud_1211_vf_profile_settings_localizations.py).
Keep behaviour, accessibilityIdentifiers and gated writes as they are. All tools/check_*.py must pass (v3 standard: 0 new). Swift compiles by construction (no Xcode here). Per-row table in the PR: MP value → native before → native after for the main metrics. Update docs/parity/page-map.csv notes ("vf 12-11: …"). Branch `cloud/1211-vf-profile-settings`, draft PR into parity/g11-integrated. Never merge.

## Rows (38)
| mini_path | native screen |
|---|---|
| pages/member/index/index | App/AccountView.swift |
| pages/merchant/index/index | App/MerchantHomeView.swift |
| pages/merchant/apply/index | App/MerchantOnboardingView.swift |
| pages/merchant/ledger/index | App/MerchantBusinessViews.swift |
| pages/merchant/ledger/order-detail/index | App/MerchantBusinessViews.swift |
| pages/merchant/ledger/batch-detail/index | App/MerchantSettlementProgressView.swift |
| pages/merchant/aftercare/index | App/MerchantBusinessViews.swift |
| pages/merchant/predict/index | App/MerchantPredictionInboxView.swift |
| pages/merchant/aftercare/detail/index | App/MerchantAftercareProgressView.swift |
| pages/merchant/profile/index | App/PublicMerchantHomeView.swift |
| pages/merchant/marketing/index | App/MerchantMarketingView.swift |
| pages/merchant/reviews/index | App/MerchantBusinessViews.swift |
| pages/merchant/marketing/ai-insight/index | App/MerchantMarketingView.swift |
| pages/merchant/relation/index | App/CoopRelationDiscoveryView.swift |
| pages/merchant/citynode/index | App/MerchantCityNodeHubView.swift |
| pages/merchant/citynode/create/index | App/MerchantCityNodeCreateView.swift |
| pages/merchant/decor/index | App/MerchantOperationsViews.swift |
| pages/merchant/decor/ai-npc/index | App/MerchantStoreCharacterView.swift |
| pages/merchant/decor/coop-setting/index | App/MerchantOperationsViews.swift |
| pages/merchant/decor/gallery/index | App/MerchantOperationsViews.swift |
| pages/merchant/decor/perks/index | App/MerchantOperationsViews.swift |
| pages/merchant/coop-center/index | App/MerchantCoopCenterView.swift |
| pages/merchant/customer/index | App/MerchantBusinessViews.swift |
| pages/merchant/game-node/index | App/MerchantGameNodeView.swift |
| pages/merchant/customer/detail/index | App/MerchantCustomerDetailSections.swift |
| pages/merchant/verify-records/index | App/MerchantBusinessViews.swift |
| pages/merchant/crm-campaigns/index | App/MerchantEngagementViews.swift |
| pages/merchant/team/index | App/MerchantBusinessViews.swift |
| pages/shezhi/shezhi | App/SettingsView.swift |
| pages/shezhi/about/index | App/SettingsAboutView.swift |
| pages/shezhi/marketing/index | App/MarketingConsentOriginalPresentation.swift |
| pages/gerenziliao/gerenziliao | App/ProfileEditView.swift |
| pages/userinfo/userinfo | App/SocialPublicProfileView.swift |
| subpackageTools/capsule/index | App/RoamPassportPrivateToolsViews.swift |
| subpackageTools/monthly-recap/index | App/RoamPassportToolsViews.swift |
| subpackageTools/exploration-goals/index | App/RoamPassportPrivateToolsViews.swift |
| subpackageTools/anniversary/index | App/RoamPassportToolsViews.swift |
| subpackageTools/exploration-export/index | App/RoamExplorationExportView.swift |
