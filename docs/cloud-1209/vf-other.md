# Lane vf-other — visual fidelity with the mini-program (owner 12-11: ≥98% similar, 100% where possible)
Read docs/cloud-1209/COMMON.md, std-common.md and mp-tokens.md first. mp-tokens.md (running in parallel on branch cloud/1211-mp-tokens) is re-pointing the shared design system (App/DesignSystem/**) to the mini-program tokens; you must NOT edit App/DesignSystem/** — use the CY components and CYDS tokens, which will carry the MP values. Where a page needs a value no token covers, use the MP's literal value from its wxss, converted (rpx → pt = rpx × screenWidth/750, via a small helper in your own file if needed).
Mini-program: XXsocietyee/chengyin master, chengyinhub-xcx/. For EACH row below make the native page look like the MP page, not just share its structure:
- every section, card, row and button in the same order, with the MP's sizes, paddings, gaps, radii, font sizes/weights, colors, borders, blur/glass, shadows and icon choices (read the page .wxml, its .wxss, the shared style/*.wxss classes it uses and the components/cy/** it embeds);
- the same nav bar treatment, page background (no extra glow/gradients the MP lacks), empty/loading/error states and pop-ups (same sheet type, radius, blur, button layout);
- copy identical: zh-Hans verbatim from the MP; English per TRANSLATION.md (new keys via tools/add_cloud_1211_vf_other_localizations.py).
Keep behaviour, accessibilityIdentifiers and gated writes as they are. All tools/check_*.py must pass (v3 standard: 0 new). Swift compiles by construction (no Xcode here). Per-row table in the PR: MP value → native before → native after for the main metrics. Update docs/parity/page-map.csv notes ("vf 12-11: …"). Branch `cloud/1211-vf-other`, draft PR into parity/g11-integrated. Never merge.

## Rows (17)
| mini_path | native screen |
|---|---|
| pages/talent/list/index | App/ClubHomeView.swift |
| pages/roam/index | App/RoamBrowserView.swift |
| pages/privacy/index | App/PrivacyProtectionView.swift |
| pages/agreement/index | App/SettingsLegalDocumentView.swift |
| pages/deregister/index | App/AccountComplianceViews.swift |
| pages/team/detail/index | App/TeamHomeView.swift |
| pages/team/join/index | App/TeamHomeView.swift |
| pages/coop/list/index | App/CooperationBrowserView.swift |
| pages/coop/invite-detail/index | App/CooperationInviteDetailView.swift |
| pages/coop/invite/index | App/CooperationContextualViews.swift |
| pages/coop/nearby/index | App/NearbyMerchantView.swift |
| pages/coop/finance/index | App/CoopFinanceProfitView.swift |
| pages/coop/settlement-detail/index | App/CoopSettlementDetailView.swift |
| pages/address/address | App/ProfileParticipantsView.swift |
| pages/addressinfo/addressinfo | App/ParticipantFormView.swift |
| pages/mylike/mylike | App/AccountCollectionFavoritesView.swift |
| pages/crop/index | App/TemplateImageCropView.swift |
