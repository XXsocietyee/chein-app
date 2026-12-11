# Lane vf-roam-journey — visual fidelity with the mini-program (owner 12-11: ≥98% similar, 100% where possible)
Read docs/cloud-1209/COMMON.md, std-common.md and mp-tokens.md first. mp-tokens.md (running in parallel on branch cloud/1211-mp-tokens) is re-pointing the shared design system (App/DesignSystem/**) to the mini-program tokens; you must NOT edit App/DesignSystem/** — use the CY components and CYDS tokens, which will carry the MP values. Where a page needs a value no token covers, use the MP's literal value from its wxss, converted (rpx → pt = rpx × screenWidth/750, via a small helper in your own file if needed).
Mini-program: XXsocietyee/chengyin master, chengyinhub-xcx/. For EACH row below make the native page look like the MP page, not just share its structure:
- every section, card, row and button in the same order, with the MP's sizes, paddings, gaps, radii, font sizes/weights, colors, borders, blur/glass, shadows and icon choices (read the page .wxml, its .wxss, the shared style/*.wxss classes it uses and the components/cy/** it embeds);
- the same nav bar treatment, page background (no extra glow/gradients the MP lacks), empty/loading/error states and pop-ups (same sheet type, radius, blur, button layout);
- copy identical: zh-Hans verbatim from the MP; English per TRANSLATION.md (new keys via tools/add_cloud_1211_vf_roam_journey_localizations.py).
Keep behaviour, accessibilityIdentifiers and gated writes as they are. All tools/check_*.py must pass (v3 standard: 0 new). Swift compiles by construction (no Xcode here). Per-row table in the PR: MP value → native before → native after for the main metrics. Update docs/parity/page-map.csv notes ("vf 12-11: …"). Branch `cloud/1211-vf-roam-journey`, draft PR into parity/g11-integrated. Never merge.

## Rows (16)
| mini_path | native screen |
|---|---|
| subpackageP3/pages/growthcenter/index/index | App/GrowthCenterView.swift |
| subpackageP3/pages/growthcenter/leaderboard/index | App/GrowthLeaderboardView.swift |
| subpackageP3/pages/stamp-camera/index/index | App/RoamStampCameraView.swift |
| subpackageP3/pages/stamp-album/index/index | App/RoamStampViews.swift |
| subpackageP3/pages/badge-wall/index/index | App/ObjectBadgeViews.swift |
| subpackageP3/pages/badge-3d/index | App/ObjectBadgeViews.swift |
| subpackageP3/pages/object-cards/index/index | App/ObjectCardViews.swift |
| subpackageRoam/citynode-code/index | App/VerificationCodeView.swift |
| subpackageRoam/history/index | App/RoamHistoryViews.swift |
| subpackageRoam/poi-detail/index | App/RoamItemDetailView.swift |
| subpackageRoam/session/index | App/RoamSubpageParityViews.swift |
| subpackageRoam/nearby/index | App/NearbyTeamViews.swift |
| subpackageRoam/citystamp/index | App/RoamSubpageParityViews.swift |
| subpackageRoam/my-teams/index | App/NearbyTeamViews.swift |
| subpackageRoam/official-routes/index | App/RoamBrowserView.swift |
| subpackageRoam/official-route/index | App/RoamSubpageParityViews.swift |
