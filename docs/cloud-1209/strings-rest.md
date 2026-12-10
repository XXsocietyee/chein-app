# Lane strings-rest (cloud-1209)
Goal: zh-Hans + en for every player-visible string in the home / activity / search / profile / settings / session files below; zero hard-coded Chinese per `check_l10n.py` in them. Also fix the catalog entry `g5j.settle.spoiler` in Resources/ParityG5Journey.xcstrings (its en value contains 剧透 — translate it), and run a scan of ALL .xcstrings files for any other CJK inside en values and fix them.
Then: find InfoPlist strings (permission purpose strings: location, camera, photos, motion, notifications) and make sure `InfoPlist.xcstrings` (create if absent, per target incl. extensions/widgets) has zh-Hans + en for each.

Files you own:
App/AccountView.swift, App/ActivityAssociatedPlaysSection.swift, App/ActivityBrowserView.swift, App/ActivityHostCancelView.swift, App/CoopSettlementDetailView.swift, App/GlobalSearchView.swift, App/HomeFeedView.swift, App/HomeSearchTabParityViews.swift, App/MPGap/PlayerContent/TopicRouteMapAndTeamsSection.swift, App/ProfileEditView.swift, App/ProfileOrdersView.swift, App/SessionHomeFeedView.swift, App/SessionOfflineRetrySupport.swift, App/SettingsView.swift, all *.xcstrings files (en-value fixes only), InfoPlist catalogs.
Do NOT touch TicketWalletView (another session) or Topic*/ProjectEdit* (another lane).
Method as in strings-play. Gates before/after.
