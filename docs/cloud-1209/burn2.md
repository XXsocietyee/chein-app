# Lane burn2 — read COMMON.md, std-common.md, std-refs.md (open every image in refs-1210/), std-api.md first
Parallel burn-down (10 lanes, disjoint file lists). Base: parity/g11-integrated (tip 9ee3a0699 or later) — it already has the Liquid Dark components: read App/DesignSystem/CYLiquidDark.swift, CYLiquidControls.swift, CYLiquidSurfaces.swift, CYLiquidPopups.swift, CYLiquidTokens.swift and docs/design/chengyin-master-design-system-v3.md §11 first; use them, never edit App/DesignSystem/**.
For each file below: (1) fix every hit of `python3 tools/check_v3_standard.py --list | grep <file>` — raw .sheet → .cySheet()/.cyLayeredSheet/.cyInsetSheet; switching pop-ups → CYFloatingCard + .cyCardSheet; Form → CYGroupedCard + CYPillField/CYField (or .cyGroupedSurface() where a Form must stay); extra white primaries → one primary + CYSecondaryButton/.secondary; raw buttons → .cy(...)/CYLiquidButtonStyle; confirms → .cyFloatingDialog; (2) restyle the screen to Liquid Dark (cyLiquidCanvas, CYCircleButton chrome, large title, pill fields, grouped cards without dividers, cyBottomCTA with loading/disabled). If one primary per mutually exclusive state is genuinely right, add an "allowed" entry with a reason instead. Merchant-only screens: gate hits only, keep light palette. Behaviour identical; zh-Hans + en for new strings via a tools/add_cloud_1210_burn2_localizations.py script. End with `python3 tools/check_v3_standard.py --update` and every tools/check_*.py passing. Swift must compile by construction (no Xcode in cloud). Branch `cloud/1210-burn2`, draft PR into parity/g11-integrated.

## Files
- App/ClubGovernanceViews.swift
- App/NativeR2/Motion/MotionR2Flows.swift
- App/RoamPassportPrivateToolsViews.swift
- App/NativeChannelManagementViews.swift
- App/RoamTerritoryView.swift
- App/PlayerTaskEvidenceView.swift
- App/NativeR2/FreeExplore/NativeFreeExploreArrivalSheet.swift
- App/ClubTopicDirectorOpsSections.swift
- App/WalletIncomeAnalysisView.swift
- App/TeamReportReasonSheet.swift
- App/RoamPreflightRulesView.swift
- App/ProfileLocalCoverSection.swift
- App/PlayNodeDetailView.swift
- App/NativeR2/Island/IslandWindow.swift
- App/NativeChannelProgressPrivacyView.swift
- App/NativeChannelMentionEntry.swift
- App/IMFileViews.swift
- App/ClubPublicActivityListView.swift
- App/ChapterReplacementInvitationView.swift
