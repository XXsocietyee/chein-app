# Batch 32 · page-to-server links (registration + Release route admission)

Commit read: `915faa21f8a1f10d139b1ccd22d7ddc74d08c8b8` (head of `ui/batch-1222-b32`, fetched 2026-12-26 UTC).
Method: git grep and reading only. `#if DEBUG` code and the pages closed in 1.0 (scan AR, pass purchase, dice play,
studio2-*, sc-*, game library, AI) are not counted. Status: **part 1 done; part 2 in progress** (this file is pushed per group).

## (1) Registration

Where it runs: `App/QuestifyApp.swift:355` `NativeSessionRoot.init` calls `CheinDataLiveRegistry.register(session)`
(not under `#if DEBUG`) before `CheinAppRoot` builds any page; `App/CheinDataLiveRegistry.swift:11-58` calls every lane's
registration. Only `CheinDataFixtureWorldRegistration.install()` (line 53-56) is DEBUG. With no session (login screen)
`clear()` runs (`QuestifyApp.swift:63`) and pages use `CheinData.source(...)` → `.unavailable` in Release
(`CheinUI/Sources/CheinRoute/CheinData.swift:25-53`, `releaseSamplePages` is empty).

Resolved protocols with **no Release register call** (all checked for an honest fallback):

| Protocol | Module | Release fallback (file:line) | Honest? | Tap path in 1.0 |
|---|---|---|---|---|
| QuestCertSource | L05Journey | `QuestCertNotOpen` → "not open" (`L05Journey/QuestCertSource.swift:44-63`) | yes | none found (catalog/link only) |
| ClubArrivalSource | L08Clubs | falls through to `ClubArrivalLoop` over registered `L08ClubLoopData`, else `ClubArrivalOff` (`L08Clubs/ClubArrivalModel.swift:159-166`) | yes (covered) | — |
| MeetupAlbumSource | L08Clubs | entry hidden without provider (`L08Clubs/L08MeetupPages.swift:367`); page "not open" (`MeetupAlbumSource.swift:93-100`) | yes | entry hidden |
| InviteLogSource | L09ClubOffice | non-live phase, no sample in Release (`L09ClubOffice/InviteLogScreen.swift:48-70`) | yes | none found |
| StationCodesSource | L09ClubOffice | `StationCodesNotOpen` (`L09ClubOffice/StationCodesSource.swift:31-47`) | yes | none found |
| LeadGroupSource | L09ClubOffice | store `phase = .notOpen` (`L09ClubOffice/LeadGroupStore.swift:46-67`) | yes | none found |
| L15MinorData | L15Account | age-gate / minor-mode / guardian-auth show `CheinUnavailable`; Settings row hidden (`L15Account/SettingsScreen.swift:146-151`, `MinorScreens.swift:43-58,271-273`) | yes | entry hidden |
| L20RevealData | L20Play | `station-reveal` unavailable (`L20Play/Reveal.swift:52`); AR import = scan AR (closed) | yes | closed feature |
| U3GameImportData | L18Publish | "not open"; menu item only when `gameImportLive` (`L01Frame/Session.swift:928`) | yes | entry hidden |
| U3ChatPhotosData | L06Messages | 照片 entry hidden (`L06Messages/U3ChatPhotosView.swift:150-156`) | yes | entry hidden |
| L19GameReportSending | L19Games | `backendReady = false`, no register (`App/CheinDataL19ReportLive.swift:82-94`); About row hidden (`L15Account/AboutScreen.swift:203`) | yes | entry hidden |
| L21CabinetSource, L21ShopSource | L21Collect | sc-* | — | closed (sc-*) |
| Studio2PublicSource, Studio2ResultsSourceBox, Studio2VersionsSource, Studio2InviteSource | L18Publish | studio2-* | — | closed (studio2-*) |

**Part 1 result: no finding.** Every other protocol resolved by CheinUI has a Release register call (list below).

### Module table, question (1)

| Module | Protocols resolved | (1) Release register before page opens | Paths checked (2) |
|---|---|---|---|
| CheinRoute (shared seams) | 7 | all registered (Community, Safety, Usage, PassEntry, CityStampGate, DirectorAccess, L13 via orders) | see lanes |
| L01Frame | 3 | all registered (`CheinDataL01FrameLive.swift:693-694`, channel `CheinDataL06MessagesLive.swift:362`) | pending |
| L02Discover | 2 | all registered (`CheinDataL02DiscoverLive.swift:398`, `CheinDataL02DiscoverSocialLive.swift:482`) | pending |
| L03RoamLive | 7 (via `l03Live`) | all registered (`CheinDataL03RoamLiveLive.swift:366-391`) | pending |
| L04Passport | 4 (via `l04Live`) | all registered (`CheinDataL04PassportLive.swift:531-537`, `CheinDataL03RoamLiveLive.swift:390`) | pending |
| L05Journey | 6 | yes, except QuestCertSource (honest "not open", no tap path) | pending |
| L06Messages | 4 | yes, except U3ChatPhotosData (entry hidden) | pending |
| L07Discord | 0 | no data protocol; the live 频道 tab is `U3ChannelLiveRoot` (`L01Frame/Catalog.swift:243-245`); dc-* pages not traced (**unfinished**) | 0 |
| L08Clubs | 8 | yes, except ClubArrivalSource (covered by loop) and MeetupAlbumSource (entry hidden) | pending |
| L09ClubOffice | 11 | yes, except InviteLog / LeadGroup / StationCodes (honest "not open", no tap path found) | pending |
| L10Teams | 2 | all registered (`CheinDataL10TeamsLive.swift:616`, `CheinDataL10PickupLive.swift:83`) | pending |
| L11Checkout | 1 | registered (`CheinDataL11CheckoutLive.swift:22`) | pending |
| L12Passes | 1 | registered (`CheinDataL12PassesLive.swift:14-15`) | pass purchase closed |
| L13Orders | 1 | registered (`CheinDataL13OrdersLive.swift:358`, outside DEBUG) | pending |
| L14Wallet | 1 | registered (`CheinDataL14WalletLive.swift:317`) | pending |
| L15Account | 10 | yes, except L15MinorData (entry hidden) | pending |
| L16Growth | 1 | registered (`CheinDataL16GrowthLive.swift:481`) | pending |
| L17Topics | 1 | registered (`CheinDataL17TopicsLive.swift:403`) | pending |
| L18Publish | 8 | yes, except U3GameImportData (entry hidden) and studio2-* (closed) | pending |
| L19Games | 7 | yes; L19GameReportSending only in DEBUG (About row hidden) | pending |
| L20Play | 3 | yes, except L20RevealData (AR import, closed) | pending |
| L21Collect | 3 | sc-* closed | — |

