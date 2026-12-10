# Lane channels (cloud-1209)
Channels exist only in the app (no mini-program counterpart). Owner: players see all channel tools at launch (including management, moderation, notifications). Make the whole area award-level and bilingual.

Files you own: every `App/*Channel*.swift` except `AuthChannel*` (63 files), `App/ClubChannelMessagingView.swift`, `App/MessagingComponents.swift`, `App/MessagingHistoryView.swift`, `App/MessagingHomeView.swift`.
1. Strings: zero hard-coded Chinese per check_l10n in these files; zh-Hans + en for everything incl. VoiceOver; counts/dates via LocaleDisplay.
2. Design system v3 pass: popups with tabs/steps → `CYFloatingCard` + `.cyCardSheet`; sheets fit content; press via CYMotion; loading `CYSkeleton`; empty/error states per v3; no custom back buttons, no raw colours/fonts (the consistency gate tells you).
3. Reachability: make sure every channel tool is reachable by a player from Messages / club pages in Release (no dead entries); list the entry path for each in the PR.
4. Add design fixtures for the main channel screens (list, conversation, management, notifications) if missing, so the lead can screenshot zh/en.
