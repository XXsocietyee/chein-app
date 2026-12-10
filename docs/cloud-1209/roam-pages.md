# Lane roam-pages (cloud-1209)
Finish the roam / free-exploration / city-orienteering pages that were PARTIAL on 12-05 (docs/mp-contract-coverage/player-pages-20261205.csv rows `roam`, `free-explore`, `subpackageRoam/session`, `play/index`), matching the mini-program master (`chengyinhub-xcx` pages/roam*, subpackageRoam/*, pages/play/index) in structure and design system v3 in style.
1. Roam map: 演示点·仅浏览 pins, 足迹边缘 (footprint edge), 去这儿 (navigate here) action.
2. Free exploration: anything still missing vs the mini-program free-explore page and rights catalog.
3. City orienteering: a score page at run end (branch `cursor/orient-score-page-bf5a` has a start — reuse it if sound), using `.cyCelebrationRoot()`; session page gaps.
4. play/index gaps listed in the CSV.
5. All strings zh-Hans + en; zero check_l10n / check_locale_format hits in files you own (incl. the `measure` hit in RoamMapHomeView).
Files you own: App/NativeR2/MapHome/*, App/NativeR2/CityOrientation/* except CityOrientationPunchSheet.swift, App/FreeExplorationViews.swift is owned by strings-roam-clubs — coordinate by limiting yourself to new files + a few hook lines there, listed under "Outside my files". City Fog (Mist) and City Monopoly are separate games — do not touch their files.
