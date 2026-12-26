# QA 12-26 · H — Chinese left on English pages, wrong units and formats

Branch `qa/1226-english-gaps`, cut from `origin/ui/batch-1222-b32`. Source reading only: no build, no simulator, no product
server. App code and catalogs were not changed. Pictures: none (no page changed).

## Refresh on batch 34 (2026-12-26, `c2c59fb381`)

| Finding | Status | By |
| --- | --- | --- |
| H-U1-01 address +86 | **repaired** | `34ca3042b3` (#1444) |
| H-U1-02 merchant sign-up only through WeChat | **repaired**: a US build says it is not open there | `5f0c0b1583` (#1515) |
| H-U1-03 week strip | **repaired** | `0be6a86bd6` (#1446) |
| H-U1-04 password page +86 | **repaired** | `7fec2b6866` (#1444) |
| H-U1-05 "1 photos" | **repaired** | `09c875596b` (#1444) |
| H-U3-04 "1 orders" | **repaired** | `e271cc9884` (#1465) |
| H-U3-08 "2025/3/4" | **repaired** | `4c6aa043d0` (#1465) |
| H-G3 K11 address | **repaired** | `5e2fe2f9c1` (#1454) |
| H-U3-02 seat hand-over, mainland mobile only (P2) | open: `CheinUI/Sources/L05Journey/L05JourneySeatsData.swift:230` | |
| H-U2-01 Chinese ID for theme publishing (P2) | open: `CheinUI/Sources/L18Publish/TopicEditorScreen.swift:1168-1181` | |
| H-G4 two sheet titles (P2) | open: `CheinUI/Sources/L20Play/Hub.swift:318`, `Kits.swift:164` | |
| H-U2-02, H-U2-03, H-U2-04, H-U3-05, H-U3-06, H-U3-07, H-G5, H-G6, H-G7 (P3) | open | |
| H-U3-01, H-G1, H-G2 | samples only (see the lead's correction), unchanged | |

S4 still holds: `tools/check_locale_format.py` fails with 10 files and the plural of H-G7. It is not part of the ratchet.

**The check was wrong in one place and is repaired.** The ratchet on bare Chinese literals reported 11 files. All of
them have English, in forms the scanner did not know: the English picked by a condition
(`C("\(n) 张", n == 1 ? "1 photo" : …)`), the `else` of `if lang == .en { … }`, a `let zhName` with its `let enName`, and a
word list that is only compared with. The scanner now knows these forms, and only when the English side has no Chinese
in it. Eight words that are never shown (marks looked for in a server sentence, report reasons sent to the server) are in
`BARE_ALLOWED` with the reason. A test covers the new forms and their faulty twins. The baseline went down from 582 in
140 files to 544 in 128 files; no entry went up. No new finding.

## How the app picks language, bundle and market (read first)

- **Language**: `Core/AppPreferences.swift`. A stored choice (`preferences.language`) wins; with none the phone decides
  (`AppLanguage.deviceDefault`: any `zh*` → zh-Hans, else English) in **both** markets. `AppLanguageRuntime.active`
  carries the choice to Core strings.
- **Native UI**: CheinUI (lanes `L01…L21`) is the app since 12-16. It reads `\.cheinLang` (`CheinLang.zh/.en`) and shows
  `CheinCopy(zh:en:)` pairs, lane helpers (`t()`, `c()`, `L17Copy`, `Txt(_, en:)`), lane tables keyed by the Chinese
  text (`L20EN.table`, the L18 `Chrome.swift` table), or a catalog key. CheinUI is a Swift package without its own
  catalogs: a `Text("key")` there is looked up in the **app's** `Resources/Localizable.xcstrings`.
- **Market**: `RegionalMarket` (`CN`/`US`) is a build/deployment value, never inferred from language.
  `CheinRoutePrice.market` (installed in `QuestifyApp`) hides route prices and activity publishing for `US`
  (`CheinSessionPage.activityPublishShown`). Few other pages ask the market.
- **Settled, not reported** (TRANSLATION.md and existing tests): ¥ and km in both languages; seal glyphs (`城`, `签`,
  `印` …) are pictures; `简体中文` under its own name; one English word per term (glossary, `test_u3_english_words_1224`,
  `test_badge_category_words_1225`, `test_me_order_words_1224`); permission texts (`InfoPlist.xcstrings`,
  `Config/Base.xcconfig`, `test_chein_host_usage_strings`) are complete in English.

## Counts

| Area | P1 | P2 | P3 | Total |
| --- | --- | --- | --- | --- |
| ui-1 (kit, home, passport, profiles, settings, sign-in) | 0 | 2 | 3 | 5 |
| ui-2 (clubs, teams, publishing, theme editor) | 0 | 1 | 3 | 4 |
| ui-3 (events, orders, messages, posts, sign-up) | 0 | 1 | 5 | 6 |
| games (roam, plays, routes) | 0 | 2 | 3 | 5 |
| **Total** | **0** | **6** | **14** | **20** |

Plus 8 suspicions (S1–S8) and a list of places that show server text to English users without an app line.

Catalog health on this branch (all shipped catalogs, `Resources/*.xcstrings` + `LiveActivityWidget`): no entry without
English, no English with Chinese characters, no English equal to the Chinese, and — once `%#@sub@` substitutions are
resolved by `argNum` / `formatSpecifier` — **no placeholder mismatch** between English and zh-Hans (0 of ~27 000 keys).

## Corrected by the QA lead after checking the code (these lines win over the text below)

- **H-U3-01 is not a bug.** It read the sample `CheckoutView`. The real sign-up form (`Core/RegistrationUIForm.swift`,
  `Core/ParticipantForm.swift`) accepts a US number (`PhoneCountryCode.isValidUnitedStatesWire`).
- **H-U3-02 is P2, not P1** (QA-542). Everything else of the journey works.
- **H-G1 and H-G2 are samples only.** `L19Root` shows `play-nav` only when `CheinData.samplesAllowed`; a store build
  never opens it. They are not counted.

## First listed as P1 (see the correction above)

**H-U3-01 · ui-3 · event checkout, participant form only takes a mainland mobile**
`CheinUI/Sources/L11Checkout/Store.swift:836` (`validPhone`: 11 digits starting with `1`), used by
`participantFormComplete` (757) and `saveParticipant` (788); same rule in `ParticipantPickView.swift:210` and
`Sheets.swift:658`, `671`. Page: checkout → 参与人信息 / add participant. A US player with a +1 number gets
"Enter an 11-digit phone number" and cannot add a participant, so an event that needs participants cannot be paid
(physical events stay on sale in the US: `CheinRoutePrice.shows(isEvent: true)`).
Proposed: validate by market (E.164 for US, as `L01PhoneRegion` already does for sign-in); English line
"Enter a phone number, with country code" / helper "Used only for this event".

**H-U3-02 · ui-3 · handing over a companion seat needs a mainland mobile**
`CheinUI/Sources/L05Journey/L05JourneySeatsData.swift:226-238` (`L05SeatTransferForm.phone`: strips +86/0086, then 11
digits `1[3-9]…`), used by `JourneySeatsLive.swift:818`; prompt `JourneySeatsLive.swift:777` and
`JourneySeats.swift:379`, `392` ("11-digit phone number"). Page: journey → 同行席位 → hand over seat. A US player
cannot hand a seat to a US number. Proposed: E.164 in the US market; prompt "Phone number".

## P2 — Chinese or wrong text on a main page

**H-U1-01 · ui-1 · address editor: fixed +86 and mainland rule**
`CheinUI/Sources/L15Account/AddressScreens.swift:476-486` (`prefix: "+86"`, `pattern: .mobile`), error at 548;
`CheinUI/Sources/CheinDesign/CheinFormKit.swift:47` (`.mobile` = `^1\d{10}$`). Page: profile → addresses → edit.
English users see "+86" and "Enter an 11-digit mobile number" for a US number (the field is optional, so the address
can be saved without a phone). Proposed: prefix from the market ("+1"), rule E.164, "Enter a valid phone number".

**H-U1-02 · ui-1 · "become a merchant" is WeChat-only, also in the US**
`CheinUI/Sources/L02Discover/G1CMerchantIntro.swift:352-353`, `375`, `403-441`; reached from `Merchant.swift:58`
(release). The only way on is "Copied 城瘾. Paste it into WeChat search." / "Open WeChat mini-program"; nothing asks the
market. Proposed: hide the entry for `US` or say "Merchant sign-up is open in China first. We'll tell you when it opens
here."

**H-U2-01 · ui-2 · theme publishing asks for a Chinese ID**
`CheinUI/Sources/L18Publish/TopicEditorScreen.swift:1160-1176` ("Real name / Matches your ID card / Chinese ID number /
18 digits"), consent `L18TopicSend.swift:153`. Activity publishing is closed in the US (`activityPublishShown`), theme
publishing is not; the form disappears only when the server answers `registered` / `notRequired`. If the US deployment
does not answer `notRequired`, a US creator cannot publish. Proposed: gate on market like activities, or English
"Identity check isn't needed in your region." when `notRequired`.

**H-G1 · games · turn-by-turn navigation sheet lines are Chinese**
`CheinUI/Sources/L19Games/L19TurnNav.swift:126-144`: `hint` ("已偏离路线，正在重新规划", "GPS 信号弱", "导航已暂停",
"步行结束，就在这里", "沿" + street) and `sub` ("右转/直行 · street · 剩余 N 米") have no English; the island shows
`live.sub` (605) and 提示 toasts `CheinCopy(zh: hint, en: hint)` (682). Page: theme picker → 开始导航
(`L19ThemePicker.swift:483`) → `play-nav`; island over City games in review states (`L19GameShell.swift:122`). The preset
streets are fixed Shanghai sample names (`L19NavPreset.make`, 94-113), so the page also shows sample data.
Proposed: "Off route. Rerouting…", "Weak GPS signal", "Navigation paused", "You're here", "Along \(street)",
"Turn right · \(street) · \(m) m left", "Go straight · \(street) · \(m) m left".

**H-G2 · games · "180 米" in English**
`CheinUI/Sources/L19Games/L19TurnNav.swift:288` `Text("\(preset.turnMeters) 米")`: key `%lld 米` is in no catalog, so
English shows the Chinese key. Proposed: `CheinCopy(zh: "\(n) 米", en: "\(n) m")` (as lines 71-72 already do).
In the new test as KNOWN_OPEN.

**H-G3 · games · Christmas Tree Hunt: one English address is Chinese**
`CheinUI/Sources/L19Games/L19Xmas.swift:1005-1006`: for the K11 stop `english = "尖沙咀河内道18号 K11 Art Mall 地下Piazza"`.
Page: Christmas Tree Hunt → city → stop detail. Proposed: "K11 Art Mall, 18 Hanoi Road, Tsim Sha Tsui (basement Piazza)".

**H-G4 · games · two play sheet titles stay Chinese**
`CheinUI/Sources/L20Play/Hub.swift:318` `SheetScaffold(title: "\(game.title) · 规则")` and `Kits.swift:164`
`"玩法 · \(n) 种"`. The header looks the whole text up in `L20EN.table` (`Explore.swift:1183`), which cannot hold an
interpolated text, so English gets the Chinese. Pages: play hub → rules; play kits sheet (reachability of the kits
sheet in Release not traced). Proposed: "\(title) · Rules", "Games · \(n)".

## P3 — small

**ui-1**
- **H-U1-03** week strip starts on Monday in English: `L01Frame/L01Me.swift:779`, `L04Passport/PassportPage.swift:424`,
  `L01Frame/L01Roam.swift:862` (roam streak, games owner) use "M T W T F S S"; US weeks start on Sunday and other
  calendars already use "S M T W T F S" (`L18Publish/TopicEditorScreen.swift:3704`). Proposed: `Calendar.current
  .firstWeekday` / "S M T W T F S" for English.
- **H-U1-04** password page shows every number as "+86 …": `L15Account/LoginPassword.swift:186-188`
  (`"+86 " + masked`). A +1 account reads "+86 202 **** 0100". Proposed: the dial code of the bound number.
- **H-U1-05** "1 photos": `L15Account/UserProfileScreen.swift:764` `"\(works.count) photos"`. Proposed:
  `n == 1 ? "1 photo" : "\(n) photos"`.

**ui-2**
- **H-U2-02** team times in 24-hour form: `L10Teams/L10LiveCopy.swift:31-33` ("Starts Dec 20 19:30") and 61
  (`"MMM d HH:mm"`). TRANSLATION.md: "Dec 5, 7:30 PM". Proposed: `setLocalizedDateFormatFromTemplate("MMMd jmm")`.
- **H-U2-03** English hint names the Chinese comma: `L18Publish/Chrome.swift:914` and `TemplateEditorScreen.swift:2830`
  "Enter multiple, separated by 、". Proposed: "Separate with commas" (and accept "," in the parser).
- **H-U2-04** "1 days left": `L18Publish/Studio2PublicScreen.swift:354-355`, `Studio2PublicSheets.swift:152`
  ("\(left) days"). Proposed: plural variation, "1 day left".

**ui-3**
- **H-U3-04** "1 orders": `L14Wallet/L14Model.swift:519` (`ordersLong`) and 582 (`successMessage`), while
  `ordersPhrase` (514) is right. Proposed: "1 order · invoice amount ¥…".
- **H-U3-05** Chinese quotes in English: `L11Checkout/OfficialDetailView.swift:117` "Call 「\(name)」?". Proposed:
  "Call \(name)?".
- **H-U3-06** counts without singular: `L11Checkout/CheckoutView.swift:368` " · \(seats) people",
  `L12Passes/Copy.swift:383` "Needs \(need) points, you now have \(have) points.", `L11Checkout/Sheets.swift:598`
  "Up to this many per order: \(n) participants". Proposed: "1 person", "1 point", "Up to \(n) participants per order".
- **H-U3-07** English list joined with 、: `App/JourneyRoleViewSection.swift:181`
  `meet.waiting.joined(separator: "、")` inside an English line (`roleView.meet.waiting %@`). Proposed:
  `ListFormatter` / `LocaleDisplay.list`. Flagged by `tools/check_locale_format.py` (see S4).
- **H-U3-08** older Square posts show "2025/3/4" in English: `App/CheinDataL02DiscoverSocialLive.swift:535`
  (`"yyyy/M/d"` for both languages). Proposed: "Mar 4, 2025" (`.dateTime.month(.abbreviated).day().year()`).

**games**
- **H-G5** spacing and punctuation on Christmas Tree Hunt lines: `L19Games/L19Xmas.swift:726` joins English fees with
  " ； "; 986-991 "Walk 1.2 km· about 30 min· 5 trees" (no space before "·"). Proposed: "; " and " · ".
- **H-G6** English counts and one wrong word: `L19Games/L19ThemePicker.swift:500` "● 1 people are playing this route";
  chapter rows "\(n) stops" with no singular (`L17Topics/Topics.swift:1790`, `TopicsFidKit.swift:529`, `658`,
  `Templates.swift:1390`, `TemplatesFidFlip.swift:144`, `TemplatesFidShelf.swift:741`, `744`);
  `L20Play/Kits.swift:1736` translates 还能停 N 次 as "\(left) stops left" (it means tries). Proposed: "1 person is
  playing this route", "1 stop", "Within ±0.20 s · \(left) tries left".
- **H-G7** "Viewing uses 1 points": `playHelp.confirm.answerCost %lld` has no plural variation
  (`App/PlayHelpLadderPanel.swift:606`); `tools/check_locale_format.py` reports it. Proposed: one/other "1 point".

## Server text shown to English users without an app line (out of scope, listed)

The app shows the server's own words, which are Chinese today, where no local sentence exists:
`L13Orders/L13OrdersData.swift:380`, `RefundView.swift:176`, `TicketViews.swift:1222`, `2131`, `2181` (refund, ticket
code, order refusals); `L19Games/L19LivePlayGate.swift:128` (check-in refusal); `L10Teams/TeamJoinView.swift:181`,
`429`, `TeamLiveViews.swift:189`, `659` (team join; `L10LiveCopy.swift:181-193` maps only known Chinese phrases);
`L02Discover/Square.swift:454` (post write failure); `L04Passport/ToolsPages.swift:584`; `L14Wallet/L14Live.swift:558`
(ledger reason); `L18Publish/L18TopicSend.swift:299` and `L17Topics/Projects.swift:873` (review comments);
`L09ClubOffice/L09LiveBoardData.swift:28-33` (live board "第 4 站 · …", "1 分钟前" sent as text). All of them use
`CheinCopy(zh: message, en: message)`. `Core/BackendErrorCatalog.swift` maps codes and known messages to English but
the CheinUI lanes do not call it. Proposed: map the error code first, the server sentence only as a last resort
("Something went wrong. Please try again.").

## Suspicions (not proven)

- **S1** `CheinUI/Sources/CheinDesign/CheinTokens.swift`: `CheinLangKey.defaultValue = .zh`. A view hosted outside the
  root environment (a separate window, a UIKit-hosted controller, a widget-like snapshot) would fall back to Chinese.
  `App/CheinAgeGateLive.swift:155` and `App/LoginView.swift:63` set it by hand, which suggests it has happened.
  Safer default: `.en`, or the runtime language.
- **S2** Remote push banners: `L02Discover/U3PushModel.swift:236-257` rewrites the server's Chinese ("…发来一条消息",
  "今天 19:30 开始") only inside the app. There is no notification service extension, so the lock-screen banner is the
  server's Chinese for an English user. Needs `loc-key` pushes or server language.
- **S3** Widgets and Live Activity read the system language, not the in-app choice. A phone in Chinese with the app set
  to English (or the reverse) shows the other language on the Lock Screen.
- **S4** `tools/check_locale_format.py` **fails on this branch**: 9 files above the 12-17 baseline
  (`CheinDataL02DiscoverSocialLive`, `CheinDataL09ClubOfficeLive`, `CheinDataL13OrdersLive`, `CheinDataL17TopicsLive`,
  `CheinDataL18TopicSendLive`, `JourneyRoleViewSection`, `NR2StoryRouteSections`, `PlayFinishLoopSections`,
  `RoamPassportHistoryView`) and the plural H-G7. Several hits are server-date parsing (`yyyy-MM-dd`) or settled ¥/km,
  so the rule needs an owner decision; the real ones are H-U3-07, H-U3-08 and H-G7.
- **S5** `App/UnifiedOPT*SectionView.swift` and `App/MerchantOfferWithdrawalOriginal*.swift` render Chinese format keys
  ("实现: %@ -> %@", "原供给 #%@") that are in no catalog. They look like retired engineering dashboards; reachability
  in Release was not traced. Listed as KNOWN_OPEN in the test so a new one is caught.
- **S6** `Tests/ContractChecks/check_english_copy.py` keeps two allow-list entries that its own run says are no longer
  needed (`L03NearbyStates.swift` "Captain 玩家 …", "fixed in #606"). Housekeeping for the owner of that file.
- **S7** ¥ for US players: TRANSLATION.md keeps ¥ in both languages, and activity prices are CNY only. Settled here, but
  a US event checkout shows "¥" with no currency note; a product question, not a text bug.
- **S8** City names and addresses typed by hosts are out of scope, but sample streets in `L19NavPreset` (H-G1) and
  `L09LiveBoardData.swift:103-118` are app data, not user text; check that the live board never shows the sample set.

## Covered

- All shipped catalogs: English missing/empty/Chinese/equal to Chinese, placeholders (count and kind, substitutions
  resolved), LiveActivityWidget included.
- CheinUI/Sources (all lanes) and App/: Chinese literal keys in `Text`/`Button`/`Label`/… and `accessibilityLabel`/
  `Hint`/`Value`, `navigationTitle`, `alert`, `String(localized:)`, plain and interpolated; Swift pairs with full-width
  punctuation in the English; bare Chinese literals in CheinUI outside every bilingual form (582 in 140 files on this
  branch, now a ratchet); `CheinCopy(zh: x, en: x)` (271 places: user text, plus the server list above).
- Phone, ID card, WeChat, Alipay, +86 across CheinUI; market gating (`CheinRoutePrice`, `activityPublishShown`).
- Date patterns, week starts, 24-hour times, plural forms in English pairs (sampled: 132 interpolated count lines read,
  the clear ones listed), Chinese punctuation, Info.plist / InfoPlist strings, bundled HTML (only the skipped games).

## Not covered

- Runtime: nothing was built or run; no screenshots (no page changed). Reachability of a page was read from routes and
  `isSample` / `CheinData.showsSample` gates only.
- App/ legacy screens (≈1 800 files): only the live adapters (`App/CheinData*Live.swift`) and catalog lookups were read;
  old Questify screens retired 12-16 were not traced one by one.
- Core/ strings that reach CheinUI through adapters (other than BackendErrorCatalog) were not followed.
- Skipped by rule: dice story play; City Monopoly, City Fog (Mist) and City Orienteering, including their bundled HTML
  (`proto/games/*.html`).
- CheinHost (review host) pages and `docs/` packet catalogs.

## The new test

`Tests/ContractChecks/test_english_gaps_1226.py` (+ `english-gaps-1226-baseline.json`). It adds only what no existing
check covers (see its docstring):
1. English/zh-Hans placeholder parity in every shipped catalog, substitutions resolved (0 mismatches today);
2. LiveActivityWidget English (check_en_strings reads only `Resources/`);
3. Chinese implicit keys in CheinUI and App resolve to a catalog key with English (ALLOWED with reasons: seal glyphs,
   zh-only branches, redacted placeholders, design-kit sample pages; KNOWN_OPEN: H-G2 and S5); stale entries fail;
4. full-width punctuation in the English side of Swift pairs (KNOWN_OPEN: H-U3-05, H-U2-03, H-G5);
5. a ratchet on bare Chinese literals per CheinUI file (may only go down; `--update-baseline` refuses a rise).

Results on this branch (12-26):
- `python3 -B -m unittest Tests.ContractChecks.test_english_gaps_1226 -v` → 7 tests, OK (≈21 s).
- Neighbours: `test_english_gaps_1226`, `test_check_english_copy`, `test_localization_key_catalog_contract`,
  `test_view_literal_localization`, `test_l20_live_english`, `test_u3_english_words_1224`,
  `test_badge_category_words_1225`, `test_chein_host_usage_strings` → 25 tests, OK. `check_english_copy.py` → 0 problems
  (with the stale-entry notes of S6); `tools/check_en_strings.py` → 3275 advisory length notes, 0 blocking.
- Full contract ratchet (`python3 tools/ci/contract_ratchet.py 303`): before the new file ran 7425, failures 241, errors
  62, failing 303 vs ratchet 303; after ran 7432 (+7 new, all passing), failures 241, errors 62, failing 303 vs ratchet
  303, the same failing list. The ratchet passes but sits exactly at its limit.
- `tools/check_locale_format.py` fails on this branch before and after (S4); it is not part of the ratchet run.
