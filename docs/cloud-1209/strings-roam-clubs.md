# Lane strings-roam-clubs (cloud-1209)
Goal A: zh-Hans + en for every player-visible string in the roam / city / club / square files below; zero hard-coded Chinese per `check_l10n.py` and zero `check_locale_format.py` hits in them.
Goal B (clubs function, from the 12-05 parity plan): club post-image, logo and cover uploads go through the media-receipt flow the app already uses elsewhere (search for "media receipt"/`MediaReceipt` and copy that pattern); make 申请成为主理人 (host apply) reachable from the player club entry, matching the mini-program (`chengyinhub-xcx` club pages). Group code: "save to Photos" in addition to the share sheet.

Files you own:
App/RoamHistoryViews.swift, App/RoamItemDetailView.swift, App/RoamLiveSessionView.swift, App/RoamNearbyTeamsView.swift, App/RoamPassportOverviewView.swift, App/RoamStampRevealCelebration.swift, App/RoamVoucherHangoutViews.swift, App/FreeExplorationViews.swift, App/NativeR2/CityOrientation/CityOrientationPunchSheet.swift, App/CityKit/CityDeedCard.swift, App/CityMonopolyTerritorySection.swift, App/ClubBadgeManagementView.swift, App/ClubHomeView.swift, App/ClubKit/ClubCreateKit.swift, plus the club detail / upload / host-apply files you need for Goal B (list them), App/SquareBrowserView.swift, App/SquareDetailView.swift, App/LocationShareAndSideQuestSectionView.swift, App/ObjectBadgeWallParityViews.swift, App/NPCChatDataReadSettingsEntry.swift

Do NOT touch channel / messaging files (another lane), TicketWalletView (another session), or City Monopoly game files other than CityMonopolyTerritorySection.
Method as in strings-play (catalog via a script, LocaleDisplay for distance/measure/unit hits). Gates before/after in the PR.
