# Lane burn5 — read COMMON.md, std-common.md, std-refs.md (open every image in refs-1210/), std-api.md first
Parallel burn-down (10 lanes, disjoint file lists). Base: parity/g11-integrated (tip 9ee3a0699 or later) — it already has the Liquid Dark components: read App/DesignSystem/CYLiquidDark.swift, CYLiquidControls.swift, CYLiquidSurfaces.swift, CYLiquidPopups.swift, CYLiquidTokens.swift and docs/design/chengyin-master-design-system-v3.md §11 first; use them, never edit App/DesignSystem/**.
For each file below: (1) fix every hit of `python3 tools/check_v3_standard.py --list | grep <file>` — raw .sheet → .cySheet()/.cyLayeredSheet/.cyInsetSheet; switching pop-ups → CYFloatingCard + .cyCardSheet; Form → CYGroupedCard + CYPillField/CYField (or .cyGroupedSurface() where a Form must stay); extra white primaries → one primary + CYSecondaryButton/.secondary; raw buttons → .cy(...)/CYLiquidButtonStyle; confirms → .cyFloatingDialog; (2) restyle the screen to Liquid Dark (cyLiquidCanvas, CYCircleButton chrome, large title, pill fields, grouped cards without dividers, cyBottomCTA with loading/disabled). If one primary per mutually exclusive state is genuinely right, add an "allowed" entry with a reason instead. Merchant-only screens: gate hits only, keep light palette. Behaviour identical; zh-Hans + en for new strings via a tools/add_cloud_1210_burn5_localizations.py script. End with `python3 tools/check_v3_standard.py --update` and every tools/check_*.py passing. Swift must compile by construction (no Xcode in cloud). Branch `cloud/1210-burn5`, draft PR into parity/g11-integrated.

## Files
- App/NativeR2/Games/CameraKits.swift
- App/SquareWorkspaceView.swift
- App/ClubManagementView.swift
- App/NativeR2/Games/NativeGameShell.swift
- App/SquareCloudComposerView.swift
- App/RoamPosterScanView.swift
- App/PlayerGapViews.swift
- App/NativeR2/CityOrientation/CityOrientationTeamLobbyView.swift
- App/ClubTerminalSessionView.swift
- App/TopicSessionSelectionView.swift
- App/SocialActionViews.swift
- App/RoamItemDetailView.swift
- App/ProfileComplaintPreparationView.swift
- App/PlayKitPersonalForms.swift
- App/NativeR2/FreeExplore/NativeStampAlbumView.swift
- App/NativeChannelNotificationHostEntry.swift
- App/NativeChannelChainView.swift
- App/CouponValidityRangeEditor.swift
- App/ClubPostDiscussion.swift
